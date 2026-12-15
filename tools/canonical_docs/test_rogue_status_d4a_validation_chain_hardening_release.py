#!/usr/bin/env python3
"""Release regressions for R50 D4A validation-chain hardening contract."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from release_test_support import strip_r51
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R50-ROGUE-STATUS-D4A-VALIDATION-CHAIN-HARDENING-01"
PARENT = "CH01-R49-ROGUE-STATUS-D4A-MOUSE-PLAYER-REACHABILITY-01"
CONTRACT_KEY = "rogue_status_d4a_validation_chain_hardening"
EVIDENCE_KEY = "rogue_status_d4a_validation_chain_hardening_evidence"
TRANSFER = "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class RogueStatusD4AValidationChainHardeningReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="rogue-status-d4a-validation-chain-hardening-")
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
            f"{TRANSFER}/archive_manifest.json",
            f"{TRANSFER}/replay_result.json",
            f"{TRANSFER}/restore_verification.json",
            f"{TRANSFER}/product_candidate.patch",
            f"{TRANSFER}/validation_harness_candidate.patch",
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        strip_r51(self.repo)
        (self.repo / "项目通用资料/正式文档/releases/CURRENT").write_text(RELEASE + "\n", encoding="ascii")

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

    def assert_contract_tamper_fails(self, key: str, value: object) -> None:
        self.rewrite_fixed(
            "task_order_plan",
            lambda plan: plan[CONTRACT_KEY].update({key: value}),
        )
        with self.assertRaisesRegex(ValidationError, "D4A validation-chain hardening boundary"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_only_validation_module_changes(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual(set(current), set(parent))
        self.assertEqual(
            {module_id for module_id in current if current[module_id] != parent[module_id]},
            {"ENG-RUN-VALIDATION-001"},
        )
        self.assertEqual(parent["ENG-RUN-VALIDATION-001"]["revision"], 7)
        self.assertEqual(current["ENG-RUN-VALIDATION-001"]["revision"], 8)

    def test_02_release_cannot_authorize_or_run_product(self) -> None:
        self.assert_contract_tamper_fails(
            "scope",
            {"implementation_authorized": True, "godot_runs": 1, "product_patch_replayed": True},
        )

    def test_03_attempt_count_cannot_reset(self) -> None:
        self.assert_contract_tamper_fails(
            "preserved_attempts",
            {"non_convergent_attempt_count": 0, "new_task_worktree_run_id_resets_count": True},
        )

    def test_04_revision_one_counts_and_classification_are_frozen(self) -> None:
        self.assert_contract_tamper_fails(
            "preserved_attempts",
            {"authorization_revision_1": {"classification": "production_defect", "product_matrix_runs": 0}},
        )

    def test_05_revision_two_project_load_cannot_be_invented(self) -> None:
        self.assert_contract_tamper_fails(
            "preserved_attempts",
            {"authorization_revision_2": {"qualification_project_loads": 1, "product_matrix_runs": 1}},
        )

    def test_06_patch_order_and_hashes_cannot_drift(self) -> None:
        self.assert_contract_tamper_fails(
            "frozen_replay",
            {"apply_order": ["validation_harness_candidate", "product_candidate"]},
        )

    def test_07_frozen_patch_bytes_are_verified(self) -> None:
        patch_path = self.repo / f"{TRANSFER}/product_candidate.patch"
        patch_path.write_bytes(patch_path.read_bytes() + b"\n")
        with self.assertRaisesRegex(ValidationError, "frozen patch mismatch"):
            validate_release(self.repo)

    def test_08_static_risk_cannot_be_preclassified_as_product_defect(self) -> None:
        self.assert_contract_tamper_fails(
            "typed_null_static_gate",
            {"current_product_defect_classified": True, "required_before_product_matrix": False},
        )

    def test_09_old_cold_import_cannot_be_reused(self) -> None:
        self.assert_contract_tamper_fails(
            "fresh_environment_chain",
            {"revision_1_cold_import_reusable": True, "new_cold_import_evidence_required": False},
        )

    def test_10_future_identity_is_revision_three_and_not_initialized(self) -> None:
        self.assert_contract_tamper_fails(
            "future_implementation_identity",
            {"authorization_revision": 4, "initialized": True},
        )

    def test_11_revision_three_budget_cannot_gain_retries(self) -> None:
        self.assert_contract_tamper_fails(
            "revision_3_budget",
            {"formal_product_matrix_max": 2, "automatic_retries": 1},
        )

    def test_12_qualification_cannot_replace_product_matrix(self) -> None:
        self.assert_contract_tamper_fails(
            "stage_separation",
            {"qualification_cannot_substitute_product_matrix": False},
        )

    def test_13_fourth_similar_attempt_remains_forbidden(self) -> None:
        self.assert_contract_tamper_fails(
            "final_stop_rule",
            {"revision_3_is_last_structural_reopening": False, "fourth_similar_attempt_allowed": True},
        )

    def test_14_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(
            EVIDENCE_KEY,
            lambda evidence: evidence["scope"].update({"godot_runs": 1}),
        )
        with self.assertRaisesRegex(ValidationError, "D4A validation-chain hardening evidence"):
            validate_release(self.repo)

    def test_15_historical_failure_source_tamper_fails(self) -> None:
        source = self.repo / "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/failure_classification.md"
        source.write_text(source.read_text(encoding="utf-8") + "\n篡改\n", encoding="utf-8")
        with self.assertRaisesRegex(ValidationError, "historical evidence hash mismatch"):
            validate_release(self.repo)


if __name__ == "__main__":
    unittest.main()

