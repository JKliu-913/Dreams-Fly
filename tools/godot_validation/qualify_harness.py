#!/usr/bin/env python3
"""Fail-closed qualification for a minimal Godot validation harness."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tempfile
import time
from typing import Any, Mapping

import lint_harness_signal_observers as signal_observer_lint
import capture_cold_import as cold_import
import output_layout
import engine_identity


ERROR_MARKERS: tuple[str, ...] = (
    "Parse Error",
    "SCRIPT ERROR",
    "freed-object",
    "ObjectDB leak",
    "HARNESS_FATAL",
)
RESULT_FILENAME = "qualification_result.json"
LOG_FILENAME = "stdout_stderr.log"
LINT_REPORT_FILENAME = "signal_observer_lint.json"
LEGACY_VERSION_FIELD = "expected_" + "godot_version"
AUTHORIZED_SPEC_FILENAME = "harness_qualification_pre_spec.json"
EVIDENCE_MARKER_FILENAME = ".evidence-root-identity.json"
AUTHORIZED_REQUIRED_FIELDS: tuple[str, ...] = (
    "authorization",
    "authorization_key",
    "evidence_root",
    "canonical_baseline",
    "candidate_head",
    "authorization_route",
    "cold_import_spec_sha256",
    "cold_import_result_sha256",
    "environment_result_sha256",
    "execution_tool_hashes",
)


class SpecError(ValueError):
    """Raised when the machine-readable command specification is invalid."""


def _normalized_route_key(value: object) -> str:
    if not isinstance(value, str):
        return ""
    return "".join(character for character in value.casefold() if character.isalnum())


def _reject_execution_tool_aliases(route: Mapping[str, Any]) -> None:
    """Reject near-name fields instead of silently treating them as compatibility aliases."""

    exact_containers = {"qualification", "shared_qualification"}
    container_names = {_normalized_route_key(value) for value in exact_containers}
    for key in route:
        normalized = _normalized_route_key(key)
        if normalized in container_names and key not in exact_containers:
            raise SpecError("qualification_tool_list_unknown_alias")
        if "executiontool" in normalized:
            raise SpecError("qualification_tool_list_unknown_alias")
    for container_name in exact_containers:
        container = route.get(container_name)
        if not isinstance(container, Mapping):
            continue
        for key in container:
            if "executiontool" in _normalized_route_key(key) and key != "execution_tools":
                raise SpecError("qualification_tool_list_unknown_alias")


def _validated_execution_tool_list(value: Any) -> tuple[str, ...]:
    if not isinstance(value, list):
        raise SpecError("qualification_tool_list_invalid_type")
    if not value:
        raise SpecError("qualification_tool_list_empty")
    if not all(type(item) is str and bool(item) for item in value):
        raise SpecError("qualification_tool_list_invalid_item")
    if len(set(value)) != len(value):
        raise SpecError("qualification_tool_list_duplicate")
    return tuple(value)


def resolve_qualification_execution_tools(route: Mapping[str, Any]) -> tuple[str, ...]:
    """Resolve legacy and shared qualification tool fields to one strict result."""

    if not isinstance(route, Mapping):
        raise SpecError("qualification_route_invalid")
    _reject_execution_tool_aliases(route)
    values: list[tuple[str, ...]] = []
    for container_name in ("qualification", "shared_qualification"):
        container = route.get(container_name)
        if container is None:
            continue
        if not isinstance(container, Mapping):
            raise SpecError("qualification_tool_list_container_invalid")
        if "execution_tools" in container:
            values.append(_validated_execution_tool_list(container["execution_tools"]))
    if not values:
        raise SpecError("qualification_tool_list_missing")
    if len(values) == 2 and values[0] != values[1]:
        raise SpecError("qualification_tool_list_conflict")
    return values[0]


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def write_json_atomic(path: Path, value: dict[str, Any]) -> None:
    with tempfile.NamedTemporaryFile(
        "w", encoding="utf-8", dir=path.parent, delete=False
    ) as temporary:
        json.dump(value, temporary, ensure_ascii=False, indent=2, sort_keys=True)
        temporary.write("\n")
        temporary_path = Path(temporary.name)
    os.replace(temporary_path, path)


def require_absolute_existing(path_text: str, label: str) -> Path:
    path = Path(path_text)
    if not path.is_absolute() or not path.exists():
        raise SpecError(f"{label} must be an existing absolute path")
    return path


def file_identity(path: Path) -> dict[str, str]:
    return {
        "resolved_path": str(path.resolve()),
        "sha256": sha256_file(path),
    }


def _relative_project_file(path: Path, project_root: Path, label: str) -> str:
    resolved = path.resolve()
    try:
        relative = resolved.relative_to(project_root)
    except ValueError as error:
        raise SpecError(f"{label} must be inside the project root") from error
    if not resolved.is_file():
        raise SpecError(f"{label} must be a file")
    return relative.as_posix()


def validate_environment_preflight(
    spec: dict[str, Any], *, allow_isolated_fixture: bool = False
) -> dict[str, Any]:
    """Verify cold-import evidence before a project load can be launched."""
    if spec.get("isolated_fixture") is True and allow_isolated_fixture:
        return {"mode": "isolated_fixture"}
    if spec.get("isolated_fixture") is True:
        raise SpecError("environment_isolated_fixture_cli_forbidden")
    environment = spec.get("environment_preflight")
    if not isinstance(environment, dict):
        raise SpecError("environment_preflight is required for project qualification")
    if set(environment) != {"cold_import_spec", "cold_import_result"}:
        raise SpecError("environment_preflight must contain cold_import_spec and cold_import_result")
    cold_spec_path = require_absolute_existing(environment["cold_import_spec"], "cold_import_spec")
    cold_result_path = require_absolute_existing(environment["cold_import_result"], "cold_import_result")
    if not cold_spec_path.is_file() or not cold_result_path.is_file():
        raise SpecError("environment_preflight paths must be files")
    try:
        cold_spec, _ = cold_import.read_and_normalize_spec(cold_spec_path)
    except cold_import.ContractError as error:
        raise SpecError(f"cold import specification is invalid: {error.code}") from error
    project_root = Path(spec["cwd"]).resolve()
    if cold_spec["project_root"] != str(project_root):
        raise SpecError("environment_project_root_mismatch")
    if cold_spec["project_baseline"] != spec["project_baseline"]:
        raise SpecError("environment_project_baseline_mismatch")
    if file_identity(Path(cold_spec["godot_executable"])) != file_identity(Path(spec["godot_executable"])):
        raise SpecError("environment_godot_identity_mismatch")
    if cold_spec["engine_identity_lock"]["lock_sha256"] != engine_identity.read_lock()["lock_sha256"]:
        raise SpecError("environment_engine_identity_lock_mismatch")
    argv = spec["argv"]
    try:
        path_index = argv.index("--path")
        command_project_root = Path(argv[path_index + 1]).resolve()
    except (ValueError, IndexError):
        raise SpecError("environment_argv_project_root_missing") from None
    if command_project_root != project_root:
        raise SpecError("environment_argv_project_root_mismatch")
    covered = {item["relative_path"] for item in cold_spec["tracked_products"]}
    for field in ("harness_sources", "declared_dependencies"):
        for source_text in spec[field]:
            relative = _relative_project_file(Path(source_text), project_root, field)
            if relative not in covered:
                raise SpecError(f"environment_tracked_product_missing:{relative}")
    verification, verification_code = cold_import.verify_result(cold_spec_path, cold_result_path)
    if verification_code != 0:
        details = ",".join(verification.get("failure_codes", []))
        raise SpecError("environment_preflight_invalid:" + details)
    stored: Any = json.loads(cold_result_path.read_text(encoding="utf-8"))
    if not isinstance(stored, dict) or stored.get("qualified") is not True:
        raise SpecError("environment_stored_result_not_qualified")
    cache = stored.get("cache")
    if not isinstance(cache, dict) or not cache.get("exists") or not cache.get("nonempty"):
        raise SpecError("environment_cache_unavailable")
    cache_path = project_root / ".godot" / "global_script_class_cache.cfg"
    if not cache_path.is_file() or not cache_path.read_bytes():
        raise SpecError("environment_live_cache_missing")
    live_cache_sha = sha256_file(cache_path)
    if live_cache_sha != cache.get("sha256"):
        raise SpecError("environment_live_cache_hash_mismatch")
    live_mappings = cold_import.parse_global_class_cache(
        cache_path.read_text(encoding="utf-8", errors="replace")
    )
    for item in cold_spec["expected_global_classes"]:
        if live_mappings.get(item["class_name"]) != item["resource_path"]:
            raise SpecError("environment_live_cache_class_mismatch:" + item["class_name"])
    sidecars = cold_import.find_untracked_import_sidecars(project_root)
    if sidecars:
        raise SpecError("environment_live_sidecar:" + sidecars[0])
    return {
        "mode": "project",
        "cold_import_spec": str(cold_spec_path.resolve()),
        "cold_import_spec_sha256": sha256_file(cold_spec_path),
        "cold_import_result": str(cold_result_path.resolve()),
        "cold_import_result_sha256": sha256_file(cold_result_path),
        "cold_import_fingerprint_sha256": stored.get("fingerprint", {}).get("sha256"),
        "cache_sha256": live_cache_sha,
        "verification": verification,
    }


def validate_spec(spec: Any) -> dict[str, Any]:
    if not isinstance(spec, dict):
        raise SpecError("command spec must be a JSON object")
    spec = dict(spec)
    required = {
        "schema_version",
        "case_id",
        "cwd",
        "argv",
        "timeout_seconds",
        "terminal_marker",
        "godot_executable",
        "project_baseline",
        "harness_sources",
        "declared_dependencies",
    }
    missing = sorted(required.difference(spec))
    if missing:
        raise SpecError("missing required fields: " + ", ".join(missing))
    if spec["schema_version"] != 1:
        raise SpecError("schema_version must equal 1")
    if not isinstance(spec["case_id"], str) or not spec["case_id"].strip():
        raise SpecError("case_id must be a non-empty string")
    if not isinstance(spec["argv"], list) or not spec["argv"]:
        raise SpecError("argv must be a non-empty JSON array")
    if not all(isinstance(item, str) and item for item in spec["argv"]):
        raise SpecError("argv items must be non-empty strings")
    if not isinstance(spec["timeout_seconds"], (int, float)) or spec["timeout_seconds"] <= 0:
        raise SpecError("timeout_seconds must be positive")
    if not isinstance(spec["terminal_marker"], str) or not spec["terminal_marker"]:
        raise SpecError("terminal_marker must be a non-empty string")
    if LEGACY_VERSION_FIELD in spec:
        raise SpecError("legacy engine version field is forbidden")
    try:
        engine_identity.read_lock()
    except engine_identity.IdentityError as error:
        raise SpecError("engine identity lock invalid: %s" % error) from error
    if not isinstance(spec["project_baseline"], str) or not spec["project_baseline"]:
        raise SpecError("project_baseline must be a non-empty string")
    for field in ("harness_sources", "declared_dependencies"):
        if not isinstance(spec[field], list) or not all(isinstance(item, str) for item in spec[field]):
            raise SpecError(f"{field} must be a JSON string array")
        if len(set(spec[field])) != len(spec[field]):
            raise SpecError(f"{field} must not contain duplicates")
    if not spec["harness_sources"]:
        raise SpecError("harness_sources must not be empty")
    require_absolute_existing(spec["cwd"], "cwd")
    command_executable = require_absolute_existing(spec["argv"][0], "argv[0]")
    godot_executable = require_absolute_existing(spec["godot_executable"], "godot_executable")
    if file_identity(command_executable) != file_identity(godot_executable):
        raise SpecError("argv[0] must resolve and hash identically to godot_executable")
    for source_text in [*spec["harness_sources"], *spec["declared_dependencies"]]:
        source_path = require_absolute_existing(source_text, "fingerprint source")
        if not source_path.is_file():
            raise SpecError("fingerprint source must be a file")
    additional_logs = spec.get("additional_log_paths", [])
    if not isinstance(additional_logs, list) or not all(isinstance(item, str) for item in additional_logs):
        raise SpecError("additional_log_paths must be a JSON string array")
    if len(set(additional_logs)) != len(additional_logs):
        raise SpecError("additional_log_paths must not contain duplicates")
    for log_path in additional_logs:
        if not Path(log_path).is_absolute():
            raise SpecError("additional_log_paths entries must be absolute paths")
    spec["additional_log_paths"] = additional_logs
    isolated_fixture = spec.get("isolated_fixture", False)
    if not isinstance(isolated_fixture, bool):
        raise SpecError("isolated_fixture must be a boolean")
    spec["isolated_fixture"] = isolated_fixture
    if not isolated_fixture:
        environment = spec.get("environment_preflight")
        if not isinstance(environment, dict):
            raise SpecError("environment_preflight is required for project qualification")
    elif "environment_preflight" in spec and not isinstance(spec["environment_preflight"], dict):
        raise SpecError("environment_preflight must be an object when present")
    return spec


def read_spec(path: Path) -> dict[str, Any]:
    try:
        parsed: Any = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise SpecError(f"invalid JSON command spec: {error}") from error
    return validate_spec(parsed)


def validate_authorized_qualification_spec(
    spec: dict[str, Any],
    spec_path: Path,
    *,
    project_root_value: str,
    evidence_root_value: str,
) -> dict[str, Any]:
    """Validate the complete formal identity before reserving any stage path."""

    missing = [field for field in AUTHORIZED_REQUIRED_FIELDS if field not in spec]
    if missing:
        raise SpecError("authorized_spec_missing:" + ",".join(missing))
    project_root = require_absolute_existing(project_root_value, "project_root").resolve()
    evidence_root = require_absolute_existing(evidence_root_value, "evidence_root").resolve()
    if Path(spec["cwd"]).resolve() != project_root:
        raise SpecError("authorized_project_root_mismatch")
    if Path(str(spec["evidence_root"])).resolve() != evidence_root:
        raise SpecError("authorized_evidence_root_mismatch")
    validation_root = (project_root / "docs" / "validation").resolve()
    if evidence_root.parent != validation_root or evidence_root == validation_root:
        raise SpecError("authorized_evidence_root_escape")
    for path, label in (
        (project_root / "docs", "docs"),
        (project_root / "docs" / "validation", "validation"),
        (evidence_root, "evidence_root"),
    ):
        if path.is_symlink() or not path.is_dir():
            raise SpecError("authorized_path_unsafe:" + label)
    if spec_path.resolve() != evidence_root / AUTHORIZED_SPEC_FILENAME:
        raise SpecError("authorized_spec_path_mismatch")

    try:
        authorization = output_layout.authorization_identity(spec["authorization"])
    except output_layout.OutputLayoutError as error:
        raise SpecError(error.code) from error
    if authorization["stage"] != "harness_qualification":
        raise SpecError("authorized_stage_mismatch")
    if spec["authorization_key"] != output_layout.authorization_key(authorization):
        raise SpecError("authorized_key_mismatch")
    if spec.get("project_baseline") != spec.get("candidate_head"):
        raise SpecError("authorized_candidate_head_mismatch")
    for field in ("canonical_baseline", "candidate_head"):
        if not isinstance(spec.get(field), str) or not spec[field].strip():
            raise SpecError("authorized_identity_field_invalid:" + field)

    marker_path = evidence_root / EVIDENCE_MARKER_FILENAME
    try:
        marker: Any = json.loads(marker_path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as error:
        raise SpecError("authorized_evidence_marker_invalid") from error
    expected_base = {field: authorization[field] for field in output_layout.AUTHORIZATION_FIELDS[:-1]}
    expected_leaf = authorization["task_id"].lower().replace("-", "_")
    if (
        marker_path.is_symlink()
        or not isinstance(marker, dict)
        or set(marker) != {"schema_version", "identity", "leaf_name"}
        or marker.get("schema_version") != 1
        or marker.get("identity") != expected_base
        or marker.get("leaf_name") != expected_leaf
        or evidence_root.name != expected_leaf
    ):
        raise SpecError("authorized_evidence_marker_mismatch")

    route_binding = spec["authorization_route"]
    if not isinstance(route_binding, dict) or set(route_binding) != {
        "path", "sha256", "route_id", "identity_kind"
    }:
        raise SpecError("authorized_route_binding_invalid")
    route_path = Path(str(route_binding["path"]))
    if not route_path.is_absolute() or route_path.is_symlink() or not route_path.is_file():
        raise SpecError("authorized_route_path_invalid")
    try:
        route_path.resolve().relative_to(project_root)
    except ValueError as error:
        raise SpecError("authorized_route_escape") from error
    if sha256_file(route_path) != route_binding["sha256"]:
        raise SpecError("authorized_route_hash_mismatch")
    try:
        route: Any = json.loads(route_path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as error:
        raise SpecError("authorized_route_invalid") from error
    if not isinstance(route, dict) or route.get("route_id") != route_binding["route_id"]:
        raise SpecError("authorized_route_invalid")
    matches: list[dict[str, Any]] = []
    identities = route.get("authorization_identities")
    if not isinstance(identities, list):
        raise SpecError("authorized_route_invalid")
    for identity in identities:
        if not isinstance(identity, dict):
            continue
        base = {field: str(identity.get(field, "")) for field in expected_base}
        if base == expected_base:
            matches.append(identity)
    if (
        len(matches) != 1
        or matches[0].get("kind") != route_binding["identity_kind"]
        or authorization["stage"] not in matches[0].get("allowed_stages", [])
    ):
        raise SpecError("authorized_route_identity_mismatch")

    tools = resolve_qualification_execution_tools(route)
    stored_hashes = spec["execution_tool_hashes"]
    if (
        not isinstance(stored_hashes, dict)
        or set(stored_hashes) != set(tools)
    ):
        raise SpecError("authorized_tool_hashes_invalid")
    for relative in tools:
        path = project_root / relative
        if path.is_symlink() or not path.is_file() or sha256_file(path) != stored_hashes[relative]:
            raise SpecError("authorized_tool_hash_mismatch:" + relative)

    environment = spec.get("environment_preflight")
    if not isinstance(environment, dict):
        raise SpecError("authorized_environment_missing")
    cold_spec = Path(str(environment.get("cold_import_spec", "")))
    cold_result = Path(str(environment.get("cold_import_result", "")))
    for path in (cold_spec, cold_result):
        if not path.is_absolute() or path.is_symlink() or not path.is_file():
            raise SpecError("authorized_environment_path_invalid")
        try:
            path.resolve().relative_to(evidence_root)
        except ValueError as error:
            raise SpecError("authorized_environment_path_escape") from error
    if (
        sha256_file(cold_spec) != spec["cold_import_spec_sha256"]
        or sha256_file(cold_result) != spec["cold_import_result_sha256"]
        or sha256_file(cold_result) != spec["environment_result_sha256"]
    ):
        raise SpecError("authorized_environment_hash_mismatch")
    return authorization


def build_fingerprint(
    spec: dict[str, Any],
    spec_path: Path,
    lint_report: dict[str, Any] | None = None,
) -> dict[str, Any]:
    if lint_report is None:
        lint_report = signal_observer_lint.lint_spec(spec)
    executable = Path(spec["godot_executable"])
    try:
        identity = engine_identity.verify(str(executable), cwd=Path(spec["cwd"]))
    except engine_identity.IdentityError as error:
        raise SpecError("engine identity verification failed: %s" % error) from error
    paths = [Path(item) for item in [*spec["harness_sources"], *spec["declared_dependencies"]]]
    lint_implementation = Path(signal_observer_lint.__file__).resolve()
    return {
        "godot_executable": str(executable.resolve()),
        "godot_executable_sha256": file_identity(executable)["sha256"],
        "argv0": str(Path(spec["argv"][0]).resolve()),
        "argv0_sha256": file_identity(Path(spec["argv"][0]))["sha256"],
        "engine_identity": identity,
        "identity_matches": identity["version_matches"] and identity["binary_matches"],
        "project_baseline": spec["project_baseline"],
        "command_spec_sha256": sha256_file(spec_path),
        "sources": [{"path": str(path), "sha256": sha256_file(path)} for path in paths],
        "environment_preflight": spec.get("environment_preflight"),
        "signal_observer_static_gate": {
            "implementation_path": str(lint_implementation),
            "implementation_sha256": sha256_file(lint_implementation),
            "report_schema_version": signal_observer_lint.REPORT_SCHEMA_VERSION,
            "policy_version": signal_observer_lint.POLICY_VERSION,
            "harness_sources": [
                {"path": str(Path(item).resolve()), "sha256": sha256_file(Path(item))}
                for item in spec["harness_sources"]
            ],
            "scan_digest": lint_report["scan_digest"],
        },
        "platform": platform.platform(),
        "python_executable": sys.executable,
        "python_version": sys.version,
    }


def evaluate_qualification(
    *,
    return_code: int | None,
    timed_out: bool,
    launch_error: str | None,
    combined_log: str | None,
    terminal_marker: str,
    fingerprint: dict[str, Any],
    additional_log_failures: tuple[str, ...] = (),
    preflight_failures: tuple[str, ...] = (),
) -> dict[str, Any]:
    marker_counts = {marker: (combined_log.count(marker) if combined_log is not None else 0) for marker in ERROR_MARKERS}
    terminal_count = combined_log.count(terminal_marker) if combined_log is not None else 0
    failures: list[str] = []
    failures.extend(preflight_failures)
    if launch_error is not None:
        failures.append("launch_exception")
    if timed_out:
        failures.append("timeout")
    if return_code != 0:
        failures.append("nonzero_exit")
    if combined_log is None:
        failures.append("log_missing")
    if not fingerprint.get("identity_matches", False):
        failures.append("godot_engine_identity_mismatch")
    if terminal_count != 1:
        failures.append("terminal_marker_count_%d" % terminal_count)
    failures.extend(additional_log_failures)
    for marker, count in marker_counts.items():
        if count != 0:
            failures.append("failure_marker_%s_%d" % (marker.replace(" ", "_"), count))
    return {
        "qualified": not failures,
        "failures": failures,
        "return_code": return_code,
        "timed_out": timed_out,
        "launch_error": launch_error,
        "terminal_marker": terminal_marker,
        "terminal_marker_count": terminal_count,
        "failure_marker_counts": marker_counts,
        "fingerprint": fingerprint,
    }


def copy_and_scan_additional_logs(
    spec: dict[str, Any], output_dir: Path
) -> tuple[str, list[dict[str, Any]], tuple[str, ...]]:
    scan_parts: list[str] = []
    records: list[dict[str, Any]] = []
    failures: list[str] = []
    declared_paths: list[str] = spec["additional_log_paths"]
    if declared_paths:
        (output_dir / "additional_logs").mkdir(exist_ok=False)
    for index, declared_text in enumerate(declared_paths):
        declared = Path(declared_text)
        record: dict[str, Any] = {"declared_path": str(declared)}
        if not declared.is_file():
            record["status"] = "missing"
            records.append(record)
            failures.append("additional_log_missing_%d" % index)
            continue
        copied = output_dir / "additional_logs" / ("%02d_" % index + declared.name)
        try:
            shutil.copyfile(declared, copied)
            declared_sha = sha256_file(declared)
            copied_sha = sha256_file(copied)
            record.update({
                "status": "copied",
                "copied_path": str(copied.relative_to(output_dir)),
                "declared_sha256": declared_sha,
                "copied_sha256": copied_sha,
            })
            if declared_sha != copied_sha:
                failures.append("additional_log_hash_mismatch_%d" % index)
            scan_parts.append(copied.read_text(encoding="utf-8", errors="replace"))
        except OSError as error:
            record.update({"status": "copy_error", "error": repr(error)})
            failures.append("additional_log_copy_error_%d" % index)
        records.append(record)
    return "\n".join(scan_parts), records, tuple(failures)


def _verify_result(
    spec_path: Path,
    result_path: Path,
    *,
    allow_isolated_fixture: bool = False,
) -> int:
    """Verify a stored result; isolated fixtures are test-internal only."""
    spec = read_spec(spec_path)
    try:
        result: Any = json.loads(result_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise SpecError("invalid qualification result: %r" % error) from error
    if not isinstance(result, dict):
        raise SpecError("qualification result must be a JSON object")
    authorized_failures: list[str] = []
    if any(field in spec for field in AUTHORIZED_REQUIRED_FIELDS):
        try:
            authorization = validate_authorized_qualification_spec(
                spec,
                spec_path,
                project_root_value=spec["cwd"],
                evidence_root_value=spec["evidence_root"],
            )
        except SpecError as error:
            authorized_failures.append("authorized_spec_invalid:" + str(error))
        else:
            expected_values = {
                "authorization": authorization,
                "authorization_key": output_layout.authorization_key(authorization),
                "canonical_baseline": spec["canonical_baseline"],
                "candidate_head": spec["candidate_head"],
                "cold_import_spec_sha256": spec["cold_import_spec_sha256"],
                "cold_import_result_sha256": spec["cold_import_result_sha256"],
                "environment_result_sha256": spec["environment_result_sha256"],
                "execution_tool_hashes": spec["execution_tool_hashes"],
                "stage_terminal_state": "completed",
            }
            for field, expected in expected_values.items():
                if result.get(field) != expected:
                    authorized_failures.append("authorized_result_mismatch:" + field)
            if result.get("godot_project_process_count") != result.get("project_load_process_count"):
                authorized_failures.append("authorized_result_mismatch:godot_project_process_count")
            if result.get("failure_classification") not in {
                "none", "environment_defect", "harness_defect"
            }:
                authorized_failures.append("authorized_result_mismatch:failure_classification")
            evidence_root = Path(spec["evidence_root"])
            key = output_layout.authorization_key(authorization)
            record_path = evidence_root / "authorization" / f"{key}.json"
            try:
                record: Any = json.loads(record_path.read_text(encoding="utf-8"))
            except (OSError, UnicodeDecodeError, json.JSONDecodeError):
                record = None
            history = record.get("history") if isinstance(record, dict) else None
            terminal = history[-1] if isinstance(history, list) and history else None
            if (
                not isinstance(record, dict)
                or record.get("state") != "completed"
                or not isinstance(terminal, dict)
                or terminal.get("state") != "completed"
                or terminal.get("result_sha256") != sha256_file(result_path)
            ):
                authorized_failures.append("authorized_stage_record_mismatch")
    try:
        spec["environment_preflight"] = validate_environment_preflight(
            spec, allow_isolated_fixture=allow_isolated_fixture
        )
    except SpecError as error:
        print(json.dumps({"verified": False, "failures": [str(error)]}, ensure_ascii=False))
        return 1
    current_lint = signal_observer_lint.lint_spec(spec)
    current_fingerprint = build_fingerprint(spec, spec_path, current_lint)
    failures: list[str] = list(authorized_failures)
    if result.get("qualified") is not True:
        failures.append("stored_result_not_qualified")
    if result.get("fingerprint") != current_fingerprint:
        failures.append("fingerprint_mismatch")
    if current_lint.get("passed") is not True:
        failures.append("current_signal_observer_lint_failed")
    lint_metadata = result.get("signal_observer_lint")
    if not isinstance(lint_metadata, dict):
        failures.append("stored_signal_observer_lint_metadata_missing")
    else:
        lint_path_text = lint_metadata.get("report_path")
        lint_sha = lint_metadata.get("report_sha256")
        if not isinstance(lint_path_text, str) or not isinstance(lint_sha, str):
            failures.append("stored_signal_observer_lint_metadata_invalid")
        else:
            lint_path = result_path.parent / lint_path_text
            if not lint_path.is_file() or sha256_file(lint_path) != lint_sha:
                failures.append("stored_signal_observer_lint_report_mismatch")
            else:
                try:
                    stored_lint: Any = json.loads(lint_path.read_text(encoding="utf-8"))
                except (OSError, json.JSONDecodeError):
                    stored_lint = None
                if stored_lint != current_lint:
                    failures.append("stored_signal_observer_lint_content_mismatch")
    raw_log = result.get("raw_log")
    raw_log_sha = result.get("raw_log_sha256")
    if not isinstance(raw_log, str) or not isinstance(raw_log_sha, str):
        failures.append("stored_raw_log_metadata_missing")
    else:
        raw_log_path = result_path.parent / raw_log
        if not raw_log_path.is_file() or sha256_file(raw_log_path) != raw_log_sha:
            failures.append("stored_raw_log_mismatch")
    additional_logs = result.get("additional_logs", [])
    if not isinstance(additional_logs, list):
        failures.append("stored_additional_logs_invalid")
    else:
        for index, record in enumerate(additional_logs):
            if not isinstance(record, dict) or record.get("status") != "copied":
                failures.append("stored_additional_log_invalid_%d" % index)
                continue
            copied_path = record.get("copied_path")
            copied_sha = record.get("copied_sha256")
            if not isinstance(copied_path, str) or not isinstance(copied_sha, str):
                failures.append("stored_additional_log_metadata_missing_%d" % index)
                continue
            archived = result_path.parent / copied_path
            if not archived.is_file() or sha256_file(archived) != copied_sha:
                failures.append("stored_additional_log_mismatch_%d" % index)
    verification = {
        "verified": not failures,
        "failures": failures,
        "result_path": str(result_path),
        "current_fingerprint": current_fingerprint,
    }
    print(json.dumps(verification, ensure_ascii=False, indent=2, sort_keys=True))
    return 0 if verification["verified"] else 1


def verify_result(spec_path: Path, result_path: Path) -> int:
    """Verify a production qualification result without fixture bypasses."""
    return _verify_result(spec_path, result_path)


def _preflight_failure(
    output_dir: Path, spec_path: Path, error: SpecError, spec: dict[str, Any] | None = None
) -> int:
    message = str(error)
    code = message.split(":", 1)[0] if message.startswith("environment_") else "spec_invalid"
    primary_log = "HARNESS_FATAL: %s\n" % message
    (output_dir / LOG_FILENAME).write_text(primary_log, encoding="utf-8")
    effective: dict[str, Any] = {
        "valid": False,
        "failure_code": code,
        "message": message,
    }
    if spec is not None:
        effective["environment_preflight"] = spec.get("environment_preflight")
    write_json_atomic(output_dir / "effective_command_spec.json", effective)
    result = {
        "qualified": False,
        "failures": [code],
        "failure_code": code,
        "failure_message": message,
        "return_code": None,
        "timed_out": False,
        "launch_error": None,
        "terminal_marker": spec.get("terminal_marker", "") if spec else "",
        "terminal_marker_count": 0,
        "failure_marker_counts": {marker: primary_log.count(marker) for marker in ERROR_MARKERS},
        "fingerprint": {},
        "raw_log": LOG_FILENAME,
        "raw_log_sha256": sha256_file(output_dir / LOG_FILENAME),
        "additional_logs": [],
        "metadata_probe_count": 0,
        "project_load_process_count": 0,
        "environment_preflight": effective.get("environment_preflight"),
    }
    write_json_atomic(output_dir / RESULT_FILENAME, result)
    return 1


def qualify(
    spec_path: Path,
    output_dir: Path,
    *,
    allow_isolated_fixture: bool = False,
    output_dir_ready: bool = False,
) -> int:
    if output_dir.exists():
        if not output_dir_ready:
            raise SpecError("output_dir must not already exist")
    else:
        output_dir.mkdir(parents=True, exist_ok=False)
    try:
        spec = read_spec(spec_path)
    except SpecError as error:
        return _preflight_failure(output_dir, spec_path, error)
    write_json_atomic(output_dir / "effective_command_spec.json", spec)
    try:
        spec["environment_preflight"] = validate_environment_preflight(
            spec, allow_isolated_fixture=allow_isolated_fixture
        )
    except SpecError as error:
        return _preflight_failure(output_dir, spec_path, error, spec)
    write_json_atomic(output_dir / "effective_command_spec.json", spec)
    lint_report = signal_observer_lint.lint_spec(spec)
    lint_report_path = output_dir / LINT_REPORT_FILENAME
    write_json_atomic(lint_report_path, lint_report)
    fingerprint = build_fingerprint(spec, spec_path, lint_report)
    started = time.monotonic()
    return_code: int | None = None
    timed_out = False
    launch_error: str | None = None
    combined_log: str | None = None
    project_load_process_count = 0
    preflight_failures: tuple[str, ...] = ()
    if lint_report["passed"]:
        try:
            project_load_process_count = 1
            completed = subprocess.run(
                spec["argv"],
                cwd=spec["cwd"],
                shell=False,
                capture_output=True,
                text=True,
                timeout=spec["timeout_seconds"],
                check=False,
            )
            return_code = completed.returncode
            combined_log = completed.stdout + completed.stderr
        except subprocess.TimeoutExpired as error:
            timed_out = True
            stdout = error.stdout if isinstance(error.stdout, str) else ""
            stderr = error.stderr if isinstance(error.stderr, str) else ""
            combined_log = stdout + stderr
        except OSError as error:
            launch_error = repr(error)
            combined_log = launch_error
    else:
        preflight_failures = ("signal_observer_lint_failed",)
        combined_log = "HARNESS_FATAL: signal observer static gate failed before project load\n"
    primary_log = combined_log if combined_log is not None else ""
    (output_dir / LOG_FILENAME).write_text(primary_log, encoding="utf-8")
    additional_scan, additional_logs, additional_failures = copy_and_scan_additional_logs(spec, output_dir)
    result = evaluate_qualification(
        return_code=return_code,
        timed_out=timed_out,
        launch_error=launch_error,
        combined_log=primary_log + ("\n" + additional_scan if additional_scan else ""),
        terminal_marker=spec["terminal_marker"],
        fingerprint=fingerprint,
        additional_log_failures=additional_failures,
        preflight_failures=preflight_failures,
    )
    result["duration_ms"] = round((time.monotonic() - started) * 1000)
    result["raw_log"] = LOG_FILENAME
    result["raw_log_sha256"] = sha256_file(output_dir / LOG_FILENAME)
    result["additional_logs"] = additional_logs
    result["environment_preflight"] = spec["environment_preflight"]
    result["metadata_probe_count"] = 1
    result["project_load_process_count"] = project_load_process_count
    result["signal_observer_lint"] = {
        "report_path": LINT_REPORT_FILENAME,
        "report_sha256": sha256_file(lint_report_path),
        "passed": lint_report["passed"],
        "hit_count": lint_report["hit_count"],
        "error_count": lint_report["error_count"],
        "scan_digest": lint_report["scan_digest"],
    }
    write_json_atomic(output_dir / RESULT_FILENAME, result)
    return 0 if result["qualified"] else 1


def qualify_with_layout(
    spec_path: Path,
    *,
    project_root: str,
    evidence_root: str,
    run_id: str,
) -> int:
    """Run one formally authorized qualification after complete pre-validation."""
    specification = read_spec(spec_path)
    authorization = validate_authorized_qualification_spec(
        specification,
        spec_path,
        project_root_value=project_root,
        evidence_root_value=evidence_root,
    )
    # The real cold-import result, live cache, source coverage, engine identity,
    # and sidecar closure are prerequisites, not effects of stage reservation.
    validate_environment_preflight(specification)
    submitted_spec_sha256 = sha256_file(spec_path)
    layout = output_layout.reserve_authorized_run_layout(
        project_root, evidence_root, authorization, run_id=run_id
    )
    try:
        output_layout.update_stage_record(layout, "started", spec_sha256=submitted_spec_sha256)
        if sha256_file(spec_path) != submitted_spec_sha256:
            return_code = _preflight_failure(
                layout.output_dir, spec_path, SpecError("authorized_spec_changed_after_reservation")
            )
        else:
            return_code = qualify(spec_path, layout.output_dir, output_dir_ready=True)
        result_path = layout.output_dir / RESULT_FILENAME
        result = json.loads(result_path.read_text(encoding="utf-8"))
        if not isinstance(result, dict):
            raise SpecError("authorized_result_invalid")
        fingerprint = result.get("fingerprint")
        engine = fingerprint.get("engine_identity") if isinstance(fingerprint, dict) else None
        failures = result.get("failures", [])
        failure_code = result.get("failure_code", "")
        if result.get("qualified") is True:
            failure_classification = "none"
        elif isinstance(failure_code, str) and failure_code.startswith("environment_"):
            failure_classification = "environment_defect"
        else:
            failure_classification = "harness_defect"
        result.update({
            "authorization": authorization,
            "authorization_key": layout.authorization_key,
            "canonical_baseline": specification["canonical_baseline"],
            "candidate_head": specification["candidate_head"],
            "cold_import_spec_sha256": specification["cold_import_spec_sha256"],
            "cold_import_result_sha256": specification["cold_import_result_sha256"],
            "engine_identity": engine if isinstance(engine, dict) else {},
            "environment_result_sha256": specification["environment_result_sha256"],
            "execution_tool_hashes": specification["execution_tool_hashes"],
            "godot_project_process_count": int(result.get("project_load_process_count", 0)),
            "stage_terminal_state": "completed",
            "failure_classification": failure_classification,
            "authorization_route": specification["authorization_route"],
        })
        if not isinstance(failures, list):
            result["failures"] = ["authorized_result_failures_invalid"]
            result["qualified"] = False
            return_code = 1
        write_json_atomic(result_path, result)
        outcome = "qualified" if result.get("qualified") is True and return_code == 0 else "failed"
        output_layout.complete_stage(
            layout,
            outcome,
            result_path=str(result_path),
            result_sha256=sha256_file(result_path),
            godot_project_process_count=result["godot_project_process_count"],
        )
        return return_code
    except Exception as error:
        result_path = layout.output_dir / RESULT_FILENAME
        if not result_path.exists():
            _preflight_failure(
                layout.output_dir,
                spec_path,
                SpecError("internal_error: %s: %s" % (type(error).__name__, error)),
                specification,
            )
        try:
            result = json.loads(result_path.read_text(encoding="utf-8"))
            if isinstance(result, dict):
                result.update({
                    "authorization": authorization,
                    "authorization_key": layout.authorization_key,
                    "canonical_baseline": specification["canonical_baseline"],
                    "candidate_head": specification["candidate_head"],
                    "cold_import_spec_sha256": specification["cold_import_spec_sha256"],
                    "cold_import_result_sha256": specification["cold_import_result_sha256"],
                    "engine_identity": {},
                    "environment_result_sha256": specification["environment_result_sha256"],
                    "execution_tool_hashes": specification["execution_tool_hashes"],
                    "godot_project_process_count": int(result.get("project_load_process_count", 0)),
                    "stage_terminal_state": "completed",
                    "failure_classification": "harness_defect",
                    "authorization_route": specification["authorization_route"],
                })
                write_json_atomic(result_path, result)
            if output_layout.read_stage_record(layout)["state"] != "completed":
                output_layout.complete_stage(
                    layout,
                    "exception",
                    error=f"{type(error).__name__}: {error}",
                    result_path=str(result_path),
                    result_sha256=sha256_file(result_path),
                    godot_project_process_count=int(result.get("project_load_process_count", 0)) if isinstance(result, dict) else 0,
                )
        except Exception:
            pass
        return 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--spec", required=True, type=Path)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--run-id")
    mode.add_argument("--verify-result", type=Path)
    parser.add_argument("--project-root")
    parser.add_argument("--evidence-root")
    args = parser.parse_args()
    try:
        if args.run_id is not None:
            if args.project_root is None or args.evidence_root is None:
                print(json.dumps({
                    "qualified": False,
                    "failures": ["layout_arguments_missing"],
                    "project_load_process_count": 0,
                    "layout_created": False,
                }, ensure_ascii=False, sort_keys=True), file=sys.stderr)
                return 125
            try:
                return qualify_with_layout(
                    args.spec.resolve(),
                    project_root=args.project_root,
                    evidence_root=args.evidence_root,
                    run_id=args.run_id,
                )
            except output_layout.OutputLayoutError as error:
                print(json.dumps(
                    output_layout.failure_payload(error, process_count_field="project_load_process_count"),
                    ensure_ascii=False,
                    sort_keys=True,
                ), file=sys.stderr)
                return 125
        return verify_result(args.spec.resolve(), args.verify_result.resolve())
    except SpecError as error:
        print("HARNESS_FATAL: %s" % error, file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())

