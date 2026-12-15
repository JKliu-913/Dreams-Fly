#!/usr/bin/env python3
"""Build immutable R51 canonical-truth and validation-recovery release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R51-CANONICAL-TRUTH-VALIDATION-RECOVERY-01"
PARENT = "CH01-R50-ROGUE-STATUS-D4A-VALIDATION-CHAIN-HARDENING-01"
CUTOVER_PARENT = "424d1b1ce8f2090df76a6d0995a0156049d818de"
TASK_ID = "CH01-CANONICAL-TRUTH-VALIDATION-RECOVERY-CONTRACT-01"
REVIEW_REL = "docs/reviews/ch01_canonical_truth_validation_recovery_contract_01/README.md"
USER_APPROVAL_REL = "docs/reviews/ch01_canonical_truth_validation_recovery_contract_01/user_approval.md"
CHANGED_MODULES = ["GD-RESULTS-001", "ENG-RUN-VALIDATION-001"]
HISTORICAL_EVIDENCE_RELS = [
    "docs/reviews/validation_execution_optimization_final_mapping_01/README.md",
    "docs/validation/ch01_rogue_status_d4a_contract_hardened_rev3_implementation_01/failure_classification.md",
    "docs/validation/ch01_rogue_status_d4a_contract_hardened_rev3_implementation_01/restore_verification.json",
]


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def recovery_contract() -> dict:
    return {
        "scope": {
            "batch": "canonical_truth_and_validation_recovery_contract_only",
            "changed_modules": CHANGED_MODULES,
            "godot_product_files_changed": False,
            "godot_validation_tool_executable_behavior_changed": False,
            "godot_runs": 0,
            "implementation_authorized": False,
            "future_infrastructure_task_initialized": False,
        },
        "result_page_truth": {
            "source": "latest_accepted_return_exit_behavior",
            "victory_offers_return_hall": True,
            "defeat_offers_return_hall": True,
            "result_return_requires_confirmation": False,
            "uses_unique_terminal_cleanup": True,
            "grants_reward_or_next_level_or_save": False,
            "pause_return_confirmation_preserved": True,
            "combat_exit_absent_preserved": True,
            "gd_run_flow_revision": 6,
            "gd_run_flow_unchanged": True,
        },
        "shared_validation_truth": {
            "overall_pass_established": False,
            "local_capability_results_can_aggregate_to_overall_pass": False,
            "return_exit_consumer_migration_established": False,
            "r46_role": "historical_contract_consolidation_entry",
            "current_release_source": "releases/CURRENT",
            "historical_d3_gap_overridden_by_later_d3_evidence": True,
        },
        "d4a_revision_3_stop": {
            "task_id": "CH01-ROGUE-STATUS-D4A-CONTRACT-HARDENED-REV3-IMPLEMENTATION-01",
            "acceptance_target_id": "d4a_rogue_status_mouse_player_reachability_workflow_smoke",
            "authorization_revision": 3,
            "failure_stage": "environment_readiness",
            "failure_reason": "layout_missing_directory",
            "exit_code": 125,
            "product_candidate_paths_replayed": 10,
            "harness_candidate_paths_replayed": 6,
            "project_process_count": 0,
            "harness_qualification_runs": 0,
            "product_matrix_runs": 0,
            "automatic_retries": 0,
            "candidate_paths_restored_to_opening_baseline": True,
            "product_pass_or_fail_established": False,
            "four_stage_outcomes_established": False,
            "fourth_similar_attempt_allowed": False,
            "r51_resets_attempt_count_or_authorizes_d4a": False,
        },
        "evidence_root_recovery": {
            "preparation_owner": "task_initialization_bootstrap",
            "allowed_creation": "single_final_task_leaf_under_existing_validated_docs_validation_parent",
            "recursive_broad_ancestor_creation_allowed": False,
            "cold_import_or_qualification_creates_root": False,
            "missing_root_behavior": "structured_fail_closed_before_godot_process",
            "path_identity": {
                "caller_project_root_must_be_absolute": True,
                "explicit_allowlisted_system_aliases_supported": True,
                "resolved_realpath_containment_required": True,
                "symlink_escape_rejected": True,
                "post_creation_revalidation_required": True,
                "check_then_replace_race_protection_required": True,
            },
            "identity_isolated_from_product_acceptance_targets": True,
            "infrastructure_pass_changes_product_outcomes": False,
        },
        "future_stage_separation": {
            "r51_authorizes_implementation": False,
            "offline_implementation_requires_separate_user_authorization": True,
            "offline_implementation_godot_runs": 0,
            "real_environment_qualification_is_separate_task": True,
            "real_environment_budget": {
                "cold_import_max": 1,
                "harness_qualification_max": 1,
                "product_matrix_max": 0,
                "automatic_retries": 0,
            },
            "qualification_restores_d4a_matrix": False,
            "qualification_establishes_shared_core_overall_pass": False,
        },
        "dynamic_corrections": {
            "status_updated_on": "2026-09-11",
            "tracked_import_sidecars": 209,
            "mapping_status_corrected": True,
            "r46_wording_corrected": True,
            "shared_core_wording_corrected": True,
        },
    }


def replacement(
    module_id: str,
    title: str,
    domain: str,
    revision: int,
    path: str,
    dependencies: list[str],
    related: list[str],
) -> dict:
    module_path = Path(__file__).resolve().parents[2] / "项目通用资料/正式文档" / path
    return {
        "module_id": module_id,
        "title": title,
        "domain": domain,
        "revision": revision,
        "path": path,
        "sha256": digest(module_path),
        "git_blob": blob(module_path),
        "dependencies": dependencies,
        "related": related,
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}

    revision_paths = {
        "GD-RESULTS-001": (3, "domains/gd/GD-RESULTS-001/r0003.md"),
        "ENG-RUN-VALIDATION-001": (9, "domains/eng/ENG-RUN-VALIDATION-001/r0009.md"),
    }
    replacements: dict[str, dict] = {}
    for module_id, (revision, path) in revision_paths.items():
        old = parent_modules[module_id]
        replacements[module_id] = replacement(
            module_id,
            old["title"],
            old["domain"],
            revision,
            path,
            list(old["dependencies"]),
            list(old["related"]),
        )
    modules = [replacements.get(item["module_id"], dict(item)) for item in parent_manifest["modules"]]

    assets = releases / f"{RELEASE}-assets"
    if assets.exists():
        shutil.rmtree(assets)
    shutil.copytree(releases / f"{PARENT}-assets", assets)

    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    catalog_metadata = {
        "GD-RESULTS-001": (
            "策划设计窗口",
            "胜负结算、评星显示与已接受的结算页直接返回大厅行为",
            "长期存档、奖励、下一关、局外成长实现与产品代码改动",
        ),
        "ENG-RUN-VALIDATION-001": (
            "游戏代码设计窗口",
            "共享验证事实、D4A修订3停止事实与未来证据根准备合同",
            "验证工具实现、Godot运行、D4A第四次尝试与产品验收成果",
        ),
    }
    seen: set[str] = set()
    for index, item in enumerate(catalog["modules"]):
        module_id = item["module_id"]
        if module_id not in replacements:
            continue
        owner, scope, exclusions = catalog_metadata[module_id]
        catalog["modules"][index] = {
            **item,
            **replacements[module_id],
            "owner": owner,
            "scope": scope,
            "exclusions": exclusions,
            "status": "published",
            "change_type": "semantic",
        }
        seen.add(module_id)
    if seen != set(replacements):
        raise RuntimeError("target module missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = recovery_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 32,
        "canonical_truth_validation_recovery": contract,
    })
    write_json(plan_path, plan)

    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_canonical_truth_validation_recovery_contract",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        "user_approval_path": USER_APPROVAL_REL,
        "user_approval_sha256": digest(repo / USER_APPROVAL_REL),
        "historical_evidence": [
            {"path": path, "sha256": digest(repo / path)}
            for path in HISTORICAL_EVIDENCE_RELS
        ],
        **contract,
    }
    evidence_name = "canonical-truth-validation-recovery-evidence.json"
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["canonical_truth_validation_recovery_evidence"] = evidence_name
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

