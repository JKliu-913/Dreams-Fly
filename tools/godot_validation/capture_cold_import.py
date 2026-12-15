#!/usr/bin/env python3
"""Fail-closed, evidence-preserving Godot cold-import collector.

The collector accepts one JSON command specification.  It validates every
project-relative input before launching Godot, executes only the fixed import
command, and writes stable evidence even when preflight fails.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import platform
import re
import subprocess
import sys
import tempfile
import time
from typing import Any

import output_layout
import engine_identity


SCHEMA_VERSION = 1
POLICY_VERSION = "cold-import-contract-v1"
RESULT_FILENAME = "cold_import_result.json"
EFFECTIVE_SPEC_FILENAME = "effective_command_spec.json"
RAW_SPEC_FILENAME = "submitted_spec.raw"
LOG_FILENAME = "stdout_stderr.log"
ERROR_MARKERS: tuple[str, ...] = (
    "Parse Error",
    "SCRIPT ERROR",
    "freed-object",
    "ObjectDB leak",
    "HARNESS_FATAL",
)
FIXED_RENDERER = "gl_compatibility"
LEGACY_VERSION_FIELD = "expected_" + "godot_version"


class ContractError(ValueError):
    """A stable, machine-classified specification or preflight failure."""

    def __init__(self, code: str, message: str) -> None:
        super().__init__(message)
        self.code = code


def sha256_bytes(value: bytes) -> str:
    return hashlib.sha256(value).hexdigest()


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def canonical_json_bytes(value: Any) -> bytes:
    return json.dumps(
        value, ensure_ascii=False, separators=(",", ":"), sort_keys=True
    ).encode("utf-8")


def atomic_write_bytes(path: Path, value: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    descriptor, temporary_name = tempfile.mkstemp(dir=path.parent, prefix=f".{path.name}.")
    temporary_path = Path(temporary_name)
    try:
        with os.fdopen(descriptor, "wb") as target:
            target.write(value)
            target.flush()
            os.fsync(target.fileno())
        os.replace(temporary_path, path)
    finally:
        if temporary_path.exists():
            temporary_path.unlink()


def atomic_write_json(path: Path, value: dict[str, Any]) -> None:
    payload = json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n"
    atomic_write_bytes(path, payload.encode("utf-8"))


def write_empty_raw_log(path: Path) -> None:
    """Create the raw evidence file once when execution cannot start."""
    with path.open("xb") as target:
        target.flush()
        os.fsync(target.fileno())


def _require_nonempty_string(value: Any, field: str) -> str:
    if not isinstance(value, str) or not value.strip():
        raise ContractError("invalid_spec", f"{field} must be a non-empty string")
    return value


def normalize_project_path(
    raw_value: Any, *, project_root: Path, field: str, must_exist: bool = True
) -> dict[str, Any]:
    value = _require_nonempty_string(raw_value, field)
    if value.startswith("res://"):
        relative_text = value[6:]
    else:
        relative_text = value
    if "\\" in relative_text or Path(relative_text).is_absolute():
        raise ContractError("path_not_project_relative", f"{field} must be project-relative POSIX")
    pure_path = PurePosixPath(relative_text)
    if not relative_text or str(pure_path) in ("", "."):
        raise ContractError("path_not_project_relative", f"{field} must name a project file")
    if any(part in ("", ".", "..") for part in pure_path.parts):
        code = "path_escape" if ".." in pure_path.parts else "path_not_project_relative"
        raise ContractError(code, f"{field} contains a forbidden path segment")
    relative = pure_path.as_posix()
    candidate = project_root.joinpath(*pure_path.parts)
    try:
        resolved = candidate.resolve(strict=must_exist)
    except FileNotFoundError as error:
        raise ContractError("missing_product", f"{field} does not exist: {relative}") from error
    try:
        resolved.relative_to(project_root)
    except ValueError as error:
        raise ContractError("path_escape", f"{field} resolves outside project_root") from error
    if must_exist and not resolved.is_file():
        raise ContractError("product_is_directory", f"{field} must resolve to a file")
    return {
        "relative_path": relative,
        "resource_path": f"res://{relative}",
        "resolved_path": str(resolved),
        "size": resolved.stat().st_size if must_exist else None,
        "sha256": sha256_file(resolved) if must_exist else None,
    }


def _validate_executable(path_value: Any) -> Path:
    value = _require_nonempty_string(path_value, "godot_executable")
    path = Path(value)
    if not path.is_absolute() or not path.exists() or not path.is_file():
        raise ContractError(
            "invalid_spec", "godot_executable must be an existing absolute file"
        )
    return path.resolve()


def validate_and_normalize_spec(parsed: Any) -> dict[str, Any]:
    if not isinstance(parsed, dict):
        raise ContractError("invalid_spec", "command specification must be an object")
    required = {
        "schema_version",
        "case_id",
        "project_root",
        "godot_executable",
        "project_baseline",
        "timeout_seconds",
        "tracked_products",
        "expected_global_classes",
        "argv",
        "authorization",
    }
    missing = sorted(required.difference(parsed))
    if missing:
        raise ContractError("invalid_spec", "missing fields: " + ", ".join(missing))
    if parsed["schema_version"] != SCHEMA_VERSION:
        raise ContractError("invalid_spec", f"schema_version must equal {SCHEMA_VERSION}")
    case_id = _require_nonempty_string(parsed["case_id"], "case_id")
    project_root_text = _require_nonempty_string(parsed["project_root"], "project_root")
    project_root_input = Path(project_root_text)
    if not project_root_input.is_absolute() or not project_root_input.is_dir():
        raise ContractError("invalid_spec", "project_root must be an existing absolute directory")
    project_root = project_root_input.resolve()
    executable = _validate_executable(parsed["godot_executable"])
    if LEGACY_VERSION_FIELD in parsed:
        raise ContractError("legacy_version_field", "legacy engine version field is forbidden")
    try:
        lock = engine_identity.read_lock()
    except engine_identity.IdentityError as error:
        raise ContractError("engine_identity_lock_invalid", str(error)) from error
    baseline = _require_nonempty_string(parsed["project_baseline"], "project_baseline")
    try:
        authorization = output_layout.authorization_identity(parsed["authorization"])
    except output_layout.OutputLayoutError as error:
        raise ContractError(error.code, str(error)) from error
    timeout = parsed["timeout_seconds"]
    if isinstance(timeout, bool) or not isinstance(timeout, (int, float)) or timeout <= 0:
        raise ContractError("invalid_spec", "timeout_seconds must be positive")
    products_value = parsed["tracked_products"]
    if not isinstance(products_value, list) or not products_value:
        raise ContractError("invalid_spec", "tracked_products must be a non-empty array")
    products: list[dict[str, Any]] = []
    seen_products: set[str] = set()
    for index, value in enumerate(products_value):
        normalized = normalize_project_path(
            value, project_root=project_root, field=f"tracked_products[{index}]"
        )
        relative = normalized["relative_path"]
        if relative in seen_products:
            raise ContractError("duplicate_product", f"duplicate tracked product: {relative}")
        seen_products.add(relative)
        products.append(normalized)
    classes_value = parsed["expected_global_classes"]
    if not isinstance(classes_value, dict):
        raise ContractError("invalid_spec", "expected_global_classes must be an object")
    classes: list[dict[str, str]] = []
    for class_name, path_value in sorted(classes_value.items()):
        name = _require_nonempty_string(class_name, "expected_global_classes key")
        normalized = normalize_project_path(
            path_value,
            project_root=project_root,
            field=f"expected_global_classes.{name}",
        )
        if not normalized["relative_path"].endswith(".gd"):
            raise ContractError("invalid_spec", f"global class {name} must map to a .gd file")
        classes.append(
            {
                "class_name": name,
                "resource_path": normalized["resource_path"],
                "size": normalized["size"],
                "sha256": normalized["sha256"],
            }
        )
    fixed_argv = [
        str(executable),
        "--headless",
        "--rendering-method",
        FIXED_RENDERER,
        "--path",
        str(project_root),
        "--import",
    ]
    argv = parsed["argv"]
    if not isinstance(argv, list) or not all(isinstance(item, str) for item in argv):
        raise ContractError("invalid_spec", "argv must be a JSON string array")
    if argv != fixed_argv:
        raise ContractError("invalid_argv", "argv must equal the fixed cold-import command")
    return {
        "schema_version": SCHEMA_VERSION,
        "case_id": case_id,
        "project_root": str(project_root),
        "godot_executable": str(executable),
        "engine_identity_lock": lock,
        "project_baseline": baseline,
        "authorization": authorization,
        "timeout_seconds": float(timeout),
        "renderer": FIXED_RENDERER,
        "tracked_products": products,
        "expected_global_classes": classes,
        "argv": fixed_argv,
    }


def read_and_normalize_spec(spec_path: Path) -> tuple[dict[str, Any], bytes]:
    if not spec_path.is_absolute() or not spec_path.is_file():
        raise ContractError("invalid_spec", "spec path must be an existing absolute file")
    raw = spec_path.read_bytes()
    try:
        parsed: Any = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as error:
        raise ContractError("invalid_json", f"invalid JSON specification: {error}") from error
    return validate_and_normalize_spec(parsed), raw


def find_untracked_import_sidecars(project_root: Path) -> list[str]:
    try:
        completed = subprocess.run(
            ["git", "ls-files", "--others", "--exclude-standard", "-z", "--", "*.import"],
            cwd=str(project_root),
            shell=False,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=15,
            check=False,
        )
    except (OSError, subprocess.TimeoutExpired) as error:
        raise ContractError("sidecar_query_failed", f"cannot query .import sidecars: {error}") from error
    if completed.returncode != 0:
        detail = completed.stderr.decode("utf-8", errors="replace").strip()
        raise ContractError("sidecar_query_failed", f"git sidecar query failed: {detail}")
    return sorted(item.decode("utf-8", errors="surrogateescape") for item in completed.stdout.split(b"\0") if item)


def probe_version(executable: Path, project_root: Path) -> dict[str, Any]:
    try:
        identity = engine_identity.verify(str(executable), cwd=project_root)
    except engine_identity.IdentityError as error:
        raise ContractError("engine_identity_mismatch", str(error)) from error
    return {"version": identity["actual_version"], "engine_identity": identity}


def parse_global_class_cache(cache_text: str) -> dict[str, str]:
    mappings: dict[str, str] = {}
    block_pattern = re.compile(r"\{(?P<body>[^{}]*)\}", re.DOTALL)
    class_pattern = re.compile(r'"class"\s*:\s*&?"([^"]+)"')
    path_pattern = re.compile(r'"path"\s*:\s*"([^"]+)"')
    for block in block_pattern.finditer(cache_text):
        class_match = class_pattern.search(block.group("body"))
        path_match = path_pattern.search(block.group("body"))
        if class_match and path_match:
            mappings[class_match.group(1)] = path_match.group(1)
    return mappings


def compute_fingerprint(
    normalized: dict[str, Any], raw_spec: bytes, version_probe: dict[str, Any]
) -> dict[str, Any]:
    tool_path = Path(__file__).resolve()
    identity = {
        "schema_version": SCHEMA_VERSION,
        "policy_version": POLICY_VERSION,
        "tool_path": str(tool_path),
        "tool_sha256": sha256_file(tool_path),
        "command_spec_sha256": sha256_bytes(raw_spec),
        "godot_executable": normalized["godot_executable"],
        "godot_executable_sha256": sha256_file(Path(normalized["godot_executable"])),
        "engine_identity_lock": normalized["engine_identity_lock"],
        "engine_identity_actual": version_probe["engine_identity"],
        "project_root": normalized["project_root"],
        "project_baseline": normalized["project_baseline"],
        "authorization": normalized["authorization"],
        "argv": normalized["argv"],
        "tracked_products": [
            {
                "relative_path": item["relative_path"],
                "size": item["size"],
                "sha256": item["sha256"],
            }
            for item in normalized["tracked_products"]
        ],
        "expected_global_classes": normalized["expected_global_classes"],
        "platform": platform.platform(),
        "python_executable": str(Path(sys.executable).resolve()),
        "python_version": sys.version,
    }
    return {"identity": identity, "sha256": sha256_bytes(canonical_json_bytes(identity))}


def evaluate_postflight(
    *,
    return_code: int | None,
    timed_out: bool,
    launch_exception: str | None,
    combined_log: str,
    product_hashes_unchanged: bool,
    untracked_import_sidecars: list[str],
    cache_exists: bool,
    cache_nonempty: bool,
    missing_classes: list[str],
    mismatched_classes: list[str],
    version_matches: bool,
) -> list[str]:
    failures: list[str] = []
    if launch_exception is not None:
        failures.append("launch_exception")
    if timed_out:
        failures.append("timeout")
    if return_code != 0:
        failures.append("nonzero_exit")
    if not version_matches:
        failures.append("version_mismatch")
    if any(marker in combined_log for marker in ERROR_MARKERS):
        failures.append("failure_marker")
    if not product_hashes_unchanged:
        failures.append("product_hash_changed")
    if untracked_import_sidecars:
        failures.append("sidecar")
    if not cache_exists:
        failures.append("cache_missing")
    elif not cache_nonempty:
        failures.append("cache_empty")
    if missing_classes or mismatched_classes:
        failures.append("class_mismatch")
    return failures


def _base_result(spec_path: Path, output_dir: Path) -> dict[str, Any]:
    return {
        "schema_version": SCHEMA_VERSION,
        "policy_version": POLICY_VERSION,
        "qualified": False,
        "failure_codes": [],
        "spec_path": str(spec_path),
        "output_dir": str(output_dir),
        "metadata_probe_count": 0,
        "project_process_count": 0,
        "raw_log_path": str(output_dir / LOG_FILENAME),
    }


def _archive_preflight_failure(
    *,
    output_dir: Path,
    spec_path: Path,
    raw_spec: bytes,
    code: str,
    message: str,
) -> dict[str, Any]:
    atomic_write_bytes(output_dir / RAW_SPEC_FILENAME, raw_spec)
    raw_log_path = output_dir / LOG_FILENAME
    if not raw_log_path.exists():
        write_empty_raw_log(raw_log_path)
    effective = {
        "schema_version": SCHEMA_VERSION,
        "valid": False,
        "failure_code": code,
        "message": message,
        "submitted_spec_sha256": sha256_bytes(raw_spec),
    }
    atomic_write_json(output_dir / EFFECTIVE_SPEC_FILENAME, effective)
    result = _base_result(spec_path, output_dir)
    result.update(
        {
            "failure_codes": [code],
            "failure_message": message,
            "effective_spec_sha256": sha256_file(output_dir / EFFECTIVE_SPEC_FILENAME),
            "raw_log_sha256": sha256_file(output_dir / LOG_FILENAME),
        }
    )
    atomic_write_json(output_dir / RESULT_FILENAME, result)
    return result


def _qualify_reserved(
    spec_path: Path,
    output_dir: Path,
    *,
    layout_project_root: Path | None = None,
) -> tuple[dict[str, Any], int]:
    raw_spec = spec_path.read_bytes() if spec_path.is_file() else b""
    try:
        normalized, raw_spec = read_and_normalize_spec(spec_path)
        if layout_project_root is not None and normalized["project_root"] != str(layout_project_root):
            raise ContractError(
                "layout_project_root_mismatch",
                "spec project_root must match the shared output layout project_root",
            )
        sidecars_before = find_untracked_import_sidecars(Path(normalized["project_root"]))
        if sidecars_before:
            raise ContractError("sidecar", "untracked .import sidecars exist before import")
    except ContractError as error:
        result = _archive_preflight_failure(
            output_dir=output_dir,
            spec_path=spec_path,
            raw_spec=raw_spec,
            code=error.code,
            message=str(error),
        )
        return result, 2

    atomic_write_bytes(output_dir / RAW_SPEC_FILENAME, raw_spec)
    effective = dict(normalized)
    effective["valid"] = True
    atomic_write_json(output_dir / EFFECTIVE_SPEC_FILENAME, effective)
    result = _base_result(spec_path, output_dir)
    result["submitted_spec_sha256"] = sha256_file(output_dir / RAW_SPEC_FILENAME)
    result["effective_spec_sha256"] = sha256_file(output_dir / EFFECTIVE_SPEC_FILENAME)
    result["authorization"] = normalized["authorization"]
    result["authorization_key"] = output_layout.authorization_key(normalized["authorization"])
    try:
        version = probe_version(
            Path(normalized["godot_executable"]), Path(normalized["project_root"])
        )
        result["metadata_probe_count"] = 1
        result["version_probe"] = version
        if not version["engine_identity"]["version_matches"] or not version["engine_identity"]["binary_matches"]:
            raise ContractError("engine_identity_mismatch", "Godot identity does not match shared lock")
        fingerprint = compute_fingerprint(normalized, raw_spec, version)
        result["fingerprint"] = fingerprint
    except ContractError as error:
        write_empty_raw_log(output_dir / LOG_FILENAME)
        result.update(
            {
                "failure_codes": [error.code],
                "failure_message": str(error),
                "raw_log_sha256": sha256_file(output_dir / LOG_FILENAME),
            }
        )
        atomic_write_json(output_dir / RESULT_FILENAME, result)
        return result, 1

    project_root = Path(normalized["project_root"])
    before_products = {
        item["relative_path"]: item["sha256"] for item in normalized["tracked_products"]
    }
    started = time.monotonic()
    return_code: int | None = None
    timed_out = False
    launch_exception: str | None = None
    try:
        capture = output_layout.run_argv_to_raw_log(
            normalized["argv"],
            cwd=project_root,
            timeout_seconds=normalized["timeout_seconds"],
            raw_log_path=output_dir / LOG_FILENAME,
        )
        return_code = capture.return_code
        timed_out = capture.timed_out
        launch_exception = capture.launch_error
        result["project_process_count"] = 1
        if capture.interrupted:
            launch_exception = "KeyboardInterrupt"
    except OSError as error:
        return_code = None
        timed_out = False
        launch_exception = f"{type(error).__name__}: {error}"
    raw_log_path = output_dir / LOG_FILENAME
    if not raw_log_path.exists():
        write_empty_raw_log(raw_log_path)
    log_text = raw_log_path.read_bytes().decode("utf-8", errors="replace")
    after_products: dict[str, str | None] = {}
    for item in normalized["tracked_products"]:
        path = Path(item["resolved_path"])
        after_products[item["relative_path"]] = sha256_file(path) if path.is_file() else None
    product_hashes_unchanged = before_products == after_products
    try:
        sidecars_after = find_untracked_import_sidecars(project_root)
        sidecar_query_error: str | None = None
    except ContractError as error:
        sidecars_after = []
        sidecar_query_error = str(error)
    cache_path = project_root / ".godot" / "global_script_class_cache.cfg"
    cache_exists = cache_path.is_file()
    cache_bytes = cache_path.read_bytes() if cache_exists else b""
    cache_nonempty = bool(cache_bytes)
    cache_map = parse_global_class_cache(cache_bytes.decode("utf-8", errors="replace"))
    missing_classes: list[str] = []
    mismatched_classes: list[str] = []
    for item in normalized["expected_global_classes"]:
        actual = cache_map.get(item["class_name"])
        if actual is None:
            missing_classes.append(item["class_name"])
        elif actual != item["resource_path"]:
            mismatched_classes.append(item["class_name"])
    failures = evaluate_postflight(
        return_code=return_code,
        timed_out=timed_out,
        launch_exception=launch_exception,
        combined_log=log_text,
        product_hashes_unchanged=product_hashes_unchanged,
        untracked_import_sidecars=sidecars_after,
        cache_exists=cache_exists,
        cache_nonempty=cache_nonempty,
        missing_classes=missing_classes,
        mismatched_classes=mismatched_classes,
        version_matches=True,
    )
    if sidecar_query_error is not None:
        failures.append("sidecar_query_failed")
    result.update(
        {
            "qualified": not failures,
            "failure_codes": list(dict.fromkeys(failures)),
            "duration_seconds": round(time.monotonic() - started, 6),
            "command": {
                "argv": normalized["argv"],
                "cwd": normalized["project_root"],
                "shell": False,
                "return_code": return_code,
                "timed_out": timed_out,
                "launch_exception": launch_exception,
            },
            "error_marker_counts": {marker: log_text.count(marker) for marker in ERROR_MARKERS},
            "raw_log_sha256": sha256_file(output_dir / LOG_FILENAME),
            "tracked_products_before": before_products,
            "tracked_products_after": after_products,
            "product_hashes_unchanged": product_hashes_unchanged,
            "untracked_import_sidecars_before": [],
            "untracked_import_sidecars_after": sidecars_after,
            "cache": {
                "path": str(cache_path),
                "exists": cache_exists,
                "nonempty": cache_nonempty,
                "sha256": sha256_bytes(cache_bytes) if cache_exists else None,
                "class_mappings": cache_map,
                "missing_classes": missing_classes,
                "mismatched_classes": mismatched_classes,
            },
        }
    )
    atomic_write_json(output_dir / RESULT_FILENAME, result)
    return result, 0 if result["qualified"] else 1


def qualify_with_layout(
    spec_path: Path,
    *,
    project_root: str,
    evidence_root: str,
    run_id: str,
) -> tuple[dict[str, Any], int]:
    """Run one authorized cold import and record one terminal stage outcome."""
    layout: output_layout.OutputLayout | None = None
    result: dict[str, Any] | None = None
    result_code = 125
    completion_outcome = "internal_exception"
    try:
        normalized, _ = read_and_normalize_spec(spec_path)
        if normalized["project_root"] != str(Path(project_root).resolve()):
            raise ContractError("layout_project_root_mismatch", "spec project_root must match the shared layout project_root")
    except ContractError as error:
        return {
            "qualified": False,
            "failure_codes": [error.code],
            "failure_message": str(error),
            "project_process_count": 0,
            "layout_created": False,
        }, 2
    try:
        layout = output_layout.reserve_authorized_run_layout(
            project_root, evidence_root, normalized["authorization"], run_id=run_id
        )
        output_layout.update_stage_record(layout, "started", execution_attempted=True)
        result, result_code = _qualify_reserved(
            spec_path, layout.output_dir, layout_project_root=layout.project_root
        )
        completion_outcome = "qualified" if result.get("qualified") is True else "rejected"
        return result, result_code
    except Exception as error:
        if layout is None:
            raise
        try:
            if not (layout.output_dir / LOG_FILENAME).exists():
                write_empty_raw_log(layout.output_dir / LOG_FILENAME)
            result = _archive_preflight_failure(
                output_dir=layout.output_dir,
                spec_path=spec_path,
                raw_spec=spec_path.read_bytes() if spec_path.is_file() else b"",
                code="internal_error",
                message=f"{type(error).__name__}: {error}",
            )
        except Exception as archive_error:
            result = {
                "qualified": False,
                "failure_codes": ["internal_error", "evidence_write_failed"],
                "failure_message": f"{type(archive_error).__name__}: {archive_error}",
                "project_process_count": 0,
            }
        return result, 125
    finally:
        if layout is not None:
            output_layout.complete_stage(
                layout,
                completion_outcome,
                result_saved=(layout.output_dir / RESULT_FILENAME).is_file(),
                qualified=result is not None and result.get("qualified") is True,
                return_code=result_code,
                raw_log_saved=(layout.output_dir / LOG_FILENAME).is_file(),
            )


def verify_result(spec_path: Path, result_path: Path) -> tuple[dict[str, Any], int]:
    verification: dict[str, Any] = {
        "verified": False,
        "failure_codes": [],
        "spec_path": str(spec_path),
        "result_path": str(result_path),
        "project_process_count": 0,
        "metadata_probe_count": 0,
    }
    try:
        normalized, raw_spec = read_and_normalize_spec(spec_path)
        stored: Any = json.loads(result_path.read_text(encoding="utf-8"))
        if not isinstance(stored, dict):
            raise ContractError("invalid_result", "stored result must be an object")
        version = probe_version(
            Path(normalized["godot_executable"]), Path(normalized["project_root"])
        )
        verification["metadata_probe_count"] = 1
        current_fingerprint = compute_fingerprint(normalized, raw_spec, version)
        result_dir = result_path.parent
        failures: list[str] = []
        if not version["engine_identity"]["version_matches"] or not version["engine_identity"]["binary_matches"]:
            failures.append("engine_identity_mismatch")
        if not stored.get("qualified", False):
            failures.append("stored_result_not_qualified")
        if stored.get("fingerprint", {}).get("sha256") != current_fingerprint["sha256"]:
            failures.append("fingerprint_changed")
        for filename, field in (
            (RAW_SPEC_FILENAME, "submitted_spec_sha256"),
            (LOG_FILENAME, "raw_log_sha256"),
            (EFFECTIVE_SPEC_FILENAME, "effective_spec_sha256"),
        ):
            evidence = result_dir / filename
            if not evidence.is_file():
                failures.append("evidence_missing")
            elif stored.get(field) != sha256_file(evidence):
                failures.append("evidence_hash_changed")
        verification.update(
            {
                "verified": not failures,
                "failure_codes": list(dict.fromkeys(failures)),
                "stored_fingerprint_sha256": stored.get("fingerprint", {}).get("sha256"),
                "current_fingerprint": current_fingerprint,
            }
        )
    except (ContractError, OSError, json.JSONDecodeError) as error:
        code = error.code if isinstance(error, ContractError) else "invalid_result"
        verification["failure_codes"] = [code]
        verification["failure_message"] = str(error)
    return verification, 0 if verification["verified"] else 1


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--spec", required=True, help="absolute JSON specification path")
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--run-id", help="safe fresh run name below --evidence-root/runs")
    mode.add_argument("--verify-result", help="existing cold_import_result.json")
    parser.add_argument("--project-root", help="absolute project root for --run-id")
    parser.add_argument("--evidence-root", help="absolute task evidence root for --run-id")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    arguments = parse_args(sys.argv[1:] if argv is None else argv)
    spec_path = Path(arguments.spec)
    if arguments.verify_result is not None:
        verification, return_code = verify_result(spec_path, Path(arguments.verify_result))
        print(json.dumps(verification, ensure_ascii=False, sort_keys=True))
        return return_code
    if arguments.run_id is not None:
        if arguments.project_root is None or arguments.evidence_root is None:
            print(
                json.dumps(
                    {
                        "qualified": False,
                        "failure_codes": ["layout_arguments_missing"],
                        "failure_message": "--project-root and --evidence-root are required with --run-id",
                        "project_process_count": 0,
                        "layout_created": False,
                    },
                    ensure_ascii=False,
                    sort_keys=True,
                ),
                file=sys.stderr,
            )
            return 125
        try:
            result, return_code = qualify_with_layout(
                Path(arguments.spec),
                project_root=arguments.project_root,
                evidence_root=arguments.evidence_root,
                run_id=arguments.run_id,
            )
        except output_layout.OutputLayoutError as error:
            print(
                json.dumps(
                    output_layout.failure_payload(error, process_count_field="project_process_count"),
                    ensure_ascii=False,
                    sort_keys=True,
                ),
                file=sys.stderr,
            )
            return 125
        print(json.dumps(result, ensure_ascii=False, sort_keys=True))
        return return_code
    raise AssertionError("--run-id or --verify-result is required")


if __name__ == "__main__":
    raise SystemExit(main())

