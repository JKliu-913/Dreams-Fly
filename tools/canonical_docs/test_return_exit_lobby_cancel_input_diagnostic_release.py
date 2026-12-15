#!/usr/bin/env python3
"""Release regressions for the R67 lobby cancel input diagnostic contract."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from build_return_exit_lobby_cancel_input_diagnostic_release import contract_path_allowed
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R67-RETURN-EXIT-LOBBY-CANCEL-INPUT-DIAGNOSTIC-01"
PARENT = "CH01-R66-RETURN-EXIT-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-01"
CONTRACT_KEY = "return_exit_lobby_cancel_input_diagnostic"
EVIDENCE_KEY = "return_exit_lobby_cancel_input_diagnostic_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class LobbyCancelInputDiagnosticReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="lobby-cancel-contract-")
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
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-QUALIFICATION-01/task.json",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-QUALIFICATION-AUTHORIZATION-ROUTE-COMPLETION-IMPLEMENTATION-01/task.json",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/qualification_tool_list_compatibility_route.json",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/blocking_modal_priority_recovery_route.json",
            "AGENTS.md",
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        for relative in ["docs/reviews/ch01_return_exit_lobby_cancel_input_diagnostic_contract_01/design_review.md","docs/reviews/ch01_return_exit_lobby_cancel_input_diagnostic_contract_01/user_approval.md","docs/reviews/ch01_return_exit_lobby_cancel_input_diagnostic_contract_01/read_only_validation_architecture_review.md","项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-BLOCKING-MODAL-PRODUCT-RECOVERY-01/task.json","项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FULL-PRODUCT-PRE-SPEC-COMPATIBILITY-HARDENING-IMPLEMENTATION-01/task.json","项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-QUALIFICATION-COMPATIBILITY-INDEPENDENT-VALIDATION-01/task.json"]:
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        for relative in ["项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-02/task.json","docs/validation/ch01_return_exit_first_version_pre_spec_compatibility_product_recovery_02/product_validation_stop_report.md"]:
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(self.source / relative, target)
        lifecycle = self.repo / "项目通用资料/项目记忆/任务生命周期"
        shutil.copytree(self.source / "项目通用资料/项目记忆/任务生命周期/compat", lifecycle / "compat")
        if getattr(self, "keep_r68", False):
            for relative in (
                "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-01/task.json",
                "docs/validation/ch01_return_exit_lobby_cancel_input_observer_qualification_01/qualification_stop_summary.md",
            ):
                target = self.repo / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(self.source / relative, target)
        else:
            from release_test_support import strip_r68
            strip_r68(self.repo)
        if getattr(self, "keep_r69", False):
            relative = "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-RECOVERY-02/task.json"
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(self.source / relative, target)
        elif getattr(self, "keep_r68", False):
            from release_test_support import strip_r69
            strip_r69(self.repo)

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
        with self.assertRaisesRegex(ValidationError, "lobby cancel input diagnostic contract"):
            validate_release(self.repo, _validate_all_published=False)

    def test_parent_and_only_validation_contract_changes(self) -> None:
        self.assertEqual(validate_release(self.repo, _validate_all_published=False)["release_id"], RELEASE)
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual((parent["ENG-RUN-VALIDATION-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (23, 24))


    def test_historical_counts_responsibility_and_exhaustion_are_frozen(self) -> None:
        original = self.manifest()
        fixed = original["fixed_inputs"]["task_order_plan"]
        original_plan = json.loads((self.repo / fixed["path"]).read_text())
        for key, value in {
            "cold_import_count": 0, "harness_qualification_count": 0,
            "product_matrix_count": 0, "godot_project_process_count": 19,
            "passed_case_count": 18, "failed_case_index": 17, "screenshot_count": 8,
            "automatic_retry_count": 1, "responsibility": "product_defect",
            "task_reopen_allowed": True, "run_id_rerun_allowed": True,
            "cumulative_history_preserved": False, "outcomes_established": ["independently_verified"],
        }.items():
            with self.subTest(key=key):
                self.assert_contract_tamper_fails("predecessor_stop", {key: value})
                (self.repo / fixed["path"]).write_text(json.dumps(original_plan, ensure_ascii=False, indent=2, sort_keys=True) + "\n")
                self.rewrite_manifest(original)

    def test_contract_cannot_change_product_harness_or_run_engine(self) -> None:
        self.assert_contract_tamper_fails("scope", {"godot_product_files_changed": True, "godot_runs": 1})

    def test_parent_plan_cannot_change_after_rehash(self) -> None:
        self.rewrite_fixed("task_order_plan", lambda value: value.update({"parent_release_id": "CH01-R65-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-RECOVERY-01"}))
        with self.assertRaisesRegex(ValidationError, "inherited plan mismatch"):
            validate_release(self.repo, _validate_all_published=False)

    def test_historical_contract_block_cannot_be_removed(self) -> None:
        self.rewrite_fixed("task_order_plan", lambda value: value.pop("return_exit_pre_spec_compatibility_product_recovery"))
        with self.assertRaisesRegex(ValidationError, "inherited plan mismatch"):
            validate_release(self.repo, _validate_all_published=False)

    def test_historical_contract_block_cannot_be_mutated(self) -> None:
        self.rewrite_fixed("task_order_plan", lambda value: value["return_exit_pre_spec_compatibility_product_recovery"]["scope"].update({"godot_runs": 1}))
        with self.assertRaisesRegex(ValidationError, "inherited plan mismatch"):
            validate_release(self.repo, _validate_all_published=False)

    def test_observations_cannot_mix_instances(self) -> None:
        self.assert_contract_tamper_fails("observer", {"bind_observations_to_same_dialog_and_button_instances": False})

    def test_product_close_responsibility_requires_exact_single_cancel_chain(self) -> None:
        self.assert_contract_tamper_fails("classification", {"product_close_failure_requires_same_instances_and_exact_signal_counts": {"pressed": 1}})

    def test_passive_observation_and_complete_event_facts(self) -> None:
        self.assert_contract_tamper_fails("observer", {"signals_and_read_only_facts_only": False, "required_facts": []})

    def test_coordinate_spaces_cannot_be_directly_compared(self) -> None:
        self.assert_contract_tamper_fails("observer", {"cross_viewport_transform_required": False})

    def test_zero_events_do_not_prove_harness_defect(self) -> None:
        self.assert_contract_tamper_fails("classification", {"zero_target_events_alone_insufficient": False})

    def test_nonreproduction_remains_unclassified(self) -> None:
        self.assert_contract_tamper_fails("classification", {"unclassified": ["missing_observation"]})

    def test_no_changed_point_alternate_viewport_or_retry(self) -> None:
        self.assert_contract_tamper_fails("route_implementation", {"alternate_point_viewport_click_retry_forbidden": False})

    def test_original_mouse_chain_and_two_frames(self) -> None:
        self.assert_contract_tamper_fails("route_implementation", {"post_click_process_frames": 3, "mouse_sequence_count": 2})

    def test_old_consumer_case_manifest_and_route_stay_immutable(self) -> None:
        self.assert_contract_tamper_fails("route_implementation", {"product_old_consumer_twenty_case_manifest_old_routes_and_historical_evidence_byte_unchanged": False})

    def test_offline_construction_roundtrip_and_result_validation_required(self) -> None:
        self.assert_contract_tamper_fails("route_implementation", {"actual_spec_construction_roundtrip_prerequisite_and_result_validation": False})

    def test_fixtures_cannot_launch_engine_or_occupy_formal_root(self) -> None:
        self.assert_contract_tamper_fails("route_implementation", {"fixture_forbids_engine_and_formal_evidence_root": False, "godot_runs": 1})

    def test_authorization_all_stages_validate_before_occupation(self) -> None:
        self.assert_contract_tamper_fails("route_implementation", {"authorized_stages": ["dialog_input_diagnostic"], "validate_before_stage_occupation": False})

    def test_qualification_requires_real_isolated_dialog_and_observer(self) -> None:
        self.assert_contract_tamper_fails("qualification", {"actual_observer_execution_not_preload": False, "isolated_real_dialog_not_formal_lobby": False})

    def test_qualification_position_scale_positive_negative_and_hide_assertions(self) -> None:
        self.assert_contract_tamper_fails("qualification", {"required_assertions": ["parse_only"]})

    def test_unique_qualification_identity_and_budget(self) -> None:
        self.assert_contract_tamper_fails("qualification", {"authorization_revision": 2, "budget": {"godot_project_process_max": 3}})

    def test_unique_diagnostic_identity_and_budget(self) -> None:
        self.assert_contract_tamper_fails("diagnostic", {"acceptance_target_id": "arbitrary", "budget": {"product_matrix_max": 1}})

    def test_diagnostic_fixed_case_resolution_and_two_originals(self) -> None:
        self.assert_contract_tamper_fails("diagnostic", {"fixed_case": "lobby_exit_confirm", "viewport": [960, 540], "screenshot_count": 1})

    def test_independent_task_cannot_reuse_prior_evidence(self) -> None:
        self.assert_contract_tamper_fails("diagnostic", {"fresh_own_environment_and_qualification_required": False})

    def test_unique_complete_diagnosis_not_full_product_conclusion(self) -> None:
        self.assert_contract_tamper_fails("diagnostic", {"product_independently_verified": True, "only_complete_unique_responsibility_establishes": []})

    def test_full_matrix_and_auto_successor_forbidden(self) -> None:
        self.assert_contract_tamper_fails("serial_boundary", {"full_product_matrix_runs": 1, "automatic_successor_start": True})

    def test_separate_authorizations_and_cumulative_history(self) -> None:
        self.assert_contract_tamper_fails("serial_boundary", {"separate_execution_submission_merge_and_closeout_authorizations_required": False, "new_identity_does_not_reset_history": False})

    def test_failure_stops_without_repair_or_rerun(self) -> None:
        self.assert_contract_tamper_fails("diagnostic", {"same_task_repair_or_rerun": True})

    def test_approval_evidence_cannot_drift(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda value: value["classification"].update({"zero_target_events_alone_insufficient": False}))
        with self.assertRaisesRegex(ValidationError, "evidence mismatch"):
            validate_release(self.repo, _validate_all_published=False)

    def test_source_path_escape_and_hash_drift_rejected(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda value: value.update({"user_approval_path": "../outside.md"}))
        with self.assertRaisesRegex(ValidationError, "user_approval evidence hash mismatch"):
            validate_release(self.repo, _validate_all_published=False)

    def test_coordinated_plan_evidence_rehash_cannot_weaken_scope(self) -> None:
        self.rewrite_fixed("task_order_plan", lambda value: value[CONTRACT_KEY]["scope"].update({"godot_runs": 1}))
        self.rewrite_fixed(EVIDENCE_KEY, lambda value: value["scope"].update({"godot_runs": 1}))
        with self.assertRaisesRegex(ValidationError, "contract mismatch"):
            validate_release(self.repo, _validate_all_published=False)

    def test_module_rehash_cannot_negate_classification(self) -> None:
        import subprocess
        manifest = self.manifest()
        module = next(item for item in manifest["modules"] if item["module_id"] == "ENG-RUN-VALIDATION-001")
        path = self.repo / "项目通用资料/正式文档" / module["path"]
        path.write_text(path.read_text().replace("仅凭目标事件为0不能直接定责", "仅凭目标事件为0可以直接定责"))
        module["sha256"] = digest(path)
        module["git_blob"] = subprocess.run(["git", "hash-object", str(path)], check=True, capture_output=True, text=True).stdout.strip()
        self.rewrite_fixed("catalog", lambda catalog: next(item for item in catalog["modules"] if item["module_id"] == module["module_id"]).update(module))
        manifest["fixed_inputs"] = self.manifest()["fixed_inputs"]
        self.rewrite_manifest(manifest)
        shutil.copy2(self.repo / manifest["fixed_inputs"]["catalog"]["path"], self.repo / "项目通用资料/正式文档/catalog/module-catalog.json")
        with self.assertRaisesRegex(ValidationError, "semantic module mismatch"):
            validate_release(self.repo, _validate_all_published=False)

    def test_parent_release_is_fixed(self) -> None:
        manifest = self.manifest()
        manifest["parent_release_id"] = "CH01-R65-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-RECOVERY-01"
        self.rewrite_manifest(manifest)
        with self.assertRaises(ValidationError):
            validate_release(self.repo, _validate_all_published=False)

    def test_contract_allowlist_rejects_product_and_runtime_validation_paths(self) -> None:
        for path in ("ch01_demo_scene.gd", "lobby_test_scene.gd",
                     "validation/ch01_return_exit_explicit_token_consumer_recovery/return_exit_case_consumer.gd",
                     "tools/godot_validation/qualify_harness.py",
                     "validation/ch01_return_exit_explicit_token_consumer_recovery/case_manifest.json"):
            self.assertFalse(contract_path_allowed(path), path)

    def test_latest_dynamic_task_wording_is_not_frozen(self) -> None:
        path = self.repo / "项目通用资料/项目记忆/当前状态.md"
        path.write_text(path.read_text() + "\n后续合法节点状态变化，不改变不可变历史。\n")
        self.assertEqual(validate_release(self.repo, _validate_all_published=False)["release_id"], RELEASE)


if __name__ == "__main__":
    unittest.main()

