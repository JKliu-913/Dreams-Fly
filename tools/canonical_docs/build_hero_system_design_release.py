#!/usr/bin/env python3
"""Build immutable R37 hero-system design release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import build_inventory, canonical_json, validate_coverage


RELEASE = "CH01-R37-HERO-SYSTEM-DESIGN-01"
PARENT = "CH01-R36-TOWER-CHOICE-TOOLTIP-01"
CUTOVER_PARENT = "6b6c94dcbf7da1d25701698f9e5281241aa2b699"
CHANGED = ("GD-HERO-001", "GD-FUTURE-001", "GD-LOBBY-001")
REVIEW_REL = "docs/reviews/gdd_hero_system_design_01/README.md"
TEXT_SOURCE_SHA256 = "4639497d6d971602f8035114832b3b298c2932199b4390645f2994fb217c04e8"
IMAGE_SOURCE_SHA256 = "2b49461eb43a591d81f05c3cb703b9707d47a9ddcba7d27c096e39f95686c6e4"


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def module_item(
    doc_root: Path,
    module_id: str,
    title: str,
    revision: int,
    dependencies: list[str],
    related: list[str],
) -> dict:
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
    parent_assets = releases / f"{PARENT}-assets"
    assets = releases / f"{RELEASE}-assets"
    if assets.exists():
        shutil.rmtree(assets)
    shutil.copytree(parent_assets, assets)

    replacements = {
        "GD-HERO-001": module_item(
            doc_root,
            "GD-HERO-001",
            "英雄局外成长、编组与单局投影设计",
            3,
            ["GD-SCOPE-001", "GD-WORLD-001", "GD-ECON-001", "GD-FUTURE-001", "GD-LOBBY-001"],
            ["GD-STATUS-001", "ENG-ARCH-001", "ENG-COMBAT-001", "ENG-ECON-001", "ENG-ROADMAP-001", "ART-HERO-001"],
        ),
        "GD-FUTURE-001": module_item(
            doc_root,
            "GD-FUTURE-001",
            "后续系统设计预留",
            5,
            ["GD-SCOPE-001"],
            ["ENG-ROADMAP-001", "ENG-ARCH-001", "GD-TOWER-META-001", "GD-HERO-001"],
        ),
        "GD-LOBBY-001": module_item(
            doc_root,
            "GD-LOBBY-001",
            "大厅基础框架设计",
            4,
            ["GD-SCOPE-001"],
            ["GD-FUTURE-001", "GD-TOWER-META-001", "GD-HERO-001", "ENG-ROADMAP-001", "ENG-ARCH-001"],
        ),
    }
    modules = [replacements.get(item["module_id"], dict(item)) for item in parent_manifest["modules"]]

    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    catalog_overrides = {
        "GD-HERO-001": {
            "owner": "策划设计窗口",
            "scope": "英雄身份、激活、局外成长、五人编组、常驻英雄卡、派遣、技能能力、主城分支与安全单局投影",
            "exclusions": "Godot实现、正式数值、正式第二英雄、正式美术音频、正式存储与多英雄并行完成度",
        },
        "GD-FUTURE-001": {
            "owner": "策划设计窗口",
            "scope": "尚未激活系统、已迁出模块路由、可发现设计空缺与进入门禁",
            "exclusions": "当前实现完成度、具体实现授权、未确认数值与旧版本进度",
        },
        "GD-LOBBY-001": {
            "owner": "策划设计窗口",
            "scope": "大厅基础界面、测试关卡、只读星星摘要、塔入口、英雄目标入口与阶段边界",
            "exclusions": "英雄／塔内部规则、状态／奖励、正式选关、存储、正式资源与完整循环",
        },
    }
    for index, item in enumerate(catalog["modules"]):
        replacement = replacements.get(item["module_id"])
        if replacement is not None:
            catalog["modules"][index] = {
                **replacement,
                **catalog_overrides[item["module_id"]],
                "status": "published",
                "change_type": "semantic",
            }
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    source_plan_path = assets / "lobby-source-plan.json"
    source_plan = json.loads(source_plan_path.read_text(encoding="utf-8"))
    source_plan["discovery_roots"][0]["exclude_rules"] = [
        {"glob": "r0002.md", "basis": "旧不可变修订；大厅迁移以R31实际发布的r0003为唯一来源"},
        {"glob": "r0004.md", "basis": "R34已发布修订；来源处置仍以其父修订r0003为候选来源"},
        {"glob": "r0005.md", "basis": "R37当前目标修订；来源处置仍以其首次迁移来源r0003为候选来源"},
    ]
    write_json(source_plan_path, source_plan)
    inventory_path = assets / "lobby-source-inventory.json"
    write_json(inventory_path, build_inventory(repo, source_plan))

    dispositions_path = assets / "lobby-section-dispositions.json"
    dispositions = json.loads(dispositions_path.read_text(encoding="utf-8"))
    for row in dispositions["dispositions"]:
        if row["target"] == "module:GD-LOBBY-001@r3":
            row["target"] = "module:GD-LOBBY-001@r4"
            row["note"] = "大厅来源章节继续由大厅r4承担，并登记英雄设计激活与运行失败关闭边界"
        elif row["target"] == "module:GD-FUTURE-001@r4":
            row["target"] = "module:GD-FUTURE-001@r5"
    dispositions["inventory_sha256"] = digest(inventory_path)
    write_json(dispositions_path, dispositions)

    review_path = repo / REVIEW_REL
    evidence = {
        "schema_version": 1,
        "task_id": "GDD-HERO-SYSTEM-DESIGN-01",
        "evidence_kind": "user_confirmed_hero_system_design_trace",
        "source_hashes": {
            "pasted_text_sha256": TEXT_SOURCE_SHA256,
            "ui_structure_reference_sha256": IMAGE_SOURCE_SHA256,
        },
        "source_line_count": 2396,
        "source_section_count": 93,
        "review_path": REVIEW_REL,
        "review_sha256": digest(review_path),
        "image_role": "information_architecture_reference_only",
        "legacy_draw_shuffle_discard_rotation_superseded": True,
        "formal_second_hero_activated": False,
        "multi_hero_runtime_activated": False,
        "godot_implementation_activated": False,
        "development_research_assessment_required_before_implementation": True,
    }
    write_json(assets / "hero-system-design-evidence.json", evidence)

    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 33,
        "changed_modules": list(CHANGED),
        "unchanged_module_count": 30,
        "lobby_navigation_boundary": {
            "design_contract_activated": True,
            "godot_implementation_activated": False,
            "project_launch_target": "lobby",
            "visible_currency_ids": ["star_balance"],
            "enabled_entry_ids": ["level", "tower"],
            "design_activated_runtime_disabled_entry_ids": ["hero"],
            "disabled_entry_ids": ["status", "reward", "settings"],
            "test_level": {"level_id": "ch01_test_level", "scene_path": "res://ch01_demo_scene.tscn"},
            "hero_system_design_activated": True,
            "hero_system_runtime_activated": False,
            "formal_art_or_audio_activated": False,
        },
        "hero_system_design_boundary": {
            "formal_hero_ids": ["macrophage_shooter"],
            "workflow_test_display_names": ["测试1", "测试2", "测试3", "测试4"],
            "workflow_test_profiles_are_formal_heroes": False,
            "squad_capacity_configured_test_value": 5,
            "battle_cards_persistent_and_ordered_by_squad": True,
            "draw_shuffle_discard_rotation_superseded": True,
            "dispatch_currency": "immunity",
            "dispatch_charge_on_legal_success_only": True,
            "first_and_redeploy_cost_same_profile_value": True,
            "run_snapshot_immutable": True,
            "first_stage_runtime_hero_count": 1,
            "multi_hero_runtime_activated": False,
            "multi_roster_formula_gate": "FUTURE-GAP-COMBAT-FORMULA-MULTI-ROSTER-01",
            "representative_skill_types": ["SELF_AOE", "SINGLE_TARGET_ATTACK", "TARGETED_AOE", "MULTI_TARGET_ATTACK"],
            "all_eight_skill_types_runtime_activated": False,
            "normal_attack_targeting_changed": False,
            "core_first_stage_growth_stats": ["max_hp"],
            "core_free_skin_selection": False,
            "fragment_to_star_runtime_activated": False,
            "hero_reset_transaction_activated": False,
            "disk_storage_activated": False,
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
        "tower_meta_storage_deferral_evidence": "tower-meta-storage-deferral-evidence.json",
        "tower_choice_tooltip_evidence": "tower-choice-tooltip-evidence.json",
        "hero_system_design_evidence": "hero-system-design-evidence.json",
    }
    fixed_inputs = {
        key: {"path": f"项目通用资料/正式文档/releases/{RELEASE}-assets/{name}", "sha256": digest(assets / name)}
        for key, name in fixed_names.items()
    }
    status_bytes = subprocess.run(
        ["git", "show", f"{CUTOVER_PARENT}:项目通用资料/项目记忆/当前状态.md"],
        cwd=repo,
        check=True,
        stdout=subprocess.PIPE,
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
    release_index["releases"].append({
        "release_id": RELEASE,
        "path": f"项目通用资料/正式文档/releases/{RELEASE}.json",
        "sha256": digest(manifest_path),
    })
    write_json(index_path, release_index)
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")
    validate_coverage(repo, source_plan_path, inventory_path, dispositions_path)


if __name__ == "__main__":
    main()

