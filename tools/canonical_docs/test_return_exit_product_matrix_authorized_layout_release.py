#!/usr/bin/env python3
"""Release regressions for R54 Return/Exit authorized product-matrix layout."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from release_test_support import strip_r55
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R54-RETURN-EXIT-PRODUCT-MATRIX-AUTHORIZED-LAYOUT-01"
PARENT = "CH01-R53-RETURN-EXIT-INDEPENDENT-VALIDATION-RECOVERY-01"
CONTRACT_KEY = "return_exit_product_matrix_authorized_layout"
EVIDENCE_KEY = "return_exit_product_matrix_authorized_layout_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ReturnExitProductMatrixAuthorizedLayoutReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="return-exit-authorized-layout-")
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
            "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_01/preflight_failure.json",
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
        shutil.copytree(
            self.source / "项目通用资料/项目记忆/任务生命周期/compat",
            lifecycle / "compat",
        )
        strip_r55(self.repo)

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
        with self.assertRaisesRegex(ValidationError, "return-exit authorized-layout contract"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_exactly_one_engineering_module_changes(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual((parent["ENG-RUN-VALIDATION-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (10, 11))

    def test_02_gameplay_and_architecture_modules_are_inherited(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        for module_id in ("ENG-ARCH-001", "GD-RUN-FLOW-001", "GD-RESULTS-001", "GD-LOBBY-001"):
            self.assertEqual(current[module_id], parent[module_id])

    def test_03_revision_one_zero_run_stop_is_immutable(self) -> None:
        self.assert_contract_tamper_fails("authorization_revision_1_stop", {"godot_process_count": 1})

    def test_04_canonical_task_root_derivation_is_frozen(self) -> None:
        self.assert_contract_tamper_fails("canonical_evidence_root", {"leaf_derivation": "task_id"})

    def test_05_uppercase_symlink_and_escape_routes_are_forbidden(self) -> None:
        self.assert_contract_tamper_fails(
            "canonical_evidence_root",
            {"second_uppercase_task_root_allowed": True, "symbolic_link_allowed": True, "path_escape_allowed": True},
        )

    def test_06_pre_spec_requires_all_bindings(self) -> None:
        self.assert_contract_tamper_fails("product_pre_spec", {"bindings": ["product_hash"]})

    def test_07_product_stage_uses_four_field_authorization(self) -> None:
        self.assert_contract_tamper_fails("product_stage_reservation", {"stage": "matrix"})

    def test_08_reservation_cannot_precede_validation(self) -> None:
        self.assert_contract_tamper_fails("product_stage_reservation", {"prior_evidence_validated_before_reservation": False})

    def test_09_reserved_stage_must_end_once_and_cannot_rerun(self) -> None:
        self.assert_contract_tamper_fails("product_stage_reservation", {"terminal_record_required_for": ["success"], "rerun_after_reservation": True})

    def test_10_python_cannot_become_product_oracle(self) -> None:
        self.assert_contract_tamper_fails("orchestration_boundary", {"python_decides_product_business_result": True})

    def test_11_revision_two_identity_budget_and_history_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("successor_tasks", {"authorization_revision": 1, "inherits_revision_1_stop": False})

    def test_12_process_budget_and_no_retry_are_frozen(self) -> None:
        self.assert_contract_tamper_fails("successor_tasks", {"budget": {"godot_process_max": 23, "automatic_retries": 1}})

    def test_13_product_and_shared_core_claims_remain_false(self) -> None:
        self.assert_contract_tamper_fails("preserved_conclusions", {"return_exit_independently_verified": True, "shared_validation_core_overall_pass_established": True})

    def test_14_contract_release_cannot_authorize_implementation_or_godot(self) -> None:
        self.assert_contract_tamper_fails("scope", {"implementation_authorized": True, "godot_runs": 1})

    def test_15_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["scope"].update({"product_validation_authorized": True}))
        with self.assertRaisesRegex(ValidationError, "return-exit authorized-layout evidence"):
            validate_release(self.repo)

    def test_16_later_dynamic_status_is_not_immutable_input(self) -> None:
        path = self.repo / "项目通用资料/项目记忆/当前状态.md"
        before = path.read_bytes()
        path.write_bytes(before + b"\nR71 historical-release non-contract sentinel.\n")
        self.assertNotEqual(before, path.read_bytes())
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)


if __name__ == "__main__":
    unittest.main()

