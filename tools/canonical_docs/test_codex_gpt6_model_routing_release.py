#!/usr/bin/env python3
"""R72 GPT-6 model-routing release regressions."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
import unittest
from pathlib import Path

import test_canonical_baseline_hygiene_recovery_release as parent_fixture
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R72-CODEX-GPT6-MODEL-ROUTING-01"
PARENT = "CH01-R71-CANONICAL-BASELINE-HYGIENE-RECOVERY-01"
KEY = "codex_gpt6_model_routing"
EVIDENCE = KEY + "_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class CodexGpt6ModelRoutingReleaseTests(unittest.TestCase):
    keep_r68 = True
    keep_r69 = True
    keep_r70 = True
    keep_r71 = True
    keep_r72 = True
    tearDown = parent_fixture.CanonicalBaselineHygieneRecoveryReleaseTests.tearDown
    rewrite_fixed = parent_fixture.CanonicalBaselineHygieneRecoveryReleaseTests.rewrite_fixed

    @classmethod
    def setUpClass(cls):
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self):
        parent_fixture.CanonicalBaselineHygieneRecoveryReleaseTests.setUp(self)
        if not getattr(self, "keep_r73", False):
            from release_test_support import strip_r73
            strip_r73(self.repo)
        relative = "docs/reviews/gov_codex_gpt6_model_routing_01/README.md"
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
        self.assertEqual(parent["ENG-RUN-VALIDATION-001"]["revision"], 28)
        self.assertEqual(current["ENG-RUN-VALIDATION-001"]["revision"], 29)

    def test_wrong_parent_fails_closed(self):
        manifest = self.manifest()
        manifest["parent_release_id"] = "CH01-R70-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-SPEC-CHAIN-RECOVERY-01"
        self.rewrite_manifest(manifest)
        with self.assertRaisesRegex(ValidationError, "parent mismatch"):
            self.check()

    def test_second_module_drift_fails_closed(self):
        manifest = self.manifest()
        next(item for item in manifest["modules"] if item["module_id"] != "ENG-RUN-VALIDATION-001")["revision"] += 1
        self.rewrite_manifest(manifest)
        with self.assertRaisesRegex(ValidationError, "immutable module path mismatch|must change exactly one module"):
            self.check()

    def test_semantic_module_hash_is_pinned(self):
        manifest = self.manifest()
        module = next(item for item in manifest["modules"] if item["module_id"] == "ENG-RUN-VALIDATION-001")
        path = self.repo / "项目通用资料/正式文档" / module["path"]
        path.write_text(path.read_text().replace("不得静默降级", "允许静默降级", 1))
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

    def test_wrong_default_model_fails_closed(self):
        self.rewrite_fixed("task_order_plan", lambda plan: plan[KEY]["scope"].update(
            {"default_recommendation": "gpt-6-astra"}
        ))
        with self.assertRaisesRegex(ValidationError, "contract mismatch"):
            self.check()

    def test_astra_generalization_fails_closed(self):
        self.rewrite_fixed("task_order_plan", lambda plan: plan[KEY]["routing"]["ordinary_implementation"].update(
            {"model": "gpt-6-astra"}
        ))
        with self.assertRaisesRegex(ValidationError, "contract mismatch"):
            self.check()

    def test_silent_downgrade_fails_closed(self):
        self.rewrite_fixed("task_order_plan", lambda plan: plan[KEY]["limits"].update(
            {"silent_downgrade_allowed": True}
        ))
        with self.assertRaisesRegex(ValidationError, "contract mismatch"):
            self.check()

    def test_remote_default_claim_fails_closed(self):
        self.rewrite_fixed("task_order_plan", lambda plan: plan[KEY]["limits"].update(
            {"remote_persistent_default_claim_allowed": True}
        ))
        with self.assertRaisesRegex(ValidationError, "contract mismatch"):
            self.check()

    def test_current_pointer_manifest_mismatch_fails_closed(self):
        (self.repo / "项目通用资料/正式文档/releases/CURRENT").write_text(PARENT + "\n", encoding="ascii")
        with self.assertRaises(ValidationError):
            self.check()

    def test_operational_routes_match_release(self):
        skill = (self.source / ".agents/skills/tower-defense-codex-mode-advisor/SKILL.md").read_text()
        agents = (self.source / "AGENTS.md").read_text()
        examples = (self.source / ".agents/skills/tower-defense-codex-mode-advisor/references/examples.md").read_text()
        for value in ("GPT-6 Astra", "GPT-6 Sol", "GPT-6 Luna"):
            self.assertIn(value, skill)
            self.assertIn(value, agents)
        self.assertIn("模型：GPT-6 Luna", examples)
        self.assertIn("模型：GPT-6 Sol", examples)
        self.assertIn("模型：GPT-6 Astra", examples)
        self.assertNotIn("模型：5.6 ", skill + examples)

    def test_r71_remains_resolvable(self):
        result = validate_release(self.repo, release_id=PARENT, _validate_all_published=False)
        self.assertEqual(result["release_id"], PARENT)


if __name__ == "__main__":
    unittest.main()

