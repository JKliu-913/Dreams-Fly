#!/usr/bin/env python3
"""Release regressions for R46 validation execution contract consolidation."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from release_test_support import strip_r47
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R46-VALIDATION-EXECUTION-CONTRACT-CONSOLIDATION-01"
PARENT = "CH01-R45-HIGH-IMPACT-UNCERTAINTY-THREE-WAY-REVIEW-01"
CHANGED = {"GOV-CLOSEOUT-001", "ENG-RUN-VALIDATION-001"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ValidationExecutionContractReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="validation-execution-contract-release-")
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
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        strip_r47(self.repo)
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
            lambda plan: plan["validation_execution_contract"].update({key: value}),
        )
        with self.assertRaisesRegex(ValidationError, "validation execution contract boundary"):
            validate_release(self.repo)

    def test_00_r45_and_r46_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_exact_two_module_delta(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual(set(current), set(parent))
        self.assertEqual({module_id for module_id in current if current[module_id] != parent[module_id]}, CHANGED)
        for module_id in CHANGED:
            self.assertEqual(parent[module_id]["revision"], 5)
            self.assertEqual(current[module_id]["revision"], 6)
        self.assertTrue(all(current[module_id] == parent[module_id] for module_id in current if module_id not in CHANGED))

    def test_02_wrong_parent_fails(self) -> None:
        value = self.manifest()
        value["parent_release_id"] = "CH01-R44-STATUS-META-DRAFT-DESIGN-01"
        self.rewrite_manifest(value)
        with self.assertRaisesRegex(ValidationError, "parent"):
            validate_release(self.repo)

    def test_03_third_module_change_fails(self) -> None:
        value = self.manifest()
        next(item for item in value["modules"] if item["module_id"] == "GD-MAP-001")["related"] = []
        self.rewrite_manifest(value)
        with self.assertRaises(ValidationError):
            validate_release(self.repo)

    def test_04_module_hash_forgery_fails(self) -> None:
        value = self.manifest()
        next(item for item in value["modules"] if item["module_id"] == "ENG-RUN-VALIDATION-001")["sha256"] = "0" * 64
        self.rewrite_manifest(value)
        with self.assertRaises(ValidationError):
            validate_release(self.repo)

    def test_05_new_evidence_cannot_bypass_two_attempt_stop(self) -> None:
        self.assert_contract_tamper_fails("non_convergence", {
            "acceptance_target_attempt_limit": 2,
            "new_evidence_exception_allowed": True,
            "new_task_or_run_id_resets_count": False,
            "harness_rename_resets_count": False,
        })

    def test_06_run_id_cannot_become_authority(self) -> None:
        self.assert_contract_tamper_fails("run_id_is_authority", True)

    def test_07_entry_cannot_claim_global_exactly_once(self) -> None:
        self.assert_contract_tamper_fails("global_exactly_once_claimed", True)

    def test_08_formal_matrix_cannot_auto_retry(self) -> None:
        self.assert_contract_tamper_fails("formal_matrix_automatic_retries", 1)

    def test_09_future_hash_or_parallel_spec_cannot_be_enabled(self) -> None:
        self.assert_contract_tamper_fails("future_hash_prefill_allowed", True)

    def test_10_unknown_impact_must_invalidate(self) -> None:
        self.assert_contract_tamper_fails("unknown_missing_or_unclear_impact_invalidates", False)

    def test_11_receipt_dimensions_remain_telemetry(self) -> None:
        self.assert_contract_tamper_fails("receipt_dimensions_role", "lifecycle_status")

    def test_12_case_not_run_cannot_ignore_infrastructure(self) -> None:
        self.assert_contract_tamper_fails("case_not_run_continue_requirements", ["cases_independent"])

    def test_13_exit_zero_cannot_qualify_harness(self) -> None:
        self.assert_contract_tamper_fails("exit_zero_alone_passes", True)

    def test_14_evidence_and_routes_are_explicit(self) -> None:
        self.rewrite_fixed(
            "validation_execution_contract_evidence",
            lambda evidence: evidence.update({"tool_pass_promotes_product_outcomes": True}),
        )
        with self.assertRaisesRegex(ValidationError, "validation execution contract evidence"):
            validate_release(self.repo)


if __name__ == "__main__":
    unittest.main()

