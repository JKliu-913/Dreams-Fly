#!/usr/bin/env python3
"""Fail-closed evidence layouts for Godot validation consumers.

``run_id`` is only a human-readable label. The cold-import consumer reserves
its fresh output from the formal authorization identity after pre-spec
validation has succeeded; the legacy fresh-layout helper remains for the
unchanged qualification entry.
"""

from __future__ import annotations

from dataclasses import dataclass
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
from typing import Any, Mapping


RUN_ID_PATTERN = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,127}\Z")
AUTHORIZATION_FIELDS: tuple[str, ...] = (
    "task_id",
    "acceptance_target_id",
    "authorization_revision",
    "stage",
)


class OutputLayoutError(ValueError):
    """Stable code for an invalid or unsafe evidence-layout request."""

    def __init__(self, code: str, message: str) -> None:
        super().__init__(message)
        self.code = code


@dataclass(frozen=True)
class OutputLayout:
    project_root: Path
    evidence_root: Path
    run_id: str
    output_dir: Path
    authorization_key: str | None = None
    stage_record_path: Path | None = None


@dataclass(frozen=True)
class ProcessCapture:
    """One subprocess attempt, captured directly into an exclusive raw log."""

    return_code: int | None
    timed_out: bool
    launch_error: str | None
    interrupted: bool


def _absolute_existing_directory(value: str | Path, label: str) -> Path:
    path = Path(value)
    if not path.is_absolute():
        raise OutputLayoutError("layout_relative_path", f"{label} must be absolute")
    if not path.is_dir():
        raise OutputLayoutError("layout_missing_directory", f"{label} must be an existing directory")
    return path.resolve()


def _validate_roots(project_root_text: str | Path, evidence_root_text: str | Path) -> tuple[Path, Path]:
    project_root = _absolute_existing_directory(project_root_text, "project_root")
    evidence_root = _absolute_existing_directory(evidence_root_text, "evidence_root")
    validation_root = project_root / "docs" / "validation"
    if not validation_root.is_dir():
        raise OutputLayoutError("layout_validation_root_missing", "project docs/validation directory is missing")
    validation_root = validation_root.resolve()
    try:
        evidence_root.relative_to(validation_root)
    except ValueError as error:
        raise OutputLayoutError(
            "layout_evidence_root_escape", "evidence_root must be inside project_root/docs/validation"
        ) from error
    if evidence_root == validation_root:
        raise OutputLayoutError(
            "layout_evidence_root_too_broad", "evidence_root must be a task-specific directory below docs/validation"
        )
    return project_root, evidence_root


def _validate_run_id(run_id: str) -> str:
    if not isinstance(run_id, str) or not RUN_ID_PATTERN.fullmatch(run_id):
        raise OutputLayoutError("layout_invalid_run_id", "run_id contains unsafe characters")
    if run_id in {".", ".."} or "/" in run_id or "\\" in run_id:
        raise OutputLayoutError("layout_invalid_run_id", "run_id must be a single safe name")
    return run_id


def canonical_json_bytes(value: Any) -> bytes:
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")


def authorization_identity(value: Mapping[str, Any]) -> dict[str, str]:
    """Normalize the R46 at-most-once authorization identity."""
    if not isinstance(value, Mapping):
        raise OutputLayoutError("authorization_invalid", "authorization must be an object")
    missing = [field for field in AUTHORIZATION_FIELDS if field not in value]
    if missing:
        raise OutputLayoutError("authorization_missing", "authorization is missing: " + ", ".join(missing))
    normalized: dict[str, str] = {}
    for field in AUTHORIZATION_FIELDS:
        item = value[field]
        if isinstance(item, bool) or not isinstance(item, (str, int)) or not str(item).strip():
            raise OutputLayoutError("authorization_invalid", f"authorization.{field} must be a non-empty string or integer")
        normalized[field] = str(item)
    return normalized


def authorization_key(value: Mapping[str, Any]) -> str:
    return hashlib.sha256(canonical_json_bytes(authorization_identity(value))).hexdigest()


def _atomic_write_json(path: Path, value: Mapping[str, Any]) -> None:
    payload = json.dumps(value, ensure_ascii=False, sort_keys=True, indent=2).encode("utf-8") + b"\n"
    descriptor, temporary_name = tempfile.mkstemp(dir=path.parent, prefix=f".{path.name}.")
    temporary = Path(temporary_name)
    try:
        with os.fdopen(descriptor, "wb") as target:
            target.write(payload)
            target.flush()
            os.fsync(target.fileno())
        os.replace(temporary, path)
    finally:
        if temporary.exists():
            temporary.unlink()


def _write_json_create(path: Path, value: Mapping[str, Any]) -> None:
    payload = json.dumps(value, ensure_ascii=False, sort_keys=True, indent=2).encode("utf-8") + b"\n"
    try:
        descriptor = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o644)
    except FileExistsError as error:
        raise OutputLayoutError("authorization_already_reserved", "authorization identity already has a stage record") from error
    with os.fdopen(descriptor, "wb") as target:
        target.write(payload)
        target.flush()
        os.fsync(target.fileno())


