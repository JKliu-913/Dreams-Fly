#!/usr/bin/env python3
"""Negative-path regression checks for the shadow manifest validator."""

from __future__ import annotations

import json
import shutil
import tempfile
import unittest
from pathlib import Path

from validate_shadow_modules import ValidationError, resolve, resolve_legacy, validate


REPO = Path(__file__).resolve().parents[2]


@unittest.skipIf(
    (REPO / "项目通用资料/正式文档/releases/CURRENT").exists(),
    "Phase 1 shadow validator is frozen migration history after canonical cutover",
)
class ShadowValidationTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="canonical-shadow-test-")
        self.repo = Path(self.temp.name)
        shadow_source = REPO / "项目通用资料/正式文档"
        shutil.copytree(shadow_source, self.repo / "项目通用资料/正式文档")

        mapping = json.loads(
            (shadow_source / "migration/source-to-module-map.json").read_text(encoding="utf-8")
        )
        for source in mapping["sources"]:
            source_path = self.repo / source["path"]
            source_path.parent.mkdir(parents=True, exist_ok=True)
            source_path.symlink_to(REPO / source["path"])
        status = self.repo / "项目通用资料/项目记忆/当前状态.md"
        status.parent.mkdir(parents=True, exist_ok=True)
        status.symlink_to(REPO / "项目通用资料/项目记忆/当前状态.md")
        plan = self.repo / "tools/canonical_docs/shadow-plan.json"
        plan.parent.mkdir(parents=True, exist_ok=True)
        plan.symlink_to(REPO / "tools/canonical_docs/shadow-plan.json")

    def tearDown(self) -> None:
        self.temp.cleanup()

    def catalog(self) -> tuple[Path, dict]:
        path = self.repo / "项目通用资料/正式文档/catalog/module-catalog.json"
        return path, json.loads(path.read_text(encoding="utf-8"))

    def write_catalog(self, path: Path, data: dict) -> None:
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    def test_valid_shadow_passes(self) -> None:
        self.assertEqual(validate(self.repo)["module_count"], 31)

    def test_duplicate_id_fails_closed(self) -> None:
        path, data = self.catalog()
        data["modules"].append(dict(data["modules"][0]))
        self.write_catalog(path, data)
        with self.assertRaisesRegex(ValidationError, "duplicate module_id"):
            validate(self.repo)

    def test_unknown_dependency_fails_closed(self) -> None:
        path, data = self.catalog()
        data["modules"][0]["dependencies"] = ["ENG-MISSING-001"]
        self.write_catalog(path, data)
        with self.assertRaisesRegex(ValidationError, "unknown dependency"):
            validate(self.repo)

    def test_unknown_related_fails_closed(self) -> None:
        path, data = self.catalog()
        data["modules"][0]["related"] = ["GD-MISSING-001"]
        self.write_catalog(path, data)
        with self.assertRaisesRegex(ValidationError, "unknown related"):
            validate(self.repo)

    def test_self_and_duplicate_links_fail_closed(self) -> None:
        path, data = self.catalog()
        module_id = data["modules"][0]["module_id"]
        data["modules"][0]["related"] = [module_id]
        self.write_catalog(path, data)
        with self.assertRaisesRegex(ValidationError, "self reference in related"):
            validate(self.repo)

        path, data = self.catalog()
        dependency = data["modules"][1]["module_id"]
        data["modules"][0]["related"] = [dependency, dependency]
        self.write_catalog(path, data)
        with self.assertRaisesRegex(ValidationError, "duplicate related"):
            validate(self.repo)

    def test_header_links_must_match_catalog(self) -> None:
        catalog_path, data = self.catalog()
        module = data["modules"][0]
        module["related"] = []
        self.write_catalog(catalog_path, data)
        with self.assertRaisesRegex(ValidationError, "module header mismatch"):
            validate(self.repo)

    def test_revision_must_be_positive(self) -> None:
        path, data = self.catalog()
        data["modules"][0]["revision"] = 0
        self.write_catalog(path, data)
        with self.assertRaisesRegex(ValidationError, "invalid revision"):
            validate(self.repo)

    def test_domain_must_match_module_id(self) -> None:
        path, data = self.catalog()
        data["modules"][0]["domain"] = "ENG"
        self.write_catalog(path, data)
        with self.assertRaisesRegex(ValidationError, "module domain mismatch"):
            validate(self.repo)

    def test_path_must_match_domain_and_id(self) -> None:
        path, data = self.catalog()
        data["modules"][0]["path"] = "domains/gd/wrong.md"
        self.write_catalog(path, data)
        with self.assertRaisesRegex(ValidationError, "module path mismatch"):
            validate(self.repo)

    def test_dependency_cycle_fails_closed(self) -> None:
        path, data = self.catalog()
        first = data["modules"][0]["module_id"]
        second = data["modules"][1]["module_id"]
        data["modules"][0]["dependencies"] = [second]
        data["modules"][1]["dependencies"] = [first]
        self.write_catalog(path, data)
        with self.assertRaisesRegex(ValidationError, "dependency cycle"):
            validate(self.repo)

    def test_manifest_hash_mismatch_fails_closed(self) -> None:
        path = self.repo / "项目通用资料/正式文档/releases/CH01-R26-SHADOW-01.json"
        data = json.loads(path.read_text(encoding="utf-8"))
        data["modules"][0]["sha256"] = "0" * 64
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        with self.assertRaisesRegex(ValidationError, "manifest hash mismatch"):
            validate(self.repo)

    def test_source_commit_and_build_plan_must_match(self) -> None:
        path = self.repo / "项目通用资料/正式文档/releases/CH01-R26-SHADOW-01.json"
        data = json.loads(path.read_text(encoding="utf-8"))
        data["canonical_commit"] = "0" * 40
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        with self.assertRaisesRegex(ValidationError, "source commit mismatch"):
            validate(self.repo)

        data["canonical_commit"] = "64c3584f014e371241e06ad5829669e425a96332"
        data["build_plan"]["sha256"] = "0" * 64
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        with self.assertRaisesRegex(ValidationError, "build plan mismatch"):
            validate(self.repo)

    def test_unknown_and_duplicate_requests_fail_closed(self) -> None:
        with self.assertRaisesRegex(ValidationError, "unknown module ids"):
            resolve(self.repo, ["GD-MISSING-001"], "CH01-R26-SHADOW-01")
        with self.assertRaisesRegex(ValidationError, "duplicate requested module ids"):
            resolve(self.repo, ["GD-SCOPE-001", "GD-SCOPE-001"], "CH01-R26-SHADOW-01")

    def test_unknown_release_fails_closed(self) -> None:
        with self.assertRaisesRegex(ValidationError, "expected one manifest"):
            resolve(self.repo, ["GD-SCOPE-001"], "UNKNOWN-RELEASE")

    def test_legacy_reference_resolves_or_fails_closed(self) -> None:
        source = "项目通用资料/正式文档gpt+codex/塔防项目-GDDv3.6_Ch01-1状态效果调试面板同步版_2026-08-21.docx"
        result = resolve_legacy(self.repo, source, "11.4 Victory、Defeat 与结算")
        self.assertEqual(result["target"]["module_id"], "GD-RESULTS-001")
        with self.assertRaisesRegex(ValidationError, "expected one mapping"):
            resolve_legacy(self.repo, source, "不存在的章节")


if __name__ == "__main__":
    unittest.main()

