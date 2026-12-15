#!/usr/bin/env python3
"""Explicit, fail-closed Godot engine identity lock management."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
from typing import Any


SCHEMA_VERSION = 1
LOCK_FILENAME = "engine_identity_lock.json"


class IdentityError(ValueError):
	pass


def default_lock_path() -> Path:
	return Path(__file__).resolve().with_name(LOCK_FILENAME)


def sha256_file(path: Path) -> str:
	digest = hashlib.sha256()
	with path.open("rb") as source:
		for chunk in iter(lambda: source.read(1024 * 1024), b""):
			digest.update(chunk)
	return digest.hexdigest()


def _absolute_executable(value: str) -> Path:
	path = Path(value)
	if not path.is_absolute() or not path.is_file():
		raise IdentityError("godot_executable must be an existing absolute file")
	return path.resolve()


def _normalized_version(output: bytes) -> str:
	value = output.decode("utf-8", errors="replace").strip()
	if not value:
		raise IdentityError("Godot --version output is empty")
	return value


def probe(executable: Path, *, cwd: Path) -> dict[str, Any]:
	try:
		completed = subprocess.run(
			[str(executable), "--version"], cwd=str(cwd), shell=False,
			stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=10, check=False,
		)
	except (OSError, subprocess.TimeoutExpired) as error:
		raise IdentityError("Godot version probe failed: %s" % error) from error
	if completed.returncode != 0:
		raise IdentityError("Godot version probe returned non-zero")
	return {
		"argv": [str(executable), "--version"],
		"cwd": str(cwd.resolve()),
		"return_code": completed.returncode,
		"stdout_stderr": completed.stdout.decode("utf-8", errors="replace"),
		"version": _normalized_version(completed.stdout),
		"executable_sha256": sha256_file(executable),
		"actual_executable_path": str(executable),
	}


def read_lock(lock_path: Path | None = None) -> dict[str, Any]:
	path = (lock_path or default_lock_path()).resolve()
	try:
		value: Any = json.loads(path.read_text(encoding="utf-8"))
	except (OSError, json.JSONDecodeError) as error:
		raise IdentityError("engine identity lock is missing or invalid") from error
	if not isinstance(value, dict) or set(value) != {"schema_version", "godot_version", "godot_executable_sha256"}:
		raise IdentityError("engine identity lock schema is invalid")
	if value["schema_version"] != SCHEMA_VERSION or not all(isinstance(value[key], str) and value[key] for key in ("godot_version", "godot_executable_sha256")):
		raise IdentityError("engine identity lock values are invalid")
	return {**value, "lock_path": str(path), "lock_sha256": sha256_file(path)}


def verify(executable_text: str, *, cwd: Path, lock_path: Path | None = None) -> dict[str, Any]:
	executable = _absolute_executable(executable_text)
	lock = read_lock(lock_path)
	actual = probe(executable, cwd=cwd)
	return {
		"lock_path": lock["lock_path"], "lock_sha256": lock["lock_sha256"],
		"expected_version": lock["godot_version"], "actual_version": actual["version"],
		"expected_executable_sha256": lock["godot_executable_sha256"],
		"actual_executable_sha256": actual["executable_sha256"],
		"actual_executable_path": actual["actual_executable_path"],
		"version_matches": actual["version"] == lock["godot_version"],
		"binary_matches": actual["executable_sha256"] == lock["godot_executable_sha256"],
		"probe": actual,
	}


def write_lock(executable_text: str, *, cwd: Path, lock_path: Path | None = None) -> dict[str, Any]:
	executable = _absolute_executable(executable_text)
	actual = probe(executable, cwd=cwd)
	path = lock_path or default_lock_path()
	payload = {"schema_version": SCHEMA_VERSION, "godot_version": actual["version"], "godot_executable_sha256": actual["executable_sha256"]}
	path.parent.mkdir(parents=True, exist_ok=True)
	with tempfile.NamedTemporaryFile("w", encoding="utf-8", dir=path.parent, delete=False) as temporary:
		json.dump(payload, temporary, ensure_ascii=False, indent=2, sort_keys=True)
		temporary.write("\n")
		temporary_path = Path(temporary.name)
	os.replace(temporary_path, path)
	return {**actual, "lock_path": str(path.resolve()), "lock_sha256": sha256_file(path)}


def main() -> int:
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument("mode", choices=("generate", "verify"))
	parser.add_argument("--godot-executable", required=True)
	parser.add_argument("--lock-path", type=Path)
	args = parser.parse_args()
	try:
		result = write_lock(
			args.godot_executable, cwd=Path.cwd(), lock_path=args.lock_path
		) if args.mode == "generate" else verify(
			args.godot_executable, cwd=Path.cwd(), lock_path=args.lock_path
		)
	except IdentityError as error:
		print(json.dumps({"passed": False, "error": str(error)}, sort_keys=True))
		return 1
	passed = args.mode == "generate" or (
		result["version_matches"] and result["binary_matches"]
	)
	print(json.dumps({"passed": passed, **result}, ensure_ascii=False, sort_keys=True))
	return 0 if passed else 1


if __name__ == "__main__":
	raise SystemExit(main())

