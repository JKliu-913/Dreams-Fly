#!/usr/bin/env python3
"""Build immutable R44 status meta/draft design release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R44-STATUS-META-DRAFT-DESIGN-01"
PARENT = "CH01-R43-RETURN-EXIT-RESULT-PAGE-RETURN-01"
CUTOVER_PARENT = "a38e700d1ad68af3f5afdf6a94ce6cb4ebb08347"
REVIEW_REL = "docs/reviews/gdd_status_meta_draft_system_design_01/README.md"
SOURCE_SHA256 = "e8e5e7e677eb825d9d1eaba946804352d89af4690a777d1dc1c34cf96ad1b87e"


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def module_item(
    doc_root: Path,
    module_id: str,
    title: str,
    domain: str,
    revision: int,
    dependencies: list[str],
    related: list[str],
) -> dict:
    relative = f"domains/{domain.lower()}/{module_id}/r{revision:04d}.md"
    path = doc_root / relative
    return {
        "module_id": module_id,
        "title": title,
        "domain": domain,
        "revision": revision,
        "path": relative,
        "sha256": digest(path),
        "git_blob": blob(path),
        "dependencies": dependencies,
        "related": related,
    }


def boundary() -> dict:
    return {
        "single_player_profile_root": True,
        "profile_status_slice_versioned": True,
        "run_state_written_to_profile": False,
        "shared_status_protocol_typed_system_configs": True,
        "universal_status_config_or_manager_allowed": False,
        "willpower_trigger_rule": "subtract_one_threshold_preserve_overflow",
        "separate_authoritative_pending_counter": False,
        "first_version_rank_range": [1, 3],
        "rank_four_activated": False,
        "default_base_status_count": 3,
        "test_profile_base_statuses_preactivated": True,
        "future_tutorial_unlocks_same_base_statuses_once": True,
        "active_pool_capacity_test_value": 8,
        "active_pool_minimum_for_run": 3,
        "offer_count": 3,
        "offer_members_distinct": True,
        "temporary_shortage_behavior": "retain_willpower_do_not_open_or_charge",
        "reroll_requires_three_non_current_candidates": True,
        "reroll_shortage_behavior": "disabled_no_charge_no_rng_advance",
        "first_implementation_effect_type": "TIMED",
        "first_implementation_target_categories": ["tower", "hero", "enemy"],
        "core_instant_or_charge_activated": False,
        "economy_status_activated": False,
        "player_ui_or_presentation_activated": False,
        "disk_storage_activated": False,
        "development_batches": ["D1", "D2", "D3", "D4", "D5A", "D5B", "D6"],
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    parent = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))

    replacements = {
        "GD-FUTURE-001": module_item(doc_root, "GD-FUTURE-001", "后续系统设计预留", "GD", 6, ["GD-SCOPE-001"], ["ENG-ROADMAP-001", "ENG-ARCH-001", "GD-TOWER-META-001", "GD-HERO-001", "GD-ROGUE-STATUS-001"]),
        "GD-STATUS-001": module_item(doc_root, "GD-STATUS-001", "局内状态效果设计", "GD", 3, ["GD-SCOPE-001"], ["ENG-STATUS-001", "ART-CH01-FEEDBACK-001", "GD-ROGUE-STATUS-001"]),
        "GD-RUN-FLOW-001": module_item(doc_root, "GD-RUN-FLOW-001", "加载与单局流程设计", "GD", 5, ["GD-SCOPE-001", "GD-MAP-001"], ["GD-RESULTS-001", "ENG-RUN-VALIDATION-001", "GD-ROGUE-STATUS-001"]),
        "ENG-ARCH-001": module_item(doc_root, "ENG-ARCH-001", "系统架构与数据所有权", "ENG", 5, ["GD-SCOPE-001"], ["ENG-RUN-VALIDATION-001", "GD-FUTURE-001", "GD-ROGUE-STATUS-001", "ENG-STATUS-001"]),
        "ENG-STATUS-001": module_item(doc_root, "ENG-STATUS-001", "状态效果运行与验证合同", "ENG", 3, ["ENG-ARCH-001", "GD-STATUS-001"], ["ENG-RUN-VALIDATION-001", "GD-ROGUE-STATUS-001"]),
        "ENG-ROADMAP-001": module_item(doc_root, "ENG-ROADMAP-001", "系统化执行路线与激活门禁", "ENG", 4, ["GD-SCOPE-001"], ["GD-FUTURE-001", "GOV-CLOSEOUT-001", "GD-ROGUE-STATUS-001", "ENG-STATUS-001"]),
    }
    added = module_item(
        doc_root,
        "GD-ROGUE-STATUS-001",
        "状态局外成长与局内三选一设计",
        "GD",
        1,
        ["GD-SCOPE-001", "GD-STATUS-001", "GD-FUTURE-001", "GD-RUN-FLOW-001", "GD-ECON-001"],
        ["ENG-ARCH-001", "ENG-STATUS-001", "ENG-ECON-001", "ENG-ROADMAP-001", "GD-LOBBY-001"],
    )
    modules = [replacements.get(item["module_id"], dict(item)) for item in parent["modules"]]
    modules.append(added)

    assets = releases / f"{RELEASE}-assets"
    if assets.exists():
        shutil.rmtree(assets)
    shutil.copytree(releases / f"{PARENT}-assets", assets)

    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    overrides = {
        "GD-FUTURE-001": ("尚未激活系统、已迁出模块路由、可发现设计空缺与进入门禁", "当前实现完成度、具体实现授权、未确认数值与旧版本进度"),
        "GD-STATUS-001": ("局内状态底层、公共状态合同、类型化系统配置与最小可读反馈", "状态成长完成度、正式状态内容、正式数值与正式表现"),
        "GD-RUN-FLOW-001": ("加载、准备、开波、暂停、状态选择、重开、结算直返大厅与单局生命周期", "运行接口、当前实现完成度与未确认界面样式"),
        "ENG-ARCH-001": ("运行架构、系统分解、数据边界、档案／单局状态所有权、命名与迁移规则", "当前完成度、测试计数与玩法方向"),
        "ENG-STATUS-001": ("状态底层、类型化配置／执行器、单局候选、生命周期与验证门禁", "当前实现状态、正式效果内容、正式数值与玩家表现"),
        "ENG-ROADMAP-001": ("条件阶段、状态D1-D6路线、Feature Gate与系统化执行边界", "当前阶段完成度、具体任务授权与未确认内容"),
    }
    for index, item in enumerate(catalog["modules"]):
        replacement = replacements.get(item["module_id"])
        if replacement is not None:
            scope, exclusions = overrides[item["module_id"]]
            catalog["modules"][index] = {**item, **replacement, "scope": scope, "exclusions": exclusions, "status": "published", "change_type": "semantic"}
    catalog["modules"].append({
        **added,
        "owner": "策划设计窗口",
        "scope": "状态局外解锁／升级／配置、毅力、候选、重选、选择应用与分阶段开发边界",
        "exclusions": "Godot实现、正式数值、正式美术音频、磁盘存储、Rank扩展与完整十状态内容",
        "status": "published",
        "change_type": "semantic",
    })
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    design_boundary = boundary()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": sorted([*replacements, added["module_id"]]),
        "unchanged_module_count": 27,
        "status_meta_draft_design_boundary": design_boundary,
    })
    write_json(plan_path, plan)

    evidence = {
        "schema_version": 1,
        "task_id": "GDD-STATUS-META-DRAFT-SYSTEM-DESIGN-01",
        "evidence_kind": "user_confirmed_status_meta_draft_design",
        "source_sha256": SOURCE_SHA256,
        "source_line_count": 2802,
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        "user_confirmed_overflow_rule": True,
        "user_confirmed_single_profile_root": True,
        "user_confirmed_typed_system_configs": True,
        "user_confirmed_reproducibility_fingerprint": True,
        "user_confirmed_first_version_rank_one_to_three": True,
        "user_confirmed_three_default_base_statuses": True,
        **design_boundary,
    }
    write_json(assets / "status-meta-draft-design-evidence.json", evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent["fixed_inputs"].items()}
    fixed_names["status_meta_draft_design_evidence"] = "status-meta-draft-design-evidence.json"
    fixed_inputs = {
        key: {
            "path": f"项目通用资料/正式文档/releases/{RELEASE}-assets/{name}",
            "sha256": digest(assets / name),
        }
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
    published = sorted(
        path
        for path in releases.glob("CH01-R*.json")
        if json.loads(path.read_text(encoding="utf-8")).get("status") == "published"
    )
    write_json(releases / "release-index.json", {
        "schema_version": 1,
        "releases": [
            {
                "release_id": json.loads(path.read_text(encoding="utf-8"))["release_id"],
                "path": f"项目通用资料/正式文档/releases/{path.name}",
                "sha256": digest(path),
            }
            for path in published
        ],
    })
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")


if __name__ == "__main__":
    main()

