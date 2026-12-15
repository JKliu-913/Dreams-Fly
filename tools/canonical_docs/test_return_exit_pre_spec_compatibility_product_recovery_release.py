#!/usr/bin/env python3
"""Release regressions for R66 complete product pre-spec recovery."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from build_return_exit_pre_spec_compatibility_product_recovery_release import contract_path_allowed
from validate_canonical_release import ValidationError, validate_release
from release_test_support import strip_r67


RELEASE = "CH01-R66-RETURN-EXIT-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-01"
PARENT = "CH01-R65-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-RECOVERY-01"
CONTRACT_KEY = "return_exit_pre_spec_compatibility_product_recovery"
EVIDENCE_KEY = "return_exit_pre_spec_compatibility_product_recovery_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class PreSpecCompatibilityProductRecoveryReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="pre-spec-product-recovery-")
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
        for relative in ["docs/reviews/ch01_return_exit_pre_spec_compatibility_product_recovery_contract_01/design_review.md","docs/reviews/ch01_return_exit_pre_spec_compatibility_product_recovery_contract_01/user_approval.md","docs/reviews/ch01_return_exit_pre_spec_compatibility_product_recovery_contract_01/read_only_validation_architecture_review.md","项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-BLOCKING-MODAL-PRODUCT-RECOVERY-01/task.json","项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FULL-PRODUCT-PRE-SPEC-COMPATIBILITY-HARDENING-IMPLEMENTATION-01/task.json","项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-QUALIFICATION-COMPATIBILITY-INDEPENDENT-VALIDATION-01/task.json"]:
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        lifecycle = self.repo / "项目通用资料/项目记忆/任务生命周期"
        shutil.copytree(self.source / "项目通用资料/项目记忆/任务生命周期/compat", lifecycle / "compat")
        strip_r67(self.repo)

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
        with self.assertRaisesRegex(ValidationError, "pre-spec compatibility product recovery contract"):
            validate_release(self.repo, _validate_all_published=False)

    def test_parent_and_only_validation_contract_changes(self) -> None:
        self.assertEqual(validate_release(self.repo, _validate_all_published=False)["release_id"], RELEASE)
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual((parent["ENG-RUN-VALIDATION-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (22, 23))


    def test_old_identity_remains_closed_even_without_product_occupation(self) -> None:
        self.assert_contract_tamper_fails("predecessor_stop", {"task_reopen_allowed": True})

    def test_stop_counts_and_history_cannot_reset(self) -> None:
        self.assert_contract_tamper_fails("predecessor_stop", {"godot_project_process_count": 0, "cumulative_history_preserved": False})

    def test_narrow_fix_does_not_prove_complete_construction(self) -> None:
        self.assert_contract_tamper_fails("compatibility_fix", {"full_pre_spec_construction_proven": True})

    def test_new_identity_is_exact_and_separate(self) -> None:
        self.assert_contract_tamper_fails("product_successor", {"authorization_revision": 2, "acceptance_target_id": "arbitrary"})

    def test_all_three_stages_must_be_wired(self) -> None:
        self.assert_contract_tamper_fails("route_implementation", {"authorized_stages": ["product_validation"]})

    def test_real_construction_and_roundtrip_required(self) -> None:
        self.assert_contract_tamper_fails("route_implementation", {"real_full_pre_spec_roundtrip_validation_required": False})

    def test_subject_helpers_must_not_be_mocked(self) -> None:
        self.assert_contract_tamper_fails("route_implementation", {"no_mock_replacement_of_subject_helpers": False})

    def test_contract_cannot_enable_product_or_harness_changes(self) -> None:
        self.assert_contract_tamper_fails("scope", {"godot_product_files_changed": True, "godot_validation_executable_behavior_changed": True, "godot_runs": 1})

    def test_offline_implementation_cannot_launch_engine(self) -> None:
        self.assert_contract_tamper_fails("route_implementation", {"subprocess_launch_forbidden_in_offline_tests": False, "godot_runs": 1})

    def test_preserve_twenty_cases_eight_images_nineteen_fields(self) -> None:
        self.assert_contract_tamper_fails("product_successor", {"case_count": 19, "screenshot_count": 7, "cleanup_snapshot_field_count": 18})

    def test_budget_no_retry_max_twenty_two(self) -> None:
        self.assert_contract_tamper_fails("product_successor", {"budget": {"cold_import_max": 2, "automatic_retries": 1}})

    def test_no_cross_task_environment_reuse(self) -> None:
        self.assert_contract_tamper_fails("product_successor", {"fresh_own_environment_and_qualification_required": False})

    def test_no_auto_successor_or_combined_authorization(self) -> None:
        self.assert_contract_tamper_fails("serial_boundary", {"automatic_successor_start": True, "separate_execution_submission_merge_and_closeout_authorizations_required": False})

    def test_no_product_result_from_contract(self) -> None:
        self.assert_contract_tamper_fails("serial_boundary", {"contract_establishes_product_result": True, "d4a_stop_boundary_preserved": False})

    def test_shared_adapters_must_preserve_conflict_and_hash_rules(self) -> None:
        self.assert_contract_tamper_fails("route_implementation", {"shared_adapter_preserves_historical_schema_conflict_rejection_and_exact_tool_keyset": False})

    def test_invalid_spec_cannot_occupy_stage(self) -> None:
        self.assert_contract_tamper_fails("route_implementation", {"validate_spec_before_stage_occupation": False, "unique_terminal_after_occupation": False})

    def test_scope_rejects_product_harness_old_route_and_old_revision(self) -> None:
        self.assertTrue(contract_path_allowed("项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0023.md"))
        for path in ("ch01_demo_scene.gd", "tools/godot_validation/qualify_harness.py",
                     "validation/ch01_return_exit_explicit_token_consumer_recovery/blocking_modal_product_spec_builder.py",
                     "validation/ch01_return_exit_explicit_token_consumer_recovery/blocking_modal_priority_recovery_route.json",
                     "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0022.md"):
            self.assertFalse(contract_path_allowed(path), path)

    def test_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["predecessor_stop"].update({"task_reopen_allowed": True}))
        with self.assertRaisesRegex(ValidationError, "pre-spec compatibility product recovery evidence"):
            validate_release(self.repo, _validate_all_published=False)

    def test_coordinated_plan_and_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed("task_order_plan", lambda plan: plan[CONTRACT_KEY]["product_successor"].update({"case_count": 1}))
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["product_successor"].update({"case_count": 1}))
        with self.assertRaisesRegex(ValidationError, "pre-spec compatibility product recovery contract"):
            validate_release(self.repo, _validate_all_published=False)

    def test_evidence_source_hash_drift_fails(self) -> None:
        manifest = self.manifest()
        evidence = json.loads((self.repo / manifest["fixed_inputs"][EVIDENCE_KEY]["path"]).read_text(encoding="utf-8"))
        source = self.repo / evidence["predecessor_task_path"]
        source.write_text(source.read_text(encoding="utf-8") + "\n", encoding="utf-8")
        with self.assertRaisesRegex(ValidationError, "predecessor_task evidence hash"):
            validate_release(self.repo, _validate_all_published=False)

    def test_new_release_does_not_pin_future_dynamic_candidate_wording(self) -> None:
        path = self.repo / "项目通用资料/项目记忆/当前状态.md"
        text = path.read_text(encoding="utf-8")
        if "### 当前合同候选" in text:
            start = text.index("### 当前合同候选")
            end = text.index("### 已闭环前置事实", start)
            text = text[:start] + text[end:]
        path.write_text(text, encoding="utf-8")
        self.assertEqual(validate_release(self.repo, _validate_all_published=False)["release_id"], RELEASE)


if __name__ == "__main__":
    unittest.main(verbosity=2)

