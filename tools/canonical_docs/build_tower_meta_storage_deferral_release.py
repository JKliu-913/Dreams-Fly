#!/usr/bin/env python3
"""Build immutable R35 tower-meta storage-deferral release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path


RELEASE = "CH01-R35-TOWER-META-STORAGE-DEFERRAL-01"
PARENT = "CH01-R34-TOWER-META-PROGRESSION-DESIGN-01"
CUTOVER_PARENT = "ce0742c599dd2256f2616fe196411e1e0fec1140"
MODULE = "GD-TOWER-META-001"
REVIEW_REL = "docs/reviews/gdd_tower_meta_storage_deferral_01/README.md"


def canonical_json(value: object) -> bytes:
    return (json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode()


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def blob(path: Path) -> str:
    data = path.read_bytes()
    return hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def module_item(doc_root: Path) -> dict:
    relative = f"domains/gd/{MODULE}/r0002.md"
    path = doc_root / relative
    return {
        "module_id": MODULE,
        "title": "塔局外成长与局内路线设计",
        "domain": "GD",
        "revision": 2,
        "path": relative,
        "sha256": digest(path),
        "git_blob": blob(path),
        "dependencies": ["GD-SCOPE-001", "GD-TOWER-001", "GD-FUTURE-001", "GD-LOBBY-001"],
        "related": ["GD-ECON-001", "GD-STATUS-001", "ENG-ARCH-001", "ENG-COMBAT-001", "ENG-ECON-001", "ENG-ROADMAP-001"],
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

    replacement = module_item(doc_root)
    modules = [replacement if item["module_id"] == MODULE else dict(item) for item in parent_manifest["modules"]]

    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    for index, item in enumerate(catalog["modules"]):
        if item["module_id"] == MODULE:
            catalog["modules"][index] = {
                **replacement,
                "owner": "策划设计窗口",
                "scope": "塔解锁、六级局外成长、局内实例路线、转职、塔页面、玩家档案模型、分阶段存储与单局连接边界",
                "exclusions": "正式磁盘存储、跨进程恢复、正式技能／转职内容、正式数值、美术、星星来源与当前实现完成度",
                "status": "published",
                "change_type": "semantic",
            }
            break
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    review_path = repo / REVIEW_REL
    evidence = {
        "schema_version": 1,
        "task_id": "GDD-TOWER-META-STORAGE-DEFERRAL-01",
        "evidence_kind": "user_confirmed_tower_meta_storage_deferral",
        "review_path": REVIEW_REL,
        "review_sha256": digest(review_path),
        "current_repository": "InMemoryProfileRepository",
        "future_storage_task_id": "UNIFIED-PLAYER-PROFILE-STORAGE-01",
        "disk_storage_activated": False,
        "cross_process_recovery_accepted": False,
        "workflow_test_values": {
            "star_balance": 30,
            "universal_fragment_balance": 5,
            "workflow_test_tower_unlock_cost": 3,
            "meta_upgrade_costs_lv2_to_lv6": [1, 2, 3, 4, 5],
            "promotion_unlock_level": 6,
            "promotion_cost": 6,
            "promotion_reset_cost": 2,
        },
    }
    write_json(assets / "tower-meta-storage-deferral-evidence.json", evidence)

    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 33,
        "changed_modules": [MODULE],
        "unchanged_module_count": 32,
        "tower_meta_storage_boundary": {
            "unified_profile_model_required": True,
            "unique_runtime_writer_required": True,
            "repository_interface_required": True,
            "current_repository": "InMemoryProfileRepository",
            "direct_user_storage_write_forbidden": True,
            "disk_storage_activated": False,
            "cross_process_recovery_current_acceptance": False,
            "future_storage_task_id": "UNIFIED-PLAYER-PROFILE-STORAGE-01",
        },
        "tower_meta_workflow_test_values": evidence["workflow_test_values"],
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
    release_index["releases"].append({
        "release_id": RELEASE,
        "path": f"项目通用资料/正式文档/releases/{RELEASE}.json",
        "sha256": digest(manifest_path),
    })
    write_json(index_path, release_index)
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")


if __name__ == "__main__":
    main()

