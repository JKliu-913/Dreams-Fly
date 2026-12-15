#!/usr/bin/env python3
"""Build the immutable CH01-R27 task-order governance release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path


RELEASE_ID = "CH01-R27-TASK-ORDER-01"
PARENT_RELEASE = "CH01-R26-CANONICAL-01"
CUTOVER_PARENT = "c224aea704bc0995247d0762f45ca013abe2a707"
CHANGED = {
    "GOV-SOURCE-ROUTING-001",
    "GOV-WINDOWS-001",
    "GOV-TASK-LIFECYCLE-001",
    "GOV-CLOSEOUT-001",
}


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git_blob(path: Path) -> str:
    data = path.read_bytes()
    return hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def fixed(path: Path, repo: Path) -> dict[str, str]:
    return {"path": path.relative_to(repo).as_posix(), "sha256": sha256(path)}


def main() -> int:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    parent_manifest = json.loads((releases / f"{PARENT_RELEASE}.json").read_text(encoding="utf-8"))
    parent_catalog = json.loads((doc_root / "catalog/module-catalog.json").read_text(encoding="utf-8"))
    assets = releases / f"{RELEASE_ID}-assets"
    assets.mkdir(parents=True, exist_ok=True)

    inherited_names = {
        "legacy_mapping": "source-to-module-map.json",
        "dynamic_dispositions": "dynamic-dispositions.json",
        "implementation_roadmap": "implementation-roadmap.md",
        "phase2_closeout": "phase2-closeout.md",
        "module_schema": "module-schema.md",
    }
    for source_name, filename in inherited_names.items():
        source = repo / parent_manifest["fixed_inputs"][source_name]["path"]
        shutil.copyfile(source, assets / filename)

    old_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    old_catalog = {item["module_id"]: item for item in parent_catalog["modules"]}
    modules: list[dict[str, object]] = []
    catalog_modules: list[dict[str, object]] = []
    for prior in parent_manifest["modules"]:
        module_id = prior["module_id"]
        item = dict(old_modules[module_id])
        catalog_item = dict(old_catalog[module_id])
        if module_id in CHANGED:
            item["revision"] = 3
            item["path"] = f"domains/gov/{module_id}/r0003.md"
            module_path = doc_root / str(item["path"])
            item["sha256"] = sha256(module_path)
            item["git_blob"] = git_blob(module_path)
            catalog_item.update(item)
            catalog_item["change_type"] = "semantic"
        modules.append(item)
        catalog_modules.append(catalog_item)

    catalog = {
        "schema_version": parent_catalog["schema_version"],
        "authority_pointer": f"releases/{RELEASE_ID}.json",
        "modules": catalog_modules,
        "shadow_history": parent_catalog["shadow_history"],
    }
    write_json(doc_root / "catalog/module-catalog.json", catalog)
    write_json(assets / "module-catalog.json", catalog)

    schema_source = repo / "项目通用资料/项目记忆/任务生命周期/schema/task-record-schema.json"
    shutil.copyfile(schema_source, assets / "task-record-schema.json")
    tool_paths = [
        Path("tools/task_records/task_records.py"),
        Path("tools/task_records/manage_task.py"),
        Path("tools/task_records/build_task_views.py"),
        Path("tools/task_records/validate_task_records.py"),
    ]
    tool_contract = {
        "schema_version": 1,
        "authority": "immutable_tool_hash_contract",
        "sort_authority": "append_order_only",
        "recorded_at_role": "display_only",
        "formal_cli_allows_recorded_at": False,
        "tools": [fixed(repo / path, repo) for path in tool_paths],
    }
    write_json(assets / "task-record-tools.json", tool_contract)

    inherited_hashes = {
        name: parent_manifest["fixed_inputs"][name]["sha256"] for name in inherited_names
    }
    plan = {
        "schema_version": 1,
        "release_id": RELEASE_ID,
        "parent_release_id": PARENT_RELEASE,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 31,
        "changed_modules": sorted(CHANGED),
        "unchanged_module_count": 27,
        "disposition_count": 78,
        "inherited_phase2_fixed_hashes": inherited_hashes,
        "task_record_schema_version": 1,
        "ordering": {
            "authority": "append_order",
            "global_unique_contiguous": True,
            "sequence_scope": "task_local",
            "recorded_at_role": "display_only",
        },
        "two_commit_closeout": {
            "result_commit_first": True,
            "mechanical_closeout_second": True,
            "closeout_commit_self_reference_forbidden": True,
        },
        "dynamic_records_in_manifest": False,
        "frozen_compat_imported_tasks": 0,
    }
    write_json(assets / "task-order-plan.json", plan)

    fixed_inputs = {
        "catalog": fixed(assets / "module-catalog.json", repo),
        "legacy_mapping": fixed(assets / "source-to-module-map.json", repo),
        "dynamic_dispositions": fixed(assets / "dynamic-dispositions.json", repo),
        "implementation_roadmap": fixed(assets / "implementation-roadmap.md", repo),
        "phase2_closeout": fixed(assets / "phase2-closeout.md", repo),
        "module_schema": fixed(assets / "module-schema.md", repo),
        "task_record_schema": fixed(assets / "task-record-schema.json", repo),
        "task_record_tools": fixed(assets / "task-record-tools.json", repo),
        "task_order_plan": fixed(assets / "task-order-plan.json", repo),
    }
    status_path = "项目通用资料/项目记忆/当前状态.md"
    status_bytes = subprocess.run(
        ["git", "show", f"{CUTOVER_PARENT}:{status_path}"],
        cwd=repo,
        check=True,
        stdout=subprocess.PIPE,
    ).stdout
    manifest = {
        "schema_version": 3,
        "release_id": RELEASE_ID,
        "status": "published",
        "authority": "canonical_markdown_modules",
        "cutover_parent_commit": CUTOVER_PARENT,
        "atomic_cutover_commit": "verified_by_git_parent_and_execution_return_not_self_referenced",
        "parent_release_id": PARENT_RELEASE,
        "modules": modules,
        "fixed_inputs": fixed_inputs,
        "historical_status_snapshot": {
            "historical_snapshot_only": True,
            "path": status_path,
            "sha256_at_cutover_parent": hashlib.sha256(status_bytes).hexdigest(),
            "note": "仅记录构建时父基线；实时状态必须读取稳定路径。",
        },
    }
    manifest_path = releases / f"{RELEASE_ID}.json"
    write_json(manifest_path, manifest)

    release_index_path = releases / "release-index.json"
    release_index = json.loads(release_index_path.read_text(encoding="utf-8"))
    release_index["releases"] = [
        entry for entry in release_index["releases"] if entry["release_id"] != RELEASE_ID
    ] + [{
        "release_id": RELEASE_ID,
        "path": manifest_path.relative_to(repo).as_posix(),
        "sha256": sha256(manifest_path),
    }]
    release_index["releases"].sort(key=lambda item: item["release_id"])
    write_json(release_index_path, release_index)
    (releases / "CURRENT").write_text(RELEASE_ID + "\n", encoding="ascii")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

