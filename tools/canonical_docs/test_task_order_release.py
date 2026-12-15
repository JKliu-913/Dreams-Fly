#!/usr/bin/env python3
"""Release-level regressions for CH01-R27-TASK-ORDER-01."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from validate_canonical_release import ValidationError, validate_release
from release_test_support import strip_r37


RELEASE = "CH01-R27-TASK-ORDER-01"
PARENT = "CH01-R26-CANONICAL-01"
CHANGED = {
    "GOV-SOURCE-ROUTING-001",
    "GOV-WINDOWS-001",
    "GOV-TASK-LIFECYCLE-001",
    "GOV-CLOSEOUT-001",
}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class TaskOrderReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="task-order-release-")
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
        shutil.rmtree(releases / "CH01-R28-SERIAL-BOUNDARY-01-assets")
        (releases / "CH01-R28-SERIAL-BOUNDARY-01.json").unlink()
        (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")
        (doc_root / "catalog/module-catalog.json").write_bytes(
            (releases / f"{RELEASE}-assets/module-catalog.json").read_bytes()
        )
        index_path = releases / "release-index.json"
        index = json.loads(index_path.read_text(encoding="utf-8"))
        index["releases"] = [
            item for item in index["releases"]
            if item["release_id"] not in {
                "CH01-R28-SERIAL-BOUNDARY-01",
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

    def _manifest(self, release: str = RELEASE) -> tuple[Path, dict]:
        path = self.repo / f"项目通用资料/正式文档/releases/{release}.json"
        return path, json.loads(path.read_text(encoding="utf-8"))

    def _rewrite_manifest_and_index(self, manifest: dict) -> None:
        path, _ = self._manifest()
        path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        index_path = self.repo / "项目通用资料/正式文档/releases/release-index.json"
        index = json.loads(index_path.read_text(encoding="utf-8"))
        for item in index["releases"]:
            if item["release_id"] == RELEASE:
                item["sha256"] = digest(path)
        index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    def test_00_new_and_parent_release_resolve(self) -> None:
        releases = self.repo / "项目通用资料/正式文档/releases"
        published = {
            json.loads(path.read_text(encoding="utf-8"))["release_id"]
            for path in releases.glob("CH01-*.json")
            if json.loads(path.read_text(encoding="utf-8")).get("status") == "published"
        }
        self.assertEqual(published, {PARENT, RELEASE})
        self.assertEqual((releases / "CURRENT").read_text(encoding="ascii"), RELEASE + "\n")
        self.assertEqual(validate_release(self.repo, RELEASE)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["module_count"], 31)

    def test_01_exactly_four_gov_modules_change_and_27_are_identical(self) -> None:
        _, current = self._manifest()
        _, parent = self._manifest(PARENT)
        current_modules = {item["module_id"]: item for item in current["modules"]}
        parent_modules = {item["module_id"]: item for item in parent["modules"]}
        actual = {
            module_id for module_id in current_modules
            if current_modules[module_id]["sha256"] != parent_modules[module_id]["sha256"]
        }
        self.assertEqual(actual, CHANGED)
        self.assertEqual(sum(current_modules[item] == parent_modules[item] for item in current_modules), 27)

    def test_02_phase2_78_dispositions_are_inherited_byte_exact(self) -> None:
        _, current = self._manifest()
        _, parent = self._manifest(PARENT)
        for name in (
            "legacy_mapping", "dynamic_dispositions", "implementation_roadmap",
            "phase2_closeout", "module_schema",
        ):
            self.assertEqual(
                current["fixed_inputs"][name]["sha256"],
                parent["fixed_inputs"][name]["sha256"],
            )
        dispositions = json.loads(
            (self.repo / current["fixed_inputs"]["dynamic_dispositions"]["path"]).read_text()
        )
        self.assertEqual(len(dispositions["dispositions"]), 78)

    def test_03_tool_tamper_fails_even_when_manifest_is_unchanged(self) -> None:
        tool = self.repo / "tools/task_records/task_records.py"
        tool.write_text(tool.read_text(encoding="utf-8") + "# tamper\n", encoding="utf-8")
        with self.assertRaisesRegex(ValidationError, "task tool hash mismatch"):
            validate_release(self.repo)

    def test_04_removed_disposition_fails_even_after_rehashing(self) -> None:
        _, manifest = self._manifest()
        fixed = manifest["fixed_inputs"]["dynamic_dispositions"]
        path = self.repo / fixed["path"]
        data = json.loads(path.read_text(encoding="utf-8"))
        data["dispositions"].pop()
        data["candidate_count"] = 77
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        fixed["sha256"] = digest(path)
        self._rewrite_manifest_and_index(manifest)
        with self.assertRaisesRegex(ValidationError, "78/78"):
            validate_release(self.repo)

    def test_05_manifest_cannot_reference_dynamic_task_data(self) -> None:
        _, manifest = self._manifest()
        source = self.repo / manifest["fixed_inputs"]["task_record_schema"]["path"]
        dynamic = self.repo / "项目通用资料/项目记忆/任务生命周期/tasks/FAKE/task.json"
        dynamic.parent.mkdir(parents=True)
        shutil.copy2(source, dynamic)
        manifest["fixed_inputs"]["task_record_schema"] = {
            "path": dynamic.relative_to(self.repo).as_posix(),
            "sha256": digest(dynamic),
        }
        self._rewrite_manifest_and_index(manifest)
        with self.assertRaisesRegex(ValidationError, "dynamic task data"):
            validate_release(self.repo)


if __name__ == "__main__":
    unittest.main()

