#!/usr/bin/env python3
"""Build immutable R39 validation-harness preflight release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R39-VALIDATION-HARNESS-PREFLIGHT-01"
PARENT = "CH01-R38-WINDOW-ROLE-RESEARCH-ROUTING-01"
CUTOVER_PARENT = "173b84024b4da78f3cd51f6ab283c62b595eaa18"
CHANGED = ("ENG-RUN-VALIDATION-001",)
REVIEW_REL = "docs/reviews/gov_validation_harness_failure_prevention_01/README.md"


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def module_item(doc_root: Path) -> dict:
    relative = "domains/eng/ENG-RUN-VALIDATION-001/r0004.md"
    path = doc_root / relative
    return {
        "module_id": "ENG-RUN-VALIDATION-001",
        "title": "单局实现与验证合同",
        "domain": "ENG",
        "revision": 4,
        "path": relative,
        "sha256": digest(path),
        "git_blob": blob(path),
        "dependencies": ["GD-RUN-FLOW-001", "GD-RESULTS-001", "ENG-ARCH-001"],
        "related": ["GD-FEEDBACK-001"],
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
    modules = [replacement if item["module_id"] == replacement["module_id"] else dict(item) for item in parent_manifest["modules"]]

    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    for index, item in enumerate(catalog["modules"]):
        if item["module_id"] == replacement["module_id"]:
            catalog["modules"][index] = {
                **replacement,
                "owner": "游戏代码设计窗口",
                "scope": "完整单局实现顺序、证据门禁、复杂运行与GUI验证可信性",
                "exclusions": "当前PASS计数、具体业务判定结果与用户接受结论",
                "status": "published",
                "change_type": "semantic",
            }
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    boundary = {
        "complex_validation_risk_triggered_only": True,
        "production_validation_codesign_required": True,
        "environment_readiness_before_expensive_matrix": True,
        "cold_import_is_product_validation": False,
        "copy_other_worktree_godot_cache_allowed": False,
        "api_and_type_existence_preflight_required": True,
        "before_after_timepoint_table_required": True,
        "derived_assertion_count_required": True,
        "smoke_is_product_pass": False,
        "five_failure_classes_required": True,
        "product_freeze_on_harness_or_environment_defect": True,
        "expensive_run_tuple_budget_required": True,
        "real_input_signal_business_state_required": True,
        "cost_categories_required": True,
        "release_tests_claim_godot_behavior_execution": False,
        "lifecycle_algorithm_changed": False,
        "research_trigger_or_budget_changed": False,
    }
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 33,
        "changed_modules": list(CHANGED),
        "unchanged_module_count": 32,
        "validation_harness_preflight_boundary": boundary,
    })
    write_json(plan_path, plan)

    review_path = repo / REVIEW_REL
    evidence = {
        "schema_version": 1,
        "task_id": "GOV-VALIDATION-HARNESS-FAILURE-PREVENTION-01",
        "evidence_kind": "validation_harness_failure_prevention_review",
        "review_path": REVIEW_REL,
        "review_sha256": digest(review_path),
        **boundary,
    }
    write_json(assets / "validation-harness-preflight-evidence.json", evidence)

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
        "window_role_research_routing_evidence": "window-role-research-routing-evidence.json",
        "validation_harness_preflight_evidence": "validation-harness-preflight-evidence.json",
    }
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

