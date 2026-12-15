#!/usr/bin/env python3
"""Repository-level tests for the canonical task-order record system."""

from __future__ import annotations

import copy
import json
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from task_records import (
    RecordError,
    append_return,
    build_views,
    initialize_task,
    transition_task,
    validate_repository,
)


BASELINE = "1" * 40
RESULT = "2" * 40
TASK_A = "TEST-ORDER-A-01"
TASK_B = "TEST-ORDER-B-01"
MEMORY = Path("项目通用资料/项目记忆")
LIFECYCLE = MEMORY / "任务生命周期"


class TaskOrderTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="task-order-")
        self.repo = Path(self.temp.name)
        (self.repo / LIFECYCLE / "tasks").mkdir(parents=True)
        (self.repo / LIFECYCLE / "compat").mkdir(parents=True)
        (self.repo / LIFECYCLE / "schema").mkdir(parents=True)
        shutil.copyfile(
            Path(__file__).resolve().parents[2]
            / LIFECYCLE
            / "schema/task-record-schema.json",
            self.repo / LIFECYCLE / "schema/task-record-schema.json",
        )
        (self.repo / LIFECYCLE / "todo-static.md").write_text(
            "## 有效门禁\n\n- 测试静态门禁。\n", encoding="utf-8"
        )
        (self.repo / LIFECYCLE / "legacy-compat.json").write_text(
            json.dumps(
                {
                    "schema_version": 1,
                    "authority": "frozen_compat_only",
                    "sources": [],
                    "legacy_tasks_imported": 0,
                },
                ensure_ascii=False,
                indent=2,
            )
            + "\n",
            encoding="utf-8",
        )

    def tearDown(self) -> None:
        self.temp.cleanup()

    def _clock(self, value: str):
        return lambda: value

    def _init(self, task_id: str, *, clock: str, allow_multiple: bool = False) -> None:
        initialize_task(
            self.repo,
            task_id=task_id,
            task_name_zh=f"夹具 {task_id}",
            execution_window="测试窗口",
            canonical_baseline=BASELINE,
            active_worktree=f"/private/tmp/{task_id.lower()}",
            initial_return=f"# {task_id} 初始化\n",
            expected_main=BASELINE,
            _clock=self._clock(clock),
            _test_mode=True,
            _test_allow_multiple_active=allow_multiple,
        )

    def _task_path(self, task_id: str) -> Path:
        return self.repo / LIFECYCLE / "tasks" / task_id / "task.json"

    def _read(self, task_id: str) -> dict:
        return json.loads(self._task_path(task_id).read_text(encoding="utf-8"))

    def _write(self, task_id: str, value: dict) -> None:
        self._task_path(task_id).write_text(
            json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )

    def _git(self, repo: Path, *args: str) -> str:
        result = subprocess.run(
            ["git", *args], cwd=repo, check=True, stdout=subprocess.PIPE,
            stderr=subprocess.PIPE, text=True,
        )
        return result.stdout.strip()

    def _real_git_worktree(self) -> tuple[Path, Path, str]:
        origin = self.repo / "real-origin"
        task_repo = self.repo / "real-task"
        origin.mkdir()
        self._git(origin, "init")
        self._git(origin, "symbolic-ref", "HEAD", "refs/heads/main")
        self._git(origin, "config", "user.name", "Task Record Test")
        self._git(origin, "config", "user.email", "task-record@example.invalid")
        lifecycle = origin / LIFECYCLE
        (lifecycle / "tasks").mkdir(parents=True)
        (lifecycle / "compat").mkdir()
        (lifecycle / "schema").mkdir()
        shutil.copy2(self.repo / LIFECYCLE / "schema/task-record-schema.json", lifecycle / "schema/task-record-schema.json")
        shutil.copy2(self.repo / LIFECYCLE / "todo-static.md", lifecycle / "todo-static.md")
        shutil.copy2(self.repo / LIFECYCLE / "legacy-compat.json", lifecycle / "legacy-compat.json")
        self._git(origin, "add", ".")
        self._git(origin, "commit", "-m", "fixture baseline")
        baseline = self._git(origin, "rev-parse", "HEAD")
        self._git(origin, "worktree", "add", "-b", "codex/task-order-test", str(task_repo), baseline)
        (task_repo / LIFECYCLE / "tasks").mkdir(parents=True)
        return origin, task_repo, baseline

    def test_00_interleaved_tasks_use_global_append_order_not_clock(self) -> None:
        """Required first E2E: two tasks, clock rollback, rebuildable views."""
        self._init(TASK_A, clock="2026-08-22T10:00:00+08:00")
        self._init(
            TASK_B,
            clock="2026-08-22T10:01:00+08:00",
            allow_multiple=True,
        )
        append_return(
            self.repo,
            TASK_A,
            "# A2\n",
            expected_main=BASELINE,
            _clock=self._clock("2026-08-22T10:02:00+08:00"),
            _test_mode=True,
            _test_allow_multiple_active=True,
        )
        append_return(
            self.repo,
            TASK_B,
            "# B2 clock rollback\n",
            expected_main=BASELINE,
            _clock=self._clock("2026-08-22T09:00:00+08:00"),
            _test_mode=True,
            _test_allow_multiple_active=True,
        )
        build_views(self.repo)
        result = validate_repository(self.repo, verify_projections=True)
        self.assertEqual(result["append_order_max"], 4)
        self.assertEqual(
            [item["append_order"] for item in self._read(TASK_A)["returns"]], [1, 3]
        )
        self.assertEqual(
            [item["append_order"] for item in self._read(TASK_B)["returns"]], [2, 4]
        )
        cache = (self.repo / MEMORY / "执行回传记录.md").read_text(encoding="utf-8")
        positions = [cache.index(f"追加顺序：{index}") for index in range(1, 5)]
        self.assertEqual(positions, sorted(positions))
        self.assertLess(cache.index("追加顺序：4"), cache.index("保存时间：2026-08-22T09:00"))

        paths = [
            LIFECYCLE / "active-index.json",
            LIFECYCLE / "terminal-index.json",
            MEMORY / "待办.md",
            MEMORY / "执行回传记录.md",
        ]
        before = {path: (self.repo / path).read_bytes() for path in paths}
        for path in paths:
            (self.repo / path).unlink()
        build_views(self.repo)
        self.assertEqual(before, {path: (self.repo / path).read_bytes() for path in paths})

    def test_01_global_order_duplicate_gap_and_per_task_regression_fail(self) -> None:
        self._init(TASK_A, clock="2026-08-22T10:00:00+08:00")
        self._init(TASK_B, clock="2026-08-22T10:01:00+08:00", allow_multiple=True)
        task = self._read(TASK_B)
        task["returns"][0]["append_order"] = 1
        self._write(TASK_B, task)
        with self.assertRaisesRegex(RecordError, "append_order"):
            validate_repository(self.repo, verify_projections=False)

        task["returns"][0]["append_order"] = 3
        self._write(TASK_B, task)
        with self.assertRaisesRegex(RecordError, "append_order"):
            validate_repository(self.repo, verify_projections=False)

    def test_02_current_checkout_active_task_and_main_preconditions_fail_closed(self) -> None:
        # This proves current-checkout visibility only; it is not a cross-worktree writer lock.
        self._init(TASK_A, clock="2026-08-22T10:00:00+08:00")
        with self.assertRaisesRegex(RecordError, "active writing task"):
            self._init(TASK_B, clock="2026-08-22T10:01:00+08:00")

        with self.assertRaisesRegex(RecordError, "main baseline"):
            append_return(
                self.repo,
                TASK_A,
                "# wrong main\n",
                expected_main="3" * 40,
                _clock=self._clock("2026-08-22T10:02:00+08:00"),
                _test_mode=True,
            )

    def test_03_failed_transaction_rolls_back_task_return_and_views(self) -> None:
        self._init(TASK_A, clock="2026-08-22T10:00:00+08:00")
        build_views(self.repo)
        task_before = self._task_path(TASK_A).read_bytes()
        view_paths = [
            LIFECYCLE / "active-index.json",
            LIFECYCLE / "terminal-index.json",
            MEMORY / "待办.md",
            MEMORY / "执行回传记录.md",
        ]
        views_before = {path: (self.repo / path).read_bytes() for path in view_paths}
        with self.assertRaisesRegex(RecordError, "accepted|outcome"):
            transition_task(
                self.repo,
                TASK_A,
                "待复审",
                "# invalid accepted\n",
                expected_main=BASELINE,
                outcome_updates={
                    "accepted": {
                        "state": "established",
                        "evidence_source": "automated_tests",
                        "evidence_reference": "green",
                    }
                },
                _clock=self._clock("2026-08-22T10:03:00+08:00"),
                _test_mode=True,
            )
        self.assertEqual(self._task_path(TASK_A).read_bytes(), task_before)
        self.assertFalse((self._task_path(TASK_A).parent / "returns/000002.md").exists())
        self.assertEqual(views_before, {path: (self.repo / path).read_bytes() for path in view_paths})

    def test_04_user_acceptance_requires_real_typed_local_return(self) -> None:
        self._init(TASK_A, clock="2026-08-22T10:00:00+08:00")
        task = self._read(TASK_A)
        task["outcome_status"]["accepted"] = {
            "state": "established",
            "evidence_source": "user_explicit",
            "evidence_reference": "arbitrary text",
        }
        self._write(TASK_A, task)
        with self.assertRaisesRegex(RecordError, "user_acceptance"):
            validate_repository(self.repo, verify_projections=False)

    def test_05_fast_forward_commit_identity_and_strict_shape(self) -> None:
        self._init(TASK_A, clock="2026-08-22T10:00:00+08:00")
        transition_task(
            self.repo, TASK_A, "待复审", "# review\n", expected_main=BASELINE,
            _clock=self._clock("2026-08-22T10:01:00+08:00"), _test_mode=True,
        )
        transition_task(
            self.repo, TASK_A, "待提交", "# approval\n", expected_main=BASELINE,
            _clock=self._clock("2026-08-22T10:02:00+08:00"), _test_mode=True,
        )
        transition_task(
            self.repo, TASK_A, "已提交待合入", "# submit\n", expected_main=BASELINE,
            result_commit=RESULT, _clock=self._clock("2026-08-22T10:03:00+08:00"),
            _test_mode=True,
        )
        with self.assertRaisesRegex(RecordError, "result_commit == main_merge_commit"):
            transition_task(
                self.repo, TASK_A, "合入后核验", "# bad merge\n", expected_main=BASELINE,
                main_merge_commit="3" * 40,
                _clock=self._clock("2026-08-22T10:04:00+08:00"), _test_mode=True,
            )

        task = self._read(TASK_A)
        task["unknown"] = True
        self._write(TASK_A, task)
        with self.assertRaisesRegex(RecordError, "unknown or missing task fields"):
            validate_repository(self.repo, verify_projections=False)

    def test_06_orphan_task_return_and_projection_tamper_fail(self) -> None:
        orphan = self.repo / LIFECYCLE / "tasks/ORPHAN-TASK-01/returns"
        orphan.mkdir(parents=True)
        with self.assertRaisesRegex(RecordError, "lacks task.json"):
            validate_repository(self.repo, verify_projections=False)

        shutil.rmtree(orphan.parent)
        self._init(TASK_A, clock="2026-08-22T10:00:00+08:00")
        (self._task_path(TASK_A).parent / "returns/999999.md").write_text("orphan\n")
        with self.assertRaisesRegex(RecordError, "orphan or missing return"):
            validate_repository(self.repo, verify_projections=False)

        (self._task_path(TASK_A).parent / "returns/999999.md").unlink()
        build_views(self.repo)
        active = self.repo / LIFECYCLE / "active-index.json"
        active.write_text(active.read_text() + " ", encoding="utf-8")
        with self.assertRaisesRegex(RecordError, "projection mismatch"):
            validate_repository(self.repo, verify_projections=True)

    def test_07_formal_cli_rejects_recorded_at_injection(self) -> None:
        result = subprocess.run(
            [
                "python3",
                str(Path(__file__).with_name("manage_task.py")),
                "--repo",
                str(self.repo),
                "add-return",
                "--task-id",
                TASK_A,
                "--return-file",
                "/dev/null",
                "--expected-main",
                BASELINE,
                "--recorded-at",
                "2026-08-22T00:00:00+08:00",
            ],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("unrecognized arguments", result.stderr)

    def test_08_missing_or_changed_return_and_bad_transition_fail(self) -> None:
        self._init(TASK_A, clock="2026-08-22T10:00:00+08:00")
        return_path = self._task_path(TASK_A).parent / "returns/000001.md"
        original = return_path.read_bytes()
        return_path.write_text("tampered\n", encoding="utf-8")
        with self.assertRaisesRegex(RecordError, "return hash mismatch"):
            validate_repository(self.repo, verify_projections=False)
        return_path.write_bytes(original)

        task = self._read(TASK_A)
        task["transition_history"][0]["revision"] = 2
        self._write(TASK_A, task)
        with self.assertRaisesRegex(RecordError, "transition history prefix"):
            validate_repository(self.repo, verify_projections=False)

    def test_09_user_acceptance_succeeds_only_with_local_typed_return(self) -> None:
        self._init(TASK_A, clock="2026-08-22T10:00:00+08:00")
        evidence = str(LIFECYCLE / "tasks" / TASK_A / "returns/000002.md")
        transition_task(
            self.repo,
            TASK_A,
            "待复审",
            "# 用户明确接受证据\n",
            expected_main=BASELINE,
            return_type="user_acceptance",
            outcome_updates={
                "accepted": {
                    "state": "established",
                    "evidence_source": "user_explicit",
                    "evidence_reference": evidence,
                }
            },
            _clock=self._clock("2026-08-22T10:01:00+08:00"),
            _test_mode=True,
        )
        self.assertEqual(validate_repository(self.repo)["status"], "PASS")

    def test_10_initialization_rollback_removes_orphan_directory(self) -> None:
        (self.repo / LIFECYCLE / "todo-static.md").unlink()
        with self.assertRaises(FileNotFoundError):
            self._init(TASK_A, clock="2026-08-22T10:00:00+08:00")
        self.assertFalse(self._task_path(TASK_A).parent.exists())

    def test_11_real_git_stale_worktree_cannot_claim_new_main(self) -> None:
        origin, task_repo, baseline = self._real_git_worktree()
        initialize_task(
            task_repo,
            task_id=TASK_A,
            task_name_zh="真实 Git 反例",
            execution_window="测试窗口",
            canonical_baseline=baseline,
            active_worktree=str(task_repo),
            initial_return="# 初始化\n",
            expected_main=baseline,
        )
        (origin / "main-moved.txt").write_text("main moved\n", encoding="utf-8")
        self._git(origin, "add", "main-moved.txt")
        self._git(origin, "commit", "-m", "advance main")
        new_main = self._git(origin, "rev-parse", "HEAD")
        with self.assertRaisesRegex(RecordError, "worktree HEAD mismatch"):
            append_return(task_repo, TASK_A, "# must fail\n", expected_main=new_main)
        task = json.loads((task_repo / LIFECYCLE / "tasks" / TASK_A / "task.json").read_text())
        self.assertEqual(len(task["returns"]), 1)

    def test_12_two_commit_positive_realigns_before_mechanical_closeout(self) -> None:
        origin, task_repo, baseline = self._real_git_worktree()
        initialize_task(
            task_repo,
            task_id=TASK_A,
            task_name_zh="双提交正向夹具",
            execution_window="测试窗口",
            canonical_baseline=baseline,
            active_worktree=str(task_repo),
            initial_return="# 初始化\n",
            expected_main=baseline,
        )
        transition_task(task_repo, TASK_A, "待复审", "# 实现回传\n", expected_main=baseline)
        transition_task(task_repo, TASK_A, "待提交", "# 提交批准\n", expected_main=baseline, return_type="submit_approval")
        self._git(task_repo, "add", ".")
        self._git(task_repo, "commit", "-m", "result commit")
        result_commit = self._git(task_repo, "rev-parse", "HEAD")
        self._git(origin, "merge", "--ff-only", "codex/task-order-test")
        self.assertEqual(self._git(origin, "rev-parse", "HEAD"), result_commit)
        self.assertEqual(self._git(task_repo, "rev-parse", "HEAD"), result_commit)

        transition_task(
            task_repo, TASK_A, "已提交待合入", "# 结果提交已合入\n",
            expected_main=result_commit, return_type="submit_complete", result_commit=result_commit,
        )
        transition_task(
            task_repo, TASK_A, "合入后核验", "# 快进核验\n",
            expected_main=result_commit, return_type="merge_complete", main_merge_commit=result_commit,
        )
        transition_task(
            task_repo, TASK_A, "已闭环", "# 机械收口\n",
            expected_main=result_commit, return_type="closeout",
            closure_reason="双提交正向夹具完成", closed_on="2026-08-22",
        )
        result = validate_repository(task_repo)
        self.assertEqual(result["active_count"], 0)
        self.assertEqual(result["terminal_count"], 1)


if __name__ == "__main__":
    unittest.main()

