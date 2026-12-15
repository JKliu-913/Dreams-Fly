#!/usr/bin/env python3
"""Build immutable R34 tower-meta progression design release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_design_source_coverage import build_inventory, canonical_json, validate_coverage


RELEASE = "CH01-R34-TOWER-META-PROGRESSION-DESIGN-01"
PARENT = "CH01-R33-LOBBY-NAVIGATION-CONTRACT-01"
CUTOVER_PARENT = "e4ca57c2dcf93284fe8856e8d2bc4baab27463ef"
CHANGED = ("GD-FUTURE-001", "GD-LOBBY-001")
NEW_MODULE = "GD-TOWER-META-001"
REVIEW_REL = "docs/reviews/gdd_tower_meta_progression_design_01/README.md"
TEXT_SOURCE_SHA256 = "fb0efb18cc240b603e7b81012b86a6d56166c9ba6acba718c383102845537ad2"
IMAGE_SOURCE_SHA256 = "a97317007e86481cce1417677f6b52313c33079f2f3bcc623fda2b9c5d4adc6e"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def blob(path: Path) -> str:
    data = path.read_bytes()
    return hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def module_item(doc_root: Path, module_id: str, title: str, revision: int, dependencies: list[str], related: list[str]) -> dict:
    relative = f"domains/gd/{module_id}/r{revision:04d}.md"
    path = doc_root / relative
    return {
        "module_id": module_id,
        "title": title,
        "domain": "GD",
        "revision": revision,
        "path": relative,
        "sha256": digest(path),
        "git_blob": blob(path),
        "dependencies": dependencies,
        "related": related,
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_catalog = json.loads((releases / f"{PARENT}-assets/module-catalog.json").read_text(encoding="utf-8"))
    parent_assets = releases / f"{PARENT}-assets"
    assets = releases / f"{RELEASE}-assets"
    if assets.exists():
        shutil.rmtree(assets)
    assets.mkdir(parents=True)
    for source in parent_assets.iterdir():
        if source.is_file():
            shutil.copy2(source, assets / source.name)

    replacements = {
        "GD-FUTURE-001": module_item(
            doc_root, "GD-FUTURE-001", "后续系统设计预留", 4,
            ["GD-SCOPE-001"], ["ENG-ROADMAP-001", "ENG-ARCH-001", NEW_MODULE],
        ),
        "GD-LOBBY-001": module_item(
            doc_root, "GD-LOBBY-001", "大厅基础框架设计", 3,
            ["GD-SCOPE-001"], ["GD-FUTURE-001", NEW_MODULE, "ENG-ROADMAP-001", "ENG-ARCH-001"],
        ),
    }
    tower_meta = module_item(
        doc_root, NEW_MODULE, "塔局外成长与局内路线设计", 1,
        ["GD-SCOPE-001", "GD-TOWER-001", "GD-FUTURE-001", "GD-LOBBY-001"],
        ["GD-ECON-001", "GD-STATUS-001", "ENG-ARCH-001", "ENG-COMBAT-001", "ENG-ECON-001", "ENG-ROADMAP-001"],
    )
    modules = [replacements.get(item["module_id"], dict(item)) for item in parent_manifest["modules"]]
    modules.append(tower_meta)

    catalog_modules = []
    for item in parent_catalog["modules"]:
        replacement = replacements.get(item["module_id"])
        if replacement is None:
            catalog_modules.append(dict(item))
            continue
        if item["module_id"] == "GD-FUTURE-001":
            catalog_modules.append({
                **replacement,
                "owner": "策划设计窗口",
                "scope": "尚未激活系统的已确认边界、已迁出模块路由与进入条件",
                "exclusions": "当前实现完成度、塔局外成长重复正文、未确认数值与旧版本进度",
                "status": "published",
                "change_type": "semantic",
            })
        else:
            catalog_modules.append({
                **replacement,
                "owner": "策划设计窗口",
                "scope": "大厅基础界面、测试关卡链路、只读星星摘要与塔系统目标入口",
                "exclusions": "塔系统内部规则、其它局外子系统、正式美术音频、数值平衡与完整循环",
                "status": "published",
                "change_type": "semantic",
            })
    catalog_modules.append({
        **tower_meta,
        "owner": "策划设计窗口",
        "scope": "塔解锁、六级局外成长、局内实例路线、转职、塔页面、持久化与单局连接边界",
        "exclusions": "正式技能／转职内容、正式数值、美术、代码结构、星星来源与当前实现完成度",
        "status": "published",
        "change_type": "semantic",
    })
    catalog = {"schema_version": 2, "authority_pointer": f"releases/{RELEASE}.json", "modules": catalog_modules}
    write_json(assets / "module-catalog.json", catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    source_plan_path = assets / "lobby-source-plan.json"
    source_plan = json.loads(source_plan_path.read_text(encoding="utf-8"))
    source_plan["discovery_roots"][0]["exclude_rules"] = [
        {"glob": "r0002.md", "basis": "旧不可变修订；大厅迁移以R31实际发布的r0003为唯一来源"},
        {"glob": "r0004.md", "basis": "R34当前目标修订；来源处置仍以其父修订r0003为候选来源"},
    ]
    write_json(source_plan_path, source_plan)
    inventory_path = assets / "lobby-source-inventory.json"
    write_json(inventory_path, build_inventory(repo, source_plan))

    dispositions_path = assets / "lobby-section-dispositions.json"
    dispositions = json.loads(dispositions_path.read_text(encoding="utf-8"))
    for row in dispositions["dispositions"]:
        if row["target"] == "module:GD-LOBBY-001@r2":
            row["target"] = "module:GD-LOBBY-001@r3"
            row["note"] = "大厅来源章节继续由大厅r3承担，并新增塔系统目标入口"
        elif row["target"] == "module:GD-FUTURE-001@r3":
            row["target"] = "module:GD-FUTURE-001@r4"
    dispositions["inventory_sha256"] = digest(inventory_path)
    write_json(dispositions_path, dispositions)

    review_path = repo / REVIEW_REL
    evidence = {
        "schema_version": 1,
        "task_id": "GDD-TOWER-META-PROGRESSION-DESIGN-01",
        "evidence_kind": "user_confirmed_tower_meta_design_trace",
        "source_hashes": {
            "pasted_text_sha256": TEXT_SOURCE_SHA256,
            "ui_structure_reference_sha256": IMAGE_SOURCE_SHA256,
        },
        "review_path": REVIEW_REL,
        "review_sha256": digest(review_path),
        "image_role": "information_architecture_reference_only",
        "formal_skill_content_activated": False,
        "godot_implementation_activated": False,
    }
    write_json(assets / "tower-meta-design-evidence.json", evidence)

    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 33,
        "changed_modules": ["GD-FUTURE-001", "GD-LOBBY-001", NEW_MODULE],
        "unchanged_module_count": 30,
        "lobby_navigation_boundary": {
            "design_contract_activated": True,
            "godot_implementation_activated": False,
            "project_launch_target": "lobby",
            "visible_currency_ids": ["star_balance"],
            "enabled_entry_ids": ["level", "tower"],
            "disabled_entry_ids": ["hero", "status", "reward", "settings"],
            "test_level": {"level_id": "ch01_test_level", "scene_path": "res://ch01_demo_scene.tscn"},
            "tower_system_design_activated": True,
            "tower_system_runtime_activated": False,
            "formal_art_or_audio_activated": False,
        },
        "tower_meta_progression_boundary": {
            "unlock_types": ["STORY", "FRAGMENT"],
            "universal_fragment_systems": ["hero", "tower"],
            "default_unlocked_tower": "antibody_emission_node",
            "workflow_test_tower_name": "第二座塔测试",
            "workflow_test_tower_formal_content": False,
            "first_stage_meta_level_count": 6,
            "runtime_level_count_hardcoded": False,
            "main_route_choice_level": 3,
            "route_auto_effect_level": 4,
            "within_route_choice_level": 5,
            "route_final_effect_level": 6,
            "promotion_persistent_and_exclusive": True,
            "run_route_persisted_to_profile": False,
            "all_unlocked_families_available_without_loadout": True,
            "formal_skill_or_promotion_content_activated": False,
            "development_research_before_godot_required": True,
            "data_driven_no_id_special_cases_required": True,
        },
    })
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
        "tower_meta_design_evidence": "tower-meta-design-evidence.json",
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
    validate_coverage(repo, source_plan_path, inventory_path, dispositions_path)


if __name__ == "__main__":
    main()

