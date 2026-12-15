#!/usr/bin/env python3
"""Release regressions for R52 dynamic-status validator decoupling."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R52-DYNAMIC-STATUS-VALIDATOR-DECOUPLING-01"
PARENT = "CH01-R51-CANONICAL-TRUTH-VALIDATION-RECOVERY-01"
CONTRACT_KEY = "dynamic_status_validator_decoupling"
EVIDENCE_KEY = "dynamic_status_validator_decoupling_evidence"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class DynamicStatusValidatorDecouplingReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="dynamic-status-validator-decoupling-")
        self.repo = Path(self.temp.name)
        for relative in (
            "项目通用资料/正式文档",
            "项目通用资料/正式文档gpt+codex",
            "tools/task_records",
            "tools/canonical_docs",
            "docs/reviews",
        ):
            shutil.copytree(self.source / relative, self.repo / relative)
        lifecycle = self.repo / "项目通用资料/项目记忆/任务生命周期"
        lifecycle.mkdir(parents=True)
        shutil.copy2(self.source / "项目通用资料/项目记忆/任务生命周期/legacy-compat.json", lifecycle / "legacy-compat.json")
        shutil.copy2(self.source / "项目通用资料/项目记忆/任务生命周期/todo-static.md", lifecycle / "todo-static.md")
        shutil.copytree(self.source / "项目通用资料/项目记忆/任务生命周期/compat", lifecycle / "compat")
        for relative in (
            "AGENTS.md",
            "项目通用资料/项目记忆/当前状态.md",
            "项目通用资料/项目记忆/资源包状态索引.md",
            "项目通用资料/项目记忆/系统化开发执行口径.md",
            "项目通用资料/项目记忆/历史/执行回传/2026-07.md",
            "项目通用资料/项目记忆/历史/执行回传/2026-08.md",
            "项目通用资料/项目记忆/执行回传记录.md",
            "docs/validation/ch01_hero_skill_player_visible_feedback_implementation_01/user_acceptance.md",
            "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/failure_classification.md",
            "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/recovery_revision_02/failure_classification.md",
            "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/archive_manifest.json",
            "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/replay_result.json",
            "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/restore_verification.json",
            "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/product_candidate.patch",
            "docs/validation/ch01_rogue_status_d4a_mouse_player_reachability_implementation_01/transfer/validation_harness_candidate.patch",
            "docs/validation/ch01_rogue_status_d4a_contract_hardened_rev3_implementation_01/failure_classification.md",
            "docs/validation/ch01_rogue_status_d4a_contract_hardened_rev3_implementation_01/restore_verification.json",
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)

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

    def status_path(self) -> Path:
        return self.repo / "项目通用资料/项目记忆/当前状态.md"

    def replace_date_line(self, replacement: str) -> None:
        path = self.status_path()
        lines = path.read_text(encoding="utf-8").splitlines()
        lines = [replacement if line.startswith("更新时间：") else line for line in lines]
        path.write_text("\n".join(lines) + "\n", encoding="utf-8")

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_exactly_one_governance_module_changes(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual(set(current), set(parent))
        self.assertEqual({key for key in current if current[key] != parent[key]}, {"GOV-DOC-SYNC-001"})
        self.assertEqual((parent["GOV-DOC-SYNC-001"]["revision"], current["GOV-DOC-SYNC-001"]["revision"]), (2, 3))

    def test_02_other_modules_are_byte_identical(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertTrue(all(current[key] == parent[key] for key in current if key != "GOV-DOC-SYNC-001"))

    def test_03_contract_tamper_fails(self) -> None:
        self.rewrite_fixed("task_order_plan", lambda plan: plan[CONTRACT_KEY]["dynamic_timestamp"].update({"historical_date_equality_required": True}))
        with self.assertRaisesRegex(ValidationError, "decoupling boundary"):
            validate_release(self.repo, RELEASE, _validate_all_published=False)

    def test_04_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(EVIDENCE_KEY, lambda evidence: evidence["scope"].update({"godot_runs": 1}))
        with self.assertRaisesRegex(ValidationError, "decoupling evidence"):
            validate_release(self.repo, RELEASE, _validate_all_published=False)

    def test_05_date_can_advance_without_historical_equality(self) -> None:
        self.replace_date_line("更新时间：2099-12-31")
        self.assertEqual(validate_release(self.repo, RELEASE, _validate_all_published=False)["release_id"], RELEASE)

    def test_06_date_line_missing_fails(self) -> None:
        self.replace_date_line("更新日期：2026-09-14")
        with self.assertRaisesRegex(ValidationError, "updated-on metadata mismatch"):
            validate_release(self.repo, RELEASE, _validate_all_published=False)

    def test_07_duplicate_date_line_fails(self) -> None:
        path = self.status_path()
        path.write_text(path.read_text(encoding="utf-8") + "更新时间：2026-09-15\n", encoding="utf-8")
        with self.assertRaisesRegex(ValidationError, "updated-on metadata mismatch"):
            validate_release(self.repo, RELEASE, _validate_all_published=False)

    def test_08_non_strict_format_fails(self) -> None:
        self.replace_date_line("更新时间：2026-9-4")
        with self.assertRaisesRegex(ValidationError, "updated-on metadata mismatch"):
            validate_release(self.repo, RELEASE, _validate_all_published=False)

    def test_09_invalid_calendar_date_fails(self) -> None:
        self.replace_date_line("更新时间：2026-02-30")
        with self.assertRaisesRegex(ValidationError, "updated-on metadata mismatch"):
            validate_release(self.repo, RELEASE, _validate_all_published=False)

    def test_10_dynamic_semantics_remain_fail_closed(self) -> None:
        path = self.status_path()
        path.write_text(path.read_text(encoding="utf-8").replace("共享验证执行核心整体PASS（通过）仍未建立", "共享验证执行核心整体PASS（通过）已建立"), encoding="utf-8")
        with self.assertRaisesRegex(ValidationError, "dynamic status mismatch"):
            validate_release(self.repo, RELEASE, _validate_all_published=False)

    def test_11_product_and_godot_scope_remain_zero(self) -> None:
        contract = self.manifest()["fixed_inputs"]["task_order_plan"]["path"]
        plan = json.loads((self.repo / contract).read_text(encoding="utf-8"))
        scope = plan[CONTRACT_KEY]["scope"]
        self.assertFalse(scope["godot_product_files_changed"])
        self.assertFalse(scope["godot_validation_tools_changed"])
        self.assertEqual(scope["godot_runs"], 0)
        self.assertFalse(scope["prior_dynamic_candidate_applied"])


if __name__ == "__main__":
    unittest.main()

