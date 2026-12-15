#!/usr/bin/env python3
"""Release regressions for CH01-R37-HERO-SYSTEM-DESIGN-01."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from release_test_support import strip_r38
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R37-HERO-SYSTEM-DESIGN-01"
PARENT = "CH01-R36-TOWER-CHOICE-TOOLTIP-01"
CHANGED = {"GD-HERO-001", "GD-FUTURE-001", "GD-LOBBY-001"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class HeroSystemDesignReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="hero-system-design-release-")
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
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        strip_r38(self.repo)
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

    def test_00_r26_through_r37_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo)["release_id"], RELEASE)
        for release in (RELEASE, PARENT, "CH01-R35-TOWER-META-STORAGE-DEFERRAL-01", "CH01-R34-TOWER-META-PROGRESSION-DESIGN-01"):
            self.assertEqual(validate_release(self.repo, release)["module_count"], 33)
        self.assertEqual(validate_release(self.repo, "CH01-R33-LOBBY-NAVIGATION-CONTRACT-01")["module_count"], 32)

    def test_01_exact_three_module_delta(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual(set(current), set(parent))
        self.assertEqual({module_id for module_id in current if current[module_id] != parent[module_id]}, CHANGED)
        self.assertEqual(current["GD-HERO-001"]["revision"], 3)
        self.assertEqual(current["GD-FUTURE-001"]["revision"], 5)
        self.assertEqual(current["GD-LOBBY-001"]["revision"], 4)

    def test_02_wrong_parent_fails(self) -> None:
        value = self.manifest()
        value["parent_release_id"] = "CH01-R35-TOWER-META-STORAGE-DEFERRAL-01"
        self.rewrite_manifest(value)
        with self.assertRaisesRegex(ValidationError, "parent"):
            validate_release(self.repo)

    def test_03_unrelated_module_change_fails(self) -> None:
        value = self.manifest()
        next(item for item in value["modules"] if item["module_id"] == "GD-MAP-001")["related"] = []
        self.rewrite_manifest(value)
        with self.assertRaises(ValidationError):
            validate_release(self.repo)

    def test_04_module_hash_forgery_fails(self) -> None:
        value = self.manifest()
        next(item for item in value["modules"] if item["module_id"] == "GD-HERO-001")["sha256"] = "0" * 64
        self.rewrite_manifest(value)
        with self.assertRaisesRegex(ValidationError, "module hash"):
            validate_release(self.repo)

    def test_05_draw_rotation_restore_fails(self) -> None:
        self.rewrite_fixed(
            "task_order_plan",
            lambda value: value["hero_system_design_boundary"].update({"draw_shuffle_discard_rotation_superseded": False}),
        )
        with self.assertRaisesRegex(ValidationError, "hero-system design boundary"):
            validate_release(self.repo)

    def test_06_multi_hero_premature_activation_fails(self) -> None:
        self.rewrite_fixed(
            "task_order_plan",
            lambda value: value["hero_system_design_boundary"].update({"multi_hero_runtime_activated": True}),
        )
        with self.assertRaisesRegex(ValidationError, "hero-system design boundary"):
            validate_release(self.repo)

    def test_07_normal_attack_targeting_drift_fails(self) -> None:
        self.rewrite_fixed(
            "task_order_plan",
            lambda value: value["hero_system_design_boundary"].update({"normal_attack_targeting_changed": True}),
        )
        with self.assertRaisesRegex(ValidationError, "hero-system design boundary"):
            validate_release(self.repo)

    def test_08_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(
            "hero_system_design_evidence",
            lambda value: value.update({"formal_second_hero_activated": True}),
        )
        with self.assertRaisesRegex(ValidationError, "hero-system design evidence"):
            validate_release(self.repo)

    def test_09_module_semantics_are_explicit(self) -> None:
        module = (self.repo / "项目通用资料/正式文档/domains/gd/GD-HERO-001/r0003.md").read_text(encoding="utf-8")
        for fragment in (
            "被取代的旧卡牌方向",
            "局外最多编入五名英雄",
            "只有合法部署成功时才由局内经济唯一写入方原子扣费",
            "`HeroRunSnapshot`（英雄单局快照）",
            "`SELF_AOE`、`SINGLE_TARGET_ATTACK`、`TARGETED_AOE`、`MULTI_TARGET_ATTACK`",
            "FUTURE-GAP-COMBAT-FORMULA-MULTI-ROSTER-01",
            "首批一次运行只验证一个英雄",
        ):
            self.assertIn(fragment, module)

    def test_10_extra_module_fails(self) -> None:
        value = self.manifest()
        value["modules"].append(dict(value["modules"][0], module_id="GD-FAKE-001"))
        self.rewrite_manifest(value)
        with self.assertRaises(ValidationError):
            validate_release(self.repo)


if __name__ == "__main__":
    unittest.main()

