#!/usr/bin/env python3
"""Release regressions for R58 Return/Exit pause-cancel oracle recovery."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from build_return_exit_pause_cancel_oracle_recovery_release import contract_path_allowed
from release_test_support import strip_r59
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R58-RETURN-EXIT-PAUSE-CANCEL-ORACLE-RECOVERY-01"
PARENT = "CH01-R57-RETURN-EXIT-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01"
CONTRACT_KEY = "return_exit_pause_cancel_oracle_recovery"
EVIDENCE_KEY = "return_exit_pause_cancel_oracle_recovery_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ReturnExitPauseCancelOracleRecoveryReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="return-exit-pause-cancel-oracle-recovery-")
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
        for relative in (
            "项目通用资料/项目记忆/当前状态.md",
            "项目通用资料/项目记忆/资源包状态索引.md",
            "项目通用资料/项目记忆/系统化开发执行口径.md",
            "项目通用资料/项目记忆/执行回传记录.md",
            "项目通用资料/项目记忆/任务生命周期/legacy-compat.json",
            "项目通用资料/项目记忆/任务生命周期/todo-static.md",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-01/task.json",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-02/task.json",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-QUALIFIED-PRODUCT-RECOVERY-01/task.json",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01/task.json",
            "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_01/preflight_failure.json",
            "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_02/final_stop_fact_audit.json",
            "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_02/failure_classification.md",
            "docs/validation/ch01_return_exit_first_version_qualified_product_recovery_01/preflight_stop_report.md",
            "docs/validation/ch01_return_exit_first_version_authorized_qualification_capture_recovery_01/product_validation_stop_report.md",
            "docs/validation/ch01_return_exit_first_version_authorized_qualification_capture_recovery_01/runs/866967a6d6e9ec4489a73cdc23dd2d45ddaf31f6ed6974bde7a9017b423d5a51/pause_return_cancel/result.json",
            "docs/validation/ch01_hero_skill_player_visible_feedback_implementation_01/user_acceptance.md",
            "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/failure_classification.md",
            "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/recovery_revision_02/failure_classification.md",
            "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/archive_manifest.json",
            "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/replay_result.json",
            "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/restore_verification.json",
            "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/product_candidate.patch",
            "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/validation_harness_candidate.patch",
            "docs/validation/ch01_rogue_status_d4a_contract_hardened_rev3_implementation_01/failure_classification.md",
            "docs/validation/ch01_rogue_status_d4a_contract_hardened_rev3_implementation_01/restore_verification.json",
            "AGENTS.md",
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        shutil.copytree(self.source / "项目通用资料/项目记忆/任务生命周期/compat", lifecycle / "compat")
        strip_r59(self.repo)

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
        with self.assertRaisesRegex(ValidationError, "pause-cancel oracle recovery contract"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_only_validation_contract_changes(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual((parent["ENG-RUN-VALIDATION-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (14, 15))
        self.assertEqual(sum(current[key] == parent[key] for key in current), 33)

    def test_02_r57_stop_counts_and_cumulative_history_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("r57_stop_fact", {"godot_project_process_count": 12, "product_cases_not_run": 0, "new_identity_resets_history": True})

    def test_03_player_profile_precedes_pause_and_cleanup_baseline_follows_pause(self) -> None:
        self.assert_contract_tamper_fails("pause_cancel_oracle", {"profile_baseline_must_be_before_pause": False, "baseline_must_be_after_pause": False})

    def test_04_observation_order_is_not_exchangeable(self) -> None:
        self.assert_contract_tamper_fails("pause_cancel_oracle", {"required_order": ["capture_full_paused_cleanup_snapshot_before_confirmation", "real_mouse_pause"]})

    def test_05_all_nineteen_snapshot_fields_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("pause_cancel_oracle", {"complete_snapshot_fields": ["game_paused"]})

    def test_06_projection_normalization_and_hash_substitution_are_forbidden(self) -> None:
        self.assert_contract_tamper_fails("pause_cancel_oracle", {"projected_cleanup_summary_allowed": True, "json_string_or_hash_substitute_allowed": True})

    def test_07_required_assertion_carries_complete_actual_and_expected(self) -> None:
        self.assert_contract_tamper_fails("pause_cancel_oracle", {"required_assertion_id": "passed", "independent_runner_checks_assertion_id_field_set_and_value_equality": False})

    def test_08_implementation_changes_no_product_and_runs_no_godot(self) -> None:
        self.assert_contract_tamper_fails("implementation_task", {"product_files_changed": True, "godot_runs": 1})

    def test_09_protected_route_rejects_old_or_swapped_identity(self) -> None:
        self.assert_contract_tamper_fails("implementation_task", {"rejected_identity_or_reuse": [], "four_field_authorization_and_evidence_root_identity_required": False})

    def test_10_diagnostic_is_one_fixed_case_and_one_resolution(self) -> None:
        self.assert_contract_tamper_fails("isolated_diagnostic_task", {"fixed_case_id": "any", "fixed_resolution": "960x540", "arbitrary_case_selection_allowed": True})

    def test_11_diagnostic_budget_and_conclusion_are_bounded(self) -> None:
        self.assert_contract_tamper_fails("isolated_diagnostic_task", {"budget": {"godot_project_process_max": 22}, "establishes_return_exit_product_conclusion": True})

    def test_12_product_chain_reruns_twenty_cases_and_eight_screenshots(self) -> None:
        self.assert_contract_tamper_fails("full_product_task", {"r57_first_ten_passes_reusable_or_resumable": True, "budget": {"product_matrix_case_count": 10, "expected_screenshot_count": 1}})

    def test_13_diagnostic_evidence_cannot_replace_product_evidence(self) -> None:
        self.assert_contract_tamper_fails("isolated_diagnostic_task", {"diagnostic_evidence_reusable_by_product_task": True})

    def test_14_tasks_are_serial_and_no_successor_auto_starts(self) -> None:
        self.assert_contract_tamper_fails("serial_and_conclusion_boundary", {"tasks_strictly_serial": False, "automatic_next_task_start": True})

    def test_15_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["pause_cancel_oracle"].update({"snapshot_fields_may_be_removed": True}))
        with self.assertRaisesRegex(ValidationError, "pause-cancel oracle recovery evidence"):
            validate_release(self.repo)

    def test_16_later_dynamic_status_is_not_immutable_input(self) -> None:
        path = self.repo / "项目通用资料/项目记忆/当前状态.md"
        before = path.read_bytes()
        path.write_bytes(before + b"\nR71 historical-release non-contract sentinel.\n")
        self.assertNotEqual(before, path.read_bytes())
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)

    def test_17_contract_change_scope_rejects_product_and_active_harness(self) -> None:
        self.assertTrue(contract_path_allowed("项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0015.md"))
        self.assertFalse(contract_path_allowed("ch01_demo_scene.gd"))
        self.assertFalse(contract_path_allowed("validation/ch01_return_exit_explicit_token_consumer_recovery/return_exit_case_consumer.gd"))
        self.assertFalse(contract_path_allowed("tools/godot_validation/qualify_harness.py"))


if __name__ == "__main__":
    unittest.main()

