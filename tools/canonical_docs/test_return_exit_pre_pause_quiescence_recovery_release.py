#!/usr/bin/env python3
"""Release regressions for R59 Return/Exit pre-pause quiescence recovery."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from build_return_exit_pre_pause_quiescence_recovery_release import contract_path_allowed
from release_test_support import strip_r60
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R59-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-RECOVERY-01"
PARENT = "CH01-R58-RETURN-EXIT-PAUSE-CANCEL-ORACLE-RECOVERY-01"
CONTRACT_KEY = "return_exit_pre_pause_quiescence_recovery"
EVIDENCE_KEY = "return_exit_pre_pause_quiescence_recovery_evidence"
R59_BASELINE = "f414f6636a27e03394f90b722b52cb421c477b76"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ReturnExitPrePauseQuiescenceRecoveryReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="return-exit-pre-pause-quiescence-recovery-")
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
            "项目通用资料/项目记忆/策划中枢交接包.md",
            "项目通用资料/项目记忆/资源包状态索引.md",
            "项目通用资料/项目记忆/系统化开发执行口径.md",
            "项目通用资料/项目记忆/执行回传记录.md",
            "项目通用资料/项目记忆/任务生命周期/legacy-compat.json",
            "项目通用资料/项目记忆/任务生命周期/todo-static.md",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-01/task.json",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-02/task.json",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-QUALIFIED-PRODUCT-RECOVERY-01/task.json",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01/task.json",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-ISOLATED-DIAGNOSTIC-01/task.json",
            "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_01/preflight_failure.json",
            "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_02/final_stop_fact_audit.json",
            "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_02/failure_classification.md",
            "docs/validation/ch01_return_exit_first_version_qualified_product_recovery_01/preflight_stop_report.md",
            "docs/validation/ch01_return_exit_first_version_authorized_qualification_capture_recovery_01/product_validation_stop_report.md",
            "docs/validation/ch01_return_exit_first_version_authorized_qualification_capture_recovery_01/runs/866967a6d6e9ec4489a73cdc23dd2d45ddaf31f6ed6974bde7a9017b423d5a51/pause_return_cancel/result.json",
            "docs/validation/ch01_return_exit_pause_cancel_oracle_isolated_diagnostic_01/diagnostic_stop_report.md",
            "docs/validation/ch01_return_exit_pause_cancel_oracle_isolated_diagnostic_01/runs/7f74e28aede658df81d9373de735084acf66152922677a9959c46ea3b525d6d7/pause_return_cancel/result.json",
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
        strip_r60(self.repo)
        for relative in (
            "项目通用资料/项目记忆/当前状态.md",
            "项目通用资料/项目记忆/策划中枢交接包.md",
        ):
            data = subprocess.run(
                ["git", "show", f"{R59_BASELINE}:{relative}"],
                cwd=self.source,
                check=True,
                stdout=subprocess.PIPE,
            ).stdout
            (self.repo / relative).write_bytes(data)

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
        with self.assertRaisesRegex(ValidationError, "pre-pause quiescence recovery contract"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, RELEASE)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_only_validation_contract_changes(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual((parent["ENG-RUN-VALIDATION-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (15, 16))
        self.assertEqual(sum(current[key] == parent[key] for key in current), 33)

    def test_02_r58_stop_fact_is_frozen(self) -> None:
        self.assert_contract_tamper_fails("r58_stop_fact", {"godot_project_process_count": 2, "before_value": 0, "r58_identity_rerun_allowed": True})

    def test_03_gate_requires_two_frames_and_three_zero_fields(self) -> None:
        self.assert_contract_tamper_fails("pre_pause_quiescence_gate", {"required_consecutive_process_frames": 1, "required_zero_fields": ["scene_owned_timer_count"]})

    def test_04_gate_is_bounded_and_not_fixed_delay(self) -> None:
        self.assert_contract_tamper_fails("pre_pause_quiescence_gate", {"timeout_milliseconds": 500, "fixed_delay_allowed": True, "timeout_or_state_drift_fails_closed": False})

    def test_05_lifecycle_and_prepare_state_are_required(self) -> None:
        self.assert_contract_tamper_fails("pre_pause_quiescence_gate", {"required_stable_field": "", "required_state": {"runtime_initialized": True}})

    def test_06_failure_cannot_click_pause_or_change_product(self) -> None:
        self.assert_contract_tamper_fails("pre_pause_quiescence_gate", {"pause_click_after_failure_allowed": True, "product_code_or_player_rule_change_allowed": True})

    def test_07_full_nineteen_field_oracle_is_preserved(self) -> None:
        self.assert_contract_tamper_fails("preserved_pause_cancel_oracle", {"snapshot_field_count": 18, "complete_snapshot_fields": ["game_paused"], "snapshot_fields_may_be_removed_ignored_or_normalized": True})

    def test_08_implementation_identity_and_zero_godot_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("implementation_task", {"product_files_changed": True, "godot_runs": 1, "r58_route_preserved_read_only": False})

    def test_09_new_route_rejects_old_identity_or_cross_stage_reuse(self) -> None:
        self.assert_contract_tamper_fails("implementation_task", {"protected_route_allowed_identities": [], "old_identity_or_cross_stage_reuse_rejected": False})

    def test_10_isolated_diagnostic_budget_and_conclusion_are_bounded(self) -> None:
        self.assert_contract_tamper_fails("isolated_diagnostic_task", {"budget": {"godot_project_process_max": 22}, "establishes_return_exit_product_conclusion": True})

    def test_11_product_chain_reruns_twenty_cases_and_eight_screenshots(self) -> None:
        self.assert_contract_tamper_fails("full_product_task", {"predecessor_case_passes_reusable_or_resumable": True, "budget": {"product_matrix_case_count": 10, "expected_screenshot_count": 1}})

    def test_12_tasks_are_serial_and_no_successor_auto_starts(self) -> None:
        self.assert_contract_tamper_fails("serial_and_conclusion_boundary", {"tasks_strictly_serial": False, "automatic_next_task_start": True})

    def test_13_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["pre_pause_quiescence_gate"].update({"fixed_delay_allowed": True}))
        with self.assertRaisesRegex(ValidationError, "pre-pause quiescence recovery evidence"):
            validate_release(self.repo)

    def test_14_later_dynamic_status_is_not_immutable_input(self) -> None:
        status = self.repo / "项目通用资料/项目记忆/当前状态.md"
        before = status.read_bytes()
        status.write_bytes(before + b"\nR71 historical-release non-contract sentinel.\n")
        self.assertNotEqual(before, status.read_bytes())
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)

    def test_15_contract_change_scope_rejects_product_and_active_harness(self) -> None:
        self.assertTrue(contract_path_allowed("项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0016.md"))
        self.assertFalse(contract_path_allowed("ch01_demo_scene.gd"))
        self.assertFalse(contract_path_allowed("validation/ch01_return_exit_explicit_token_consumer_recovery/return_exit_case_consumer.gd"))
        self.assertFalse(contract_path_allowed("tools/godot_validation/qualify_harness.py"))


if __name__ == "__main__":
    unittest.main()

