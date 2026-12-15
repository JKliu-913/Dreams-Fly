#!/usr/bin/env python3
"""R70 release integrity, authorization and inheritance regressions."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
import unittest
from pathlib import Path

import test_return_exit_embedded_window_input_chain_recovery_release as parent_fixture
from build_return_exit_embedded_window_input_spec_chain_recovery_release import contract_path_allowed
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R70-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-SPEC-CHAIN-RECOVERY-01"
PARENT = "CH01-R69-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-RECOVERY-01"
KEY = "return_exit_embedded_window_input_spec_chain_recovery"
EVIDENCE = KEY + "_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class EmbeddedInputSpecChainRecoveryReleaseTests(unittest.TestCase):
    keep_r68 = True
    keep_r69 = True
    keep_r70 = True
    tearDown = parent_fixture.EmbeddedInputChainRecoveryReleaseTests.tearDown
    rewrite_fixed = parent_fixture.EmbeddedInputChainRecoveryReleaseTests.rewrite_fixed

    @classmethod
    def setUpClass(cls):
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self):
        parent_fixture.EmbeddedInputChainRecoveryReleaseTests.setUp(self)
        if not getattr(self, "keep_r71", False):
            from release_test_support import strip_r71
            strip_r71(self.repo)
        for relative in (
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-QUALIFICATION-01/task.json",
            "docs/reviews/ch01_return_exit_embedded_window_input_chain_qualification_01/preflight_stop.md",
            "tools/godot_validation/evidence_root_bootstrap.py",
        ):
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(self.source / relative, target)

    def manifest(self, release=RELEASE):
        return json.loads((self.repo / f"项目通用资料/正式文档/releases/{release}.json").read_text())

    def rewrite_manifest(self, manifest):
        path = self.repo / f"项目通用资料/正式文档/releases/{RELEASE}.json"
        path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
        index_path = self.repo / "项目通用资料/正式文档/releases/release-index.json"
        index = json.loads(index_path.read_text())
        next(item for item in index["releases"] if item["release_id"] == RELEASE)["sha256"] = digest(path)
        index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n")

    def check(self):
        return validate_release(self.repo, _validate_all_published=False)

    def test_release_and_33_inherited_modules(self):
        self.assertEqual(self.check()["release_id"], RELEASE)
        current = {m["module_id"]: m for m in self.manifest()["modules"]}
        parent = {m["module_id"]: m for m in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual(len(current), 34)
        self.assertEqual(current["ENG-RUN-VALIDATION-001"]["revision"], 27)
        self.assertEqual(parent["ENG-RUN-VALIDATION-001"]["revision"], 26)

    def test_rehashed_tampering_cannot_change_authorized_rules(self):
        original = self.manifest()
        plan_path = self.repo / original["fixed_inputs"]["task_order_plan"]["path"]
        plan_bytes = plan_path.read_bytes()
        frozen = json.loads(plan_bytes)[KEY]
        mutations = []
        for section, fields in frozen.items():
            if not isinstance(fields, dict):
                continue
            for field, value in fields.items():
                changed = (not value) if isinstance(value, bool) else (
                    value + 1 if isinstance(value, (int, float)) else
                    "__unauthorized__" if isinstance(value, str) else
                    [] if isinstance(value, dict) else {}
                )
                mutations.append((section, field, changed))
        self.assertGreater(len(mutations), 55)
        for section, field, value in mutations:
            with self.subTest(section=section, field=field):
                self.rewrite_fixed("task_order_plan", lambda p: p[KEY][section].update({field: value}))
                with self.assertRaisesRegex(ValidationError, "contract mismatch"):
                    self.check()
                plan_path.write_bytes(plan_bytes)
                self.rewrite_manifest(original)

    def test_parent_plan_and_history_preserved(self):
        self.rewrite_fixed("task_order_plan", lambda p: p.pop("return_exit_embedded_window_input_chain_recovery"))
        with self.assertRaisesRegex(ValidationError, "inherited plan mismatch"):
            self.check()

    def test_approval_evidence_must_match_contract(self):
        self.rewrite_fixed(EVIDENCE, lambda e: e["successor_identity"].update({"authorization_revision": 1}))
        with self.assertRaisesRegex(ValidationError, "evidence mismatch"):
            self.check()

    def test_predecessor_zero_run_fact_drift_rejected(self):
        item = self.manifest()["fixed_inputs"][EVIDENCE]
        evidence = json.loads((self.repo / item["path"]).read_text())
        path = self.repo / evidence["predecessor_task_path"]
        task = json.loads(path.read_text())
        task["outcome_status"]["independently_verified"]["state"] = "established"
        path.write_text(json.dumps(task))
        with self.assertRaisesRegex(ValidationError, "predecessor_task evidence hash mismatch"):
            self.check()

    def test_semantic_negation_rejected_after_rehash(self):
        manifest = self.manifest()
        module = next(item for item in manifest["modules"] if item["module_id"] == "ENG-RUN-VALIDATION-001")
        path = self.repo / "项目通用资料/正式文档" / module["path"]
        text = path.read_text()
        self.assertIn("不得预填未来结果散列", text)
        path.write_text(text.replace("不得预填未来结果散列", "允许预填未来结果散列", 1))
        module["sha256"] = digest(path)
        module["git_blob"] = subprocess.run(["git", "hash-object", str(path)], capture_output=True, text=True, check=True).stdout.strip()
        self.rewrite_fixed("catalog", lambda c: next(x for x in c["modules"] if x["module_id"] == module["module_id"]).update(module))
        manifest["fixed_inputs"] = self.manifest()["fixed_inputs"]
        self.rewrite_manifest(manifest)
        shutil.copy2(self.repo / manifest["fixed_inputs"]["catalog"]["path"], self.repo / "项目通用资料/正式文档/catalog/module-catalog.json")
        with self.assertRaisesRegex(ValidationError, "semantic module mismatch"):
            self.check()

    def test_contract_identity_budget_and_chain(self):
        plan = json.loads((self.repo / self.manifest()["fixed_inputs"]["task_order_plan"]["path"]).read_text())[KEY]
        self.assertEqual(plan["successor_identity"]["authorization_revision"], 2)
        self.assertEqual(plan["predecessor_stop"]["godot_project_process_count"], 0)
        self.assertEqual(plan["successor_identity"]["stage_sequence"], ["environment_readiness", "harness_qualification"])
        self.assertTrue(plan["environment_spec"]["build_before_stage_occupancy"])
        self.assertTrue(plan["qualification_spec"]["derive_only_from_verified_real_environment_spec_and_result"])
        self.assertEqual(plan["evidence_root_and_identity"]["identity_marker_fields"], [
            "task_id", "acceptance_target_id", "authorization_revision",
        ])
        self.assertEqual(plan["evidence_root_and_identity"]["authorization_identity_fields"], [
            "task_id", "acceptance_target_id", "authorization_revision", "stage",
        ])
        bootstrap = (self.repo / "tools/godot_validation/evidence_root_bootstrap.py").read_text()
        identity_block = bootstrap.split("IDENTITY_FIELDS", 1)[1].split(")", 1)[0]
        self.assertIn('"task_id"', identity_block)
        self.assertIn('"acceptance_target_id"', identity_block)
        self.assertIn('"authorization_revision"', identity_block)
        self.assertNotIn('"stage"', identity_block)
        self.assertEqual(plan["qualification_budget"], {
            "cold_import_max": 1, "harness_qualification_max": 1,
            "dialog_input_diagnostic_max": 0, "product_matrix_max": 0,
            "automatic_retry_max": 0, "godot_project_process_max": 2,
        })

    def test_no_runtime_paths_allowed(self):
        for path in (
            "ch01_demo_scene.gd",
            "tools/godot_validation/qualify_harness.py",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/dialog_input_observer_v3.gd",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_embedded_input_observer_minimum_loader.gd",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_embedded_input_observer_consumer.gd",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_embedded_input_chain_route.json",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_embedded_input_chain_spec_builder.py",
        ):
            self.assertFalse(contract_path_allowed(path), path)

    def test_dynamic_status_is_not_immutable_input(self):
        path = self.repo / "项目通用资料/项目记忆/当前状态.md"
        path.write_text(path.read_text() + "\n后续合法动态进度。\n")
        self.assertEqual(self.check()["release_id"], RELEASE)


if __name__ == "__main__":
    unittest.main()

