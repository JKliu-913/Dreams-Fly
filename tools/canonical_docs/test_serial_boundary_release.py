#!/usr/bin/env python3
"""Release-level regressions for CH01-R28-SERIAL-BOUNDARY-01."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from validate_canonical_release import ValidationError, validate_release
from release_test_support import strip_r37


RELEASE = "CH01-R28-SERIAL-BOUNDARY-01"
PARENT = "CH01-R27-TASK-ORDER-01"
LIFECYCLE = "GOV-TASK-LIFECYCLE-001"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class SerialBoundaryReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="serial-boundary-release-")
        self.repo = Path(self.temp.name)
        shutil.copytree(
            self.source / "项目通用资料/正式文档",
            self.repo / "项目通用资料/正式文档",
        )
        lifecycle = self.repo / "项目通用资料/项目记忆/任务生命周期"
        lifecycle.mkdir(parents=True)
        shutil.copy2(
            self.source / "项目通用资料/项目记忆/任务生命周期/legacy-compat.json",
            lifecycle / "legacy-compat.json",
        )
        shutil.copytree(
            self.source / "项目通用资料/项目记忆/任务生命周期/compat",
            lifecycle / "compat",
        )
        for relative in (
            "项目通用资料/项目记忆/当前状态.md",
            "项目通用资料/项目记忆/资源包状态索引.md",
            "项目通用资料/项目记忆/历史/执行回传/2026-07.md",
            "项目通用资料/项目记忆/历史/执行回传/2026-08.md",
            "项目通用资料/项目记忆/执行回传记录.md",
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        shadow = json.loads(
            (self.repo / "项目通用资料/正式文档/releases/CH01-R26-SHADOW-01.json").read_text()
        )
        for item in shadow["source_docx"]:
            source = self.source / item["path"]
            target = self.repo / item["path"]
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        shutil.copytree(self.source / "tools/task_records", self.repo / "tools/task_records")

        doc_root = self.repo / "项目通用资料/正式文档"
        strip_r37(self.repo)
        releases = doc_root / "releases"
        shutil.rmtree(releases / "CH01-R36-TOWER-CHOICE-TOOLTIP-01-assets")
        (releases / "CH01-R36-TOWER-CHOICE-TOOLTIP-01.json").unlink()
        shutil.rmtree(releases / "CH01-R35-TOWER-META-STORAGE-DEFERRAL-01-assets")
        (releases / "CH01-R35-TOWER-META-STORAGE-DEFERRAL-01.json").unlink()
        shutil.rmtree(releases / "CH01-R34-TOWER-META-PROGRESSION-DESIGN-01-assets")
        (releases / "CH01-R34-TOWER-META-PROGRESSION-DESIGN-01.json").unlink()
        shutil.rmtree(releases / "CH01-R33-LOBBY-NAVIGATION-CONTRACT-01-assets")
        (releases / "CH01-R33-LOBBY-NAVIGATION-CONTRACT-01.json").unlink()
        shutil.rmtree(releases / "CH01-R32-LOBBY-DESIGN-CONTRACT-01-assets")
        (releases / "CH01-R32-LOBBY-DESIGN-CONTRACT-01.json").unlink()
        shutil.rmtree(releases / "CH01-R31-DESIGN-SOURCE-COVERAGE-01-assets")
        (releases / "CH01-R31-DESIGN-SOURCE-COVERAGE-01.json").unlink()
        shutil.rmtree(releases / "CH01-R30-LEGACY-DESIGN-RECOVERY-01-assets")
        (releases / "CH01-R30-LEGACY-DESIGN-RECOVERY-01.json").unlink()
        shutil.rmtree(releases / "CH01-R29-DEVELOPMENT-RESEARCH-EVIDENCE-01-assets")
        (releases / "CH01-R29-DEVELOPMENT-RESEARCH-EVIDENCE-01.json").unlink()
        (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")
        (doc_root / "catalog/module-catalog.json").write_bytes(
            (releases / f"{RELEASE}-assets/module-catalog.json").read_bytes()
        )
        index_path = releases / "release-index.json"
        index = json.loads(index_path.read_text(encoding="utf-8"))
        index["releases"] = [
            item for item in index["releases"]
            if item["release_id"] not in {
                "CH01-R29-DEVELOPMENT-RESEARCH-EVIDENCE-01",
                "CH01-R30-LEGACY-DESIGN-RECOVERY-01",
                "CH01-R31-DESIGN-SOURCE-COVERAGE-01",
                "CH01-R32-LOBBY-DESIGN-CONTRACT-01", "CH01-R33-LOBBY-NAVIGATION-CONTRACT-01",
                "CH01-R34-TOWER-META-PROGRESSION-DESIGN-01",
                "CH01-R35-TOWER-META-STORAGE-DEFERRAL-01",
                "CH01-R36-TOWER-CHOICE-TOOLTIP-01",
            }
        ]
        index_path.write_text(
            json.dumps(index, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )

    def tearDown(self) -> None:
        self.temp.cleanup()

    def _manifest_path(self, release: str = RELEASE) -> Path:
        return self.repo / f"项目通用资料/正式文档/releases/{release}.json"

    def _manifest(self, release: str = RELEASE) -> dict:
        return json.loads(self._manifest_path(release).read_text(encoding="utf-8"))

    def _rewrite_manifest_and_index(self, manifest: dict) -> None:
        path = self._manifest_path()
        path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        index_path = self.repo / "项目通用资料/正式文档/releases/release-index.json"
        index = json.loads(index_path.read_text(encoding="utf-8"))
        next(item for item in index["releases"] if item["release_id"] == RELEASE)["sha256"] = digest(path)
        index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    def test_00_r26_r27_and_r28_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, RELEASE)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, "CH01-R26-CANONICAL-01")["module_count"], 31)
        self.assertEqual(validate_release(self.repo, PARENT)["module_count"], 31)

    def test_01_only_lifecycle_changes_and_30_modules_are_inherited_exactly(self) -> None:
        current = {item["module_id"]: item for item in self._manifest()["modules"]}
        parent = {item["module_id"]: item for item in self._manifest(PARENT)["modules"]}
        changed = {module_id for module_id in current if current[module_id] != parent[module_id]}
        self.assertEqual(changed, {LIFECYCLE})
        self.assertEqual(current[LIFECYCLE]["revision"], 4)
        self.assertEqual(parent[LIFECYCLE]["revision"], 3)

    def test_02_wrong_parent_fails(self) -> None:
        manifest = self._manifest()
        manifest["parent_release_id"] = "CH01-R26-CANONICAL-01"
        self._rewrite_manifest_and_index(manifest)
        with self.assertRaisesRegex(ValidationError, "parent"):
            validate_release(self.repo)

    def test_03_second_module_change_fails(self) -> None:
        manifest = self._manifest()
        manifest["modules"][0]["revision"] += 1
        self._rewrite_manifest_and_index(manifest)
        with self.assertRaises(ValidationError):
            validate_release(self.repo)

    def test_04_r4_hash_forgery_fails(self) -> None:
        manifest = self._manifest()
        lifecycle = next(item for item in manifest["modules"] if item["module_id"] == LIFECYCLE)
        lifecycle["sha256"] = "0" * 64
        self._rewrite_manifest_and_index(manifest)
        with self.assertRaisesRegex(ValidationError, "module hash"):
            validate_release(self.repo)

    def test_05_inherited_field_drift_fails(self) -> None:
        manifest = self._manifest()
        inherited = next(item for item in manifest["modules"] if item["module_id"] != LIFECYCLE)
        inherited["related"] = []
        self._rewrite_manifest_and_index(manifest)
        with self.assertRaises(ValidationError):
            validate_release(self.repo)

    def test_06_unknown_current_fails(self) -> None:
        current = self.repo / "项目通用资料/正式文档/releases/CURRENT"
        current.write_text("CH01-R29-UNKNOWN-01\n", encoding="ascii")
        with self.assertRaisesRegex(ValidationError, "unknown"):
            validate_release(self.repo)

    def test_07_manifest_identity_mismatch_fails(self) -> None:
        manifest = self._manifest()
        manifest["release_id"] = "CH01-R29-UNKNOWN-01"
        self._rewrite_manifest_and_index(manifest)
        with self.assertRaises(ValidationError):
            validate_release(self.repo)


if __name__ == "__main__":
    unittest.main()

