#!/usr/bin/env python3
"""Build immutable R49 D4A mouse player-reachability contract release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R49-ROGUE-STATUS-D4A-MOUSE-PLAYER-REACHABILITY-01"
PARENT = "CH01-R48-ROGUE-STATUS-D3-CONTRACT-HARDENING-01"
CUTOVER_PARENT = "e432e11b39528bf424277a79af104c5bb3928310"
TASK_ID = "CH01-ROGUE-STATUS-D4A-MOUSE-PLAYER-REACHABILITY-CONTRACT-01"
REVIEW_REL = "docs/reviews/gdd_rogue_status_d4a_mouse_player_reachability_01/README.md"
USER_APPROVAL_REL = "docs/reviews/gdd_rogue_status_d4a_mouse_player_reachability_01/user_approval.md"
CHANGED_MODULES = [
    "GD-ROGUE-STATUS-001",
    "GD-RUN-FLOW-001",
    "ENG-ARCH-001",
    "ENG-STATUS-001",
    "ENG-RUN-VALIDATION-001",
]


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def d4a_contract() -> dict:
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
        "GD-ROGUE-STATUS-001": (3, "domains/gd/GD-ROGUE-STATUS-001/r0003.md"),
        "GD-RUN-FLOW-001": (6, "domains/gd/GD-RUN-FLOW-001/r0006.md"),
        "ENG-ARCH-001": (8, "domains/eng/ENG-ARCH-001/r0008.md"),
        "ENG-STATUS-001": (6, "domains/eng/ENG-STATUS-001/r0006.md"),
        "ENG-RUN-VALIDATION-001": (7, "domains/eng/ENG-RUN-VALIDATION-001/r0007.md"),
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
        "GD-ROGUE-STATUS-001": ("策划设计窗口", "D4A鼠标战斗入口、临时测试文案与后续授权边界"),
        "GD-RUN-FLOW-001": ("策划设计窗口", "D4A安全延迟开放、暂停仲裁、终局优先与清理"),
        "ENG-ARCH-001": ("游戏代码设计窗口", "D4A只读视图、纯展示模态、场景仲裁与数据所有权"),
        "ENG-STATUS-001": ("游戏代码设计窗口", "D4A不可变展示事实、失败保持与生效中文字反馈"),
        "ENG-RUN-VALIDATION-001": ("游戏代码设计窗口", "D4A真实鼠标输入、双分辨率视口与一次性产品矩阵"),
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
            "exclusions": "当前产品完成度、正式美术／音频、正式平衡、持久化、用户接受与D5至D6",
            "status": "published",
            "change_type": "semantic",
        }
        seen.add(module_id)
    if seen != set(replacements):
        raise RuntimeError("target module missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = d4a_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 29,
        "rogue_status_d4a_mouse_player_reachability": contract,
    })
    write_json(plan_path, plan)

    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_rogue_status_d4a_mouse_player_reachability_contract",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        "user_approval_path": USER_APPROVAL_REL,
        "user_approval_sha256": digest(repo / USER_APPROVAL_REL),
        **contract,
    }
    evidence_name = "rogue-status-d4a-mouse-player-reachability-evidence.json"
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["rogue_status_d4a_mouse_player_reachability_evidence"] = evidence_name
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

