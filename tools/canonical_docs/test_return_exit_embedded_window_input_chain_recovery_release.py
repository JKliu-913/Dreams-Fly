#!/usr/bin/env python3
"""R69 release integrity, authorization and inheritance regressions."""
from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
import unittest
from pathlib import Path

import test_return_exit_lobby_cancel_input_diagnostic_release as parent_fixture
from build_return_exit_embedded_window_input_chain_recovery_release import contract_path_allowed
from validate_canonical_release import ValidationError, validate_release

RELEASE = "CH01-R69-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-RECOVERY-01"
PARENT = "CH01-R68-RETURN-EXIT-LOBBY-CANCEL-QUALIFICATION-VIEWPORT-SIGNAL-RECOVERY-01"
KEY = "return_exit_embedded_window_input_chain_recovery"
EVIDENCE = KEY + "_evidence"

def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

class EmbeddedInputChainRecoveryReleaseTests(unittest.TestCase):
    keep_r68 = True
    keep_r69 = True
    def setUp(self):
        parent_fixture.LobbyCancelInputDiagnosticReleaseTests.setUp(self)
        if not getattr(self, "keep_r70", False):
            from release_test_support import strip_r70
            strip_r70(self.repo)
    tearDown = parent_fixture.LobbyCancelInputDiagnosticReleaseTests.tearDown
    rewrite_fixed = parent_fixture.LobbyCancelInputDiagnosticReleaseTests.rewrite_fixed

    @classmethod
    def setUpClass(cls):
        cls.source = Path(__file__).resolve().parents[2]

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
        self.assertEqual({k for k in current if current[k] != parent[k]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual(len(current), 34)
        self.assertEqual(current["ENG-RUN-VALIDATION-001"]["revision"], 26)
        self.assertEqual(parent["ENG-RUN-VALIDATION-001"]["revision"], 25)

    def test_rehashed_tampering_cannot_change_authorized_rules(self):
        original = self.manifest()
        plan_path = self.repo / original["fixed_inputs"]["task_order_plan"]["path"]
        plan_bytes = plan_path.read_bytes()
        frozen = json.loads(plan_bytes)[KEY]
        # Every top-level approved field is independently pinned, including nested
        # budgets, transforms, ordered observations, failure predicates and history.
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
        self.assertGreater(len(mutations), 130)
        for section, field, value in mutations:
            with self.subTest(section=section, field=field):
                self.rewrite_fixed("task_order_plan", lambda p: p[KEY][section].update({field:value}))
                with self.assertRaisesRegex(ValidationError, "contract mismatch"):
                    self.check()
                plan_path.write_bytes(plan_bytes)
                self.rewrite_manifest(original)

    def test_parent_plan_and_history_preserved(self):
        self.rewrite_fixed("task_order_plan", lambda p: p.pop("return_exit_lobby_cancel_qualification_viewport_signal_recovery"))
        with self.assertRaisesRegex(ValidationError, "inherited plan mismatch"):
            self.check()

    def test_parent_identity_fixed(self):
        m=self.manifest(); m["parent_release_id"]="CH01-R66-RETURN-EXIT-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-01"
        self.rewrite_manifest(m)
        with self.assertRaises(ValidationError): self.check()

    def test_approval_evidence_must_match_contract(self):
        self.rewrite_fixed(EVIDENCE, lambda e:e["qualification"].update({"authorization_revision":3}))
        with self.assertRaisesRegex(ValidationError, "evidence mismatch"): self.check()

    def test_evidence_path_escape_rejected(self):
        self.rewrite_fixed(EVIDENCE, lambda e:e.update({"user_approval_path":"../outside.md"}))
        with self.assertRaisesRegex(ValidationError, "user_approval evidence hash mismatch"): self.check()

    def test_predecessor_fact_drift_rejected(self):
        e=self.manifest()["fixed_inputs"][EVIDENCE]
        evidence=json.loads((self.repo/e["path"]).read_text())
        p=self.repo/evidence["predecessor_task_path"]
        d=json.loads(p.read_text()); d["outcome_status"]["independently_verified"]["state"]="established"
        p.write_text(json.dumps(d))
        with self.assertRaisesRegex(ValidationError, "predecessor_task evidence hash mismatch"): self.check()

    def test_approval_source_symlink_rejected(self):
        m=self.manifest()
        e=json.loads((self.repo/m["fixed_inputs"][EVIDENCE]["path"]).read_text())
        path=self.repo/e["user_approval_path"]
        copy=path.with_suffix(".copy")
        shutil.copy2(path,copy); path.unlink(); path.symlink_to(copy)
        with self.assertRaisesRegex(ValidationError, "user_approval evidence hash mismatch"): self.check()

    def test_semantic_negation_even_after_module_catalog_rehash_rejected(self):
        m=self.manifest()
        module=next(x for x in m["modules"] if x["module_id"]=="ENG-RUN-VALIDATION-001")
        path=self.repo/"项目通用资料/正式文档"/module["path"]
        text=path.read_text()
        self.assertIn("几何命中不能单独排除遮挡",text)
        path.write_text(text.replace("几何命中不能单独排除遮挡","几何命中可以单独排除遮挡"))
        module["sha256"]=digest(path)
        module["git_blob"]=subprocess.run(["git","hash-object",str(path)],capture_output=True,text=True,check=True).stdout.strip()
        self.rewrite_fixed("catalog",lambda c:next(x for x in c["modules"] if x["module_id"]==module["module_id"]).update(module))
        m["fixed_inputs"]=self.manifest()["fixed_inputs"]; self.rewrite_manifest(m)
        shutil.copy2(self.repo/m["fixed_inputs"]["catalog"]["path"],self.repo/"项目通用资料/正式文档/catalog/module-catalog.json")
        with self.assertRaisesRegex(ValidationError,"semantic module mismatch"): self.check()

    def test_coordinated_rehash_cannot_reauthorize_engine(self):
        self.rewrite_fixed("task_order_plan",lambda p:p[KEY]["scope"].update({"godot_runs":1}))
        self.rewrite_fixed(EVIDENCE,lambda p:p["scope"].update({"godot_runs":1}))
        with self.assertRaisesRegex(ValidationError,"contract mismatch"): self.check()

    def test_no_runtime_paths_allowed(self):
        for p in ("ch01_demo_scene.gd","lobby_test_scene.gd",
                  "tools/godot_validation/qualify_harness.py",
                  "validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_input_observer_minimum_loader.gd",
                  "validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_input_observer_consumer.gd",
                  "validation/ch01_return_exit_explicit_token_consumer_recovery/lobby_cancel_input_observer_route.json"):
            self.assertFalse(contract_path_allowed(p),p)

    def test_later_dynamic_status_not_frozen_into_immutable_release(self):
        p=self.repo/"项目通用资料/项目记忆/当前状态.md"
        p.write_text(p.read_text()+"\n后续节点合法动态进度，不更改历史发布。\n")
        self.assertEqual(self.check()["release_id"],RELEASE)

    def test_qualification_and_diagnostic_input_contracts_are_distinct(self):
        plan = json.loads((self.repo / self.manifest()["fixed_inputs"]["task_order_plan"]["path"]).read_text())[KEY]
        self.assertEqual(plan["coordinates"]["qualification_injection_viewport"], "root")
        self.assertEqual(plan["coordinates"]["diagnostic_injection_viewport"], "root")
        self.assertNotEqual(plan["coordinates"]["qualification_point"], plan["coordinates"]["diagnostic_point"])
        self.assertFalse(plan["coordinates"]["diagnostic_point_correction_allowed"])
        self.assertEqual(plan["qualification"]["fixtures"], [
            {"position": [240,160], "size": [480,240], "content_scale": 1},
            {"position": [720,360], "size": [480,240], "content_scale": 1.25},
        ])
        self.assertEqual(plan["qualification"]["max_coordinate_error_pixels"], 0.01)
        self.assertEqual(plan["qualification"]["budget"]["godot_project_process_max"], 2)
        self.assertEqual(plan["diagnostic"]["budget"]["godot_project_process_max"], 3)

    def test_empty_callback_cannot_be_reinterpreted_as_hidden(self):
        plan = json.loads((self.repo / self.manifest()["fixed_inputs"]["task_order_plan"]["path"]).read_text())[KEY]
        self.assertEqual(plan["predecessor_stop"]["button_up_visibility"], {})
        self.assertEqual(plan["predecessor_stop"]["empty_visibility_means"], "observation_not_established_not_early_hide")
        self.assertFalse(plan["predecessor_stop"]["old_logs_uniquely_reconstruct_input"])
        self.assertEqual(plan["qualification"]["inherited_failed_revisions"], [1,2])
        self.assertEqual(plan["technical_correction"]["no_propagation_documentation_method"], "push_unhandled_input")

if __name__=="__main__":
    unittest.main()

