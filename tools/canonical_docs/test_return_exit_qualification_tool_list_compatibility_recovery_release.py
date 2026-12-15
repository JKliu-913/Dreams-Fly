#!/usr/bin/env python3
"""Release regressions for R64 qualification tool-list compatibility recovery."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from build_return_exit_qualification_tool_list_compatibility_recovery_release import contract_path_allowed
from release_test_support import strip_r65
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R64-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-RECOVERY-01"
PARENT = "CH01-R63-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-RECOVERY-01"
CONTRACT_KEY = "return_exit_qualification_tool_list_compatibility_recovery"
EVIDENCE_KEY = "return_exit_qualification_tool_list_compatibility_recovery_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class QualificationToolListCompatibilityRecoveryReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="qualification-tool-list-compatibility-")
        self.repo = Path(self.temp.name)
        for relative in (
            "项目通用资料/正式文档",
            "项目通用资料/正式文档gpt+codex",
            "tools/task_records",
            "tools/canonical_docs",
            "docs/reviews",
        ):
            shutil.copytree(self.source / relative, self.repo / relative)
        files = (
            "项目通用资料/项目记忆/当前状态.md",
            "项目通用资料/项目记忆/策划中枢交接包.md",
            "项目通用资料/项目记忆/资源包状态索引.md",
            "项目通用资料/项目记忆/系统化开发执行口径.md",
            "项目通用资料/项目记忆/执行回传记录.md",
            "项目通用资料/项目记忆/任务生命周期/legacy-compat.json",
            "项目通用资料/项目记忆/任务生命周期/todo-static.md",
            "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-INDEPENDENT-VALIDATION-01/task.json",
            "docs/validation/ch01_return_exit_blocking_modal_priority_independent_validation_01/diagnostic_summary.md",
            "AGENTS.md",
        )
        for relative in files:
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        lifecycle = self.repo / "项目通用资料/项目记忆/任务生命周期"
        shutil.copytree(self.source / "项目通用资料/项目记忆/任务生命周期/compat", lifecycle / "compat")
        strip_r65(self.repo)

    def tearDown(self) -> None:
        self.temp.cleanup()

    def manifest(self, release: str = RELEASE) -> dict:
        return json.loads((self.repo / f"项目通用资料/正式文档/releases/{release}.json").read_text(encoding="utf-8"))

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
        with self.assertRaisesRegex(ValidationError, "qualification tool-list compatibility recovery contract"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, _validate_all_published=False)["release_id"], RELEASE)
        self.assertEqual(self.manifest(PARENT)["release_id"], PARENT)

    def test_01_only_validation_contract_changes(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"ENG-RUN-VALIDATION-001"})
        self.assertEqual((parent["ENG-RUN-VALIDATION-001"]["revision"], current["ENG-RUN-VALIDATION-001"]["revision"]), (20, 21))
        self.assertEqual(sum(current[key] == parent[key] for key in current), 33)

    def test_02_r63_stop_fact_is_frozen(self) -> None:
        self.assert_contract_tamper_fails("r63_stop_fact", {
            "harness_qualification_godot_process_count": 1,
            "blocking_modal_validation_count": 1,
            "failure_code": "tool_drift",
            "old_identity_rerun_allowed": True,
        })

    def test_03_schema_compatibility_is_single_source_and_fail_closed(self) -> None:
        self.assert_contract_tamper_fails("schema_compatibility", {
            "single_shared_resolver_required": False,
            "field_union_allowed": True,
            "field_precedence_allowed": True,
            "both_fields_rule": "prefer_shared",
        })

    def test_04_invalid_lists_and_unknown_aliases_are_rejected(self) -> None:
        self.assert_contract_tamper_fails("schema_compatibility", {
            "unknown_alias_allowed": True,
            "empty_list_allowed": True,
            "duplicate_entries_allowed": True,
            "missing_both_fields_allowed": True,
        })

    def test_05_r63_and_historical_routes_are_preserved(self) -> None:
        self.assert_contract_tamper_fails("schema_compatibility", {
            "r63_route_preserved_byte_read_only": False,
            "historical_route_behavior_preserved": False,
            "route_hash_binding_preserved": False,
        })

    def test_06_implementation_is_offline_and_narrow(self) -> None:
        self.assert_contract_tamper_fails("implementation_task", {
            "product_files_changed": True,
            "route_manifests_changed": True,
            "godot_runs": 1,
            "establishes_runtime_qualification": True,
        })

    def test_07_runtime_qualification_identity_and_budget_are_fixed(self) -> None:
        self.assert_contract_tamper_fails("runtime_qualification_task", {
            "acceptance_target_id": "old",
            "authorization_revision": 2,
            "budget": {"godot_project_process_max": 3},
            "establishes_blocking_modal_product_result": True,
        })

    def test_08_focused_recovery_preserves_cases_and_requires_fresh_approval(self) -> None:
        self.assert_contract_tamper_fails("focused_validation_recovery_task", {
            "case_count": 6,
            "screenshot_count": 5,
            "qualification_task_must_close_first": False,
            "fresh_user_authorization_required": False,
        })

    def test_09_no_full_matrix_or_automatic_successor(self) -> None:
        self.assert_contract_tamper_fails("serial_and_conclusion_boundary", {
            "automatic_successor_start": True,
            "full_twenty_case_matrix_in_this_route": True,
            "return_exit_independently_verified": True,
        })

    def test_10_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["schema_compatibility"].update({"field_union_allowed": True}))
        with self.assertRaisesRegex(ValidationError, "qualification tool-list compatibility recovery evidence"):
            validate_release(self.repo)

    def test_11_later_dynamic_status_is_not_immutable_input(self) -> None:
        status = self.repo / "项目通用资料/项目记忆/当前状态.md"
        before = status.read_bytes()
        status.write_bytes(before + b"\nR71 historical-release non-contract sentinel.\n")
        self.assertNotEqual(before, status.read_bytes())
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)

    def test_12_contract_scope_rejects_product_and_active_harness(self) -> None:
        self.assertTrue(contract_path_allowed("项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0021.md"))
        self.assertFalse(contract_path_allowed("ch01_demo_scene.gd"))
        self.assertFalse(contract_path_allowed("tools/godot_validation/qualify_harness.py"))
        self.assertFalse(contract_path_allowed("validation/ch01_return_exit_explicit_token_consumer_recovery/blocking_modal_priority_recovery_route.json"))

    def test_13_release_has_zero_product_harness_or_godot_execution(self) -> None:
        self.assert_contract_tamper_fails("scope", {
            "godot_product_files_changed": True,
            "godot_validation_executable_behavior_changed": True,
            "godot_runs": 1,
        })


if __name__ == "__main__":
    unittest.main()

