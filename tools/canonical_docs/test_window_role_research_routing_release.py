#!/usr/bin/env python3
"""Release regressions for CH01-R38-WINDOW-ROLE-RESEARCH-ROUTING-01."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from validate_canonical_release import ValidationError, validate_release
from release_test_support import strip_r39


RELEASE = "CH01-R38-WINDOW-ROLE-RESEARCH-ROUTING-01"
PARENT = "CH01-R37-HERO-SYSTEM-DESIGN-01"
CHANGED = {"GOV-WINDOWS-001", "GOV-DESIGN-REVIEW-001"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class WindowRoleResearchRoutingReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="window-role-research-routing-release-")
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
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        strip_r39(self.repo)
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

    def assert_boundary_tamper_fails(self, key: str, value: object, message: str) -> None:
        self.rewrite_fixed(
            "task_order_plan",
            lambda plan: plan["window_role_research_routing_boundary"].update({key: value}),
        )
        with self.assertRaisesRegex(ValidationError, message):
            validate_release(self.repo)

    def test_00_r26_through_r38_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo)["release_id"], RELEASE)
        for release in (RELEASE, PARENT, "CH01-R36-TOWER-CHOICE-TOOLTIP-01", "CH01-R26-CANONICAL-01"):
            self.assertEqual(validate_release(self.repo, release)["release_id"], release)

    def test_01_exact_two_module_delta(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual(set(current), set(parent))
        self.assertEqual({module_id for module_id in current if current[module_id] != parent[module_id]}, CHANGED)
        self.assertEqual(current["GOV-WINDOWS-001"]["revision"], 4)
        self.assertEqual(current["GOV-DESIGN-REVIEW-001"]["revision"], 3)

    def test_02_wrong_parent_fails(self) -> None:
        value = self.manifest()
        value["parent_release_id"] = "CH01-R36-TOWER-CHOICE-TOOLTIP-01"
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
        next(item for item in value["modules"] if item["module_id"] == "GOV-WINDOWS-001")["sha256"] = "0" * 64
        self.rewrite_manifest(value)
        with self.assertRaisesRegex(ValidationError, "module hash"):
            validate_release(self.repo)

    def test_05_role_matrix_gap_fails(self) -> None:
        self.assert_boundary_tamper_fails("role_matrix_complete", False, "window-role research routing boundary")

    def test_06_community_search_as_routine_prerequisite_fails(self) -> None:
        self.assert_boundary_tamper_fails("community_research_routine_prerequisite", True, "window-role research routing boundary")

    def test_07_missing_document_as_design_decision_fails(self) -> None:
        self.assert_boundary_tamper_fails("missing_document_equals_missing_design_decision", True, "window-role research routing boundary")

    def test_08_bypass_user_choice_before_gpt_fails(self) -> None:
        self.assert_boundary_tamper_fails("user_choice_required_before_gpt_exploration", False, "window-role research routing boundary")

    def test_09_owned_task_self_dispatch_fails(self) -> None:
        self.assert_boundary_tamper_fails("self_dispatch_for_owned_task_forbidden", False, "window-role research routing boundary")

    def test_10_delivery_direction_mismatch_fails(self) -> None:
        self.assert_boundary_tamper_fails("delivery_task_window_direction_match_required", False, "window-role research routing boundary")

    def test_11_no_duplicate_gate_or_research_budget_change(self) -> None:
        self.assert_boundary_tamper_fails("new_warning_gate_added", True, "window-role research routing boundary")

    def test_12_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(
            "window_role_research_routing_evidence",
            lambda evidence: evidence.update({"user_choice_required_before_gpt_exploration": False}),
        )
        with self.assertRaisesRegex(ValidationError, "window-role research routing evidence"):
            validate_release(self.repo)

    def test_13_module_semantics_are_explicit(self) -> None:
        windows = (self.repo / "项目通用资料/正式文档/domains/gov/GOV-WINDOWS-001/r0004.md").read_text(encoding="utf-8")
        design = (self.repo / "项目通用资料/正式文档/domains/gov/GOV-DESIGN-REVIEW-001/r0003.md").read_text(encoding="utf-8")
        for fragment in ("核心负责／条件参与／禁止决定", "不向同一 `threadId`（任务线程编号）", "不能作为本项目硬排期数据"):
            self.assertIn(fragment, windows)
        for fragment in ("不把“缺文档”一律升级为新设计", "只有用户选择 GPT 时", "本模块不复制或扩张"):
            self.assertIn(fragment, design)


if __name__ == "__main__":
    unittest.main()

