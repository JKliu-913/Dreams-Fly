#!/usr/bin/env python3
"""Canonical task state, append-only returns, global order, and projections."""

from __future__ import annotations

import fcntl
import hashlib
import json
import re
import shutil
import subprocess
from contextlib import contextmanager
from datetime import date, datetime, timezone
from pathlib import Path
from typing import Any, Callable, Iterator


MEMORY_REL = Path("项目通用资料/项目记忆")
LIFECYCLE_REL = MEMORY_REL / "任务生命周期"
TASKS_REL = LIFECYCLE_REL / "tasks"
ACTIVE_INDEX_REL = LIFECYCLE_REL / "active-index.json"
TERMINAL_INDEX_REL = LIFECYCLE_REL / "terminal-index.json"
TODO_STATIC_REL = LIFECYCLE_REL / "todo-static.md"
LEGACY_COMPAT_REL = LIFECYCLE_REL / "legacy-compat.json"
TASK_SCHEMA_REL = LIFECYCLE_REL / "schema/task-record-schema.json"
TODO_REL = MEMORY_REL / "待办.md"
RETURN_CACHE_REL = MEMORY_REL / "执行回传记录.md"
PROJECTION_PATHS = (ACTIVE_INDEX_REL, TERMINAL_INDEX_REL, TODO_REL, RETURN_CACHE_REL)

TASK_ID_PATTERN = re.compile(r"^[A-Z0-9][A-Z0-9-]{2,127}$")
SHA256_PATTERN = re.compile(r"^[0-9a-f]{64}$")
COMMIT_PATTERN = re.compile(r"^[0-9a-f]{40}$")
TERMINAL_STATE = "已闭环"
TASK_FIELDS = {
    "schema_version", "record_origin", "task_id", "task_name_zh", "execution_window",
    "canonical_baseline", "active_worktree", "lifecycle_state", "state_revision",
    "result_commit", "merged", "main_merge_commit", "outcome_status", "closure",
    "successor_task_ids", "replacement_task_ids", "responsibility_transfers", "returns",
    "transition_history",
}
RETURN_FIELDS = {"append_order", "sequence", "type", "recorded_at", "path", "sha256"}
TRANSITION_FIELDS = {"revision", "from_state", "to_state", "return_sequence"}
OUTCOME_FIELDS = {"state", "evidence_source", "evidence_reference"}
TRANSFER_FIELDS = {
    "from_window", "to_window", "original_worktree", "original_branch", "original_head",
    "candidate_state", "evidence_reference", "acceptance_coverage_and_gaps",
    "transfer_reason", "delivery_confirmed", "original_window_stopped",
}
RETURN_TYPES = {
    "dispatch", "implementation_return", "supplement", "planning_review", "submit_approval",
    "submit_complete", "merge_approval", "merge_complete", "closeout", "user_acceptance",
    "stop", "recovery", "correction",
}
OUTCOME_KEYS = ("implemented", "independently_verified", "semantic_reviewed", "accepted")

ALLOWED_TRANSITIONS: dict[str | None, set[str]] = {
    None: {"待回传"},
    "待回传": {"待复审", "阻塞待判断", "触发停止门禁"},
    "待复审": {"待回传（补证）", "待提交", "阻塞待判断", "触发停止门禁"},
    "待回传（补证）": {"待复审", "阻塞待判断", "触发停止门禁"},
    "待提交": {"已提交待合入", "阻塞待判断", "触发停止门禁"},
    "已提交待合入": {"合入后核验", "阻塞待判断", "触发停止门禁"},
    "合入后核验": {"已闭环", "阻塞待判断", "触发停止门禁"},
    "阻塞待判断": {"待回传", "待复审", "触发停止门禁"},
    "触发停止门禁": {"待回传", "阻塞待判断"},
    "已闭环": set(),
}


class RecordError(RuntimeError):
    """Fail-closed task-record error."""


def _now() -> str:
    return datetime.now(timezone.utc).astimezone().isoformat(timespec="seconds")


def _json_bytes(value: dict[str, Any]) -> bytes:
    return (json.dumps(value, ensure_ascii=False, indent=2) + "\n").encode("utf-8")


