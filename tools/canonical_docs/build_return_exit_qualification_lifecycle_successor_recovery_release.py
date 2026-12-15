#!/usr/bin/env python3
"""Build immutable R65 Return/Exit qualification lifecycle-successor release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R65-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-RECOVERY-01"
PARENT = "CH01-R64-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-RECOVERY-01"
CUTOVER_PARENT = "143863748d13edf06864a8a4b758c06b89f38aa9"
TASK_ID = "CH01-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-RECOVERY-CONTRACT-01"
REVIEW_ROOT = "docs/reviews/ch01_return_exit_qualification_lifecycle_successor_recovery_contract_01"
OLD_QUALIFICATION_TASK = "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-QUALIFICATION-01/task.json"
ROUTE_COMPLETION_TASK = "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-QUALIFICATION-AUTHORIZATION-ROUTE-COMPLETION-IMPLEMENTATION-01/task.json"
R64_ROUTE = "validation/ch01_return_exit_explicit_token_consumer_recovery/qualification_tool_list_compatibility_route.json"
R63_ROUTE = "validation/ch01_return_exit_explicit_token_consumer_recovery/blocking_modal_priority_recovery_route.json"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_qualification_lifecycle_successor_recovery_release.py",
    "tools/canonical_docs/test_return_exit_qualification_lifecycle_successor_recovery_release.py",
    "tools/canonical_docs/test_return_exit_qualification_tool_list_compatibility_recovery_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0022.md",
    f"项目通用资料/正式文档/releases/{RELEASE}.json",
    "项目通用资料/正式文档/releases/CURRENT",
    "项目通用资料/正式文档/releases/release-index.json",
    "项目通用资料/项目记忆/当前状态.md",
    "项目通用资料/项目记忆/策划中枢交接包.md",
    "项目通用资料/项目记忆/待办.md",
    "项目通用资料/项目记忆/执行回传记录.md",
    "项目通用资料/项目记忆/任务生命周期/active-index.json",
}
ALLOWED_CHANGED_PREFIXES = (
    REVIEW_ROOT + "/",
    f"项目通用资料/正式文档/releases/{RELEASE}-assets/",
    f"项目通用资料/项目记忆/任务生命周期/tasks/{TASK_ID}/",
)


def contract_path_allowed(relative: str) -> bool:
    return relative in ALLOWED_CHANGED_EXACT or any(
        relative.startswith(prefix) for prefix in ALLOWED_CHANGED_PREFIXES
    )


def assert_contract_change_scope(repo: Path) -> None:
    tracked = subprocess.run(
        ["git", "diff", "--name-only", "-z", CUTOVER_PARENT, "--"],
        cwd=repo,
        check=True,
        stdout=subprocess.PIPE,
    ).stdout.split(b"\0")
    untracked = subprocess.run(
        ["git", "ls-files", "--others", "--exclude-standard", "-z"],
        cwd=repo,
        check=True,
        stdout=subprocess.PIPE,
    ).stdout.split(b"\0")
    changed = sorted({item.decode("utf-8") for item in tracked + untracked if item})
    unexpected = [relative for relative in changed if not contract_path_allowed(relative)]
    if unexpected:
        raise RuntimeError("R65 contract change scope escaped allowlist: " + ", ".join(unexpected))


def lifecycle_successor_contract() -> dict:
    return {
        "scope": {
            "batch": "return_exit_qualification_lifecycle_successor_contract_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "route_manifests_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False,
        },
        "closed_identity_fact": {
            "task_id": "CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-QUALIFICATION-01",
            "acceptance_target_id": "return_exit_qualification_tool_list_compatibility_runtime_qualification",
            "authorization_revision": 1,
            "lifecycle_state": "已闭环",
            "failure_code": "qualification_authorization_route_missing",
            "responsibility": "contract_gap",
            "cold_import_count": 0,
            "harness_qualification_count": 0,
            "focused_matrix_count": 0,
            "product_matrix_count": 0,
            "godot_project_process_count": 0,
            "automatic_retry_count": 0,
            "outcomes_established": [],
            "task_reopen_allowed": False,
            "task_recreate_allowed": False,
            "authorization_revision_one_rerun_allowed": False,
            "history_preserved": True,
        },
        "route_v1_fact": {
            "route_id": "return_exit_qualification_tool_list_compatibility_runtime_qualification_v1",
            "authorized_task_is_terminal": True,
            "route_usable_by_new_formal_task": False,
            "route_preserved_byte_read_only": True,
            "r63_route_preserved_byte_read_only": True,
            "minimum_loader_preserved": True,
            "consumers_preserved": True,
            "seven_case_assertions_preserved": True,
            "twenty_case_assertions_preserved": True,
            "product_files_preserved": True,
        },
        "qualification_successor": {
            "task_id": "CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-QUALIFICATION-RECOVERY-02",
            "acceptance_target_id": "return_exit_qualification_tool_list_compatibility_runtime_qualification",
            "authorization_revision": 2,
            "predecessor_task_id": "CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-QUALIFICATION-01",
            "predecessor_zero_run_stop_inherited": True,
            "stage_sequence": ["evidence_root", "cold_import", "harness_qualification"],
            "budget": {
                "cold_import_max": 1,
                "harness_qualification_max": 1,
                "focused_matrix_max": 0,
                "product_matrix_max": 0,
                "automatic_retries": 0,
                "godot_project_process_max": 2,
            },
            "fresh_user_authorization_required": True,
            "establishes_blocking_modal_product_result": False,
        },
        "route_v2_implementation": {
            "task_id": "CH01-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-AUTHORIZATION-ROUTE-IMPLEMENTATION-01",
            "qualification_successor_identity_required": True,
            "focused_validation_identity_required": True,
            "route_v1_hash_binding_required": True,
            "r63_route_hash_binding_required": True,
            "shared_tool_list_resolver_required": True,
            "old_identity_rejected": True,
            "wrong_revision_rejected": True,
            "wrong_stage_rejected": True,
            "product_files_changed": False,
            "godot_runs": 0,
            "required_outcomes": ["implemented", "semantic_reviewed"],
        },
        "focused_validation_successor": {
            "task_id": "CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-QUALIFICATION-COMPATIBILITY-INDEPENDENT-VALIDATION-01",
            "acceptance_target_id": "return_exit_blocking_modal_priority_qualification_schema_recovered_dual_viewport",
            "authorization_revision": 1,
            "stage_sequence": ["evidence_root", "cold_import", "harness_qualification", "blocking_modal_validation"],
            "budget": {
                "cold_import_max": 1,
                "harness_qualification_max": 1,
                "focused_matrix_max": 1,
                "product_matrix_max": 0,
                "automatic_retries": 0,
                "godot_project_process_max": 9,
            },
            "case_count": 7,
            "screenshot_count": 6,
            "qualification_successor_must_close_pass_first": True,
            "fresh_user_authorization_required": True,
            "establishes_full_return_exit_product_result": False,
        },
        "serial_boundary": {
            "task_order": [
                TASK_ID,
                "CH01-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-AUTHORIZATION-ROUTE-IMPLEMENTATION-01",
                "CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-QUALIFICATION-RECOVERY-02",
                "CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-QUALIFICATION-COMPATIBILITY-INDEPENDENT-VALIDATION-01",
            ],
            "tasks_strictly_serial": True,
            "separate_execution_submission_merge_and_closeout_authorizations_required": True,
            "failure_stops_without_same_task_repair_or_rerun": True,
            "new_identity_does_not_reset_history": True,
            "automatic_successor_start": False,
            "full_twenty_case_matrix_in_this_route": False,
            "return_exit_independently_verified": False,
            "shared_validation_core_overall_pass_established": False,
            "d4a_stop_boundary_preserved": True,
        },
    }


def _revise_module(doc_root: Path) -> None:
    make_revision(
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0021.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0022.md",
        22,
        "> PUBLISHED（已发布）：本修订继承R64全部验证与停止边界，冻结资格终态任务不可重开、授权修订2后继身份及资格／七案例双身份路线v2；旧修订保持不可变。",
        """
