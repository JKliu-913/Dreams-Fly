#!/usr/bin/env python3
"""Safely prepare one task-owned validation evidence root offline.

This is a task-initialization/bootstrap capability. Runtime consumers must
continue to require an already-existing evidence root and must not import this
module to repair one implicitly.
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import os
from pathlib import Path
import re
import stat
import sys
from typing import Any, Mapping, Sequence


IDENTITY_FIELDS: tuple[str, ...] = (
    "task_id",
    "acceptance_target_id",
    "authorization_revision",
)
IDENTITY_VALUE_PATTERN = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,191}\Z")
MARKER_FILENAME = ".evidence-root-identity.json"
SCHEMA_VERSION = 1
CLI_FAILURE_EXIT = 2


class EvidenceRootBootstrapError(ValueError):
    """Fail-closed bootstrap error carrying a stable machine reason."""

    def __init__(self, code: str, message: str) -> None:
        super().__init__(message)
        self.code = code


@dataclass(frozen=True)
class EvidenceRootBootstrapResult:
    project_root: Path
    validation_root: Path
    evidence_root: Path
    identity: dict[str, str]
    created: bool


def normalize_identity(value: Mapping[str, Any]) -> dict[str, str]:
    if not isinstance(value, Mapping):
        raise EvidenceRootBootstrapError(
            "bootstrap_identity_invalid", "identity must be an object"
        )
    missing = [field for field in IDENTITY_FIELDS if field not in value]
    if missing:
        raise EvidenceRootBootstrapError(
            "bootstrap_identity_missing", "identity is missing: " + ", ".join(missing)
        )
    normalized: dict[str, str] = {}
    for field in IDENTITY_FIELDS:
        item = value[field]
        if isinstance(item, bool) or not isinstance(item, (str, int)):
            raise EvidenceRootBootstrapError(
                "bootstrap_identity_invalid", f"identity.{field} must be a string or integer"
            )
        text = str(item).strip()
        if not IDENTITY_VALUE_PATTERN.fullmatch(text) or text in {".", ".."}:
            raise EvidenceRootBootstrapError(
                "bootstrap_identity_invalid", f"identity.{field} contains unsafe characters"
            )
        if field == "authorization_revision" and (not text.isdigit() or int(text) < 1):
            raise EvidenceRootBootstrapError(
                "bootstrap_identity_invalid", "identity.authorization_revision must be a positive integer"
            )
        normalized[field] = text
    return normalized


def evidence_leaf_name(task_id: str) -> str:
    """Derive one deterministic direct child for a task identity."""
    return task_id.lower().replace("-", "_")


def _allowed_system_alias(requested: Path, resolved: Path) -> bool:
    requested_text = os.path.normpath(os.fspath(requested))
    resolved_text = os.path.normpath(os.fspath(resolved))
    if requested_text == resolved_text:
        return True
    if sys.platform != "darwin":
        return False
    for alias, canonical in (("/var", "/private/var"), ("/tmp", "/private/tmp"), ("/etc", "/private/etc")):
        if requested_text == alias or requested_text.startswith(alias + os.sep):
            suffix = requested_text[len(alias):]
            return os.path.normpath(canonical + suffix) == resolved_text
    return False


def _canonical_project_root(value: str | Path) -> Path:
    requested = Path(value)
    if not requested.is_absolute():
        raise EvidenceRootBootstrapError(
            "bootstrap_relative_project_root", "project_root must be absolute"
        )
    if ".." in requested.parts:
        raise EvidenceRootBootstrapError(
            "bootstrap_project_root_ambiguous", "project_root must not contain parent traversal"
        )
    try:
        resolved = requested.resolve(strict=True)
    except OSError as error:
        raise EvidenceRootBootstrapError(
            "bootstrap_project_root_missing", "project_root must already exist"
        ) from error
    if not resolved.is_dir():
        raise EvidenceRootBootstrapError(
            "bootstrap_project_root_not_directory", "project_root must be a directory"
        )
    if not _allowed_system_alias(requested, resolved):
        raise EvidenceRootBootstrapError(
            "bootstrap_project_root_alias_not_allowed",
            "project_root may use only an approved equivalent system path alias",
        )
    return resolved


def _existing_plain_directory(path: Path, *, label: str) -> os.stat_result:
    try:
        details = path.lstat()
    except FileNotFoundError as error:
        raise EvidenceRootBootstrapError(
            f"bootstrap_{label}_missing", f"{label} must already exist"
        ) from error
    if stat.S_ISLNK(details.st_mode):
        raise EvidenceRootBootstrapError(
            f"bootstrap_{label}_symlink", f"{label} must not be a symbolic link"
        )
    if not stat.S_ISDIR(details.st_mode):
        raise EvidenceRootBootstrapError(
            f"bootstrap_{label}_not_directory", f"{label} must be a directory"
        )
    return details


def _directory_open_flags() -> int:
    flags = os.O_RDONLY
    flags |= getattr(os, "O_DIRECTORY", 0)
    flags |= getattr(os, "O_CLOEXEC", 0)
    flags |= getattr(os, "O_NOFOLLOW", 0)
    return flags


def _same_object(first: os.stat_result, second: os.stat_result) -> bool:
    return (first.st_dev, first.st_ino, stat.S_IFMT(first.st_mode)) == (
        second.st_dev,
        second.st_ino,
        stat.S_IFMT(second.st_mode),
    )


def _open_verified_directory(path: Path, expected: os.stat_result, *, label: str) -> int:
    try:
        descriptor = os.open(path, _directory_open_flags())
    except OSError as error:
        raise EvidenceRootBootstrapError(
            "bootstrap_race_detected", f"{label} changed before it could be opened"
        ) from error
    actual = os.fstat(descriptor)
    if not _same_object(expected, actual):
        os.close(descriptor)
        raise EvidenceRootBootstrapError(
            "bootstrap_race_detected", f"{label} changed while it was being opened"
        )
    return descriptor


def _read_all(descriptor: int) -> bytes:
    chunks: list[bytes] = []
    while True:
        chunk = os.read(descriptor, 65536)
        if not chunk:
            return b"".join(chunks)
        chunks.append(chunk)


def _marker_payload(identity: Mapping[str, str], leaf_name: str) -> dict[str, Any]:
    return {
        "schema_version": SCHEMA_VERSION,
        "identity": dict(identity),
        "leaf_name": leaf_name,
    }


def _marker_bytes(identity: Mapping[str, str], leaf_name: str) -> bytes:
    return (
        json.dumps(_marker_payload(identity, leaf_name), ensure_ascii=False, indent=2, sort_keys=True)
        + "\n"
    ).encode("utf-8")


def _open_leaf(validation_fd: int, leaf_name: str) -> int:
    try:
        return os.open(leaf_name, _directory_open_flags(), dir_fd=validation_fd)
    except OSError as error:
        raise EvidenceRootBootstrapError(
            "bootstrap_leaf_not_directory", "evidence root must be a plain directory"
        ) from error


def _read_existing_marker(leaf_fd: int, expected: Mapping[str, Any]) -> None:
    flags = os.O_RDONLY | getattr(os, "O_CLOEXEC", 0) | getattr(os, "O_NOFOLLOW", 0)
    try:
        descriptor = os.open(MARKER_FILENAME, flags, dir_fd=leaf_fd)
    except FileNotFoundError as error:
        raise EvidenceRootBootstrapError(
            "bootstrap_marker_missing", "existing evidence root has no identity marker"
        ) from error
    except OSError as error:
        raise EvidenceRootBootstrapError(
            "bootstrap_marker_invalid", "existing evidence root marker cannot be opened safely"
        ) from error
    try:
        details = os.fstat(descriptor)
        if not stat.S_ISREG(details.st_mode):
            raise EvidenceRootBootstrapError(
                "bootstrap_marker_invalid", "evidence root marker must be a regular file"
            )
        try:
            payload = json.loads(_read_all(descriptor).decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError) as error:
            raise EvidenceRootBootstrapError(
                "bootstrap_marker_invalid", "evidence root marker is not valid JSON"
            ) from error
    finally:
        os.close(descriptor)
    if payload != expected:
        raise EvidenceRootBootstrapError(
            "bootstrap_identity_conflict", "existing evidence root belongs to another identity"
        )


def _write_new_marker(leaf_fd: int, payload: bytes) -> None:
    flags = os.O_WRONLY | os.O_CREAT | os.O_EXCL | getattr(os, "O_CLOEXEC", 0) | getattr(os, "O_NOFOLLOW", 0)
    try:
        descriptor = os.open(MARKER_FILENAME, flags, 0o644, dir_fd=leaf_fd)
    except OSError as error:
        raise EvidenceRootBootstrapError(
            "bootstrap_marker_create_failed", "cannot create evidence root identity marker"
        ) from error
    try:
        offset = 0
        while offset < len(payload):
            offset += os.write(descriptor, payload[offset:])
        os.fsync(descriptor)
    finally:
        os.close(descriptor)


def _assert_directory_unchanged(path: Path, expected: os.stat_result, *, label: str) -> None:
    try:
        current = path.lstat()
    except OSError as error:
        raise EvidenceRootBootstrapError(
            "bootstrap_race_detected", f"{label} disappeared during bootstrap"
        ) from error
    if stat.S_ISLNK(current.st_mode) or not _same_object(expected, current):
        raise EvidenceRootBootstrapError(
            "bootstrap_race_detected", f"{label} changed during bootstrap"
        )


def _cleanup_created_leaf(validation_fd: int, leaf_fd: int | None, leaf_name: str) -> None:
    if leaf_fd is not None:
        try:
            os.unlink(MARKER_FILENAME, dir_fd=leaf_fd)
        except OSError:
            pass
    if leaf_fd is None:
        return
    try:
        current = os.stat(leaf_name, dir_fd=validation_fd, follow_symlinks=False)
        if _same_object(current, os.fstat(leaf_fd)):
            os.rmdir(leaf_name, dir_fd=validation_fd)
    except OSError:
        pass


def prepare_evidence_root(
    project_root: str | Path,
    identity_value: Mapping[str, Any],
) -> EvidenceRootBootstrapResult:
    """Prepare one deterministic task leaf under an existing validation parent."""

    identity = normalize_identity(identity_value)
    leaf_name = evidence_leaf_name(identity["task_id"])
    canonical_project = _canonical_project_root(project_root)
    docs_root = canonical_project / "docs"
    validation_root = docs_root / "validation"
    project_details = _existing_plain_directory(canonical_project, label="project_root")
    docs_details = _existing_plain_directory(docs_root, label="docs_parent")
    validation_details = _existing_plain_directory(validation_root, label="validation_parent")

    try:
        validation_root.resolve(strict=True).relative_to(canonical_project)
    except (OSError, ValueError) as error:
        raise EvidenceRootBootstrapError(
            "bootstrap_validation_parent_escape",
            "docs/validation must resolve inside project_root",
        ) from error

    project_fd = _open_verified_directory(canonical_project, project_details, label="project_root")
    docs_fd: int | None = None
    validation_fd: int | None = None
    leaf_fd: int | None = None
    created = False
    try:
        try:
            docs_fd = os.open("docs", _directory_open_flags(), dir_fd=project_fd)
            validation_fd = os.open("validation", _directory_open_flags(), dir_fd=docs_fd)
        except OSError as error:
            raise EvidenceRootBootstrapError(
                "bootstrap_race_detected", "docs/validation changed before creation"
            ) from error
        if not _same_object(docs_details, os.fstat(docs_fd)) or not _same_object(
            validation_details, os.fstat(validation_fd)
        ):
            raise EvidenceRootBootstrapError(
                "bootstrap_race_detected", "docs/validation changed while opening"
            )

        expected_marker = _marker_payload(identity, leaf_name)
        try:
            existing = os.stat(leaf_name, dir_fd=validation_fd, follow_symlinks=False)
        except FileNotFoundError:
            existing = None
        if existing is None:
            try:
                os.mkdir(leaf_name, mode=0o755, dir_fd=validation_fd)
            except FileExistsError as error:
                raise EvidenceRootBootstrapError(
                    "bootstrap_race_detected", "evidence root appeared during creation"
                ) from error
            except OSError as error:
                raise EvidenceRootBootstrapError(
                    "bootstrap_create_failed", "cannot create evidence root task leaf"
                ) from error
            created = True
            leaf_fd = _open_leaf(validation_fd, leaf_name)
            _write_new_marker(leaf_fd, _marker_bytes(identity, leaf_name))
            os.fsync(leaf_fd)
            os.fsync(validation_fd)
        else:
            if stat.S_ISLNK(existing.st_mode):
                raise EvidenceRootBootstrapError(
                    "bootstrap_leaf_symlink", "evidence root must not be a symbolic link"
                )
            if not stat.S_ISDIR(existing.st_mode):
                raise EvidenceRootBootstrapError(
                    "bootstrap_leaf_not_directory", "evidence root must be a directory"
                )
            leaf_fd = _open_leaf(validation_fd, leaf_name)
            if not _same_object(existing, os.fstat(leaf_fd)):
                raise EvidenceRootBootstrapError(
                    "bootstrap_race_detected", "evidence root changed while opening"
                )
            _read_existing_marker(leaf_fd, expected_marker)

        _assert_directory_unchanged(canonical_project, project_details, label="project_root")
        _assert_directory_unchanged(docs_root, docs_details, label="docs_parent")
        _assert_directory_unchanged(validation_root, validation_details, label="validation_parent")
        evidence_root = validation_root / leaf_name
        leaf_details = evidence_root.lstat()
        if stat.S_ISLNK(leaf_details.st_mode) or not _same_object(leaf_details, os.fstat(leaf_fd)):
            raise EvidenceRootBootstrapError(
                "bootstrap_race_detected", "evidence root changed after creation"
            )
        resolved_evidence = evidence_root.resolve(strict=True)
        if resolved_evidence.parent != validation_root.resolve(strict=True):
            raise EvidenceRootBootstrapError(
                "bootstrap_leaf_escape", "evidence root must be a direct child of docs/validation"
            )
        return EvidenceRootBootstrapResult(
            canonical_project,
            validation_root.resolve(strict=True),
            resolved_evidence,
            identity,
            created,
        )
    except EvidenceRootBootstrapError:
        if created and validation_fd is not None:
            _cleanup_created_leaf(validation_fd, leaf_fd, leaf_name)
        raise
    except Exception as error:
        if created and validation_fd is not None:
            _cleanup_created_leaf(validation_fd, leaf_fd, leaf_name)
        raise EvidenceRootBootstrapError(
            "bootstrap_unknown_failure", "evidence root bootstrap failed closed"
        ) from error
    finally:
        if leaf_fd is not None:
            os.close(leaf_fd)
        if validation_fd is not None:
            os.close(validation_fd)
        if docs_fd is not None:
            os.close(docs_fd)
        os.close(project_fd)


def _parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project-root", required=True)
    parser.add_argument("--task-id", required=True)
    parser.add_argument("--acceptance-target-id", required=True)
    parser.add_argument("--authorization-revision", required=True)
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    arguments = _parser().parse_args(argv)
    identity = {
        "task_id": arguments.task_id,
        "acceptance_target_id": arguments.acceptance_target_id,
        "authorization_revision": arguments.authorization_revision,
    }
    try:
        result = prepare_evidence_root(arguments.project_root, identity)
    except EvidenceRootBootstrapError as error:
        print(json.dumps({"prepared": False, "reason": error.code, "message": str(error)}, sort_keys=True), file=sys.stderr)
        return CLI_FAILURE_EXIT
    print(json.dumps({
        "prepared": True,
        "reason": "ok",
        "created": result.created,
        "project_root": str(result.project_root),
        "validation_root": str(result.validation_root),
        "evidence_root": str(result.evidence_root),
        "identity": result.identity,
    }, ensure_ascii=False, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

