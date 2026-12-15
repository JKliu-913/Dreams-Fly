#!/usr/bin/env python3
"""Release regressions for CH01-R30-LEGACY-DESIGN-RECOVERY-01."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from validate_canonical_release import ValidationError, validate_release
from release_test_support import strip_r37


RELEASE = "CH01-R30-LEGACY-DESIGN-RECOVERY-01"
PARENT = "CH01-R29-DEVELOPMENT-RESEARCH-EVIDENCE-01"
CHANGED = {"GD-WORLD-001", "GD-FUTURE-001", "ENG-ARCH-001"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class LegacyDesignRecoveryReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="legacy-design-recovery-release-")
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
        shadow = self._read_manifest("CH01-R26-SHADOW-01", source_repo=self.source)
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
        (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")
        (doc_root / "catalog/module-catalog.json").write_bytes(
            (releases / f"{RELEASE}-assets/module-catalog.json").read_bytes()
        )
        index_path = releases / "release-index.json"
        index = json.loads(index_path.read_text(encoding="utf-8"))
        index["releases"] = [
            item for item in index["releases"]
            if item["release_id"] not in {"CH01-R31-DESIGN-SOURCE-COVERAGE-01", "CH01-R32-LOBBY-DESIGN-CONTRACT-01", "CH01-R33-LOBBY-NAVIGATION-CONTRACT-01", "CH01-R34-TOWER-META-PROGRESSION-DESIGN-01", "CH01-R35-TOWER-META-STORAGE-DEFERRAL-01", "CH01-R36-TOWER-CHOICE-TOOLTIP-01"}
        ]
        index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    def tearDown(self) -> None:
        self.temp.cleanup()

    def _manifest_path(self, release: str = RELEASE) -> Path:
        return self.repo / f"项目通用资料/正式文档/releases/{release}.json"

    def _read_manifest(self, release: str = RELEASE, source_repo: Path | None = None) -> dict:
        repo = source_repo or self.repo
        return json.loads((repo / f"项目通用资料/正式文档/releases/{release}.json").read_text(encoding="utf-8"))

    def _rewrite_manifest_and_index(self, manifest: dict) -> None:
        path = self._manifest_path()
        path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        index_path = self.repo / "项目通用资料/正式文档/releases/release-index.json"
        index = json.loads(index_path.read_text(encoding="utf-8"))
        next(item for item in index["releases"] if item["release_id"] == RELEASE)["sha256"] = digest(path)
        index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    def _rewrite_plan(self, plan: dict) -> None:
        manifest = self._read_manifest()
        plan_path = self.repo / manifest["fixed_inputs"]["task_order_plan"]["path"]
        plan_path.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        manifest["fixed_inputs"]["task_order_plan"]["sha256"] = digest(plan_path)
        self._rewrite_manifest_and_index(manifest)

    def test_00_r26_through_r30_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo)["release_id"], RELEASE)
        for release in (
            "CH01-R26-CANONICAL-01",
            "CH01-R27-TASK-ORDER-01",
            "CH01-R28-SERIAL-BOUNDARY-01",
            PARENT,
        ):
            self.assertEqual(validate_release(self.repo, release)["module_count"], 31)

    def test_01_only_three_modules_change_and_28_are_inherited(self) -> None:
        current = {item["module_id"]: item for item in self._read_manifest()["modules"]}
        parent = {item["module_id"]: item for item in self._read_manifest(PARENT)["modules"]}
        changed = {module_id for module_id in current if current[module_id] != parent[module_id]}
        self.assertEqual(changed, CHANGED)
        self.assertEqual(current["GD-WORLD-001"]["revision"], 3)
        self.assertEqual(current["GD-FUTURE-001"]["revision"], 3)
        self.assertEqual(current["ENG-ARCH-001"]["revision"], 4)
        self.assertTrue(all(current[module_id] == parent[module_id] for module_id in current if module_id not in CHANGED))

    def test_02_wrong_parent_fails(self) -> None:
        manifest = self._read_manifest()
        manifest["parent_release_id"] = "CH01-R28-SERIAL-BOUNDARY-01"
        self._rewrite_manifest_and_index(manifest)
        with self.assertRaisesRegex(ValidationError, "parent"):
            validate_release(self.repo)

    def test_03_fourth_module_change_fails(self) -> None:
        manifest = self._read_manifest()
        extra = next(item for item in manifest["modules"] if item["module_id"] not in CHANGED)
        extra["related"] = list(extra["related"]) + ["GD-FUTURE-001"]
        self._rewrite_manifest_and_index(manifest)
        with self.assertRaises(ValidationError):
            validate_release(self.repo)

    def test_04_changed_module_hash_forgery_fails(self) -> None:
        manifest = self._read_manifest()
        target = next(item for item in manifest["modules"] if item["module_id"] == "GD-FUTURE-001")
        target["sha256"] = "0" * 64
        self._rewrite_manifest_and_index(manifest)
        with self.assertRaisesRegex(ValidationError, "module hash"):
            validate_release(self.repo)

    def test_05_unchanged_module_metadata_drift_fails(self) -> None:
        manifest = self._read_manifest()
        target = next(item for item in manifest["modules"] if item["module_id"] == "ENG-COMBAT-001")
        target["related"] = []
        self._rewrite_manifest_and_index(manifest)
        with self.assertRaises(ValidationError):
            validate_release(self.repo)

    def test_06_dynamic_task_reference_fails(self) -> None:
        dynamic = self.repo / "项目通用资料/项目记忆/任务生命周期/active-index.json"
        dynamic.write_text('{"schema_version":1,"generated":true,"tasks":[]}\n', encoding="utf-8")
        manifest = self._read_manifest()
        fixed = manifest["fixed_inputs"]["implementation_roadmap"]
        fixed["path"] = "项目通用资料/项目记忆/任务生命周期/active-index.json"
        fixed["sha256"] = digest(dynamic)
        self._rewrite_manifest_and_index(manifest)
        with self.assertRaisesRegex(ValidationError, "dynamic task data"):
            validate_release(self.repo)

    def test_07_recovery_boundary_tampering_fails(self) -> None:
        manifest = self._read_manifest()
        plan_path = self.repo / manifest["fixed_inputs"]["task_order_plan"]["path"]
        plan = json.loads(plan_path.read_text(encoding="utf-8"))
        plan["legacy_design_recovery_boundary"]["declared_source_count"] = 10
        self._rewrite_plan(plan)
        with self.assertRaisesRegex(ValidationError, "recovery boundary"):
            validate_release(self.repo)

    def test_08_unresolved_design_gap_promotion_fails(self) -> None:
        manifest = self._read_manifest()
        plan_path = self.repo / manifest["fixed_inputs"]["task_order_plan"]["path"]
        plan = json.loads(plan_path.read_text(encoding="utf-8"))
        plan["legacy_design_recovery_boundary"]["unresolved_design_gaps_preserved"] = False
        self._rewrite_plan(plan)
        with self.assertRaisesRegex(ValidationError, "recovery boundary"):
            validate_release(self.repo)

    def test_09_manifest_identity_mismatch_fails(self) -> None:
        manifest = self._read_manifest()
        manifest["release_id"] = "CH01-R31-UNKNOWN-01"
        self._rewrite_manifest_and_index(manifest)
        with self.assertRaises(ValidationError):
            validate_release(self.repo)


if __name__ == "__main__":
    unittest.main()

