#!/usr/bin/env python3
"""Release regressions for R51 canonical-truth and validation recovery."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R51-CANONICAL-TRUTH-VALIDATION-RECOVERY-01"
PARENT = "CH01-R50-ROGUE-STATUS-D4A-VALIDATION-CHAIN-HARDENING-01"
CONTRACT_KEY = "canonical_truth_validation_recovery"
EVIDENCE_KEY = "canonical_truth_validation_recovery_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class CanonicalTruthValidationRecoveryReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="canonical-truth-validation-recovery-")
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
        shutil.copy2(self.source / "项目通用资料/项目记忆/任务生命周期/legacy-compat.json", lifecycle / "legacy-compat.json")
        shutil.copy2(self.source / "项目通用资料/项目记忆/任务生命周期/todo-static.md", lifecycle / "todo-static.md")
        shutil.copytree(self.source / "项目通用资料/项目记忆/任务生命周期/compat", lifecycle / "compat")
        for relative in (
            "AGENTS.md",
            "项目通用资料/项目记忆/当前状态.md",
            "项目通用资料/项目记忆/资源包状态索引.md",
            "项目通用资料/项目记忆/系统化开发执行口径.md",
            "项目通用资料/项目记忆/历史/执行回传/2026-07.md",
            "项目通用资料/项目记忆/历史/执行回传/2026-08.md",
            "项目通用资料/项目记忆/执行回传记录.md",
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
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)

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
        self.rewrite_fixed(
            "task_order_plan",
            lambda plan: plan[CONTRACT_KEY][section].update(values),
        )
        with self.assertRaisesRegex(ValidationError, "canonical truth validation recovery boundary"):
            validate_release(self.repo, RELEASE, _validate_all_published=False)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, RELEASE)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_exactly_two_modules_change(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual(set(current), set(parent))
        self.assertEqual(
            {module_id for module_id in current if current[module_id] != parent[module_id]},
            {"GD-RESULTS-001", "ENG-RUN-VALIDATION-001"},
        )
        self.assertEqual((current["GD-RESULTS-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (3, 9))

    def test_02_run_flow_is_inherited_byte_identically(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual(current["GD-RUN-FLOW-001"], parent["GD-RUN-FLOW-001"])

    def test_03_result_return_truth_cannot_regress(self) -> None:
        self.assert_contract_tamper_fails("result_page_truth", {"defeat_offers_return_hall": False})

    def test_04_shared_core_overall_pass_cannot_be_invented(self) -> None:
        self.assert_contract_tamper_fails("shared_validation_truth", {"overall_pass_established": True})

    def test_05_d4a_revision_three_counts_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("d4a_revision_3_stop", {"project_process_count": 1, "product_matrix_runs": 1})

    def test_06_fourth_similar_attempt_remains_forbidden(self) -> None:
        self.assert_contract_tamper_fails("d4a_revision_3_stop", {"fourth_similar_attempt_allowed": True})

    def test_07_collectors_cannot_own_root_creation(self) -> None:
        self.assert_contract_tamper_fails("evidence_root_recovery", {"preparation_owner": "cold_import_collector", "cold_import_or_qualification_creates_root": True})

    def test_08_broad_recursive_creation_remains_forbidden(self) -> None:
        self.assert_contract_tamper_fails("evidence_root_recovery", {"recursive_broad_ancestor_creation_allowed": True})

    def test_09_path_escape_and_race_guards_are_required(self) -> None:
        self.assert_contract_tamper_fails("evidence_root_recovery", {"path_identity": {"symlink_escape_rejected": False}})

    def test_10_future_work_is_not_authorized(self) -> None:
        self.assert_contract_tamper_fails("future_stage_separation", {"r51_authorizes_implementation": True})

    def test_11_future_real_environment_budget_excludes_product_matrix(self) -> None:
        self.assert_contract_tamper_fails("future_stage_separation", {"real_environment_budget": {"product_matrix_max": 1}})

    def test_12_scope_cannot_change_product_or_validation_executable(self) -> None:
        self.assert_contract_tamper_fails("scope", {"godot_product_files_changed": True, "godot_validation_tool_executable_behavior_changed": True, "godot_runs": 1})

    def test_13_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["scope"].update({"godot_runs": 1}))
        with self.assertRaisesRegex(ValidationError, "canonical truth validation recovery evidence"):
            validate_release(self.repo, RELEASE, _validate_all_published=False)

    def test_14_historical_source_tamper_fails(self) -> None:
        source = self.repo / "docs/validation/ch01_rogue_status_d4a_contract_hardened_rev3_implementation_01/failure_classification.md"
        source.write_text(source.read_text(encoding="utf-8") + "\n篡改\n", encoding="utf-8")
        with self.assertRaisesRegex(ValidationError, "historical evidence hash mismatch"):
            validate_release(self.repo, RELEASE, _validate_all_published=False)

    def test_15_dynamic_status_cannot_claim_shared_core_pass(self) -> None:
        path = self.repo / "项目通用资料/项目记忆/当前状态.md"
        path.write_text(path.read_text(encoding="utf-8").replace("整体PASS（通过）仍未建立", "整体PASS（通过）已建立"), encoding="utf-8")
        with self.assertRaisesRegex(ValidationError, "dynamic status mismatch"):
            validate_release(self.repo, RELEASE, _validate_all_published=False)

    def test_16_mapping_and_sidecar_corrections_are_required(self) -> None:
        mapping = self.repo / "docs/reviews/validation_execution_optimization_final_mapping_01/README.md"
        mapping.write_text(mapping.read_text(encoding="utf-8").replace("状态：已闭环", "状态：待策划复审"), encoding="utf-8")
        self.rewrite_fixed(
            EVIDENCE_KEY,
            lambda evidence: next(
                item for item in evidence["historical_evidence"]
                if item["path"] == "docs/reviews/validation_execution_optimization_final_mapping_01/README.md"
            ).update({"sha256": digest(mapping)}),
        )
        with self.assertRaisesRegex(ValidationError, "mapping mismatch"):
            validate_release(self.repo, RELEASE, _validate_all_published=False)

    def test_17_todo_static_sidecar_count_is_209(self) -> None:
        todo = self.repo / "项目通用资料/项目记忆/任务生命周期/todo-static.md"
        todo.write_text(todo.read_text(encoding="utf-8").replace("209 份相邻", "208 份相邻"), encoding="utf-8")
        with self.assertRaisesRegex(ValidationError, "sidecar count mismatch"):
            validate_release(self.repo, RELEASE, _validate_all_published=False)


if __name__ == "__main__":
    unittest.main()

