#!/usr/bin/env python3
"""Build immutable R48 rogue-status D3 contract-hardening release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R48-ROGUE-STATUS-D3-CONTRACT-HARDENING-01"
PARENT = "CH01-R47-ROGUE-STATUS-D3-TRANSACTIONAL-ROUTE-01"
CUTOVER_PARENT = "d2f6e33f16dacef760cc7f52cbddd886d8280edc"
TASK_ID = "CH01-ROGUE-STATUS-D3-CONTRACT-HARDENING-01"
REVIEW_REL = "docs/reviews/gdd_rogue_status_d3_contract_hardening_01/README.md"
USER_APPROVAL_REL = "docs/reviews/gdd_rogue_status_d3_contract_hardening_01/user_approval.md"


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def hardening_contract() -> dict:
    reasons = [
        "ok",
        "draft_not_open",
        "no_selection",
        "confirmation_in_progress",
        "execution_port_unavailable",
        "execution_port_not_ready",
        "selection_not_in_snapshot",
        "snapshot_definition_mismatch",
        "unsupported_definition_type",
        "profile_build_failed",
        "registry_rejected",
        "run_terminal",
    ]
    stable_summary_fields = [
        "status_id",
        "configuration_version",
        "numeric_status",
        "max_rank",
        "rank",
        "target_system",
        "execution_type",
        "duration_seconds",
        "effect_parameters",
        "validation_summary",
    ]
    return {
        "scope": {
            "batch": "D3_contract_only",
            "godot_product_files_changed": False,
            "godot_runs": 0,
            "implementation_authorized": False,
            "d4_to_d6_activated": False,
        },
        "reachability": {
            "levels": [
                "callable_port",
                "independent_non_player_validation_reachable",
                "formal_ch01_player_reachable",
            ],
            "current_d3_required_level": "independent_non_player_validation_reachable",
            "callable_port_alone_sufficient": False,
            "formal_ch01_player_reachable_deferred_to": "D4",
            "player_ui_input_debug_trigger_activated": False,
            "direct_registry_call_proves_reachability": False,
            "required_real_chain": [
                "RogueStatusRunDraftCore",
                "D3_execution_port",
                "RogueStatusRunSnapshot",
                "RogueStatusCatalog",
                "GlobalStatusRegistry",
            ],
        },
        "snapshot_authority": {
            "execution_truth": "immutable_RogueStatusRunSnapshot",
            "catalog_role": "typed_constructor_and_consistency_witness_only",
            "comparison": "type_sensitive_deep_exact",
            "stable_summary_fields": stable_summary_fields,
            "mismatch_fails_before_profile_build_or_registry_call": True,
            "partial_comparison_allowed": False,
        },
        "typed_results": {
            "D3ExecutionReadiness": ["ready", "reason"],
            "D3ExecutionResult": ["success", "reason", "status_id", "selection_sequence"],
            "D2ConfirmationResult": ["success", "reason", "selection"],
            "dictionary_or_null_success_contract_allowed": False,
            "reason_codes": reasons,
        },
        "diagnostic_ownership": {
            "owner": "D2_RogueStatusRunDraftCore",
            "scene_and_validator_access": "read_only",
            "failed_confirmation_persists_until": "next_confirmation",
            "cleared_on": ["confirmation_success", "new_draft_opened", "terminal_clear"],
        },
        "readiness": {
            "required_before_draft_open": True,
            "side_effect_free": True,
            "rechecked_on_confirmation": True,
            "unready_does_not_consume_threshold_rng_reroll_or_open_offer": True,
            "await_signal_callback_node_discovery_allowed": False,
        },
        "r47_invariants_preserved": {
            "synchronous_non_reentrant_transaction": True,
            "zero_registry_side_effect_on_failure": True,
            "offer_and_selection_preserved_on_failure": True,
            "combat_frozen_on_failure": True,
            "three_timed_test_statuses_only": True,
            "repeat_rule": "refresh_full_duration_no_numeric_or_layer_stacking",
            "prior_non_convergent_attempts": 2,
            "future_run_budget": {
                "development_feedback": 0,
                "cold_import_max_if_host_missing_or_stale": 1,
                "harness_qualification_max": 1,
                "formal_product_matrix_max": 1,
                "automatic_retries": 0,
            },
        },
        "future_implementation_identity": {
            "acceptance_target_id": "d3_timed_state_atomic_non_ui_smoke",
            "authorization_revision": 4,
            "fresh_user_authorization_required": True,
        },
        "validation_phase_separation": {
            "qualify_harness_scope": "harness_qualification_only",
            "formal_product_matrix_is_separate": True,
            "qualification_cannot_claim_product_behavior": True,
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

    replacements = {
        "ENG-ARCH-001": replacement(
            "ENG-ARCH-001",
            "系统架构与数据所有权",
            "ENG",
            7,
            "domains/eng/ENG-ARCH-001/r0007.md",
            ["GD-SCOPE-001"],
            ["ENG-RUN-VALIDATION-001", "GD-FUTURE-001", "GD-ROGUE-STATUS-001", "ENG-STATUS-001"],
        ),
        "ENG-STATUS-001": replacement(
            "ENG-STATUS-001",
            "状态效果运行与验证合同",
            "ENG",
            5,
            "domains/eng/ENG-STATUS-001/r0005.md",
            ["ENG-ARCH-001", "GD-STATUS-001"],
            ["ENG-RUN-VALIDATION-001", "GD-ROGUE-STATUS-001"],
        ),
    }
    modules = [replacements.get(item["module_id"], dict(item)) for item in parent_manifest["modules"]]

    assets = releases / f"{RELEASE}-assets"
    if assets.exists():
        shutil.rmtree(assets)
    shutil.copytree(releases / f"{PARENT}-assets", assets)

    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    catalog_metadata = {
        "ENG-ARCH-001": {
            "owner": "游戏代码设计窗口",
            "scope": "系统分层、数据所有权、D3可达层级、快照执行权威与确认诊断所有权",
            "exclusions": "玩法内容、正式数值、美术、玩家入口与用户接受结论",
        },
        "ENG-STATUS-001": {
            "owner": "游戏代码设计窗口",
            "scope": "类型化状态合同、D3端口就绪、快照一致性、窄类型结果、失败诊断与验证边界",
            "exclusions": "玩法选择、正式数值、玩家界面、D4至D6与具体产品完成度",
        },
    }
    seen: set[str] = set()
    for index, item in enumerate(catalog["modules"]):
        module_id = item["module_id"]
        if module_id in replacements:
            catalog["modules"][index] = {
                **item,
                **replacements[module_id],
                **catalog_metadata[module_id],
                "status": "published",
                "change_type": "semantic",
            }
            seen.add(module_id)
    if seen != set(replacements):
        raise RuntimeError("target module missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = hardening_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": ["ENG-ARCH-001", "ENG-STATUS-001"],
        "unchanged_module_count": 32,
        "rogue_status_d3_contract_hardening": contract,
    })
    write_json(plan_path, plan)

    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_rogue_status_d3_contract_hardening",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        "user_approval_path": USER_APPROVAL_REL,
        "user_approval_sha256": digest(repo / USER_APPROVAL_REL),
        **contract,
    }
    evidence_name = "rogue-status-d3-contract-hardening-evidence.json"
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["rogue_status_d3_contract_hardening_evidence"] = evidence_name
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

