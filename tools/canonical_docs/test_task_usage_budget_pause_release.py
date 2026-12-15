#!/usr/bin/env python3
"""Release regressions for CH01-R40-TASK-USAGE-BUDGET-PAUSE-01."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from release_test_support import strip_r41
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R40-TASK-USAGE-BUDGET-PAUSE-01"
PARENT = "CH01-R39-VALIDATION-HARNESS-PREFLIGHT-01"
CHANGED = {"GOV-CLOSEOUT-001"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class TaskUsageBudgetPauseReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="task-usage-budget-pause-release-")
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
            "AGENTS.md",
            "项目通用资料/项目记忆/当前状态.md",
            "项目通用资料/项目记忆/资源包状态索引.md",
            "项目通用资料/项目记忆/系统化开发执行口径.md",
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
            "docs/reviews/gov_task_usage_budget_pause_01/README.md",
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        strip_r41(self.repo)
        (self.repo / "项目通用资料/正式文档/releases/CURRENT").write_text(RELEASE + "\n", encoding="ascii")
        (self.repo / "项目通用资料/正式文档/catalog/module-catalog.json").write_bytes(
            (self.repo / f"项目通用资料/正式文档/releases/{RELEASE}-assets/module-catalog.json").read_bytes()
        )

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
            lambda plan: plan["task_usage_budget_pause_boundary"].update({key: value}),
        )
        with self.assertRaisesRegex(ValidationError, "task-usage budget pause boundary"):
            validate_release(self.repo)

    def test_00_r26_through_r40_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo)["release_id"], RELEASE)
        for release in (RELEASE, PARENT, "CH01-R38-WINDOW-ROLE-RESEARCH-ROUTING-01", "CH01-R26-CANONICAL-01"):
            self.assertEqual(validate_release(self.repo, release)["release_id"], release)

    def test_01_exact_one_module_delta(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual(set(current), set(parent))
        self.assertEqual({module_id for module_id in current if current[module_id] != parent[module_id]}, CHANGED)
        self.assertEqual(current["GOV-CLOSEOUT-001"]["revision"], 4)
        self.assertTrue(all(current[module_id] == parent[module_id] for module_id in current if module_id not in CHANGED))

    def test_02_wrong_parent_fails(self) -> None:
        value = self.manifest()
        value["parent_release_id"] = "CH01-R38-WINDOW-ROLE-RESEARCH-ROUTING-01"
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
        next(item for item in value["modules"] if item["module_id"] == "GOV-CLOSEOUT-001")["sha256"] = "0" * 64
        self.rewrite_manifest(value)
        with self.assertRaisesRegex(ValidationError, "module hash"):
            validate_release(self.repo)

    def test_05_remaining_allowance_cannot_be_threshold_basis(self) -> None:
        self.assert_boundary_tamper_fails("threshold_basis", "remaining_allowance")

    def test_06_threshold_cannot_drift_from_ten_percent(self) -> None:
        self.assert_boundary_tamper_fails("threshold_formula", "(current_monthly_used-task_start_monthly_used)/current_monthly_limit>=0.20")

    def test_07_account_delta_cannot_claim_exact_task_attribution(self) -> None:
        self.assert_boundary_tamper_fails("account_delta_is_exact_task_attribution", True)

    def test_08_single_chat_cannot_claim_complete_cross_window_total(self) -> None:
        self.assert_boundary_tamper_fails("single_chat_estimate_is_complete_task_total", True)

    def test_09_unavailable_cannot_claim_below_threshold(self) -> None:
        self.assert_boundary_tamper_fails("unavailable_can_claim_below_threshold", True)

    def test_10_objective_deviation_trigger_cannot_be_removed(self) -> None:
        self.assert_boundary_tamper_fails("objective_plan_deviation_triggers", ["second_expensive_matrix_for_same_tuple"])

    def test_11_resume_cannot_reset_usage_or_deviation(self) -> None:
        self.assert_boundary_tamper_fails("resume_resets_usage_or_deviation", True)

    def test_12_second_commit_preapproval_cannot_include_fast_forward(self) -> None:
        self.assert_boundary_tamper_fails("second_commit_preapproval_includes_fast_forward", True)

    def test_13_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(
            "task_usage_budget_pause_evidence",
            lambda evidence: evidence.update({"unavailable_can_claim_below_threshold": True}),
        )
        with self.assertRaisesRegex(ValidationError, "task-usage budget pause evidence"):
            validate_release(self.repo)

    def test_14_module_and_routes_are_explicit(self) -> None:
        module = (self.repo / "项目通用资料/正式文档/domains/gov/GOV-CLOSEOUT-001/r0004.md").read_text(encoding="utf-8")
        guide = (self.repo / "项目通用资料/项目记忆/系统化开发执行口径.md").read_text(encoding="utf-8")
        agents = (self.repo / "AGENTS.md").read_text(encoding="utf-8")
        for fragment in (
            "账户周期增量可能包含同期其他任务，只能作为保守上界",
            "`measurement_confidence`（测量可信度）",
            "不可用时不得声称“未达到 10%”",
            "继续授权不重置已用增量或已发生的计划偏离",
            "该预授权不包含第二笔快进合入",
        ):
            self.assertIn(fragment, module)
        for fragment in (
            "usage_baseline（用量基线）",
            "planned_expensive_runs（计划昂贵运行次数）",
            "第二笔提交仍须回传 SHA",
        ):
            self.assertIn(fragment, guide)
        self.assertIn("Every formal task resolves `GOV-CLOSEOUT-001`", agents)


if __name__ == "__main__":
    unittest.main()