def _sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _read_json(path: Path) -> dict[str, Any]:
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as error:
        raise RecordError(f"invalid JSON: {path}: {error}") from error
    if not isinstance(value, dict):
        raise RecordError(f"JSON root must be an object: {path}")
    return value


def _write_bytes(path: Path, data: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + ".tmp")
    temporary.write_bytes(data)
    temporary.replace(path)


def _task_dir(repo: Path, task_id: str) -> Path:
    return repo / TASKS_REL / task_id


def _task_path(repo: Path, task_id: str) -> Path:
    return _task_dir(repo, task_id) / "task.json"


def _default_outcome() -> dict[str, dict[str, str]]:
    return {
        key: {"state": "not_established", "evidence_source": "none", "evidence_reference": ""}
        for key in OUTCOME_KEYS
    }


def _parse_timestamp(value: object, label: str) -> None:
    if not isinstance(value, str):
        raise RecordError(f"{label} must be a timestamp string")
    try:
        parsed = datetime.fromisoformat(value)
    except ValueError as error:
        raise RecordError(f"invalid timestamp: {label}") from error
    if parsed.tzinfo is None or parsed.utcoffset() is None:
        raise RecordError(f"timestamp lacks timezone: {label}")


def _git_output(repo: Path, *args: str) -> str | None:
    result = subprocess.run(
        ["git", *args], cwd=repo, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True
    )
    return result.stdout.strip() if result.returncode == 0 else None


def _git_common_dir(repo: Path) -> Path | None:
    value = _git_output(repo, "rev-parse", "--git-common-dir")
    if value is None:
        return None
    path = Path(value)
    return path if path.is_absolute() else (repo / path).resolve()


@contextmanager
def _write_lock(repo: Path, *, test_mode: bool) -> Iterator[None]:
    common = _git_common_dir(repo)
    if common is None:
        if not test_mode:
            raise RecordError("task mutation requires a Git worktree")
        common = repo
    common.mkdir(parents=True, exist_ok=True)
    lock_path = common / "codex-task-record.lock"
    with lock_path.open("a+b") as handle:
        fcntl.flock(handle.fileno(), fcntl.LOCK_EX)
        try:
            yield
        finally:
            fcntl.flock(handle.fileno(), fcntl.LOCK_UN)


def _assert_main(repo: Path, expected_main: str, fallback_baseline: str, *, test_mode: bool) -> None:
    if not COMMIT_PATTERN.fullmatch(expected_main):
        raise RecordError("invalid expected main baseline")
    actual = _git_output(repo, "rev-parse", "refs/heads/main")
    active_head = _git_output(repo, "rev-parse", "HEAD")
    if actual is None:
        if not test_mode or expected_main != fallback_baseline:
            raise RecordError("main baseline cannot be verified")
        return
    if actual != expected_main:
        raise RecordError(f"main baseline moved: expected {expected_main}, actual {actual}")
    if active_head != expected_main:
        raise RecordError(
            f"active worktree HEAD mismatch: expected {expected_main}, actual {active_head}"
        )


def _validate_outcomes(task: dict[str, Any]) -> None:
    outcome = task.get("outcome_status")
    if not isinstance(outcome, dict) or set(outcome) != set(OUTCOME_KEYS):
        raise RecordError("outcome_status must contain exactly the four-stage keys")
    allowed = {
        "implemented": {"implementation_return", "user_explicit"},
        "independently_verified": {"repository_tests", "independent_review"},
        "semantic_reviewed": {"planning_review"},
        "accepted": {"user_explicit"},
    }
    for key in OUTCOME_KEYS:
        item = outcome[key]
        if not isinstance(item, dict) or set(item) != OUTCOME_FIELDS:
            raise RecordError(f"invalid outcome entry: {key}")
        if item["state"] not in {"established", "not_established"}:
            raise RecordError(f"invalid outcome state: {key}")
        if item["state"] == "not_established":
            if item != {"state": "not_established", "evidence_source": "none", "evidence_reference": ""}:
                raise RecordError(f"not-established outcome carries evidence: {key}")
        elif item["evidence_source"] not in allowed[key] or not str(item["evidence_reference"]).strip():
            raise RecordError(f"invalid outcome evidence: {key}")
    accepted = outcome["accepted"]
    if accepted["state"] == "established":
        matches = [
            item for item in task["returns"]
            if item["path"] == accepted["evidence_reference"] and item["type"] == "user_acceptance"
        ]
        if len(matches) != 1:
            raise RecordError("accepted requires a real task-local user_acceptance return")


