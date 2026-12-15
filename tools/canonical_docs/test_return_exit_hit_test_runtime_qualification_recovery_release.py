#!/usr/bin/env python3
"""Release regressions for R62 Return/Exit hit-test runtime qualification recovery."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from build_return_exit_hit_test_runtime_qualification_recovery_release import contract_path_allowed
from release_test_support import strip_r63
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R62-RETURN-EXIT-HIT-TEST-RUNTIME-QUALIFICATION-RECOVERY-01"
PARENT = "CH01-R61-RETURN-EXIT-960-HIT-PATH-DIAGNOSTIC-RECOVERY-01"
CONTRACT_KEY = "return_exit_hit_test_runtime_qualification_recovery"
EVIDENCE_KEY = "return_exit_hit_test_runtime_qualification_recovery_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ReturnExitHitTestRuntimeQualificationRecoveryReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="return-exit-hit-test-runtime-qualification-")
        self.repo = Path(self.temp.name)
        for relative in ("项目通用资料/正式文档", "项目通用资料/正式文档gpt+codex", "tools/task_records", "tools/canonical_docs", "docs/reviews"):
            shutil.copytree(self.source / relative, self.repo / relative)
        files = (
            "项目通用资料/项目记忆/当前状态.md",
            "项目通用资料/项目记忆/策划中枢交接包.md",
            "项目通用资料/项目记忆/资源包状态索引.md",
            "项目通用资料/项目记忆/系统化开发执行口径.md",
            "项目通用资料/项目记忆/执行回传记录.md",
            "项目通用资料/项目记忆/任务生命周期/legacy-compat.json",
            "项目通用资料/项目记忆/任务生命周期/todo-static.md",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-960-HIT-PATH-ISOLATED-DIAGNOSTIC-01/task.json",
            "docs/validation/ch01_return_exit_960_hit_path_isolated_diagnostic_01/.evidence-root-identity.json",
            "docs/validation/ch01_return_exit_960_hit_path_isolated_diagnostic_01/runs/6f46c682be1f518f4765eed6b5ed42a254810db08c8d3be629c298e13a216012/qualification_result.json",
            "docs/validation/ch01_return_exit_960_hit_path_isolated_diagnostic_01/runs/ad956099ba41f6e7f7c9efd61865938d0ecb74dc69c6817e8c6949d371455d20/hit_path_diagnostic_receipt.json",
            "docs/validation/ch01_return_exit_960_hit_path_isolated_diagnostic_01/runs/ad956099ba41f6e7f7c9efd61865938d0ecb74dc69c6817e8c6949d371455d20/pause_return_cancel_960/result.json",
            "docs/validation/ch01_return_exit_960_hit_path_isolated_diagnostic_01/runs/ad956099ba41f6e7f7c9efd61865938d0ecb74dc69c6817e8c6949d371455d20/pause_return_cancel_960/stdout_stderr.log",
            "AGENTS.md",
        )
        for relative in files:
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        lifecycle = self.repo / "项目通用资料/项目记忆/任务生命周期"
        shutil.copytree(self.source / "项目通用资料/项目记忆/任务生命周期/compat", lifecycle / "compat")
        strip_r63(self.repo)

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
        with self.assertRaisesRegex(ValidationError, "hit-test runtime qualification recovery contract"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, _validate_all_published=False)["release_id"], RELEASE)
        self.assertEqual(self.manifest(PARENT)["release_id"], PARENT)

    def test_01_only_validation_contract_changes(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual((parent["ENG-RUN-VALIDATION-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (18, 19))
        self.assertEqual(sum(current[key] == parent[key] for key in current), 33)

    def test_02_r61_stop_fact_is_frozen(self) -> None:
        self.assert_contract_tamper_fails("r61_diagnostic_stop_fact", {"godot_project_process_count": 2, "script_error_count": 0, "responsibility_classification": "product_defect", "old_identity_rerun_allowed": True})

    def test_03_runtime_root_cause_requires_actual_execution(self) -> None:
        self.assert_contract_tamper_fails("runtime_api_root_cause", {"qualification_loader_behavior": "executes_hit_observer", "valid_control_method_exists": True, "product_failure_established": True})

    def test_04_local_rect_algorithm_is_fixed(self) -> None:
        self.assert_contract_tamper_fails("hit_test_algorithm", {"local_rect_hit": "control.has_point(local_point)", "control_has_point_call_allowed": True, "direct_virtual_has_point_call_allowed": True})

    def test_05_static_candidates_cannot_replace_gui_trace(self) -> None:
        self.assert_contract_tamper_fails("hit_test_algorithm", {"static_candidates_are_auxiliary_geometry_only": False, "actual_receiver_authority": "static_candidates"})

    def test_06_implementation_is_offline_and_preserves_r61(self) -> None:
        self.assert_contract_tamper_fails("implementation_task", {"product_files_changed": True, "godot_runs": 1, "r61_route_preserved_byte_read_only": False, "real_mouse_sequence_changed": True})

    def test_07_runtime_qualification_identity_and_budget_are_fixed(self) -> None:
        self.assert_contract_tamper_fails("runtime_qualification_task", {"acceptance_target_id": "old", "authorization_revision": 2, "budget": {"godot_project_process_max": 3}})

    def test_08_runtime_loader_executes_all_five_assertions(self) -> None:
        self.assert_contract_tamper_fails("runtime_qualification_task", {"loader_must_execute_shared_helper": False, "memory_control_tree_assertions": ["button_inside_point_hits"], "script_error_count_required": 1})

    def test_09_diagnostic_identity_case_and_budget_are_fixed(self) -> None:
        self.assert_contract_tamper_fails("isolated_diagnostic_task", {"fixed_case_id": "arbitrary", "fixed_resolution": "1536x864", "budget": {"godot_project_process_max": 22}})

    def test_10_diagnostic_observation_and_product_boundary_are_fixed(self) -> None:
        self.assert_contract_tamper_fails("isolated_diagnostic_task", {"required_observations": ["static_rect_candidates"], "establishes_return_exit_product_independently_verified": True})

    def test_11_user_choice_required_and_no_full_matrix(self) -> None:
        self.assert_contract_tamper_fails("serial_and_conclusion_boundary", {"diagnostic_closeout_requires_user_route_choice": False, "automatic_full_matrix_start": True, "full_product_matrix_in_this_route": True})

    def test_12_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["hit_test_algorithm"].update({"control_has_point_call_allowed": True}))
        with self.assertRaisesRegex(ValidationError, "hit-test runtime qualification recovery evidence"):
            validate_release(self.repo)

    def test_13_later_dynamic_status_is_not_immutable_input(self) -> None:
        status = self.repo / "项目通用资料/项目记忆/当前状态.md"
        before = status.read_bytes()
        status.write_bytes(before + b"\nR71 historical-release non-contract sentinel.\n")
        self.assertNotEqual(before, status.read_bytes())
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)

    def test_14_contract_scope_rejects_product_and_active_harness(self) -> None:
        self.assertTrue(contract_path_allowed("项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0019.md"))
        self.assertFalse(contract_path_allowed("ch01_demo_scene.gd"))
        self.assertFalse(contract_path_allowed("validation/ch01_return_exit_explicit_token_consumer_recovery/return_exit_case_consumer.gd"))
        self.assertFalse(contract_path_allowed("tools/godot_validation/qualify_harness.py"))

    def test_15_release_does_not_establish_product_or_shared_core_pass(self) -> None:
        self.assert_contract_tamper_fails("serial_and_conclusion_boundary", {"return_exit_independently_verified": True, "shared_validation_core_overall_pass_established": True})


if __name__ == "__main__":
    unittest.main()

