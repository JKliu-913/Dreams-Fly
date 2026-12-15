#!/usr/bin/env python3
"""Build immutable R57 Return/Exit authorized qualification/capture recovery contract release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R57-RETURN-EXIT-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01"
PARENT = "CH01-R56-RETURN-EXIT-QUALIFIED-PRODUCT-RECOVERY-01"
CUTOVER_PARENT = "7e68ae22609315bcb33f58e675d37489ddfda380"
TASK_ID = "CH01-RETURN-EXIT-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-CONTRACT-01"
REVIEW_REL = "docs/reviews/ch01_return_exit_authorized_qualification_capture_recovery_contract_01/design_review.md"
USER_APPROVAL_REL = "docs/reviews/ch01_return_exit_authorized_qualification_capture_recovery_contract_01/user_approval.md"
STOP_REPORT_REL = "docs/validation/ch01_return_exit_first_version_qualified_product_recovery_01/preflight_stop_report.md"
STOP_TASK_REL = "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-QUALIFIED-PRODUCT-RECOVERY-01/task.json"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_authorized_qualification_capture_recovery_release.py",
    "tools/canonical_docs/test_return_exit_authorized_qualification_capture_recovery_release.py",
    "tools/canonical_docs/test_return_exit_qualified_product_recovery_release.py",
    "tools/canonical_docs/test_return_exit_harness_rehabilitation_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0014.md",
    f"项目通用资料/正式文档/releases/{RELEASE}.json",
    "项目通用资料/正式文档/releases/CURRENT",
    "项目通用资料/正式文档/releases/release-index.json",
    "项目通用资料/项目记忆/当前状态.md",
    "项目通用资料/项目记忆/待办.md",
    "项目通用资料/项目记忆/执行回传记录.md",
    "项目通用资料/项目记忆/任务生命周期/active-index.json",
}
ALLOWED_CHANGED_PREFIXES = (
    "docs/reviews/ch01_return_exit_authorized_qualification_capture_recovery_contract_01/",
    f"项目通用资料/正式文档/releases/{RELEASE}-assets/",
    "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-CONTRACT-01/",
)


def contract_path_allowed(relative: str) -> bool:
    return relative in ALLOWED_CHANGED_EXACT or any(relative.startswith(prefix) for prefix in ALLOWED_CHANGED_PREFIXES)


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
        raise RuntimeError("R57 contract change scope escaped allowlist: " + ", ".join(unexpected))


def authorized_qualification_capture_recovery_contract() -> dict:
    return {
        "scope": {
            "batch": "return_exit_authorized_qualification_capture_recovery_contract_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False,
            "contract_change_scope_guard_passed": True,
        },
        "preserved_history": {
            "old_acceptance_target_id": "return_exit_first_version_explicit_token_consumer_recovery",
            "non_convergence_count": 2,
            "authorization_revision_3_allowed": False,
            "direct_old_matrix_rerun_allowed": False,
            "r56_successor_task_id": "CH01-RETURN-EXIT-FIRST-VERSION-QUALIFIED-PRODUCT-RECOVERY-01",
            "r56_successor_acceptance_target_id": "return_exit_first_version_qualified_harness_product_recovery",
            "r56_successor_authorization_revision": 1,
            "r56_stop_stage": "offline_preflight",
            "r56_stop_classification": "contract_gap",
            "r56_stop_reason": "required_lobby_exit_confirmation_capture_missing_before_confirm_click",
            "r56_counts": {
                "cold_import": 0,
                "harness_qualification": 0,
                "product_matrix": 0,
                "godot_project_processes": 0,
                "screenshots": 0,
                "automatic_retries": 0,
            },
            "r56_outcomes_established": {
                "implemented": False,
                "independently_verified": False,
                "semantic_reviewed": False,
                "accepted": False,
            },
            "r56_stop_is_product_failure": False,
            "r56_stop_consumes_new_route_budget": False,
            "new_identity_resets_history": False,
            "old_evidence_rewritten_or_deleted": False,
            "r56_route_manifest_preserved_as_history": True,
        },
        "qualification_authorization_contract": {
            "stage": "harness_qualification",
            "authorization_fields": ["task_id", "acceptance_target_id", "authorization_revision", "stage"],
            "canonical_evidence_root_required": True,
            "full_spec_validated_before_reservation": True,
            "invalid_spec_identity_or_path_creates_stage_record": False,
            "reserved_stage_always_writes_one_terminal_state": True,
            "reserved_terminal_outcomes": ["success", "failure", "timeout", "exception"],
            "run_id_role": "label_only",
            "run_id_can_grant_second_execution": False,
            "legacy_unauthorized_specs": "historical_read_only_or_isolated_unit_fixture_only",
        },
        "qualification_result_contract": {
            "required_fields": ["authorization", "authorization_key", "canonical_baseline", "candidate_head", "cold_import_spec_sha256", "cold_import_result_sha256", "engine_identity", "environment_result_sha256", "execution_tool_hashes", "godot_project_process_count", "stage_terminal_state", "failure_classification", "terminal_marker"],
            "environment_result_hash_required": True,
            "complete_execution_tool_hashes": [
                "return_exit_case_consumer.gd",
                "return_exit_minimum_loader.gd",
                "authorized_route_manifest.json",
                "case_manifest.json",
                "run_product_matrix.py",
                "output_layout.py",
                "capture_cold_import.py",
                "qualify_harness.py",
                "spec_builder.py",
                "lint_harness_signal_observers.py",
                "engine_identity.py",
                "godot_engine_identity_lock.json",
            ],
            "source_or_tool_hash_drift_rejected": True,
        },
        "capture_contract": {
            "case_id": "lobby_exit_confirm",
            "screenshot": "lobby-exit-confirmation-960x540.png",
            "viewport_size": [960, 540],
            "confirmation_dialog_visible_before_capture": True,
            "capture_succeeds_before_confirm_click": True,
            "capture_failure_dimension_mismatch_or_empty_image_blocks_confirm": True,
            "confirm_uses_real_mouse_after_capture": True,
            "exactly_one_exit_request_independently_asserted": True,
            "existing_twenty_case_business_assertions_preserved": True,
            "pause_screenshot_human_review_checks_no_visible_battle_exit": True,
        },
        "successor_tasks": {
            "implementation_task_id": "CH01-RETURN-EXIT-HARNESS-CAPTURE-AUTHORIZED-QUALIFICATION-IMPLEMENTATION-01",
            "implementation_scope": [
                "capture_before_confirm",
                "authorized_harness_qualification",
                "deterministic_chain_spec_builder",
                "r57_hash_protected_route_manifest",
                "offline_failure_closed_tests"
            ],
            "implementation_product_files_changed": False,
            "implementation_godot_runs": 0,
            "qualification_task": {
                "task_id": "CH01-RETURN-EXIT-AUTHORIZED-QUALIFICATION-REHABILITATION-01",
                "acceptance_target_id": "return_exit_authorized_qualification_capture_harness_rehabilitation",
                "authorization_revision": 1,
                "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "product_matrix_max": 0, "automatic_retries": 0, "godot_project_process_max": 2},
                "establishes": ["independently_verified", "semantic_reviewed"],
                "establishes_return_exit_product_conclusion": False,
                "stop_for_user_decision_after_closeout": True,
            },
            "product_validation_task": {
                "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01",
                "acceptance_target_id": "return_exit_first_version_authorized_qualification_capture_product_recovery",
                "authorization_revision": 1,
                "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "product_matrix_max": 1, "product_matrix_case_count": 20, "expected_screenshot_count": 8, "automatic_retries": 0, "godot_project_process_max": 22},
            },
            "old_non_convergence_history_preserved": True,
            "tasks_strictly_serial": True,
            "separate_lifecycle_authorizations_required": True,
            "automatic_next_task_start": False,
        },
        "preserved_conclusions": {
            "return_exit_independently_verified": False,
            "existing_implemented_semantic_reviewed_accepted_preserved": True,
            "shared_validation_core_overall_pass_established": False,
            "natural_five_wave_victory_verified": False,
            "base_zero_defeat_verified": False,
            "normal_speed_human_full_run_verified": False,
            "d4a_stop_boundary_preserved": True,
        },
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    assert_contract_change_scope(repo)
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    make_revision(
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0013.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0014.md",
        14,
        "> PUBLISHED（已发布）：本修订继承R56全部验证与停止边界，冻结用户批准的Return/Exit授权资格、截图时序与四任务隔离恢复路线；旧修订保持不可变。",
        """
