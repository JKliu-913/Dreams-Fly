#!/usr/bin/env python3
"""Release regressions for CH01-R32-LOBBY-DESIGN-CONTRACT-01."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from validate_canonical_release import ValidationError, validate_release
from release_test_support import strip_r37


RELEASE = "CH01-R32-LOBBY-DESIGN-CONTRACT-01"
PARENT = "CH01-R31-DESIGN-SOURCE-COVERAGE-01"
MODULE = "GD-LOBBY-001"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class LobbyDesignReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="lobby-design-release-")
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
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        doc_root = self.repo / "项目通用资料/正式文档"
        strip_r37(self.repo)
        shutil.rmtree(doc_root / "releases/CH01-R36-TOWER-CHOICE-TOOLTIP-01-assets")
        (doc_root / "releases/CH01-R36-TOWER-CHOICE-TOOLTIP-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R35-TOWER-META-STORAGE-DEFERRAL-01-assets")
        (doc_root / "releases/CH01-R35-TOWER-META-STORAGE-DEFERRAL-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R34-TOWER-META-PROGRESSION-DESIGN-01-assets")
        (doc_root / "releases/CH01-R34-TOWER-META-PROGRESSION-DESIGN-01.json").unlink()
        shutil.rmtree(doc_root / "releases/CH01-R33-LOBBY-NAVIGATION-CONTRACT-01-assets")
        (doc_root / "releases/CH01-R33-LOBBY-NAVIGATION-CONTRACT-01.json").unlink()
        (doc_root / "releases/CURRENT").write_text(RELEASE + "\n", encoding="ascii")
        (doc_root / "catalog/module-catalog.json").write_bytes(
            (doc_root / f"releases/{RELEASE}-assets/module-catalog.json").read_bytes()
        )
        (doc_root / "domains/gd/GD-FUTURE-001/r0004.md").unlink()
        index_path = doc_root / "releases/release-index.json"
        index = json.loads(index_path.read_text(encoding="utf-8"))
        index["releases"] = [item for item in index["releases"] if item["release_id"] not in {"CH01-R33-LOBBY-NAVIGATION-CONTRACT-01", "CH01-R34-TOWER-META-PROGRESSION-DESIGN-01", "CH01-R35-TOWER-META-STORAGE-DEFERRAL-01", "CH01-R36-TOWER-CHOICE-TOOLTIP-01"}]
        index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    def tearDown(self) -> None:
        self.temp.cleanup()

    def manifest_path(self) -> Path:
        return self.repo / f"项目通用资料/正式文档/releases/{RELEASE}.json"

    def manifest(self, release: str = RELEASE) -> dict:
        return json.loads((self.repo / f"项目通用资料/正式文档/releases/{release}.json").read_text(encoding="utf-8"))

    def rewrite_manifest(self, manifest: dict) -> None:
        path = self.manifest_path()
        path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        index_path = self.repo / "项目通用资料/正式文档/releases/release-index.json"
        index = json.loads(index_path.read_text(encoding="utf-8"))
        next(item for item in index["releases"] if item["release_id"] == RELEASE)["sha256"] = digest(path)
        index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    def rewrite_fixed(self, key: str, mutate) -> None:
        manifest = self.manifest()
        path = self.repo / manifest["fixed_inputs"][key]["path"]
        value = json.loads(path.read_text(encoding="utf-8"))
        mutate(value)
        path.write_text(json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        manifest["fixed_inputs"][key]["sha256"] = digest(path)
        self.rewrite_manifest(manifest)

    def test_00_r26_through_r32_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo)["module_count"], 32)
        for release in (
            "CH01-R26-CANONICAL-01", "CH01-R27-TASK-ORDER-01", "CH01-R28-SERIAL-BOUNDARY-01",
            "CH01-R29-DEVELOPMENT-RESEARCH-EVIDENCE-01", "CH01-R30-LEGACY-DESIGN-RECOVERY-01", PARENT,
        ):
            self.assertEqual(validate_release(self.repo, release)["module_count"], 31)

    def test_01_new_lobby_module_and_31_exact_inherited(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual(set(current), set(parent) | {MODULE})
        self.assertTrue(all(current[key] == parent[key] for key in parent))
        self.assertEqual(current[MODULE]["revision"], 1)

    def test_02_wrong_parent_fails(self) -> None:
        value = self.manifest()
        value["parent_release_id"] = "CH01-R30-LEGACY-DESIGN-RECOVERY-01"
        self.rewrite_manifest(value)
        with self.assertRaisesRegex(ValidationError, "parent"):
            validate_release(self.repo)

    def test_03_inherited_module_drift_fails(self) -> None:
        value = self.manifest()
        next(item for item in value["modules"] if item["module_id"] == "GD-SCOPE-001")["related"] = []
        self.rewrite_manifest(value)
        with self.assertRaises(ValidationError):
            validate_release(self.repo)

    def test_04_lobby_hash_forgery_fails(self) -> None:
        value = self.manifest()
        next(item for item in value["modules"] if item["module_id"] == MODULE)["sha256"] = "0" * 64
        self.rewrite_manifest(value)
        with self.assertRaisesRegex(ValidationError, "module hash"):
            validate_release(self.repo)

    def test_05_lobby_boundary_tamper_fails(self) -> None:
        self.rewrite_fixed("task_order_plan", lambda value: value["lobby_design_boundary"].update({"child_systems_activated": True}))
        with self.assertRaisesRegex(ValidationError, "lobby-design boundary"):
            validate_release(self.repo)

    def test_06_source_root_tamper_fails(self) -> None:
        self.rewrite_fixed("lobby_source_plan", lambda value: value["discovery_roots"][0].update({"path": "项目通用资料/正式文档/domains/gd"}))
        with self.assertRaises(ValidationError):
            validate_release(self.repo)

    def test_07_missing_section_disposition_fails(self) -> None:
        self.rewrite_fixed("lobby_section_dispositions", lambda value: value["dispositions"].pop())
        with self.assertRaisesRegex(ValidationError, "source coverage"):
            validate_release(self.repo)

    def test_08_lobby_section_wrong_target_fails(self) -> None:
        inventory = json.loads((self.repo / self.manifest()["fixed_inputs"]["lobby_source_inventory"]["path"]).read_text(encoding="utf-8"))
        lobby_id = next(section["section_id"] for source in inventory["sources"] if source["included"] for section in source["sections"] if section["title"] == "14.2 Lobby（大厅）已确认的当前设计边界")
        self.rewrite_fixed("lobby_section_dispositions", lambda value: next(row for row in value["dispositions"] if row["section_id"] == lobby_id).update({"target": "module:GD-FUTURE-001@r3"}))
        with self.assertRaisesRegex(ValidationError, "routing"):
            validate_release(self.repo)

    def test_09_extra_module_fails(self) -> None:
        value = self.manifest()
        value["modules"].append(dict(value["modules"][0], module_id="GD-FAKE-001"))
        self.rewrite_manifest(value)
        with self.assertRaises(ValidationError):
            validate_release(self.repo)


if __name__ == "__main__":
    unittest.main()

