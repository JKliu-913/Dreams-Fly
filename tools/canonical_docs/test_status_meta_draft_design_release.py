#!/usr/bin/env python3
"""Release regressions for CH01-R44-STATUS-META-DRAFT-DESIGN-01."""

from __future__ import annotations

import json
import unittest
from pathlib import Path

from validate_canonical_release import validate_release


RELEASE = "CH01-R44-STATUS-META-DRAFT-DESIGN-01"
PARENT = "CH01-R43-RETURN-EXIT-RESULT-PAGE-RETURN-01"


class StatusMetaDraftDesignReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.repo = Path(__file__).resolve().parents[2]
        releases = cls.repo / "项目通用资料/正式文档/releases"
        cls.current = json.loads((releases / f"{RELEASE}.json").read_text(encoding="utf-8"))
        cls.parent = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))

    def test_00_release_and_parent_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, RELEASE)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_exact_module_delta(self) -> None:
        current = {item["module_id"]: item for item in self.current["modules"]}
        parent = {item["module_id"]: item for item in self.parent["modules"]}
        self.assertEqual(set(current), set(parent) | {"GD-ROGUE-STATUS-001"})
        changed = {module_id for module_id in parent if current[module_id] != parent[module_id]}
        self.assertEqual(changed, {
            "GD-FUTURE-001", "GD-STATUS-001", "GD-RUN-FLOW-001",
            "ENG-ARCH-001", "ENG-STATUS-001", "ENG-ROADMAP-001",
        })
        self.assertEqual(current["GD-ROGUE-STATUS-001"]["revision"], 1)

    def test_02_single_profile_and_run_scope_are_explicit(self) -> None:
        text = (self.repo / "项目通用资料/正式文档/domains/gd/GD-ROGUE-STATUS-001/r0001.md").read_text(encoding="utf-8")
        self.assertIn("只使用一份权威 `PlayerProfile`", text)
        self.assertIn("不得写回玩家档案", text)

    def test_03_default_three_and_shortage_rules_are_explicit(self) -> None:
        text = (self.repo / "项目通用资料/正式文档/domains/gd/GD-ROGUE-STATUS-001/r0001.md").read_text(encoding="utf-8")
        self.assertIn("测试档案中预先激活", text)
        self.assertIn("新手教程一次性解锁同一组三个基础状态", text)
        self.assertIn("少于3个合法基础状态必须阻止进入关卡", text)
        self.assertIn("按钮禁用；不消耗次数", text)

    def test_04_overflow_and_rank_contract_are_explicit(self) -> None:
        text = (self.repo / "项目通用资料/正式文档/domains/gd/GD-ROGUE-STATUS-001/r0001.md").read_text(encoding="utf-8")
        self.assertIn("超过阈值的毅力保留，不归零", text)
        self.assertIn("第一版每个状态固定 Rank 1～3", text)
        self.assertIn("不存在 Rank 4", text)

    def test_05_typed_configuration_boundary_is_explicit(self) -> None:
        status = (self.repo / "项目通用资料/正式文档/domains/gd/GD-STATUS-001/r0003.md").read_text(encoding="utf-8")
        architecture = (self.repo / "项目通用资料/正式文档/domains/eng/ENG-ARCH-001/r0005.md").read_text(encoding="utf-8")
        self.assertIn("统一公共合同不等于万能配置表", status)
        self.assertIn("独立类型化配置和对应执行器", architecture)
        self.assertIn("`EconomyService`（经济服务）", architecture)

    def test_06_ui_and_later_effect_types_remain_deferred(self) -> None:
        plan_path = self.repo / f"项目通用资料/正式文档/releases/{RELEASE}-assets/task-order-plan.json"
        boundary = json.loads(plan_path.read_text(encoding="utf-8"))["status_meta_draft_design_boundary"]
        self.assertFalse(boundary["player_ui_or_presentation_activated"])
        self.assertFalse(boundary["core_instant_or_charge_activated"])
        self.assertFalse(boundary["economy_status_activated"])
        self.assertFalse(boundary["disk_storage_activated"])

    def test_07_development_route_is_serial(self) -> None:
        text = (self.repo / "项目通用资料/正式文档/domains/eng/ENG-ROADMAP-001/r0004.md").read_text(encoding="utf-8")
        for batch in ("D1｜", "D2｜", "D3｜", "D4｜", "D5A｜", "D5B｜", "D6｜"):
            self.assertIn(batch, text)
        self.assertIn("前一批未正式闭环不得启动下一批", text)
        self.assertIn("状态局外成长的设计已由 `GD-ROGUE-STATUS-001`", text)
        self.assertIn("设计激活也不等于实现批次获授权", text)


if __name__ == "__main__":
    unittest.main()