## R57 Return/Exit 授权资格与截图恢复合同

### R56停止事实与累计历史

- 原`acceptance_target_id=return_exit_first_version_explicit_token_consumer_recovery`累计两次未收敛；`authorization_revision=3`和原矩阵直接重跑继续禁止。
- R56后继目标`return_exit_first_version_qualified_harness_product_recovery`的任务已在`offline_preflight`（离线预检）识别`lobby_exit_confirm`（大厅退出确认）要求960×540原图、但冻结消费者没有确认前截图调用，因而以`contract_gap`（合同缺口）零运行停止并闭环。
- 该轮实际计数固定为cold import（冷导入）0次、Harness Qualification（验证器资格）0次、Product Validation（产品验证）0次、Godot（游戏引擎）项目进程0个、自动重试0次、截图0张；`implemented / independently_verified / semantic_reviewed / accepted`（已实现／已独立验证／已语义复审／已接受）全部未建立。
- 该停止不构成Return/Exit产品失败，也不消耗R57新路线的1／1／1／0预算；它只作为累计恢复历史和新路线前置约束。
- R56路线清单与停止证据只作历史保留。新任务编号、验收目标、工作树、授权修订号或`run_id`（运行编号）不得解释为清零上述累计历史。

### Harness Qualification授权与排他占用