def read_stage_record(layout: OutputLayout) -> dict[str, Any]:
    if layout.stage_record_path is None:
        raise OutputLayoutError("stage_record_missing", "authorized layout has no stage record")
    try:
        stored = json.loads(layout.stage_record_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise OutputLayoutError("stage_record_invalid", "authorization stage record is unreadable") from error
    history = stored.get("history") if isinstance(stored, dict) else None
    if not isinstance(history, list) or not history:
        raise OutputLayoutError("stage_record_invalid", "authorization stage record must contain history")
    states = [item.get("state") for item in history if isinstance(item, dict)]
    if len(states) != len(history) or states[0] != "reserved" or stored.get("state") != states[-1]:
        raise OutputLayoutError("stage_record_invalid", "authorization stage history is invalid")
    if states.count("completed") > 1:
        raise OutputLayoutError("stage_record_invalid", "authorization stage has duplicate completion")
    return stored


def update_stage_record(layout: OutputLayout, state: str, **details: Any) -> None:
    """Apply legal stage transitions and require an explicit final outcome."""
    stored = read_stage_record(layout)
    previous = stored["state"]
    allowed = {"reserved": {"started", "completed"}, "started": {"completed"}, "completed": set()}
    if state not in allowed.get(previous, set()):
        raise OutputLayoutError("stage_transition_invalid", f"illegal stage transition: {previous} -> {state}")
    if state == "completed" and not isinstance(details.get("outcome"), str):
        raise OutputLayoutError("stage_outcome_missing", "completed stage record requires an outcome")
    entry: dict[str, Any] = {"state": state}
    entry.update(details)
    stored["history"].append(entry)
    stored["state"] = state
    _atomic_write_json(layout.stage_record_path, stored)


def complete_stage(layout: OutputLayout, outcome: str, **details: Any) -> None:
    """Finalize an authorized execution exactly once."""
    if read_stage_record(layout)["state"] == "completed":
        raise OutputLayoutError("stage_transition_invalid", "authorization stage is already completed")
    update_stage_record(layout, "completed", outcome=outcome, **details)


def run_argv_to_raw_log(
    argv: list[str], *, cwd: Path, timeout_seconds: float, raw_log_path: Path
) -> ProcessCapture:
    """Run with ``shell=False`` and preserve output in one create-once binary log."""
    raw_log_path.parent.mkdir(parents=True, exist_ok=True)
    return_code: int | None = None
    timed_out = False
    launch_error: str | None = None
    interrupted = False
    with raw_log_path.open("xb") as log:
        try:
            completed = subprocess.run(
                argv, cwd=str(cwd), shell=False, stdout=log, stderr=subprocess.STDOUT,
                timeout=timeout_seconds, check=False,
            )
            return_code = completed.returncode
        except subprocess.TimeoutExpired:
            timed_out = True
        except KeyboardInterrupt:
            interrupted = True
        except OSError as error:
            launch_error = f"{type(error).__name__}: {error}"
        finally:
            log.flush()
            os.fsync(log.fileno())
    return ProcessCapture(return_code, timed_out, launch_error, interrupted)


def create_fresh_run_layout(
    project_root_text: str | Path, evidence_root_text: str | Path, run_id: str,
) -> OutputLayout:
    """Legacy safe layout retained for the unchanged qualification entry."""
    project_root, evidence_root = _validate_roots(project_root_text, evidence_root_text)
    safe_run_id = _validate_run_id(run_id)
    target = evidence_root / "runs" / safe_run_id
    try:
        target.resolve(strict=False).relative_to(evidence_root)
    except ValueError as error:
        raise OutputLayoutError("layout_target_escape", "derived output directory escapes evidence_root") from error
    if target.exists() or target.is_symlink():
        raise OutputLayoutError("layout_output_exists", "derived output directory already exists")
    try:
        target.parent.mkdir(exist_ok=True)
        target.mkdir(exist_ok=False)
    except OSError as error:
        raise OutputLayoutError("layout_create_failed", f"cannot create derived output directory: {error}") from error
    return OutputLayout(project_root, evidence_root, safe_run_id, target)


def reserve_authorized_run_layout(
    project_root_text: str | Path,
    evidence_root_text: str | Path,
    authorization: Mapping[str, Any],
    *,
    run_id: str | None = None,
) -> OutputLayout:
    """Reserve output after complete pre-spec validation, never by ``run_id``."""
    project_root, evidence_root = _validate_roots(project_root_text, evidence_root_text)
    identity = authorization_identity(authorization)
    key = authorization_key(identity)
    label = _validate_run_id(run_id) if run_id is not None else key
    records_root = evidence_root / "authorization"
    output_dir = evidence_root / "runs" / key
    records_root.mkdir(exist_ok=True)
    output_dir.parent.mkdir(exist_ok=True)
    record_path = records_root / f"{key}.json"
    _write_json_create(record_path, {
        "schema_version": 1,
        "authorization": identity,
        "authorization_key": key,
        "run_id_label": run_id,
        "state": "reserved",
        "history": [{"state": "reserved"}],
    })
    layout = OutputLayout(project_root, evidence_root, label, output_dir, key, record_path)
    try:
        output_dir.mkdir(exist_ok=False)
    except OSError as error:
        complete_stage(layout, "layout_create_failed", error=f"{type(error).__name__}: {error}")
        raise OutputLayoutError("layout_create_failed", f"cannot create authorized output directory: {error}") from error
    return layout


def failure_payload(error: OutputLayoutError, *, process_count_field: str) -> dict[str, object]:
    return {
        "qualified": False,
        "failure_codes": [error.code],
        "failure_message": str(error),
        process_count_field: 0,
        "layout_created": False,
    }