def _validate_git_prefix(repo: Path, task_path: Path, task: dict[str, Any]) -> None:
    relative = task_path.relative_to(repo).as_posix()
    old = subprocess.run(
        ["git", "show", f"HEAD:{relative}"], cwd=repo,
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
    )
    if old.returncode != 0:
        return
    try:
        committed = json.loads(old.stdout.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as error:
        raise RecordError("committed task record is invalid") from error
    for field in ("returns", "transition_history"):
        prior = committed.get(field, [])
        if task.get(field, [])[: len(prior)] != prior:
            raise RecordError(f"append-only committed {field} prefix changed")
    for item in committed.get("returns", []):
        result = subprocess.run(
            ["git", "show", f"HEAD:{item['path']}"], cwd=repo,
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
        )
        if result.returncode != 0 or _sha256(result.stdout) != item.get("sha256"):
            raise RecordError(f"committed return prefix changed: {item.get('path')}")


def _validate_task(repo: Path, task_path: Path, verify_committed_prefix: bool = True) -> dict[str, Any]:
    task = _read_json(task_path)
    if set(task) != TASK_FIELDS:
        raise RecordError(f"unknown or missing task fields: {sorted(set(task) ^ TASK_FIELDS)}")
    task_id = task.get("task_id")
    if task.get("schema_version") != 1 or task.get("record_origin") != "post_cutover_native":
        raise RecordError("invalid task schema/origin")
    if not isinstance(task_id, str) or not TASK_ID_PATTERN.fullmatch(task_id):
        raise RecordError(f"invalid task_id: {task_id}")
    if task_path.parent.name != task_id:
        raise RecordError("task_id/path mismatch")
    for field in ("task_name_zh", "execution_window", "active_worktree"):
        if not isinstance(task.get(field), str) or not task[field].strip():
            raise RecordError(f"missing task identity field: {field}")
    if not COMMIT_PATTERN.fullmatch(str(task.get("canonical_baseline", ""))):
        raise RecordError("invalid canonical_baseline")
    state = task.get("lifecycle_state")
    if state not in ALLOWED_TRANSITIONS:
        raise RecordError(f"unknown lifecycle state: {state}")
    revision = task.get("state_revision")
    returns = task.get("returns")
    history = task.get("transition_history")
    if not isinstance(revision, int) or revision < 1:
        raise RecordError("state_revision must be positive")
    if not isinstance(returns, list) or not isinstance(history, list):
        raise RecordError("returns and transition_history must be arrays")
    if len(history) != revision or len(returns) < revision:
        raise RecordError("state_revision does not match transition coverage")
    previous_task_order = 0
    for sequence, item in enumerate(returns, start=1):
        if not isinstance(item, dict) or set(item) != RETURN_FIELDS:
            raise RecordError(f"invalid return fields: {task_id}#{sequence}")
        if item.get("sequence") != sequence:
            raise RecordError("return sequence is not continuous")
        order = item.get("append_order")
        if not isinstance(order, int) or order <= previous_task_order:
            raise RecordError(f"append_order is not increasing within task: {task_id}#{sequence}")
        previous_task_order = order
        if item.get("type") not in RETURN_TYPES:
            raise RecordError(f"invalid return type: {task_id}#{sequence}")
        expected_path = str(TASKS_REL / task_id / "returns" / f"{sequence:06d}.md")
        if item.get("path") != expected_path:
            raise RecordError(f"return path mismatch: {task_id}#{sequence}")
        return_path = repo / expected_path
        if not return_path.is_file():
            raise RecordError(f"missing return: {expected_path}")
        if item.get("sha256") != _sha256(return_path.read_bytes()):
            raise RecordError(f"return hash mismatch: {expected_path}")
        _parse_timestamp(item.get("recorded_at"), f"return {task_id}#{sequence}")
    previous: str | None = None
    used: set[int] = set()
    for index, transition in enumerate(history, start=1):
        if not isinstance(transition, dict) or set(transition) != TRANSITION_FIELDS:
            raise RecordError(f"invalid transition fields: revision {index}")
        if transition.get("revision") != index or transition.get("from_state") != previous:
            raise RecordError(f"transition history prefix mismatch: revision {index}")
        target = transition.get("to_state")
        if target not in ALLOWED_TRANSITIONS.get(previous, set()):
            raise RecordError(f"illegal transition in history: {previous} -> {target}")
        return_sequence = transition.get("return_sequence")
        if not isinstance(return_sequence, int) or not 1 <= return_sequence <= len(returns):
            raise RecordError("transition lacks matching real return")
        if return_sequence in used:
            raise RecordError("multiple transitions reference one return")
        used.add(return_sequence)
        previous = target
    if previous != state:
        raise RecordError("lifecycle_state does not match transition history")
    result_commit = task.get("result_commit")
    merged = task.get("merged")
    main_merge_commit = task.get("main_merge_commit")
    if state in {"已提交待合入", "合入后核验", "已闭环"}:
        if not COMMIT_PATTERN.fullmatch(str(result_commit or "")):
            raise RecordError("submitted task requires result_commit")
    elif result_commit is not None:
        raise RecordError("pre-submit task cannot record result_commit")
    if state in {"合入后核验", "已闭环"}:
        if merged is not True or not COMMIT_PATTERN.fullmatch(str(main_merge_commit or "")):
            raise RecordError("post-merge task requires main_merge_commit")
        if result_commit != main_merge_commit:
            raise RecordError("fast-forward closeout requires result_commit == main_merge_commit")
    elif merged is not False or main_merge_commit is not None:
        raise RecordError("pre-merge task cannot record merge result")
    closure = task.get("closure")
    if not isinstance(closure, dict) or set(closure) != {"reason", "closed_on"}:
        raise RecordError("invalid closure object")
    if state == TERMINAL_STATE:
        if not str(closure["reason"] or "").strip() or not str(closure["closed_on"] or "").strip():
            raise RecordError("closed task requires reason and date")
        try:
            parsed = date.fromisoformat(str(closure["closed_on"]))
        except ValueError as error:
            raise RecordError("invalid closure date") from error
        if parsed.isoformat() != closure["closed_on"]:
            raise RecordError("closure date must use ISO format")
    elif closure != {"reason": None, "closed_on": None}:
        raise RecordError("non-terminal task cannot carry closure fields")
    for field in ("successor_task_ids", "replacement_task_ids", "responsibility_transfers"):
        if not isinstance(task.get(field), list):
            raise RecordError(f"{field} must be an array")
    for field in ("successor_task_ids", "replacement_task_ids"):
        values = task[field]
        if len(values) != len(set(values)) or any(
            not isinstance(value, str) or not TASK_ID_PATTERN.fullmatch(value) for value in values
        ):
            raise RecordError(f"invalid or duplicate {field}")
    for transfer in task["responsibility_transfers"]:
        if not isinstance(transfer, dict) or set(transfer) != TRANSFER_FIELDS:
            raise RecordError("invalid responsibility transfer")
        if not COMMIT_PATTERN.fullmatch(str(transfer["original_head"])):
            raise RecordError("responsibility transfer has invalid original_head")
        if transfer["delivery_confirmed"] is not True or transfer["original_window_stopped"] is not True:
            raise RecordError("responsibility transfer lacks delivery/stop confirmation")
    _validate_outcomes(task)
    if verify_committed_prefix:
        _validate_git_prefix(repo, task_path, task)
    return task


def _validate_schema_contract(repo: Path) -> None:
    schema = _read_json(repo / TASK_SCHEMA_REL)
    if (
        schema.get("additionalProperties") is not False
        or set(schema.get("required", [])) != TASK_FIELDS
        or set(schema.get("properties", {})) != TASK_FIELDS
    ):
        raise RecordError("schema top-level contract mismatch")
    definitions = schema.get("$defs", {})
    expected = {
        "return": RETURN_FIELDS,
        "transition": TRANSITION_FIELDS,
        "outcome": OUTCOME_FIELDS,
        "responsibility_transfer": TRANSFER_FIELDS,
    }
    for name, fields in expected.items():
        item = definitions.get(name, {})
        if (
            item.get("additionalProperties") is not False
            or set(item.get("required", [])) != fields
            or set(item.get("properties", {})) != fields
        ):
            raise RecordError(f"schema nested contract mismatch: {name}")
    return_types = set(definitions["return"]["properties"]["type"].get("enum", []))
    if return_types != RETURN_TYPES:
        raise RecordError("schema return type enum mismatch")


def _collect_tasks(repo: Path, *, verify_committed_prefix: bool = True) -> list[dict[str, Any]]:
    task_root = repo / TASKS_REL
    if not task_root.is_dir():
        raise RecordError("tasks directory missing")
    tasks: list[dict[str, Any]] = []
    for entry in sorted(task_root.iterdir(), key=lambda value: value.name):
        if not entry.is_dir() or entry.is_symlink():
            raise RecordError(f"orphan entry in tasks root: {entry}")
        task_path = entry / "task.json"
        if not task_path.is_file():
            raise RecordError(f"orphan task directory lacks task.json: {entry}")
        task = _validate_task(repo, task_path, verify_committed_prefix)
        returns_dir = entry / "returns"
        if not returns_dir.is_dir():
            raise RecordError(f"returns directory missing: {entry.name}")
        actual = {
            path.name for path in returns_dir.iterdir()
            if path.is_file() and not path.is_symlink()
        }
        expected = {Path(item["path"]).name for item in task["returns"]}
        if actual != expected:
            raise RecordError(f"orphan or missing return files: {entry.name}: {sorted(actual ^ expected)}")
        tasks.append(task)
    return tasks


def _validate_global_orders(tasks: list[dict[str, Any]]) -> int:
    orders = [item["append_order"] for task in tasks for item in task["returns"]]
    if not orders:
        return 0
    expected = list(range(1, len(orders) + 1))
    if sorted(orders) != expected:
        raise RecordError(f"global append_order must be unique and contiguous: {sorted(orders)}")
    return len(orders)


def _active_ids(tasks: list[dict[str, Any]]) -> set[str]:
    return {task["task_id"] for task in tasks if task["lifecycle_state"] != TERMINAL_STATE}


def _assert_single_writer(
    tasks: list[dict[str, Any]], task_id: str | None, *, allow_multiple: bool
) -> None:
    if allow_multiple:
        return
    active = _active_ids(tasks)
    allowed = set() if task_id is None else {task_id}
    if active - allowed or (task_id is None and active):
        raise RecordError(f"another active writing task exists: {sorted(active)}")
    if task_id is not None and active != {task_id}:
        raise RecordError(f"active writing task precondition failed: {sorted(active)}")


def _terminal_row(task: dict[str, Any]) -> dict[str, Any]:
    return {
        "task_id": task["task_id"],
        "task_name_zh": task["task_name_zh"],
        "lifecycle_state": task["lifecycle_state"],
        "closure": task["closure"],
        "result_commit": task["result_commit"],
        "merged": task["merged"],
        "main_merge_commit": task["main_merge_commit"],
        "outcome_status": task["outcome_status"],
        "execution_window": task["execution_window"],
        "archive_path": str(TASKS_REL / task["task_id"]),
        "successor_task_ids": task["successor_task_ids"],
        "replacement_task_ids": task["replacement_task_ids"],
        "responsibility_transfers": task["responsibility_transfers"],
    }


def _render_views(repo: Path, tasks: list[dict[str, Any]]) -> dict[Path, bytes]:
    active = [task for task in tasks if task["lifecycle_state"] != TERMINAL_STATE]
    terminal = [task for task in tasks if task["lifecycle_state"] == TERMINAL_STATE]
    active_rows = [
        {
            "task_id": task["task_id"],
            "task_name_zh": task["task_name_zh"],
            "execution_window": task["execution_window"],
            "lifecycle_state": task["lifecycle_state"],
            "state_revision": task["state_revision"],
            "latest_return": task["returns"][-1]["path"],
            "latest_append_order": task["returns"][-1]["append_order"],
        }
        for task in active
    ]
    active_bytes = _json_bytes({"schema_version": 1, "generated": True, "tasks": active_rows})
    terminal_bytes = _json_bytes(
        {"schema_version": 1, "generated": True, "tasks": [_terminal_row(task) for task in terminal]}
    )
    static = (repo / TODO_STATIC_REL).read_text(encoding="utf-8").rstrip()
    todo = [
        "# 待办\n\n",
        "> GENERATED（生成投影）：活动派单来自 task.json（任务状态文件），不得手写。\n\n",
        "## 活动派单（临时）\n\n",
    ]
    if not active_rows:
        todo.append("当前无活动派单。\n")
    else:
        todo.append("| task_id（任务编号） | 接收窗口 | 生命周期状态 | 完整回传 |\n")
        todo.append("|---|---|---|---|\n")
        for row in active_rows:
            todo.append(
                f"| `{row['task_id']}` | {row['execution_window']} | {row['lifecycle_state']} | "
                f"`{row['latest_return']}` |\n"
            )
    todo.extend(["\n", static, "\n"])
    all_returns = sorted(
        ((item["append_order"], task, item) for task in tasks for item in task["returns"]),
        key=lambda row: row[0],
    )[-10:]
    cache = [
        "# 执行回传记录\n\n",
        "> GENERATED（生成缓存）：只按 append_order（追加顺序）展示最近十条；不得手写。\n",
        "> recorded_at（记录时间）仅供阅读，即使时钟回拨也不改变事实顺序。\n\n",
    ]
    if not all_returns:
        cache.append("当前无原生任务回传。\n")
    for order, task, item in all_returns:
        path = repo / item["path"]
        cache.extend(
            [
                f"## {task['task_id']} / {Path(item['path']).name}\n\n",
                f"- 追加顺序：{order}\n",
                f"- 任务内序号：{item['sequence']}\n",
                f"- 保存时间：{item['recorded_at']}\n",
                f"- 权威路径：`{item['path']}`\n",
                f"- SHA-256（文件哈希）：`{item['sha256']}`\n\n",
                path.read_text(encoding="utf-8").rstrip(),
                "\n\n",
            ]
        )
    return {
        ACTIVE_INDEX_REL: active_bytes,
        TERMINAL_INDEX_REL: terminal_bytes,
        TODO_REL: "".join(todo).encode("utf-8"),
        RETURN_CACHE_REL: "".join(cache).rstrip().encode("utf-8") + b"\n",
    }


def build_views(repo: Path) -> dict[str, int]:
    repo = repo.resolve()
    _validate_schema_contract(repo)
    tasks = _collect_tasks(repo)
    _validate_global_orders(tasks)
    for path, data in _render_views(repo, tasks).items():
        _write_bytes(repo / path, data)
    return {"active_count": len(_active_ids(tasks)), "terminal_count": len(tasks) - len(_active_ids(tasks))}


def validate_repository(repo: Path, *, verify_projections: bool = True) -> dict[str, int | str]:
    repo = repo.resolve()
    _validate_schema_contract(repo)
    tasks = _collect_tasks(repo)
    order_max = _validate_global_orders(tasks)
    compat = _read_json(repo / LEGACY_COMPAT_REL)
    if compat.get("authority") != "frozen_compat_only" or compat.get("legacy_tasks_imported") != 0:
        raise RecordError("legacy compatibility boundary invalid")
    terminal_ids = {task["task_id"] for task in tasks if task["lifecycle_state"] == TERMINAL_STATE}
    if any(str(source.get("task_id", "")) in terminal_ids for source in compat.get("sources", [])):
        raise RecordError("legacy source entered native terminal index")
    if verify_projections:
        for path, expected in _render_views(repo, tasks).items():
            actual_path = repo / path
            if not actual_path.is_file() or actual_path.read_bytes() != expected:
                raise RecordError(f"projection mismatch: {path}")
    return {
        "status": "PASS",
        "task_count": len(tasks),
        "active_count": len(_active_ids(tasks)),
        "terminal_count": len(tasks) - len(_active_ids(tasks)),
        "append_order_max": order_max,
    }


def _snapshot(repo: Path, paths: list[Path]) -> dict[Path, bytes | None]:
    return {path: (repo / path).read_bytes() if (repo / path).is_file() else None for path in paths}


def _restore(repo: Path, saved: dict[Path, bytes | None]) -> None:
    for path, data in saved.items():
        target = repo / path
        if data is None:
            if target.exists():
                target.unlink()
        else:
            _write_bytes(target, data)


def initialize_task(
    repo: Path,
    *,
    task_id: str,
    task_name_zh: str,
    execution_window: str,
    canonical_baseline: str,
    active_worktree: str,
    initial_return: str,
    expected_main: str,
    return_type: str = "dispatch",
    _clock: Callable[[], str] = _now,
    _test_mode: bool = False,
    _test_allow_multiple_active: bool = False,
) -> dict[str, Any]:
    repo = repo.resolve()
    if not TASK_ID_PATTERN.fullmatch(task_id) or return_type not in RETURN_TYPES:
        raise RecordError("invalid task identity or return type")
    if not COMMIT_PATTERN.fullmatch(canonical_baseline):
        raise RecordError("invalid canonical_baseline")
    if canonical_baseline != expected_main:
        raise RecordError("task initialization requires canonical_baseline == expected_main")
    with _write_lock(repo, test_mode=_test_mode):
        _assert_main(repo, expected_main, canonical_baseline, test_mode=_test_mode)
        _validate_schema_contract(repo)
        tasks = _collect_tasks(repo)
        _validate_global_orders(tasks)
        _assert_single_writer(tasks, None, allow_multiple=_test_allow_multiple_active)
        task_path = _task_path(repo, task_id)
        if task_path.exists():
            raise RecordError(f"task already exists: {task_id}")
        append_order = sum(len(task["returns"]) for task in tasks) + 1
        return_rel = TASKS_REL / task_id / "returns/000001.md"
        return_bytes = initial_return.encode("utf-8")
        timestamp = _clock()
        _parse_timestamp(timestamp, "new return")
        task = {
            "schema_version": 1,
            "record_origin": "post_cutover_native",
            "task_id": task_id,
            "task_name_zh": task_name_zh,
            "execution_window": execution_window,
            "canonical_baseline": canonical_baseline,
            "active_worktree": active_worktree,
            "lifecycle_state": "待回传",
            "state_revision": 1,
            "result_commit": None,
            "merged": False,
            "main_merge_commit": None,
            "outcome_status": _default_outcome(),
            "closure": {"reason": None, "closed_on": None},
            "successor_task_ids": [],
            "replacement_task_ids": [],
            "responsibility_transfers": [],
            "returns": [{
                "append_order": append_order,
                "sequence": 1,
                "type": return_type,
                "recorded_at": timestamp,
                "path": return_rel.as_posix(),
                "sha256": _sha256(return_bytes),
            }],
            "transition_history": [{
                "revision": 1, "from_state": None, "to_state": "待回传", "return_sequence": 1
            }],
        }
        affected = [task_path.relative_to(repo), return_rel, *PROJECTION_PATHS]
        saved = _snapshot(repo, affected)
        try:
            _write_bytes(repo / return_rel, return_bytes)
            _write_bytes(task_path, _json_bytes(task))
            build_views(repo)
            validate_repository(repo)
        except Exception:
            _restore(repo, saved)
            if saved[task_path.relative_to(repo)] is None and task_path.parent.exists():
                shutil.rmtree(task_path.parent)
            raise
        return task


def _mutate_existing(
    repo: Path,
    task_id: str,
    return_text: str,
    expected_main: str,
    return_type: str,
    mutate: Callable[[dict[str, Any], int], None],
    *,
    clock: Callable[[], str],
    test_mode: bool,
    allow_multiple: bool,
) -> dict[str, Any]:
    repo = repo.resolve()
    with _write_lock(repo, test_mode=test_mode):
        task_path = _task_path(repo, task_id)
        task = _validate_task(repo, task_path)
        _assert_main(repo, expected_main, task["canonical_baseline"], test_mode=test_mode)
        tasks = _collect_tasks(repo)
        order_max = _validate_global_orders(tasks)
        _assert_single_writer(tasks, task_id, allow_multiple=allow_multiple)
        if task["lifecycle_state"] == TERMINAL_STATE:
            raise RecordError("closed task cannot receive new native returns")
        if return_type not in RETURN_TYPES:
            raise RecordError(f"invalid return type: {return_type}")
        sequence = len(task["returns"]) + 1
        append_order = order_max + 1
        return_rel = TASKS_REL / task_id / "returns" / f"{sequence:06d}.md"
        return_bytes = return_text.encode("utf-8")
        timestamp = clock()
        _parse_timestamp(timestamp, "new return")
        task["returns"].append({
            "append_order": append_order,
            "sequence": sequence,
            "type": return_type,
            "recorded_at": timestamp,
            "path": return_rel.as_posix(),
            "sha256": _sha256(return_bytes),
        })
        mutate(task, sequence)
        affected = [task_path.relative_to(repo), return_rel, *PROJECTION_PATHS]
        saved = _snapshot(repo, affected)
        try:
            _write_bytes(repo / return_rel, return_bytes)
            _write_bytes(task_path, _json_bytes(task))
            build_views(repo)
            validate_repository(repo)
        except Exception:
            _restore(repo, saved)
            raise
        return task


def append_return(
    repo: Path,
    task_id: str,
    return_text: str,
    *,
    expected_main: str,
    return_type: str = "supplement",
    _clock: Callable[[], str] = _now,
    _test_mode: bool = False,
    _test_allow_multiple_active: bool = False,
) -> dict[str, Any]:
    return _mutate_existing(
        repo, task_id, return_text, expected_main, return_type,
        lambda task, sequence: None,
        clock=_clock, test_mode=_test_mode, allow_multiple=_test_allow_multiple_active,
    )


def transition_task(
    repo: Path,
    task_id: str,
    to_state: str,
    return_text: str,
    *,
    expected_main: str,
    return_type: str = "implementation_return",
    result_commit: str | None = None,
    main_merge_commit: str | None = None,
    closure_reason: str | None = None,
    closed_on: str | None = None,
    outcome_updates: dict[str, dict[str, str]] | None = None,
    responsibility_transfer: dict[str, Any] | None = None,
    successor_task_ids: list[str] | None = None,
    replacement_task_ids: list[str] | None = None,
    _clock: Callable[[], str] = _now,
    _test_mode: bool = False,
    _test_allow_multiple_active: bool = False,
) -> dict[str, Any]:
    def mutate(task: dict[str, Any], sequence: int) -> None:
        from_state = task["lifecycle_state"]
        if to_state not in ALLOWED_TRANSITIONS.get(from_state, set()):
            raise RecordError(f"illegal transition: {from_state} -> {to_state}")
        if to_state == "已提交待合入":
            if not COMMIT_PATTERN.fullmatch(str(result_commit or "")):
                raise RecordError("transition to 已提交待合入 requires result_commit")
            task["result_commit"] = result_commit
        if to_state == "合入后核验":
            if not COMMIT_PATTERN.fullmatch(str(main_merge_commit or "")):
                raise RecordError("transition to 合入后核验 requires main_merge_commit")
            task["merged"] = True
            task["main_merge_commit"] = main_merge_commit
        if to_state == TERMINAL_STATE:
            if not closure_reason or not closed_on:
                raise RecordError("transition to 已闭环 requires closure reason/date")
            task["closure"] = {"reason": closure_reason, "closed_on": closed_on}
        if outcome_updates:
            for key, value in outcome_updates.items():
                if key not in OUTCOME_KEYS:
                    raise RecordError(f"unknown outcome update: {key}")
                task["outcome_status"][key] = value
        if responsibility_transfer is not None:
            task["responsibility_transfers"].append(responsibility_transfer)
        for field, values in (
            ("successor_task_ids", successor_task_ids),
            ("replacement_task_ids", replacement_task_ids),
        ):
            if values:
                task[field].extend(value for value in values if value not in task[field])
        revision = task["state_revision"] + 1
        task["transition_history"].append({
            "revision": revision,
            "from_state": from_state,
            "to_state": to_state,
            "return_sequence": sequence,
        })
        task["state_revision"] = revision
        task["lifecycle_state"] = to_state

    return _mutate_existing(
        repo, task_id, return_text, expected_main, return_type, mutate,
        clock=_clock, test_mode=_test_mode, allow_multiple=_test_allow_multiple_active,
    )