- 正式`harness_qualification`（验证器资格阶段）必须以`task_id + acceptance_target_id + authorization_revision + stage`四字段授权身份和规范证据根排他占用；`run_id`只作标签，不能授予第二次执行机会。
- 完整资格pre-spec（预规格）必须在占用前完成规范化，并验证路线、身份、阶段、证据根、路径包含、符号链接、环境结果和全部散列。错误或缺失规格、身份与路径必须在Godot启动前失败关闭，且不得创建阶段记录。
- 阶段一旦占用，成功、失败、超时或异常都必须写入同一授权键下唯一终态。旧无授权规格只允许历史只读核验或隔离单元夹具，不得启动新的正式资格运行。
- 资格结果必须携带`authorization`（授权身份）、`authorization_key`（授权键）、正式基线与候选HEAD（当前提交）、cold import规格／结果散列、引擎身份、环境结果哈希、Godot项目进程计数、失败分类、阶段终态、唯一terminal marker（终点标记）和完整执行工具散列；后续产品规格必须拒绝任一不一致。

### 完整执行工具与截图时序

- 产品与资格规格必须绑定消费者、最低装载器、受散列保护路线、案例清单、矩阵与布局工具，以及`capture_cold_import.py`（冷导入采集器）、`qualify_harness.py`（验证器资格入口）、`spec_builder.py`（规格构造器）、`lint_harness_signal_observers.py`（信号观察器检查器）、引擎身份工具和身份锁；任一源码或工具散列漂移都失败关闭。
- `lobby_exit_confirm`案例必须先打开并断言确认框可见；提供截图路径时调用既有`_capture_viewport()`（视口截图函数），只有`lobby-exit-confirmation-960x540.png`成功生成、尺寸精确且非空后，才可通过真实鼠标输入点击确认；截图失败必须阻止点击并失败关闭。
- 现有20案例业务断言、档案不变规则保持不变，并须独立断言退出请求恰好一次。暂停确认原图还须人工复核战斗界面没有玩家可见Exit（退出程序）入口；节点名检查不能替代该语义复核。

