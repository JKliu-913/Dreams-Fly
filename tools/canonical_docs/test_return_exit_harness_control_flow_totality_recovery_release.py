#!/usr/bin/env python3
"""Release regressions for R60 Return/Exit harness control-flow totality recovery."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from build_return_exit_harness_control_flow_totality_recovery_release import contract_path_allowed
from release_test_support import strip_r61
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R60-RETURN-EXIT-HARNESS-CONTROL-FLOW-TOTALITY-RECOVERY-01"
PARENT = "CH01-R59-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-RECOVERY-01"
CONTRACT_KEY = "return_exit_harness_control_flow_totality_recovery"
EVIDENCE_KEY = "return_exit_harness_control_flow_totality_recovery_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ReturnExitHarnessControlFlowTotalityRecoveryReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="return-exit-control-flow-totality-recovery-")
        self.repo = Path(self.temp.name)
        for relative in (
            "项目通用资料/正式文档",
            "项目通用资料/正式文档gpt+codex",
            "tools/task_records",
            "tools/canonical_docs",
            "docs/reviews",
        ):
            shutil.copytree(self.source / relative, self.repo / relative)
        for relative in (
            "项目通用资料/项目记忆/当前状态.md",
            "项目通用资料/项目记忆/策划中枢交接包.md",
            "项目通用资料/项目记忆/资源包状态索引.md",
            "项目通用资料/项目记忆/系统化开发执行口径.md",
            "项目通用资料/项目记忆/执行回传记录.md",
            "项目通用资料/项目记忆/任务生命周期/legacy-compat.json",
            "项目通用资料/项目记忆/任务生命周期/todo-static.md",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-ISOLATED-DIAGNOSTIC-01/task.json",
            "docs/validation/ch01_return_exit_pre_pause_quiescence_isolated_diagnostic_01/runs/37adfc972e08e7549c8c71723128aa81ea2bfda3e03dac2c8c70cb000352cff7/qualification_result.json",
            "docs/validation/ch01_return_exit_pre_pause_quiescence_isolated_diagnostic_01/runs/37adfc972e08e7549c8c71723128aa81ea2bfda3e03dac2c8c70cb000352cff7/stdout_stderr.log",
            "AGENTS.md",
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        lifecycle = self.repo / "项目通用资料/项目记忆/任务生命周期"
        shutil.copytree(self.source / "项目通用资料/项目记忆/任务生命周期/compat", lifecycle / "compat")
        strip_r61(self.repo)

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
        with self.assertRaisesRegex(ValidationError, "control-flow totality recovery contract"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, _validate_all_published=False)["release_id"], RELEASE)
        self.assertEqual(self.manifest(PARENT)["release_id"], PARENT)

    def test_01_only_validation_contract_changes(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual((parent["ENG-RUN-VALIDATION-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (16, 17))
        self.assertEqual(sum(current[key] == parent[key] for key in current), 33)

    def test_02_r59_stop_fact_and_identity_disposition_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("r59_stop_fact", {"godot_project_process_count": 1, "r59_diagnostic_identity_rerun_allowed": True, "r59_unrun_product_identity_disposition": "failed"})

    def test_03_typed_function_requires_explicit_terminal_return(self) -> None:
        self.assert_contract_tamper_fails("control_flow_totality_rule", {"infinite_loop_internal_returns_alone_sufficient": True, "explicit_post_loop_fail_closed_return_required": False})

    def test_04_runtime_fallback_is_a_stopping_harness_defect(self) -> None:
        self.assert_contract_tamper_fails("control_flow_totality_rule", {"fallback_reached_at_runtime_classification": "business_rejection", "fallback_reached_at_runtime_must_stop_before_pause_or_later_stage": False})

    def test_05_no_break_delay_field_or_product_changes(self) -> None:
        self.assert_contract_tamper_fails("control_flow_totality_rule", {"break_allowed": True, "fixed_delay_allowed": True, "nineteen_snapshot_fields_preserved": False, "product_timer_changes_allowed": True})

    def test_06_implementation_scope_and_zero_godot_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("implementation_task", {"product_files_changed": True, "godot_runs": 1, "r59_route_preserved_read_only": False})

    def test_07_qualification_identity_budget_and_parse_markers_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("qualification_task", {"authorization_revision": 2, "budget": {"godot_project_process_max": 3}, "requires_terminal_marker_count": 0})

    def test_08_qualification_cannot_establish_oracle_or_product(self) -> None:
        self.assert_contract_tamper_fails("qualification_task", {"establishes_oracle_or_product_conclusion": True, "stop_after_closeout_for_new_authorization": False})

    def test_09_diagnostic_is_fixed_single_case_and_three_processes(self) -> None:
        self.assert_contract_tamper_fails("isolated_diagnostic_task", {"fixed_case_id": "arbitrary", "budget": {"godot_project_process_max": 22}, "establishes_return_exit_product_conclusion": True})

    def test_10_product_chain_requires_twenty_cases_eight_screenshots_and_22_processes(self) -> None:
        self.assert_contract_tamper_fails("full_product_task", {"cross_task_evidence_reuse_allowed": True, "budget": {"product_matrix_case_count": 10, "expected_screenshot_count": 1, "godot_project_process_max": 12}})

    def test_11_serial_gates_and_separate_authorizations_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("serial_and_conclusion_boundary", {"tasks_strictly_serial": False, "qualification_must_pass_and_close_before_diagnostic": False, "automatic_next_task_start": True})

    def test_12_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["control_flow_totality_rule"].update({"break_allowed": True}))
        with self.assertRaisesRegex(ValidationError, "control-flow totality recovery evidence"):
            validate_release(self.repo)

    def test_13_later_dynamic_status_is_not_immutable_input(self) -> None:
        status = self.repo / "项目通用资料/项目记忆/当前状态.md"
        before = status.read_bytes()
        status.write_bytes(before + b"\nR71 historical-release non-contract sentinel.\n")
        self.assertNotEqual(before, status.read_bytes())
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)

    def test_14_contract_scope_rejects_product_and_active_harness(self) -> None:
        self.assertTrue(contract_path_allowed("项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0017.md"))
        self.assertFalse(contract_path_allowed("ch01_demo_scene.gd"))
        self.assertFalse(contract_path_allowed("validation/ch01_return_exit_explicit_token_consumer_recovery/return_exit_case_consumer.gd"))
        self.assertFalse(contract_path_allowed("tools/godot_validation/qualify_harness.py"))

    def test_15_release_does_not_establish_product_or_shared_core_pass(self) -> None:
        self.assert_contract_tamper_fails("serial_and_conclusion_boundary", {"return_exit_independently_verified": True, "shared_validation_core_overall_pass_established": True})


if __name__ == "__main__":
    unittest.main()

