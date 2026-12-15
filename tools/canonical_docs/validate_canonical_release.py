#!/usr/bin/env python3
"""Fail-closed validator and resolver for canonical Markdown releases."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
import sys
from datetime import date
from pathlib import Path

from validate_design_source_coverage import CoverageError, validate_coverage


DOC_ROOT_REL = Path("项目通用资料/正式文档")
MODULE_ID = re.compile(r"^(GD|ENG|ART|GOV)-[A-Z0-9-]+-\d{3}$")
SHA256 = re.compile(r"^[0-9a-f]{64}$")
GIT_BLOB = re.compile(r"^[0-9a-f]{40}$")
RELEASE_ID = re.compile(r"^CH01-[A-Z0-9-]+$")
R32 = "CH01-R32-LOBBY-DESIGN-CONTRACT-01"
R33 = "CH01-R33-LOBBY-NAVIGATION-CONTRACT-01"
R34 = "CH01-R34-TOWER-META-PROGRESSION-DESIGN-01"
R35 = "CH01-R35-TOWER-META-STORAGE-DEFERRAL-01"
R36 = "CH01-R36-TOWER-CHOICE-TOOLTIP-01"
R37 = "CH01-R37-HERO-SYSTEM-DESIGN-01"
R38 = "CH01-R38-WINDOW-ROLE-RESEARCH-ROUTING-01"
R39 = "CH01-R39-VALIDATION-HARNESS-PREFLIGHT-01"
R40 = "CH01-R40-TASK-USAGE-BUDGET-PAUSE-01"
R41 = "CH01-R41-HERO-SKILL-MANUAL-WINDOW-01"
R42 = "CH01-R42-RETURN-EXIT-FIRST-VERSION-01"
R43 = "CH01-R43-RETURN-EXIT-RESULT-PAGE-RETURN-01"
R44 = "CH01-R44-STATUS-META-DRAFT-DESIGN-01"
R45 = "CH01-R45-HIGH-IMPACT-UNCERTAINTY-THREE-WAY-REVIEW-01"
R46 = "CH01-R46-VALIDATION-EXECUTION-CONTRACT-CONSOLIDATION-01"
R47 = "CH01-R47-ROGUE-STATUS-D3-TRANSACTIONAL-ROUTE-01"
R48 = "CH01-R48-ROGUE-STATUS-D3-CONTRACT-HARDENING-01"
R49 = "CH01-R49-ROGUE-STATUS-D4A-MOUSE-PLAYER-REACHABILITY-01"
R50 = "CH01-R50-ROGUE-STATUS-D4A-VALIDATION-CHAIN-HARDENING-01"
R51 = "CH01-R51-CANONICAL-TRUTH-VALIDATION-RECOVERY-01"
R52 = "CH01-R52-DYNAMIC-STATUS-VALIDATOR-DECOUPLING-01"
R53 = "CH01-R53-RETURN-EXIT-INDEPENDENT-VALIDATION-RECOVERY-01"
R54 = "CH01-R54-RETURN-EXIT-PRODUCT-MATRIX-AUTHORIZED-LAYOUT-01"
R55 = "CH01-R55-RETURN-EXIT-HARNESS-REHABILITATION-01"
R56 = "CH01-R56-RETURN-EXIT-QUALIFIED-PRODUCT-RECOVERY-01"
R57 = "CH01-R57-RETURN-EXIT-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01"
R58 = "CH01-R58-RETURN-EXIT-PAUSE-CANCEL-ORACLE-RECOVERY-01"
R59 = "CH01-R59-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-RECOVERY-01"
R59_CONTRACT_SHA256 = "4431eab4584e3af3ab21683b9724ec32a80d3fe9c661087f3061b381dfaec78e"
R60 = "CH01-R60-RETURN-EXIT-HARNESS-CONTROL-FLOW-TOTALITY-RECOVERY-01"
R60_CONTRACT_SHA256 = "2f067c047c2087d5f15b330578f3d87050478432f3499d0f94ac563782d3b058"
R61 = "CH01-R61-RETURN-EXIT-960-HIT-PATH-DIAGNOSTIC-RECOVERY-01"
R61_CONTRACT_SHA256 = "180f369d70f6fb4e9cfc4c0a31eea020dc14b92f6cadf69a3181cd843da34d16"
R62 = "CH01-R62-RETURN-EXIT-HIT-TEST-RUNTIME-QUALIFICATION-RECOVERY-01"
R62_CONTRACT_SHA256 = "959a54a6dff79f6c02cb407a6dd6852dcc92be248d5a478861530d702839f830"
R63 = "CH01-R63-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-RECOVERY-01"
R63_CONTRACT_SHA256 = "e6e311f97cf265233ae5ae90561f5ac004e7291e162cf95163f2eb792ac99dd3"
R64 = "CH01-R64-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-RECOVERY-01"
R64_CONTRACT_SHA256 = "93dcf8fe32180ac55acd88923c71b61a0c6407c84534d40a2eddf3a324094219"
R65 = "CH01-R65-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-RECOVERY-01"
R65_CONTRACT_SHA256 = "ac970d07f0beecb50b80d79efd81b2ff430eec0969eac1355bda028776a4c4e2"
R66 = "CH01-R66-RETURN-EXIT-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-01"
R66_CONTRACT_SHA256 = "3f992c65e2a87ca06806d880ed95d589f8bd723c3b30ef81759e4c196cc6d9be"
R67 = "CH01-R67-RETURN-EXIT-LOBBY-CANCEL-INPUT-DIAGNOSTIC-01"
R67_CONTRACT_SHA256 = "9fea4f5680be55ab449f5db9b3f4779851afa86f88b9c66b7cc9872fab4d911f"
R67_MODULE_SHA256 = "ddda47881c56c070f41bebdd7528efae238dbf1b836e25fe14e2ac94e3700e8e"
R68 = "CH01-R68-RETURN-EXIT-LOBBY-CANCEL-QUALIFICATION-VIEWPORT-SIGNAL-RECOVERY-01"
R68_CONTRACT_SHA256 = "639db97bdf0f0cb7cd62106412d05134cda587330209f59051a7ecf23ee89e72"
R68_MODULE_SHA256 = "4f98bec11a6bd67b95f74e85ba4d9703e5a89150226ee6a244e11cee122e0440"
R69 = "CH01-R69-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-RECOVERY-01"
R69_CONTRACT_SHA256 = "76711844bdc215737dc81897c03d880799ff19420f66cbf4d4ef025242d81037"
R69_MODULE_SHA256 = "a1b2ccfeea5ca5332bc404be7ee794a50b6484570c314d0710f187e857e30a3f"
R70 = "CH01-R70-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-SPEC-CHAIN-RECOVERY-01"
R70_CONTRACT_SHA256 = "dee20d3902b7ce3085f935a2d99e2cd076f8d037bdbed92fb4ba731e61b21ff6"
R70_MODULE_SHA256 = "fdcf82eb0e5d3bb7844df250168ce151a9b92f0ff15eeb4d97fc6f682c93af10"
R71 = "CH01-R71-CANONICAL-BASELINE-HYGIENE-RECOVERY-01"
R71_CONTRACT_SHA256 = "e059d91bcdcc5af16da069f75472ef608ac539d9b921b6f301d6f1271a2c9e8f"
R71_MODULE_SHA256 = "4fd61bb46df50c4bc9154e5ddf548dd651426fb474034bc44a7eff316c9ea0f3"
R72 = "CH01-R72-CODEX-GPT6-MODEL-ROUTING-01"
R72_CONTRACT_SHA256 = "c9d595a8173c07cb02a4e50ba4f57b9704a9dc419082689d7030829ec9cb298e"
R72_MODULE_SHA256 = "307382ccb8ed0265df5097412febbf4e63a6c1dd1e6fbcfb888e1fb790cbf8e2"
R73 = "CH01-R73-AUTHORIZED-INTERNAL-PROGRESSION-01"
R73_CONTRACT_SHA256 = "4db3cb246236c8f4f964016039ff7b1483b5320af5b97fef1627dabf59f8a189"
R73_MODULE_SHA256 = "b7ab8bc11ea1c74e0cb0ed457472370257d6911befe886a48684a21fb0c205c5"


def validate_dynamic_status_updated_on(current_state: str) -> str:
    matches = re.findall(r"(?m)^更新时间：(\d{4}-\d{2}-\d{2})$", current_state)
    header_count = len(re.findall(r"(?m)^更新时间：.*$", current_state))
    if header_count != 1 or len(matches) != 1:
        raise ValidationError("dynamic status updated-on metadata mismatch")
    try:
        parsed = date.fromisoformat(matches[0])
    except ValueError as error:
        raise ValidationError("dynamic status updated-on metadata mismatch") from error
    if parsed.isoformat() != matches[0]:
        raise ValidationError("dynamic status updated-on metadata mismatch")
    return matches[0]


def release_module_count(release_id: str) -> int:
    if release_id == R73:
        return 34
    if release_id in {R44, R45, R46, R47, R48, R49, R50, R51, R52, R53, R54, R55, R56, R57, R58, R59, R60, R61, R62, R63, R64, R65, R66, R67, R68, R69, R70, R71, R72}:
        return 34
    if release_id in {R34, R35, R36, R37, R38, R39, R40, R41, R42, R43}:
        return 33
    if release_id in {R32, R33}:
        return 32
    return 31


def expected_rogue_status_d3_contract_hardening() -> dict:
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
            "stable_summary_fields": [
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
            ],
            "mismatch_fails_before_profile_build_or_registry_call": True,
            "partial_comparison_allowed": False,
        },
        "typed_results": {
            "D3ExecutionReadiness": ["ready", "reason"],
            "D3ExecutionResult": ["success", "reason", "status_id", "selection_sequence"],
            "D2ConfirmationResult": ["success", "reason", "selection"],
            "dictionary_or_null_success_contract_allowed": False,
            "reason_codes": [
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
            ],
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


def expected_rogue_status_d4a_mouse_player_reachability() -> dict:
    return {
        "scope": {
            "batch": "D4A_mouse_player_reachability_contract_only",
            "formal_ch01_player_reachability_contract_activated": True,
            "formal_ch01_player_reachability_product_established": False,
            "godot_product_files_changed": False,
            "godot_runs": 0,
            "implementation_authorized": False,
            "included": [
                "willpower_hud",
                "safe_deferred_draft_open",
                "three_offer_modal",
                "mouse_select_and_confirm",
                "visible_disabled_reroll",
                "confirmation_failure_retention",
                "active_timed_status_text_feedback",
            ],
            "excluded": [
                "lobby_status_page",
                "keyboard",
                "gamepad",
                "formal_art",
                "icons",
                "audio",
                "vfx",
                "formal_balance",
                "persistence",
                "D5",
                "D6",
            ],
        },
        "input_and_modal": {
            "guaranteed_input": "mouse_only",
            "modal_process_mode": "PROCESS_MODE_ALWAYS",
            "modal_mouse_filter": "MOUSE_FILTER_STOP",
            "skip_close_background_exit_or_auto_select_allowed": False,
            "ui_is_authoritative": False,
            "ui_intent_signals": [
                "offer_selected(status_id)",
                "reroll_requested",
                "confirm_requested",
            ],
        },
        "immutable_player_view": {
            "owner": "D2_RogueStatusRunDraftCore",
            "type": "D4PlayerDraftView",
            "fields": [
                "phase",
                "willpower",
                "willpower_threshold",
                "offer_entries",
                "selected_status_id",
                "remaining_rerolls",
                "reroll_enabled",
                "reroll_disabled_reason",
                "completed_draft_count",
                "last_confirmation_failure_reason",
            ],
            "construction_api": "get_d4_player_draft_view(context)",
            "reroll_decision_source": "D2_get_reroll_decision_same_context",
            "ui_or_scene_recomputes_reroll_availability": False,
            "card_type": "D4DraftCardEntry",
            "card_fields": [
                "status_id",
                "presentation_status",
                "display_name_zh",
                "rank",
                "effect_text_zh",
                "duration_seconds",
            ],
            "stable_summary_fields": [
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
                "presentation_status",
                "display_name_zh",
                "effect_text_zh",
            ],
            "snapshot_is_execution_and_presentation_truth": True,
            "all_fields_type_sensitive_deep_exact": True,
        },
        "workflow_test_copy": {
            "presentation_status": "workflow_test",
            "workflow_test_tower_timed": {
                "display_name_zh": "节点加速",
                "rank_effect_text_zh": [
                    "抗体发射节点攻击间隔降低5%",
                    "抗体发射节点攻击间隔降低10%",
                    "抗体发射节点攻击间隔降低15%",
                ],
            },
            "workflow_test_hero_timed": {
                "display_name_zh": "巨噬强化",
                "rank_effect_text_zh": [
                    "巨噬细胞射手攻击伤害提高10%",
                    "巨噬细胞射手攻击伤害提高20%",
                    "巨噬细胞射手攻击伤害提高30%",
                ],
            },
            "workflow_test_enemy_timed": {
                "display_name_zh": "病原迟滞",
                "rank_effect_text_zh": [
                    "敌人移动速度降低5%",
                    "敌人移动速度降低10%",
                    "敌人移动速度降低15%",
                ],
            },
            "duration_seconds_by_rank": [5.0, 7.0, 9.0],
            "formal_naming_or_balance_established": False,
        },
        "safe_open_and_pause": {
            "draft_ready_role": "register_pending_request_only",
            "opens_inside_kill_or_settlement_stack": False,
            "safe_blockers": [
                "tower_or_hero_placement_preview",
                "skill_targeting",
                "loading",
                "manual_pause_or_confirmation",
                "restart_or_return",
                "victory_or_defeat",
                "other_modal",
                "terminal_request",
            ],
            "freeze_reasons": ["manual_pause", "state_draft"],
            "pause_menu_and_draft_modal_can_overlap": False,
            "frozen_systems": [
                "game_time",
                "enemy",
                "tower",
                "hero",
                "projectile",
                "wave",
                "cooldown",
                "status_time",
            ],
            "terminal_preempts_pending_or_open_draft": True,
            "terminal_uses_unique_run_cleanup": True,
            "status_time_starts_after_modal_close_and_combat_resume": True,
        },
        "reroll_and_failure": {
            "formal_pool_size": 3,
            "reroll_visible": True,
            "reroll_enabled_in_formal_pool": False,
            "disabled_reason": "insufficient_reroll_alternatives",
            "formal_pool_view": {
                "reroll_enabled": False,
                "reroll_disabled_reason": "insufficient_reroll_alternatives",
            },
            "disabled_path_mutates_offer_count_or_rng": False,
            "six_status_fixture_isolated": True,
            "six_status_fixture_first_view": {
                "reroll_enabled": True,
                "reroll_disabled_reason": "",
            },
            "six_status_fixture_after_reroll_view": {
                "reroll_enabled": False,
                "reroll_disabled_reason": "reroll_exhausted",
            },
            "failed_confirmation_preserves_offer_selection_and_freeze": True,
            "failure_reason_owner": "D2_RogueStatusRunDraftCore",
            "automatic_retry": False,
        },
        "active_feedback": {
            "source": "GlobalStatusRegistry_read_only_queries",
            "ui_owns_countdown": False,
            "feedback_visible_while_active": True,
            "format": "workflow_test_text_name_and_remaining_seconds",
            "formal_icon_audio_vfx_established": False,
        },
        "validation": {
            "requires_real_mouse_control_events": True,
            "direct_callback_or_port_or_registry_call_sufficient": False,
            "viewport_sizes": [[1536, 864], [960, 540]],
            "harness_qualification_and_product_matrix_separate": True,
            "user_playtest_required_for_acceptance": True,
            "run_budget": {
                "development_feedback": 0,
                "cold_import_max_if_host_missing_or_stale": 1,
                "harness_qualification_max": 1,
                "formal_product_matrix_max": 1,
                "automatic_retries": 0,
            },
        },
        "future_implementation_identity": {
            "task_id": "CH01-ROGUE-STATUS-D4A-MOUSE-PLAYER-REACHABILITY-IMPLEMENTATION-01",
            "acceptance_target_id": "d4a_rogue_status_mouse_player_reachability_workflow_smoke",
            "authorization_revision": 1,
            "fresh_user_authorization_after_r49_required": True,
        },
        "d3_continuity": {
            "existing_acceptance_target_unchanged": "d3_timed_state_atomic_non_ui_smoke",
            "prior_non_convergent_attempts_preserved": 2,
            "existing_four_stage_conclusion_preserved": True,
            "new_d4a_target_does_not_rewrite_or_reset_d3_history": True,
        },
    }


class ValidationError(RuntimeError):
    pass


def expected_rogue_status_d4a_validation_chain_hardening() -> dict:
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


def expected_canonical_truth_validation_recovery() -> dict:
    return {
        "scope": {
            "batch": "canonical_truth_and_validation_recovery_contract_only",
            "changed_modules": ["GD-RESULTS-001", "ENG-RUN-VALIDATION-001"],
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


def expected_dynamic_status_validator_decoupling() -> dict:
    return {
        "scope": {
            "batch": "dynamic_status_validator_decoupling_governance_only",
            "changed_modules": ["GOV-DOC-SYNC-001"],
            "godot_product_files_changed": False,
            "godot_validation_tools_changed": False,
            "godot_runs": 0,
            "prior_dynamic_candidate_applied": False,
        },
        "dynamic_timestamp": {
            "metadata_is_immutable_release_input": False,
            "required_line": "更新时间：YYYY-MM-DD",
            "exactly_one": True,
            "strict_calendar_date": True,
            "historical_date_equality_required": False,
            "wall_clock_freshness_checked": False,
            "semantic_facts_checked_separately": True,
            "r51_status_updated_on_role": "historical_release_evidence_only",
        },
        "successor_boundary": {
            "source_task_id": "CH01-DYNAMIC-STATE-REAL-ENVIRONMENT-QUALIFICATION-SYNC-01",
            "dynamic_sync_automatic": False,
            "separate_replay_and_validation_required": True,
            "product_task_authorized": False,
        },
    }


def expected_return_exit_independent_validation_recovery() -> dict:
    return {
        "scope": {
            "batch": "return_exit_independent_validation_recovery_contract_only",
            "changed_modules": ["ENG-ARCH-001", "ENG-RUN-VALIDATION-001"],
            "unchanged_module_count": 32,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "implementation_authorized": False,
            "product_validation_authorized": False,
        },
        "validation_seam": {
            "owner": "formal_ch01_scene",
            "signature": "request_validation_result_for_test(outcome: StringName) -> bool",
            "activation_argument": "--ch01-validation-contract=return-exit-v1",
            "activation_occurrence_required": 1,
            "accepted_outcomes": ["victory", "defeat"],
            "preconditions": ["run_ready", "clean_prepare_phase", "not_paused", "not_terminal", "no_deployment_preview", "no_return_request", "no_restart_request"],
            "failure_has_zero_side_effects": True,
            "success_delegates_existing_terminal_flow_only": True,
            "adds_persistent_state": False,
        },
        "forbidden_expansion": {
            "automatic_terminal_command": False,
            "player_button": False,
            "keyboard_shortcut": False,
            "debug_menu": False,
            "reward": False,
            "save": False,
            "next_level": False,
            "second_cleanup_path": False,
        },
        "history_preservation": {
            "route": "user_approved_structural_recovery",
            "old_patch_replayed": False,
            "old_evidence_deleted_or_rewritten": False,
            "new_identity_resets_non_convergence_history": False,
            "old_private_terminal_entry_consumer_is_approved": False,
            "old_pressed_emit_fixture_is_approved": False,
        },
        "serial_tasks": {
            "contract_task_id": "CH01-RETURN-EXIT-INDEPENDENT-VALIDATION-RECOVERY-CONTRACT-01",
            "implementation_task_id": "CH01-RETURN-EXIT-VALIDATION-SEAM-CONSUMER-MIGRATION-IMPLEMENTATION-01",
            "validation_task_id": "CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-01",
            "implementation_task_initialized_or_authorized": False,
            "validation_task_initialized_or_authorized": False,
            "automatic_successor_start": False,
        },
        "future_validation": {
            "acceptance_target_id": "return_exit_first_version_explicit_token_consumer_recovery",
            "authorization_revision": 1,
            "stage_order": ["evidence_root_preparation", "cold_import", "harness_qualification", "product_validation"],
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "product_matrix_max": 1, "automatic_retries": 0},
            "top_level_failure_stops_without_same_task_repair_rerun": True,
            "qualify_harness_substitutes_product_matrix": False,
            "natural_five_wave_victory_verified": False,
            "base_zero_defeat_verified": False,
            "normal_speed_human_full_run_verified": False,
            "shared_validation_core_overall_pass_established": False,
        },
        "preserved_contracts": {
            "gd_run_flow_revision": 6,
            "gd_results_revision": 3,
            "gd_lobby_revision": 6,
            "player_rules_changed": False,
            "return_exit_independently_verified": False,
            "existing_implemented_semantic_reviewed_accepted_preserved": True,
            "d4a_stop_boundary_preserved": True,
        },
    }


def expected_return_exit_product_matrix_authorized_layout() -> dict:
    return {
        "scope": {
            "batch": "return_exit_product_matrix_authorized_layout_contract_only",
            "changed_modules": ["ENG-RUN-VALIDATION-001"],
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "implementation_authorized": False,
            "product_validation_authorized": False,
        },
        "authorization_revision_1_stop": {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-01",
            "acceptance_target_id": "return_exit_first_version_explicit_token_consumer_recovery",
            "authorization_revision": 1,
            "failed_stage": "offline_preflight",
            "top_level_classification": "harness_defect",
            "subreason": "matrix_evidence_root_layout_incompatible_with_canonical_bootstrap",
            "cold_import_count": 0,
            "harness_qualification_count": 0,
            "product_matrix_count": 0,
            "godot_process_count": 0,
            "automatic_retry_count": 0,
            "product_conclusion_established": False,
            "history_preserved": True,
        },
        "canonical_evidence_root": {
            "bootstrap_owner": "evidence_root_bootstrap.py",
            "leaf_derivation": "task_id.lower().replace('-', '_')",
            "location": "project_root/docs/validation/<task_leaf>",
            "direct_child_required": True,
            "identity_marker": ".evidence-root-identity.json",
            "identity_fields": ["task_id", "acceptance_target_id", "authorization_revision"],
            "consumer_creates_or_repairs_root": False,
            "second_uppercase_task_root_allowed": False,
            "symbolic_link_allowed": False,
            "path_escape_allowed": False,
        },
        "product_stage_reservation": {
            "layout_owner": "reserve_authorized_run_layout",
            "identity_fields": ["task_id", "acceptance_target_id", "authorization_revision", "stage"],
            "stage": "product_validation",
            "pre_spec_validated_before_reservation": True,
            "prior_evidence_validated_before_reservation": True,
            "output_directory_derived_from_authorization_key": True,
            "run_id_is_label_only": True,
            "reservation_is_at_most_once": True,
            "terminal_record_required_for": ["success", "case_failure", "timeout", "launch_error", "exception"],
            "rerun_after_reservation": False,
        },
        "product_pre_spec": {
            "single_authoritative_spec": True,
            "bindings": [
                "product_hash", "harness_hash", "engine_identity", "environment_result",
                "qualification_result", "case_manifest", "authorization_identity",
                "expected_screenshot_set",
            ],
            "arbitrary_blank_output_directory_argument": False,
            "unknown_or_drifted_input_fails_before_reservation": True,
        },
        "orchestration_boundary": {
            "python_subprocess_shell": False,
            "fixed_argument_arrays": True,
            "godot_user_arguments_after_double_dash": True,
            "python_decides_product_business_result": False,
            "receipt_fields": ["case_id", "process_status", "result_file_hash", "screenshot_hashes"],
            "product_pass_sources": ["gdscript_structured_assertions", "independent_semantic_review"],
        },
        "successor_tasks": {
            "implementation_task_id": "CH01-RETURN-EXIT-PRODUCT-MATRIX-AUTHORIZED-LAYOUT-IMPLEMENTATION-01",
            "validation_task_id": "CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-02",
            "acceptance_target_id": "return_exit_first_version_explicit_token_consumer_recovery",
            "authorization_revision": 2,
            "inherits_revision_1_stop": True,
            "stage_order": ["evidence_root_preparation", "cold_import", "harness_qualification", "product_validation"],
            "budget": {
                "cold_import_max": 1,
                "harness_qualification_max": 1,
                "product_matrix_max": 1,
                "product_matrix_case_count": 20,
                "godot_process_max": 22,
                "automatic_retries": 0,
            },
            "automatic_successor_start": False,
        },
        "preserved_conclusions": {
            "return_exit_independently_verified": False,
            "existing_implemented_semantic_reviewed_accepted_preserved": True,
            "shared_validation_core_overall_pass_established": False,
            "d4a_stop_boundary_preserved": True,
            "natural_five_wave_victory_verified": False,
            "base_zero_defeat_verified": False,
            "normal_speed_human_full_run_verified": False,
        },
    }


def expected_return_exit_harness_rehabilitation(repo: Path) -> dict:
    consumer = "validation/ch01_return_exit_explicit_token_consumer_recovery/return_exit_case_consumer.gd"
    runner = "validation/ch01_return_exit_explicit_token_consumer_recovery/run_product_matrix.py"
    spec_builder = "validation/ch01_return_exit_explicit_token_consumer_recovery/product_matrix_spec_builder.py"
    frozen_source_hashes = {
        "ch01_demo_scene.gd": "59687c21440b6e2a46c6c4c565088760fc894b3ff2110565356ed683b13fac06",
        consumer: "6019fab8504e945fd47a7b5da6e774f52e7ab127d62491ee8584dbf32b7f62ac",
        runner: "81cb08c5047a29a8f1807a81c12e9a57b2da12be3636377fca8028555f37fb6e",
        spec_builder: "83fde37d312fcae6c762947e8f7f2c16dcee77be7cc42abf6701042fbbb327b5",
    }
    return {
        "scope": {
            "batch": "return_exit_harness_rehabilitation_contract_only",
            "changed_modules": ["ENG-RUN-VALIDATION-001"],
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "successor_implementation_authorized": False,
            "harness_qualification_authorized": False,
            "product_validation_authorized": False,
        },
        "authorization_revision_2_stop": {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-02",
            "acceptance_target_id": "return_exit_first_version_explicit_token_consumer_recovery",
            "authorization_revision": 2,
            "failed_stage": "harness_qualification",
            "top_level_classification": "harness_defect",
            "subreason": "return_exit_case_consumer_invalid_string_absolute_path_api",
            "cold_import_count": 1,
            "harness_qualification_count": 1,
            "product_matrix_count": 0,
            "godot_project_process_count": 2,
            "automatic_retry_count": 0,
            "screenshot_count": 0,
            "product_conclusion_established": False,
            "outcomes_established": {
                "implemented": False,
                "independently_verified": False,
                "semantic_reviewed": False,
                "accepted": False,
            },
            "history_preserved": True,
        },
        "byte_identity": {
            "all_frozen_sources_unchanged": True,
            "source_sha256": frozen_source_hashes,
        },
        "observed_harness_gaps": {
            "consumer_path_api": {
                "path": consumer,
                "source_sha256": frozen_source_hashes[consumer],
                "observed_invalid_call": "String.is_absolute()",
                "godot_4_6_api": "String.is_absolute_path()",
                "qualification_parse_failure": True,
            },
            "consumer_result_identity": {
                "path": consumer,
                "hardcoded_task_id": "CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-01",
                "hardcoded_authorization_revision": 1,
                "does_not_match_revision_2_spec": True,
            },
            "runner_result_validation": {
                "path": runner,
                "source_sha256": frozen_source_hashes[runner],
                "spec_builder_path": spec_builder,
                "spec_builder_sha256": frozen_source_hashes[spec_builder],
                "reads_structured_result": False,
                "validates_authorization_identity": False,
                "validates_case_id": False,
                "validates_assertion_counts": False,
                "validates_passed_field": False,
                "validates_terminal_marker": False,
            },
        },
        "stop_boundary": {
            "same_product_acceptance_target_non_convergence_count": 2,
            "authorization_revision_3_allowed": False,
            "direct_product_matrix_rerun_allowed": False,
            "new_task_id_resets_history": False,
            "new_run_id_resets_history": False,
            "harness_qualification_is_product_validation": False,
            "product_remains_frozen": True,
        },
        "successor_tasks": {
            "implementation_task_id": "CH01-RETURN-EXIT-HARNESS-COMPATIBILITY-IDENTITY-HARDENING-IMPLEMENTATION-01",
            "implementation_scope": [
                "consumer_path_api",
                "consumer_authorization_identity",
                "runner_structured_result_validation",
                "offline_tests",
            ],
            "implementation_godot_runs": 0,
            "implementation_product_files_changed": False,
            "qualification_task_id": "CH01-RETURN-EXIT-HARNESS-REHABILITATION-QUALIFICATION-01",
            "qualification_acceptance_target_id": "return_exit_explicit_token_consumer_harness_rehabilitation",
            "qualification_authorization_revision": 1,
            "qualification_budget": {
                "cold_import_max": 1,
                "harness_qualification_max": 1,
                "product_matrix_max": 0,
                "automatic_retries": 0,
            },
            "qualification_proves": ["consumer_parse", "minimum_project_load", "result_structure_contract"],
            "qualification_does_not_prove": [
                "return_exit_product_behavior",
                "return_exit_independent_validation",
                "shared_validation_core_overall_pass",
            ],
            "stop_for_user_decision_after_qualification": True,
            "automatic_successor_start": False,
        },
        "preserved_conclusions": {
            "return_exit_independently_verified": False,
            "existing_implemented_semantic_reviewed_accepted_preserved": True,
            "shared_validation_core_overall_pass_established": False,
            "d4a_stop_boundary_preserved": True,
            "old_logs_and_evidence_preserved": True,
        },
    }


def expected_return_exit_qualified_product_recovery() -> dict:
    return {
        "scope": {
            "batch": "return_exit_qualified_product_recovery_contract_only",
            "changed_modules": ["ENG-RUN-VALIDATION-001"],
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False,
            "contract_change_scope_guard_passed": True,
        },
        "preserved_history": {
            "old_acceptance_target_id": "return_exit_first_version_explicit_token_consumer_recovery",
            "non_convergence_count": 2,
            "authorization_revision_3_allowed": False,
            "direct_old_matrix_rerun_allowed": False,
            "new_identity_resets_history": False,
            "old_evidence_rewritten_or_deleted": False,
        },
        "r55_qualification_fact": {
            "task_id": "CH01-RETURN-EXIT-HARNESS-REHABILITATION-QUALIFICATION-01",
            "acceptance_target_id": "return_exit_explicit_token_consumer_harness_rehabilitation",
            "authorization_revision": 1,
            "cold_import_count": 1,
            "harness_qualification_count": 1,
            "product_matrix_count": 0,
            "automatic_retry_count": 0,
            "godot_project_process_count": 2,
            "screenshot_count": 0,
            "qualified": True,
            "proves": ["consumer_parse", "minimum_project_load", "result_structure_contract"],
            "does_not_prove": [
                "return_exit_product_behavior",
                "return_exit_independent_validation",
                "shared_validation_core_overall_pass",
            ],
            "reusable_as_future_product_prerequisite": False,
        },
        "successor_tasks": {
            "implementation_task_id": "CH01-RETURN-EXIT-AUTHORIZATION-IDENTITY-EXTERNALIZATION-IMPLEMENTATION-01",
            "implementation_scope": [
                "authorization_identity_externalization",
                "canonical_evidence_root_identity_derivation",
                "r56_route_manifest",
                "offline_failure_closed_tests",
            ],
            "implementation_product_files_changed": False,
            "implementation_godot_runs": 0,
            "validation_task_id": "CH01-RETURN-EXIT-FIRST-VERSION-QUALIFIED-PRODUCT-RECOVERY-01",
            "acceptance_target_id": "return_exit_first_version_qualified_harness_product_recovery",
            "authorization_revision": 1,
            "new_target_is_explicit_successor": True,
            "old_non_convergence_history_preserved": True,
            "tasks_strictly_serial": True,
            "separate_lifecycle_authorizations_required": True,
        },
        "identity_externalization_contract": {
            "authorization_sources": ["canonical_evidence_root_identity_marker", "r56_route_manifest"],
            "stage": "product_validation",
            "case_manifest_is_authorization_source": False,
            "arbitrary_acceptance_target_allowed": False,
            "old_acceptance_target_reuse_allowed": False,
            "wrong_task_or_revision_allowed": False,
            "path_escape_or_symlink_allowed": False,
            "duplicate_stage_reservation_allowed": False,
            "spec_drift_allowed": False,
            "missing_identity_allowed": False,
            "consumer_result_identity_must_match": True,
        },
        "validation_chain": {
            "stage_order": ["evidence_root_preparation", "cold_import", "harness_qualification", "product_validation"],
            "budget": {
                "cold_import_max": 1,
                "harness_qualification_max": 1,
                "product_matrix_max": 1,
                "product_matrix_case_count": 20,
                "expected_screenshot_count": 8,
                "godot_project_process_max": 22,
                "automatic_retries": 0,
            },
            "failure_stops_without_same_task_repair_or_rerun": True,
            "product_and_harness_frozen_during_validation": True,
            "original_viewport_images_require_individual_review": True,
        },
        "preserved_conclusions": {
            "return_exit_independently_verified": False,
            "existing_implemented_semantic_reviewed_accepted_preserved": True,
            "shared_validation_core_overall_pass_established": False,
            "natural_five_wave_victory_verified": False,
            "base_zero_defeat_verified": False,
            "normal_speed_human_full_run_verified": False,
            "d4a_stop_boundary_preserved": True,
        },
    }


def expected_return_exit_authorized_qualification_capture_recovery() -> dict:
    return {
        "scope": {
            "batch": "return_exit_authorized_qualification_capture_recovery_contract_only",
            "changed_modules": ["ENG-RUN-VALIDATION-001"],
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False,
            "contract_change_scope_guard_passed": True,
        },
        "preserved_history": {
            "old_acceptance_target_id": "return_exit_first_version_explicit_token_consumer_recovery",
            "non_convergence_count": 2,
            "authorization_revision_3_allowed": False,
            "direct_old_matrix_rerun_allowed": False,
            "r56_successor_task_id": "CH01-RETURN-EXIT-FIRST-VERSION-QUALIFIED-PRODUCT-RECOVERY-01",
            "r56_successor_acceptance_target_id": "return_exit_first_version_qualified_harness_product_recovery",
            "r56_successor_authorization_revision": 1,
            "r56_stop_stage": "offline_preflight",
            "r56_stop_classification": "contract_gap",
            "r56_stop_reason": "required_lobby_exit_confirmation_capture_missing_before_confirm_click",
            "r56_counts": {"cold_import": 0, "harness_qualification": 0, "product_matrix": 0, "godot_project_processes": 0, "screenshots": 0, "automatic_retries": 0},
            "r56_outcomes_established": {"implemented": False, "independently_verified": False, "semantic_reviewed": False, "accepted": False},
            "r56_stop_is_product_failure": False,
            "r56_stop_consumes_new_route_budget": False,
            "new_identity_resets_history": False,
            "old_evidence_rewritten_or_deleted": False,
            "r56_route_manifest_preserved_as_history": True,
        },
        "qualification_authorization_contract": {
            "stage": "harness_qualification",
            "authorization_fields": ["task_id", "acceptance_target_id", "authorization_revision", "stage"],
            "canonical_evidence_root_required": True,
            "full_spec_validated_before_reservation": True,
            "invalid_spec_identity_or_path_creates_stage_record": False,
            "reserved_stage_always_writes_one_terminal_state": True,
            "reserved_terminal_outcomes": ["success", "failure", "timeout", "exception"],
            "run_id_role": "label_only",
            "run_id_can_grant_second_execution": False,
            "legacy_unauthorized_specs": "historical_read_only_or_isolated_unit_fixture_only",
        },
        "qualification_result_contract": {
            "required_fields": ["authorization", "authorization_key", "canonical_baseline", "candidate_head", "cold_import_spec_sha256", "cold_import_result_sha256", "engine_identity", "environment_result_sha256", "execution_tool_hashes", "godot_project_process_count", "stage_terminal_state", "failure_classification", "terminal_marker"],
            "environment_result_hash_required": True,
            "complete_execution_tool_hashes": ["return_exit_case_consumer.gd", "return_exit_minimum_loader.gd", "authorized_route_manifest.json", "case_manifest.json", "run_product_matrix.py", "output_layout.py", "capture_cold_import.py", "qualify_harness.py", "spec_builder.py", "lint_harness_signal_observers.py", "engine_identity.py", "godot_engine_identity_lock.json"],
            "source_or_tool_hash_drift_rejected": True,
        },
        "capture_contract": {
            "case_id": "lobby_exit_confirm",
            "screenshot": "lobby-exit-confirmation-960x540.png",
            "viewport_size": [960, 540],
            "confirmation_dialog_visible_before_capture": True,
            "capture_succeeds_before_confirm_click": True,
            "capture_failure_dimension_mismatch_or_empty_image_blocks_confirm": True,
            "confirm_uses_real_mouse_after_capture": True,
            "exactly_one_exit_request_independently_asserted": True,
            "existing_twenty_case_business_assertions_preserved": True,
            "pause_screenshot_human_review_checks_no_visible_battle_exit": True,
        },
        "successor_tasks": {
            "implementation_task_id": "CH01-RETURN-EXIT-HARNESS-CAPTURE-AUTHORIZED-QUALIFICATION-IMPLEMENTATION-01",
            "implementation_scope": ["capture_before_confirm", "authorized_harness_qualification", "deterministic_chain_spec_builder", "r57_hash_protected_route_manifest", "offline_failure_closed_tests"],
            "implementation_product_files_changed": False,
            "implementation_godot_runs": 0,
            "qualification_task": {
                "task_id": "CH01-RETURN-EXIT-AUTHORIZED-QUALIFICATION-REHABILITATION-01",
                "acceptance_target_id": "return_exit_authorized_qualification_capture_harness_rehabilitation",
                "authorization_revision": 1,
                "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "product_matrix_max": 0, "automatic_retries": 0, "godot_project_process_max": 2},
                "establishes": ["independently_verified", "semantic_reviewed"],
                "establishes_return_exit_product_conclusion": False,
                "stop_for_user_decision_after_closeout": True,
            },
            "product_validation_task": {
                "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01",
                "acceptance_target_id": "return_exit_first_version_authorized_qualification_capture_product_recovery",
                "authorization_revision": 1,
                "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "product_matrix_max": 1, "product_matrix_case_count": 20, "expected_screenshot_count": 8, "automatic_retries": 0, "godot_project_process_max": 22},
            },
            "old_non_convergence_history_preserved": True,
            "tasks_strictly_serial": True,
            "separate_lifecycle_authorizations_required": True,
            "automatic_next_task_start": False,
        },
        "preserved_conclusions": {
            "return_exit_independently_verified": False,
            "existing_implemented_semantic_reviewed_accepted_preserved": True,
            "shared_validation_core_overall_pass_established": False,
            "natural_five_wave_victory_verified": False,
            "base_zero_defeat_verified": False,
            "normal_speed_human_full_run_verified": False,
            "d4a_stop_boundary_preserved": True,
        },
    }


def expected_return_exit_pause_cancel_oracle_recovery() -> dict:
    return {
        "scope": {
            "batch": "return_exit_pause_cancel_oracle_recovery_contract_only",
            "changed_modules": ["ENG-RUN-VALIDATION-001"],
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False,
            "contract_change_scope_guard_passed": True,
        },
        "r57_stop_fact": {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01",
            "acceptance_target_id": "return_exit_first_version_authorized_qualification_capture_product_recovery",
            "authorization_revision": 1,
            "failure_classification": "harness_defect",
            "failure_code": "pause_cancel_cleanup_oracle_compares_pre_pause_snapshot_against_intentionally_paused_state",
            "cold_import_count": 1,
            "harness_qualification_count": 1,
            "product_matrix_count": 1,
            "godot_project_process_count": 13,
            "product_cases_passed": 10,
            "failed_case_id": "pause_return_cancel",
            "product_cases_failed": 1,
            "product_cases_not_run": 9,
            "automatic_retry_count": 0,
            "screenshot_count": 1,
            "failed_assertion_id": "cancel_cleanup_unchanged",
            "outcomes_established": {"implemented": False, "independently_verified": False, "semantic_reviewed": False, "accepted": False},
            "return_exit_existing_implemented_semantic_reviewed_accepted_preserved": True,
            "return_exit_independently_verified": False,
            "cumulative_history": {
                "original_target_non_convergence_count": 2,
                "r56_successor_zero_run_stop_count": 1,
                "r57_successor_matrix_stop_count": 1,
            },
            "r57_identity_rerun_allowed": False,
            "new_identity_resets_history": False,
        },
        "pause_cancel_oracle": {
            "required_order": [
                "capture_full_player_profile_before_pause",
                "real_mouse_pause",
                "assert_paused",
                "capture_full_paused_cleanup_snapshot_before_confirmation",
                "open_return_confirmation",
                "assert_confirmation_visible",
                "capture_viewport_before_cancel",
                "real_mouse_cancel",
                "reacquire_confirmation_and_capture_full_cleanup_snapshot_after_cancel",
                "assert_still_paused_and_confirmation_closed",
                "assert_profile_unchanged",
                "assert_full_paused_cleanup_snapshot_deep_equal",
            ],
            "profile_baseline_must_be_before_pause": True,
            "baseline_must_be_after_pause": True,
            "baseline_must_be_before_confirmation": True,
            "complete_snapshot_fields": [
                "return_to_lobby_requested", "runtime_initialized", "wave_in_progress", "current_wave_index",
                "enemy_count", "tower_count", "active_hero_count", "economy_balance",
                "economy_transaction_count", "game_paused", "lifecycle_generation", "scene_owned_timer_count",
                "minimum_feedback_tween_count", "active_dynamic_audio_player_count", "test_music_playing",
                "projectile_count", "impact_vfx_count", "registered_status_target_count", "registered_status_effect_count",
            ],
            "snapshot_sources": ["direct_get_run_cleanup_snapshot_before_confirmation", "direct_get_run_cleanup_snapshot_after_cancel"],
            "snapshot_fields_may_be_removed": False,
            "snapshot_fields_may_be_popped_overwritten_normalized_or_reconstructed": False,
            "field_allowlist_comparison_allowed": False,
            "projected_cleanup_summary_allowed": False,
            "json_string_or_hash_substitute_allowed": False,
            "timer_or_audio_fields_may_be_ignored": False,
            "full_snapshot_deep_exact_comparison_required": True,
            "required_assertion_id": "cancel_cleanup_unchanged",
            "required_assertion_actual_and_expected_are_complete_snapshots": True,
            "independent_runner_checks_assertion_id_field_set_and_value_equality": True,
            "product_code_or_player_rule_change_allowed": False,
        },
        "implementation_task": {
            "task_id": "CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-HARDENING-IMPLEMENTATION-01",
            "allowed_scope": ["return_exit_consumer", "hash_protected_route", "oracle_diagnostic_spec_and_runner", "offline_tests"],
            "product_files_changed": False,
            "godot_runs": 0,
            "formal_product_matrix_case_count_preserved": 20,
            "formal_product_matrix_screenshot_count_preserved": 8,
            "protected_route_allowed_identities": [
                {"task_id": "CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-ISOLATED-DIAGNOSTIC-01", "acceptance_target_id": "return_exit_pause_cancel_oracle_isolated_diagnostic", "authorization_revision": 1, "stage": "oracle_diagnostic"},
                {"task_id": "CH01-RETURN-EXIT-FIRST-VERSION-PAUSE-CANCEL-ORACLE-PRODUCT-RECOVERY-01", "acceptance_target_id": "return_exit_first_version_pause_cancel_oracle_hardened_product_recovery", "authorization_revision": 1, "stage": "product_validation"},
            ],
            "rejected_identity_or_reuse": [
                "r57_task_target_or_revision_any_new_stage", "old_target_authorization_revision_3",
                "same_identity_changed_run_id_worktree_output_or_tool_name", "diagnostic_task_product_validation_stage",
                "product_task_oracle_diagnostic_stage", "cross_task_environment_qualification_or_stage_record_reuse",
            ],
            "four_field_authorization_and_evidence_root_identity_required": True,
        },
        "isolated_diagnostic_task": {
            "task_id": "CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-ISOLATED-DIAGNOSTIC-01",
            "acceptance_target_id": "return_exit_pause_cancel_oracle_isolated_diagnostic",
            "authorization_revision": 1,
            "stage": "oracle_diagnostic",
            "fixed_case_id": "pause_return_cancel",
            "fixed_resolution": "1536x864",
            "fixed_screenshot": "pause-return-confirmation-1536x864.png",
            "arbitrary_case_selection_allowed": False,
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "oracle_diagnostic_max": 1, "automatic_retries": 0, "godot_project_process_max": 3},
            "establishes_oracle_trust_only": True,
            "establishes_return_exit_product_conclusion": False,
            "diagnostic_evidence_reusable_by_product_task": False,
            "does_not_prove": ["960x540", "result_return", "lobby_exit", "two_cycle_cleanup", "twenty_case_matrix"],
            "stop_for_user_decision_after_closeout": True,
        },
        "full_product_task": {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-PAUSE-CANCEL-ORACLE-PRODUCT-RECOVERY-01",
            "acceptance_target_id": "return_exit_first_version_pause_cancel_oracle_hardened_product_recovery",
            "authorization_revision": 1,
            "explicit_successor_of_r57_target": True,
            "requires_closed_successful_isolated_diagnostic": True,
            "cross_task_environment_or_qualification_reuse_allowed": False,
            "r57_first_ten_passes_reusable_or_resumable": False,
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "product_matrix_max": 1, "product_matrix_case_count": 20, "expected_screenshot_count": 8, "automatic_retries": 0, "godot_project_process_max": 22},
            "failure_stops_without_same_task_repair_or_rerun": True,
            "success_establishes": ["return_exit_independently_verified"],
        },
        "serial_and_conclusion_boundary": {
            "tasks_strictly_serial": True,
            "separate_lifecycle_authorizations_required": True,
            "automatic_next_task_start": False,
            "old_failure_history_preserved": True,
            "return_exit_independently_verified": False,
            "existing_implemented_semantic_reviewed_accepted_preserved": True,
            "shared_validation_core_overall_pass_established": False,
            "natural_five_wave_victory_verified": False,
            "base_zero_defeat_verified": False,
            "normal_speed_human_full_run_verified": False,
            "d4a_stop_boundary_preserved": True,
        },
    }


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def blob(path: Path) -> str:
    data = path.read_bytes()
    return hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()


def read_json(path: Path) -> dict:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as error:
        raise ValidationError(f"invalid JSON: {path}: {error}") from error


def unique(items: list[dict], key: str, label: str) -> dict[str, dict]:
    result: dict[str, dict] = {}
    for item in items:
        value = item.get(key)
        if value in result:
            raise ValidationError(f"duplicate {label}: {value}")
        result[value] = item
    return result


def dependency_order(index: dict[str, dict]) -> list[str]:
    visiting: set[str] = set()
    visited: set[str] = set()
    order: list[str] = []

    def visit(module_id: str) -> None:
        if module_id in visiting:
            raise ValidationError(f"dependency cycle at {module_id}")
        if module_id in visited:
            return
        visiting.add(module_id)
        module = index[module_id]
        dependencies = module.get("dependencies")
        related = module.get("related")
        if not isinstance(dependencies, list) or not isinstance(related, list):
            raise ValidationError(f"invalid links: {module_id}")
        for field, values in (("dependencies", dependencies), ("related", related)):
            if len(values) != len(set(values)):
                raise ValidationError(f"duplicate {field}: {module_id}")
            if module_id in values:
                raise ValidationError(f"self reference in {field}: {module_id}")
            missing = sorted(set(values) - set(index))
            if missing:
                raise ValidationError(f"unknown {field}: {module_id}: {missing}")
        for dependency in dependencies:
            visit(dependency)
        visiting.remove(module_id)
        visited.add(module_id)
        order.append(module_id)

    for module_id in sorted(index):
        visit(module_id)
    return order


def read_current(doc_root: Path) -> str:
    path = doc_root / "releases/CURRENT"
    data = path.read_bytes() if path.is_file() else b""
    if data.startswith(b"\xef\xbb\xbf") or not data.endswith(b"\n") or data.count(b"\n") != 1:
        raise ValidationError("CURRENT format invalid")
    try:
        value = data[:-1].decode("ascii")
    except UnicodeDecodeError as error:
        raise ValidationError("CURRENT must be ASCII") from error
    if value.strip() != value or not RELEASE_ID.fullmatch(value):
        raise ValidationError("CURRENT value invalid")
    return value


def read_release_index(repo: Path, doc_root: Path) -> dict[str, dict]:
    path = doc_root / "releases/release-index.json"
    registry = read_json(path)
    entries = registry.get("releases")
    if registry.get("schema_version") != 1 or not isinstance(entries, list) or not entries:
        raise ValidationError("invalid release index")
    index = unique(entries, "release_id", "release index id")
    for release_id, entry in index.items():
        expected = f"项目通用资料/正式文档/releases/{release_id}.json"
        if not RELEASE_ID.fullmatch(str(release_id)) or entry.get("path") != expected:
            raise ValidationError(f"release index path mismatch: {release_id}")
        manifest_path = repo / expected
        if not manifest_path.is_file() or digest(manifest_path) != entry.get("sha256"):
            raise ValidationError(f"published manifest hash mismatch: {release_id}")
    published_on_disk: set[str] = set()
    for manifest_path in sorted((doc_root / "releases").glob("CH01-*.json")):
        manifest = read_json(manifest_path)
        if manifest.get("status") == "published":
            published_on_disk.add(str(manifest.get("release_id")))
    if published_on_disk != set(index):
        raise ValidationError("release index/published manifest set mismatch")
    return index


def resolve_disposition_target(repo: Path, target: str, modules: dict[str, dict], releases: dict[str, dict]) -> None:
    if target.startswith("module:"):
        module_id = target.removeprefix("module:")
        if module_id not in modules:
            raise ValidationError(f"disposition target module missing: {module_id}")
        return
    if target.startswith("manifest:"):
        release_id = target.removeprefix("manifest:")
        if release_id not in releases:
            raise ValidationError(f"disposition target release missing: {release_id}")
        return
    if target.startswith("file:"):
        location = target.removeprefix("file:")
        if "#" not in location:
            raise ValidationError(f"disposition file target lacks section: {target}")
        relative, heading = location.rsplit("#", 1)
        path = repo / relative
        if not relative or not heading.strip() or not path.is_file():
            raise ValidationError(f"disposition file target missing: {target}")
        headings = {
            line.lstrip("#").strip()
            for line in path.read_text(encoding="utf-8").splitlines()
            if line.startswith("#")
        }
        if heading not in headings:
            compat_path = repo / "项目通用资料/项目记忆/任务生命周期/legacy-compat.json"
            compat = read_json(compat_path) if compat_path.is_file() else {}
            matches = [
                item for item in compat.get("sources", [])
                if item.get("original_path") == relative
            ]
            frozen = repo / matches[0]["frozen_path"] if len(matches) == 1 else None
            if frozen is None or not frozen.is_file() or digest(frozen) != matches[0].get("sha256"):
                raise ValidationError(f"disposition target section missing: {target}")
            frozen_headings = {
                line.lstrip("#").strip()
                for line in frozen.read_text(encoding="utf-8").splitlines()
                if line.startswith("#")
            }
            if heading not in frozen_headings:
                raise ValidationError(f"disposition target section missing: {target}")
        return
    raise ValidationError(f"unsupported disposition target: {target}")


def validate_release(
    repo: Path,
    release_id: str | None = None,
    allow_shadow: bool = False,
    _validate_all_published: bool | None = None,
) -> dict:
    doc_root = repo / DOC_ROOT_REL
    current = read_current(doc_root)
    releases = read_release_index(repo, doc_root)
    selected = release_id or current
    # R51/R52 retain their dedicated live-status regression while later immutable
    # releases validate frozen evidence rather than accumulating historical prose
    # in the current high-level status file.
    legacy_dynamic_status_contract = selected in {R51, R52}
    if selected not in releases:
        raise ValidationError(f"unknown published release: {selected}")
    manifest_path = repo / releases[selected]["path"]
    manifest = read_json(manifest_path)
    schema_version = manifest.get("schema_version")
    if schema_version not in {2, 3}:
        raise ValidationError("unsupported canonical manifest schema")
    if manifest.get("release_id") != selected:
        raise ValidationError("manifest filename/release_id mismatch")
    if not allow_shadow and (manifest.get("status") != "published" or manifest.get("authority") != "canonical_markdown_modules"):
        raise ValidationError("CURRENT must resolve a published canonical release")
    if manifest.get("atomic_cutover_commit") != "verified_by_git_parent_and_execution_return_not_self_referenced":
        raise ValidationError("manifest commit anchoring policy mismatch")
    parent = manifest.get("cutover_parent_commit")
    if not isinstance(parent, str) or not re.fullmatch(r"[0-9a-f]{40}", parent):
        raise ValidationError("invalid cutover parent commit")
    snapshot = manifest.get("historical_status_snapshot", {})
    if not snapshot.get("historical_snapshot_only"):
        raise ValidationError("status snapshot must be historical only")
    is_worktree = subprocess.run(
        ["git", "rev-parse", "--is-inside-work-tree"], cwd=repo,
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    ).returncode == 0
    if is_worktree:
        try:
            parent_status = subprocess.run(
                ["git", "show", f"{parent}:{snapshot['path']}"],
                cwd=repo,
                check=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
            ).stdout
        except (subprocess.CalledProcessError, KeyError) as error:
            raise ValidationError("cannot resolve parent status snapshot") from error
        if hashlib.sha256(parent_status).hexdigest() != snapshot.get("sha256_at_cutover_parent"):
            raise ValidationError("parent status snapshot hash mismatch")

    modules = manifest.get("modules")
    expected_module_count = release_module_count(selected)
    if not isinstance(modules, list) or len(modules) != expected_module_count:
        raise ValidationError(f"manifest must contain {expected_module_count} modules")
    index = unique(modules, "module_id", "module_id")
    order = dependency_order(index)
    identities: dict[tuple[str, int], str] = {}
    for module_id, module in index.items():
        if not MODULE_ID.fullmatch(module_id) or module.get("domain") != module_id.split("-", 1)[0]:
            raise ValidationError(f"module identity/domain mismatch: {module_id}")
        revision = module.get("revision")
        if not isinstance(revision, int) or revision < 1:
            raise ValidationError(f"invalid canonical revision: {module_id}@{revision}")
        expected = f"domains/{module['domain'].lower()}/{module_id}/r{revision:04d}.md"
        if module.get("path") != expected:
            raise ValidationError(f"immutable module path mismatch: {module_id}")
        path = doc_root / expected
        if not path.is_file() or path.stat().st_size == 0:
            raise ValidationError(f"missing or empty module: {module_id}")
        actual_hash = digest(path)
        actual_blob = blob(path)
        if not SHA256.fullmatch(str(module.get("sha256"))) or module["sha256"] != actual_hash:
            raise ValidationError(f"module hash mismatch: {module_id}")
        if not GIT_BLOB.fullmatch(str(module.get("git_blob"))) or module["git_blob"] != actual_blob:
            raise ValidationError(f"module blob mismatch: {module_id}")
        identity = (module_id, revision)
        if identity in identities and identities[identity] != actual_hash:
            raise ValidationError(f"same module revision has different hash: {module_id}@{revision}")
        identities[identity] = actual_hash
        text = path.read_text(encoding="utf-8")
        required = (
            f"# {module_id}（{module['title']}）",
            f"- module_id（模块编号）：`{module_id}`",
            f"- revision（修订号）：`{revision}`",
            "- status（状态）：`published`（已发布）",
        )
        if any(item not in text for item in required):
            raise ValidationError(f"module header mismatch: {module_id}")

    catalog_path = doc_root / "catalog/module-catalog.json"
    if selected == current:
        catalog = read_json(catalog_path)
        catalog_index = unique(catalog.get("modules", []), "module_id", "catalog module_id")
        if set(catalog_index) != set(index):
            raise ValidationError("catalog/manifest module set mismatch")
        for module_id in index:
            fields = ("title", "domain", "revision", "path", "sha256", "git_blob", "dependencies", "related")
            if any(catalog_index[module_id].get(field) != index[module_id].get(field) for field in fields):
                raise ValidationError(f"catalog/manifest mismatch: {module_id}")

    fixed_inputs = manifest.get("fixed_inputs", {})
    for name, fixed in fixed_inputs.items():
        path = repo / fixed.get("path", "")
        if not path.is_file() or digest(path) != fixed.get("sha256"):
            raise ValidationError(f"fixed input mismatch: {name}")
    if schema_version == 2:
        required_fixed = {"catalog", "legacy_mapping", "dynamic_dispositions", "implementation_roadmap", "phase2_closeout", "module_schema", "build_plan"}
        plan_name = "build_plan"
    else:
        required_fixed = {
            "catalog", "legacy_mapping", "dynamic_dispositions", "implementation_roadmap",
            "phase2_closeout", "module_schema", "task_record_schema",
            "task_record_tools", "task_order_plan",
        }
        if selected in {"CH01-R31-DESIGN-SOURCE-COVERAGE-01", R32, R33, R34, R35, R36, R37, R38, R39, R40, R41, R42, R43, R44, R45, R46, R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {
                "design_source_coverage_schema",
                "design_source_coverage_tools",
                "r30_source_coverage_evidence",
            }
        if selected in {R32, R33, R34, R35, R36, R37, R38, R39, R40, R41, R42, R43, R44, R45, R46, R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {
                "lobby_source_plan",
                "lobby_source_inventory",
                "lobby_section_dispositions",
            }
        if selected in {R34, R35, R36, R37, R38, R39, R40, R41, R42, R43, R44, R45, R46, R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {"tower_meta_design_evidence"}
        if selected in {R35, R36, R37, R38, R39, R40, R41, R42, R43, R44, R45, R46, R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {"tower_meta_storage_deferral_evidence"}
        if selected in {R36, R37, R38, R39, R40, R41, R42, R43, R44, R45, R46, R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {"tower_choice_tooltip_evidence"}
        if selected in {R37, R38, R39, R40, R41, R42, R43, R44, R45, R46, R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {"hero_system_design_evidence"}
        if selected in {R38, R39, R40, R41, R42, R43, R44, R45, R46, R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {"window_role_research_routing_evidence"}
        if selected in {R39, R40, R41, R42, R43, R44, R45, R46, R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {"validation_harness_preflight_evidence"}
        if selected in {R40, R41, R42, R43, R44, R45, R46, R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {"task_usage_budget_pause_evidence"}
        if selected in {R41, R42, R43, R44, R45, R46, R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {"hero_skill_manual_window_evidence"}
        if selected in {R42, R43, R44, R45, R46, R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {"return_exit_first_version_evidence"}
        if selected in {R44, R45, R46, R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {"status_meta_draft_design_evidence"}
        if selected in {R45, R46, R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {"high_impact_uncertainty_review_evidence"}
        if selected in {R46, R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {"validation_execution_contract_evidence"}
        if selected in {R47, R48, R49, R50, R51, R52, R53}:
            required_fixed |= {"rogue_status_d3_transactional_route_evidence"}
        if selected in {R48, R49, R50, R51, R52, R53}:
            required_fixed |= {"rogue_status_d3_contract_hardening_evidence"}
        if selected in {R49, R50, R51, R52, R53}:
            required_fixed |= {"rogue_status_d4a_mouse_player_reachability_evidence"}
        if selected in {R50, R51, R52, R53}:
            required_fixed |= {"rogue_status_d4a_validation_chain_hardening_evidence"}
        if selected in {R51, R52, R53}:
            required_fixed |= {"canonical_truth_validation_recovery_evidence"}
        if selected in {R52, R53}:
            required_fixed |= {"dynamic_status_validator_decoupling_evidence"}
        if selected == R53:
            required_fixed |= {"return_exit_independent_validation_recovery_evidence"}
        if selected == R54:
            parent_fixed = read_json(doc_root / f"releases/{R53}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_product_matrix_authorized_layout_evidence"}
        if selected == R55:
            parent_fixed = read_json(doc_root / f"releases/{R54}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_harness_rehabilitation_evidence"}
        if selected == R56:
            parent_fixed = read_json(doc_root / f"releases/{R55}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_qualified_product_recovery_evidence"}
        if selected == R57:
            parent_fixed = read_json(doc_root / f"releases/{R56}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_authorized_qualification_capture_recovery_evidence"}
        if selected == R58:
            parent_fixed = read_json(doc_root / f"releases/{R57}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_pause_cancel_oracle_recovery_evidence"}
        if selected == R59:
            parent_fixed = read_json(doc_root / f"releases/{R58}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_pre_pause_quiescence_recovery_evidence"}
        if selected == R60:
            parent_fixed = read_json(doc_root / f"releases/{R59}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_harness_control_flow_totality_recovery_evidence"}
        if selected == R61:
            parent_fixed = read_json(doc_root / f"releases/{R60}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_960_hit_path_diagnostic_recovery_evidence"}
        if selected == R62:
            parent_fixed = read_json(doc_root / f"releases/{R61}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_hit_test_runtime_qualification_recovery_evidence"}
        if selected == R63:
            parent_fixed = read_json(doc_root / f"releases/{R62}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_blocking_modal_priority_recovery_evidence"}
        if selected == R64:
            parent_fixed = read_json(doc_root / f"releases/{R63}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_qualification_tool_list_compatibility_recovery_evidence"}
        if selected == R65:
            parent_fixed = read_json(doc_root / f"releases/{R64}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_qualification_lifecycle_successor_recovery_evidence"}
        if selected == R66:
            parent_fixed = read_json(doc_root / f"releases/{R65}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_pre_spec_compatibility_product_recovery_evidence"}
        if selected == R67:
            parent_fixed = read_json(doc_root / f"releases/{R66}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_lobby_cancel_input_diagnostic_evidence"}
        if selected == R68:
            parent_fixed = read_json(doc_root / f"releases/{R67}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_lobby_cancel_qualification_viewport_signal_recovery_evidence"}
        if selected == R69:
            parent_fixed = read_json(doc_root / f"releases/{R68}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_embedded_window_input_chain_recovery_evidence"}
        if selected == R70:
            parent_fixed = read_json(doc_root / f"releases/{R69}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"return_exit_embedded_window_input_spec_chain_recovery_evidence"}
        if selected == R71:
            parent_fixed = read_json(doc_root / f"releases/{R70}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"canonical_baseline_hygiene_recovery_evidence"}
        if selected == R72:
            parent_fixed = read_json(doc_root / f"releases/{R71}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"codex_gpt6_model_routing_evidence"}
        if selected == R73:
            parent_fixed = read_json(doc_root / f"releases/{R72}.json").get("fixed_inputs", {})
            required_fixed = set(parent_fixed) | {"authorized_internal_progression_evidence"}
        plan_name = "task_order_plan"
    if set(fixed_inputs) != required_fixed:
        raise ValidationError("fixed input set mismatch")
    plan = read_json(repo / fixed_inputs[plan_name]["path"])
    if (
        plan.get("release_id") != selected
        or plan.get("cutover_parent_commit") != parent
        or plan.get("module_count") != release_module_count(selected)
        or plan.get("disposition_count") != 78
    ):
        raise ValidationError("build plan/manifest mismatch")
    if schema_version == 3:
        task_order_release = selected == "CH01-R27-TASK-ORDER-01"
        serial_boundary_release = selected == "CH01-R28-SERIAL-BOUNDARY-01"
        research_evidence_release = selected == "CH01-R29-DEVELOPMENT-RESEARCH-EVIDENCE-01"
        legacy_design_release = selected == "CH01-R30-LEGACY-DESIGN-RECOVERY-01"
        source_coverage_release = selected == "CH01-R31-DESIGN-SOURCE-COVERAGE-01"
        lobby_design_release = selected == "CH01-R32-LOBBY-DESIGN-CONTRACT-01"
        lobby_navigation_release = selected == "CH01-R33-LOBBY-NAVIGATION-CONTRACT-01"
        tower_meta_release = selected == R34
        tower_meta_storage_release = selected == R35
        tower_choice_tooltip_release = selected == R36
        hero_system_design_release = selected == R37
        window_role_research_routing_release = selected == R38
        validation_harness_preflight_release = selected == R39
        task_usage_budget_pause_release = selected == R40
        hero_skill_manual_window_release = selected == R41
        return_exit_first_version_release = selected == R42
        return_exit_result_return_release = selected == R43
        status_meta_draft_release = selected == R44
        high_impact_uncertainty_review_release = selected == R45
        validation_execution_contract_release = selected == R46
        rogue_status_d3_transactional_route_release = selected == R47
        rogue_status_d3_contract_hardening_release = selected == R48
        rogue_status_d4a_mouse_player_reachability_release = selected == R49
        rogue_status_d4a_validation_chain_hardening_release = selected == R50
        canonical_truth_validation_recovery_release = selected == R51
        dynamic_status_validator_decoupling_release = selected == R52
        return_exit_independent_validation_recovery_release = selected == R53
        return_exit_product_matrix_authorized_layout_release = selected == R54
        return_exit_harness_rehabilitation_release = selected == R55
        return_exit_qualified_product_recovery_release = selected == R56
        return_exit_authorized_qualification_capture_recovery_release = selected == R57
        return_exit_pause_cancel_oracle_recovery_release = selected == R58
        return_exit_pre_pause_quiescence_recovery_release = selected == R59
        return_exit_harness_control_flow_totality_recovery_release = selected == R60
        return_exit_960_hit_path_diagnostic_recovery_release = selected == R61
        return_exit_hit_test_runtime_qualification_recovery_release = selected == R62
        return_exit_blocking_modal_priority_recovery_release = selected == R63
        return_exit_qualification_tool_list_compatibility_recovery_release = selected == R64
        return_exit_qualification_lifecycle_successor_recovery_release = selected == R65
        return_exit_pre_spec_compatibility_product_recovery_release = selected == R66
        return_exit_lobby_cancel_input_diagnostic_release = selected == R67
        return_exit_lobby_cancel_qualification_viewport_signal_recovery_release = selected == R68
        return_exit_embedded_window_input_chain_recovery_release = selected == R69
        return_exit_embedded_window_input_spec_chain_recovery_release = selected == R70
        canonical_baseline_hygiene_recovery_release = selected == R71
        codex_gpt6_model_routing_release = selected == R72
        authorized_internal_progression_release = selected == R73
        hero_contract_release = hero_system_design_release or window_role_research_routing_release or validation_harness_preflight_release or task_usage_budget_pause_release or hero_skill_manual_window_release
        if not task_order_release and not serial_boundary_release and not research_evidence_release and not legacy_design_release and not source_coverage_release and not lobby_design_release and not lobby_navigation_release and not tower_meta_release and not tower_meta_storage_release and not tower_choice_tooltip_release and not hero_system_design_release and not window_role_research_routing_release and not validation_harness_preflight_release and not task_usage_budget_pause_release and not hero_skill_manual_window_release and not return_exit_first_version_release and not return_exit_result_return_release and not status_meta_draft_release and not high_impact_uncertainty_review_release and not validation_execution_contract_release and not rogue_status_d3_transactional_route_release and not rogue_status_d3_contract_hardening_release and not rogue_status_d4a_mouse_player_reachability_release and not rogue_status_d4a_validation_chain_hardening_release and not canonical_truth_validation_recovery_release and not dynamic_status_validator_decoupling_release and not return_exit_independent_validation_recovery_release and not return_exit_product_matrix_authorized_layout_release and not return_exit_harness_rehabilitation_release and not return_exit_qualified_product_recovery_release and not return_exit_authorized_qualification_capture_recovery_release and not return_exit_pause_cancel_oracle_recovery_release and not return_exit_pre_pause_quiescence_recovery_release and not return_exit_harness_control_flow_totality_recovery_release and not return_exit_960_hit_path_diagnostic_recovery_release and not return_exit_hit_test_runtime_qualification_recovery_release and not return_exit_blocking_modal_priority_recovery_release and not return_exit_qualification_tool_list_compatibility_recovery_release and not return_exit_qualification_lifecycle_successor_recovery_release and not return_exit_pre_spec_compatibility_product_recovery_release and not return_exit_lobby_cancel_input_diagnostic_release and not return_exit_lobby_cancel_qualification_viewport_signal_recovery_release and not return_exit_embedded_window_input_chain_recovery_release and not return_exit_embedded_window_input_spec_chain_recovery_release and not canonical_baseline_hygiene_recovery_release and not codex_gpt6_model_routing_release and not authorized_internal_progression_release:
            raise ValidationError("unrecognized schema v3 release")
        expected_ordering = {
            "authority": "append_order",
            "global_unique_contiguous": True,
            "sequence_scope": "task_local",
            "recorded_at_role": "display_only",
        }
        if task_order_release:
            if manifest.get("parent_release_id") != "CH01-R26-CANONICAL-01":
                raise ValidationError("task-order release parent mismatch")
            changed = {
                module_id for module_id, item in index.items()
                if item["revision"] != 2
            }
            expected_changed = {
                "GOV-SOURCE-ROUTING-001", "GOV-WINDOWS-001",
                "GOV-TASK-LIFECYCLE-001", "GOV-CLOSEOUT-001",
            }
            if changed != expected_changed or any(index[item]["revision"] != 3 for item in changed):
                raise ValidationError("task-order release must change exactly four GOV modules to r3")
            if set(plan.get("changed_modules", [])) != expected_changed or plan.get("unchanged_module_count") != 27:
                raise ValidationError("task-order plan module contract mismatch")
        elif serial_boundary_release:
            if manifest.get("parent_release_id") != "CH01-R27-TASK-ORDER-01":
                raise ValidationError("serial-boundary release parent mismatch")
            parent_manifest = read_json(doc_root / "releases/CH01-R27-TASK-ORDER-01.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"GOV-TASK-LIFECYCLE-001"}:
                raise ValidationError("serial-boundary release must change exactly GOV-TASK-LIFECYCLE-001")
            lifecycle = index["GOV-TASK-LIFECYCLE-001"]
            parent_lifecycle = parent_index["GOV-TASK-LIFECYCLE-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                lifecycle.get("revision") != 4
                or parent_lifecycle.get("revision") != 3
                or any(lifecycle.get(field) != parent_lifecycle.get(field) for field in inherited_fields)
                or any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed)
            ):
                raise ValidationError("serial-boundary module inheritance mismatch")
            if set(plan.get("changed_modules", [])) != changed or plan.get("unchanged_module_count") != 30:
                raise ValidationError("serial-boundary plan module contract mismatch")
            if plan.get("serial_writer_boundary") != {
                "command_lock_scope": "single_git_common_dir_command",
                "checkout_validation_scope": "current_worktree_only",
                "cross_worktree_single_writer_machine_enforced": False,
                "planning_manual_serial_gate_required": True,
            }:
                raise ValidationError("serial-boundary plan capability contract mismatch")
        elif research_evidence_release:
            if manifest.get("parent_release_id") != "CH01-R28-SERIAL-BOUNDARY-01":
                raise ValidationError("development-research release parent mismatch")
            parent_manifest = read_json(doc_root / "releases/CH01-R28-SERIAL-BOUNDARY-01.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            expected_changed = {"ENG-ARCH-001", "ENG-ROADMAP-001", "ENG-RUN-VALIDATION-001"}
            if changed != expected_changed:
                raise ValidationError("development-research release must change exactly three ENG modules")
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            for module_id in expected_changed:
                current_module = index[module_id]
                parent_module = parent_index[module_id]
                if (
                    current_module.get("revision") != 3
                    or parent_module.get("revision") != 2
                    or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
                ):
                    raise ValidationError("development-research module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed):
                raise ValidationError("development-research unchanged module drift")
            if set(plan.get("changed_modules", [])) != expected_changed or plan.get("unchanged_module_count") != 28:
                raise ValidationError("development-research plan module contract mismatch")
            if plan.get("serial_writer_boundary") != {
                "command_lock_scope": "single_git_common_dir_command",
                "checkout_validation_scope": "current_worktree_only",
                "cross_worktree_single_writer_machine_enforced": False,
                "planning_manual_serial_gate_required": True,
            }:
                raise ValidationError("development-research serial boundary inheritance mismatch")
            if plan.get("development_research_evidence_boundary") != {
                "future_tasks_only": True,
                "retroactive_audit_required": False,
                "small_low_risk_full_research_required": False,
                "unknown_item_source_cap": {
                    "project_contracts": "target_and_hard_dependencies",
                    "official_sources": 1,
                    "necessary_external_sources": 2,
                },
                "architecture_contract_on_demand": True,
                "minimum_reliable_evidence_required": True,
                "expensive_evidence_requires_unique_coverage": True,
                "plan_freeze_after_main_and_reverse_review": True,
            }:
                raise ValidationError("development-research evidence contract mismatch")
        elif legacy_design_release:
            if manifest.get("parent_release_id") != "CH01-R29-DEVELOPMENT-RESEARCH-EVIDENCE-01":
                raise ValidationError("legacy-design recovery release parent mismatch")
            parent_manifest = read_json(doc_root / "releases/CH01-R29-DEVELOPMENT-RESEARCH-EVIDENCE-01.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            expected_changed = {"GD-WORLD-001", "GD-FUTURE-001", "ENG-ARCH-001"}
            if changed != expected_changed:
                raise ValidationError("legacy-design recovery release must change exactly three modules")
            expected_revisions = {
                "GD-WORLD-001": (2, 3),
                "GD-FUTURE-001": (2, 3),
                "ENG-ARCH-001": (3, 4),
            }
            expected_links = {
                "GD-WORLD-001": ([], ["GD-SCOPE-001", "GD-FUTURE-001"]),
                "GD-FUTURE-001": (["GD-SCOPE-001"], ["ENG-ROADMAP-001", "ENG-ARCH-001"]),
                "ENG-ARCH-001": (["GD-SCOPE-001"], ["ENG-RUN-VALIDATION-001", "GD-FUTURE-001"]),
            }
            for module_id in expected_changed:
                parent_revision, revision = expected_revisions[module_id]
                dependencies, related = expected_links[module_id]
                if (
                    parent_index[module_id].get("revision") != parent_revision
                    or index[module_id].get("revision") != revision
                    or index[module_id].get("dependencies") != dependencies
                    or index[module_id].get("related") != related
                ):
                    raise ValidationError("legacy-design recovery module contract mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed):
                raise ValidationError("legacy-design recovery unchanged module drift")
            if set(plan.get("changed_modules", [])) != expected_changed or plan.get("unchanged_module_count") != 28:
                raise ValidationError("legacy-design recovery plan module contract mismatch")
            if plan.get("serial_writer_boundary") != {
                "command_lock_scope": "single_git_common_dir_command",
                "checkout_validation_scope": "current_worktree_only",
                "cross_worktree_single_writer_machine_enforced": False,
                "planning_manual_serial_gate_required": True,
            }:
                raise ValidationError("legacy-design recovery serial boundary inheritance mismatch")
            if plan.get("development_research_evidence_boundary") != {
                "future_tasks_only": True,
                "retroactive_audit_required": False,
                "small_low_risk_full_research_required": False,
                "unknown_item_source_cap": {
                    "project_contracts": "target_and_hard_dependencies",
                    "official_sources": 1,
                    "necessary_external_sources": 2,
                },
                "architecture_contract_on_demand": True,
                "minimum_reliable_evidence_required": True,
                "expensive_evidence_requires_unique_coverage": True,
                "plan_freeze_after_main_and_reverse_review": True,
            }:
                raise ValidationError("legacy-design recovery evidence boundary inheritance mismatch")
            if plan.get("legacy_design_recovery_boundary") != {
                "declared_source_count": 11,
                "section_disposition_rows": 181,
                "gameplay_implementation_activated": False,
                "unresolved_design_gaps_preserved": True,
                "fixed_manager_tree_required": False,
                "universal_debug_overlay_required": False,
            }:
                raise ValidationError("legacy-design recovery boundary mismatch")
        elif source_coverage_release:
            if manifest.get("parent_release_id") != "CH01-R30-LEGACY-DESIGN-RECOVERY-01":
                raise ValidationError("design-source coverage release parent mismatch")
            parent_manifest = read_json(doc_root / "releases/CH01-R30-LEGACY-DESIGN-RECOVERY-01.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"GOV-SOURCE-ROUTING-001"}:
                raise ValidationError("design-source coverage release must change exactly GOV-SOURCE-ROUTING-001")
            current_module = index["GOV-SOURCE-ROUTING-001"]
            parent_module = parent_index["GOV-SOURCE-ROUTING-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                current_module.get("revision") != 4
                or parent_module.get("revision") != 3
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
                or any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed)
            ):
                raise ValidationError("design-source coverage module inheritance mismatch")
            if set(plan.get("changed_modules", [])) != changed or plan.get("unchanged_module_count") != 30:
                raise ValidationError("design-source coverage plan module contract mismatch")
            if plan.get("design_source_coverage_boundary") != {
                "future_tasks_only": True,
                "machine_discovery_roots_required": True,
                "manual_source_allowlist_sufficient": False,
                "included_section_exactly_one_disposition": True,
                "supersede_or_retire_formal_basis_required": True,
                "pending_current_entry_reachability_required": True,
                "downgrade_before_validation_forbidden": True,
                "r30_audit_is_structural_evidence_not_future_allowlist": True,
            }:
                raise ValidationError("design-source coverage boundary mismatch")
        elif lobby_design_release:
            if manifest.get("parent_release_id") != "CH01-R31-DESIGN-SOURCE-COVERAGE-01":
                raise ValidationError("lobby-design release parent mismatch")
            parent_manifest = read_json(doc_root / "releases/CH01-R31-DESIGN-SOURCE-COVERAGE-01.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index) | {"GD-LOBBY-001"}:
                raise ValidationError("lobby-design release module set mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in parent_index):
                raise ValidationError("lobby-design inherited module drift")
            lobby = index["GD-LOBBY-001"]
            if (
                lobby.get("title") != "大厅基础框架设计"
                or lobby.get("domain") != "GD"
                or lobby.get("revision") != 1
                or lobby.get("dependencies") != ["GD-SCOPE-001"]
                or lobby.get("related") != ["GD-FUTURE-001", "ENG-ROADMAP-001", "ENG-ARCH-001"]
            ):
                raise ValidationError("lobby-design module contract mismatch")
            if plan.get("changed_modules") != ["GD-LOBBY-001"] or plan.get("unchanged_module_count") != 31:
                raise ValidationError("lobby-design plan module contract mismatch")
            if plan.get("lobby_design_boundary") != {
                "design_contract_activated": True,
                "godot_implementation_activated": False,
                "visible_currency_ids": ["star_balance"],
                "display_only_entry_ids": ["level", "hero", "tower", "status", "reward", "settings"],
                "child_systems_activated": False,
                "formal_art_or_audio_activated": False,
            }:
                raise ValidationError("lobby-design boundary mismatch")
        elif lobby_navigation_release:
            if manifest.get("parent_release_id") != "CH01-R32-LOBBY-DESIGN-CONTRACT-01":
                raise ValidationError("lobby-navigation release parent mismatch")
            parent_manifest = read_json(doc_root / "releases/CH01-R32-LOBBY-DESIGN-CONTRACT-01.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("lobby-navigation module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"GD-LOBBY-001"}:
                raise ValidationError("lobby-navigation must change exactly GD-LOBBY-001")
            lobby = index["GD-LOBBY-001"]
            if (
                lobby.get("title") != "大厅基础框架设计"
                or lobby.get("domain") != "GD"
                or lobby.get("revision") != 2
                or lobby.get("dependencies") != ["GD-SCOPE-001"]
                or lobby.get("related") != ["GD-FUTURE-001", "ENG-ROADMAP-001", "ENG-ARCH-001"]
                or parent_index["GD-LOBBY-001"].get("revision") != 1
                or any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed)
            ):
                raise ValidationError("lobby-navigation module inheritance mismatch")
            if plan.get("changed_modules") != ["GD-LOBBY-001"] or plan.get("unchanged_module_count") != 31:
                raise ValidationError("lobby-navigation plan module contract mismatch")
            if plan.get("lobby_navigation_boundary") != {
                "design_contract_activated": True,
                "godot_implementation_activated": False,
                "project_launch_target": "lobby",
                "visible_currency_ids": ["star_balance"],
                "enabled_entry_ids": ["level"],
                "disabled_entry_ids": ["hero", "tower", "status", "reward", "settings"],
                "test_level": {"level_id": "ch01_test_level", "scene_path": "res://ch01_demo_scene.tscn"},
                "child_systems_activated": False,
                "formal_art_or_audio_activated": False,
            }:
                raise ValidationError("lobby-navigation boundary mismatch")
        elif tower_meta_release:
            if manifest.get("parent_release_id") != R33:
                raise ValidationError("tower-meta release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R33}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index) | {"GD-TOWER-META-001"}:
                raise ValidationError("tower-meta release module set mismatch")
            changed_existing = {
                module_id for module_id in parent_index
                if index[module_id] != parent_index[module_id]
            }
            if changed_existing != {"GD-FUTURE-001", "GD-LOBBY-001"}:
                raise ValidationError("tower-meta release existing module change mismatch")
            future = index["GD-FUTURE-001"]
            lobby = index["GD-LOBBY-001"]
            tower_meta = index["GD-TOWER-META-001"]
            if (
                parent_index["GD-FUTURE-001"].get("revision") != 3
                or future.get("revision") != 4
                or future.get("dependencies") != ["GD-SCOPE-001"]
                or future.get("related") != ["ENG-ROADMAP-001", "ENG-ARCH-001", "GD-TOWER-META-001"]
                or parent_index["GD-LOBBY-001"].get("revision") != 2
                or lobby.get("revision") != 3
                or lobby.get("dependencies") != ["GD-SCOPE-001"]
                or lobby.get("related") != ["GD-FUTURE-001", "GD-TOWER-META-001", "ENG-ROADMAP-001", "ENG-ARCH-001"]
                or tower_meta.get("title") != "塔局外成长与局内路线设计"
                or tower_meta.get("domain") != "GD"
                or tower_meta.get("revision") != 1
                or tower_meta.get("dependencies") != ["GD-SCOPE-001", "GD-TOWER-001", "GD-FUTURE-001", "GD-LOBBY-001"]
                or tower_meta.get("related") != ["GD-ECON-001", "GD-STATUS-001", "ENG-ARCH-001", "ENG-COMBAT-001", "ENG-ECON-001", "ENG-ROADMAP-001"]
                or any(
                    index[module_id] != parent_index[module_id]
                    for module_id in parent_index if module_id not in changed_existing
                )
            ):
                raise ValidationError("tower-meta module contract mismatch")
            if (
                set(plan.get("changed_modules", [])) != {"GD-FUTURE-001", "GD-LOBBY-001", "GD-TOWER-META-001"}
                or plan.get("unchanged_module_count") != 30
            ):
                raise ValidationError("tower-meta plan module contract mismatch")
            if plan.get("lobby_navigation_boundary") != {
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
            }:
                raise ValidationError("tower-meta lobby boundary mismatch")
            if plan.get("tower_meta_progression_boundary") != {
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
            }:
                raise ValidationError("tower-meta progression boundary mismatch")
            design_evidence = read_json(repo / fixed_inputs["tower_meta_design_evidence"]["path"])
            if (
                design_evidence.get("schema_version") != 1
                or design_evidence.get("task_id") != "GDD-TOWER-META-PROGRESSION-DESIGN-01"
                or design_evidence.get("evidence_kind") != "user_confirmed_tower_meta_design_trace"
                or design_evidence.get("source_hashes") != {
                    "pasted_text_sha256": "fb0efb18cc240b603e7b81012b86a6d56166c9ba6acba718c383102845537ad2",
                    "ui_structure_reference_sha256": "a97317007e86481cce1417677f6b52313c33079f2f3bcc623fda2b9c5d4adc6e",
                }
                or design_evidence.get("image_role") != "information_architecture_reference_only"
                or design_evidence.get("formal_skill_content_activated") is not False
                or design_evidence.get("godot_implementation_activated") is not False
            ):
                raise ValidationError("tower-meta design evidence boundary mismatch")
            review_path = repo / str(design_evidence.get("review_path", ""))
            if not review_path.is_file() or digest(review_path) != design_evidence.get("review_sha256"):
                raise ValidationError("tower-meta design review evidence hash mismatch")
        elif tower_meta_storage_release:
            if manifest.get("parent_release_id") != R34:
                raise ValidationError("tower-meta storage-deferral release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R34}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("tower-meta storage-deferral module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"GD-TOWER-META-001"}:
                raise ValidationError("tower-meta storage-deferral must change exactly GD-TOWER-META-001")
            tower_meta = index["GD-TOWER-META-001"]
            parent_tower_meta = parent_index["GD-TOWER-META-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                parent_tower_meta.get("revision") != 1
                or tower_meta.get("revision") != 2
                or any(tower_meta.get(field) != parent_tower_meta.get(field) for field in inherited_fields)
                or any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed)
            ):
                raise ValidationError("tower-meta storage-deferral module inheritance mismatch")
            if plan.get("changed_modules") != ["GD-TOWER-META-001"] or plan.get("unchanged_module_count") != 32:
                raise ValidationError("tower-meta storage-deferral plan module contract mismatch")
            if plan.get("tower_meta_storage_boundary") != {
                "unified_profile_model_required": True,
                "unique_runtime_writer_required": True,
                "repository_interface_required": True,
                "current_repository": "InMemoryProfileRepository",
                "direct_user_storage_write_forbidden": True,
                "disk_storage_activated": False,
                "cross_process_recovery_current_acceptance": False,
                "future_storage_task_id": "UNIFIED-PLAYER-PROFILE-STORAGE-01",
            }:
                raise ValidationError("tower-meta storage-deferral boundary mismatch")
            expected_test_values = {
                "star_balance": 30,
                "universal_fragment_balance": 5,
                "workflow_test_tower_unlock_cost": 3,
                "meta_upgrade_costs_lv2_to_lv6": [1, 2, 3, 4, 5],
                "promotion_unlock_level": 6,
                "promotion_cost": 6,
                "promotion_reset_cost": 2,
            }
            if plan.get("tower_meta_workflow_test_values") != expected_test_values:
                raise ValidationError("tower-meta workflow test values mismatch")
            evidence = read_json(repo / fixed_inputs["tower_meta_storage_deferral_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "GDD-TOWER-META-STORAGE-DEFERRAL-01"
                or evidence.get("evidence_kind") != "user_confirmed_tower_meta_storage_deferral"
                or evidence.get("current_repository") != "InMemoryProfileRepository"
                or evidence.get("future_storage_task_id") != "UNIFIED-PLAYER-PROFILE-STORAGE-01"
                or evidence.get("disk_storage_activated") is not False
                or evidence.get("cross_process_recovery_accepted") is not False
                or evidence.get("workflow_test_values") != expected_test_values
            ):
                raise ValidationError("tower-meta storage-deferral evidence mismatch")
            review_path = repo / str(evidence.get("review_path", ""))
            if not review_path.is_file() or digest(review_path) != evidence.get("review_sha256"):
                raise ValidationError("tower-meta storage-deferral review evidence hash mismatch")
        elif tower_choice_tooltip_release:
            if manifest.get("parent_release_id") != R35:
                raise ValidationError("tower-choice tooltip release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R35}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("tower-choice tooltip module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"GD-TOWER-META-001"}:
                raise ValidationError("tower-choice tooltip must change exactly GD-TOWER-META-001")
            tower_meta = index["GD-TOWER-META-001"]
            parent_tower_meta = parent_index["GD-TOWER-META-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                parent_tower_meta.get("revision") != 2
                or tower_meta.get("revision") != 3
                or any(tower_meta.get(field) != parent_tower_meta.get(field) for field in inherited_fields)
                or any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed)
            ):
                raise ValidationError("tower-choice tooltip module inheritance mismatch")
            if plan.get("changed_modules") != ["GD-TOWER-META-001"] or plan.get("unchanged_module_count") != 32:
                raise ValidationError("tower-choice tooltip plan module contract mismatch")
            if plan.get("tower_choice_tooltip_boundary") != {
                "mouse_hover_required": True,
                "keyboard_or_gamepad_focus_equivalent": True,
                "choice_and_effect_data_projection_required": True,
                "option_id_or_route_ui_special_cases_forbidden": True,
                "display_is_read_only": True,
                "disabled_legal_option_reason_visible": True,
                "illegal_route_option_hidden": True,
                "workflow_test_only": True,
                "formal_skill_content_activated": False,
            }:
                raise ValidationError("tower-choice tooltip boundary mismatch")
            evidence = read_json(repo / fixed_inputs["tower_choice_tooltip_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "GDD-TOWER-CHOICE-TOOLTIP-DESIGN-01"
                or evidence.get("evidence_kind") != "user_confirmed_tower_choice_tooltip_contract"
                or evidence.get("mouse_hover_required") is not True
                or evidence.get("focus_equivalent_required") is not True
                or evidence.get("data_projection_required") is not True
                or evidence.get("read_only_no_transaction_required") is not True
                or evidence.get("disabled_legal_option_reason_required") is not True
                or evidence.get("illegal_route_option_hidden_required") is not True
                or evidence.get("formal_skill_content_activated") is not False
            ):
                raise ValidationError("tower-choice tooltip evidence mismatch")
            review_path = repo / str(evidence.get("review_path", ""))
            if not review_path.is_file() or digest(review_path) != evidence.get("review_sha256"):
                raise ValidationError("tower-choice tooltip review evidence hash mismatch")
        elif hero_system_design_release:
            if manifest.get("parent_release_id") != R36:
                raise ValidationError("hero-system design release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R36}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("hero-system design module set mismatch")
            expected_changed = {"GD-HERO-001", "GD-FUTURE-001", "GD-LOBBY-001"}
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != expected_changed:
                raise ValidationError("hero-system design must change exactly three GD modules")
            hero = index["GD-HERO-001"]
            future = index["GD-FUTURE-001"]
            lobby = index["GD-LOBBY-001"]
            if (
                parent_index["GD-HERO-001"].get("revision") != 2
                or hero.get("title") != "英雄局外成长、编组与单局投影设计"
                or hero.get("revision") != 3
                or hero.get("dependencies") != ["GD-SCOPE-001", "GD-WORLD-001", "GD-ECON-001", "GD-FUTURE-001", "GD-LOBBY-001"]
                or hero.get("related") != ["GD-STATUS-001", "ENG-ARCH-001", "ENG-COMBAT-001", "ENG-ECON-001", "ENG-ROADMAP-001", "ART-HERO-001"]
                or parent_index["GD-FUTURE-001"].get("revision") != 4
                or future.get("revision") != 5
                or future.get("dependencies") != ["GD-SCOPE-001"]
                or future.get("related") != ["ENG-ROADMAP-001", "ENG-ARCH-001", "GD-TOWER-META-001", "GD-HERO-001"]
                or parent_index["GD-LOBBY-001"].get("revision") != 3
                or lobby.get("revision") != 4
                or lobby.get("dependencies") != ["GD-SCOPE-001"]
                or lobby.get("related") != ["GD-FUTURE-001", "GD-TOWER-META-001", "GD-HERO-001", "ENG-ROADMAP-001", "ENG-ARCH-001"]
                or any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed)
            ):
                raise ValidationError("hero-system design module inheritance mismatch")
            if set(plan.get("changed_modules", [])) != expected_changed or plan.get("unchanged_module_count") != 30:
                raise ValidationError("hero-system design plan module contract mismatch")
            if plan.get("lobby_navigation_boundary") != {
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
            }:
                raise ValidationError("hero-system lobby boundary mismatch")
            if plan.get("hero_system_design_boundary") != {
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
            }:
                raise ValidationError("hero-system design boundary mismatch")
            evidence = read_json(repo / fixed_inputs["hero_system_design_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "GDD-HERO-SYSTEM-DESIGN-01"
                or evidence.get("evidence_kind") != "user_confirmed_hero_system_design_trace"
                or evidence.get("source_hashes") != {
                    "pasted_text_sha256": "4639497d6d971602f8035114832b3b298c2932199b4390645f2994fb217c04e8",
                    "ui_structure_reference_sha256": "2b49461eb43a591d81f05c3cb703b9707d47a9ddcba7d27c096e39f95686c6e4",
                }
                or evidence.get("source_line_count") != 2396
                or evidence.get("source_section_count") != 93
                or evidence.get("image_role") != "information_architecture_reference_only"
                or evidence.get("legacy_draw_shuffle_discard_rotation_superseded") is not True
                or evidence.get("formal_second_hero_activated") is not False
                or evidence.get("multi_hero_runtime_activated") is not False
                or evidence.get("godot_implementation_activated") is not False
                or evidence.get("development_research_assessment_required_before_implementation") is not True
            ):
                raise ValidationError("hero-system design evidence mismatch")
            review_path = repo / str(evidence.get("review_path", ""))
            if not review_path.is_file() or digest(review_path) != evidence.get("review_sha256"):
                raise ValidationError("hero-system design review evidence hash mismatch")
        elif window_role_research_routing_release:
            if manifest.get("parent_release_id") != R37:
                raise ValidationError("window-role routing release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R37}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("window-role routing module set mismatch")
            expected_changed = {"GOV-WINDOWS-001", "GOV-DESIGN-REVIEW-001"}
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != expected_changed:
                raise ValidationError("window-role routing must change exactly two GOV modules")
            windows = index["GOV-WINDOWS-001"]
            design = index["GOV-DESIGN-REVIEW-001"]
            if (
                parent_index["GOV-WINDOWS-001"].get("revision") != 3
                or windows.get("revision") != 4
                or windows.get("dependencies") != ["GOV-SOURCE-ROUTING-001"]
                or windows.get("related") != ["GOV-TASK-LIFECYCLE-001", "GOV-DESIGN-REVIEW-001"]
                or parent_index["GOV-DESIGN-REVIEW-001"].get("revision") != 2
                or design.get("revision") != 3
                or design.get("dependencies") != ["GOV-WINDOWS-001"]
                or design.get("related") != ["GD-MARKET-CONTEXT-001"]
                or any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed)
            ):
                raise ValidationError("window-role routing module inheritance mismatch")
            if set(plan.get("changed_modules", [])) != expected_changed or plan.get("unchanged_module_count") != 31:
                raise ValidationError("window-role routing plan module contract mismatch")
            expected_boundary = {
                "role_matrix_complete": True,
                "self_dispatch_for_owned_task_forbidden": True,
                "community_research_routine_prerequisite": False,
                "missing_document_equals_missing_design_decision": False,
                "user_choice_required_before_gpt_exploration": True,
                "delivery_task_window_direction_match_required": True,
                "new_warning_gate_added": False,
                "lifecycle_algorithm_changed": False,
                "research_trigger_or_budget_changed": False,
            }
            if plan.get("window_role_research_routing_boundary") != expected_boundary:
                raise ValidationError("window-role research routing boundary mismatch")
            evidence = read_json(repo / fixed_inputs["window_role_research_routing_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "GOV-WINDOW-ROLE-RESEARCH-ROUTING-01"
                or evidence.get("evidence_kind") != "window_role_research_and_design_gap_routing_review"
                or {key: evidence.get(key) for key in expected_boundary} != expected_boundary
            ):
                raise ValidationError("window-role research routing evidence mismatch")
            review_path = repo / str(evidence.get("review_path", ""))
            if not review_path.is_file() or digest(review_path) != evidence.get("review_sha256"):
                raise ValidationError("window-role routing review evidence hash mismatch")
            windows_text = (doc_root / windows["path"]).read_text(encoding="utf-8")
            design_text = (doc_root / design["path"]).read_text(encoding="utf-8")
            for fragment in (
                "不向同一 `threadId`（任务线程编号）发送跨线程自我派单",
                "本模块不新增研究触发条件、来源预算、停止条件、证据门禁或预警状态",
                "社区案例只能补充风险，不能作为本项目硬排期数据",
            ):
                if fragment not in windows_text:
                    raise ValidationError("window-role module semantic routing missing")
            for fragment in (
                "不把“缺文档”一律升级为新设计",
                "只有用户选择 GPT 时",
                "本模块不复制或扩张",
            ):
                if fragment not in design_text:
                    raise ValidationError("design-gap module semantic routing missing")
        elif validation_harness_preflight_release:
            if manifest.get("parent_release_id") != R38:
                raise ValidationError("validation-harness preflight release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R38}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("validation-harness preflight module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError("validation-harness preflight must change exactly ENG-RUN-VALIDATION-001")
            module = index["ENG-RUN-VALIDATION-001"]
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            if (
                parent_module.get("revision") != 3
                or module.get("revision") != 4
                or module.get("dependencies") != ["GD-RUN-FLOW-001", "GD-RESULTS-001", "ENG-ARCH-001"]
                or module.get("related") != ["GD-FEEDBACK-001"]
                or any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "ENG-RUN-VALIDATION-001")
            ):
                raise ValidationError("validation-harness preflight module inheritance mismatch")
            if set(plan.get("changed_modules", [])) != {"ENG-RUN-VALIDATION-001"} or plan.get("unchanged_module_count") != 32:
                raise ValidationError("validation-harness preflight plan module contract mismatch")
            expected_boundary = {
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
            if plan.get("validation_harness_preflight_boundary") != expected_boundary:
                raise ValidationError("validation-harness preflight boundary mismatch")
            evidence = read_json(repo / fixed_inputs["validation_harness_preflight_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "GOV-VALIDATION-HARNESS-FAILURE-PREVENTION-01"
                or evidence.get("evidence_kind") != "validation_harness_failure_prevention_review"
                or {key: evidence.get(key) for key in expected_boundary} != expected_boundary
            ):
                raise ValidationError("validation-harness preflight evidence mismatch")
            review_path = repo / str(evidence.get("review_path", ""))
            if not review_path.is_file() or digest(review_path) != evidence.get("review_sha256"):
                raise ValidationError("validation-harness preflight review evidence hash mismatch")
            module_text = (doc_root / module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "Production Contract（生产合同）与 Validation Contract（验证合同）",
                "Environment Readiness Preflight（环境就绪预检）",
                "Validation Harness Preflight（验证器预检）",
                "禁止维护第二个固定总数常量",
                "几何可见与处于视口内不能单独证明未遮挡或可点击",
                "`production_defect`（生产缺陷）、`harness_defect`（验证器缺陷）、`environment_defect`（环境缺陷）、`contract_gap`（合同缺口）或 `unclassified`（未分类）",
                "product hash + harness hash + environment fingerprint",
                "受跟踪候选字节不变、没有闭包外未跟踪 sidecar",
                "产品开发轮、验证器修复轮、环境恢复轮与机械生命周期轮",
                "合同结构测试只能证明本节字段",
            ):
                if fragment not in module_text:
                    raise ValidationError("validation-harness preflight module semantic contract missing")
        elif task_usage_budget_pause_release:
            if manifest.get("parent_release_id") != R39:
                raise ValidationError("task-usage budget pause release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R39}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("task-usage budget pause module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"GOV-CLOSEOUT-001"}:
                raise ValidationError("task-usage budget pause must change exactly GOV-CLOSEOUT-001")
            module = index["GOV-CLOSEOUT-001"]
            parent_module = parent_index["GOV-CLOSEOUT-001"]
            if (
                parent_module.get("revision") != 3
                or module.get("revision") != 4
                or module.get("dependencies") != ["GOV-TASK-LIFECYCLE-001"]
                or module.get("related") != ["ENG-RUN-VALIDATION-001"]
                or any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "GOV-CLOSEOUT-001")
            ):
                raise ValidationError("task-usage budget pause module inheritance mismatch")
            if set(plan.get("changed_modules", [])) != {"GOV-CLOSEOUT-001"} or plan.get("unchanged_module_count") != 32:
                raise ValidationError("task-usage budget pause plan module contract mismatch")
            expected_boundary = {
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
            if plan.get("task_usage_budget_pause_boundary") != expected_boundary:
                raise ValidationError("task-usage budget pause boundary mismatch")
            evidence = read_json(repo / fixed_inputs["task_usage_budget_pause_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "GOV-TASK-USAGE-BUDGET-PAUSE-01"
                or evidence.get("evidence_kind") != "task_usage_budget_pause_review"
                or {key: evidence.get(key) for key in expected_boundary} != expected_boundary
            ):
                raise ValidationError("task-usage budget pause evidence mismatch")
            review_path = repo / str(evidence.get("review_path", ""))
            if not review_path.is_file() or digest(review_path) != evidence.get("review_sha256"):
                raise ValidationError("task-usage budget pause review evidence hash mismatch")
            module_text = (doc_root / module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "账户周期增量可能包含同期其他任务，只能作为保守上界",
                "`account_delta_visible`（账户周期增量可见",
                "不可用时不得声称“未达到 10%”",
                "准备对同一验证 tuple（组合）执行第二次昂贵完整矩阵",
                "继续授权不重置已用增量或已发生的计划偏离",
                "该预授权不包含第二笔快进合入",
                "策划仍须单独复核该提交并明确批准 `--ff-only`",
            ):
                if fragment not in module_text:
                    raise ValidationError("task-usage budget pause module semantic contract missing")
        elif hero_skill_manual_window_release:
            if manifest.get("parent_release_id") != R40:
                raise ValidationError("hero-skill manual-window release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R40}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("hero-skill manual-window module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"GD-HERO-001"}:
                raise ValidationError("hero-skill manual-window release must change exactly GD-HERO-001")
            module = index["GD-HERO-001"]
            parent_module = parent_index["GD-HERO-001"]
            if (
                parent_module.get("revision") != 3
                or module.get("revision") != 4
                or module.get("dependencies") != ["GD-SCOPE-001", "GD-WORLD-001", "GD-ECON-001", "GD-FUTURE-001", "GD-LOBBY-001"]
                or module.get("related") != ["GD-STATUS-001", "ENG-ARCH-001", "ENG-COMBAT-001", "ENG-ECON-001", "ENG-ROADMAP-001", "ART-HERO-001"]
                or any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "GD-HERO-001")
            ):
                raise ValidationError("hero-skill manual-window module inheritance mismatch")
            if set(plan.get("changed_modules", [])) != {"GD-HERO-001"} or plan.get("unchanged_module_count") != 32:
                raise ValidationError("hero-skill manual-window plan module contract mismatch")
            expected_boundary = {
                "target_required_no_target_state": "AUTO_READY_NO_TARGET",
                "valid_target_starts_full_manual_window": True,
                "workflow_test_manual_window_seconds": 5.0,
                "workflow_test_manual_window_is_formal_balance": False,
                "auto_cast_after_window_if_no_manual_input": True,
                "target_loss_cancels_current_countdown": True,
                "new_valid_target_restarts_full_window": True,
                "manual_targeting_pauses_countdown": True,
                "manual_cancel_restores_remaining_time": True,
                "formal_skill_values_changed": False,
                "multi_hero_runtime_activated": False,
            }
            if plan.get("hero_skill_manual_window_boundary") != expected_boundary:
                raise ValidationError("hero-skill manual-window boundary mismatch")
            evidence = read_json(repo / fixed_inputs["hero_skill_manual_window_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "GDD-HERO-SKILL-MANUAL-WINDOW-SYNC-01"
                or evidence.get("evidence_kind") != "user_accepted_hero_skill_manual_window_sync"
                or {key: evidence.get(key) for key in expected_boundary} != expected_boundary
            ):
                raise ValidationError("hero-skill manual-window evidence mismatch")
            for path_key, hash_key, label in (
                ("review_path", "review_sha256", "review"),
                ("user_acceptance_path", "user_acceptance_sha256", "user acceptance"),
            ):
                evidence_path = repo / str(evidence.get(path_key, ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(hash_key):
                    raise ValidationError(f"hero-skill manual-window {label} evidence hash mismatch")
            module_text = (doc_root / module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "第一个合法目标出现后进入 `AUTO_CAST_WAIT`",
                "重新获得完整窗口",
                "当前四类 `workflow_test`（流程测试）技能统一使用5秒 `test_value`（测试值）",
                "不构成正式平衡值",
            ):
                if fragment not in module_text:
                    raise ValidationError("hero-skill manual-window semantic contract missing")
            if "第一个合法目标出现后立即自动释放" in module_text:
                raise ValidationError("retired immediate auto-cast contract restored")
        elif return_exit_first_version_release:
            if manifest.get("parent_release_id") != R41:
                raise ValidationError("return-exit first-version release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R41}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit first-version module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            expected_changed = {"GD-LOBBY-001", "GD-RUN-FLOW-001"}
            if changed != expected_changed:
                raise ValidationError("return-exit first-version release must change exactly GD-LOBBY-001 and GD-RUN-FLOW-001")
            lobby = index["GD-LOBBY-001"]
            parent_lobby = parent_index["GD-LOBBY-001"]
            run_flow = index["GD-RUN-FLOW-001"]
            parent_run_flow = parent_index["GD-RUN-FLOW-001"]
            if (
                parent_lobby.get("revision") != 4
                or lobby.get("revision") != 5
                or lobby.get("dependencies") != ["GD-SCOPE-001"]
                or lobby.get("related") != ["GD-FUTURE-001", "GD-TOWER-META-001", "GD-HERO-001", "ENG-ROADMAP-001", "ENG-ARCH-001"]
                or parent_run_flow.get("revision") != 2
                or run_flow.get("revision") != 3
                or run_flow.get("dependencies") != ["GD-SCOPE-001", "GD-MAP-001"]
                or run_flow.get("related") != ["GD-RESULTS-001", "ENG-RUN-VALIDATION-001"]
                or any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in expected_changed)
            ):
                raise ValidationError("return-exit first-version module inheritance mismatch")
            if set(plan.get("changed_modules", [])) != expected_changed or plan.get("unchanged_module_count") != 31:
                raise ValidationError("return-exit first-version plan module contract mismatch")
            expected_boundary = {
                "battle_return_location": "pause_menu",
                "battle_return_requires_confirmation": True,
                "battle_return_warning": "current_run_not_preserved",
                "cancel_has_no_side_effects": True,
                "confirmed_return_cleans_run_scope": True,
                "confirmed_return_target": "lobby",
                "in_process_profile_memory_preserved": True,
                "disk_save_activated": False,
                "lobby_exit_requires_confirmation": True,
                "lobby_exit_warns_memory_loss": True,
                "battle_direct_exit_available": False,
                "reward_next_level_or_auto_save_activated": False,
                "settings_activated": False,
            }
            if plan.get("return_exit_first_version_boundary") != expected_boundary:
                raise ValidationError("return-exit first-version boundary mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_first_version_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "GDD-RETURN-EXIT-FIRST-VERSION-DESIGN-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_first_version_design"
                or {key: evidence.get(key) for key in expected_boundary} != expected_boundary
            ):
                raise ValidationError("return-exit first-version evidence mismatch")
            review_path = repo / str(evidence.get("review_path", ""))
            if not review_path.is_file() or digest(review_path) != evidence.get("review_sha256"):
                raise ValidationError("return-exit first-version review evidence hash mismatch")
            lobby_text = (doc_root / lobby["path"]).read_text(encoding="utf-8")
            run_flow_text = (doc_root / run_flow["path"]).read_text(encoding="utf-8")
            for fragment in (
                "【退出游戏】只在大厅提供",
                "退出程序后不会保留",
                "不得在退出前偷偷写入文件",
                "不等于 Save（存档）或跨进程恢复",
            ):
                if fragment not in lobby_text:
                    raise ValidationError("return-exit lobby semantic contract missing")
            for fragment in (
                "暂停菜单提供 Return（返回大厅）但不提供 Exit（退出游戏）",
                "本局进度不会保留",
                "清理波次、敌人、塔、英雄、投射物、计时器、冷却",
                "不发放奖励、不进入下一关、不自动保存",
            ):
                if fragment not in run_flow_text:
                    raise ValidationError("return-exit run-flow semantic contract missing")
            for retired in (
                "当前不制作 Return（返回）按钮",
                "暂停菜单当前也不提供 Exit（退出）",
            ):
                if retired in run_flow_text:
                    raise ValidationError("retired return-exit deferral contract restored")
        elif return_exit_result_return_release:
            if manifest.get("parent_release_id") != R42:
                raise ValidationError("result-page return release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R42}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("result-page return module set mismatch")
            expected_changed = {"GD-LOBBY-001", "GD-RUN-FLOW-001", "ENG-RUN-VALIDATION-001"}
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != expected_changed:
                raise ValidationError("result-page return release changed-module mismatch")
            lobby = index["GD-LOBBY-001"]
            run_flow = index["GD-RUN-FLOW-001"]
            validation = index["ENG-RUN-VALIDATION-001"]
            if (
                parent_index["GD-LOBBY-001"].get("revision") != 5
                or lobby.get("revision") != 6
                or parent_index["GD-RUN-FLOW-001"].get("revision") != 3
                or run_flow.get("revision") != 4
                or parent_index["ENG-RUN-VALIDATION-001"].get("revision") != 4
                or validation.get("revision") != 5
                or any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in expected_changed)
            ):
                raise ValidationError("result-page return module inheritance mismatch")
            if set(plan.get("changed_modules", [])) != expected_changed or plan.get("unchanged_module_count") != 30:
                raise ValidationError("result-page return plan module contract mismatch")
            expected_boundary = {
                "battle_return_location": "pause_menu",
                "battle_return_requires_confirmation": True,
                "battle_return_warning": "current_run_not_preserved",
                "result_return_locations": ["victory", "defeat"],
                "result_return_requires_confirmation": False,
                "result_return_reuses_run_cleanup": True,
                "cancel_has_no_side_effects": True,
                "confirmed_return_cleans_run_scope": True,
                "confirmed_return_target": "lobby",
                "in_process_profile_memory_preserved": True,
                "disk_save_activated": False,
                "lobby_exit_requires_confirmation": True,
                "lobby_exit_warns_memory_loss": True,
                "battle_direct_exit_available": False,
                "reward_next_level_or_auto_save_activated": False,
                "settings_activated": False,
            }
            if plan.get("return_exit_first_version_boundary") != expected_boundary:
                raise ValidationError("result-page return boundary mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_first_version_evidence"]["path"])
            if (
                evidence.get("schema_version") != 2
                or evidence.get("task_id") != "CH01-RETURN-EXIT-FIRST-VERSION-CANDIDATE-REBUILD-01"
                or evidence.get("evidence_kind") != "user_confirmed_return_exit_result_page_return"
                or {key: evidence.get(key) for key in expected_boundary} != expected_boundary
            ):
                raise ValidationError("result-page return evidence mismatch")
            texts = {
                "lobby": (doc_root / lobby["path"]).read_text(encoding="utf-8"),
                "run_flow": (doc_root / run_flow["path"]).read_text(encoding="utf-8"),
                "validation": (doc_root / validation["path"]).read_text(encoding="utf-8"),
            }
            for fragment in (
                "Victory（胜利）与 Defeat（失败）结算页各提供【返回大厅】",
                "不显示第二次确认",
            ):
                if fragment not in texts["lobby"]:
                    raise ValidationError("result-page return lobby semantic contract missing")
            for fragment in (
                "结算页各提供【返回大厅】",
                "暂停菜单【返回大厅】的二次确认",
                "不发放奖励、不进入下一关、不自动保存",
            ):
                if fragment not in texts["run_flow"]:
                    raise ValidationError("result-page return run-flow semantic contract missing")
            for fragment in (
                "结算页 Return（返回大厅）为无二次确认的直接动作",
                "结算页返回大厅无需二次确认但必须复用同一清理入口",
            ):
                if fragment not in texts["validation"]:
                    raise ValidationError("result-page return validation semantic contract missing")
        elif status_meta_draft_release:
            if manifest.get("parent_release_id") != R43:
                raise ValidationError("status meta/draft release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R43}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            expected_changed = {
                "GD-ROGUE-STATUS-001", "GD-FUTURE-001", "GD-STATUS-001",
                "GD-RUN-FLOW-001", "ENG-ARCH-001", "ENG-STATUS-001", "ENG-ROADMAP-001",
            }
            if set(index) != set(parent_index) | {"GD-ROGUE-STATUS-001"}:
                raise ValidationError("status meta/draft module set mismatch")
            changed = {
                module_id for module_id in parent_index
                if index[module_id] != parent_index[module_id]
            } | {"GD-ROGUE-STATUS-001"}
            if changed != expected_changed:
                raise ValidationError("status meta/draft changed-module mismatch")
            expected_revisions = {
                "GD-ROGUE-STATUS-001": 1,
                "GD-FUTURE-001": 6,
                "GD-STATUS-001": 3,
                "GD-RUN-FLOW-001": 5,
                "ENG-ARCH-001": 5,
                "ENG-STATUS-001": 3,
                "ENG-ROADMAP-001": 4,
            }
            if any(index[module_id].get("revision") != revision for module_id, revision in expected_revisions.items()):
                raise ValidationError("status meta/draft revision mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in parent_index if module_id not in expected_changed):
                raise ValidationError("status meta/draft unrelated module changed")
            if set(plan.get("changed_modules", [])) != expected_changed or plan.get("unchanged_module_count") != 27:
                raise ValidationError("status meta/draft plan module contract mismatch")
            expected_boundary = {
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
            if plan.get("status_meta_draft_design_boundary") != expected_boundary:
                raise ValidationError("status meta/draft boundary mismatch")
            evidence = read_json(repo / fixed_inputs["status_meta_draft_design_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "GDD-STATUS-META-DRAFT-SYSTEM-DESIGN-01"
                or evidence.get("evidence_kind") != "user_confirmed_status_meta_draft_design"
                or {key: evidence.get(key) for key in expected_boundary} != expected_boundary
                or not all(evidence.get(key) is True for key in (
                    "user_confirmed_overflow_rule",
                    "user_confirmed_single_profile_root",
                    "user_confirmed_typed_system_configs",
                    "user_confirmed_reproducibility_fingerprint",
                    "user_confirmed_first_version_rank_one_to_three",
                    "user_confirmed_three_default_base_statuses",
                ))
            ):
                raise ValidationError("status meta/draft evidence mismatch")
            review_path = repo / str(evidence.get("review_path", ""))
            if not review_path.is_file() or digest(review_path) != evidence.get("review_sha256"):
                raise ValidationError("status meta/draft review evidence hash mismatch")
            texts = {
                module_id: (doc_root / index[module_id]["path"]).read_text(encoding="utf-8")
                for module_id in expected_changed
            }
            required_fragments = {
                "GD-ROGUE-STATUS-001": (
                    "扣除一个阈值；超过阈值的毅力保留",
                    "测试阶段：三者在测试档案中预先激活",
                    "第一版每个状态固定 Rank 1～3",
                    "少于3个合法基础状态必须阻止进入关卡",
                    "重选按钮才可用",
                ),
                "GD-FUTURE-001": ("选择后归零", "不再使用“选择后归零”"),
                "GD-STATUS-001": ("统一公共合同不等于万能配置表",),
                "GD-RUN-FLOW-001": ("`STATE_DRAFT`（状态选择阶段）",),
                "ENG-ARCH-001": ("同一档案中拥有独立、版本化的数据区",),
                "ENG-STATUS-001": ("重选仅在排除当前三张后仍有三个不同合法候选",),
                "ENG-ROADMAP-001": ("D1｜三个持续型测试状态",),
            }
            for module_id, fragments in required_fragments.items():
                if any(fragment not in texts[module_id] for fragment in fragments):
                    raise ValidationError(f"status meta/draft semantic contract missing: {module_id}")
        elif high_impact_uncertainty_review_release:
            if manifest.get("parent_release_id") != R44:
                raise ValidationError("high-impact uncertainty review release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R44}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("high-impact uncertainty review module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"GOV-CLOSEOUT-001"}:
                raise ValidationError("high-impact uncertainty review must change exactly GOV-CLOSEOUT-001")
            current_module = index["GOV-CLOSEOUT-001"]
            parent_module = parent_index["GOV-CLOSEOUT-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                parent_module.get("revision") != 4
                or current_module.get("revision") != 5
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
                or any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed)
            ):
                raise ValidationError("high-impact uncertainty review module inheritance mismatch")
            if plan.get("changed_modules") != ["GOV-CLOSEOUT-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("high-impact uncertainty review plan module contract mismatch")
            expected_boundary = {
                "triggered_formal_outcomes": [
                    "product_design_or_implementation",
                    "validation_method_or_oracle",
                    "failure_classification",
                    "task_state",
                    "commit_or_merge_decision",
                    "user_acceptance",
                    "formal_conclusion",
                ],
                "review_parties": [
                    "planning_window",
                    "relevant_professional_execution_window",
                    "management_window",
                ],
                "required_output_fields": [
                    "proposition",
                    "known_evidence",
                    "missing_evidence",
                    "misjudgment_impact",
                    "options",
                    "party_conclusions_and_counterevidence",
                    "owner",
                    "user_decision_required",
                ],
                "unresolved_round_limit": 2,
                "unresolved_routes_to_user_by_management": True,
                "review_incomplete_freezes": [
                    "product_change",
                    "validation_oracle_change",
                    "failure_classification_change",
                    "task_state_change",
                    "commit",
                    "merge",
                    "derived_task",
                ],
                "review_resets_failures_usage_or_evidence": False,
                "mechanical_facts_require_direct_verification": True,
                "isolated_hypothesis_may_change_formal_conclusion": False,
                "majority_vote_allowed": False,
                "task_rename_bypass_allowed": False,
                "new_lifecycle_state_added": False,
                "new_failure_classification_added": False,
                "new_standing_window_added": False,
                "context_guard_implemented": False,
            }
            if plan.get("high_impact_uncertainty_review_boundary") != expected_boundary:
                raise ValidationError("high-impact uncertainty review boundary mismatch")
            evidence = read_json(repo / fixed_inputs["high_impact_uncertainty_review_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "GOV-HIGH-IMPACT-UNCERTAINTY-THREE-WAY-REVIEW-01"
                or evidence.get("evidence_kind") != "high_impact_uncertainty_three_way_review_governance"
                or {key: evidence.get(key) for key in expected_boundary} != expected_boundary
            ):
                raise ValidationError("high-impact uncertainty review evidence mismatch")
            review_path = repo / str(evidence.get("review_path", ""))
            if not review_path.is_file() or digest(review_path) != evidence.get("review_sha256"):
                raise ValidationError("high-impact uncertainty review evidence hash mismatch")
            module_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            agents_text = (repo / "AGENTS.md").read_text(encoding="utf-8")
            execution_text = (repo / "项目通用资料/项目记忆/系统化开发执行口径.md").read_text(encoding="utf-8")
            for fragment in (
                "未验证事实若将改变产品设计或实现",
                "两轮会审仍有实质分歧时停止",
                "会审完成前不得修改产品",
                "可直接机械复核的事实必须直接核验",
            ):
                if fragment not in module_text:
                    raise ValidationError("high-impact uncertainty review module semantic contract missing")
            if (
                "pause and resolve the current `GOV-CLOSEOUT-001` three-way review route" not in agents_text
                or "高影响不确定事实会审路由" not in execution_text
                or "机械事实必须直接核验" not in execution_text
            ):
                raise ValidationError("high-impact uncertainty review route missing")
        elif validation_execution_contract_release:
            if manifest.get("parent_release_id") != R45:
                raise ValidationError("validation execution contract release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R45}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("validation execution contract module set mismatch")
            expected_changed = {"GOV-CLOSEOUT-001", "ENG-RUN-VALIDATION-001"}
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != expected_changed:
                raise ValidationError("validation execution contract must change exactly two modules")
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            for module_id in expected_changed:
                current_module = index[module_id]
                parent_module = parent_index[module_id]
                if (
                    parent_module.get("revision") != 5
                    or current_module.get("revision") != 6
                    or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
                ):
                    raise ValidationError("validation execution contract module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed):
                raise ValidationError("validation execution contract unchanged module drift")
            if (
                plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001", "GOV-CLOSEOUT-001"]
                or plan.get("unchanged_module_count") != 32
            ):
                raise ValidationError("validation execution contract plan module mismatch")
            expected_contract = {
                "non_convergence": {
                    "acceptance_target_attempt_limit": 2,
                    "new_evidence_exception_allowed": False,
                    "new_task_or_run_id_resets_count": False,
                    "harness_rename_resets_count": False,
                },
                "stages": ["development_feedback", "harness_qualification", "formal_matrix"],
                "development_feedback_requires_predispatch_budget": True,
                "development_feedback_bypasses_stop_gate": False,
                "authorization_identity_fields": [
                    "task_id", "acceptance_target_id", "authorization_revision", "stage",
                ],
                "run_id_is_authority": False,
                "controlled_entry_guarantee": "at_most_once",
                "global_exactly_once_claimed": False,
                "formal_matrix_automatic_retries": 0,
                "single_authoritative_pre_spec": True,
                "effective_spec_source": "deterministic_real_stage_results",
                "future_hash_prefill_allowed": False,
                "parallel_manual_spec_allowed": False,
                "evidence_layers": [
                    "environment_readiness", "harness_qualification", "product_validation",
                ],
                "invalidation_policy": "explicit_dependencies_fail_closed",
                "unknown_missing_or_unclear_impact_invalidates": True,
                "python_change_always_requires_cold_import": False,
                "task_record_or_notice_change_triggers_godot": False,
                "receipt_dimensions": ["preparation", "execution", "product_judgment", "acceptance"],
                "receipt_dimensions_role": "telemetry_only",
                "top_level_failure_categories": [
                    "production_defect", "harness_defect", "environment_defect",
                    "contract_gap", "unclassified",
                ],
                "case_not_run_continue_requirements": [
                    "infrastructure_healthy", "cases_independent", "predispatch_approved",
                ],
                "global_stop_markers": [
                    "Parse Error", "SCRIPT ERROR", "freed-object", "ObjectDB leak",
                    "shared_fixture_invalid", "environment_invalid", "top_level_failure",
                ],
                "qualification_entry": "tools/godot_validation/qualify_harness.py",
                "exit_zero_alone_passes": False,
                "check_only_role": "auxiliary_signal_only",
                "minimum_project_load_required_for_global_classes": True,
                "consumer_migration_expands_product_scope": False,
                "tool_pass_promotes_product_outcomes": False,
                "retained_evidence": ["raw_logs", "task_returns", "patches"],
                "retire_conditions": ["zero_callers", "replacement_reachable", "recoverable"],
                "godot_runs_in_governance_task": 0,
            }
            if plan.get("validation_execution_contract") != expected_contract:
                raise ValidationError("validation execution contract boundary mismatch")
            evidence = read_json(repo / fixed_inputs["validation_execution_contract_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "GOV-VALIDATION-EXECUTION-CONTRACT-CONSOLIDATION-01"
                or evidence.get("evidence_kind") != "validation_execution_contract_consolidation"
                or {key: evidence.get(key) for key in expected_contract} != expected_contract
            ):
                raise ValidationError("validation execution contract evidence mismatch")
            review_path = repo / str(evidence.get("review_path", ""))
            if not review_path.is_file() or digest(review_path) != evidence.get("review_sha256"):
                raise ValidationError("validation execution contract evidence hash mismatch")
            closeout_text = (doc_root / index["GOV-CLOSEOUT-001"]["path"]).read_text(encoding="utf-8")
            validation_text = (doc_root / index["ENG-RUN-VALIDATION-001"]["path"]).read_text(encoding="utf-8")
            agents_text = (repo / "AGENTS.md").read_text(encoding="utf-8")
            for fragment in (
                "是否出现新增证据不构成继续实施的例外",
                "`run_id` 只可作显示或日志标签",
                "四个维度只作 telemetry",
                "原始日志、历史回传和补丁长期保留",
            ):
                if fragment not in closeout_text:
                    raise ValidationError("validation execution closeout semantic contract missing")
            for fragment in (
                "只能有一份权威 pre-spec",
                "未知依赖、字段缺失或影响不明时保守判定相应证据失效",
                "tools/godot_validation/qualify_harness.py",
                "`NOT_RUN`（未运行）",
                "consumer migration（消费者迁移）",
            ):
                if fragment not in validation_text:
                    raise ValidationError("validation execution runtime semantic contract missing")
            if (
                "task_id + acceptance_target_id + authorization_revision + stage" not in agents_text
                or "不得以新 `run_id`（运行编号）重跑" not in agents_text
                or "未知影响必须保守判定证据失效" not in agents_text
            ):
                raise ValidationError("validation execution startup route missing")
        elif rogue_status_d3_transactional_route_release:
            if manifest.get("parent_release_id") != R46:
                raise ValidationError("rogue-status D3 transactional route release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R46}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("rogue-status D3 transactional route module set mismatch")
            expected_changed = {"GD-ROGUE-STATUS-001", "ENG-STATUS-001", "ENG-ARCH-001"}
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != expected_changed:
                raise ValidationError("rogue-status D3 transactional route must change exactly three modules")
            expected_revisions = {
                "GD-ROGUE-STATUS-001": (1, 2),
                "ENG-STATUS-001": (3, 4),
                "ENG-ARCH-001": (5, 6),
            }
            inherited_fields = ("module_id", "title", "domain")
            for module_id, (parent_revision, revision) in expected_revisions.items():
                current_module = index[module_id]
                parent_module = parent_index[module_id]
                if (
                    parent_module.get("revision") != parent_revision
                    or current_module.get("revision") != revision
                    or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
                ):
                    raise ValidationError("rogue-status D3 transactional route module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed):
                raise ValidationError("rogue-status D3 transactional route unchanged module drift")
            if (
                plan.get("changed_modules")
                != ["GD-ROGUE-STATUS-001", "ENG-STATUS-001", "ENG-ARCH-001"]
                or plan.get("unchanged_module_count") != 31
            ):
                raise ValidationError("rogue-status D3 transactional route plan module mismatch")
            expected_route = {
                "scope": {
                    "batch": "D3",
                    "status_type": "TIMED",
                    "target_categories": ["tower", "hero", "enemy"],
                    "player_ui_or_presentation_activated": False,
                    "formal_values_activated": False,
                    "later_batches_activated": False,
                },
                "repeat_rule": {
                    "tower": "refresh_full_duration_no_numeric_or_layer_stacking",
                    "hero": "refresh_full_duration_no_numeric_or_layer_stacking",
                    "enemy": "refresh_full_duration_no_numeric_or_layer_stacking",
                    "rank_changes_on_repeat": False,
                    "effect_identity_source": "stable_status_id",
                },
                "transaction_owner": "D2_draft_core",
                "resolving_phase": "DRAFT_RESOLVING",
                "reentrant_confirmation_allowed": False,
                "execution_port": {
                    "shape": "narrow_typed_synchronous",
                    "await_allowed": False,
                    "signals_allowed": False,
                    "external_callbacks_allowed": False,
                    "node_discovery_allowed": False,
                },
                "success_commit_order": [
                    "port_applies_registry_effect",
                    "D2_commits_infallible_local_state",
                    "D2_publishes_confirmation_complete",
                    "scene_resumes_combat",
                ],
                "failure_boundary": {
                    "registry_side_effects": "zero",
                    "offer_and_selection": "preserved",
                    "draft_state": "open",
                    "combat": "frozen",
                    "skip_reroll_or_retry": False,
                },
                "typed_definition_builds_profile": True,
                "global_status_registry_public_api_changed": False,
                "scene_owns_can_apply_complete_transaction": False,
                "terminal_clear_from_resolving_allowed": True,
                "forbidden_reuse": [
                    "RogueStatusSelectionApplicator",
                    "RogueStatusD3SelectionApplicator",
                    "EffectFactory",
                    "old_product_patches",
                    "old_wrappers",
                    "old_frozen_specs",
                    "archived_validation_entrypoints",
                ],
                "acceptance_continuity": {
                    "same_acceptance_target_required": True,
                    "prior_non_convergent_attempts": 2,
                    "new_task_or_run_id_resets_count": False,
                },
                "future_run_budget": {
                    "development_feedback": 0,
                    "cold_import_max_if_host_missing_or_stale": 1,
                    "harness_qualification_max": 1,
                    "formal_product_matrix_max": 1,
                    "automatic_retries": 0,
                },
                "top_level_failure_categories": [
                    "production_defect", "harness_defect", "environment_defect",
                    "contract_gap", "unclassified",
                ],
                "any_top_level_failure_stops": True,
                "implementation_authorized_by_release": False,
                "godot_runs_in_freeze_task": 0,
            }
            if plan.get("rogue_status_d3_transactional_route") != expected_route:
                raise ValidationError("rogue-status D3 transactional route boundary mismatch")
            evidence = read_json(repo / fixed_inputs["rogue_status_d3_transactional_route_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-ROGUE-STATUS-D3-TRANSACTIONAL-ROUTE-FREEZE-01"
                or evidence.get("evidence_kind") != "rogue_status_d3_transactional_route_freeze"
                or {key: evidence.get(key) for key in expected_route} != expected_route
            ):
                raise ValidationError("rogue-status D3 transactional route evidence mismatch")
            review_path = repo / str(evidence.get("review_path", ""))
            if not review_path.is_file() or digest(review_path) != evidence.get("review_sha256"):
                raise ValidationError("rogue-status D3 transactional route review evidence hash mismatch")
            texts = {
                module_id: (doc_root / index[module_id]["path"]).read_text(encoding="utf-8")
                for module_id in expected_changed
            }
            required_fragments = {
                "GD-ROGUE-STATUS-001": (
                    "统一刷新该状态的完整持续时间，不叠加数值、不增加层数",
                    "必须保留原候选和已选项、继续冻结战斗",
                ),
                "ENG-STATUS-001": (
                    "`DRAFT_RESOLVING`（选择处理中）",
                    "只调用一个窄类型化 D3 execution port（执行端口）",
                    "开发反馈默认为0；必要冷导入最多1次",
                    "禁止恢复或改写旧 `RogueStatusSelectionApplicator`",
                ),
                "ENG-ARCH-001": (
                    "场景请求D2确认 → D2进入不可重入处理中相位",
                    "不编排“预检→应用→完成”三段事务",
                ),
            }
            for module_id, fragments in required_fragments.items():
                if any(fragment not in texts[module_id] for fragment in fragments):
                    raise ValidationError(f"rogue-status D3 transactional semantic contract missing: {module_id}")
        elif rogue_status_d3_contract_hardening_release:
            if manifest.get("parent_release_id") != R47:
                raise ValidationError("rogue-status D3 contract hardening release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R47}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("rogue-status D3 contract hardening module set mismatch")
            expected_changed = {"ENG-ARCH-001", "ENG-STATUS-001"}
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != expected_changed:
                raise ValidationError("rogue-status D3 contract hardening must change exactly two ENG modules")
            expected_revisions = {
                "ENG-ARCH-001": (6, 7),
                "ENG-STATUS-001": (4, 5),
            }
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            for module_id, (parent_revision, revision) in expected_revisions.items():
                current_module = index[module_id]
                parent_module = parent_index[module_id]
                if (
                    parent_module.get("revision") != parent_revision
                    or current_module.get("revision") != revision
                    or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
                ):
                    raise ValidationError("rogue-status D3 contract hardening module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed):
                raise ValidationError("rogue-status D3 contract hardening unchanged module drift")
            if index["GD-RUN-FLOW-001"] != parent_index["GD-RUN-FLOW-001"]:
                raise ValidationError("rogue-status D3 contract hardening cannot change GD-RUN-FLOW-001")
            if (
                plan.get("changed_modules") != ["ENG-ARCH-001", "ENG-STATUS-001"]
                or plan.get("unchanged_module_count") != 32
            ):
                raise ValidationError("rogue-status D3 contract hardening plan module mismatch")
            expected_hardening = expected_rogue_status_d3_contract_hardening()
            if plan.get("rogue_status_d3_contract_hardening") != expected_hardening:
                raise ValidationError("rogue-status D3 contract hardening boundary mismatch")
            evidence = read_json(repo / fixed_inputs["rogue_status_d3_contract_hardening_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-ROGUE-STATUS-D3-CONTRACT-HARDENING-01"
                or evidence.get("evidence_kind") != "user_approved_rogue_status_d3_contract_hardening"
                or {key: evidence.get(key) for key in expected_hardening} != expected_hardening
            ):
                raise ValidationError("rogue-status D3 contract hardening evidence mismatch")
            for path_key, hash_key, label in (
                ("review_path", "review_sha256", "review"),
                ("user_approval_path", "user_approval_sha256", "user approval"),
            ):
                evidence_path = repo / str(evidence.get(path_key, ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(hash_key):
                    raise ValidationError(f"rogue-status D3 contract hardening {label} evidence hash mismatch")
            arch_text = (doc_root / index["ENG-ARCH-001"]["path"]).read_text(encoding="utf-8")
            status_text = (doc_root / index["ENG-STATUS-001"]["path"]).read_text(encoding="utf-8")
            for fragment in (
                "independent non-player validation reachable（独立非玩家验证可达）",
                "formal Ch01 player reachable（正式第一章玩家可达）留到D4",
                "类型敏感的深度精确比对",
                "D2是最近一次确认失败诊断的唯一所有者",
            ):
                if fragment not in arch_text:
                    raise ValidationError("rogue-status D3 contract hardening architecture semantic contract missing")
            for fragment in (
                "必须在D2候选开放前同步完成无副作用就绪检查",
                "禁止只比较状态编号、Rank、配置版本或效果参数子集",
                "`D2ConfirmationResult`（D2确认结果）",
                "递增到 `authorization_revision=4`（授权修订号）",
                "正式产品矩阵必须作为后续独立阶段运行",
            ):
                if fragment not in status_text:
                    raise ValidationError("rogue-status D3 contract hardening status semantic contract missing")
        elif rogue_status_d4a_mouse_player_reachability_release:
            if manifest.get("parent_release_id") != R48:
                raise ValidationError("rogue-status D4A mouse player reachability release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R48}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("rogue-status D4A mouse player reachability module set mismatch")
            expected_changed = {
                "GD-ROGUE-STATUS-001",
                "GD-RUN-FLOW-001",
                "ENG-ARCH-001",
                "ENG-STATUS-001",
                "ENG-RUN-VALIDATION-001",
            }
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != expected_changed:
                raise ValidationError("rogue-status D4A mouse player reachability must change exactly five modules")
            expected_revisions = {
                "GD-ROGUE-STATUS-001": (2, 3),
                "GD-RUN-FLOW-001": (5, 6),
                "ENG-ARCH-001": (7, 8),
                "ENG-STATUS-001": (5, 6),
                "ENG-RUN-VALIDATION-001": (6, 7),
            }
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            for module_id, (parent_revision, revision) in expected_revisions.items():
                current_module = index[module_id]
                parent_module = parent_index[module_id]
                if (
                    parent_module.get("revision") != parent_revision
                    or current_module.get("revision") != revision
                    or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
                ):
                    raise ValidationError("rogue-status D4A mouse player reachability module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed):
                raise ValidationError("rogue-status D4A mouse player reachability unchanged module drift")
            expected_changed_order = [
                "GD-ROGUE-STATUS-001",
                "GD-RUN-FLOW-001",
                "ENG-ARCH-001",
                "ENG-STATUS-001",
                "ENG-RUN-VALIDATION-001",
            ]
            if plan.get("changed_modules") != expected_changed_order or plan.get("unchanged_module_count") != 29:
                raise ValidationError("rogue-status D4A mouse player reachability plan module mismatch")
            expected_d4a = expected_rogue_status_d4a_mouse_player_reachability()
            if plan.get("rogue_status_d4a_mouse_player_reachability") != expected_d4a:
                raise ValidationError("rogue-status D4A mouse player reachability boundary mismatch")
            evidence = read_json(repo / fixed_inputs["rogue_status_d4a_mouse_player_reachability_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-ROGUE-STATUS-D4A-MOUSE-PLAYER-REACHABILITY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_rogue_status_d4a_mouse_player_reachability_contract"
                or {key: evidence.get(key) for key in expected_d4a} != expected_d4a
            ):
                raise ValidationError("rogue-status D4A mouse player reachability evidence mismatch")
            for path_key, hash_key, label in (
                ("review_path", "review_sha256", "review"),
                ("user_approval_path", "user_approval_sha256", "user approval"),
            ):
                evidence_path = repo / str(evidence.get(path_key, ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(hash_key):
                    raise ValidationError(f"rogue-status D4A mouse player reachability {label} evidence hash mismatch")
            required_fragments = {
                "GD-ROGUE-STATUS-001": (
                    "只激活Ch01战斗内的正式鼠标玩家可达合同",
                    "显示名“节点加速”",
                    "重选入口必须显示但禁用",
                    "不授权产品实现",
                ),
                "GD-RUN-FLOW-001": (
                    "只登记一个可派生的待开放请求",
                    "使用不同的冻结原因",
                    "Victory／Defeat优先于待开放和已打开选择",
                ),
                "ENG-ARCH-001": (
                    "D4PlayerDraftView",
                    "get_d4_player_draft_view(context)",
                    "reroll_disabled_reason",
                    "RogueStatusDraftModal",
                    "MOUSE_FILTER_STOP",
                    "不得复制D2候选事务",
                ),
                "ENG-STATUS-001": (
                    "总计十三个字段",
                    "get_d4_player_draft_view(context)",
                    "reroll_enabled=true",
                    "reroll_disabled_reason=reroll_exhausted",
                    "insufficient_reroll_alternatives",
                    "UI不得自行倒计时",
                ),
                "ENG-RUN-VALIDATION-001": (
                    "真实鼠标事件进入同一D2打开→选择→确认→D3端口→注册表链",
                    "reroll_enabled=false",
                    "reroll_disabled_reason=reroll_exhausted",
                    "1536×864和960×540",
                    "自动重试0",
                    "不能替代用户试玩接受",
                ),
            }
            for module_id, fragments in required_fragments.items():
                text = (doc_root / index[module_id]["path"]).read_text(encoding="utf-8")
                if any(fragment not in text for fragment in fragments):
                    raise ValidationError(f"rogue-status D4A mouse player reachability semantic contract missing: {module_id}")
        elif rogue_status_d4a_validation_chain_hardening_release:
            if manifest.get("parent_release_id") != R49:
                raise ValidationError("rogue-status D4A validation-chain hardening release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R49}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("rogue-status D4A validation-chain hardening module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError("rogue-status D4A validation-chain hardening must change exactly ENG-RUN-VALIDATION-001")
            current_module = index["ENG-RUN-VALIDATION-001"]
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                parent_module.get("revision") != 7
                or current_module.get("revision") != 8
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
            ):
                raise ValidationError("rogue-status D4A validation-chain hardening module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed):
                raise ValidationError("rogue-status D4A validation-chain hardening unchanged module drift")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("rogue-status D4A validation-chain hardening plan module mismatch")
            expected_hardening = expected_rogue_status_d4a_validation_chain_hardening()
            if plan.get("rogue_status_d4a_validation_chain_hardening") != expected_hardening:
                raise ValidationError("rogue-status D4A validation-chain hardening boundary mismatch")
            evidence = read_json(repo / fixed_inputs["rogue_status_d4a_validation_chain_hardening_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-ROGUE-STATUS-D4A-VALIDATION-CHAIN-CONTRACT-HARDENING-01"
                or evidence.get("evidence_kind") != "user_approved_rogue_status_d4a_validation_chain_hardening_contract"
                or {key: evidence.get(key) for key in expected_hardening} != expected_hardening
            ):
                raise ValidationError("rogue-status D4A validation-chain hardening evidence mismatch")
            for path_key, hash_key, label in (
                ("review_path", "review_sha256", "review"),
                ("user_approval_path", "user_approval_sha256", "user approval"),
            ):
                evidence_path = repo / str(evidence.get(path_key, ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(hash_key):
                    raise ValidationError(f"rogue-status D4A validation-chain hardening {label} evidence hash mismatch")
            expected_historical_paths = [
                "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/failure_classification.md",
                "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/recovery_revision_02/failure_classification.md",
                "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/archive_manifest.json",
                "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/replay_result.json",
                "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/restore_verification.json",
            ]
            historical_evidence = evidence.get("historical_evidence")
            if (
                not isinstance(historical_evidence, list)
                or [item.get("path") for item in historical_evidence] != expected_historical_paths
            ):
                raise ValidationError("rogue-status D4A validation-chain hardening historical evidence mismatch")
            for item in historical_evidence:
                source_path = repo / item["path"]
                if not source_path.is_file() or digest(source_path) != item.get("sha256"):
                    raise ValidationError("rogue-status D4A validation-chain hardening historical evidence hash mismatch")
            frozen_replay = expected_hardening["frozen_replay"]
            for key in ("product_candidate", "validation_harness_candidate"):
                patch_item = frozen_replay[key]
                patch_path = repo / patch_item["path"]
                if not patch_path.is_file() or digest(patch_path) != patch_item["sha256"]:
                    raise ValidationError(f"rogue-status D4A validation-chain hardening frozen patch mismatch: {key}")
            validation_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "两次未收敛事实与计数不可重置",
                "post_click_freed_button_observation",
                "cold_import_fingerprint_cannot_cover_changed_harness_without_new_import",
                "product_candidate.patch",
                "validation_harness_candidate.patch",
                "产品矩阵前的窄静态风险门禁",
                "修订1的cold import指纹及其环境证据对修订3失效",
                "不能替代产品矩阵或建立鼠标玩家可达",
                "修订3若在环境、资格、矩阵或产品判定任一层仍未收敛",
                "Godot运行次数必须为0",
            ):
                if fragment not in validation_text:
                    raise ValidationError("rogue-status D4A validation-chain hardening semantic contract missing")
        elif canonical_truth_validation_recovery_release:
            if manifest.get("parent_release_id") != R50:
                raise ValidationError("canonical truth validation recovery release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R50}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("canonical truth validation recovery module set mismatch")
            expected_changed = {"GD-RESULTS-001", "ENG-RUN-VALIDATION-001"}
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != expected_changed:
                raise ValidationError("canonical truth validation recovery must change exactly two modules")
            expected_revisions = {
                "GD-RESULTS-001": (2, 3),
                "ENG-RUN-VALIDATION-001": (8, 9),
            }
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            for module_id, (parent_revision, revision) in expected_revisions.items():
                current_module = index[module_id]
                parent_module = parent_index[module_id]
                if (
                    parent_module.get("revision") != parent_revision
                    or current_module.get("revision") != revision
                    or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
                ):
                    raise ValidationError("canonical truth validation recovery module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed):
                raise ValidationError("canonical truth validation recovery unchanged module drift")
            if index["GD-RUN-FLOW-001"] != parent_index["GD-RUN-FLOW-001"]:
                raise ValidationError("canonical truth validation recovery GD-RUN-FLOW drift")
            if plan.get("changed_modules") != ["GD-RESULTS-001", "ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 32:
                raise ValidationError("canonical truth validation recovery plan module mismatch")
            expected_recovery = expected_canonical_truth_validation_recovery()
            if plan.get("canonical_truth_validation_recovery") != expected_recovery:
                raise ValidationError("canonical truth validation recovery boundary mismatch")
            evidence = read_json(repo / fixed_inputs["canonical_truth_validation_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-CANONICAL-TRUTH-VALIDATION-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_canonical_truth_validation_recovery_contract"
                or {key: evidence.get(key) for key in expected_recovery} != expected_recovery
            ):
                raise ValidationError("canonical truth validation recovery evidence mismatch")
            for path_key, hash_key, label in (
                ("review_path", "review_sha256", "review"),
                ("user_approval_path", "user_approval_sha256", "user approval"),
            ):
                evidence_path = repo / str(evidence.get(path_key, ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(hash_key):
                    raise ValidationError(f"canonical truth validation recovery {label} evidence hash mismatch")
            expected_historical_paths = [
                "docs/reviews/validation_execution_optimization_final_mapping_01/README.md",
                "docs/validation/ch01_rogue_status_d4a_contract_hardened_rev3_implementation_01/failure_classification.md",
                "docs/validation/ch01_rogue_status_d4a_contract_hardened_rev3_implementation_01/restore_verification.json",
            ]
            historical_evidence = evidence.get("historical_evidence")
            if (
                not isinstance(historical_evidence, list)
                or [item.get("path") for item in historical_evidence] != expected_historical_paths
            ):
                raise ValidationError("canonical truth validation recovery historical evidence mismatch")
            for item in historical_evidence:
                source_path = repo / item["path"]
                if not source_path.is_file() or digest(source_path) != item.get("sha256"):
                    raise ValidationError("canonical truth validation recovery historical evidence hash mismatch")
            result_text = (doc_root / index["GD-RESULTS-001"]["path"]).read_text(encoding="utf-8")
            for fragment in (
                "Victory（胜利）显示胜利结果、1–3 星、“重来”按钮和【返回大厅】",
                "Defeat（失败）显示失败标题",
                "均无需二次确认",
                "唯一终止态清理入口",
                "不授权产品代码改动",
            ):
                if fragment not in result_text:
                    raise ValidationError("canonical truth validation recovery result semantic contract missing")
            validation_text = (doc_root / index["ENG-RUN-VALIDATION-001"]["path"]).read_text(encoding="utf-8")
            for fragment in (
                "共享验证执行核心的整体PASS（通过）仍为 `not_established`",
                "layout_missing_directory",
                "不得创建第四次相似",
                "任务初始化／bootstrap（引导准备）层",
                "符号链接、别名或解析结果逃逸",
                "检查后替换竞态",
                "Product Validation 0次",
                "`tools/godot_validation`（Godot验证工具）可执行文件变化和Godot运行次数均必须为0",
            ):
                if fragment not in validation_text:
                    raise ValidationError("canonical truth validation recovery validation semantic contract missing")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and (
                "共享验证执行核心整体PASS（通过）仍未建立" not in current_state
                or "R51（第51版正式发布）" not in current_state
            ):
                raise ValidationError("canonical truth validation recovery dynamic status mismatch")
            mapping_text = (repo / "docs/reviews/validation_execution_optimization_final_mapping_01/README.md").read_text(encoding="utf-8")
            if (
                "状态：已闭环" not in mapping_text
                or "不得把R46写作当前发布" not in mapping_text
                or "后来已由独立D3事务链任务建立" not in mapping_text
            ):
                raise ValidationError("canonical truth validation recovery mapping mismatch")
            todo_static = (repo / "项目通用资料/项目记忆/任务生命周期/todo-static.md").read_text(encoding="utf-8")
            if "209 份相邻 `*.import`" not in todo_static:
                raise ValidationError("canonical truth validation recovery sidecar count mismatch")
        elif dynamic_status_validator_decoupling_release:
            if manifest.get("parent_release_id") != R51:
                raise ValidationError("dynamic-status validator decoupling release parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R51}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("dynamic-status validator decoupling module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"GOV-DOC-SYNC-001"}:
                raise ValidationError("dynamic-status validator decoupling must change exactly GOV-DOC-SYNC-001")
            current_module = index["GOV-DOC-SYNC-001"]
            parent_module = parent_index["GOV-DOC-SYNC-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                parent_module.get("revision") != 2
                or current_module.get("revision") != 3
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
            ):
                raise ValidationError("dynamic-status validator decoupling module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in changed):
                raise ValidationError("dynamic-status validator decoupling unchanged module drift")
            if plan.get("changed_modules") != ["GOV-DOC-SYNC-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("dynamic-status validator decoupling plan module mismatch")
            expected_decoupling = expected_dynamic_status_validator_decoupling()
            if plan.get("dynamic_status_validator_decoupling") != expected_decoupling:
                raise ValidationError("dynamic-status validator decoupling boundary mismatch")
            evidence = read_json(repo / fixed_inputs["dynamic_status_validator_decoupling_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-DYNAMIC-STATUS-VALIDATOR-DECOUPLING-GOVERNANCE-01"
                or evidence.get("evidence_kind") != "user_approved_dynamic_status_validator_decoupling_governance"
                or {key: evidence.get(key) for key in expected_decoupling} != expected_decoupling
            ):
                raise ValidationError("dynamic-status validator decoupling evidence mismatch")
            for path_key, hash_key, label in (
                ("review_path", "review_sha256", "review"),
                ("user_approval_path", "user_approval_sha256", "user approval"),
            ):
                evidence_path = repo / str(evidence.get(path_key, ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(hash_key):
                    raise ValidationError(f"dynamic-status validator decoupling {label} evidence hash mismatch")
            module_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "实时动态元数据，不进入不可变发布清单",
                "不得被任一历史发布的具体日期永久锁定",
                "恰有一行 `更新时间：YYYY-MM-DD`",
                "严格公历日期解析",
                "不得依赖运行时墙上时钟",
                "日期格式通过不能替代动态事实验证",
                "本任务不完成该动态同步",
            ):
                if fragment not in module_text:
                    raise ValidationError("dynamic-status validator decoupling semantic contract missing")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and (
                "共享验证执行核心整体PASS（通过）仍未建立" not in current_state
                or "R52（第52版正式发布）" not in current_state
            ):
                raise ValidationError("dynamic-status validator decoupling dynamic status mismatch")
        elif return_exit_independent_validation_recovery_release:
            if manifest.get("parent_release_id") != R52:
                raise ValidationError("return-exit independent-validation recovery parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R52}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit recovery module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            expected_changed = {"ENG-ARCH-001", "ENG-RUN-VALIDATION-001"}
            if changed != expected_changed:
                raise ValidationError("return-exit recovery must change exactly two engineering modules")
            expected_revisions = {"ENG-ARCH-001": (8, 9), "ENG-RUN-VALIDATION-001": (9, 10)}
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            for module_id, revisions in expected_revisions.items():
                parent_module = parent_index[module_id]
                current_module = index[module_id]
                if (
                    (parent_module.get("revision"), current_module.get("revision")) != revisions
                    or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
                ):
                    raise ValidationError("return-exit recovery module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in expected_changed):
                raise ValidationError("return-exit recovery unchanged module drift")
            if plan.get("changed_modules") != ["ENG-ARCH-001", "ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 32:
                raise ValidationError("return-exit recovery plan module mismatch")
            expected_recovery = expected_return_exit_independent_validation_recovery()
            if plan.get("return_exit_independent_validation_recovery") != expected_recovery:
                raise ValidationError("return-exit recovery contract mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_independent_validation_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-INDEPENDENT-VALIDATION-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_independent_validation_structural_recovery_contract"
                or {key: evidence.get(key) for key in expected_recovery} != expected_recovery
            ):
                raise ValidationError("return-exit recovery evidence mismatch")
            for path_key, hash_key, label in (
                ("review_path", "review_sha256", "review"),
                ("user_approval_path", "user_approval_sha256", "user approval"),
            ):
                evidence_path = repo / str(evidence.get(path_key, ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(hash_key):
                    raise ValidationError(f"return-exit recovery {label} evidence hash mismatch")
            arch_text = (doc_root / index["ENG-ARCH-001"]["path"]).read_text(encoding="utf-8")
            validation_text = (doc_root / index["ENG-RUN-VALIDATION-001"]["path"]).read_text(encoding="utf-8")
            for fragment in (
                "request_validation_result_for_test(outcome: StringName) -> bool",
                "恰好存在一次 `--ch01-validation-contract=return-exit-v1`",
                "任一条件不满足必须返回 `false`",
                "委托既有胜利／失败终局流程",
                "不得新建第二套清理",
                "不把新任务编号、验收目标或授权修订号解释为清零历史未收敛次数",
            ):
                if fragment not in arch_text:
                    raise ValidationError("return-exit recovery architecture semantic contract missing")
            for fragment in (
                "不得引用旧 `_trigger_victory`／`_trigger_defeat`",
                "旧 `pressed.emit()` 夹具",
                "`subprocess.run(shell=False)`",
                "Godot用户参数固定放在 `--` 之后",
                "return_exit_first_version_explicit_token_consumer_recovery",
                "Product Validation（产品验证）固定矩阵最多1次、自动重试0",
                "不得在同一任务修补后重跑",
                "共享验证执行核心整体PASS（通过）",
                "Godot运行次数均为0",
            ):
                if fragment not in validation_text:
                    raise ValidationError("return-exit recovery validation semantic contract missing")
            for module_id, revision in (("GD-RUN-FLOW-001", 6), ("GD-RESULTS-001", 3), ("GD-LOBBY-001", 6)):
                if index[module_id] != parent_index[module_id] or index[module_id].get("revision") != revision:
                    raise ValidationError("return-exit recovery inherited gameplay contract mismatch")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and selected == current and (
                "R53（第53版正式发布）" not in current_state
                or "Return/Exit独立验证仍未建立" not in current_state
                or "共享验证执行核心整体PASS（通过）仍未建立" not in current_state
                or "D4A产品四阶段仍全部未建立" not in current_state
            ):
                raise ValidationError("return-exit recovery dynamic status mismatch")
        elif return_exit_product_matrix_authorized_layout_release:
            if manifest.get("parent_release_id") != R53:
                raise ValidationError("return-exit authorized-layout parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R53}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit authorized-layout module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError("return-exit authorized-layout must change exactly one engineering module")
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            current_module = index["ENG-RUN-VALIDATION-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                (parent_module.get("revision"), current_module.get("revision")) != (10, 11)
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
            ):
                raise ValidationError("return-exit authorized-layout module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "ENG-RUN-VALIDATION-001"):
                raise ValidationError("return-exit authorized-layout unchanged module drift")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("return-exit authorized-layout plan module mismatch")
            expected_layout = expected_return_exit_product_matrix_authorized_layout()
            if plan.get("return_exit_product_matrix_authorized_layout") != expected_layout:
                raise ValidationError("return-exit authorized-layout contract mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_product_matrix_authorized_layout_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-PRODUCT-MATRIX-AUTHORIZED-LAYOUT-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_product_matrix_authorized_layout_contract"
                or {key: evidence.get(key) for key in expected_layout} != expected_layout
            ):
                raise ValidationError("return-exit authorized-layout evidence mismatch")
            for path_key, hash_key, label in (
                ("review_path", "review_sha256", "review"),
                ("user_approval_path", "user_approval_sha256", "user approval"),
                ("stop_evidence_path", "stop_evidence_sha256", "revision-1 stop"),
                ("stop_task_record_path", "stop_task_record_sha256", "revision-1 task record"),
            ):
                evidence_path = repo / str(evidence.get(path_key, ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(hash_key):
                    raise ValidationError(f"return-exit authorized-layout {label} evidence hash mismatch")
            validation_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "matrix_evidence_root_layout_incompatible_with_canonical_bootstrap",
                "cold import（冷导入）0次",
                "`task_id.lower().replace('-', '_')`",
                "不得接收任意空白输出目录",
                "`reserve_authorized_run_layout`",
                "stage=product_validation",
                "阶段一旦占用",
                "唯一`completed`终态",
                "`subprocess.run(shell=False)`",
                "结果文件哈希与截图哈希",
                "authorization_revision=2",
                "Godot进程上限22",
                "本发布不授权后继实现或产品验证",
            ):
                if fragment not in validation_text:
                    raise ValidationError("return-exit authorized-layout semantic contract missing")
            for module_id, revision in (
                ("ENG-ARCH-001", 9),
                ("GD-RUN-FLOW-001", 6),
                ("GD-RESULTS-001", 3),
                ("GD-LOBBY-001", 6),
            ):
                if index[module_id] != parent_index[module_id] or index[module_id].get("revision") != revision:
                    raise ValidationError("return-exit authorized-layout inherited contract mismatch")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and selected == current and (
                "R54（第54版正式发布）" not in current_state
                or "Return/Exit独立验证仍未建立" not in current_state
                or "共享验证执行核心整体PASS（通过）仍未建立" not in current_state
                or "D4A产品四阶段仍全部未建立" not in current_state
                or "授权修订1" not in current_state
                or "Godot进程0次" not in current_state
            ):
                raise ValidationError("return-exit authorized-layout dynamic status mismatch")
        elif return_exit_harness_rehabilitation_release:
            if manifest.get("parent_release_id") != R54:
                raise ValidationError("return-exit harness-rehabilitation parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R54}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit harness-rehabilitation module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError("return-exit harness-rehabilitation must change exactly one engineering module")
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            current_module = index["ENG-RUN-VALIDATION-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                (parent_module.get("revision"), current_module.get("revision")) != (11, 12)
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
            ):
                raise ValidationError("return-exit harness-rehabilitation module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "ENG-RUN-VALIDATION-001"):
                raise ValidationError("return-exit harness-rehabilitation unchanged module drift")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("return-exit harness-rehabilitation plan module mismatch")
            expected_rehabilitation = expected_return_exit_harness_rehabilitation(repo)
            if plan.get("return_exit_harness_rehabilitation") != expected_rehabilitation:
                raise ValidationError("return-exit harness-rehabilitation contract mismatch")
            # The hashes above are an immutable snapshot of the files at the R55
            # publication boundary.  They describe the historical release fact;
            # they must not pin mutable product and harness files forever.  The
            # exact plan and evidence comparisons below protect that snapshot,
            # while successor tasks remain free to change the live files.
            evidence = read_json(repo / fixed_inputs["return_exit_harness_rehabilitation_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-HARNESS-REHABILITATION-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_harness_rehabilitation_contract"
                or {key: evidence.get(key) for key in expected_rehabilitation} != expected_rehabilitation
            ):
                raise ValidationError("return-exit harness-rehabilitation evidence mismatch")
            for path_key, hash_key, label in (
                ("review_path", "review_sha256", "review"),
                ("user_approval_path", "user_approval_sha256", "user approval"),
                ("stop_audit_path", "stop_audit_sha256", "revision-2 stop audit"),
                ("stop_classification_path", "stop_classification_sha256", "revision-2 stop classification"),
                ("stop_task_record_path", "stop_task_record_sha256", "revision-2 task record"),
            ):
                evidence_path = repo / str(evidence.get(path_key, ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(hash_key):
                    raise ValidationError(f"return-exit harness-rehabilitation {label} evidence hash mismatch")
            validation_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "return_exit_case_consumer_invalid_string_absolute_path_api",
                "cold import（冷导入）1次",
                "Godot（游戏引擎）项目进程2个",
                "`String.is_absolute()`",
                "`String.is_absolute_path()`",
                "结构化结果硬编码",
                "没有读取并核对GDScript结构化结果",
                "不得创建`authorization_revision=3`",
                "return_exit_explicit_token_consumer_harness_rehabilitation",
                "Product Validation矩阵0次",
                "资格任务结束后必须停止并交用户判断",
                "本发布不授权后继实现、验证器资格或产品验证",
            ):
                if fragment not in validation_text:
                    raise ValidationError("return-exit harness-rehabilitation semantic contract missing")
            for module_id, revision in (
                ("ENG-ARCH-001", 9),
                ("GD-RUN-FLOW-001", 6),
                ("GD-RESULTS-001", 3),
                ("GD-LOBBY-001", 6),
            ):
                if index[module_id] != parent_index[module_id] or index[module_id].get("revision") != revision:
                    raise ValidationError("return-exit harness-rehabilitation inherited contract mismatch")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and read_current(doc_root) == R55 and (
                "R55（第55版正式发布）" not in current_state
                or "当前长期合同由R55（第55版正式发布）继承" not in current_state
                or "授权修订2独立产品验证任务已停止并闭环" not in current_state
                or "cold import（冷导入）1次、Harness Qualification（验证器资格）1次、Product Validation（产品验证）0次" not in current_state
                or "Return/Exit独立验证仍未建立" not in current_state
                or "共享验证执行核心整体PASS（通过）仍未建立" not in current_state
                or "D4A产品四阶段仍全部未建立" not in current_state
            ):
                raise ValidationError("return-exit harness-rehabilitation dynamic status mismatch")
        elif return_exit_qualified_product_recovery_release:
            if manifest.get("parent_release_id") != R55:
                raise ValidationError("return-exit qualified product-recovery parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R55}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit qualified product-recovery module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError("return-exit qualified product-recovery must change exactly one engineering module")
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            current_module = index["ENG-RUN-VALIDATION-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                (parent_module.get("revision"), current_module.get("revision")) != (12, 13)
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
            ):
                raise ValidationError("return-exit qualified product-recovery module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "ENG-RUN-VALIDATION-001"):
                raise ValidationError("return-exit qualified product-recovery unchanged module drift")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("return-exit qualified product-recovery plan module mismatch")
            expected_recovery = expected_return_exit_qualified_product_recovery()
            if plan.get("return_exit_qualified_product_recovery") != expected_recovery:
                raise ValidationError("return-exit qualified product-recovery contract mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_qualified_product_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-QUALIFIED-PRODUCT-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_qualified_product_recovery_contract"
                or {key: evidence.get(key) for key in expected_recovery} != expected_recovery
            ):
                raise ValidationError("return-exit qualified product-recovery evidence mismatch")
            for path_key, hash_key, label in (
                ("review_path", "review_sha256", "review"),
                ("user_approval_path", "user_approval_sha256", "user approval"),
            ):
                evidence_path = repo / str(evidence.get(path_key, ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(hash_key):
                    raise ValidationError(f"return-exit qualified product-recovery {label} evidence hash mismatch")
            validation_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "两次未收敛",
                "禁止`authorization_revision=3`",
                "不能直接复用为新身份的产品前序证据",
                "CH01-RETURN-EXIT-AUTHORIZATION-IDENTITY-EXTERNALIZATION-IMPLEMENTATION-01",
                "canonical_evidence_root_identity_marker",
                "return_exit_first_version_qualified_harness_product_recovery",
                "Godot项目进程上限22个",
                "20个案例和8张1536×864／960×540真实视口原图",
                "R56闭环后不得自动启动身份外置实现",
                "验证工具可执行行为变化和Godot运行次数均为0",
            ):
                if fragment not in validation_text:
                    raise ValidationError("return-exit qualified product-recovery semantic contract missing")
            for module_id, revision in (
                ("ENG-ARCH-001", 9),
                ("GD-RUN-FLOW-001", 6),
                ("GD-RESULTS-001", 3),
                ("GD-LOBBY-001", 6),
            ):
                if index[module_id] != parent_index[module_id] or index[module_id].get("revision") != revision:
                    raise ValidationError("return-exit qualified product-recovery inherited contract mismatch")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and read_current(doc_root) == R56 and (
                "R56（第56版正式发布）" not in current_state
                or "当前长期合同由R56（第56版正式发布）继承" not in current_state
                or "return_exit_first_version_qualified_harness_product_recovery" not in current_state
                or "新身份不清零原目标两次未收敛事实" not in current_state
                or "身份外置实现和完整产品验证均未启动" not in current_state
                or "Return/Exit独立验证仍未建立" not in current_state
                or "共享验证执行核心整体PASS（通过）仍未建立" not in current_state
                or "D4A产品四阶段仍全部未建立" not in current_state
            ):
                raise ValidationError("return-exit qualified product-recovery dynamic status mismatch")
        elif return_exit_authorized_qualification_capture_recovery_release:
            if manifest.get("parent_release_id") != R56:
                raise ValidationError("return-exit authorized qualification/capture parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R56}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit authorized qualification/capture module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError("return-exit authorized qualification/capture must change exactly one engineering module")
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            current_module = index["ENG-RUN-VALIDATION-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                (parent_module.get("revision"), current_module.get("revision")) != (13, 14)
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
            ):
                raise ValidationError("return-exit authorized qualification/capture module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "ENG-RUN-VALIDATION-001"):
                raise ValidationError("return-exit authorized qualification/capture unchanged module drift")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("return-exit authorized qualification/capture plan module mismatch")
            expected_recovery = expected_return_exit_authorized_qualification_capture_recovery()
            if plan.get("return_exit_authorized_qualification_capture_recovery") != expected_recovery:
                raise ValidationError("return-exit authorized qualification/capture contract mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_authorized_qualification_capture_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_authorized_qualification_capture_recovery_contract"
                or {key: evidence.get(key) for key in expected_recovery} != expected_recovery
            ):
                raise ValidationError("return-exit authorized qualification/capture evidence mismatch")
            for path_key, hash_key, label in (
                ("review_path", "review_sha256", "review"),
                ("user_approval_path", "user_approval_sha256", "user approval"),
                ("r56_stop_report_path", "r56_stop_report_sha256", "R56 stop report"),
                ("r56_stop_task_path", "r56_stop_task_sha256", "R56 stop task"),
            ):
                evidence_path = repo / str(evidence.get(path_key, ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(hash_key):
                    raise ValidationError(f"return-exit authorized qualification/capture {label} evidence hash mismatch")
            validation_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "R56后继目标`return_exit_first_version_qualified_harness_product_recovery`",
                "Godot（游戏引擎）项目进程0个",
                "不消耗R57新路线的1／1／1／0预算",
                "正式`harness_qualification`（验证器资格阶段）必须以`task_id + acceptance_target_id + authorization_revision + stage`四字段授权身份",
                "不得创建阶段记录",
                "成功、失败、超时或异常",
                "cold import规格／结果散列",
                "`capture_cold_import.py`",
                "`lint_harness_signal_observers.py`",
                "只有`lobby-exit-confirmation-960x540.png`成功生成、尺寸精确且非空后",
                "独立断言退出请求恰好一次",
                "CH01-RETURN-EXIT-AUTHORIZED-QUALIFICATION-REHABILITATION-01",
                "return_exit_first_version_authorized_qualification_capture_product_recovery",
                "四任务严格串行",
                "验证工具可执行行为变化和Godot运行次数均为0",
            ):
                if fragment not in validation_text:
                    raise ValidationError("return-exit authorized qualification/capture semantic contract missing")
            for module_id, revision in (
                ("ENG-ARCH-001", 9),
                ("GD-RUN-FLOW-001", 6),
                ("GD-RESULTS-001", 3),
                ("GD-LOBBY-001", 6),
            ):
                if index[module_id] != parent_index[module_id] or index[module_id].get("revision") != revision:
                    raise ValidationError("return-exit authorized qualification/capture inherited contract mismatch")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and read_current(doc_root) == R57 and (
                "R57（第57版正式发布）" not in current_state
                or "当前长期合同由R57（第57版正式发布）继承" not in current_state
                or "四任务严格串行" not in current_state
                or "CH01-RETURN-EXIT-AUTHORIZED-QUALIFICATION-REHABILITATION-01" not in current_state
                or "return_exit_first_version_authorized_qualification_capture_product_recovery" not in current_state
                or "Return/Exit独立验证仍未建立" not in current_state
                or "共享验证执行核心整体PASS（通过）仍未建立" not in current_state
                or "D4A产品四阶段仍全部未建立" not in current_state
            ):
                raise ValidationError("return-exit authorized qualification/capture dynamic status mismatch")
        elif return_exit_pause_cancel_oracle_recovery_release:
            if manifest.get("parent_release_id") != R57:
                raise ValidationError("return-exit pause-cancel oracle recovery parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R57}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit pause-cancel oracle recovery module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError("return-exit pause-cancel oracle recovery must change exactly one engineering module")
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            current_module = index["ENG-RUN-VALIDATION-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                (parent_module.get("revision"), current_module.get("revision")) != (14, 15)
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
            ):
                raise ValidationError("return-exit pause-cancel oracle recovery module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "ENG-RUN-VALIDATION-001"):
                raise ValidationError("return-exit pause-cancel oracle recovery unchanged module drift")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("return-exit pause-cancel oracle recovery plan module mismatch")
            expected_recovery = expected_return_exit_pause_cancel_oracle_recovery()
            if plan.get("return_exit_pause_cancel_oracle_recovery") != expected_recovery:
                raise ValidationError("return-exit pause-cancel oracle recovery contract mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_pause_cancel_oracle_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_pause_cancel_oracle_recovery_contract"
                or {key: evidence.get(key) for key in expected_recovery} != expected_recovery
            ):
                raise ValidationError("return-exit pause-cancel oracle recovery evidence mismatch")
            for path_key, hash_key, label in (
                ("review_path", "review_sha256", "review"),
                ("user_approval_path", "user_approval_sha256", "user approval"),
                ("architecture_review_path", "architecture_review_sha256", "architecture review"),
                ("r57_stop_report_path", "r57_stop_report_sha256", "R57 stop report"),
                ("r57_failed_result_path", "r57_failed_result_sha256", "R57 failed result"),
                ("r57_stop_task_path", "r57_stop_task_sha256", "R57 stop task"),
            ):
                evidence_path = repo / str(evidence.get(path_key, ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(hash_key):
                    raise ValidationError(f"return-exit pause-cancel oracle recovery {label} evidence hash mismatch")
            validation_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "共13个Godot（游戏引擎）项目进程、自动重试0次、截图1张",
                "产品矩阵前10个案例通过，第11个`pause_return_cancel`失败，后9个案例未运行",
                "`cancel_cleanup_unchanged`",
                "pause_cancel_cleanup_oracle_compares_pre_pause_snapshot_against_intentionally_paused_state",
                "暂停输入前保存完整`PlayerProfile`（玩家档案）",
                "未进入暂停时不得取得暂停态基线",
                "`registered_status_effect_count`",
                "两边字段集合恰好为19项且值深度相等",
                "禁止字段白名单、清理投影、自建摘要、JSON往返、字符串摘要或散列替代",
                "CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-HARDENING-IMPLEMENTATION-01",
                "R58受散列保护路线只列出本节两个新任务的四字段授权身份",
                "return_exit_pause_cancel_oracle_isolated_diagnostic",
                "`stage=oracle_diagnostic`",
                "Godot项目进程上限3个",
                "其截图、冷导入与资格证据不得计入完整产品任务",
                "return_exit_first_version_pause_cancel_oracle_hardened_product_recovery",
                "不得续跑第11项或复用R57前10项PASS（通过）",
                "Godot项目进程上限22个",
                "验证工具可执行行为变化和Godot运行次数均为0",
                "严格串行",
            ):
                if fragment not in validation_text:
                    raise ValidationError("return-exit pause-cancel oracle recovery semantic contract missing")
            for module_id, revision in (
                ("ENG-ARCH-001", 9),
                ("GD-RUN-FLOW-001", 6),
                ("GD-RESULTS-001", 3),
                ("GD-LOBBY-001", 6),
            ):
                if index[module_id] != parent_index[module_id] or index[module_id].get("revision") != revision:
                    raise ValidationError("return-exit pause-cancel oracle recovery inherited contract mismatch")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and selected == current and (
                "R58（第58版正式发布）" not in current_state
                or "当前长期合同由R58（第58版正式发布）继承" not in current_state
                or "前10案例通过、第11案例`pause_return_cancel`验证器误判、后9案例未运行" not in current_state
                or "共13个Godot（游戏引擎）项目进程、截图1张、自动重试0次" not in current_state
                or "return_exit_pause_cancel_oracle_isolated_diagnostic" not in current_state
                or "return_exit_first_version_pause_cancel_oracle_hardened_product_recovery" not in current_state
                or "19个完整清理快照字段" not in current_state
                or "三个后继任务均未启动" not in current_state
                or "Return/Exit独立验证仍未建立" not in current_state
                or "共享验证执行核心整体PASS（通过）仍未建立" not in current_state
                or "D4A产品四阶段仍全部未建立" not in current_state
            ):
                raise ValidationError("return-exit pause-cancel oracle recovery dynamic status mismatch")
        elif return_exit_pre_pause_quiescence_recovery_release:
            if manifest.get("parent_release_id") != R58:
                raise ValidationError("return-exit pre-pause quiescence recovery parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R58}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit pre-pause quiescence recovery module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError("return-exit pre-pause quiescence recovery must change exactly one engineering module")
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            current_module = index["ENG-RUN-VALIDATION-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                (parent_module.get("revision"), current_module.get("revision")) != (15, 16)
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
            ):
                raise ValidationError("return-exit pre-pause quiescence recovery module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "ENG-RUN-VALIDATION-001"):
                raise ValidationError("return-exit pre-pause quiescence recovery unchanged module drift")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("return-exit pre-pause quiescence recovery plan module mismatch")
            recovery = plan.get("return_exit_pre_pause_quiescence_recovery")
            recovery_digest = hashlib.sha256(json.dumps(recovery, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")).hexdigest()
            if recovery_digest != R59_CONTRACT_SHA256:
                raise ValidationError("return-exit pre-pause quiescence recovery contract mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_pre_pause_quiescence_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_pre_pause_quiescence_recovery_contract"
                or {key: evidence.get(key) for key in recovery} != recovery
            ):
                raise ValidationError("return-exit pre-pause quiescence recovery evidence mismatch")
            for path_key, hash_key, label in (
                ("review_path", "review_sha256", "review"),
                ("user_approval_path", "user_approval_sha256", "user approval"),
                ("architecture_review_path", "architecture_review_sha256", "architecture review"),
                ("r58_stop_report_path", "r58_stop_report_sha256", "R58 stop report"),
                ("r58_failed_result_path", "r58_failed_result_sha256", "R58 failed result"),
                ("r58_stop_task_path", "r58_stop_task_sha256", "R58 stop task"),
            ):
                evidence_path = repo / str(evidence.get(path_key, ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(hash_key):
                    raise ValidationError(f"return-exit pre-pause quiescence recovery {label} evidence hash mismatch")
            validation_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "共3个Godot（游戏引擎）项目进程、自动重试0次、截图1张",
                "完整19字段只有`scene_owned_timer_count`从2变为0",
                "pause_cancel_oracle_arrangement_samples_transient_process_always_test_audio_release_timers_before_quiescence",
                "连续两个处理帧均为0",
                "函数入口的即时读取不得计入稳定帧",
                "任一计数非0必须把连续计数重置为0",
                "胜利与失败结算层均不可见",
                "`lifecycle_generation`与入口保存值不变",
                "第二个合格采样未在2秒内到达时失败关闭",
                "禁止固定0.5秒或其它固定延时",
                "不能替代暂停后的权威基线",
                "完整19字段",
                "CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-HARNESS-IMPLEMENTATION-01",
                "return_exit_pre_pause_quiescence_oracle_isolated_diagnostic",
                "return_exit_first_version_pre_pause_quiescence_product_recovery",
                "原顺序20案例和8张原图",
                "验证器可执行行为变化和Godot运行次数均为0",
                "严格串行",
            ):
                if fragment not in validation_text:
                    raise ValidationError("return-exit pre-pause quiescence recovery semantic contract missing")
            for module_id, revision in (("ENG-ARCH-001", 9), ("GD-RUN-FLOW-001", 6), ("GD-RESULTS-001", 3), ("GD-LOBBY-001", 6)):
                if index[module_id] != parent_index[module_id] or index[module_id].get("revision") != revision:
                    raise ValidationError("return-exit pre-pause quiescence recovery inherited contract mismatch")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            handoff = (repo / "项目通用资料/项目记忆/策划中枢交接包.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and selected == current and (
                "R59（第59版正式发布）" not in current_state
                or "连续两个处理帧" not in current_state
                or "入口即时读取不计入稳定帧" not in current_state
                or "return_exit_pre_pause_quiescence_oracle_isolated_diagnostic" not in current_state
                or "return_exit_first_version_pre_pause_quiescence_product_recovery" not in current_state
                or "Return/Exit独立验证仍未建立" not in current_state
                or "当前唯一活动任务为`CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-RECOVERY-CONTRACT-01`" not in handoff
                or "R59在仅快进合入前仍是候选" not in handoff
                or "R59（第59版正式发布）" not in handoff
                or "R53闭环后的下一候选" in handoff
            ):
                raise ValidationError("return-exit pre-pause quiescence recovery dynamic status mismatch")
        elif return_exit_harness_control_flow_totality_recovery_release:
            if manifest.get("parent_release_id") != R59:
                raise ValidationError("return-exit harness control-flow totality recovery parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R59}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit harness control-flow totality recovery module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError("return-exit harness control-flow totality recovery must change exactly one engineering module")
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            current_module = index["ENG-RUN-VALIDATION-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                (parent_module.get("revision"), current_module.get("revision")) != (16, 17)
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
            ):
                raise ValidationError("return-exit harness control-flow totality recovery module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "ENG-RUN-VALIDATION-001"):
                raise ValidationError("return-exit harness control-flow totality recovery unchanged module drift")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("return-exit harness control-flow totality recovery plan module mismatch")
            recovery = plan.get("return_exit_harness_control_flow_totality_recovery")
            recovery_digest = hashlib.sha256(json.dumps(recovery, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")).hexdigest()
            if recovery_digest != R60_CONTRACT_SHA256:
                raise ValidationError("return-exit harness control-flow totality recovery contract mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_harness_control_flow_totality_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-HARNESS-CONTROL-FLOW-TOTALITY-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_harness_control_flow_totality_recovery_contract"
                or {key: evidence.get(key) for key in recovery} != recovery
            ):
                raise ValidationError("return-exit harness control-flow totality recovery evidence mismatch")
            for path_key, hash_key, label in (
                ("review_path", "review_sha256", "review"),
                ("user_approval_path", "user_approval_sha256", "user approval"),
                ("architecture_review_path", "architecture_review_sha256", "architecture review"),
                ("r59_stop_task_path", "r59_stop_task_sha256", "R59 stop task"),
                ("r59_qualification_result_path", "r59_qualification_result_sha256", "R59 qualification result"),
                ("r59_qualification_log_path", "r59_qualification_log_sha256", "R59 qualification log"),
            ):
                evidence_path = repo / str(evidence.get(path_key, ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(hash_key):
                    raise ValidationError(f"return-exit harness control-flow totality recovery {label} evidence hash mismatch")
            validation_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "cold import（冷导入）1次通过、Harness Qualification（验证器资格）1次失败",
                "`oracle_diagnostic`（判定器诊断）0次、Product Validation（产品验证）矩阵0次",
                "共2个Godot（游戏引擎）项目进程、自动重试0次、截图0张",
                "Not all code paths return a value.",
                "被R60路线取代，未失败、未消耗",
                "必须存在Godot分析器可证明的显式最终返回路径",
                "quiescence_control_flow_fallback",
                "不得把它解释为普通业务拒绝",
                "CH01-RETURN-EXIT-HARNESS-CONTROL-FLOW-TOTALITY-HARDENING-IMPLEMENTATION-01",
                "return_exit_harness_control_flow_totality_qualification",
                "return_exit_pre_pause_quiescence_control_flow_isolated_diagnostic",
                "return_exit_first_version_pre_pause_quiescence_control_flow_product_recovery",
                "原20案例与8张双分辨率原图",
                "其余33个模块逐项继承R59",
                "验证器可执行行为变化和Godot运行次数均为0",
                "R59隔离诊断任务四阶段均未建立",
                "严格串行",
            ):
                if fragment not in validation_text:
                    raise ValidationError("return-exit harness control-flow totality recovery semantic contract missing")
            for module_id, revision in (("ENG-ARCH-001", 9), ("GD-RUN-FLOW-001", 6), ("GD-RESULTS-001", 3), ("GD-LOBBY-001", 6)):
                if index[module_id] != parent_index[module_id] or index[module_id].get("revision") != revision:
                    raise ValidationError("return-exit harness control-flow totality recovery inherited contract mismatch")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            handoff = (repo / "项目通用资料/项目记忆/策划中枢交接包.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and selected == current and (
                "R60（第60版正式发布）" not in current_state
                or "被R60路线取代，未失败、未消耗" not in current_state
                or "quiescence_control_flow_fallback" not in current_state
                or "R59诊断四阶段未建立" not in current_state
                or "Return/Exit产品既有`implemented`、`semantic_reviewed`与`accepted`有效而`independently_verified`仍未建立" not in current_state
                or "当前R60（第60版正式发布）合同任务是唯一活动任务" not in handoff
                or "R60在仅快进合入前仍是候选" not in handoff
                or "R59离线实现“尚未启动”" in handoff
            ):
                raise ValidationError("return-exit harness control-flow totality recovery dynamic status mismatch")
        elif return_exit_960_hit_path_diagnostic_recovery_release:
            if manifest.get("parent_release_id") != R60:
                raise ValidationError("return-exit 960 hit-path diagnostic recovery parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R60}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit 960 hit-path diagnostic recovery module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError("return-exit 960 hit-path diagnostic recovery must change exactly one engineering module")
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            current_module = index["ENG-RUN-VALIDATION-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                (parent_module.get("revision"), current_module.get("revision")) != (17, 18)
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
            ):
                raise ValidationError("return-exit 960 hit-path diagnostic recovery module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "ENG-RUN-VALIDATION-001"):
                raise ValidationError("return-exit 960 hit-path diagnostic recovery unchanged module drift")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("return-exit 960 hit-path diagnostic recovery plan module mismatch")
            recovery = plan.get("return_exit_960_hit_path_diagnostic_recovery")
            recovery_digest = hashlib.sha256(json.dumps(recovery, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")).hexdigest()
            if recovery_digest != R61_CONTRACT_SHA256:
                raise ValidationError("return-exit 960 hit-path diagnostic recovery contract mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_960_hit_path_diagnostic_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-960-HIT-PATH-DIAGNOSTIC-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_960_hit_path_diagnostic_recovery_contract"
                or {key: evidence.get(key) for key in recovery} != recovery
            ):
                raise ValidationError("return-exit 960 hit-path diagnostic recovery evidence mismatch")
            for label in (
                "review", "user_approval", "architecture_review", "three_way_review",
                "r60_stop_task", "r60_stop_evidence", "r60_matrix_receipt",
                "r60_failed_result", "r60_failed_log",
            ):
                evidence_path = repo / str(evidence.get(f"{label}_path", ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(f"{label}_sha256"):
                    raise ValidationError(f"return-exit 960 hit-path diagnostic recovery {label} evidence hash mismatch")
            validation_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "第12个`pause_return_cancel_960`案例失败关闭",
                "共14个Godot（游戏引擎）项目进程、前11案例通过、后8案例未运行、截图1张",
                "unresolved_high_impact_uncertainty",
                "责任域保持",
                "一次真实鼠标移动→按下→释放链",
                "点击点上全部可接收鼠标的`Control`",
                "目标`gui_input`、`button_down`、`button_up`与`pressed`次数",
                "product_defect",
                "harness_defect",
                "原故障未复现",
                "CH01-RETURN-EXIT-960-HIT-PATH-OBSERVABILITY-HARDENING-IMPLEMENTATION-01",
                "return_exit_pause_return_cancel_960_hit_path_isolated_diagnostic",
                "固定`pause_return_cancel_960`与960×540",
                "Godot项目进程上限3个",
                "不得自动启动完整矩阵",
                "其余33个模块逐项继承R60",
                "验证器可执行行为变化和Godot运行次数均为0",
            ):
                if fragment not in validation_text:
                    raise ValidationError("return-exit 960 hit-path diagnostic recovery semantic contract missing")
            for module_id, revision in (("ENG-ARCH-001", 9), ("GD-RUN-FLOW-001", 6), ("GD-RESULTS-001", 3), ("GD-LOBBY-001", 6)):
                if index[module_id] != parent_index[module_id] or index[module_id].get("revision") != revision:
                    raise ValidationError("return-exit 960 hit-path diagnostic recovery inherited contract mismatch")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            handoff = (repo / "项目通用资料/项目记忆/策划中枢交接包.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and selected == current and (
                "R61（第61版正式发布）" not in current_state
                or "return_exit_pause_return_cancel_960_hit_path_isolated_diagnostic" not in current_state
                or "责任域继续保持未分类" not in current_state
                or "Return/Exit产品`independently_verified`（独立验证）仍未建立" not in current_state
                or "当前R61（第61版正式发布）合同任务是唯一活动任务" not in handoff
                or "R61在仅快进合入前仍是候选" not in handoff
                or "不得直接重跑完整矩阵" not in handoff
            ):
                raise ValidationError("return-exit 960 hit-path diagnostic recovery dynamic status mismatch")
        elif return_exit_hit_test_runtime_qualification_recovery_release:
            if manifest.get("parent_release_id") != R61:
                raise ValidationError("return-exit hit-test runtime qualification recovery parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R61}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit hit-test runtime qualification recovery module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError("return-exit hit-test runtime qualification recovery must change exactly one engineering module")
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            current_module = index["ENG-RUN-VALIDATION-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                (parent_module.get("revision"), current_module.get("revision")) != (18, 19)
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
            ):
                raise ValidationError("return-exit hit-test runtime qualification recovery module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "ENG-RUN-VALIDATION-001"):
                raise ValidationError("return-exit hit-test runtime qualification recovery unchanged module drift")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("return-exit hit-test runtime qualification recovery plan module mismatch")
            recovery = plan.get("return_exit_hit_test_runtime_qualification_recovery")
            recovery_digest = hashlib.sha256(json.dumps(recovery, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")).hexdigest()
            if recovery_digest != R62_CONTRACT_SHA256:
                raise ValidationError("return-exit hit-test runtime qualification recovery contract mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_hit_test_runtime_qualification_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-HIT-TEST-RUNTIME-QUALIFICATION-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_hit_test_runtime_qualification_recovery_contract"
                or {key: evidence.get(key) for key in recovery} != recovery
            ):
                raise ValidationError("return-exit hit-test runtime qualification recovery evidence mismatch")
            for label in (
                "review", "user_approval", "architecture_review", "r61_stop_task",
                "r61_stop_return", "r61_evidence_review", "r61_evidence_identity",
                "r61_qualification_result", "r61_diagnostic_receipt", "r61_failed_result",
                "r61_failed_log",
            ):
                evidence_path = repo / str(evidence.get(f"{label}_path", ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(f"{label}_sha256"):
                    raise ValidationError(f"return-exit hit-test runtime qualification recovery {label} evidence hash mismatch")
            validation_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "`hit_path_diagnostic`（命中链诊断）1次失败、Product Validation（产品验证）0次",
                "共3个Godot（游戏引擎）项目进程和2张960×540原图",
                "不存在的`Control.has_point()`",
                "产生4次`SCRIPT ERROR`",
                "原960×540点击责任继续保持`unclassified`",
                "`Rect2(Vector2.ZERO, control.size).has_point(local_point)`",
                "不得直接调用可覆写的`_has_point()`",
                "实际事件接收者必须继续由被动`gui_input`",
                "CH01-RETURN-EXIT-HIT-TEST-RUNTIME-QUALIFICATION-HARDENING-IMPLEMENTATION-01",
                "return_exit_hit_test_rect_observer_runtime_qualification",
                "内存控件树中真实调用共享帮助器",
                "五类断言",
                "return_exit_pause_return_cancel_960_rect_hit_observer_isolated_diagnostic",
                "固定`pause_return_cancel_960`、960×540、原点击点",
                "本路线不运行完整产品矩阵",
                "其余33个模块逐项继承R61",
                "验证器可执行行为变化和Godot运行次数均为0",
            ):
                if fragment not in validation_text:
                    raise ValidationError("return-exit hit-test runtime qualification recovery semantic contract missing")
            for module_id, revision in (("ENG-ARCH-001", 9), ("GD-RUN-FLOW-001", 6), ("GD-RESULTS-001", 3), ("GD-LOBBY-001", 6)):
                if index[module_id] != parent_index[module_id] or index[module_id].get("revision") != revision:
                    raise ValidationError("return-exit hit-test runtime qualification recovery inherited contract mismatch")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            handoff = (repo / "项目通用资料/项目记忆/策划中枢交接包.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and selected == current and (
                "R62（第62版正式发布）" not in current_state
                or "原960×540点击责任继续保持`unclassified`（未分类）" not in current_state
                or "静态矩形候选只作辅助事实" not in current_state
                or "后继离线实现、真实资格和固定960×540隔离诊断严格串行且均未启动" not in current_state
                or "当前R62（第62版正式发布）合同任务是唯一活动任务" not in handoff
                or "R62在仅快进合入前仍是候选" not in handoff
                or "不得直接重跑完整矩阵" not in handoff
            ):
                raise ValidationError("return-exit hit-test runtime qualification recovery dynamic status mismatch")
        elif return_exit_blocking_modal_priority_recovery_release:
            if manifest.get("parent_release_id") != R62:
                raise ValidationError("return-exit blocking-modal priority recovery parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R62}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit blocking-modal priority recovery module set mismatch")
            expected_changed = {
                "GD-RUN-FLOW-001", "GD-RESULTS-001",
                "ENG-ARCH-001", "ENG-RUN-VALIDATION-001",
            }
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != expected_changed:
                raise ValidationError("return-exit blocking-modal priority recovery must change exactly four modules")
            revision_pairs = {
                "GD-RUN-FLOW-001": (6, 7),
                "GD-RESULTS-001": (3, 4),
                "ENG-ARCH-001": (9, 10),
                "ENG-RUN-VALIDATION-001": (19, 20),
            }
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            for module_id, expected_pair in revision_pairs.items():
                parent_module = parent_index[module_id]
                current_module = index[module_id]
                if (
                    (parent_module.get("revision"), current_module.get("revision")) != expected_pair
                    or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
                ):
                    raise ValidationError("return-exit blocking-modal priority recovery module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id not in expected_changed):
                raise ValidationError("return-exit blocking-modal priority recovery unchanged module drift")
            if set(plan.get("changed_modules", [])) != expected_changed or plan.get("unchanged_module_count") != 30:
                raise ValidationError("return-exit blocking-modal priority recovery plan module mismatch")
            recovery = plan.get("return_exit_blocking_modal_priority_recovery")
            recovery_digest = hashlib.sha256(json.dumps(recovery, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")).hexdigest()
            if recovery_digest != R63_CONTRACT_SHA256:
                raise ValidationError("return-exit blocking-modal priority recovery contract mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_blocking_modal_priority_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_blocking_modal_priority_recovery_contract"
                or {key: evidence.get(key) for key in recovery} != recovery
            ):
                raise ValidationError("return-exit blocking-modal priority recovery evidence mismatch")
            for label in (
                "review", "user_approval", "architecture_review", "r62_diagnostic_task",
                "r62_diagnostic_summary", "r62_diagnostic_review", "r62_diagnostic_result",
                "r62_before_screenshot", "r62_after_screenshot",
            ):
                evidence_path = repo / str(evidence.get(f"{label}_path", ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(f"{label}_sha256"):
                    raise ValidationError(f"return-exit blocking-modal priority recovery {label} evidence hash mismatch")
            module_texts = {
                module_id: (doc_root / index[module_id]["path"]).read_text(encoding="utf-8")
                for module_id in expected_changed
            }
            required_fragments = {
                "GD-RUN-FLOW-001": (
                    "手动暂停、Victory（胜利）和Defeat（失败）结算属于阻断型单局界面",
                    "保持透明，不新增暗幕",
                    "不得通过隐藏英雄界面",
                ),
                "GD-RESULTS-001": (
                    "位于统一阻断模态层",
                    "英雄界面可以继续可见",
                    "不改变星级、鼓励文案、重来、直接返回大厅",
                ),
                "ENG-ARCH-001": (
                    "`Ch01BlockingModalHUD`（第一章阻断模态画布）",
                    "普通HUD层10 < 英雄界面层12 < 阻断模态层30 < `TestPresentationLayer`（流程测试表现层）层80",
                    "`MOUSE_FILTER_STOP`（停止鼠标穿透）",
                    "Loading（加载）、正常战斗和`STATE_DRAFT`（状态选择阶段）下隐藏",
                ),
                "ENG-RUN-VALIDATION-001": (
                    "责任唯一归为`product_defect`（产品缺陷）",
                    "`low_resolution_input_occlusion`（低分辨率输入遮挡）",
                    "return_exit_blocking_modal_priority_dual_viewport_recovery",
                    "return_exit_first_version_blocking_modal_priority_product_recovery",
                    "其余30个模块逐项继承R62",
                    "产品与验证器行为变化0、Godot运行0次",
                ),
            }
            if any(fragment not in module_texts[module_id] for module_id, fragments in required_fragments.items() for fragment in fragments):
                raise ValidationError("return-exit blocking-modal priority recovery semantic contract missing")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            handoff = (repo / "项目通用资料/项目记忆/策划中枢交接包.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and selected == current and (
                "R63（第63版正式发布）阻断模态输入优先级恢复合同候选" not in current_state
                or "product_defect`（产品缺陷），细分`low_resolution_input_occlusion" not in current_state
                or "产品代码变化0、验证器行为变化0、Godot（游戏引擎）运行0次" not in current_state
                or "当前R63合同任务是唯一Active Task（活动任务）" not in handoff
                or "R63在仅快进合入前仍是候选" not in handoff
                or "不得自动启动产品实现" not in handoff
            ):
                raise ValidationError("return-exit blocking-modal priority recovery dynamic status mismatch")
        elif return_exit_qualification_tool_list_compatibility_recovery_release:
            if manifest.get("parent_release_id") != R63:
                raise ValidationError("return-exit qualification tool-list compatibility recovery parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R63}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit qualification tool-list compatibility recovery module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError("return-exit qualification tool-list compatibility recovery must change exactly one module")
            current_module = index["ENG-RUN-VALIDATION-001"]
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                parent_module.get("revision") != 20
                or current_module.get("revision") != 21
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
            ):
                raise ValidationError("return-exit qualification tool-list compatibility recovery module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "ENG-RUN-VALIDATION-001"):
                raise ValidationError("return-exit qualification tool-list compatibility recovery unchanged module drift")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("return-exit qualification tool-list compatibility recovery plan module mismatch")
            recovery = plan.get("return_exit_qualification_tool_list_compatibility_recovery")
            recovery_digest = hashlib.sha256(
                json.dumps(recovery, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
            ).hexdigest()
            if recovery_digest != R64_CONTRACT_SHA256:
                raise ValidationError("return-exit qualification tool-list compatibility recovery contract mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_qualification_tool_list_compatibility_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_qualification_tool_list_compatibility_recovery_contract"
                or {key: evidence.get(key) for key in recovery} != recovery
            ):
                raise ValidationError("return-exit qualification tool-list compatibility recovery evidence mismatch")
            for label in ("review", "user_approval", "architecture_review", "r63_task", "r63_diagnostic", "r63_planning_review"):
                evidence_path = repo / str(evidence.get(f"{label}_path", ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(f"{label}_sha256"):
                    raise ValidationError(f"return-exit qualification tool-list compatibility recovery {label} evidence hash mismatch")
            validation_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "资格工具清单字段兼容恢复合同",
                "`qualification.execution_tools`（资格执行工具）",
                "`shared_qualification.execution_tools`（共享资格执行工具）",
                "类型敏感地深度精确一致",
                "禁止字段并集、优先级覆盖、静默回退或任意别名",
                "CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-HARDENING-IMPLEMENTATION-01",
                "return_exit_qualification_tool_list_compatibility_runtime_qualification",
                "return_exit_blocking_modal_priority_qualification_schema_recovered_dual_viewport",
                "其余33个模块逐项继承R63",
                "产品文件变化0、验证器可执行行为变化0、Godot运行0次",
            ):
                if fragment not in validation_text:
                    raise ValidationError("return-exit qualification tool-list compatibility recovery semantic contract missing")
            for module_id, revision in (
                ("ENG-ARCH-001", 10),
                ("GD-RUN-FLOW-001", 7),
                ("GD-RESULTS-001", 4),
                ("GD-LOBBY-001", 6),
            ):
                if index[module_id] != parent_index[module_id] or index[module_id].get("revision") != revision:
                    raise ValidationError("return-exit qualification tool-list compatibility recovery inherited contract mismatch")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            handoff = (repo / "项目通用资料/项目记忆/策划中枢交接包.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and selected == current and (
                "R64（第64版正式发布）资格工具清单兼容恢复合同候选" not in current_state
                or "两字段同时存在时必须按顺序、数量、类型和值深度精确一致" not in current_state
                or "本合同不修改产品或验证器、不运行Godot（游戏引擎）" not in current_state
                or "当前唯一活动任务为`CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-RECOVERY-CONTRACT-01`" not in handoff
                or "R64在仅快进合入前仍是候选" not in handoff
                or "三项不得自动启动" not in handoff
            ):
                raise ValidationError("return-exit qualification tool-list compatibility recovery dynamic status mismatch")
        elif return_exit_qualification_lifecycle_successor_recovery_release:
            if manifest.get("parent_release_id") != R64:
                raise ValidationError("return-exit qualification lifecycle successor recovery parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R64}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit qualification lifecycle successor recovery module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError("return-exit qualification lifecycle successor recovery must change exactly one module")
            current_module = index["ENG-RUN-VALIDATION-001"]
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                parent_module.get("revision") != 21
                or current_module.get("revision") != 22
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
            ):
                raise ValidationError("return-exit qualification lifecycle successor recovery module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "ENG-RUN-VALIDATION-001"):
                raise ValidationError("return-exit qualification lifecycle successor recovery unchanged module drift")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("return-exit qualification lifecycle successor recovery plan module mismatch")
            recovery = plan.get("return_exit_qualification_lifecycle_successor_recovery")
            recovery_digest = hashlib.sha256(
                json.dumps(recovery, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
            ).hexdigest()
            if recovery_digest != R65_CONTRACT_SHA256:
                raise ValidationError("return-exit qualification lifecycle successor recovery contract mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_qualification_lifecycle_successor_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_qualification_lifecycle_successor_recovery_contract"
                or {key: evidence.get(key) for key in recovery} != recovery
            ):
                raise ValidationError("return-exit qualification lifecycle successor recovery evidence mismatch")
            for label in (
                "review", "user_approval", "architecture_review", "old_qualification_task",
                "route_completion_task", "r64_route", "r63_route",
            ):
                evidence_path = repo / str(evidence.get(f"{label}_path", ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(f"{label}_sha256"):
                    raise ValidationError(
                        f"return-exit qualification lifecycle successor recovery {label} evidence hash mismatch"
                    )
            validation_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "资格生命周期后继恢复合同",
                "已闭环`任务不得重开",
                "CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-QUALIFICATION-RECOVERY-02",
                "authorization_revision=2",
                "CH01-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-AUTHORIZATION-ROUTE-IMPLEMENTATION-01",
                "return_exit_blocking_modal_priority_qualification_schema_recovered_dual_viewport",
                "保持7案例、6张双分辨率原图",
                "其余33个模块逐项继承R64",
                "路线清单变化0、Godot运行0次",
            ):
                if fragment not in validation_text:
                    raise ValidationError("return-exit qualification lifecycle successor recovery semantic contract missing")
            for module_id, revision in (
                ("ENG-ARCH-001", 10),
                ("GD-RUN-FLOW-001", 7),
                ("GD-RESULTS-001", 4),
                ("GD-LOBBY-001", 6),
            ):
                if index[module_id] != parent_index[module_id] or index[module_id].get("revision") != revision:
                    raise ValidationError("return-exit qualification lifecycle successor recovery inherited contract mismatch")
            current_state = (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            handoff = (repo / "项目通用资料/项目记忆/策划中枢交接包.md").read_text(encoding="utf-8")
            validate_dynamic_status_updated_on(current_state)
            if legacy_dynamic_status_contract and selected == current and (
                "R65（第65版正式发布）资格生命周期后继恢复合同当前为候选" not in current_state
                or "authorization_revision=2" not in current_state
                or "本合同不修改产品、验证器或路线，不运行Godot（游戏引擎）" not in current_state
                or "当前唯一活动任务为`CH01-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-RECOVERY-CONTRACT-01`" not in handoff
                or "R65（第65版正式发布）在严格仅快进合入前仍是候选" not in handoff
                or "三项不得自动启动" not in handoff
            ):
                raise ValidationError("return-exit qualification lifecycle successor recovery dynamic status mismatch")
        elif return_exit_pre_spec_compatibility_product_recovery_release:
            if manifest.get("parent_release_id") != R65:
                raise ValidationError("return-exit pre-spec compatibility product recovery parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R65}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError("return-exit pre-spec compatibility product recovery module set mismatch")
            changed = {module_id for module_id in index if index[module_id] != parent_index[module_id]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError("return-exit pre-spec compatibility product recovery must change exactly one module")
            current_module = index["ENG-RUN-VALIDATION-001"]
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            inherited_fields = ("module_id", "title", "domain", "dependencies", "related")
            if (
                parent_module.get("revision") != 22
                or current_module.get("revision") != 23
                or any(current_module.get(field) != parent_module.get(field) for field in inherited_fields)
            ):
                raise ValidationError("return-exit pre-spec compatibility product recovery module inheritance mismatch")
            if any(index[module_id] != parent_index[module_id] for module_id in index if module_id != "ENG-RUN-VALIDATION-001"):
                raise ValidationError("return-exit pre-spec compatibility product recovery unchanged module drift")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError("return-exit pre-spec compatibility product recovery plan module mismatch")
            recovery = plan.get("return_exit_pre_spec_compatibility_product_recovery")
            recovery_digest = hashlib.sha256(
                json.dumps(recovery, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
            ).hexdigest()
            if recovery_digest != R66_CONTRACT_SHA256:
                raise ValidationError("return-exit pre-spec compatibility product recovery contract mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_pre_spec_compatibility_product_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_pre_spec_compatibility_product_recovery_contract"
                or {key: evidence.get(key) for key in recovery} != recovery
            ):
                raise ValidationError("return-exit pre-spec compatibility product recovery evidence mismatch")
            for label in (
                "review", "user_approval", "architecture_review",
                "predecessor_task", "compatibility_fix_task", "focused_validation_task",
            ):
                evidence_path = repo / str(evidence.get(f"{label}_path", ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(f"{label}_sha256"):
                    raise ValidationError(
                        f"return-exit pre-spec compatibility product recovery {label} evidence hash mismatch"
                    )
            validation_text = (doc_root / current_module["path"]).read_text(encoding="utf-8")
            for fragment in (
                "完整产品预规格兼容恢复合同",
                "full_product_pre_spec_shared_helper_arity_mismatch",
                "CH01-RETURN-EXIT-FIRST-VERSION-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-02",
                "acceptance_target_id=return_exit_first_version_pre_spec_compatibility_product_recovery",
                "authorization_revision=1",
                "CH01-RETURN-EXIT-PRE-SPEC-COMPATIBILITY-PRODUCT-AUTHORIZATION-ROUTE-IMPLEMENTATION-01",
                "完整预规格必须构造后回读校验",
                "保持20案例、8张双分辨率原图、完整19字段清理快照",
                "其余33个模块逐项继承R65",
                "路线清单变化0，Godot运行0次",
            ):
                if fragment not in validation_text:
                    raise ValidationError("return-exit pre-spec compatibility product recovery semantic contract missing")
            for module_id, revision in (
                ("ENG-ARCH-001", 10),
                ("GD-RUN-FLOW-001", 7),
                ("GD-RESULTS-001", 4),
                ("GD-LOBBY-001", 6),
            ):
                if index[module_id] != parent_index[module_id] or index[module_id].get("revision") != revision:
                    raise ValidationError("return-exit pre-spec compatibility product recovery inherited contract mismatch")
            # Immutable release evidence must not pin future dynamic task wording.
            validate_dynamic_status_updated_on(
                (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            )
        elif return_exit_lobby_cancel_input_diagnostic_release:
            prefix = "return-exit lobby cancel input diagnostic"
            if manifest.get("parent_release_id") != R66:
                raise ValidationError(prefix + " parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R66}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError(prefix + " module set mismatch")
            changed = {key for key in index if index[key] != parent_index[key]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError(prefix + " must change exactly one module")
            current_module = index["ENG-RUN-VALIDATION-001"]
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            if (
                parent_module.get("revision") != 23 or current_module.get("revision") != 24
                or any(current_module.get(key) != parent_module.get(key)
                       for key in ("module_id", "title", "domain", "dependencies", "related"))
            ):
                raise ValidationError(prefix + " module inheritance mismatch")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError(prefix + " plan module mismatch")
            recovery = plan.get("return_exit_lobby_cancel_input_diagnostic")
            recovery_digest = hashlib.sha256(
                json.dumps(recovery, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
            ).hexdigest()
            if recovery_digest != R67_CONTRACT_SHA256:
                raise ValidationError(prefix + " contract mismatch")
            if manifest.get("cutover_parent_commit") != "d528cb01e857699a8b6cb931c7358bbcca97de9b":
                raise ValidationError(prefix + " baseline mismatch")
            parent_plan = read_json(repo / parent_manifest["fixed_inputs"]["task_order_plan"]["path"])
            expected_plan = dict(parent_plan)
            expected_plan.update({
                "release_id": R67, "parent_release_id": R66,
                "cutover_parent_commit": manifest["cutover_parent_commit"],
                "module_count": 34, "changed_modules": ["ENG-RUN-VALIDATION-001"],
                "unchanged_module_count": 33,
                "return_exit_lobby_cancel_input_diagnostic": recovery,
            })
            if plan != expected_plan:
                raise ValidationError(prefix + " inherited plan mismatch")
            # Pin the entire approved revision, not only isolated words that a negation can preserve.
            if digest(doc_root / current_module["path"]) != R67_MODULE_SHA256:
                raise ValidationError(prefix + " semantic module mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_lobby_cancel_input_diagnostic_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-DIAGNOSTIC-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_lobby_cancel_input_diagnostic_contract"
                or {key: evidence.get(key) for key in recovery} != recovery
            ):
                raise ValidationError(prefix + " evidence mismatch")
            source_paths = {
                "review": "docs/reviews/ch01_return_exit_lobby_cancel_input_diagnostic_contract_01/design_review.md",
                "user_approval": "docs/reviews/ch01_return_exit_lobby_cancel_input_diagnostic_contract_01/user_approval.md",
                "architecture_review": "docs/reviews/ch01_return_exit_lobby_cancel_input_diagnostic_contract_01/read_only_validation_architecture_review.md",
                "predecessor_task": "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-02/task.json",
                "predecessor_stop": "docs/validation/ch01_return_exit_first_version_pre_spec_compatibility_product_recovery_02/product_validation_stop_report.md",
            }
            for label, relative in source_paths.items():
                source = repo / relative
                if (
                    evidence.get(label + "_path") != relative or source.is_symlink()
                    or not source.is_file() or digest(source) != evidence.get(label + "_sha256")
                ):
                    raise ValidationError(prefix + " " + label + " evidence hash mismatch")
            # Historical fixed evidence is copied, never rewritten to fit the new route.
            for key, old in parent_manifest["fixed_inputs"].items():
                if key not in {"task_order_plan", "catalog"} and (
                    digest(repo / fixed_inputs[key]["path"]) != old["sha256"]
                ):
                    raise ValidationError(prefix + " inherited evidence drift")
            validate_dynamic_status_updated_on(
                (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            )
        elif return_exit_lobby_cancel_qualification_viewport_signal_recovery_release:
            prefix = "return-exit lobby cancel qualification viewport signal recovery"
            if manifest.get("parent_release_id") != R67:
                raise ValidationError(prefix + " parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R67}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError(prefix + " module set mismatch")
            changed = {key for key in index if index[key] != parent_index[key]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError(prefix + " must change exactly one module")
            current_module = index["ENG-RUN-VALIDATION-001"]
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            if (
                parent_module.get("revision") != 24 or current_module.get("revision") != 25
                or any(current_module.get(key) != parent_module.get(key)
                       for key in ("module_id", "title", "domain", "dependencies", "related"))
            ):
                raise ValidationError(prefix + " module inheritance mismatch")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError(prefix + " plan module mismatch")
            recovery = plan.get("return_exit_lobby_cancel_qualification_viewport_signal_recovery")
            recovery_digest = hashlib.sha256(
                json.dumps(recovery, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
            ).hexdigest()
            if recovery_digest != R68_CONTRACT_SHA256:
                raise ValidationError(prefix + " contract mismatch")
            if manifest.get("cutover_parent_commit") != "3cd46818185b2f5ad658291a4d256aaef0ff724d":
                raise ValidationError(prefix + " baseline mismatch")
            parent_plan = read_json(repo / parent_manifest["fixed_inputs"]["task_order_plan"]["path"])
            expected_plan = dict(parent_plan)
            expected_plan.update({
                "release_id": R68, "parent_release_id": R67,
                "cutover_parent_commit": manifest["cutover_parent_commit"],
                "module_count": 34, "changed_modules": ["ENG-RUN-VALIDATION-001"],
                "unchanged_module_count": 33,
                "return_exit_lobby_cancel_qualification_viewport_signal_recovery": recovery,
            })
            if plan != expected_plan:
                raise ValidationError(prefix + " inherited plan mismatch")
            # Pin the entire approved revision, not only isolated words that a negation can preserve.
            if digest(doc_root / current_module["path"]) != R68_MODULE_SHA256:
                raise ValidationError(prefix + " semantic module mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_lobby_cancel_qualification_viewport_signal_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-LOBBY-CANCEL-QUALIFICATION-VIEWPORT-SIGNAL-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_lobby_cancel_qualification_viewport_signal_recovery_contract"
                or {key: evidence.get(key) for key in recovery} != recovery
            ):
                raise ValidationError(prefix + " evidence mismatch")
            source_paths = {
                "review": "docs/reviews/ch01_return_exit_lobby_cancel_qualification_viewport_signal_recovery_contract_01/design_review.md",
                "user_approval": "docs/reviews/ch01_return_exit_lobby_cancel_qualification_viewport_signal_recovery_contract_01/user_approval.md",
                "architecture_review": "docs/reviews/ch01_return_exit_lobby_cancel_qualification_viewport_signal_recovery_contract_01/read_only_validation_architecture_review.md",
                "predecessor_task": "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-01/task.json",
                "predecessor_stop": "docs/validation/ch01_return_exit_lobby_cancel_input_observer_qualification_01/qualification_stop_summary.md",
            }
            for label, relative in source_paths.items():
                source = repo / relative
                if (
                    evidence.get(label + "_path") != relative or source.is_symlink()
                    or not source.is_file() or digest(source) != evidence.get(label + "_sha256")
                ):
                    raise ValidationError(prefix + " " + label + " evidence hash mismatch")
            # Historical fixed evidence is copied, never rewritten to fit the new route.
            for key, old in parent_manifest["fixed_inputs"].items():
                if key not in {"task_order_plan", "catalog"} and (
                    digest(repo / fixed_inputs[key]["path"]) != old["sha256"]
                ):
                    raise ValidationError(prefix + " inherited evidence drift")
            validate_dynamic_status_updated_on(
                (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            )
        elif return_exit_embedded_window_input_chain_recovery_release:
            prefix = "return-exit embedded window input chain recovery"
            if manifest.get("parent_release_id") != R68:
                raise ValidationError(prefix + " parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R68}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError(prefix + " module set mismatch")
            changed = {key for key in index if index[key] != parent_index[key]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError(prefix + " must change exactly one module")
            current_module = index["ENG-RUN-VALIDATION-001"]
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            if (
                parent_module.get("revision") != 25 or current_module.get("revision") != 26
                or any(current_module.get(key) != parent_module.get(key)
                       for key in ("module_id", "title", "domain", "dependencies", "related"))
            ):
                raise ValidationError(prefix + " module inheritance mismatch")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError(prefix + " plan module mismatch")
            recovery = plan.get("return_exit_embedded_window_input_chain_recovery")
            recovery_digest = hashlib.sha256(
                json.dumps(recovery, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
            ).hexdigest()
            if recovery_digest != R69_CONTRACT_SHA256:
                raise ValidationError(prefix + " contract mismatch")
            if manifest.get("cutover_parent_commit") != "4da969d6aaff9071945b958e0e7d2863eb9cd1ae":
                raise ValidationError(prefix + " baseline mismatch")
            parent_plan = read_json(repo / parent_manifest["fixed_inputs"]["task_order_plan"]["path"])
            expected_plan = dict(parent_plan)
            expected_plan.update({
                "release_id": R69, "parent_release_id": R68,
                "cutover_parent_commit": manifest["cutover_parent_commit"],
                "module_count": 34, "changed_modules": ["ENG-RUN-VALIDATION-001"],
                "unchanged_module_count": 33,
                "return_exit_embedded_window_input_chain_recovery": recovery,
            })
            if plan != expected_plan:
                raise ValidationError(prefix + " inherited plan mismatch")
            # Pin the entire approved revision, not only isolated words that a negation can preserve.
            if digest(doc_root / current_module["path"]) != R69_MODULE_SHA256:
                raise ValidationError(prefix + " semantic module mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_embedded_window_input_chain_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_embedded_window_input_chain_recovery_contract"
                or {key: evidence.get(key) for key in recovery} != recovery
            ):
                raise ValidationError(prefix + " evidence mismatch")
            source_paths = {
                "review": "docs/reviews/ch01_return_exit_embedded_window_input_chain_recovery_contract_01/design_review.md",
                "user_approval": "docs/reviews/ch01_return_exit_embedded_window_input_chain_recovery_contract_01/user_approval.md",
                "architecture_review": "docs/reviews/ch01_return_exit_embedded_window_input_chain_recovery_contract_01/read_only_validation_architecture_review.md",
                "predecessor_task": "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-RECOVERY-02/task.json",
                "predecessor_stop": "docs/reviews/ch01_return_exit_lobby_cancel_input_observer_qualification_recovery_02/qualification_stop.md",
            }
            for label, relative in source_paths.items():
                source = repo / relative
                if (
                    evidence.get(label + "_path") != relative or source.is_symlink()
                    or not source.is_file() or digest(source) != evidence.get(label + "_sha256")
                ):
                    raise ValidationError(prefix + " " + label + " evidence hash mismatch")
            # Historical fixed evidence is copied, never rewritten to fit the new route.
            for key, old in parent_manifest["fixed_inputs"].items():
                if key not in {"task_order_plan", "catalog"} and (
                    digest(repo / fixed_inputs[key]["path"]) != old["sha256"]
                ):
                    raise ValidationError(prefix + " inherited evidence drift")
            validate_dynamic_status_updated_on(
                (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            )
        elif return_exit_embedded_window_input_spec_chain_recovery_release:
            prefix = "return-exit embedded window input spec chain recovery"
            if manifest.get("parent_release_id") != R69:
                raise ValidationError(prefix + " parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R69}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError(prefix + " module set mismatch")
            changed = {key for key in index if index[key] != parent_index[key]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError(prefix + " must change exactly one module")
            current_module = index["ENG-RUN-VALIDATION-001"]
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            if (
                parent_module.get("revision") != 26 or current_module.get("revision") != 27
                or any(current_module.get(key) != parent_module.get(key)
                       for key in ("module_id", "title", "domain", "dependencies", "related"))
            ):
                raise ValidationError(prefix + " module inheritance mismatch")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError(prefix + " plan module mismatch")
            recovery = plan.get("return_exit_embedded_window_input_spec_chain_recovery")
            recovery_digest = hashlib.sha256(
                json.dumps(recovery, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
            ).hexdigest()
            if recovery_digest != R70_CONTRACT_SHA256:
                raise ValidationError(prefix + " contract mismatch")
            if manifest.get("cutover_parent_commit") != "b27b8d6ca22c07604e2f33e457fc8d345917f268":
                raise ValidationError(prefix + " baseline mismatch")
            parent_plan = read_json(repo / parent_manifest["fixed_inputs"]["task_order_plan"]["path"])
            expected_plan = dict(parent_plan)
            expected_plan.update({
                "release_id": R70, "parent_release_id": R69,
                "cutover_parent_commit": manifest["cutover_parent_commit"],
                "module_count": 34, "changed_modules": ["ENG-RUN-VALIDATION-001"],
                "unchanged_module_count": 33,
                "return_exit_embedded_window_input_spec_chain_recovery": recovery,
            })
            if plan != expected_plan:
                raise ValidationError(prefix + " inherited plan mismatch")
            if digest(doc_root / current_module["path"]) != R70_MODULE_SHA256:
                raise ValidationError(prefix + " semantic module mismatch")
            evidence = read_json(repo / fixed_inputs["return_exit_embedded_window_input_spec_chain_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-SPEC-CHAIN-RECOVERY-CONTRACT-01"
                or evidence.get("evidence_kind") != "user_approved_return_exit_embedded_window_input_spec_chain_recovery_contract"
                or {key: evidence.get(key) for key in recovery} != recovery
            ):
                raise ValidationError(prefix + " evidence mismatch")
            source_paths = {
                "review": "docs/reviews/ch01_return_exit_embedded_window_input_spec_chain_recovery_contract_01/design_review.md",
                "user_approval": "docs/reviews/ch01_return_exit_embedded_window_input_spec_chain_recovery_contract_01/user_approval.md",
                "architecture_review": "docs/reviews/ch01_return_exit_embedded_window_input_spec_chain_recovery_contract_01/read_only_validation_architecture_review.md",
                "predecessor_task": "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-QUALIFICATION-01/task.json",
                "predecessor_stop": "docs/reviews/ch01_return_exit_embedded_window_input_chain_qualification_01/preflight_stop.md",
            }
            for label, relative in source_paths.items():
                source = repo / relative
                if (
                    evidence.get(label + "_path") != relative or source.is_symlink()
                    or not source.is_file() or digest(source) != evidence.get(label + "_sha256")
                ):
                    raise ValidationError(prefix + " " + label + " evidence hash mismatch")
            for key, old in parent_manifest["fixed_inputs"].items():
                if key not in {"task_order_plan", "catalog"} and digest(repo / fixed_inputs[key]["path"]) != old["sha256"]:
                    raise ValidationError(prefix + " inherited evidence drift")
            validate_dynamic_status_updated_on(
                (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            )
        elif canonical_baseline_hygiene_recovery_release:
            prefix = "canonical baseline hygiene recovery"
            if manifest.get("parent_release_id") != R70:
                raise ValidationError(prefix + " parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R70}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError(prefix + " module set mismatch")
            changed = {key for key in index if index[key] != parent_index[key]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError(prefix + " must change exactly one module")
            current_module = index["ENG-RUN-VALIDATION-001"]
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            if (
                parent_module.get("revision") != 27 or current_module.get("revision") != 28
                or any(current_module.get(key) != parent_module.get(key)
                       for key in ("module_id", "title", "domain", "dependencies", "related"))
            ):
                raise ValidationError(prefix + " module inheritance mismatch")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError(prefix + " plan module mismatch")
            recovery = plan.get("canonical_baseline_hygiene_recovery")
            recovery_digest = hashlib.sha256(
                json.dumps(recovery, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
            ).hexdigest()
            if recovery_digest != R71_CONTRACT_SHA256:
                raise ValidationError(prefix + " contract mismatch")
            if manifest.get("cutover_parent_commit") != "56a374a22d2f3aeea921741dd9ea4fa2abd000c7":
                raise ValidationError(prefix + " baseline mismatch")
            parent_plan = read_json(repo / parent_manifest["fixed_inputs"]["task_order_plan"]["path"])
            expected_plan = dict(parent_plan)
            expected_plan.update({
                "release_id": R71,
                "parent_release_id": R70,
                "cutover_parent_commit": manifest["cutover_parent_commit"],
                "module_count": 34,
                "changed_modules": ["ENG-RUN-VALIDATION-001"],
                "unchanged_module_count": 33,
                "canonical_baseline_hygiene_recovery": recovery,
            })
            if plan != expected_plan:
                raise ValidationError(prefix + " inherited plan mismatch")
            if digest(doc_root / current_module["path"]) != R71_MODULE_SHA256:
                raise ValidationError(prefix + " semantic module mismatch")
            evidence = read_json(repo / fixed_inputs["canonical_baseline_hygiene_recovery_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "GOV-CANONICAL-BASELINE-HYGIENE-RECOVERY-01"
                or evidence.get("evidence_kind") != "canonical_baseline_hygiene_recovery"
                or {key: evidence.get(key) for key in recovery} != recovery
            ):
                raise ValidationError(prefix + " evidence mismatch")
            source_paths = {
                "dispatch": "docs/reviews/gov_canonical_baseline_hygiene_recovery_01/dispatch.md",
            }
            for label, relative in source_paths.items():
                source = repo / relative
                if (
                    evidence.get(label + "_path") != relative or source.is_symlink()
                    or not source.is_file() or digest(source) != evidence.get(label + "_sha256")
                ):
                    raise ValidationError(prefix + " " + label + " evidence hash mismatch")
            for key, old in parent_manifest["fixed_inputs"].items():
                if key not in {"task_order_plan", "catalog"} and digest(repo / fixed_inputs[key]["path"]) != old["sha256"]:
                    raise ValidationError(prefix + " inherited evidence drift")
            validate_dynamic_status_updated_on(
                (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            )
        elif authorized_internal_progression_release:
            prefix = "authorized internal progression"
            if manifest.get("parent_release_id") != R72:
                raise ValidationError(prefix + " parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R72}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError(prefix + " module set mismatch")
            changed = {key for key in index if index[key] != parent_index[key]}
            if changed != {"GOV-CLOSEOUT-001"}:
                raise ValidationError(prefix + " must change exactly one module")
            current_module = index["GOV-CLOSEOUT-001"]
            parent_module = parent_index["GOV-CLOSEOUT-001"]
            if (
                parent_module.get("revision") != 6 or current_module.get("revision") != 7
                or any(current_module.get(key) != parent_module.get(key)
                       for key in ("module_id", "title", "domain", "dependencies", "related"))
            ):
                raise ValidationError(prefix + " module inheritance mismatch")
            contract = plan.get("authorized_internal_progression")
            contract_digest = hashlib.sha256(
                json.dumps(contract, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
            ).hexdigest()
            if contract_digest != R73_CONTRACT_SHA256:
                raise ValidationError(prefix + " contract mismatch")
            if manifest.get("cutover_parent_commit") != "dfac7adb49c7f876c2354bdb111760d23727d750":
                raise ValidationError(prefix + " baseline mismatch")
            parent_plan = read_json(repo / parent_manifest["fixed_inputs"]["task_order_plan"]["path"])
            expected_plan = dict(parent_plan)
            expected_plan.update({
                "release_id": R73,
                "parent_release_id": R72,
                "cutover_parent_commit": manifest["cutover_parent_commit"],
                "module_count": 34,
                "changed_modules": ["GOV-CLOSEOUT-001"],
                "unchanged_module_count": 33,
                "authorized_internal_progression": contract,
            })
            if plan != expected_plan:
                raise ValidationError(prefix + " inherited plan mismatch")
            if digest(doc_root / current_module["path"]) != R73_MODULE_SHA256:
                raise ValidationError(prefix + " semantic module mismatch")
            evidence = read_json(repo / fixed_inputs["authorized_internal_progression_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "GOV-AUTHORIZED-INTERNAL-PROGRESSION-USER-DECISION-GATE-01"
                or evidence.get("evidence_kind") != "user_authorized_planning_reviewed_authorized_internal_progression"
                or {key: evidence.get(key) for key in contract} != contract
            ):
                raise ValidationError(prefix + " evidence mismatch")
            review_path = "docs/reviews/gov_authorized_internal_progression_01/README.md"
            review = repo / review_path
            if (
                evidence.get("review_path") != review_path
                or review.is_symlink() or not review.is_file()
                or digest(review) != evidence.get("review_sha256")
            ):
                raise ValidationError(prefix + " review evidence hash mismatch")
            for key, old in parent_manifest["fixed_inputs"].items():
                if key not in {"task_order_plan", "catalog"} and digest(repo / fixed_inputs[key]["path"]) != old["sha256"]:
                    raise ValidationError(prefix + " inherited evidence drift")
            validate_dynamic_status_updated_on(
                (repo / "项目通用资料/项目记忆/当前状态.md").read_text(encoding="utf-8")
            )
        elif codex_gpt6_model_routing_release:
            prefix = "codex gpt6 model routing"
            if manifest.get("parent_release_id") != R71:
                raise ValidationError(prefix + " parent mismatch")
            parent_manifest = read_json(doc_root / f"releases/{R71}.json")
            parent_index = unique(parent_manifest.get("modules", []), "module_id", "parent module_id")
            if set(index) != set(parent_index):
                raise ValidationError(prefix + " module set mismatch")
            changed = {key for key in index if index[key] != parent_index[key]}
            if changed != {"ENG-RUN-VALIDATION-001"}:
                raise ValidationError(prefix + " must change exactly one module")
            current_module = index["ENG-RUN-VALIDATION-001"]
            parent_module = parent_index["ENG-RUN-VALIDATION-001"]
            if (
                parent_module.get("revision") != 28 or current_module.get("revision") != 29
                or any(current_module.get(key) != parent_module.get(key)
                       for key in ("module_id", "title", "domain", "dependencies", "related"))
            ):
                raise ValidationError(prefix + " module inheritance mismatch")
            if plan.get("changed_modules") != ["ENG-RUN-VALIDATION-001"] or plan.get("unchanged_module_count") != 33:
                raise ValidationError(prefix + " plan module mismatch")
            routing = plan.get("codex_gpt6_model_routing")
            routing_digest = hashlib.sha256(
                json.dumps(routing, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
            ).hexdigest()
            if routing_digest != R72_CONTRACT_SHA256:
                raise ValidationError(prefix + " contract mismatch")
            if manifest.get("cutover_parent_commit") != "554becd2f99fde97516765507e5a7de0fbe9cc36":
                raise ValidationError(prefix + " baseline mismatch")
            parent_plan = read_json(repo / parent_manifest["fixed_inputs"]["task_order_plan"]["path"])
            expected_plan = dict(parent_plan)
            expected_plan.update({
                "release_id": R72,
                "parent_release_id": R71,
                "cutover_parent_commit": manifest["cutover_parent_commit"],
                "module_count": 34,
                "changed_modules": ["ENG-RUN-VALIDATION-001"],
                "unchanged_module_count": 33,
                "codex_gpt6_model_routing": routing,
            })
            if plan != expected_plan:
                raise ValidationError(prefix + " inherited plan mismatch")
            if digest(doc_root / current_module["path"]) != R72_MODULE_SHA256:
                raise ValidationError(prefix + " semantic module mismatch")
            evidence = read_json(repo / fixed_inputs["codex_gpt6_model_routing_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("task_id") != "GOV-CODEX-GPT6-MODEL-ROUTING-01"
                or evidence.get("evidence_kind") != "user_authorized_planning_reviewed_codex_gpt6_model_routing"
                or {key: evidence.get(key) for key in routing} != routing
            ):
                raise ValidationError(prefix + " evidence mismatch")
            review = repo / "docs/reviews/gov_codex_gpt6_model_routing_01/README.md"
            if (
                evidence.get("review_path") != "docs/reviews/gov_codex_gpt6_model_routing_01/README.md"
                or review.is_symlink() or not review.is_file()
                or digest(review) != evidence.get("review_sha256")
            ):
                raise ValidationError(prefix + " review evidence hash mismatch")
            for key, old in parent_manifest["fixed_inputs"].items():
                if key not in {"task_order_plan", "catalog"} and digest(repo / fixed_inputs[key]["path"]) != old["sha256"]:
                    raise ValidationError(prefix + " inherited evidence drift")
            expected_scope = {
                "future_new_dispatches_only": True,
                "default_recommendation": "gpt-6-sol",
                "select_by_task_shape_not_window": True,
                "r70_r27_r71_and_existing_dispatches_frozen": True,
                "window_persistent_defaults_remotely_changed": False,
                "window_roles_changed": False,
                "lifecycle_algorithm_changed": False,
                "godot_or_game_content_changed": False,
            }
            if routing.get("scope") != expected_scope:
                raise ValidationError(prefix + " scope mismatch")
            expected_models = {
                "mechanical_or_small_explicit": "gpt-6-luna",
                "ordinary_implementation": "gpt-6-sol",
                "cross_module_or_complex_validation": "gpt-6-sol",
                "architecture_unknown_cause_high_risk": "gpt-6-astra",
            }
            if {key: value.get("model") for key, value in routing.get("routing", {}).items()} != expected_models:
                raise ValidationError(prefix + " model map mismatch")
            expected_limits = {
                "maximum_reasoning_effort": "high",
                "standard_speed_fast_off": True,
                "silent_downgrade_allowed": False,
                "unavailable_model_blocks_task": True,
                "availability_source": "current_codex_interface_and_workspace_rollout",
                "remote_persistent_default_claim_allowed": False,
                "discussion_messages_apply_model_override": False,
                "formal_visual_output_uses_imagegen": True,
            }
            if routing.get("limits") != expected_limits:
                raise ValidationError(prefix + " limits mismatch")
            expected_usage = {
                "account_week_used_percent_at_start": 64,
                "hard_pause_at_used_percent": 74,
                "measurement_confidence": "account_delta_visible_conservative_upper_bound",
                "task_exact_attribution_claimed": False,
            }
            if routing.get("usage_gate") != expected_usage:
                raise ValidationError(prefix + " usage gate mismatch")
        if (
            plan.get("dynamic_records_in_manifest") is not False
            or plan.get("frozen_compat_imported_tasks") != 0
            or plan.get("ordering") != expected_ordering
        ):
            raise ValidationError("task-order plan contract mismatch")
        forbidden_fragments = (
            "/任务生命周期/tasks/", "/任务生命周期/active-index.json",
            "/任务生命周期/terminal-index.json", "/项目记忆/待办.md",
            "/项目记忆/执行回传记录.md",
        )
        for fixed_item in fixed_inputs.values():
            fixed_path = "/" + str(fixed_item.get("path", ""))
            if any(fragment in fixed_path for fragment in forbidden_fragments):
                raise ValidationError("immutable manifest references dynamic task data")
        task_schema = read_json(repo / fixed_inputs["task_record_schema"]["path"])
        if (
            task_schema.get("properties", {}).get("schema_version", {}).get("const") != 1
            or task_schema.get("additionalProperties") is not False
        ):
            raise ValidationError("frozen task schema contract mismatch")
        tools = read_json(repo / fixed_inputs["task_record_tools"]["path"])
        if (
            tools.get("authority") != "immutable_tool_hash_contract"
            or tools.get("sort_authority") != "append_order_only"
            or tools.get("recorded_at_role") != "display_only"
            or tools.get("formal_cli_allows_recorded_at") is not False
        ):
            raise ValidationError("task tool contract mismatch")
        tool_items = tools.get("tools", [])
        if not isinstance(tool_items, list) or len(tool_items) != 4:
            raise ValidationError("task tool contract count mismatch")
        for tool in tool_items:
            tool_path = repo / str(tool.get("path", ""))
            if not tool_path.is_file() or digest(tool_path) != tool.get("sha256"):
                raise ValidationError("task tool hash mismatch")
        if source_coverage_release or lobby_design_release or lobby_navigation_release or tower_meta_release or tower_meta_storage_release or tower_choice_tooltip_release or hero_contract_release:
            coverage_schema = read_json(repo / fixed_inputs["design_source_coverage_schema"]["path"])
            if (
                coverage_schema.get("schema_version") != 1
                or coverage_schema.get("authority") != "machine_discovered_candidate_sources_and_exact_section_dispositions"
                or coverage_schema.get("source_discovery", {}).get("manual_source_allowlist_forbidden") is not True
                or coverage_schema.get("section_disposition", {}).get("every_included_section_exactly_once") is not True
                or coverage_schema.get("scope", {}).get("future_tasks_only") is not True
            ):
                raise ValidationError("design-source coverage schema mismatch")
            coverage_tools = read_json(repo / fixed_inputs["design_source_coverage_tools"]["path"])
            coverage_tool_items = coverage_tools.get("tools", [])
            if (
                coverage_tools.get("schema_version") != 1
                or coverage_tools.get("authority") != "immutable_source_coverage_tool_hash_contract"
                or not isinstance(coverage_tool_items, list)
                or len(coverage_tool_items) != 2
            ):
                raise ValidationError("design-source coverage tool contract mismatch")
            for tool in coverage_tool_items:
                tool_path = repo / str(tool.get("path", ""))
                if not tool_path.is_file() or digest(tool_path) != tool.get("sha256"):
                    raise ValidationError("design-source coverage tool hash mismatch")
            evidence = read_json(repo / fixed_inputs["r30_source_coverage_evidence"]["path"])
            if (
                evidence.get("schema_version") != 1
                or evidence.get("evidence_kind") != "legacy_recovery_structural_evidence_only"
                or evidence.get("release_id") != "CH01-R30-LEGACY-DESIGN-RECOVERY-01"
                or evidence.get("declared_source_count") != 11
                or evidence.get("matrix_row_count") != 181
                or len(evidence.get("sources", [])) != 11
                or evidence.get("future_manual_allowlist") is not False
                or evidence.get("machine_discovery_proof") is not False
                or evidence.get("grouped_rows_are_future_section_schema") is not False
            ):
                raise ValidationError("R30 source coverage evidence boundary mismatch")
            for key in ("readme", "matrix"):
                evidence_path = repo / str(evidence.get(f"{key}_path", ""))
                if not evidence_path.is_file() or digest(evidence_path) != evidence.get(f"{key}_sha256"):
                    raise ValidationError("R30 source coverage evidence hash mismatch")
        if lobby_design_release or lobby_navigation_release or tower_meta_release or tower_meta_storage_release or tower_choice_tooltip_release or hero_contract_release:
            source_plan_path = repo / fixed_inputs["lobby_source_plan"]["path"]
            source_inventory_path = repo / fixed_inputs["lobby_source_inventory"]["path"]
            source_dispositions_path = repo / fixed_inputs["lobby_section_dispositions"]["path"]
            if selected == current:
                try:
                    coverage_result = validate_coverage(repo, source_plan_path, source_inventory_path, source_dispositions_path)
                except CoverageError as error:
                    raise ValidationError(f"lobby source coverage invalid: {error}") from error
            else:
                coverage_result = {"coverage_percent": 100}
            source_plan = read_json(source_plan_path)
            expected_exclusions = [
                {"glob": "r0002.md", "basis": "旧不可变修订；大厅迁移以R31实际发布的r0003为唯一来源"},
            ]
            if tower_meta_release or tower_meta_storage_release or tower_choice_tooltip_release or hero_contract_release:
                expected_exclusions.append(
                    {
                        "glob": "r0004.md",
                        "basis": (
                            "R34已发布修订；来源处置仍以其父修订r0003为候选来源"
                            if hero_contract_release
                            else "R34当前目标修订；来源处置仍以其父修订r0003为候选来源"
                        ),
                    }
                )
            if hero_contract_release:
                expected_exclusions.append(
                    {"glob": "r0005.md", "basis": "R37当前目标修订；来源处置仍以其首次迁移来源r0003为候选来源"}
                )
            if source_plan.get("discovery_roots") != [{
                "path": "项目通用资料/正式文档/domains/gd/GD-FUTURE-001",
                "extensions": [".md"],
                "exclude_rules": expected_exclusions,
            }]:
                raise ValidationError("lobby source discovery root mismatch")
            inventory = read_json(source_inventory_path)
            included = [item for item in inventory.get("sources", []) if item.get("included")]
            if (
                coverage_result.get("coverage_percent") != 100
                or len(included) != 1
                or included[0].get("path") != "项目通用资料/正式文档/domains/gd/GD-FUTURE-001/r0003.md"
            ):
                raise ValidationError("lobby source inventory mismatch")
            lobby_sections = {
                section.get("section_id") for section in included[0].get("sections", [])
                if section.get("title") == "14.2 Lobby（大厅）已确认的当前设计边界"
            }
            rows = read_json(source_dispositions_path).get("dispositions", [])
            lobby_rows = [row for row in rows if row.get("section_id") in lobby_sections]
            if (
                len(lobby_sections) != 1
                or len(lobby_rows) != 1
                or lobby_rows[0].get("action") != "migrate_to_module"
                or lobby_rows[0].get("target") != (
                    "module:GD-LOBBY-001@r1" if lobby_design_release
                    else "module:GD-LOBBY-001@r2" if lobby_navigation_release
                    else "module:GD-LOBBY-001@r4" if hero_contract_release
                    else "module:GD-LOBBY-001@r3"
                )
                or any(
                    row.get("target") != (
                        "module:GD-FUTURE-001@r5" if hero_contract_release
                        else "module:GD-FUTURE-001@r4" if tower_meta_release or tower_meta_storage_release or tower_choice_tooltip_release
                        else "module:GD-FUTURE-001@r3"
                    )
                    for row in rows if row.get("section_id") not in lobby_sections
                )
            ):
                raise ValidationError("lobby section disposition routing mismatch")
    frozen_catalog = read_json(repo / fixed_inputs["catalog"]["path"])
    frozen_index = unique(frozen_catalog.get("modules", []), "module_id", "frozen catalog module_id")
    if set(frozen_index) != set(index):
        raise ValidationError("frozen catalog/manifest module set mismatch")
    for module_id in index:
        fields = ("title", "domain", "revision", "path", "sha256", "git_blob", "dependencies", "related")
        if any(frozen_index[module_id].get(field) != index[module_id].get(field) for field in fields):
            raise ValidationError(f"frozen catalog/manifest mismatch: {module_id}")

    disposal = read_json(repo / fixed_inputs["dynamic_dispositions"]["path"])
    rows = disposal.get("dispositions", [])
    if disposal.get("candidate_count") != 78 or len(rows) != 78:
        raise ValidationError("dynamic disposition coverage is not 78/78")
    keys = [(row.get("module_id"), row.get("shadow_line")) for row in rows]
    if len(keys) != len(set(keys)):
        raise ValidationError("duplicate dynamic disposition key")
    allowed_actions = {"retain_stable", "split", "move_current_status", "move_asset_index", "move_task_evidence", "move_manifest_history", "replace_with_dependency"}
    if any(row.get("action") not in allowed_actions or not row.get("reason") or not str(row.get("target", "")).strip() for row in rows):
        raise ValidationError("invalid or unexplained dynamic disposition")
    for row in rows:
        resolve_disposition_target(repo, str(row["target"]), index, releases)

    shadow_manifest = read_json(doc_root / "releases/CH01-R26-SHADOW-01.json")
    if shadow_manifest.get("authority") != "none_shadow_only":
        raise ValidationError("shadow release authority changed")
    for item in shadow_manifest.get("modules", []):
        path = doc_root / item["path"]
        if not path.is_file() or digest(path) != item["sha256"]:
            raise ValidationError(f"shadow module changed: {item['module_id']}")
    for source in shadow_manifest.get("source_docx", []):
        path = repo / source["path"]
        if not path.is_file() or digest(path) != source["sha256"]:
            raise ValidationError(f"frozen source DOCX changed: {source['path']}")

    if _validate_all_published is None:
        _validate_all_published = release_id is None
    if _validate_all_published:
        for other_id in sorted(set(releases) - {selected}):
            validate_release(repo, other_id, allow_shadow, _validate_all_published=False)

    published_identities: dict[tuple[str, int], str] = {}
    revisions: dict[str, set[int]] = {}
    hashes_by_module: dict[str, dict[int, str]] = {}
    for release_id in sorted(releases):
        release = read_json(repo / releases[release_id]["path"])
        for item in release.get("modules", []):
            identity = (item.get("module_id"), item.get("revision"))
            item_hash = item.get("sha256")
            if identity in published_identities and published_identities[identity] != item_hash:
                raise ValidationError(f"same module revision has different hash: {identity}")
            published_identities[identity] = item_hash
            module_id = str(item.get("module_id"))
            revision = int(item.get("revision"))
            revisions.setdefault(module_id, set()).add(revision)
            hashes_by_module.setdefault(module_id, {})[revision] = str(item_hash)
    for module_id, values in revisions.items():
        if values and values != set(range(min(values), max(values) + 1)):
            raise ValidationError(f"revision gap: {module_id}: {sorted(values)}")
        ordered = sorted(hashes_by_module[module_id].items())
        for (_, previous_hash), (revision, item_hash) in zip(ordered, ordered[1:]):
            if previous_hash == item_hash:
                raise ValidationError(f"revision increased without content hash change: {module_id}@{revision}")

    return {"release_id": selected, "module_count": len(index), "disposition_count": len(rows), "dependency_order": order}


def resolve(repo: Path, requested: list[tuple[str, str]], release_id: str | None = None) -> dict:
    validation = validate_release(repo, release_id)
    selected = validation["release_id"]
    manifest = read_json(repo / DOC_ROOT_REL / f"releases/{selected}.json")
    index = unique(manifest["modules"], "module_id", "module_id")
    ids = [item[0] for item in requested]
    if len(ids) != len(set(ids)):
        raise ValidationError("duplicate requested module ids")
    unknown = sorted(set(ids) - set(index))
    if unknown:
        raise ValidationError(f"unknown module ids: {unknown}")
    current = read_current(repo / DOC_ROOT_REL)
    if selected == current:
        catalog = read_json(repo / DOC_ROOT_REL / "catalog/module-catalog.json")
        catalog_index = unique(catalog.get("modules", []), "module_id", "catalog module_id")
        deprecated = [module_id for module_id in ids if catalog_index[module_id].get("status") == "deprecated"]
        if deprecated:
            successors = {module_id: catalog_index[module_id].get("successors", []) for module_id in deprecated}
            raise ValidationError(f"deprecated module ids require successor selection: {successors}")
    for module_id, title in requested:
        if index[module_id]["title"] != title:
            raise ValidationError(f"module title mismatch: {module_id}")
    closure: set[str] = set()

    def add(module_id: str) -> None:
        if module_id in closure:
            return
        for dependency in index[module_id]["dependencies"]:
            add(dependency)
        closure.add(module_id)

    for module_id in ids:
        add(module_id)
    order = [module_id for module_id in dependency_order(index) if module_id in closure]
    return {
        "release_id": selected,
        "requested": [{"module_id": module_id, "title": title} for module_id, title in requested],
        "load": [{key: index[module_id][key] for key in ("module_id", "title", "revision", "path", "sha256")} for module_id in order],
        "related_not_loaded": {module_id: index[module_id]["related"] for module_id in ids},
    }


def resolve_legacy(repo: Path, source: str, section: str, release_id: str | None = None) -> dict:
    validation = validate_release(repo, release_id)
    manifest = read_json(repo / DOC_ROOT_REL / f"releases/{validation['release_id']}.json")
    mapping = read_json(repo / manifest["fixed_inputs"]["legacy_mapping"]["path"])
    matches = [row for row in mapping.get("sections", []) if row.get("source") == source and row.get("section") == section]
    if len(matches) != 1:
        raise ValidationError(f"legacy reference expected one mapping, found {len(matches)}")
    match = matches[0]
    if match["target"] == "DYNAMIC-CURRENT":
        target = {"layer": "dynamic", "path": "项目通用资料/项目记忆/当前状态.md"}
    else:
        index = unique(manifest["modules"], "module_id", "module_id")
        if match["target"] not in index:
            raise ValidationError("legacy mapping target absent from release")
        module = index[match["target"]]
        target = {key: module[key] for key in ("module_id", "title", "revision", "path", "sha256")}
    return {"release_id": validation["release_id"], "source": source, "section": section, "target": target}


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", required=True, type=Path)
    parser.add_argument("--release")
    parser.add_argument("--resolve", nargs=2, action="append", metavar=("MODULE_ID", "CHINESE_TITLE"))
    parser.add_argument("--legacy-ref", nargs=2, metavar=("SOURCE", "SECTION"))
    args = parser.parse_args()
    try:
        repo = args.repo.resolve()
        if args.resolve and args.legacy_ref:
            raise ValidationError("choose resolve or legacy-ref")
        if args.resolve:
            result = resolve(repo, [tuple(item) for item in args.resolve], args.release)
        elif args.legacy_ref:
            result = resolve_legacy(repo, args.legacy_ref[0], args.legacy_ref[1], args.release)
        else:
            result = validate_release(repo, args.release)
    except (ValidationError, OSError, KeyError, TypeError) as error:
        print(f"FAIL: {error}", file=sys.stderr)
        return 1
    print(json.dumps({"result": "PASS", **result}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