## R65 Return/Exit 资格生命周期后继恢复合同

### 终态身份与历史继承

- 原资格任务`CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-QUALIFICATION-01`已以`qualification_authorization_route_missing`在cold import（冷导入）、Harness Qualification（验证器资格）和Godot（游戏引擎）均为0次时停止并闭环；四阶段成果全部未建立。
- `已闭环`任务不得重开、重复创建、换`run_id`（运行编号）或复用`authorization_revision=1`（授权修订号1）。R64资格路线v1只绑定该终态身份，不能作为新正式任务的授权来源；该路线与R63路线均保持字节只读。
- 新任务编号、工作树或授权修订不得清零旧停止事实；新资格后继继续使用同一`acceptance_target_id=return_exit_qualification_tool_list_compatibility_runtime_qualification`。

### 资格后继与路线v2

- 新资格任务固定为`CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-QUALIFICATION-RECOVERY-02`、同一验收目标、`authorization_revision=2`。唯一链为规范证据根→cold import最多1次→资格最多1次；专项与Product Validation（产品验证）0次、自动重试0次、Godot项目进程上限2个。
- 离线路线实现任务固定为`CH01-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-AUTHORIZATION-ROUTE-IMPLEMENTATION-01`。路线v2必须绑定R64资格路线v1与R63路线散列，并同时授权资格后继身份及下述七案例专项身份；旧身份、错误修订、错误阶段、重复占用和散列漂移全部失败关闭。
- 路线实现只修改受散列保护的新路线、确定性规格派生和离线测试；产品、最低装载器、消费者、七案例、20案例及旧路线字节不变，Godot运行0次。

### 七案例专项身份

