#!/usr/bin/env python3
"""Build immutable R50 D4A validation-chain hardening release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R50-ROGUE-STATUS-D4A-VALIDATION-CHAIN-HARDENING-01"
PARENT = "CH01-R49-ROGUE-STATUS-D4A-MOUSE-PLAYER-REACHABILITY-01"
CUTOVER_PARENT = "60529a014369d26501051decff94c24eeae6c638"
TASK_ID = "CH01-ROGUE-STATUS-D4A-VALIDATION-CHAIN-CONTRACT-HARDENING-01"
REVIEW_REL = "docs/reviews/ch01_rogue_status_d4a_validation_chain_contract_hardening_01/README.md"
USER_APPROVAL_REL = "docs/reviews/ch01_rogue_status_d4a_validation_chain_contract_hardening_01/user_approval.md"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
HISTORICAL_EVIDENCE_RELS = [
    "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/failure_classification.md",
    "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/recovery_revision_02/failure_classification.md",
    "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/archive_manifest.json",
    "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/replay_result.json",
    "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/restore_verification.json",
]


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def validation_chain_contract() -> dict:
    return {
        "scope": {
            "batch": "D4A_validation_chain_contract_hardening_only",
            "godot_product_files_changed": False,
            "godot_runs": 0,
            "product_patch_replayed": False,
            "implementation_authorized": False,
            "d4a_product_outcomes_established": False,
        },
        "preserved_attempts": {
            "acceptance_target_id": "d4a_rogue_status_mouse_player_reachability_workflow_smoke",
            "non_convergent_attempt_count": 2,
            "new_task_worktree_run_id_resets_count": False,
            "authorization_revision_1": {
                "classification": "harness_defect",
                "subreason": "post_click_freed_button_observation",
                "cold_import_runs": 1,
                "harness_qualification_runs": 1,
                "product_matrix_runs": 1,
                "automatic_retries": 0,
                "product_conclusion_established": False,
            },
            "authorization_revision_2": {
                "classification": "contract_gap",
                "subreason": "cold_import_fingerprint_cannot_cover_changed_harness_without_new_import",
                "cold_import_runs": 0,
                "qualification_entry_calls": 1,
                "qualification_project_loads": 0,
                "product_matrix_runs": 0,
                "automatic_retries": 0,
                "product_patches": 0,
                "product_conclusion_established": False,
            },
        },
        "frozen_replay": {
            "apply_order": ["product_candidate", "validation_harness_candidate"],
            "product_candidate": {
                "path": "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/product_candidate.patch",
                "sha256": "62dd16896fcc227f68684c0da0a856a87319c075493e983a724a43635fc693b9",
                "path_count": 10,
            },
            "validation_harness_candidate": {
                "path": "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/validation_harness_candidate.patch",
                "sha256": "790fa1f3c57ed2607d2e75d03dce0d4ebeda2ac9afc13390ce251f17472f4e62",
                "path_count": 6,
            },
            "required_archive_evidence": [
                "archive_manifest.json",
                "replay_result.json",
                "restore_verification.json",
            ],
            "apply_check_and_post_hash_verification_required": True,
            "freeze_product_and_harness_hashes_before_stages": True,
        },
        "typed_null_static_gate": {
            "file": "rogue_status_run_draft_core.gd",
            "function": "get_reroll_decision",
            "risk": "untyped_empty_array_to_Array_StringName_after_null_eligibility",
            "current_product_defect_classified": False,
            "required_before_product_matrix": True,
            "if_absent": "record_independent_basis_and_preserve_product_bytes",
            "if_present": "narrow_typed_empty_array_fix_then_refreeze_product_hash",
            "scope_expansion_allowed": False,
            "unknown_or_missing_conclusion_fails_closed": True,
        },
        "fresh_environment_chain": {
            "revision_1_cold_import_reusable": False,
            "reason": "harness_bytes_changed_between_authorization_revisions_1_and_2",
            "new_environment_spec_required": True,
            "new_cold_import_evidence_required": True,
            "new_environment_fingerprint_required": True,
            "copy_or_rewrite_prior_evidence_allowed": False,
        },
        "future_implementation_identity": {
            "task_id": "CH01-ROGUE-STATUS-D4A-CONTRACT-HARDENED-REV3-IMPLEMENTATION-01",
            "acceptance_target_id": "d4a_rogue_status_mouse_player_reachability_workflow_smoke",
            "authorization_revision": 3,
            "initialized": False,
            "fresh_user_authorization_after_r50_required": True,
        },
        "revision_3_budget": {
            "development_feedback": 0,
            "new_cold_import_max": 1,
            "harness_qualification_max": 1,
            "formal_product_matrix_max": 1,
            "automatic_retries": 0,
        },
        "stage_separation": {
            "ordered_stages": [
                "environment_readiness",
                "harness_qualification",
                "product_validation",
            ],
            "effective_spec_derived_from_prior_real_result": True,
            "qualify_harness_scope": "harness_qualification_only",
            "qualification_cannot_substitute_product_matrix": True,
            "freeze_identity_components": [
                "task_id",
                "acceptance_target_id",
                "authorization_revision",
                "stage",
                "product_hash",
                "harness_hash",
                "environment_fingerprint",
                "engine_identity",
                "renderer",
            ],
        },
        "final_stop_rule": {
            "revision_3_is_last_structural_reopening": True,
            "if_not_convergent": "stop_similar_implementation_and_matrix_attempts",
            "fourth_similar_attempt_allowed": False,
            "return_to_planning_required": True,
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
        "ENG-RUN-VALIDATION-001": (8, "domains/eng/ENG-RUN-VALIDATION-001/r0008.md"),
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
        "ENG-RUN-VALIDATION-001": (
            "游戏代码设计窗口",
            "D4A两次未收敛事实、候选重放、全新环境链与最后一次结构性重开",
        ),
    }
    seen: set[str] = set()
    for index, item in enumerate(catalog["modules"]):
        module_id = item["module_id"]
        if module_id not in replacements:
            continue
        owner, scope = catalog_metadata[module_id]
        catalog["modules"][index] = {
            **item,
            **replacements[module_id],
            "owner": owner,
            "scope": scope,
            "exclusions": "D4A产品实现、Godot运行、真实鼠标矩阵、用户试玩、正式平衡、持久化与D5至D6",
            "status": "published",
            "change_type": "semantic",
        }
        seen.add(module_id)
    if seen != set(replacements):
        raise RuntimeError("target module missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = validation_chain_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "rogue_status_d4a_validation_chain_hardening": contract,
    })
    write_json(plan_path, plan)

    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_rogue_status_d4a_validation_chain_hardening_contract",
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
    evidence_name = "rogue-status-d4a-validation-chain-hardening-evidence.json"
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["rogue_status_d4a_validation_chain_hardening_evidence"] = evidence_name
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