### 四任务串行与后继身份

- 离线实现任务固定为`CH01-RETURN-EXIT-HARNESS-CAPTURE-AUTHORIZED-QUALIFICATION-IMPLEMENTATION-01`，只允许修改验证消费者、资格／矩阵编排、规格构造、R57路线及离线测试；产品文件变化0、Godot运行0次。
- 独立资格任务固定为`CH01-RETURN-EXIT-AUTHORIZED-QUALIFICATION-REHABILITATION-01`、`acceptance_target_id=return_exit_authorized_qualification_capture_harness_rehabilitation`、`authorization_revision=1`，预算为cold import最多1次、资格最多1次、产品矩阵0次、自动重试0次、Godot项目进程上限2个。通过只建立该资格任务的`independently_verified`与`semantic_reviewed`，不建立Return/Exit（返回／退出）产品结论；闭环后必须停止等待用户决定。
- 完整产品验证任务固定为`CH01-RETURN-EXIT-FIRST-VERSION-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01`、`acceptance_target_id=return_exit_first_version_authorized_qualification_capture_product_recovery`、`authorization_revision=1`，在本任务身份下重新执行cold import最多1次、资格最多1次、20案例产品矩阵最多1次、8张原图、自动重试0次和Godot项目进程上限22个。
- 四任务严格串行，每项分别取得结果提交、仅快进合入和机械收口授权；不得自动启动下一任务。产品验证成功只新增Return/Exit的`independently_verified`，不证明自然五波胜利、主城归零失败、正常速度真人完整关卡或共享验证执行核心整体PASS（通过）。D4A停止边界保持不变。
- R57只新增本模块r14，其余33个模块逐项继承R56；Godot产品文件变化、验证工具可执行行为变化和Godot运行次数均为0。
""",
    )

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    revision_path = "domains/eng/ENG-RUN-VALIDATION-001/r0014.md"
    replacements = {
        "ENG-RUN-VALIDATION-001": replacement(parent_modules["ENG-RUN-VALIDATION-001"], 14, revision_path, repo)
    }
    modules = [replacements.get(item["module_id"], dict(item)) for item in parent_manifest["modules"]]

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
                **replacements["ENG-RUN-VALIDATION-001"],
                "scope": "Return/Exit授权资格、截图时序与四任务隔离恢复",
                "exclusions": "历史清零、旧路线重跑、产品修改、Godot运行或后继任务自动启动",
                "status": "published",
                "change_type": "semantic",
            }
            break
    else:
        raise RuntimeError("ENG-RUN-VALIDATION-001 missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = authorized_qualification_capture_recovery_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "return_exit_authorized_qualification_capture_recovery": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-authorized-qualification-capture-recovery-evidence.json"
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_return_exit_authorized_qualification_capture_recovery_contract",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        "user_approval_path": USER_APPROVAL_REL,
        "user_approval_sha256": digest(repo / USER_APPROVAL_REL),
        "r56_stop_report_path": STOP_REPORT_REL,
        "r56_stop_report_sha256": digest(repo / STOP_REPORT_REL),
        "r56_stop_task_path": STOP_TASK_REL,
        "r56_stop_task_sha256": digest(repo / STOP_TASK_REL),
        **contract,
    }
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["return_exit_authorized_qualification_capture_recovery_evidence"] = evidence_name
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
    write_json(
        releases / "release-index.json",
        {
            "schema_version": 1,
            "releases": [
                {
                    "release_id": json.loads(path.read_text(encoding="utf-8"))["release_id"],
                    "path": f"项目通用资料/正式文档/releases/{path.name}",
                    "sha256": digest(path),
                }
                for path in published
            ],
        },
    )
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")
    assert_contract_change_scope(repo)


if __name__ == "__main__":
    main()

