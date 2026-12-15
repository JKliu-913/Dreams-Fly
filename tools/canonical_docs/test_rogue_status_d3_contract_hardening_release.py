#!/usr/bin/env python3
"""Release regressions for R48 rogue-status D3 contract hardening."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from release_test_support import strip_r49
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R48-ROGUE-STATUS-D3-CONTRACT-HARDENING-01"
PARENT = "CH01-R47-ROGUE-STATUS-D3-TRANSACTIONAL-ROUTE-01"
CHANGED = {"ENG-ARCH-001", "ENG-STATUS-001"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class RogueStatusD3ContractHardeningReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="rogue-status-d3-contract-hardening-")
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
        ):
            source = self.source / relative
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        strip_r49(self.repo)
        (self.repo / "项目通用资料/正式文档/releases/CURRENT").write_text(RELEASE + "\n", encoding="ascii")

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

    def assert_hardening_tamper_fails(self, key: str, value: object) -> None:
        self.rewrite_fixed(
            "task_order_plan",
            lambda plan: plan["rogue_status_d3_contract_hardening"].update({key: value}),
        )
        with self.assertRaisesRegex(ValidationError, "contract hardening boundary"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_exact_two_module_delta_and_run_flow_unchanged(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual(set(current), set(parent))
        self.assertEqual({module_id for module_id in current if current[module_id] != parent[module_id]}, CHANGED)
        self.assertEqual(current["ENG-ARCH-001"]["revision"], 7)
        self.assertEqual(current["ENG-STATUS-001"]["revision"], 5)
        self.assertEqual(current["GD-RUN-FLOW-001"], parent["GD-RUN-FLOW-001"])

    def test_02_current_d3_reachability_cannot_be_reduced_to_callable(self) -> None:
        self.assert_hardening_tamper_fails("reachability", {"current_d3_required_level": "callable_port"})

    def test_03_player_reachability_cannot_be_activated(self) -> None:
        self.assert_hardening_tamper_fails("reachability", {"formal_ch01_player_reachable_deferred_to": "D3"})

    def test_04_snapshot_cannot_lose_execution_authority(self) -> None:
        self.assert_hardening_tamper_fails("snapshot_authority", {"execution_truth": "mutable_catalog"})

    def test_05_partial_summary_comparison_cannot_be_allowed(self) -> None:
        self.assert_hardening_tamper_fails("snapshot_authority", {"partial_comparison_allowed": True})

    def test_06_typed_results_and_reason_set_are_frozen(self) -> None:
        self.assert_hardening_tamper_fails("typed_results", {"dictionary_or_null_success_contract_allowed": True})

    def test_07_diagnostic_owner_cannot_move_to_scene(self) -> None:
        self.assert_hardening_tamper_fails("diagnostic_ownership", {"owner": "scene"})

    def test_08_readiness_cannot_be_delayed_until_confirmation(self) -> None:
        self.assert_hardening_tamper_fails("readiness", {"required_before_draft_open": False})

    def test_09_r47_attempts_and_budget_cannot_reset(self) -> None:
        self.assert_hardening_tamper_fails("r47_invariants_preserved", {"prior_non_convergent_attempts": 0})

    def test_10_release_cannot_authorize_implementation(self) -> None:
        self.assert_hardening_tamper_fails("scope", {"implementation_authorized": True})

    def test_11_future_identity_requires_revision_four_and_new_authorization(self) -> None:
        self.assert_hardening_tamper_fails("future_implementation_identity", {"authorization_revision": 3})

    def test_12_qualification_cannot_replace_product_matrix(self) -> None:
        self.assert_hardening_tamper_fails("validation_phase_separation", {"formal_product_matrix_is_separate": False})

    def test_13_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(
            "rogue_status_d3_contract_hardening_evidence",
            lambda evidence: evidence["scope"].update({"godot_runs": 1}),
        )
        with self.assertRaisesRegex(ValidationError, "contract hardening evidence"):
            validate_release(self.repo)


if __name__ == "__main__":
    unittest.main()

