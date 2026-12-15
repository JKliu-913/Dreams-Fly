#!/usr/bin/env python3
"""Release regressions for R57 Return/Exit authorized qualification/capture recovery."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from build_return_exit_authorized_qualification_capture_recovery_release import contract_path_allowed
from release_test_support import strip_r58
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R57-RETURN-EXIT-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01"
PARENT = "CH01-R56-RETURN-EXIT-QUALIFIED-PRODUCT-RECOVERY-01"
CONTRACT_KEY = "return_exit_authorized_qualification_capture_recovery"
EVIDENCE_KEY = "return_exit_authorized_qualification_capture_recovery_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ReturnExitAuthorizedQualificationCaptureRecoveryReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="return-exit-authorized-qualification-capture-recovery-")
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
            "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_01/preflight_failure.json",
            "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_02/final_stop_fact_audit.json",
            "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_02/failure_classification.md",
            "docs/validation/ch01_return_exit_first_version_qualified_product_recovery_01/preflight_stop_report.md",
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
        strip_r58(self.repo)

    def tearDown(self) -> None:
        self.temp.cleanup()

    def manifest(self, release: str = RELEASE) -> dict:
        path = self.repo / f"项目通用资料/正式文档/releases/{release}.json"
        return json.loads(path.read_text(encoding="utf-8"))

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
        with self.assertRaisesRegex(ValidationError, "authorized qualification/capture contract"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_only_validation_contract_changes(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual((parent["ENG-RUN-VALIDATION-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (13, 14))
        self.assertEqual(sum(current[key] == parent[key] for key in current), 33)

    def test_02_old_history_and_revision_three_remain_frozen(self) -> None:
        self.assert_contract_tamper_fails("preserved_history", {"non_convergence_count": 0, "authorization_revision_3_allowed": True})

    def test_03_r56_zero_run_stop_is_frozen_without_consuming_new_budget(self) -> None:
        self.assert_contract_tamper_fails("preserved_history", {"r56_counts": {"cold_import": 1}, "r56_stop_consumes_new_route_budget": True})

    def test_04_qualification_uses_four_field_authorization(self) -> None:
        self.assert_contract_tamper_fails("qualification_authorization_contract", {"authorization_fields": ["run_id"], "run_id_can_grant_second_execution": True})

    def test_05_spec_is_validated_before_stage_reservation(self) -> None:
        self.assert_contract_tamper_fails("qualification_authorization_contract", {"full_spec_validated_before_reservation": False, "invalid_spec_identity_or_path_creates_stage_record": True})

    def test_06_reserved_stage_always_has_one_terminal_state(self) -> None:
        self.assert_contract_tamper_fails("qualification_authorization_contract", {"reserved_stage_always_writes_one_terminal_state": False})

    def test_07_qualification_result_binds_environment_and_complete_tools(self) -> None:
        self.assert_contract_tamper_fails("qualification_result_contract", {"environment_result_hash_required": False, "complete_execution_tool_hashes": ["qualify_harness.py"]})

    def test_08_capture_precedes_confirm_and_failure_blocks_click(self) -> None:
        self.assert_contract_tamper_fails("capture_contract", {"capture_succeeds_before_confirm_click": False, "capture_failure_dimension_mismatch_or_empty_image_blocks_confirm": False})

    def test_09_exactly_one_exit_request_remains_independently_asserted(self) -> None:
        self.assert_contract_tamper_fails("capture_contract", {"exactly_one_exit_request_independently_asserted": False})

    def test_10_qualification_and_product_budgets_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("successor_tasks", {"qualification_task": {"budget": {"cold_import_max": 2}}})

    def test_11_tasks_remain_strictly_serial_without_automatic_start(self) -> None:
        self.assert_contract_tamper_fails("successor_tasks", {"tasks_strictly_serial": False, "automatic_next_task_start": True})

    def test_12_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["preserved_history"].update({"new_identity_resets_history": True}))
        with self.assertRaisesRegex(ValidationError, "authorized qualification/capture evidence"):
            validate_release(self.repo)

    def test_13_later_dynamic_status_is_not_immutable_input(self) -> None:
        path = self.repo / "项目通用资料/项目记忆/当前状态.md"
        before = path.read_bytes()
        path.write_bytes(before + b"\nR71 historical-release non-contract sentinel.\n")
        self.assertNotEqual(before, path.read_bytes())
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)

    def test_14_contract_authorizes_no_automatic_successor(self) -> None:
        self.assert_contract_tamper_fails("scope", {"automatic_successor_start": True, "godot_runs": 1})

    def test_15_contract_change_scope_rejects_product_and_active_harness(self) -> None:
        self.assertTrue(contract_path_allowed("项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0014.md"))
        self.assertFalse(contract_path_allowed("ch01_demo_scene.gd"))
        self.assertFalse(contract_path_allowed("validation/ch01_return_exit_explicit_token_consumer_recovery/run_product_matrix.py"))
        self.assertFalse(contract_path_allowed("tools/godot_validation/output_layout.py"))


if __name__ == "__main__":
    unittest.main()

