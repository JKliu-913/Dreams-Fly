#!/usr/bin/env python3
"""Release regressions for R55 Return/Exit harness rehabilitation."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from release_test_support import strip_r56
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R55-RETURN-EXIT-HARNESS-REHABILITATION-01"
PARENT = "CH01-R54-RETURN-EXIT-PRODUCT-MATRIX-AUTHORIZED-LAYOUT-01"
CONTRACT_KEY = "return_exit_harness_rehabilitation"
EVIDENCE_KEY = "return_exit_harness_rehabilitation_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ReturnExitHarnessRehabilitationReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="return-exit-harness-rehabilitation-")
        self.repo = Path(self.temp.name)
        for relative in (
            "项目通用资料/正式文档",
            "项目通用资料/正式文档gpt+codex",
            "tools/task_records",
            "tools/canonical_docs",
            "docs/reviews",
            "validation/ch01_return_exit_explicit_token_consumer_recovery",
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
            "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_01/preflight_failure.json",
            "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_02/final_stop_fact_audit.json",
            "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_02/failure_classification.md",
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
            "ch01_demo_scene.gd",
            "AGENTS.md",
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        shutil.copytree(self.source / "项目通用资料/项目记忆/任务生命周期/compat", lifecycle / "compat")
        strip_r56(self.repo)
        status_path = self.repo / "项目通用资料/项目记忆/当前状态.md"
        status_path.write_text(
            status_path.read_text(encoding="utf-8").replace(
                "当前长期合同由R56（第56版正式发布）继承",
                "当前长期合同由R55（第55版正式发布）继承",
            ),
            encoding="utf-8",
        )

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
        with self.assertRaisesRegex(ValidationError, "return-exit harness-rehabilitation contract"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_exactly_one_module_changes_and_33_inherit(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual((parent["ENG-RUN-VALIDATION-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (11, 12))
        self.assertEqual(sum(current[key] == parent[key] for key in current), 33)

    def test_02_revision_two_stop_counts_are_immutable(self) -> None:
        self.assert_contract_tamper_fails("authorization_revision_2_stop", {"product_matrix_count": 1, "godot_project_process_count": 3})

    def test_03_all_four_outcomes_remain_unestablished(self) -> None:
        self.assert_contract_tamper_fails("authorization_revision_2_stop", {"outcomes_established": {"implemented": True}})

    def test_04_path_api_gap_is_frozen(self) -> None:
        self.assert_contract_tamper_fails("observed_harness_gaps", {"consumer_path_api": {"observed_invalid_call": "String.is_absolute_path()"}})

    def test_04a_successor_source_changes_do_not_rewrite_r55_history(self) -> None:
        for relative in (
            "ch01_demo_scene.gd",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/return_exit_case_consumer.gd",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/run_product_matrix.py",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/product_matrix_spec_builder.py",
        ):
            with self.subTest(relative=relative):
                path = self.repo / relative
                path.write_text(path.read_text(encoding="utf-8") + "\n# successor change\n", encoding="utf-8")
                self.assertEqual(validate_release(self.repo)["release_id"], RELEASE)

    def test_04b_r55_plan_snapshot_remains_immutable(self) -> None:
        self.assert_contract_tamper_fails(
            "byte_identity",
            {
                "source_sha256": {
                    "ch01_demo_scene.gd": "0" * 64,
                }
            },
        )

    def test_04c_r55_evidence_snapshot_remains_immutable(self) -> None:
        self.rewrite_fixed(
            EVIDENCE_KEY,
            lambda evidence: evidence["byte_identity"]["source_sha256"].update(
                {"ch01_demo_scene.gd": "0" * 64}
            ),
        )
        with self.assertRaisesRegex(ValidationError, "return-exit harness-rehabilitation evidence"):
            validate_release(self.repo)

    def test_05_identity_and_result_validation_gaps_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("observed_harness_gaps", {"consumer_result_identity": {"hardcoded_authorization_revision": 2}})

    def test_06_third_product_attempt_and_direct_rerun_are_forbidden(self) -> None:
        self.assert_contract_tamper_fails("stop_boundary", {"authorization_revision_3_allowed": True, "direct_product_matrix_rerun_allowed": True})

    def test_07_new_identity_cannot_reset_history(self) -> None:
        self.assert_contract_tamper_fails("stop_boundary", {"new_task_id_resets_history": True, "new_run_id_resets_history": True})

    def test_08_successor_implementation_is_offline_only(self) -> None:
        self.assert_contract_tamper_fails("successor_tasks", {"implementation_godot_runs": 1, "implementation_product_files_changed": True})

    def test_09_qualification_identity_and_1100_budget_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("successor_tasks", {"qualification_authorization_revision": 2, "qualification_budget": {"product_matrix_max": 1}})

    def test_10_qualification_cannot_claim_product_result(self) -> None:
        self.assert_contract_tamper_fails("successor_tasks", {"qualification_does_not_prove": []})

    def test_11_contract_authorizes_no_follow_on_execution(self) -> None:
        self.assert_contract_tamper_fails("scope", {"successor_implementation_authorized": True, "godot_runs": 1})

    def test_12_product_and_shared_core_conclusions_remain_false(self) -> None:
        self.assert_contract_tamper_fails("preserved_conclusions", {"return_exit_independently_verified": True, "shared_validation_core_overall_pass_established": True})

    def test_13_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["stop_boundary"].update({"authorization_revision_3_allowed": True}))
        with self.assertRaisesRegex(ValidationError, "return-exit harness-rehabilitation evidence"):
            validate_release(self.repo)

    def test_14_later_dynamic_status_is_not_immutable_input(self) -> None:
        path = self.repo / "项目通用资料/项目记忆/当前状态.md"
        before = path.read_bytes()
        path.write_bytes(before + b"\nR71 historical-release non-contract sentinel A.\n")
        self.assertNotEqual(before, path.read_bytes())
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)

    def test_15_later_current_pointer_text_is_not_immutable_input(self) -> None:
        path = self.repo / "项目通用资料/项目记忆/当前状态.md"
        before = path.read_bytes()
        path.write_bytes(before + b"\nR71 historical-release non-contract sentinel B.\n")
        self.assertNotEqual(before, path.read_bytes())
        self.assertEqual(validate_release(self.repo)["release_id"], RELEASE)


if __name__ == "__main__":
    unittest.main()

