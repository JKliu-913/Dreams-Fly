#!/usr/bin/env python3
"""Release regressions for CH01-R39-VALIDATION-HARNESS-PREFLIGHT-01."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from validate_canonical_release import ValidationError, validate_release
from release_test_support import strip_r40


RELEASE = "CH01-R39-VALIDATION-HARNESS-PREFLIGHT-01"
PARENT = "CH01-R38-WINDOW-ROLE-RESEARCH-ROUTING-01"
CHANGED = {"ENG-RUN-VALIDATION-001"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ValidationHarnessPreflightReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="validation-harness-preflight-release-")
        self.repo = Path(self.temp.name)
        for relative in (
            "项目通用资料/正式文档",
            "项目通用资料/正式文档gpt+codex",
            "tools/task_records",
            "tools/canonical_docs",
        ):
            shutil.copytree(self.source / relative, self.repo / relative)
        lifecycle = self.repo / "项目通用资料/项目记忆/任务生命周期"
        lifecycle.mkdir(parents=True)
        shutil.copy2(self.source / "项目通用资料/项目记忆/任务生命周期/legacy-compat.json", lifecycle / "legacy-compat.json")
        shutil.copytree(self.source / "项目通用资料/项目记忆/任务生命周期/compat", lifecycle / "compat")
        for relative in (
            "项目通用资料/项目记忆/当前状态.md",
            "项目通用资料/项目记忆/资源包状态索引.md",
            "项目通用资料/项目记忆/历史/执行回传/2026-07.md",
            "项目通用资料/项目记忆/历史/执行回传/2026-08.md",
            "项目通用资料/项目记忆/执行回传记录.md",
            "docs/reviews/gdd_legacy_design_recovery_01/README.md",
            "docs/reviews/gdd_legacy_design_recovery_01/source-section-disposition.md",
            "docs/reviews/gdd_tower_meta_progression_design_01/README.md",
            "docs/reviews/gdd_tower_meta_storage_deferral_01/README.md",
            "docs/reviews/gdd_tower_choice_tooltip_design_01/README.md",
            "docs/reviews/gdd_hero_system_design_01/README.md",
            "docs/reviews/gov_window_role_research_routing_01/README.md",
            "docs/reviews/gov_validation_harness_failure_prevention_01/README.md",
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        strip_r40(self.repo)
        (self.repo / "项目通用资料/正式文档/releases/CURRENT").write_text(RELEASE + "\n", encoding="ascii")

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

    def assert_boundary_tamper_fails(self, key: str, value: object) -> None:
        self.rewrite_fixed(
            "task_order_plan",
            lambda plan: plan["validation_harness_preflight_boundary"].update({key: value}),
        )
        with self.assertRaisesRegex(ValidationError, "validation-harness preflight boundary"):
            validate_release(self.repo)

    def test_00_r26_through_r39_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo)["release_id"], RELEASE)
        for release in (RELEASE, PARENT, "CH01-R37-HERO-SYSTEM-DESIGN-01", "CH01-R26-CANONICAL-01"):
            self.assertEqual(validate_release(self.repo, release)["release_id"], release)

    def test_01_exact_one_module_delta(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual(set(current), set(parent))
        self.assertEqual({module_id for module_id in current if current[module_id] != parent[module_id]}, CHANGED)
        self.assertEqual(current["ENG-RUN-VALIDATION-001"]["revision"], 4)
        self.assertTrue(all(current[module_id] == parent[module_id] for module_id in current if module_id not in CHANGED))

    def test_02_wrong_parent_fails(self) -> None:
        value = self.manifest()
        value["parent_release_id"] = "CH01-R37-HERO-SYSTEM-DESIGN-01"
        self.rewrite_manifest(value)
        with self.assertRaisesRegex(ValidationError, "parent"):
            validate_release(self.repo)

    def test_03_second_module_change_fails(self) -> None:
        value = self.manifest()
        next(item for item in value["modules"] if item["module_id"] == "GD-MAP-001")["related"] = []
        self.rewrite_manifest(value)
        with self.assertRaises(ValidationError):
            validate_release(self.repo)

    def test_04_module_hash_forgery_fails(self) -> None:
        value = self.manifest()
        next(item for item in value["modules"] if item["module_id"] == "ENG-RUN-VALIDATION-001")["sha256"] = "0" * 64
        self.rewrite_manifest(value)
        with self.assertRaisesRegex(ValidationError, "module hash"):
            validate_release(self.repo)

    def test_05_nonexistent_api_preflight_gap_fails(self) -> None:
        self.assert_boundary_tamper_fails("api_and_type_existence_preflight_required", False)

    def test_06_wrong_timepoint_contract_fails(self) -> None:
        self.assert_boundary_tamper_fails("before_after_timepoint_table_required", False)

    def test_07_fixed_assertion_count_drift_fails(self) -> None:
        self.assert_boundary_tamper_fails("derived_assertion_count_required", False)

    def test_08_harness_or_environment_failure_cannot_modify_product(self) -> None:
        self.assert_boundary_tamper_fails("product_freeze_on_harness_or_environment_defect", False)

    def test_09_geometry_visibility_cannot_replace_real_input(self) -> None:
        self.assert_boundary_tamper_fails("real_input_signal_business_state_required", False)

    def test_10_missing_or_stale_host_cannot_start_matrix(self) -> None:
        self.assert_boundary_tamper_fails("environment_readiness_before_expensive_matrix", False)

    def test_11_release_test_cannot_claim_godot_behavior_run(self) -> None:
        self.assert_boundary_tamper_fails("release_tests_claim_godot_behavior_execution", True)

    def test_12_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(
            "validation_harness_preflight_evidence",
            lambda evidence: evidence.update({"product_freeze_on_harness_or_environment_defect": False}),
        )
        with self.assertRaisesRegex(ValidationError, "validation-harness preflight evidence"):
            validate_release(self.repo)

    def test_13_module_semantics_are_explicit(self) -> None:
        text = (self.repo / "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0004.md").read_text(encoding="utf-8")
        for fragment in (
            "Production Contract（生产合同）与 Validation Contract（验证合同）",
            "Environment Readiness Preflight（环境就绪预检）",
            "Validation Harness Preflight（验证器预检）",
            "禁止维护第二个固定总数常量",
            "几何可见与处于视口内不能单独证明未遮挡或可点击",
            "`production_defect`（生产缺陷）、`harness_defect`（验证器缺陷）、`environment_defect`（环境缺陷）、`contract_gap`（合同缺口）或 `unclassified`（未分类）",
            "product hash + harness hash + environment fingerprint",
            "受跟踪候选字节不变、没有闭包外未跟踪 sidecar",
            "产品开发轮、验证器修复轮、环境恢复轮与机械生命周期轮",
            "合同结构测试只能证明本节字段",
        ):
            self.assertIn(fragment, text)


if __name__ == "__main__":
    unittest.main()

