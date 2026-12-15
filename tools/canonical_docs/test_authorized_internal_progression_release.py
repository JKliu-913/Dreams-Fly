#!/usr/bin/env python3
"""R73 release structure checks; not runtime permission enforcement."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
import unittest
from pathlib import Path

import test_codex_gpt6_model_routing_release as parent_fixture
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R73-AUTHORIZED-INTERNAL-PROGRESSION-01"
PARENT = "CH01-R72-CODEX-GPT6-MODEL-ROUTING-01"
KEY = "authorized_internal_progression"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class AuthorizedInternalProgressionReleaseTests(unittest.TestCase):
    keep_r68 = keep_r69 = keep_r70 = keep_r71 = keep_r72 = keep_r73 = True
    tearDown = parent_fixture.CodexGpt6ModelRoutingReleaseTests.tearDown
    rewrite_fixed = parent_fixture.CodexGpt6ModelRoutingReleaseTests.rewrite_fixed

    @classmethod
    def setUpClass(cls):
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self):
        parent_fixture.CodexGpt6ModelRoutingReleaseTests.setUp(self)
        relative = "docs/reviews/gov_authorized_internal_progression_01/README.md"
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

    def assert_contract_tamper_fails(self, section: str, values: dict) -> None:
        self.rewrite_fixed("task_order_plan", lambda plan: plan[KEY][section].update(values))
        with self.assertRaisesRegex(ValidationError, "contract mismatch"):
            self.check()

    def test_release_and_33_inherited_modules(self):
        self.assertEqual(self.check()["release_id"], RELEASE)
        current = {m["module_id"]: m for m in self.manifest()["modules"]}
        parent = {m["module_id"]: m for m in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"GOV-CLOSEOUT-001"})
        self.assertEqual(len(current), 34)
        self.assertEqual(parent["GOV-CLOSEOUT-001"]["revision"], 6)
        self.assertEqual(current["GOV-CLOSEOUT-001"]["revision"], 7)

    def test_r72_remains_resolvable(self):
        self.assertEqual(validate_release(self.repo, release_id=PARENT,
                                         _validate_all_published=False)["release_id"], PARENT)

    def test_wrong_parent_fails_closed(self):
        manifest = self.manifest()
        manifest["parent_release_id"] = "CH01-R71-CANONICAL-BASELINE-HYGIENE-RECOVERY-01"
        self.rewrite_manifest(manifest)
        with self.assertRaisesRegex(ValidationError, "parent mismatch"):
            self.check()

    def test_second_module_drift_fails_closed(self):
        manifest = self.manifest()
        next(item for item in manifest["modules"] if item["module_id"] != "GOV-CLOSEOUT-001")["revision"] += 1
        self.rewrite_manifest(manifest)
        with self.assertRaisesRegex(ValidationError, "immutable module path mismatch|must change exactly one module"):
            self.check()

    def test_semantic_module_hash_is_pinned(self):
        manifest = self.manifest()
        module = next(item for item in manifest["modules"] if item["module_id"] == "GOV-CLOSEOUT-001")
        path = self.repo / "项目通用资料/正式文档" / module["path"]
        path.write_text(path.read_text() + "\n执行窗口可以自行批准合入。\n")
        module["sha256"] = digest(path)
        module["git_blob"] = subprocess.run(
            ["git", "hash-object", str(path)], capture_output=True, text=True, check=True
        ).stdout.strip()
        self.rewrite_fixed("catalog", lambda c: next(
            item for item in c["modules"] if item["module_id"] == "GOV-CLOSEOUT-001"
        ).update(module))
        manifest["fixed_inputs"] = self.manifest()["fixed_inputs"]
        self.rewrite_manifest(manifest)
        shutil.copy2(self.repo / manifest["fixed_inputs"]["catalog"]["path"],
                     self.repo / "项目通用资料/正式文档/catalog/module-catalog.json")
        with self.assertRaisesRegex(ValidationError, "semantic module mismatch"):
            self.check()

    def test_skip_separate_merge_approval_fails_closed(self):
        self.assert_contract_tamper_fails("scope", {"separate_actual_sha_review_before_each_fast_forward": False})

    def test_closeout_preauthorization_includes_merge_fails_closed(self):
        self.assert_contract_tamper_fails("scope", {"closeout_preauthorization_includes_second_fast_forward": True})

    def test_executor_self_advance_fails_closed(self):
        self.assert_contract_tamper_fails("scope", {"executor_stops_at_responsibility_boundary": False})

    def test_automatic_new_task_or_consumed_run_fails_closed(self):
        self.assert_contract_tamper_fails("scope", {"automatic_new_task_or_acceptance_or_consumed_run": True})

    def test_counter_reset_or_inferred_acceptance_fails_closed(self):
        self.assert_contract_tamper_fails("scope", {"failure_or_usage_counters_reset": True, "accepted_inferred": True})

    def test_missing_user_decision_trigger_fails_closed(self):
        self.rewrite_fixed("task_order_plan", lambda plan: plan[KEY]["user_decision_triggers"].pop())
        with self.assertRaisesRegex(ValidationError, "contract mismatch"):
            self.check()

    def test_historical_timestamp_as_authority_fails_closed(self):
        self.assert_contract_tamper_fails("design_sync", {"historical_message_or_timestamp_alone_is_authority": True})

    def test_rewriting_old_published_facts_fails_closed(self):
        self.assert_contract_tamper_fails("design_sync", {"mutate_old_published_modules_or_returns": True})

    def test_changed_subject_reuses_invalid_evidence_fails_closed(self):
        self.assert_contract_tamper_fails("design_sync", {"changed_subject_or_invalid_evidence_requires_validation": False})

    def test_dynamic_task_input_fails_closed(self):
        manifest = self.manifest()
        manifest["fixed_inputs"]["active_task"] = {
            "path": "项目通用资料/项目记忆/任务生命周期/active-index.json", "sha256": "0" * 64,
        }
        self.rewrite_manifest(manifest)
        with self.assertRaises(ValidationError):
            self.check()

    def test_current_pointer_manifest_mismatch_fails_closed(self):
        (self.repo / "项目通用资料/正式文档/releases/CURRENT").write_text(PARENT + "\n", encoding="ascii")
        with self.assertRaises(ValidationError):
            self.check()

    def test_operational_short_routes(self):
        guide = (self.source / "项目通用资料/项目记忆/系统化开发执行口径.md").read_text()
        handoff = (self.source / ".agents/skills/tower-defense-project-memory-handoff/references/dispatch-return.md").read_text()
        agents = (self.source / "AGENTS.md").read_text()
        for field in ("authorized_internal_progression", "user_decision_triggers"):
            self.assertIn(field, guide)
            self.assertIn(field, handoff)
        self.assertIn("GOV-CLOSEOUT-001", guide)
        self.assertIn("Executors still stop at responsibility boundaries", agents)
        self.assertIn("preauthorization never includes the second fast-forward", handoff)


if __name__ == "__main__":
    unittest.main()

