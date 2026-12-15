#!/usr/bin/env python3
"""Release regressions for R49 D4A mouse player-reachability contract."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from release_test_support import strip_r50
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R49-ROGUE-STATUS-D4A-MOUSE-PLAYER-REACHABILITY-01"
PARENT = "CH01-R48-ROGUE-STATUS-D3-CONTRACT-HARDENING-01"
CHANGED = {
    "GD-ROGUE-STATUS-001",
    "GD-RUN-FLOW-001",
    "ENG-ARCH-001",
    "ENG-STATUS-001",
    "ENG-RUN-VALIDATION-001",
}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class RogueStatusD4AMousePlayerReachabilityReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="rogue-status-d4a-mouse-player-reachability-")
        self.repo = Path(self.temp.name)
        for relative in (
            "项目通用资料/正式文档",
            "项目通用资料/正式文档gpt+codex",
            "tools/task_records",
            "tools/canonical_docs",
            "docs/reviews",
        ):
            shutil.copytree(self.source / relative, self.repo / relative)
        lifecycle = self.repo / "项目通用资料/项目记忆/任务生命周期"
        lifecycle.mkdir(parents=True)
        shutil.copy2(self.source / "项目通用资料/项目记忆/任务生命周期/legacy-compat.json", lifecycle / "legacy-compat.json")
        shutil.copytree(self.source / "项目通用资料/项目记忆/任务生命周期/compat", lifecycle / "compat")
        for relative in (
            "AGENTS.md",
            "项目通用资料/项目记忆/当前状态.md",
            "项目通用资料/项目记忆/资源包状态索引.md",
            "项目通用资料/项目记忆/系统化开发执行口径.md",
            "项目通用资料/项目记忆/历史/执行回传/2026-07.md",
            "项目通用资料/项目记忆/历史/执行回传/2026-08.md",
            "项目通用资料/项目记忆/执行回传记录.md",
            "docs/validation/ch01_hero_skill_player_visible_feedback_implementation_01/user_acceptance.md",
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        strip_r50(self.repo)
        (self.repo / "项目通用资料/正式文档/releases/CURRENT").write_text(RELEASE + "\n", encoding="ascii")

    def tearDown(self) -> None:
        self.temp.cleanup()

    def manifest(self, release: str = RELEASE) -> dict:
        return json.loads((self.repo / f"项目通用资料/正式文档/releases/{release}.json").read_text(encoding="utf-8"))

    def rewrite_manifest(self, manifest: dict) -> None:
        path = self.repo / f"项目通用资料/正式文档/releases/{RELEASE}.json"
        path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        index_path = self.repo / "项目通用资料/正式文档/releases/release-index.json"
        index = json.loads(index_path.read_text(encoding="utf-8"))
        next(item for item in index["releases"] if item["release_id"] == RELEASE)["sha256"] = digest(path)
        index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")

    def rewrite_fixed(self, key: str, mutate) -> None:
        manifest = self.manifest()
        path = self.repo / manifest["fixed_inputs"][key]["path"]
        value = json.loads(path.read_text(encoding="utf-8"))
        mutate(value)
        path.write_text(json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        manifest["fixed_inputs"][key]["sha256"] = digest(path)
        self.rewrite_manifest(manifest)

    def assert_contract_tamper_fails(self, key: str, value: object) -> None:
        self.rewrite_fixed(
            "task_order_plan",
            lambda plan: plan["rogue_status_d4a_mouse_player_reachability"].update({key: value}),
        )
        with self.assertRaisesRegex(ValidationError, "D4A mouse player reachability boundary"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_exact_five_module_delta(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual(set(current), set(parent))
        self.assertEqual({module_id for module_id in current if current[module_id] != parent[module_id]}, CHANGED)
        self.assertEqual(current["GD-ROGUE-STATUS-001"]["revision"], 3)
        self.assertEqual(current["GD-RUN-FLOW-001"]["revision"], 6)
        self.assertEqual(current["ENG-ARCH-001"]["revision"], 8)
        self.assertEqual(current["ENG-STATUS-001"]["revision"], 6)
        self.assertEqual(current["ENG-RUN-VALIDATION-001"]["revision"], 7)

    def test_02_release_cannot_authorize_product_implementation(self) -> None:
        self.assert_contract_tamper_fails("scope", {"implementation_authorized": True})

    def test_03_scope_cannot_expand_to_lobby_or_formal_art(self) -> None:
        self.assert_contract_tamper_fails("scope", {"excluded": []})

    def test_04_input_guarantee_cannot_expand_or_change(self) -> None:
        self.assert_contract_tamper_fails("input_and_modal", {"guaranteed_input": "keyboard_and_gamepad"})

    def test_05_ui_cannot_become_authoritative(self) -> None:
        self.assert_contract_tamper_fails("input_and_modal", {"ui_is_authoritative": True})

    def test_06_player_view_fields_cannot_drift(self) -> None:
        self.assert_contract_tamper_fails("immutable_player_view", {"fields": ["phase"]})

    def test_06a_reroll_projection_cannot_leave_d2(self) -> None:
        self.assert_contract_tamper_fails(
            "immutable_player_view",
            {
                "reroll_decision_source": "ui_pool_size_inference",
                "ui_or_scene_recomputes_reroll_availability": True,
            },
        )

    def test_07_snapshot_cannot_lose_presentation_authority(self) -> None:
        self.assert_contract_tamper_fails("immutable_player_view", {"snapshot_is_execution_and_presentation_truth": False})

    def test_08_workflow_test_copy_cannot_silently_change(self) -> None:
        self.assert_contract_tamper_fails("workflow_test_copy", {"presentation_status": "final"})

    def test_09_draft_cannot_open_inside_settlement_stack(self) -> None:
        self.assert_contract_tamper_fails("safe_open_and_pause", {"opens_inside_kill_or_settlement_stack": True})

    def test_10_pause_menu_cannot_overlap_draft_modal(self) -> None:
        self.assert_contract_tamper_fails("safe_open_and_pause", {"pause_menu_and_draft_modal_can_overlap": True})

    def test_11_formal_three_status_pool_cannot_enable_reroll(self) -> None:
        self.assert_contract_tamper_fails("reroll_and_failure", {"reroll_enabled_in_formal_pool": True})

    def test_11a_formal_pool_view_cannot_hide_disabled_reason(self) -> None:
        self.assert_contract_tamper_fails(
            "reroll_and_failure",
            {"formal_pool_view": {"reroll_enabled": False, "reroll_disabled_reason": ""}},
        )

    def test_11b_six_status_fixture_must_expose_enabled_then_exhausted(self) -> None:
        self.assert_contract_tamper_fails(
            "reroll_and_failure",
            {
                "six_status_fixture_first_view": {
                    "reroll_enabled": False,
                    "reroll_disabled_reason": "insufficient_reroll_alternatives",
                }
            },
        )

    def test_12_ui_cannot_own_countdown(self) -> None:
        self.assert_contract_tamper_fails("active_feedback", {"ui_owns_countdown": True})

    def test_13_direct_callback_cannot_prove_player_reachability(self) -> None:
        self.assert_contract_tamper_fails("validation", {"direct_callback_or_port_or_registry_call_sufficient": True})

    def test_14_product_matrix_cannot_replace_user_acceptance(self) -> None:
        self.assert_contract_tamper_fails("validation", {"user_playtest_required_for_acceptance": False})

    def test_15_future_identity_requires_fresh_revision_one_authorization(self) -> None:
        self.assert_contract_tamper_fails("future_implementation_identity", {"authorization_revision": 0})

    def test_16_d3_history_cannot_be_reset(self) -> None:
        self.assert_contract_tamper_fails("d3_continuity", {"prior_non_convergent_attempts_preserved": 0})

    def test_17_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(
            "rogue_status_d4a_mouse_player_reachability_evidence",
            lambda evidence: evidence["scope"].update({"godot_runs": 1}),
        )
        with self.assertRaisesRegex(ValidationError, "D4A mouse player reachability evidence"):
            validate_release(self.repo)


if __name__ == "__main__":
    unittest.main()