- 专项任务保持R64已冻结身份：`CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-QUALIFICATION-COMPATIBILITY-INDEPENDENT-VALIDATION-01`、`acceptance_target_id=return_exit_blocking_modal_priority_qualification_schema_recovered_dual_viewport`、`authorization_revision=1`。
- 只有资格后继通过并闭环且用户另行授权后，专项才可在自身身份下执行1／1／1／0链；保持7案例、6张双分辨率原图、自动重试0次和Godot项目进程上限9个。

### 发布与结论边界

- R65只新增本模块r22，其余33个模块逐项继承R64；产品文件变化0、验证器可执行行为变化0、路线清单变化0、Godot运行0次。
- 四项任务严格串行并分别取得执行、结果提交、严格仅快进合入和机械收口授权；失败后不得同任务修补重跑，后继不得自动启动。
- 本路线不运行完整20案例矩阵。Return/Exit产品`independently_verified`（独立验证）仍未建立；共享验证执行核心整体PASS（通过）与D4A（三选一玩家入口）成果仍未建立。
""",
    )


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    assert_contract_change_scope(repo)
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    _revise_module(doc_root)

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    replacement_module = replacement(
        parent_modules["ENG-RUN-VALIDATION-001"], 22,
        "domains/eng/ENG-RUN-VALIDATION-001/r0022.md", repo,
    )
    modules = [
        replacement_module if item["module_id"] == "ENG-RUN-VALIDATION-001" else dict(item)
        for item in parent_manifest["modules"]
    ]

    assets = releases / f"{RELEASE}-assets"
    if assets.exists():
        shutil.rmtree(assets)
    shutil.copytree(releases / f"{PARENT}-assets", assets)
    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    for index, item in enumerate(catalog["modules"]):
        if item["module_id"] == "ENG-RUN-VALIDATION-001":
            catalog["modules"][index] = {
                **item,
                **replacement_module,
                "scope": "资格终态身份不可重开、授权修订2后继与资格／七案例双身份路线v2",
                "exclusions": "产品规则、旧任务重开、历史清零、完整20案例或自动后继",
                "status": "published",
                "change_type": "semantic",
            }
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = lifecycle_successor_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "return_exit_qualification_lifecycle_successor_recovery": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-qualification-lifecycle-successor-recovery-evidence.json"
    source_paths = {
        "review": f"{REVIEW_ROOT}/design_review.md",
        "user_approval": f"{REVIEW_ROOT}/user_approval.md",
        "architecture_review": f"{REVIEW_ROOT}/read_only_validation_architecture_review.md",
        "old_qualification_task": OLD_QUALIFICATION_TASK,
        "route_completion_task": ROUTE_COMPLETION_TASK,
        "r64_route": R64_ROUTE,
        "r63_route": R63_ROUTE,
    }
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_return_exit_qualification_lifecycle_successor_recovery_contract",
        **contract,
    }
    for label, relative in source_paths.items():
        evidence[f"{label}_path"] = relative
        evidence[f"{label}_sha256"] = digest(repo / relative)
    write_json(assets / evidence_name, evidence)

    fixed_names = {
        key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()
    }
    fixed_names["return_exit_qualification_lifecycle_successor_recovery_evidence"] = evidence_name
    fixed_inputs = {
        key: {
            "path": f"项目通用资料/正式文档/releases/{RELEASE}-assets/{name}",
            "sha256": digest(assets / name),
        }
        for key, name in fixed_names.items()
    }
    status_bytes = subprocess.run(
        ["git", "show", f"{CUTOVER_PARENT}:项目通用资料/项目记忆/当前状态.md"],
        cwd=repo,
        check=True,
        stdout=subprocess.PIPE,
    ).stdout
    manifest = {
        "schema_version": 3,
        "release_id": RELEASE,
        "status": "published",
        "authority": "canonical_markdown_modules",
        "cutover_parent_commit": CUTOVER_PARENT,
        "atomic_cutover_commit": "verified_by_git_parent_and_execution_return_not_self_referenced",
        "parent_release_id": PARENT,
        "modules": modules,
        "fixed_inputs": fixed_inputs,
        "historical_status_snapshot": {
            "historical_snapshot_only": True,
            "path": "项目通用资料/项目记忆/当前状态.md",
            "sha256_at_cutover_parent": hashlib.sha256(status_bytes).hexdigest(),
            "note": "仅记录构建时父基线；实时状态必须读取稳定路径。",
        },
    }
    manifest_path = releases / f"{RELEASE}.json"
    write_json(manifest_path, manifest)
    published = sorted(
        path for path in releases.glob("CH01-R*.json")
        if json.loads(path.read_text(encoding="utf-8")).get("status") == "published"
    )
    write_json(releases / "release-index.json", {
        "schema_version": 1,
        "releases": [
            {
                "release_id": json.loads(path.read_text(encoding="utf-8"))["release_id"],
                "path": f"项目通用资料/正式文档/releases/{path.name}",
                "sha256": digest(path),
            }
            for path in published
        ],
    })
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")
    assert_contract_change_scope(repo)


if __name__ == "__main__":
    main()

