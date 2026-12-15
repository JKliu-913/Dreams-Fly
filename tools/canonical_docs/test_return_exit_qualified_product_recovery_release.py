#!/usr/bin/env python3
"""Release regressions for R56 Return/Exit qualified product recovery."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from build_return_exit_qualified_product_recovery_release import contract_path_allowed
from release_test_support import strip_r57
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R56-RETURN-EXIT-QUALIFIED-PRODUCT-RECOVERY-01"
PARENT = "CH01-R55-RETURN-EXIT-HARNESS-REHABILITATION-01"
CONTRACT_KEY = "return_exit_qualified_product_recovery"
EVIDENCE_KEY = "return_exit_qualified_product_recovery_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ReturnExitQualifiedProductRecoveryReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="return-exit-qualified-product-recovery-")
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
            "AGENTS.md",
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        shutil.copytree(self.source / "项目通用资料/项目记忆/任务生命周期/compat", lifecycle / "compat")
        strip_r57(self.repo)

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
        with self.assertRaisesRegex(ValidationError, "qualified product-recovery contract"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_only_validation_contract_changes(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual((parent["ENG-RUN-VALIDATION-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (12, 13))
        self.assertEqual(sum(current[key] == parent[key] for key in current), 33)

    def test_02_old_history_and_revision_three_remain_frozen(self) -> None:
        self.assert_contract_tamper_fails("preserved_history", {"non_convergence_count": 0, "authorization_revision_3_allowed": True})

    def test_03_r55_qualification_scope_is_not_product_validation(self) -> None:
        self.assert_contract_tamper_fails("r55_qualification_fact", {"product_matrix_count": 1, "reusable_as_future_product_prerequisite": True})

    def test_04_new_identity_is_an_explicit_successor(self) -> None:
        self.assert_contract_tamper_fails("successor_tasks", {"new_target_is_explicit_successor": False, "old_non_convergence_history_preserved": False})

    def test_05_tasks_remain_strictly_serial(self) -> None:
        self.assert_contract_tamper_fails("successor_tasks", {"tasks_strictly_serial": False, "separate_lifecycle_authorizations_required": False})

    def test_06_identity_sources_are_narrow(self) -> None:
        self.assert_contract_tamper_fails("identity_externalization_contract", {"case_manifest_is_authorization_source": True, "arbitrary_acceptance_target_allowed": True})

    def test_07_old_identity_and_unsafe_paths_are_rejected(self) -> None:
        self.assert_contract_tamper_fails("identity_externalization_contract", {"old_acceptance_target_reuse_allowed": True, "path_escape_or_symlink_allowed": True})

    def test_08_budget_is_one_one_one_zero(self) -> None:
        self.assert_contract_tamper_fails("validation_chain", {"budget": {"cold_import_max": 2}})

    def test_09_matrix_and_screenshot_counts_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("validation_chain", {"budget": {"product_matrix_case_count": 19, "expected_screenshot_count": 7}})

    def test_10_failure_stops_without_rerun(self) -> None:
        self.assert_contract_tamper_fails("validation_chain", {"failure_stops_without_same_task_repair_or_rerun": False})

    def test_11_product_conclusion_remains_unestablished(self) -> None:
        self.assert_contract_tamper_fails("preserved_conclusions", {"return_exit_independently_verified": True})

    def test_12_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["preserved_history"].update({"new_identity_resets_history": True}))
        with self.assertRaisesRegex(ValidationError, "qualified product-recovery evidence"):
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
        self.assertTrue(contract_path_allowed("项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0013.md"))
        self.assertFalse(contract_path_allowed("ch01_demo_scene.gd"))
        self.assertFalse(contract_path_allowed("validation/ch01_return_exit_explicit_token_consumer_recovery/run_product_matrix.py"))
        self.assertFalse(contract_path_allowed("tools/godot_validation/output_layout.py"))


if __name__ == "__main__":
    unittest.main()

