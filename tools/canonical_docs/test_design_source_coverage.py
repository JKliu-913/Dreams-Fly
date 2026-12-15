#!/usr/bin/env python3
"""Focused positive and fail-closed tests for design-source coverage."""

from __future__ import annotations

import copy
import hashlib
import json
import tempfile
import unittest
from pathlib import Path

from validate_design_source_coverage import CoverageError, build_inventory, canonical_json, validate_coverage


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


class DesignSourceCoverageTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="design-source-coverage-")
        self.repo = Path(self.temp.name)
        self.sources = self.repo / "candidate"
        self.sources.mkdir()
        (self.sources / "design-a.md").write_text("# 范围\n范围正文\n## 规则\n规则正文\n", encoding="utf-8")
        (self.sources / "notes.txt").write_text("候选说明\n", encoding="utf-8")
        (self.sources / "excluded.md").write_text("# 排除\n不是候选\n", encoding="utf-8")
        current = self.repo / "current"
        current.mkdir()
        (current / "pending.md").write_text("# 待确认设计\n可发现入口\n", encoding="utf-8")
        release = "CH01-TEST-01"
        release_root = self.repo / "项目通用资料/正式文档/releases"
        release_root.mkdir(parents=True)
        (release_root / "CURRENT").write_text(release + "\n", encoding="ascii")
        write_json(release_root / f"{release}.json", {
            "modules": [{"module_id": "GOV-SOURCE-ROUTING-001", "revision": 4}],
        })
        self.plan = {
            "schema_version": 1,
            "task_id": "TEST-SOURCE-COVERAGE-01",
            "discovery_roots": [{
                "path": "candidate",
                "extensions": [".md", ".txt"],
                "exclude_rules": [{"glob": "excluded.md", "basis": "任务明确排除的辅助说明"}],
            }],
            "current_entry_roots": ["current", "项目通用资料/正式文档"],
        }
        self.plan_path = self.repo / "plan.json"
        self.inventory_path = self.repo / "inventory.json"
        self.disposition_path = self.repo / "dispositions.json"
        write_json(self.plan_path, self.plan)
        self.inventory = build_inventory(self.repo, self.plan)
        write_json(self.inventory_path, self.inventory)
        rows = []
        for source in self.inventory["sources"]:
            if not source["included"]:
                continue
            for index, section in enumerate(source["sections"]):
                if not rows:
                    action = "retain_pending_confirmation"
                    target = "file:current/pending.md#待确认设计"
                    basis = None
                else:
                    action = "migrate_to_module"
                    target = "module:GOV-SOURCE-ROUTING-001@r4"
                    basis = None
                rows.append({
                    "source_id": source["source_id"],
                    "section_id": section["section_id"],
                    "action": action,
                    "target": target,
                    "basis_ref": basis,
                    "note": f"处置 {index + 1}",
                })
        self.dispositions = {
            "schema_version": 1,
            "task_id": self.plan["task_id"],
            "inventory_sha256": hashlib.sha256(self.inventory_path.read_bytes()).hexdigest(),
            "dispositions": rows,
        }
        write_json(self.disposition_path, self.dispositions)

    def tearDown(self) -> None:
        self.temp.cleanup()

    def validate(self) -> dict:
        return validate_coverage(self.repo, self.plan_path, self.inventory_path, self.disposition_path)

    def rewrite_dispositions(self, value: dict) -> None:
        write_json(self.disposition_path, value)

    def test_00_positive_machine_discovery_and_full_disposition(self) -> None:
        result = self.validate()
        self.assertEqual(result["coverage_percent"], 100)
        self.assertEqual(result["section_count"], result["disposition_count"])
        self.assertEqual(self.inventory["summary"]["discovered_source_count"], 3)
        self.assertEqual(self.inventory["summary"]["excluded_source_count"], 1)

    def test_01_missing_discovered_source_fails(self) -> None:
        (self.sources / "late.md").write_text("# 新来源\n不得漏掉\n", encoding="utf-8")
        with self.assertRaisesRegex(CoverageError, "machine discovery"):
            self.validate()

    def test_02_missing_section_fails(self) -> None:
        value = copy.deepcopy(self.dispositions)
        value["dispositions"].pop()
        self.rewrite_dispositions(value)
        with self.assertRaisesRegex(CoverageError, "missing section"):
            self.validate()

    def test_03_duplicate_disposition_fails(self) -> None:
        value = copy.deepcopy(self.dispositions)
        value["dispositions"].append(copy.deepcopy(value["dispositions"][0]))
        self.rewrite_dispositions(value)
        with self.assertRaisesRegex(CoverageError, "duplicate section"):
            self.validate()

    def test_04_superseded_without_formal_basis_fails(self) -> None:
        value = copy.deepcopy(self.dispositions)
        row = value["dispositions"][0]
        row.update({
            "action": "superseded_by_formal_decision",
            "target": "module:GOV-SOURCE-ROUTING-001@r4",
            "basis_ref": None,
        })
        self.rewrite_dispositions(value)
        with self.assertRaisesRegex(CoverageError, "formal reference required"):
            self.validate()

    def test_05_pending_item_outside_current_entry_fails(self) -> None:
        outside = self.repo / "hidden.md"
        outside.write_text("# 隐藏待确认\n不可达\n", encoding="utf-8")
        value = copy.deepcopy(self.dispositions)
        value["dispositions"][0]["target"] = "file:hidden.md#隐藏待确认"
        self.rewrite_dispositions(value)
        with self.assertRaisesRegex(CoverageError, "not reachable"):
            self.validate()

    def test_06_archived_before_disposition_fails(self) -> None:
        archived = self.repo / "archive"
        archived.mkdir()
        (archived / "old.md").write_text("# 旧来源\n未处置\n", encoding="utf-8")
        plan = copy.deepcopy(self.plan)
        plan["discovery_roots"].append({
            "path": "archive",
            "extensions": [".md"],
            "exclude_rules": [],
        })
        with self.assertRaisesRegex(CoverageError, "downgraded before disposition"):
            build_inventory(self.repo, plan)


if __name__ == "__main__":
    unittest.main()

