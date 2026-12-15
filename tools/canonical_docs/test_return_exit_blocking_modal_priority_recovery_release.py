#!/usr/bin/env python3
"""Release regressions for R63 Return/Exit blocking-modal priority recovery."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from build_return_exit_blocking_modal_priority_recovery_release import contract_path_allowed
from release_test_support import strip_r64
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R63-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-RECOVERY-01"
PARENT = "CH01-R62-RETURN-EXIT-HIT-TEST-RUNTIME-QUALIFICATION-RECOVERY-01"
CONTRACT_KEY = "return_exit_blocking_modal_priority_recovery"
EVIDENCE_KEY = "return_exit_blocking_modal_priority_recovery_evidence"
DIAGNOSTIC = "ch01_return_exit_960_hit_path_rect_observer_isolated_diagnostic_01"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ReturnExitBlockingModalPriorityRecoveryReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="return-exit-blocking-modal-priority-")
        self.repo = Path(self.temp.name)
        for relative in (
            "项目通用资料/正式文档",
            "项目通用资料/正式文档gpt+codex",
            "tools/task_records",
            "tools/canonical_docs",
            "docs/reviews",
        ):
            shutil.copytree(self.source / relative, self.repo / relative)
        files = (
            "项目通用资料/项目记忆/当前状态.md",
            "项目通用资料/项目记忆/策划中枢交接包.md",
            "项目通用资料/项目记忆/资源包状态索引.md",
            "项目通用资料/项目记忆/系统化开发执行口径.md",
            "项目通用资料/项目记忆/执行回传记录.md",
            "项目通用资料/项目记忆/任务生命周期/legacy-compat.json",
            "项目通用资料/项目记忆/任务生命周期/todo-static.md",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-960-HIT-PATH-RECT-OBSERVER-ISOLATED-DIAGNOSTIC-01/task.json",
            "AGENTS.md",
        )
        for relative in files:
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        validation_source = self.source / "docs/validation" / DIAGNOSTIC
        shutil.copytree(validation_source, self.repo / "docs/validation" / DIAGNOSTIC)
        lifecycle = self.repo / "项目通用资料/项目记忆/任务生命周期"
        shutil.copytree(self.source / "项目通用资料/项目记忆/任务生命周期/compat", lifecycle / "compat")
        strip_r64(self.repo)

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

    def assert_contract_tamper_fails(self, section: str, values: dict) -> None:
        self.rewrite_fixed("task_order_plan", lambda plan: plan[CONTRACT_KEY][section].update(values))
        with self.assertRaisesRegex(ValidationError, "blocking-modal priority recovery contract"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, _validate_all_published=False)["release_id"], RELEASE)
        self.assertEqual(self.manifest(PARENT)["release_id"], PARENT)

    def test_01_only_four_modules_change(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        expected = {"GD-RUN-FLOW-001", "GD-RESULTS-001", "ENG-ARCH-001", "ENG-RUN-VALIDATION-001"}
        self.assertEqual({key for key in current if current[key] != parent[key]}, expected)
        self.assertEqual((parent["GD-RUN-FLOW-001"]["revision"], current["GD-RUN-FLOW-001"]["revision"]), (6, 7))
        self.assertEqual((parent["GD-RESULTS-001"]["revision"], current["GD-RESULTS-001"]["revision"]), (3, 4))
        self.assertEqual((parent["ENG-ARCH-001"]["revision"], current["ENG-ARCH-001"]["revision"]), (9, 10))
        self.assertEqual((parent["ENG-RUN-VALIDATION-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (19, 20))
        self.assertEqual(sum(current[key] == parent[key] for key in current), 30)

    def test_02_r62_product_defect_fact_is_frozen(self) -> None:
        self.assert_contract_tamper_fails("r62_product_defect_fact", {
            "godot_project_process_count": 2,
            "screenshot_count": 1,
            "responsibility": "harness_defect",
            "classification_reason": "unclassified",
        })

    def test_03_old_identity_and_history_cannot_reset(self) -> None:
        self.assert_contract_tamper_fails("r62_product_defect_fact", {
            "old_identity_rerun_allowed": True,
            "new_identity_resets_history": True,
        })

    def test_04_layer_order_and_transparent_blocker_are_fixed(self) -> None:
        self.assert_contract_tamper_fails("blocking_modal_contract", {
            "layer_order": {"gameplay_hud": 10, "hero_hud": 12, "blocking_modal": 10, "test_presentation": 80},
            "root_extent": "panel_only",
            "root_mouse_filter": "MOUSE_FILTER_PASS",
            "backdrop": "dark_overlay",
        })

    def test_05_visibility_and_mutual_exclusion_are_fixed(self) -> None:
        self.assert_contract_tamper_fails("blocking_modal_contract", {
            "hidden_when": ["loading"],
            "blocking_contents_mutually_exclusive": False,
            "loading_overlay_must_release_input_before_run_ready": False,
        })

    def test_06_hero_visibility_and_player_rules_are_preserved(self) -> None:
        self.assert_contract_tamper_fails("blocking_modal_contract", {
            "hero_hud_remains_visible": False,
            "hero_hud_hidden_as_fix": True,
            "hero_data_layout_or_layer_changed": True,
        })
        self.assert_contract_tamper_fails("preserved_player_rules", {
            "pause_return_requires_confirmation": False,
            "victory_and_defeat_return_without_confirmation": False,
            "reward_save_next_level_side_effects_allowed": True,
        })

    def test_07_product_implementation_remains_offline_and_narrow(self) -> None:
        self.assert_contract_tamper_fails("product_implementation_task", {
            "hero_hud_source_changed": True,
            "validation_consumer_changed": True,
            "godot_runs": 1,
            "establishes_product_independently_verified": True,
        })

    def test_08_focused_route_cases_and_lower_input_assertions_are_fixed(self) -> None:
        self.assert_contract_tamper_fails("validation_route_task", {
            "existing_twenty_case_consumer_preserved_byte_read_only": False,
            "focused_case_ids": ["pause_return_cancel_960"],
            "focused_screenshot_count": 1,
        })
        self.assert_contract_tamper_fails("focused_validation_task", {
            "each_modal_case_must_prove_lower_hud_hero_and_world_input_blocked": False,
        })

    def test_09_focused_identity_and_budget_are_fixed(self) -> None:
        self.assert_contract_tamper_fails("focused_validation_task", {
            "acceptance_target_id": "old",
            "authorization_revision": 2,
            "fixed_case_count": 6,
            "fixed_screenshot_count": 5,
            "budget": {"godot_project_process_max": 22},
        })

    def test_10_full_matrix_identity_and_budget_are_fixed(self) -> None:
        self.assert_contract_tamper_fails("full_product_validation_task", {
            "acceptance_target_id": "old",
            "authorization_revision": 2,
            "case_count": 19,
            "screenshot_count": 7,
            "budget": {"godot_project_process_max": 21},
        })

    def test_11_serial_authorizations_and_no_auto_start_are_fixed(self) -> None:
        self.assert_contract_tamper_fails("serial_and_conclusion_boundary", {
            "tasks_strictly_serial": False,
            "separate_execution_submission_merge_and_closeout_authorizations_required": False,
            "automatic_successor_start": True,
            "focused_validation_must_close_before_full_matrix": False,
        })

    def test_12_focused_validation_cannot_establish_full_product_pass(self) -> None:
        self.assert_contract_tamper_fails("focused_validation_task", {
            "establishes_return_exit_product_independently_verified": True,
        })
        self.assert_contract_tamper_fails("serial_and_conclusion_boundary", {
            "shared_validation_core_overall_pass_established": True,
            "d4a_stop_boundary_preserved": False,
        })

    def test_13_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["blocking_modal_contract"].update({"hero_hud_hidden_as_fix": True}))
        with self.assertRaisesRegex(ValidationError, "blocking-modal priority recovery evidence"):
            validate_release(self.repo)

    def test_14_later_dynamic_status_is_not_immutable_input(self) -> None:
        status = self.repo / "项目通用资料/项目记忆/当前状态.md"
        before = status.read_bytes()
        status.write_bytes(before + b"\nR71 historical-release non-contract sentinel.\n")
        self.assertNotEqual(before, status.read_bytes())
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)

    def test_15_contract_scope_rejects_product_and_active_harness(self) -> None:
        self.assertTrue(contract_path_allowed("项目通用资料/正式文档/domains/eng/ENG-ARCH-001/r0010.md"))
        self.assertFalse(contract_path_allowed("ch01_demo_scene.gd"))
        self.assertFalse(contract_path_allowed("ch01_hero_controller.gd"))
        self.assertFalse(contract_path_allowed("validation/ch01_return_exit_explicit_token_consumer_recovery/return_exit_case_consumer.gd"))
        self.assertFalse(contract_path_allowed("tools/godot_validation/qualify_harness.py"))

    def test_16_release_has_zero_product_harness_or_godot_execution(self) -> None:
        self.assert_contract_tamper_fails("scope", {
            "godot_product_files_changed": True,
            "godot_validation_executable_behavior_changed": True,
            "godot_runs": 1,
            "automatic_successor_start": True,
        })


if __name__ == "__main__":
    unittest.main()

