#!/usr/bin/env python3
"""Release regressions for R53 Return/Exit independent-validation recovery."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from release_test_support import strip_r54
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R53-RETURN-EXIT-INDEPENDENT-VALIDATION-RECOVERY-01"
PARENT = "CH01-R52-DYNAMIC-STATUS-VALIDATOR-DECOUPLING-01"
CONTRACT_KEY = "return_exit_independent_validation_recovery"
EVIDENCE_KEY = "return_exit_independent_validation_recovery_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ReturnExitIndependentValidationRecoveryReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="return-exit-recovery-")
        self.repo = Path(self.temp.name)
        for relative in (
            "项目通用资料/正式文档",
            "项目通用资料/正式文档gpt+codex",
            "tools/task_records",
            "tools/canonical_docs",
            "docs/reviews",
        ):
            shutil.copytree(self.source / relative, self.repo / relative)
        strip_r54(self.repo)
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
        with self.assertRaisesRegex(ValidationError, "return-exit recovery contract"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_exactly_two_engineering_modules_change(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-ARCH-001", "ENG-RUN-VALIDATION-001"})
        self.assertEqual((current["ENG-ARCH-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (9, 10))

    def test_02_gameplay_modules_are_inherited(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        for module_id in ("GD-RUN-FLOW-001", "GD-RESULTS-001", "GD-LOBBY-001"):
            self.assertEqual(current[module_id], parent[module_id])

    def test_03_token_must_be_exactly_once(self) -> None:
        self.assert_contract_tamper_fails("validation_seam", {"activation_occurrence_required": 2})

    def test_04_unknown_outcome_cannot_be_accepted(self) -> None:
        self.assert_contract_tamper_fails("validation_seam", {"accepted_outcomes": ["victory", "defeat", "draw"]})

    def test_05_preconditions_cannot_be_weakened(self) -> None:
        self.assert_contract_tamper_fails("validation_seam", {"preconditions": ["run_ready"]})

    def test_06_failure_must_be_side_effect_free(self) -> None:
        self.assert_contract_tamper_fails("validation_seam", {"failure_has_zero_side_effects": False})

    def test_07_success_must_use_existing_terminal_flow(self) -> None:
        self.assert_contract_tamper_fails("validation_seam", {"success_delegates_existing_terminal_flow_only": False})

    def test_08_forbidden_player_or_second_cleanup_expansion_fails(self) -> None:
        self.assert_contract_tamper_fails("forbidden_expansion", {"player_button": True, "second_cleanup_path": True})

    def test_09_history_cannot_be_reset_or_old_patch_replayed(self) -> None:
        self.assert_contract_tamper_fails("history_preservation", {"old_patch_replayed": True, "new_identity_resets_non_convergence_history": True})

    def test_10_successor_tasks_are_not_authorized(self) -> None:
        self.assert_contract_tamper_fails("serial_tasks", {"implementation_task_initialized_or_authorized": True})

    def test_11_future_budget_and_stage_separation_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("future_validation", {"budget": {"product_matrix_max": 2, "automatic_retries": 1}})

    def test_12_shared_core_and_full_run_cannot_be_claimed(self) -> None:
        self.assert_contract_tamper_fails("future_validation", {"shared_validation_core_overall_pass_established": True, "normal_speed_human_full_run_verified": True})

    def test_13_product_and_godot_scope_remain_zero(self) -> None:
        self.assert_contract_tamper_fails("scope", {"godot_product_files_changed": True, "godot_runs": 1})

    def test_14_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["scope"].update({"product_validation_authorized": True}))
        with self.assertRaisesRegex(ValidationError, "return-exit recovery evidence"):
            validate_release(self.repo)

    def test_15_later_dynamic_status_is_not_immutable_input(self) -> None:
        path = self.repo / "项目通用资料/项目记忆/当前状态.md"
        before = path.read_bytes()
        path.write_bytes(before + b"\nR71 historical-release non-contract sentinel.\n")
        self.assertNotEqual(before, path.read_bytes())
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)


if __name__ == "__main__":
    unittest.main()

