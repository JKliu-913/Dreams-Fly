#!/usr/bin/env python3
"""R71 canonical-baseline hygiene recovery regressions."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
import unittest
from pathlib import Path

import test_return_exit_embedded_window_input_spec_chain_recovery_release as parent_fixture
from scan_canonical_dynamic import scan_repo
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R71-CANONICAL-BASELINE-HYGIENE-RECOVERY-01"
PARENT = "CH01-R70-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-SPEC-CHAIN-RECOVERY-01"
KEY = "canonical_baseline_hygiene_recovery"
EVIDENCE = KEY + "_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class CanonicalBaselineHygieneRecoveryReleaseTests(unittest.TestCase):
    keep_r68 = True
    keep_r69 = True
    keep_r70 = True
    keep_r71 = True
    tearDown = parent_fixture.EmbeddedInputSpecChainRecoveryReleaseTests.tearDown
    rewrite_fixed = parent_fixture.EmbeddedInputSpecChainRecoveryReleaseTests.rewrite_fixed

    @classmethod
    def setUpClass(cls):
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self):
        parent_fixture.EmbeddedInputSpecChainRecoveryReleaseTests.setUp(self)
        if not getattr(self, "keep_r72", False):
            from release_test_support import strip_r72
            strip_r72(self.repo)
        for relative in (
            "docs/reviews/gov_canonical_baseline_hygiene_recovery_01/dispatch.md",
        ):
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(self.source / relative, target)
        for module in self.manifest()["modules"]:
            relative = Path("项目通用资料/正式文档") / module["path"]
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(self.source / relative, target)

    def manifest(self, release: str = RELEASE) -> dict:
        return json.loads((self.repo / f"项目通用资料/正式文档/releases/{release}.json").read_text())

    def rewrite_manifest(self, manifest: dict) -> None:
        path = self.repo / f"项目通用资料/正式文档/releases/{RELEASE}.json"
        path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
        index_path = self.repo / "项目通用资料/正式文档/releases/release-index.json"
        index = json.loads(index_path.read_text())
        next(item for item in index["releases"] if item["release_id"] == RELEASE)["sha256"] = digest(path)
        index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n")

    def check(self) -> dict:
        return validate_release(self.repo, _validate_all_published=False)

    def test_release_and_33_inherited_modules(self):
        self.assertEqual(self.check()["release_id"], RELEASE)
        current = {m["module_id"]: m for m in self.manifest()["modules"]}
        parent = {m["module_id"]: m for m in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual(len(current), 34)
        self.assertEqual(parent["ENG-RUN-VALIDATION-001"]["revision"], 27)
        self.assertEqual(current["ENG-RUN-VALIDATION-001"]["revision"], 28)

    def test_wrong_parent_fails_closed(self):
        manifest = self.manifest()
        manifest["parent_release_id"] = "CH01-R69-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-RECOVERY-01"
        self.rewrite_manifest(manifest)
        with self.assertRaisesRegex(ValidationError, "parent mismatch"):
            self.check()

    def test_second_module_drift_fails_closed(self):
        manifest = self.manifest()
        next(item for item in manifest["modules"] if item["module_id"] != "ENG-RUN-VALIDATION-001")["revision"] += 1
        self.rewrite_manifest(manifest)
        with self.assertRaisesRegex(ValidationError, "immutable module path mismatch|must change exactly one module"):
            self.check()

    def test_contract_and_evidence_are_pinned(self):
        self.rewrite_fixed("task_order_plan", lambda plan: plan[KEY]["startup_layer"].update({"limit_bytes": 99999}))
        with self.assertRaisesRegex(ValidationError, "contract mismatch"):
            self.check()

    def test_current_dynamic_snapshot_injection_fails_scan(self):
        manifest = self.manifest()
        module = next(item for item in manifest["modules"] if item["module_id"] == "ENG-RUN-VALIDATION-001")
        path = self.repo / "项目通用资料/正式文档" / module["path"]
        path.write_text(path.read_text() + "\n当前实现清单：7/7 PASS\n")
        failures = scan_repo(self.repo, include_routes=False)
        self.assertTrue(any("completion_snapshot" in item or "test_or_evidence_count" in item for item in failures))

    def test_historical_r27_is_not_current_authority(self):
        historical = self.repo / "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0027.md"
        self.assertIn("R70", historical.read_text())
        self.assertEqual(scan_repo(self.repo, include_routes=False), [])

    def test_current_pointer_manifest_mismatch_fails_closed(self):
        (self.repo / "项目通用资料/正式文档/releases/CURRENT").write_text(PARENT + "\n", encoding="ascii")
        with self.assertRaises(ValidationError):
            self.check()

    def test_semantic_module_hash_is_pinned(self):
        manifest = self.manifest()
        module = next(item for item in manifest["modules"] if item["module_id"] == "ENG-RUN-VALIDATION-001")
        path = self.repo / "项目通用资料/正式文档" / module["path"]
        path.write_text(path.read_text().replace("失败关闭", "失败后继续", 1))
        module["sha256"] = digest(path)
        module["git_blob"] = subprocess.run(
            ["git", "hash-object", str(path)], capture_output=True, text=True, check=True
        ).stdout.strip()
        self.rewrite_fixed("catalog", lambda c: next(
            item for item in c["modules"] if item["module_id"] == "ENG-RUN-VALIDATION-001"
        ).update(module))
        manifest["fixed_inputs"] = self.manifest()["fixed_inputs"]
        self.rewrite_manifest(manifest)
        shutil.copy2(
            self.repo / manifest["fixed_inputs"]["catalog"]["path"],
            self.repo / "项目通用资料/正式文档/catalog/module-catalog.json",
        )
        with self.assertRaisesRegex(ValidationError, "semantic module mismatch"):
            self.check()


if __name__ == "__main__":
    unittest.main()

