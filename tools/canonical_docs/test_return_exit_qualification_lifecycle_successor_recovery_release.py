#!/usr/bin/env python3
"""Release regressions for R65 qualification lifecycle-successor recovery."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from build_return_exit_qualification_lifecycle_successor_recovery_release import contract_path_allowed
from validate_canonical_release import ValidationError, validate_release
from release_test_support import strip_r66


RELEASE = "CH01-R65-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-RECOVERY-01"
PARENT = "CH01-R64-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-RECOVERY-01"
CONTRACT_KEY = "return_exit_qualification_lifecycle_successor_recovery"
EVIDENCE_KEY = "return_exit_qualification_lifecycle_successor_recovery_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class QualificationLifecycleSuccessorRecoveryReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="qualification-lifecycle-successor-")
        self.repo = Path(self.temp.name)
        for relative in (
            "项目通用资料/正式文档",
            "项目通用资料/正式文档gpt+codex",
            "tools/task_records",
            "tools/canonical_docs",
            "docs/reviews",
        ):
            shutil.copytree(self.source / relative, self.repo / relative)
        for relative in (
            "项目通用资料/项目记忆/当前状态.md",
            "项目通用资料/项目记忆/策划中枢交接包.md",
            "项目通用资料/项目记忆/资源包状态索引.md",
            "项目通用资料/项目记忆/系统化开发执行口径.md",
            "项目通用资料/项目记忆/执行回传记录.md",
            "项目通用资料/项目记忆/任务生命周期/legacy-compat.json",
            "项目通用资料/项目记忆/任务生命周期/todo-static.md",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-QUALIFICATION-01/task.json",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-QUALIFICATION-AUTHORIZATION-ROUTE-COMPLETION-IMPLEMENTATION-01/task.json",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/qualification_tool_list_compatibility_route.json",
            "validation/ch01_return_exit_explicit_token_consumer_recovery/blocking_modal_priority_recovery_route.json",
            "AGENTS.md",
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        lifecycle = self.repo / "项目通用资料/项目记忆/任务生命周期"
        shutil.copytree(self.source / "项目通用资料/项目记忆/任务生命周期/compat", lifecycle / "compat")
        strip_r66(self.repo)

    def tearDown(self) -> None:
        self.temp.cleanup()

    def manifest(self, release: str = RELEASE) -> dict:
        path = self.repo / f"项目通用资料/正式文档/releases/{release}.json"
        return json.loads(path.read_text(encoding="utf-8"))

    def rewrite_manifest(self, manifest: dict) -> None:
        path = self.repo / f"项目通用资料/正式文档/releases/{RELEASE}.json"
        path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        index_path = self.repo / "项目通用资料/正式文档/releases/release-index.json"
        index = json.loads(index_path.read_text(encoding="utf-8"))
        next(item for item in index["releases"] if item["release_id"] == RELEASE)["sha256"] = digest(path)
        index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")

    def rewrite_fixed(self, key: str, mutate) -> None:
        manifest = self.manifest()
        path = self.repo / manifest["fixed_inputs"][key]["path"]
        value = json.loads(path.read_text(encoding="utf-8"))
        mutate(value)
        path.write_text(json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        manifest["fixed_inputs"][key]["sha256"] = digest(path)
        self.rewrite_manifest(manifest)

    def assert_contract_tamper_fails(self, section: str, values: dict) -> None:
        self.rewrite_fixed("task_order_plan", lambda plan: plan[CONTRACT_KEY][section].update(values))
        with self.assertRaisesRegex(ValidationError, "qualification lifecycle successor recovery contract"):
            validate_release(self.repo)

    def test_parent_and_only_validation_contract_changes(self) -> None:
        self.assertEqual(validate_release(self.repo, _validate_all_published=False)["release_id"], RELEASE)
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual((parent["ENG-RUN-VALIDATION-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (21, 22))

    def test_closed_identity_cannot_be_reopened_or_rerun(self) -> None:
        self.assert_contract_tamper_fails("closed_identity_fact", {
            "task_reopen_allowed": True,
            "authorization_revision_one_rerun_allowed": True,
            "godot_project_process_count": 1,
        })

    def test_successor_keeps_target_and_uses_revision_two(self) -> None:
        self.assert_contract_tamper_fails("qualification_successor", {
            "acceptance_target_id": "new_target",
            "authorization_revision": 1,
            "predecessor_zero_run_stop_inherited": False,
        })

    def test_route_v2_must_cover_both_identities_and_freeze_old_routes(self) -> None:
        self.assert_contract_tamper_fails("route_v2_implementation", {
            "focused_validation_identity_required": False,
            "route_v1_hash_binding_required": False,
            "r63_route_hash_binding_required": False,
            "godot_runs": 1,
        })

    def test_focused_validation_keeps_seven_cases_and_six_images(self) -> None:
        self.assert_contract_tamper_fails("focused_validation_successor", {
            "case_count": 6,
            "screenshot_count": 5,
            "qualification_successor_must_close_pass_first": False,
        })

    def test_no_automatic_successor_or_full_matrix(self) -> None:
        self.assert_contract_tamper_fails("serial_boundary", {
            "automatic_successor_start": True,
            "full_twenty_case_matrix_in_this_route": True,
            "new_identity_does_not_reset_history": False,
        })

    def test_scope_rejects_product_harness_and_existing_route_edits(self) -> None:
        self.assertTrue(contract_path_allowed("项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0022.md"))
        self.assertFalse(contract_path_allowed("ch01_demo_scene.gd"))
        self.assertFalse(contract_path_allowed("tools/godot_validation/qualify_harness.py"))
        self.assertFalse(contract_path_allowed("validation/ch01_return_exit_explicit_token_consumer_recovery/qualification_tool_list_compatibility_route.json"))

    def test_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["closed_identity_fact"].update({"task_reopen_allowed": True}))
        with self.assertRaisesRegex(ValidationError, "qualification lifecycle successor recovery evidence"):
            validate_release(self.repo)


if __name__ == "__main__":
    unittest.main(verbosity=2)

