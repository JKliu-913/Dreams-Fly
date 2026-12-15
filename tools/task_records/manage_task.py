#!/usr/bin/env python3
"""Formal CLI for canonical task-record mutations."""

from __future__ import annotations

import argparse
import json
from pathlib import Path

from task_records import RETURN_TYPES, append_return, initialize_task, transition_task


def load_text(path: str) -> str:
    return Path(path).read_text(encoding="utf-8")


def load_json(value: str | None):
    return json.loads(value) if value else None


def parser() -> argparse.ArgumentParser:
    root = argparse.ArgumentParser()
    root.add_argument("--repo", default=".")
    commands = root.add_subparsers(dest="command", required=True)

    init = commands.add_parser("init")
    init.add_argument("--task-id", required=True)
    init.add_argument("--task-name-zh", required=True)
    init.add_argument("--execution-window", required=True)
    init.add_argument("--canonical-baseline", required=True)
    init.add_argument("--active-worktree", required=True)
    init.add_argument("--return-file", required=True)
    init.add_argument("--expected-main", required=True)
    init.add_argument("--return-type", choices=sorted(RETURN_TYPES), default="dispatch")

    add = commands.add_parser("add-return")
    add.add_argument("--task-id", required=True)
    add.add_argument("--return-file", required=True)
    add.add_argument("--expected-main", required=True)
    add.add_argument("--return-type", choices=sorted(RETURN_TYPES), default="supplement")

    transition = commands.add_parser("transition")
    transition.add_argument("--task-id", required=True)
    transition.add_argument("--to-state", required=True)
    transition.add_argument("--return-file", required=True)
    transition.add_argument("--expected-main", required=True)
    transition.add_argument("--return-type", choices=sorted(RETURN_TYPES), required=True)
    transition.add_argument("--result-commit")
    transition.add_argument("--main-merge-commit")
    transition.add_argument("--closure-reason")
    transition.add_argument("--closed-on")
    transition.add_argument("--outcome-json")
    transition.add_argument("--responsibility-transfer-json")
    transition.add_argument("--successor-task-id", action="append")
    transition.add_argument("--replacement-task-id", action="append")
    return root


def main() -> int:
    args = parser().parse_args()
    repo = Path(args.repo).resolve()
    if args.command == "init":
        task = initialize_task(
            repo,
            task_id=args.task_id,
            task_name_zh=args.task_name_zh,
            execution_window=args.execution_window,
            canonical_baseline=args.canonical_baseline,
            active_worktree=args.active_worktree,
            initial_return=load_text(args.return_file),
            expected_main=args.expected_main,
            return_type=args.return_type,
        )
    elif args.command == "add-return":
        task = append_return(
            repo,
            args.task_id,
            load_text(args.return_file),
            expected_main=args.expected_main,
            return_type=args.return_type,
        )
    else:
        task = transition_task(
            repo,
            args.task_id,
            args.to_state,
            load_text(args.return_file),
            expected_main=args.expected_main,
            return_type=args.return_type,
            result_commit=args.result_commit,
            main_merge_commit=args.main_merge_commit,
            closure_reason=args.closure_reason,
            closed_on=args.closed_on,
            outcome_updates=load_json(args.outcome_json),
            responsibility_transfer=load_json(args.responsibility_transfer_json),
            successor_task_ids=args.successor_task_id,
            replacement_task_ids=args.replacement_task_id,
        )
    print(json.dumps({
        "task_id": task["task_id"],
        "state": task["lifecycle_state"],
        "revision": task["state_revision"],
        "latest_append_order": task["returns"][-1]["append_order"],
    }, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

