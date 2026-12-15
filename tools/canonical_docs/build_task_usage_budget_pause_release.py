#!/usr/bin/env python3
"""Build immutable R40 task-usage budget pause release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R40-TASK-USAGE-BUDGET-PAUSE-01"
PARENT = "CH01-R39-VALIDATION-HARNESS-PREFLIGHT-01"
CUTOVER_PARENT = "f8efedbb5817274639a2c2bbf887489924fac211"
CHANGED = ("GOV-CLOSEOUT-001",)
REVIEW_REL = "docs/reviews/gov_task_usage_budget_pause_01/README.md"


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def module_item(doc_root: Path) -> dict:
    relative = "domains/gov/GOV-CLOSEOUT-001/r0004.md"
    path = doc_root / relative
    return {
        "module_id": "GOV-CLOSEOUT-001",
        "title": "停止、复盘与节点收口",
        "domain": "GOV",
        "revision": 4,
        "path": relative,
        "sha256": digest(path),
        "git_blob": blob(path),
        "dependencies": ["GOV-TASK-LIFECYCLE-001"],
        "related": ["ENG-RUN-VALIDATION-001"],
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
                "owner": "当前管理窗口",
                "scope": "停止条件、用量预算、节点复盘、证据语义和任务收口",
                "exclusions": "具体节点完成度、测试计数与账户计费归因",
                "status": "published",
                "change_type": "semantic",
            }
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    boundary = {
        "threshold_basis": "account_cycle_total_limit",
        "threshold_formula": "(current_monthly_used-task_start_monthly_used)/current_monthly_limit>=0.10",
        "remaining_allowance_is_threshold_basis": False,
        "account_delta_is_exact_task_attribution": False,
        "single_chat_estimate_is_complete_task_total": False,
        "measurement_confidence_values": ["account_delta_visible", "chat_estimate_visible", "unavailable"],
        "unavailable_can_claim_below_threshold": False,
        "continuous_usage_polling_required": False,
        "objective_plan_deviation_triggers": [
            "unplanned_diagnosis_recovery_qualification_or_supplement",
            "second_expensive_matrix_for_same_tuple",
            "declared_task_stage_or_expensive_run_budget_exceeded",
            "scope_acceptance_history_or_research_expansion",
            "completion_notice_beyond_single_retry_or_repeated_long_return",
        ],
        "user_resume_choices": ["continue_same_scope", "reduce_scope", "stop_and_preserve"],
        "resume_resets_usage_or_deviation": False,
        "second_commit_preapproval_includes_fast_forward": False,
        "new_lifecycle_state_added": False,
        "validation_failure_classification_changed": False,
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
        "task_usage_budget_pause_boundary": boundary,
    })
    write_json(plan_path, plan)

    review_path = repo / REVIEW_REL
    evidence = {
        "schema_version": 1,
        "task_id": "GOV-TASK-USAGE-BUDGET-PAUSE-01",
        "evidence_kind": "task_usage_budget_pause_review",
        "review_path": REVIEW_REL,
        "review_sha256": digest(review_path),
        **boundary,
    }
    write_json(assets / "task-usage-budget-pause-evidence.json", evidence)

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
        "task_usage_budget_pause_evidence": "task-usage-budget-pause-evidence.json",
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
    manifest_paths = sorted(
        path
        for path in releases.glob("CH01-R*.json")
        if json.loads(path.read_text(encoding="utf-8")).get("status") == "published"
    )
    release_index = {
        "schema_version": 1,
        "releases": [
            {
                "release_id": json.loads(path.read_text(encoding="utf-8"))["release_id"],
                "path": f"项目通用资料/正式文档/releases/{path.name}",
                "sha256": digest(path),
            }
            for path in manifest_paths
        ],
    }
    write_json(index_path, release_index)
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")


if __name__ == "__main__":
    main()

