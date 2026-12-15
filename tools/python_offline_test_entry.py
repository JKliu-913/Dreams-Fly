#!/usr/bin/env python3
"""Fail-closed launcher for explicit, flat Python ``unittest`` scripts.

This entry point deliberately does not use ``unittest discover`` or alter
``PYTHONPATH``.  Each listed script is started as a separate child process so
that flat tool directories retain the sibling-import context Python gives a
directly executed script.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import selectors
import subprocess
import sys
import tempfile
import time
from typing import Any


SCHEMA_VERSION = 1
RESULT_FILENAME = "offline_test_result.json"
LOG_FILENAME = "stdout_stderr.log"
EFFECTIVE_MANIFEST_FILENAME = "effective_manifest.json"


class ManifestError(ValueError):
    """A specification error that must happen before child execution."""


def sha256_bytes(value: bytes) -> str:
    return hashlib.sha256(value).hexdigest()


def sha256_file(path: Path) -> str:
    return sha256_bytes(path.read_bytes())


def write_json_atomic(path: Path, value: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(
        "w", encoding="utf-8", dir=path.parent, delete=False
    ) as temporary:
        json.dump(value, temporary, ensure_ascii=False, indent=2, sort_keys=True)
        temporary.write("\n")
        temporary_path = Path(temporary.name)
    os.replace(temporary_path, path)


def write_text_atomic(path: Path, value: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(
        "w", encoding="utf-8", dir=path.parent, delete=False
    ) as temporary:
        temporary.write(value)
        temporary_path = Path(temporary.name)
    os.replace(temporary_path, path)


def require_project_root(path_text: str) -> Path:
    root = Path(path_text)
    if not root.is_absolute() or not root.is_dir():
        raise ManifestError("project_root must be an existing absolute directory")
    return root.resolve()


def read_manifest(path: Path, project_root: Path) -> tuple[dict[str, Any], bytes]:
    if not path.is_absolute() or not path.is_file():
        raise ManifestError("manifest must be an existing absolute file")
    raw = path.read_bytes()
    try:
        parsed: Any = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as error:
        raise ManifestError("manifest must be UTF-8 JSON") from error
    if not isinstance(parsed, dict):
        raise ManifestError("manifest must be a JSON object")
    if parsed.get("schema_version") != SCHEMA_VERSION:
        raise ManifestError("schema_version must equal 1")
    scripts = parsed.get("test_scripts")
    if not isinstance(scripts, list) or not scripts:
        raise ManifestError("test_scripts must be a non-empty JSON array")
    if not all(isinstance(script, str) and script for script in scripts):
        raise ManifestError("test_scripts entries must be non-empty strings")
    if len(scripts) != len(set(scripts)):
        raise ManifestError("test_scripts must not contain duplicates")
    timeout_seconds = parsed.get("timeout_seconds")
    if not isinstance(timeout_seconds, (int, float)) or isinstance(timeout_seconds, bool) or timeout_seconds <= 0:
        raise ManifestError("timeout_seconds must be a positive number")
    normalized: list[dict[str, str]] = []
    resolved_identities: set[Path] = set()
    for script in scripts:
        relative = Path(script)
        if relative.is_absolute() or ".." in relative.parts or relative.suffix != ".py":
            raise ManifestError("test script must be a normal repo-relative .py path: " + script)
        candidate = (project_root / relative).resolve()
        try:
            stable_relative = candidate.relative_to(project_root)
        except ValueError as error:
            raise ManifestError("test script escapes project_root: " + script) from error
        if not candidate.is_file():
            raise ManifestError("test script must exist as a file: " + script)
        if candidate in resolved_identities:
            raise ManifestError("test_scripts must not resolve to the same file: " + script)
        resolved_identities.add(candidate)
        normalized.append(
            {
                "relative_path": stable_relative.as_posix(),
                "resolved_path": str(candidate),
                "sha256": sha256_file(candidate),
            }
        )
    return {
        "schema_version": SCHEMA_VERSION,
        "timeout_seconds": timeout_seconds,
        "test_scripts": normalized,
    }, raw


def build_identity(project_root: Path, raw_manifest: bytes, scripts: list[dict[str, str]]) -> dict[str, Any]:
    payload = {
        "interpreter": {"executable": str(Path(sys.executable).resolve()), "version": sys.version},
        "project_root": str(project_root),
        "manifest_sha256": sha256_bytes(raw_manifest),
        "scripts": scripts,
    }
    canonical = json.dumps(payload, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
    return {**payload, "sha256": sha256_bytes(canonical)}


def parse_unittest_summary(text: str) -> dict[str, int | None]:
    match = re.search(r"Ran (\d+) tests?", text)
    tests_run = int(match.group(1)) if match else None
    failures = 0
    errors = 0
    failure_match = re.search(r"FAILED \(([^)]*)\)", text)
    if failure_match:
        for token in failure_match.group(1).split(","):
            name, _, raw_value = token.strip().partition("=")
            if name == "failures" and raw_value.isdigit():
                failures = int(raw_value)
            if name == "errors" and raw_value.isdigit():
                errors = int(raw_value)
    return {"tests_run": tests_run, "failures": failures, "errors": errors}


def validate_output_dir(output_dir: Path, project_root: Path) -> Path:
    """Require a fresh, non-symlinked leaf below docs/validation/<task>/."""
    if not output_dir.is_absolute():
        raise ManifestError("output_dir must be absolute")
    validation_root = project_root / "docs" / "validation"
    if not validation_root.is_dir() or validation_root.is_symlink():
        raise ManifestError("project_root/docs/validation must be a real directory")
    raw_parts = output_dir.parts
    if "." in raw_parts or ".." in raw_parts:
        raise ManifestError("output_dir must not contain dot path components")
    try:
        relative = output_dir.relative_to(validation_root)
    except ValueError as error:
        raise ManifestError("output_dir must be under project_root/docs/validation") from error
    if len(relative.parts) < 2:
        raise ManifestError("output_dir must be inside an explicit task-specific validation subdirectory")
    if output_dir.exists() or output_dir.is_symlink():
        raise ManifestError("output_dir must not already exist")
    parent = output_dir.parent
    if not parent.is_dir():
        raise ManifestError("output_dir parent must already exist")
    cursor = validation_root
    for part in relative.parts[:-1]:
        cursor = cursor / part
        if cursor.is_symlink():
            raise ManifestError("output_dir must not traverse a symlink")
    if not output_dir.resolve().is_relative_to(validation_root.resolve()):
        raise ManifestError("output_dir resolves outside project_root/docs/validation")
    return output_dir


def _drain_process_output(process: subprocess.Popen[bytes], destination, collected: bytearray) -> None:
    """Drain remaining bytes after termination without replacing prior evidence."""
    if process.stdout is None:
        return
    while True:
        chunk = process.stdout.read(65536)
        if not chunk:
            return
        destination.write(chunk)
        destination.flush()
        collected.extend(chunk)


def execute_script(
    argv: list[str], project_root: Path, timeout_seconds: float, log_path: Path
) -> dict[str, Any]:
    """Run one script while appending raw merged output to its own binary log."""
    started = time.monotonic()
    captured = bytearray()
    return_code: int | None = None
    reason: str | None = None
    interrupted = False
    with log_path.open("xb") as destination:
        try:
            process = subprocess.Popen(
                argv,
                cwd=project_root,
                shell=False,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
            )
        except OSError as error:
            reason = "startup_exception"
            destination.write(("startup_exception: %s\n" % error).encode("utf-8", errors="replace"))
        else:
            if process.stdout is None:
                raise RuntimeError("child stdout pipe is unavailable")
            selector = selectors.DefaultSelector()
            selector.register(process.stdout, selectors.EVENT_READ)
            deadline = started + timeout_seconds
            try:
                while selector.get_map():
                    remaining = deadline - time.monotonic()
                    if remaining <= 0:
                        reason = "timeout"
                        process.kill()
                        break
                    events = selector.select(remaining)
                    if not events:
                        continue
                    for key, _ in events:
                        chunk = os.read(key.fd, 65536)
                        if chunk:
                            destination.write(chunk)
                            destination.flush()
                            captured.extend(chunk)
                        else:
                            selector.unregister(key.fileobj)
                if reason == "timeout":
                    process.wait()
                    _drain_process_output(process, destination, captured)
                else:
                    return_code = process.wait()
            except KeyboardInterrupt:
                interrupted = True
                reason = "interrupted"
                process.terminate()
                try:
                    process.wait(timeout=1)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()
                _drain_process_output(process, destination, captured)
            finally:
                selector.close()
                process.stdout.close()
            if return_code is None and not interrupted:
                return_code = process.returncode
    text = captured.decode("utf-8", errors="replace")
    summary = parse_unittest_summary(text)
    status = "PASS"
    if reason is not None:
        status = "FAIL"
    elif return_code != 0:
        status, reason = "FAIL", "child_return_code"
    elif summary["tests_run"] is None:
        status, reason = "FAIL", "unittest_summary_missing"
    elif summary["tests_run"] == 0:
        status, reason = "FAIL", "zero_tests"
    elif summary["failures"] or summary["errors"]:
        status, reason = "FAIL", "unittest_failure_summary"
    return {
        "return_code": return_code,
        "duration_seconds": round(time.monotonic() - started, 6),
        "status": status,
        "reason": reason,
        "raw_log_sha256": sha256_file(log_path),
        **summary,
    }


def run_manifest(project_root: Path, manifest_path: Path, output_dir: Path) -> tuple[dict[str, Any], int]:
    effective_manifest, raw_manifest = read_manifest(manifest_path, project_root)
    output_dir = validate_output_dir(output_dir, project_root)
    output_dir.mkdir()
    identity = build_identity(project_root, raw_manifest, effective_manifest["test_scripts"])
    write_json_atomic(output_dir / EFFECTIVE_MANIFEST_FILENAME, {
        "manifest_path": str(manifest_path.resolve()),
        "manifest_sha256": sha256_bytes(raw_manifest),
        **effective_manifest,
        "identity": identity,
    })

    script_results: list[dict[str, Any]] = []
    stopped = False
    for script in effective_manifest["test_scripts"]:
        argv = [str(Path(sys.executable).resolve()), script["relative_path"]]
        if stopped:
            script_results.append({
                **script,
                "argv": argv,
                "cwd": str(project_root),
                "status": "NOT_RUN",
                "reason": "previous_script_failed",
            })
            continue
        log_name = "script_%03d_stdout_stderr.log" % (len(script_results) + 1)
        execution = execute_script(
            argv, project_root, float(effective_manifest["timeout_seconds"]), output_dir / log_name
        )
        script_results.append({
            **script,
            "argv": argv,
            "cwd": str(project_root),
            "raw_log": log_name,
            **execution,
        })
        if execution["status"] != "PASS":
            stopped = True

    combined_log = bytearray()
    for item in script_results:
        if item["status"] == "NOT_RUN":
            continue
        combined_log.extend(("===== %s =====\n" % item["relative_path"]).encode("utf-8"))
        combined_log.extend((output_dir / item["raw_log"]).read_bytes())
    write_text_atomic(output_dir / LOG_FILENAME, combined_log.decode("utf-8", errors="replace"))
    passed = not stopped and all(item["status"] == "PASS" for item in script_results)
    result = {
        "schema_version": SCHEMA_VERSION,
        "qualified": passed,
        "stop_policy": "first_script_failure_stops_remaining_scripts",
        "identity": identity,
        "scripts": script_results,
        "counts": {
            "planned": len(script_results),
            "executed": sum(1 for item in script_results if item["status"] != "NOT_RUN"),
            "passed": sum(1 for item in script_results if item["status"] == "PASS"),
            "failed": sum(1 for item in script_results if item["status"] == "FAIL"),
            "not_run": sum(1 for item in script_results if item["status"] == "NOT_RUN"),
            "tests_run": sum(int(item.get("tests_run") or 0) for item in script_results),
            "failures": sum(int(item.get("failures") or 0) for item in script_results),
            "errors": sum(int(item.get("errors") or 0) for item in script_results),
        },
        "artifacts": {
            "effective_manifest": EFFECTIVE_MANIFEST_FILENAME,
            "stdout_stderr": LOG_FILENAME,
        },
    }
    write_json_atomic(output_dir / RESULT_FILENAME, result)
    return result, 0 if passed else 1


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project-root", required=True)
    parser.add_argument("--manifest", required=True)
    parser.add_argument("--output-dir", required=True)
    arguments = parser.parse_args(argv)
    try:
        project_root = require_project_root(arguments.project_root)
        result, exit_code = run_manifest(project_root, Path(arguments.manifest), Path(arguments.output_dir))
    except (ManifestError, OSError) as error:
        print(json.dumps({"qualified": False, "failure": str(error)}, ensure_ascii=False), file=sys.stderr)
        return 2
    print(json.dumps(result, ensure_ascii=False, sort_keys=True))
    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())

