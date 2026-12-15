#!/usr/bin/env python3
"""Compare two independent cold imports and emit the deterministic scan layer."""

from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path

from verify_import_sidecars import CONFIG_PATH, build_runtime_closure, is_under


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def sidecars(repo: Path) -> dict[str, str]:
    result: dict[str, str] = {}
    for path in repo.rglob("*.import"):
        relative = path.relative_to(repo).as_posix()
        if relative.startswith(".git/") or relative.startswith(".godot/"):
            continue
        result[relative] = sha256(path)
    return result


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo-a", required=True)
    parser.add_argument("--repo-b", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--comparison-report", required=True)
    args = parser.parse_args()

    repo_a = Path(args.repo_a).resolve()
    repo_b = Path(args.repo_b).resolve()
    config = json.loads((repo_a / CONFIG_PATH).read_text(encoding="utf-8"))
    config_b = json.loads((repo_b / CONFIG_PATH).read_text(encoding="utf-8"))
    if config != config_b:
        print("FAIL cold worktree configurations differ")
        return 1
    _, runtime_sources_a, _ = build_runtime_closure(repo_a, config)
    _, runtime_sources_b, _ = build_runtime_closure(repo_b, config_b)
    if runtime_sources_a != runtime_sources_b:
        print("FAIL runtime_required source sets differ")
        return 1
    runtime_sidecars = {f"{source}.import" for source in runtime_sources_a}
    files_a = sidecars(repo_a)
    files_b = sidecars(repo_b)
    scan_excluded = list(config["scan_excluded_prefixes"])
    excluded_a = sorted(path for path in files_a if is_under(path, scan_excluded))
    excluded_b = sorted(path for path in files_b if is_under(path, scan_excluded))
    if excluded_a or excluded_b:
        print(f"FAIL scan-excluded sidecars generated: A={excluded_a}; B={excluded_b}")
        return 1
    if set(files_a) != set(files_b):
        only_a = sorted(set(files_a) - set(files_b))
        only_b = sorted(set(files_b) - set(files_a))
        print(f"FAIL cold sidecar path sets differ: only_a={only_a}; only_b={only_b}")
        return 1
    hash_drift = sorted(path for path in files_a if files_a[path] != files_b[path])
    if hash_drift:
        print(f"FAIL cold sidecar hashes differ: {hash_drift}")
        return 1
    cold_sidecars = sorted(set(files_a) - runtime_sidecars)
    records = []
    for sidecar in cold_sidecars:
        source = sidecar[:-7]
        source_a = repo_a / source
        source_b = repo_b / source
        if not source_a.is_file() or not source_b.is_file():
            print(f"FAIL cold sidecar lacks source: {sidecar}")
            return 1
        source_hash_a = sha256(source_a)
        source_hash_b = sha256(source_b)
        if source_hash_a != source_hash_b:
            print(f"FAIL cold source hashes differ: {source}")
            return 1
        records.append({
            "source": source,
            "source_sha256": source_hash_a,
            "sidecar": sidecar,
            "sidecar_sha256": files_a[sidecar],
        })

    payload = {
        "schema_version": 1,
        "godot_version": config["godot_version"],
        "records": records,
    }
    report = {
        "schema_version": 1,
        "godot_version": config["godot_version"],
        "repo_a": str(repo_a),
        "repo_b": str(repo_b),
        "runtime_required_count": len(runtime_sidecars),
        "cold_scan_generated_count": len(cold_sidecars),
        "reproducibility_closure_count": len(files_a),
        "path_sets_identical": True,
        "sidecar_hashes_identical": True,
        "scan_excluded_generated_count": 0,
    }
    Path(args.output).write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    Path(args.comparison_report).write_text(
        json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(
        f"PASS two cold imports match: {len(runtime_sidecars)} runtime_required; "
        f"{len(cold_sidecars)} cold_scan_generated; {len(files_a)} total"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())

