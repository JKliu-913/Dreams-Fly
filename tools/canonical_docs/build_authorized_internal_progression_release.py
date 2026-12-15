#!/usr/bin/env python3
"""Build immutable R73 authorized internal progression release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R73-AUTHORIZED-INTERNAL-PROGRESSION-01"
PARENT = "CH01-R72-CODEX-GPT6-MODEL-ROUTING-01"
CUTOVER_PARENT = "dfac7adb49c7f876c2354bdb111760d23727d750"
TASK_ID = "GOV-AUTHORIZED-INTERNAL-PROGRESSION-USER-DECISION-GATE-01"
REVIEW_ROOT = "docs/reviews/gov_authorized_internal_progression_01"
CHANGED_MODULES = ["GOV-CLOSEOUT-001"]


def progression_contract() -> dict:
    return {
        "scope": {
            "same_task_baseline_goal_scope_acceptance_only": True,
            "baseline_moves_only_by_approved_task_fast_forward": True,
            "planning_proactive_review": True,
            "routine_user_permission_required": False,
            "executor_stops_at_responsibility_boundary": True,
            "separate_actual_sha_review_before_each_fast_forward": True,
            "closeout_preauthorization_includes_second_fast_forward": False,
            "automatic_new_task_or_acceptance_or_consumed_run": False,
            "failure_or_usage_counters_reset": False,
            "accepted_inferred": False,
            "lifecycle_algorithm_changed": False,
            "godot_runs": 0,
        },
        "user_decision_triggers": [
            "design_gameplay_numbers_art_resources_subjective_acceptance",
            "goal_scope_acceptance_method_evidence_or_standard_change",
            "unplanned_product_diagnosis_qualification_recovery_supplement_research_task",
            "unavailable_model_or_tool_requires_locked_configuration_change",
            "destructive_candidate_overwrite_external_cost_or_license",
            "visible_account_delta_ten_percent_or_user_report",
            "same_target_two_nonconvergences_request_user_options",
            "uncertain_design_authority_time_intent_scope_or_new_player_rule_verdict",
        ],
        "design_sync": {
            "requires_newer_user_confirmed_content_and_exact_scope": True,
            "traceable_user_confirmation_time_and_superseded_items": True,
            "historical_message_or_timestamp_alone_is_authority": False,
            "mutate_old_published_modules_or_returns": False,
            "reconfirm_same_decision_or_revalidate_unchanged_fact": False,
            "changed_subject_or_invalid_evidence_requires_validation": True,
            "unclear_player_rule_or_acceptance_impact_requires_user": True,
        },
        "communication": {
            "user_milestones": ["start", "critical_pause", "final_result"],
            "internal_records_and_separate_approvals_preserved": True,
            "single_notification_retry_max": 1,
            "unavailable_usage_formal_percentage_report": False,
        },
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    module_path = doc_root / "domains/gov/GOV-CLOSEOUT-001/r0007.md"
    if not module_path.is_file():
        raise RuntimeError("missing GOV-CLOSEOUT-001 r7")

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    replacement_module = replacement(
        parent_modules["GOV-CLOSEOUT-001"], 7,
        "domains/gov/GOV-CLOSEOUT-001/r0007.md", repo,
    )
    modules = [
        replacement_module if item["module_id"] == "GOV-CLOSEOUT-001" else dict(item)
        for item in parent_manifest["modules"]
    ]

    assets = releases / f"{RELEASE}-assets"
    shutil.copytree(releases / f"{PARENT}-assets", assets, dirs_exist_ok=True)
    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    for index, item in enumerate(catalog["modules"]):
        if item["module_id"] == "GOV-CLOSEOUT-001":
            catalog["modules"][index] = {
                **item,
                **replacement_module,
                "scope": "停止、复盘、获批任务内部推进与用户决定触发",
                "exclusions": "具体完成度、专业内容决定、自动新任务与旧资格重跑",
                "status": "published",
                "change_type": "semantic",
            }
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = progression_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "authorized_internal_progression": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "authorized-internal-progression-evidence.json"
    source_paths = {
        "review": REVIEW_ROOT + "/README.md",
    }
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_authorized_planning_reviewed_authorized_internal_progression",
        **contract,
    }
    for label, relative in source_paths.items():
        evidence[f"{label}_path"] = relative
        evidence[f"{label}_sha256"] = digest(repo / relative)
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["authorized_internal_progression_evidence"] = evidence_name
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
        path for path in releases.glob("CH01-R*.json")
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

