#!/usr/bin/env python3
"""Build deterministic, fail-closed Godot command specifications offline.

This module owns only specification construction. It never launches Godot or
creates evidence/run directories. Existing collectors and qualification tools
remain the authority for runtime preflight and terminal-marker checks.
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import os
from pathlib import Path, PurePosixPath
import stat
import sys
import tempfile
from typing import Any, Mapping, Sequence

import engine_identity


REQUIRED_COLD_IMPORT_FIELDS: tuple[str, ...] = (
    "schema_version",
    "case_id",
    "project_baseline",
    "timeout_seconds",
    "tracked_products",
    "expected_global_classes",
    "authorization",
)
DERIVED_COLD_IMPORT_FIELDS: frozenset[str] = frozenset(
    {"project_root", "godot_executable", "argv"}
)
FIXED_COLD_IMPORT_SUFFIX: tuple[str, ...] = (
    "--headless",
    "--rendering-method",
    "gl_compatibility",
    "--path",
)
CLI_BUILD_FAILURE_EXIT = 2
CLI_WRITE_FAILURE_EXIT = 3


class SpecBuilderError(ValueError):
    """A stable, pre-run specification construction error."""

    def __init__(self, code: str, message: str) -> None:
        super().__init__(message)
        self.code = code


@dataclass(frozen=True)
class BuiltSpec:
    """A canonical spec plus its safe, absolute project-internal destination."""

    project_root: Path
    spec_path: Path
    payload: dict[str, Any]
    encoded_json: bytes
    engine_identity_lock: dict[str, Any]


def _absolute_project_root(value: str | Path) -> Path:
    path = Path(value)
    if not path.is_absolute() or not path.is_dir():
        raise SpecBuilderError(
            "invalid_project_root", "project_root must be an existing absolute directory"
        )
    return path.resolve()


def _project_internal_destination(project_root: Path, value: str) -> Path:
    if not isinstance(value, str) or not value:
        raise SpecBuilderError("invalid_spec_destination", "spec destination must be a non-empty string")
    if "\\" in value:
        raise SpecBuilderError("invalid_spec_destination", "spec destination must use POSIX separators")
    relative = PurePosixPath(value)
    if relative.is_absolute() or any(part in ("", ".", "..") for part in relative.parts):
        raise SpecBuilderError("spec_destination_escape", "spec destination must be project-internal")
    destination = project_root.joinpath(*relative.parts)
    try:
        destination.resolve(strict=False).relative_to(project_root)
    except ValueError as error:
        raise SpecBuilderError(
            "spec_destination_escape", "spec destination escapes project_root"
        ) from error
    return destination


def _resolved_regular_executable(value: str | Path) -> Path:
    path = Path(value)
    if not path.is_absolute() or not path.exists() or not path.is_file():
        raise SpecBuilderError(
            "invalid_godot_executable", "godot_executable must be an existing absolute regular file"
        )
    resolved = path.resolve()
    if not stat.S_ISREG(resolved.stat().st_mode):
        raise SpecBuilderError(
            "invalid_godot_executable", "godot_executable must resolve to a regular file"
        )
    return resolved


def _assert_same_executable(value: Any, executable: Path, field: str) -> None:
    if not isinstance(value, str):
        raise SpecBuilderError("conflicting_executable", f"{field} must be an absolute executable path")
    try:
        candidate = _resolved_regular_executable(value)
    except SpecBuilderError as error:
        raise SpecBuilderError("conflicting_executable", f"{field} is not the canonical executable") from error
    if candidate != executable or engine_identity.sha256_file(candidate) != engine_identity.sha256_file(executable):
        raise SpecBuilderError("conflicting_executable", f"{field} conflicts with godot_executable")


def _validated_suffix(value: Any) -> list[str]:
    if not isinstance(value, list) or not all(isinstance(item, str) and item for item in value):
        raise SpecBuilderError("invalid_argv_suffix", "argv_suffix must be a string array")
    return list(value)


def _canonical_payload(
    fields: Mapping[str, Any], project_root: Path, executable: Path, argv_suffix: list[str]
) -> dict[str, Any]:
    if not isinstance(fields, Mapping):
        raise SpecBuilderError("invalid_fields", "fields must be an object")
    missing = [field for field in REQUIRED_COLD_IMPORT_FIELDS if field not in fields]
    if missing:
        raise SpecBuilderError("missing_required_fields", "missing fields: " + ", ".join(missing))
    payload = dict(fields)
    if "project_root" in payload and Path(str(payload["project_root"])).resolve() != project_root:
        raise SpecBuilderError("conflicting_project_root", "fields.project_root conflicts with project_root")
    if "godot_executable" in payload:
        _assert_same_executable(payload["godot_executable"], executable, "fields.godot_executable")
    if "argv" in payload:
        requested_argv = payload["argv"]
        if not isinstance(requested_argv, list) or not requested_argv:
            raise SpecBuilderError("conflicting_argv0", "fields.argv must be a non-empty string array")
        _assert_same_executable(requested_argv[0], executable, "fields.argv[0]")
        if requested_argv[1:] != argv_suffix:
            raise SpecBuilderError("conflicting_argv_suffix", "fields.argv suffix conflicts with argv_suffix")
    payload["project_root"] = str(project_root)
    payload["godot_executable"] = str(executable)
    payload["argv"] = [str(executable), *argv_suffix]
    return payload


def build_cold_import_spec(
    *,
    project_root: str | Path,
    spec_destination: str,
    requested_godot_executable: str | Path,
    argv_suffix: Any,
    fields: Mapping[str, Any],
    lock_path: Path | None = None,
) -> BuiltSpec:
    """Construct one cold-import spec without writing files or starting a process."""

    resolved_root = _absolute_project_root(project_root)
    destination = _project_internal_destination(resolved_root, spec_destination)
    executable = _resolved_regular_executable(requested_godot_executable)
    try:
        lock = engine_identity.read_lock(lock_path)
    except engine_identity.IdentityError as error:
        raise SpecBuilderError("invalid_engine_identity_lock", str(error)) from error
    if engine_identity.sha256_file(executable) != lock["godot_executable_sha256"]:
        raise SpecBuilderError(
            "engine_identity_mismatch", "godot_executable does not match the locked engine identity"
        )
    suffix = _validated_suffix(argv_suffix)
    payload = _canonical_payload(fields, resolved_root, executable, suffix)
    encoded = (json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")
    return BuiltSpec(
        project_root=resolved_root,
        spec_path=destination,
        payload=payload,
        encoded_json=encoded,
        engine_identity_lock=lock,
    )


def write_built_spec(built: BuiltSpec) -> Path:
    """Atomically write a newly built spec without creating or overwriting directories."""

    try:
        built.spec_path.resolve(strict=False).relative_to(built.project_root)
    except ValueError as error:
        raise SpecBuilderError("spec_destination_escape", "spec destination escapes project_root") from error
    if built.spec_path.exists():
        raise SpecBuilderError("spec_destination_exists", "spec destination must not already exist")
    if not built.spec_path.parent.is_dir():
        raise SpecBuilderError("spec_parent_missing", "spec destination parent must already exist")
    temporary_path: Path | None = None
    try:
        with tempfile.NamedTemporaryFile("wb", dir=built.spec_path.parent, delete=False) as temporary:
            temporary_path = Path(temporary.name)
            temporary.write(built.encoded_json)
            temporary.flush()
            os.fsync(temporary.fileno())
        # link(2) publishes only when the destination does not yet exist.  Unlike
        # replace(2), it cannot overwrite a caller that races this writer after
        # the fast exists() check above. The temporary link is removed below.
        os.link(temporary_path, built.spec_path)
    except FileExistsError as error:
        raise SpecBuilderError(
            "spec_destination_exists", "spec destination must not already exist"
        ) from error
    except OSError as error:
        raise SpecBuilderError("spec_write_failed", f"could not write spec: {error}") from error
    finally:
        if temporary_path is not None:
            try:
                temporary_path.unlink()
            except FileNotFoundError:
                pass
            except OSError as error:
                raise SpecBuilderError(
                    "spec_temporary_cleanup_failed", f"could not remove temporary spec: {error}"
                ) from error
    return built.spec_path


def _read_semantic_template(value: str) -> dict[str, Any]:
    """Read exactly the caller-owned semantic fields for one cold-import spec."""

    template_path = Path(value)
    if not template_path.is_absolute() or not template_path.is_file():
        raise SpecBuilderError(
            "invalid_fields_template",
            "fields_template must be an existing absolute JSON file",
        )
    try:
        decoded = json.loads(template_path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as error:
        raise SpecBuilderError("invalid_template_json", "fields_template must contain valid UTF-8 JSON") from error
    if not isinstance(decoded, dict):
        raise SpecBuilderError("invalid_template_fields", "fields_template must be a JSON object")
    field_names = set(decoded)
    forbidden = sorted(field_names.intersection(DERIVED_COLD_IMPORT_FIELDS))
    if forbidden:
        raise SpecBuilderError(
            "forbidden_template_field",
            "fields_template must not contain derived fields: " + ", ".join(forbidden),
        )
    expected = set(REQUIRED_COLD_IMPORT_FIELDS)
    missing = sorted(expected.difference(field_names))
    unexpected = sorted(field_names.difference(expected))
    if missing or unexpected:
        details: list[str] = []
        if missing:
            details.append("missing fields: " + ", ".join(missing))
        if unexpected:
            details.append("unexpected fields: " + ", ".join(unexpected))
        raise SpecBuilderError("invalid_template_fields", "; ".join(details))
    return decoded


def _cold_import_argv_suffix(project_root: str | Path) -> list[str]:
    """Return the fixed non-executable portion of the cold-import command."""

    resolved_root = _absolute_project_root(project_root)
    return [*FIXED_COLD_IMPORT_SUFFIX, str(resolved_root), "--import"]


def _cli_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Build one fail-closed Godot cold-import JSON specification without running Godot."
    )
    commands = parser.add_subparsers(dest="command", required=True)
    build = commands.add_parser(
        "build-cold-import",
        help="derive project_root, godot_executable, and argv from semantic JSON fields",
    )
    build.add_argument("--project-root", required=True)
    build.add_argument("--spec-destination", required=True)
    build.add_argument("--godot-executable", required=True)
    build.add_argument("--fields-template", required=True)
    return parser


def _cli_error(error: SpecBuilderError) -> None:
    print(
        json.dumps(
            {"ok": False, "error_code": error.code, "message": str(error)},
            ensure_ascii=False,
            sort_keys=True,
        ),
        file=sys.stderr,
    )


def main(argv: Sequence[str] | None = None, *, lock_path: Path | None = None) -> int:
    """Build and publish one spec; this CLI never launches an engine process."""

    arguments = _cli_parser().parse_args(argv)
    if arguments.command != "build-cold-import":
        raise AssertionError("unreachable command")
    try:
        fields = _read_semantic_template(arguments.fields_template)
        built = build_cold_import_spec(
            project_root=arguments.project_root,
            spec_destination=arguments.spec_destination,
            requested_godot_executable=arguments.godot_executable,
            argv_suffix=_cold_import_argv_suffix(arguments.project_root),
            fields=fields,
            lock_path=lock_path,
        )
    except SpecBuilderError as error:
        _cli_error(error)
        return CLI_BUILD_FAILURE_EXIT
    try:
        written_path = write_built_spec(built)
    except SpecBuilderError as error:
        _cli_error(error)
        return CLI_WRITE_FAILURE_EXIT
    print(
        json.dumps(
            {
                "ok": True,
                "spec_path": str(written_path),
                "spec_sha256": engine_identity.sha256_file(written_path),
                "engine_identity": {
                    "godot_version": built.engine_identity_lock["godot_version"],
                    "godot_executable_sha256": built.engine_identity_lock[
                        "godot_executable_sha256"
                    ],
                    "resolved_godot_executable": built.payload["godot_executable"],
                },
            },
            ensure_ascii=False,
            sort_keys=True,
        )
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

