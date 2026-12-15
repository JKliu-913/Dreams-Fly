#!/usr/bin/env python3
"""Release regressions for CH01-R43-RETURN-EXIT-RESULT-PAGE-RETURN-01."""

from __future__ import annotations

import unittest
from pathlib import Path

from validate_canonical_release import validate_release


RELEASE = "CH01-R43-RETURN-EXIT-RESULT-PAGE-RETURN-01"
PARENT = "CH01-R42-RETURN-EXIT-FIRST-VERSION-01"


class ReturnExitResultReturnReleaseTests(unittest.TestCase):
	@classmethod
	def setUpClass(cls) -> None:
		cls.repo = Path(__file__).resolve().parents[2]

	def test_00_release_and_parent_resolve(self) -> None:
		self.assertEqual(validate_release(self.repo, RELEASE)["release_id"], RELEASE)
		self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

	def test_01_exact_three_module_delta(self) -> None:
		from json import loads

		manifest = loads((self.repo / f"项目通用资料/正式文档/releases/{RELEASE}.json").read_text(encoding="utf-8"))
		parent = loads((self.repo / f"项目通用资料/正式文档/releases/{PARENT}.json").read_text(encoding="utf-8"))
		current = {item["module_id"]: item for item in manifest["modules"]}
		previous = {item["module_id"]: item for item in parent["modules"]}
		changed = {module_id for module_id in current if current[module_id] != previous[module_id]}
		self.assertEqual(changed, {"GD-LOBBY-001", "GD-RUN-FLOW-001", "ENG-RUN-VALIDATION-001"})
		self.assertEqual(current["GD-LOBBY-001"]["revision"], 6)
		self.assertEqual(current["GD-RUN-FLOW-001"]["revision"], 4)
		self.assertEqual(current["ENG-RUN-VALIDATION-001"]["revision"], 5)

	def test_02_direct_result_return_contract_is_explicit(self) -> None:
		root = self.repo / "项目通用资料/正式文档/domains"
		lobby = (root / "gd/GD-LOBBY-001/r0006.md").read_text(encoding="utf-8")
		run_flow = (root / "gd/GD-RUN-FLOW-001/r0004.md").read_text(encoding="utf-8")
		validation = (root / "eng/ENG-RUN-VALIDATION-001/r0005.md").read_text(encoding="utf-8")
		self.assertIn("不显示第二次确认", lobby)
		self.assertIn("暂停菜单【返回大厅】的二次确认", run_flow)
		self.assertIn("不发放奖励、不进入下一关、不自动保存", run_flow)
		self.assertIn("结算页返回大厅无需二次确认但必须复用同一清理入口", validation)


if __name__ == "__main__":
	unittest.main()

