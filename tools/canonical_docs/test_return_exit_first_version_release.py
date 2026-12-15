#!/usr/bin/env python3
"""Release regressions for CH01-R42-RETURN-EXIT-FIRST-VERSION-01."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from validate_canonical_release import ValidationError, validate_release
from release_test_support import strip_r43


RELEASE = "CH01-R42-RETURN-EXIT-FIRST-VERSION-01"
PARENT = "CH01-R41-HERO-SKILL-MANUAL-WINDOW-01"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ReturnExitFirstVersionReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="return-exit-first-version-release-")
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
            "docs/reviews/gdd_hero_skill_manual_window_sync_01/README.md",
            "docs/reviews/gdd_return_exit_first_version_design_01/README.md",
            "docs/validation/ch01_hero_skill_player_visible_feedback_implementation_01/user_acceptance.md",
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        strip_r43(self.repo)
        (self.repo / "项目通用资料/正式文档/releases/CURRENT").write_text(
            f"{RELEASE}\n", encoding="ascii"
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

    def test_00_r42_and_parent_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, RELEASE)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_exact_two_module_delta(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        changed = {module_id for module_id in current if current[module_id] != parent[module_id]}
        self.assertEqual(changed, {"GD-LOBBY-001", "GD-RUN-FLOW-001"})
        self.assertEqual(current["GD-LOBBY-001"]["revision"], 5)
        self.assertEqual(current["GD-RUN-FLOW-001"]["revision"], 3)

    def test_02_wrong_parent_fails(self) -> None:
        value = self.manifest()
        value["parent_release_id"] = "CH01-R40-TASK-USAGE-BUDGET-PAUSE-01"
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
        next(item for item in value["modules"] if item["module_id"] == "GD-LOBBY-001")["sha256"] = "0" * 64
        self.rewrite_manifest(value)
        with self.assertRaisesRegex(ValidationError, "module hash"):
            validate_release(self.repo)

    def test_05_return_confirmation_cannot_be_removed(self) -> None:
        self.rewrite_fixed(
            "task_order_plan",
            lambda value: value["return_exit_first_version_boundary"].update({"battle_return_requires_confirmation": False}),
        )
        with self.assertRaisesRegex(ValidationError, "return-exit first-version boundary"):
            validate_release(self.repo)

    def test_06_disk_save_cannot_be_activated(self) -> None:
        self.rewrite_fixed(
            "task_order_plan",
            lambda value: value["return_exit_first_version_boundary"].update({"disk_save_activated": True}),
        )
        with self.assertRaisesRegex(ValidationError, "return-exit first-version boundary"):
            validate_release(self.repo)

    def test_07_battle_direct_exit_cannot_be_activated(self) -> None:
        self.rewrite_fixed(
            "task_order_plan",
            lambda value: value["return_exit_first_version_boundary"].update({"battle_direct_exit_available": True}),
        )
        with self.assertRaisesRegex(ValidationError, "return-exit first-version boundary"):
            validate_release(self.repo)

    def test_08_review_hash_tamper_fails(self) -> None:
        self.rewrite_fixed(
            "return_exit_first_version_evidence",
            lambda value: value.update({"review_sha256": "0" * 64}),
        )
        with self.assertRaisesRegex(ValidationError, "review evidence hash"):
            validate_release(self.repo)

    def test_09_module_semantics_are_explicit(self) -> None:
        lobby = (self.repo / "项目通用资料/正式文档/domains/gd/GD-LOBBY-001/r0005.md").read_text(encoding="utf-8")
        run_flow = (self.repo / "项目通用资料/正式文档/domains/gd/GD-RUN-FLOW-001/r0003.md").read_text(encoding="utf-8")
        self.assertIn("【退出游戏】只在大厅提供", lobby)
        self.assertIn("暂停菜单提供 Return（返回大厅）但不提供 Exit（退出游戏）", run_flow)
        self.assertNotIn("当前不制作 Return（返回）按钮", run_flow)


if __name__ == "__main__":
    unittest.main()

