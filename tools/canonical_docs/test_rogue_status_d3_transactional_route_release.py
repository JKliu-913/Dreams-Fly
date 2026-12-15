#!/usr/bin/env python3
"""Release regressions for R47 rogue-status D3 transactional route."""

from __future__ import annotations

import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from release_test_support import strip_r48
from validate_canonical_release import ValidationError, validate_release


RELEASE = "CH01-R47-ROGUE-STATUS-D3-TRANSACTIONAL-ROUTE-01"
PARENT = "CH01-R46-VALIDATION-EXECUTION-CONTRACT-CONSOLIDATION-01"
CHANGED = {"GD-ROGUE-STATUS-001", "ENG-STATUS-001", "ENG-ARCH-001"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class RogueStatusD3TransactionalRouteReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.source = Path(__file__).resolve().parents[2]

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="rogue-status-d3-transactional-route-")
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
        strip_r48(self.repo)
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

    def assert_route_tamper_fails(self, key: str, value: object) -> None:
        self.rewrite_fixed(
            "task_order_plan",
            lambda plan: plan["rogue_status_d3_transactional_route"].update({key: value}),
        )
        with self.assertRaisesRegex(ValidationError, "transactional route boundary"):
            validate_release(self.repo)

    def test_00_parent_and_current_resolve(self) -> None:
        self.assertEqual(validate_release(self.repo)["release_id"], RELEASE)
        self.assertEqual(validate_release(self.repo, PARENT)["release_id"], PARENT)

    def test_01_exact_three_module_delta(self) -> None:
        current = {item["module_id"]: item for item in self.manifest()["modules"]}
        parent = {item["module_id"]: item for item in self.manifest(PARENT)["modules"]}
        self.assertEqual(set(current), set(parent))
        self.assertEqual({module_id for module_id in current if current[module_id] != parent[module_id]}, CHANGED)
        self.assertEqual(current["GD-ROGUE-STATUS-001"]["revision"], 2)
        self.assertEqual(current["ENG-STATUS-001"]["revision"], 4)
        self.assertEqual(current["ENG-ARCH-001"]["revision"], 6)

    def test_02_repeat_cannot_stack(self) -> None:
        self.assert_route_tamper_fails("repeat_rule", {"tower": "stack"})

    def test_03_transaction_owner_cannot_move_to_scene(self) -> None:
        self.assert_route_tamper_fails("transaction_owner", "scene")

    def test_04_execution_port_cannot_be_async(self) -> None:
        self.assert_route_tamper_fails("execution_port", {"shape": "async"})

    def test_05_failure_cannot_discard_offer(self) -> None:
        self.assert_route_tamper_fails("failure_boundary", {"offer_and_selection": "discarded"})

    def test_06_old_route_cannot_be_reused(self) -> None:
        self.assert_route_tamper_fails("forbidden_reuse", [])

    def test_07_attempt_count_cannot_reset(self) -> None:
        self.assert_route_tamper_fails("acceptance_continuity", {"prior_non_convergent_attempts": 0})

    def test_08_run_budget_cannot_gain_retry(self) -> None:
        self.assert_route_tamper_fails("future_run_budget", {"automatic_retries": 1})

    def test_09_release_cannot_authorize_implementation(self) -> None:
        self.assert_route_tamper_fails("implementation_authorized_by_release", True)

    def test_10_evidence_tamper_fails(self) -> None:
        self.rewrite_fixed(
            "rogue_status_d3_transactional_route_evidence",
            lambda evidence: evidence.update({"any_top_level_failure_stops": False}),
        )
        with self.assertRaisesRegex(ValidationError, "transactional route evidence"):
            validate_release(self.repo)


if __name__ == "__main__":
    unittest.main()

