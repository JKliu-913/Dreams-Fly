#!/usr/bin/env python3
"""Build immutable R33 lobby-navigation contract release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_design_source_coverage import canonical_json, validate_coverage


RELEASE = "CH01-R33-LOBBY-NAVIGATION-CONTRACT-01"
PARENT = "CH01-R32-LOBBY-DESIGN-CONTRACT-01"
CUTOVER_PARENT = "d24d577d152936354b8323a78eecf3b35e20f707"
MODULE = "GD-LOBBY-001"
SOURCE_MODULE = "GD-FUTURE-001"
LOBBY_SECTION_TITLE = "14.2 Lobby（大厅）已确认的当前设计边界"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def blob(path: Path) -> str:
    data = path.read_bytes()
    return hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_catalog = json.loads((releases / f"{PARENT}-assets/module-catalog.json").read_text(encoding="utf-8"))
    parent_assets = releases / f"{PARENT}-assets"
    assets = releases / f"{RELEASE}-assets"
    assets.mkdir(parents=True, exist_ok=True)
    for source in parent_assets.iterdir():
        if source.is_file():
            shutil.copy2(source, assets / source.name)

    module_path = doc_root / "domains/gd/GD-LOBBY-001/r0002.md"
    module_item = {
        "module_id": MODULE,
        "title": "大厅基础框架设计",
        "domain": "GD",
        "revision": 2,
        "path": "domains/gd/GD-LOBBY-001/r0002.md",
        "sha256": digest(module_path),
        "git_blob": blob(module_path),
        "dependencies": ["GD-SCOPE-001"],
        "related": ["GD-FUTURE-001", "ENG-ROADMAP-001", "ENG-ARCH-001"],
    }
    modules = [module_item if item["module_id"] == MODULE else dict(item) for item in parent_manifest["modules"]]
    catalog_modules = []
    for item in parent_catalog["modules"]:
        if item["module_id"] == MODULE:
            catalog_modules.append({
                **module_item,
                "owner": "策划设计窗口",
                "scope": "大厅基础界面、测试呈现、只读星星展示、最小测试关卡入口与首批实现边界",
                "exclusions": "正式选关、子系统规则、存档实现、正式美术音频、数值平衡与完整局外循环",
                "status": "published",
                "change_type": "semantic",
            })
        else:
            catalog_modules.append(dict(item))
    catalog = {"schema_version": 2, "authority_pointer": f"releases/{RELEASE}.json", "modules": catalog_modules}
    write_json(assets / "module-catalog.json", catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    dispositions_path = assets / "lobby-section-dispositions.json"
    dispositions = json.loads(dispositions_path.read_text(encoding="utf-8"))
    lobby_rows = [row for row in dispositions["dispositions"] if row["target"] == "module:GD-LOBBY-001@r1"]
    if len(lobby_rows) != 1:
        raise RuntimeError("R32 lobby source disposition mismatch")
    lobby_rows[0]["target"] = "module:GD-LOBBY-001@r2"
    lobby_rows[0]["note"] = "大厅当前设计边界继续由独立大厅模块r2承担"
    write_json(dispositions_path, dispositions)

    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 32,
        "changed_modules": [MODULE],
        "unchanged_module_count": 31,
        "lobby_navigation_boundary": {
            "design_contract_activated": True,
            "godot_implementation_activated": False,
            "project_launch_target": "lobby",
            "visible_currency_ids": ["star_balance"],
            "enabled_entry_ids": ["level"],
            "disabled_entry_ids": ["hero", "tower", "status", "reward", "settings"],
            "test_level": {"level_id": "ch01_test_level", "scene_path": "res://ch01_demo_scene.tscn"},
            "child_systems_activated": False,
            "formal_art_or_audio_activated": False,
        },
    })
    plan.pop("lobby_design_boundary", None)
    write_json(plan_path, plan)

    fixed_names = {
        "catalog": "module-catalog.json",
        "legacy_mapping": "source-to-module-map.json",
        "dynamic_dispositions": "dynamic-dispositions.json",
        "implementation_roadmap": "implementation-roadmap.md",
        "phase2_closeout": "phase2-closeout.md",
        "module_schema": "module-schema.md",
        "task_record_schema": "task-record-schema.json",
        "task_record_tools": "task-record-tools.json",
        "task_order_plan": "task-order-plan.json",
        "design_source_coverage_schema": "design-source-coverage-schema.json",
        "design_source_coverage_tools": "design-source-coverage-tools.json",
        "r30_source_coverage_evidence": "r30-source-coverage-evidence.json",
        "lobby_source_plan": "lobby-source-plan.json",
        "lobby_source_inventory": "lobby-source-inventory.json",
        "lobby_section_dispositions": "lobby-section-dispositions.json",
    }
    fixed_inputs = {
        key: {"path": f"项目通用资料/正式文档/releases/{RELEASE}-assets/{name}", "sha256": digest(assets / name)}
        for key, name in fixed_names.items()
    }
    status_bytes = subprocess.run(
        ["git", "show", f"{CUTOVER_PARENT}:项目通用资料/项目记忆/当前状态.md"],
        cwd=repo, check=True, stdout=subprocess.PIPE,
    ).stdout
    manifest = {
        "schema_version": 3,
        "release_id": RELEASE,
        "status": "published",
        "authority": "canonical_markdown_modules",
        "cutover_parent_commit": CUTOVER_PARENT,
        "atomic_cutover_commit": "verified_by_git_parent_and_execution_return_not_self_referenced",
        "parent_release_id": PARENT,
        "modules": modules,
        "fixed_inputs": fixed_inputs,
        "historical_status_snapshot": {
            "historical_snapshot_only": True,
            "path": "项目通用资料/项目记忆/当前状态.md",
            "sha256_at_cutover_parent": hashlib.sha256(status_bytes).hexdigest(),
            "note": "仅记录构建时父基线；实时状态必须读取稳定路径。",
        },
    }
    manifest_path = releases / f"{RELEASE}.json"
    write_json(manifest_path, manifest)
    index_path = releases / "release-index.json"
    release_index = json.loads(index_path.read_text(encoding="utf-8"))
    release_index["releases"] = [item for item in release_index["releases"] if item["release_id"] != RELEASE]
    release_index["releases"].append({"release_id": RELEASE, "path": f"项目通用资料/正式文档/releases/{RELEASE}.json", "sha256": digest(manifest_path)})
    write_json(index_path, release_index)
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")
    validate_coverage(repo, assets / "lobby-source-plan.json", assets / "lobby-source-inventory.json", dispositions_path)


if __name__ == "__main__":
    main()

