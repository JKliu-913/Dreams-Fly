#!/usr/bin/env python3
"""Release regressions for R45 high-impact uncertainty three-way review."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from release_test_support import strip_r46
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R45-HIGH-IMPACT-UNCERTAINTY-THREE-WAY-REVIEW-01"
PARENT = "CH01-R44-STATUS-META-DRAFT-DESIGN-01"
CHANGED = {"GOV-CLOSEOUT-001"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class HighImpactUncertaintyThreeWayReviewReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="high-impact-uncertainty-review-release-")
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
        strip_r46(self.repo)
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
            lambda plan: plan["high_impact_uncertainty_review_boundary"].update({key: value}),
        )
        with self.assertRaisesRegex(ValidationError, "high-impact uncertainty review boundary"):
            validate_release(self.repo)

    def test_00_r44_and_r45_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_exact_one_module_delta(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual(set(current), set(parent))
        self.assertEqual({module_id for module_id in current if current[module_id] != parent[module_id]}, CHANGED)
        self.assertEqual(parent["GOV-CLOSEOUT-001"]["revision"], 4)
        self.assertEqual(current["GOV-CLOSEOUT-001"]["revision"], 5)
        self.assertTrue(all(current[module_id] == parent[module_id] for module_id in current if module_id not in CHANGED))

    def test_02_wrong_parent_fails(self) -> None:
        value = self.manifest()
        value["parent_release_id"] = "CH01-R43-RETURN-EXIT-RESULT-PAGE-RETURN-01"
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
        with self.assertRaises(ValidationError):
            validate_release(self.repo)

    def test_05_trigger_cannot_be_removed(self) -> None:
        self.assert_boundary_tamper_fails("triggered_formal_outcomes", ["formal_conclusion"])

    def test_06_review_party_cannot_be_removed(self) -> None:
        self.assert_boundary_tamper_fails("review_parties", ["planning_window", "management_window"])

    def test_07_required_output_cannot_be_removed(self) -> None:
        self.assert_boundary_tamper_fails("required_output_fields", ["proposition", "owner"])

    def test_08_two_round_limit_cannot_drift(self) -> None:
        self.assert_boundary_tamper_fails("unresolved_round_limit", 3)

    def test_09_incomplete_review_cannot_unfreeze_commit(self) -> None:
        self.assert_boundary_tamper_fails("review_incomplete_freezes", ["product_change"])

    def test_10_review_cannot_reset_failures_usage_or_evidence(self) -> None:
        self.assert_boundary_tamper_fails("review_resets_failures_usage_or_evidence", True)

    def test_11_mechanical_facts_require_direct_verification(self) -> None:
        self.assert_boundary_tamper_fails("mechanical_facts_require_direct_verification", False)

    def test_12_isolated_hypothesis_cannot_change_formal_conclusion(self) -> None:
        self.assert_boundary_tamper_fails("isolated_hypothesis_may_change_formal_conclusion", True)

    def test_13_review_cannot_be_bypassed(self) -> None:
        self.assert_boundary_tamper_fails("majority_vote_allowed", True)

    def test_14_context_guard_is_not_implemented_here(self) -> None:
        self.assert_boundary_tamper_fails("context_guard_implemented", True)

    def test_15_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(
            "high_impact_uncertainty_review_evidence",
            lambda evidence: evidence.update({"review_resets_failures_usage_or_evidence": True}),
        )
        with self.assertRaisesRegex(ValidationError, "high-impact uncertainty review evidence"):
            validate_release(self.repo)

    def test_16_module_and_routes_are_explicit(self) -> None:
        module = (self.repo / "项目通用资料/正式文档/domains/gov/GOV-CLOSEOUT-001/r0005.md").read_text(encoding="utf-8")
        guide = (self.repo / "项目通用资料/项目记忆/系统化开发执行口径.md").read_text(encoding="utf-8")
        agents = (self.repo / "AGENTS.md").read_text(encoding="utf-8")
        for fragment in (
            "未验证事实若将改变产品设计或实现",
            "两轮会审仍有实质分歧时停止",
            "不得通过多数表决、重命名任务或新增窗口绕过用户",
            "可直接机械复核的事实必须直接核验",
        ):
            self.assertIn(fragment, module)
        self.assertIn("高影响不确定事实会审路由", guide)
        self.assertIn("机械事实必须直接核验", guide)
        self.assertIn("pause and resolve the current `GOV-CLOSEOUT-001` three-way review route", agents)


if __name__ == "__main__":
    unittest.main()

