#!/usr/bin/env python3
"""Resolve and verify the tracked two-layer Godot import-sidecar closure."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
import sys
from collections import deque
from pathlib import Path, PurePosixPath


CONFIG_PATH = Path("tools/import_sidecars/import_sidecar_roots.json")
RES_PATH_RE = re.compile(r"res://[^\"'\s\)\]\},]+")
QUOTED_PATH_RE = re.compile(r"[\"']([^\"']+)[\"']")
MAIN_SCENE_RE = re.compile(r'^run/main_scene="((?:res|uid)://[^\"]+)"$', re.MULTILINE)
TEXT_EXTENSIONS = {
    ".cfg", ".gd", ".godot", ".json", ".material", ".shader", ".tres", ".tscn"
}
IMPORT_SOURCE_EXTENSIONS = {
    ".bmp", ".dae", ".exr", ".fbx", ".glb", ".gltf", ".hdr", ".jpeg", ".jpg",
    ".mp3", ".obj", ".ogg", ".otf", ".png", ".svg", ".tga", ".ttf", ".wav", ".webp"
}


class ClosureError(RuntimeError):
    pass


def run_git(repo: Path, *args: str) -> str:
    result = subprocess.run(
        ["git", *args], cwd=repo, text=True, stdout=subprocess.PIPE,
        stderr=subprocess.PIPE, check=False
    )
    if result.returncode != 0:
        raise ClosureError(f"git {' '.join(args)} failed: {result.stderr.strip()}")
    return result.stdout


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def normalize_repo_path(value: str) -> str | None:
    if value.startswith("res://"):
        value = value[6:]
    value = value.replace("\\", "/")
    path = PurePosixPath(value)
    if path.is_absolute() or ".." in path.parts:
        return None
    normalized = path.as_posix()
    return normalized if normalized not in {"", "."} else None


def is_under(path: str, prefixes: list[str]) -> bool:
    return any(path == prefix.rstrip("/") or path.startswith(prefix) for prefix in prefixes)


def extract_reference_candidates(repo: Path, path: str) -> set[str]:
    absolute = repo / path
    try:
        text = absolute.read_text(encoding="utf-8")
    except (UnicodeDecodeError, OSError) as exc:
        raise ClosureError(f"cannot read dependency source {path}: {exc}") from exc

    references: set[str] = set()
    allowed = TEXT_EXTENSIONS | IMPORT_SOURCE_EXTENSIONS
    for match in RES_PATH_RE.findall(text):
        normalized = normalize_repo_path(match)
        if normalized and PurePosixPath(normalized).suffix.lower() in allowed:
            references.add(normalized)

    if absolute.suffix.lower() == ".json":
        base = PurePosixPath(path).parent
        for value in QUOTED_PATH_RE.findall(text):
            candidate = normalize_repo_path(value)
            if not candidate or PurePosixPath(candidate).suffix.lower() not in allowed:
                continue
            resolved = candidate if value.startswith("res://") else (base / candidate).as_posix()
            if (repo / resolved).is_file():
                references.add(resolved)
    return references


def build_runtime_closure(
    repo: Path, config: dict
) -> tuple[list[str], list[str], dict[str, list[str]]]:
    project_file = normalize_repo_path(config["project_file"])
    expected_main_scene = normalize_repo_path(config["expected_main_scene"])
    if not project_file or not expected_main_scene:
        raise ClosureError("project_file or expected_main_scene is invalid")
    project_text = (repo / project_file).read_text(encoding="utf-8")
    main_scene_match = MAIN_SCENE_RE.search(project_text)
    if not main_scene_match:
        raise ClosureError("project.godot has no supported run/main_scene")
    configured_main_scene = main_scene_match.group(1)
    if configured_main_scene.startswith("res://"):
        if normalize_repo_path(configured_main_scene) != expected_main_scene:
            raise ClosureError("expected_main_scene does not match project.godot run/main_scene")
    else:
        expected_scene_text = (repo / expected_main_scene).read_text(encoding="utf-8")
        if f'uid="{configured_main_scene}"' not in expected_scene_text:
            raise ClosureError("expected_main_scene UID does not match project.godot run/main_scene")
    if expected_main_scene not in config["runtime_roots"]:
        raise ClosureError("expected_main_scene must be an explicit runtime root")

    roots: list[str] = list(config["runtime_roots"])
    roots.extend(config["locked_validation_roots"].values())
    roots.extend(config["runtime_manifests"])
    excluded: list[str] = list(config["excluded_prefixes"])
    scan_excluded: list[str] = list(config["scan_excluded_prefixes"])

    queue: deque[str] = deque()
    provenance: dict[str, list[str]] = {}
    for root in roots:
        normalized = normalize_repo_path(root)
        if not normalized or not (repo / normalized).is_file():
            raise ClosureError(f"configured root missing: {root}")
        if is_under(normalized, scan_excluded):
            raise ClosureError(f"configured root is under a Godot scan exclusion: {normalized}")
        provenance.setdefault(normalized, []).append("configured_root")
        queue.append(normalized)

    visited: set[str] = set()
    sources: set[str] = set()
    while queue:
        current = queue.popleft()
        if current in visited:
            continue
        visited.add(current)
        absolute = repo / current
        if not absolute.is_file():
            raise ClosureError(f"referenced dependency missing: {current}")
        suffix = absolute.suffix.lower()
        if suffix in IMPORT_SOURCE_EXTENSIONS:
            sources.add(current)
            continue
        if suffix not in TEXT_EXTENSIONS:
            continue
        for reference in sorted(extract_reference_candidates(repo, current)):
            if is_under(reference, scan_excluded):
                raise ClosureError(
                    f"runtime or locked validation dependency references scan-excluded path: "
                    f"{current} -> {reference}"
                )
            if is_under(reference, excluded):
                continue
            if not (repo / reference).is_file():
                raise ClosureError(f"{current} references missing path: {reference}")
            provenance.setdefault(reference, []).append(current)
            queue.append(reference)

    return sorted(visited), sorted(sources), provenance


def load_cold_scan_records(repo: Path, config: dict) -> list[dict]:
    manifest_path = normalize_repo_path(config["cold_scan_manifest"])
    if not manifest_path or not (repo / manifest_path).is_file():
        raise ClosureError("cold_scan_manifest is missing")
    payload = json.loads((repo / manifest_path).read_text(encoding="utf-8"))
    if set(payload) != {"schema_version", "godot_version", "records"}:
        raise ClosureError("cold_scan_manifest has unknown or missing top-level fields")
    if payload["schema_version"] != 1 or payload["godot_version"] != config["godot_version"]:
        raise ClosureError("cold_scan_manifest schema or Godot version mismatch")
    records = payload["records"]
    if not isinstance(records, list):
        raise ClosureError("cold_scan_manifest records must be a list")
    expected_fields = {"source", "source_sha256", "sidecar", "sidecar_sha256"}
    seen_sources: set[str] = set()
    seen_sidecars: set[str] = set()
    normalized_records: list[dict] = []
    for raw in records:
        if not isinstance(raw, dict) or set(raw) != expected_fields:
            raise ClosureError("cold_scan_manifest record has unknown or missing fields")
        source = normalize_repo_path(str(raw["source"]))
        sidecar = normalize_repo_path(str(raw["sidecar"]))
        if not source or not sidecar or sidecar != f"{source}.import":
            raise ClosureError(f"invalid cold-scan source/sidecar mapping: {raw}")
        if source in seen_sources or sidecar in seen_sidecars:
            raise ClosureError(f"duplicate cold-scan record: {source}")
        seen_sources.add(source)
        seen_sidecars.add(sidecar)
        normalized_records.append({**raw, "source": source, "sidecar": sidecar})
    return sorted(normalized_records, key=lambda record: record["sidecar"])


def filesystem_sidecars(repo: Path) -> set[str]:
    found: set[str] = set()
    for path in repo.rglob("*.import"):
        relative = path.relative_to(repo).as_posix()
        if relative.startswith(".git/") or relative.startswith(".godot/"):
            continue
        found.add(relative)
    return found


def write_reports(
    repo: Path,
    closure: list[str],
    runtime_sources: list[str],
    provenance: dict[str, list[str]],
    cold_records: list[dict],
    json_path: Path | None,
    tsv_path: Path | None,
    godot_version: str,
) -> None:
    records: list[dict] = []
    for source in runtime_sources:
        sidecar = f"{source}.import"
        records.append({
            "layer": "runtime_required",
            "source": source,
            "source_sha256": sha256(repo / source),
            "sidecar": sidecar,
            "sidecar_sha256": sha256(repo / sidecar) if (repo / sidecar).is_file() else None,
            "referred_by": sorted(set(provenance.get(source, []))),
        })
    for record in cold_records:
        records.append({
            "layer": "cold_scan_generated",
            **record,
            "referred_by": ["Godot 4.6.1 deterministic project scan"],
        })
    payload = {
        "schema_version": 2,
        "godot_version": godot_version,
        "runtime_dependency_file_count": len(closure),
        "runtime_required_count": len(runtime_sources),
        "cold_scan_generated_count": len(cold_records),
        "reproducibility_closure_count": len(records),
        "records": records,
    }
    if json_path:
        destination = repo / json_path
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if tsv_path:
        destination = repo / tsv_path
        destination.parent.mkdir(parents=True, exist_ok=True)
        lines = ["layer\tsource\tsource_sha256\tsidecar\tsidecar_sha256\treferred_by"]
        for record in records:
            lines.append("\t".join([
                record["layer"], record["source"], record["source_sha256"], record["sidecar"],
                record["sidecar_sha256"] or "MISSING", ";".join(record["referred_by"]),
            ]))
        destination.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", default=".")
    parser.add_argument("--report-json")
    parser.add_argument("--report-tsv")
    parser.add_argument("--allow-missing-sidecars", action="store_true")
    args = parser.parse_args()

    repo = Path(args.repo).resolve()
    config = json.loads((repo / CONFIG_PATH).read_text(encoding="utf-8"))
    errors: list[str] = []
    try:
        closure, runtime_sources, provenance = build_runtime_closure(repo, config)
        cold_records = load_cold_scan_records(repo, config)
    except (ClosureError, json.JSONDecodeError, KeyError) as exc:
        print(f"FAIL {exc}")
        return 1

    tracked = set(run_git(repo, "ls-files").splitlines())
    tracked_sidecars = {path for path in tracked if path.endswith(".import")}
    runtime_sidecars = {f"{source}.import" for source in runtime_sources}
    cold_sidecars = {record["sidecar"] for record in cold_records}
    expected_sidecars = runtime_sidecars | cold_sidecars
    scan_excluded: list[str] = list(config["scan_excluded_prefixes"])

    overlap = sorted(runtime_sidecars & cold_sidecars)
    for sidecar in overlap:
        errors.append(f"sidecar appears in both closure layers: {sidecar}")

    for prefix in scan_excluded:
        marker = f"{prefix.rstrip('/')}/.gdignore"
        if marker not in tracked:
            errors.append(f"scan-excluded directory lacks tracked .gdignore: {marker}")

    source_records = [
        (source, f"{source}.import", None, None) for source in runtime_sources
    ] + [
        (record["source"], record["sidecar"], record["source_sha256"], record["sidecar_sha256"])
        for record in cold_records
    ]
    for source, sidecar, expected_source_hash, expected_sidecar_hash in source_records:
        if is_under(source, scan_excluded):
            errors.append(f"closure source is under scan-excluded directory: {source}")
        if not (repo / source).is_file():
            errors.append(f"closure source is missing: {source}")
            continue
        if source not in tracked:
            errors.append(f"closure import source is not Git tracked: {source}")
        if expected_source_hash and sha256(repo / source) != expected_source_hash:
            errors.append(f"cold-scan source hash mismatch: {source}")
        if not (repo / sidecar).is_file():
            errors.append(f"closure import source lacks sidecar file: {source}")
        elif expected_sidecar_hash and sha256(repo / sidecar) != expected_sidecar_hash:
            errors.append(f"cold-scan sidecar hash mismatch: {sidecar}")
        if sidecar not in tracked and not args.allow_missing_sidecars:
            errors.append(f"closure import source lacks tracked sidecar: {source}")
        ignored = subprocess.run(
            ["git", "check-ignore", "--no-index", "-q", "--", sidecar], cwd=repo, check=False
        ).returncode == 0
        if ignored:
            errors.append(f"closure sidecar hidden by Git ignore/exclude: {sidecar}")

    for extra in sorted(tracked_sidecars - expected_sidecars):
        errors.append(f"tracked sidecar is outside reproducibility closure: {extra}")
    for missing in sorted(expected_sidecars - tracked_sidecars):
        if not args.allow_missing_sidecars:
            errors.append(f"reproducibility sidecar is not tracked: {missing}")

    present_sidecars = filesystem_sidecars(repo)
    for extra in sorted(present_sidecars - expected_sidecars):
        errors.append(f"filesystem has sidecar outside reproducibility closure: {extra}")
    for prefix in scan_excluded:
        for path in sorted(path for path in present_sidecars if is_under(path, [prefix])):
            errors.append(f"scan-excluded directory generated sidecar: {path}")

    tracked_godot_cache = sorted(path for path in tracked if path == ".godot" or path.startswith(".godot/"))
    for path in tracked_godot_cache:
        errors.append(f"Godot cache must not be tracked: {path}")

    write_reports(
        repo, closure, runtime_sources, provenance, cold_records,
        Path(args.report_json) if args.report_json else None,
        Path(args.report_tsv) if args.report_tsv else None,
        str(config["godot_version"]),
    )

    if errors:
        for error in errors:
            print(f"FAIL {error}")
        print(
            f"Result: FAIL ({len(errors)} errors; {len(runtime_sidecars)} runtime_required; "
            f"{len(cold_sidecars)} cold_scan_generated)"
        )
        return 1
    sidecar_label = "sidecars present" if args.allow_missing_sidecars else "tracked sidecars"
    print(
        f"PASS import-sidecar closure ({len(runtime_sidecars)} runtime_required; "
        f"{len(cold_sidecars)} cold_scan_generated; {len(expected_sidecars)} {sidecar_label})"
    )
    print("PASS scan-excluded directories are unreferenced and generated zero sidecars")
    print("PASS .godot cache is not tracked")
    return 0


if __name__ == "__main__":
    sys.exit(main())

