#!/usr/bin/env python3
"""Build immutable R60 Return/Exit harness control-flow totality recovery release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R60-RETURN-EXIT-HARNESS-CONTROL-FLOW-TOTALITY-RECOVERY-01"
PARENT = "CH01-R59-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-RECOVERY-01"
CUTOVER_PARENT = "f414f6636a27e03394f90b722b52cb421c477b76"
TASK_ID = "CH01-RETURN-EXIT-HARNESS-CONTROL-FLOW-TOTALITY-RECOVERY-CONTRACT-01"
REVIEW_ROOT = "docs/reviews/ch01_return_exit_harness_control_flow_totality_recovery_contract_01"
REVIEW_REL = f"{REVIEW_ROOT}/design_review.md"
USER_APPROVAL_REL = f"{REVIEW_ROOT}/user_approval.md"
ARCH_REVIEW_REL = f"{REVIEW_ROOT}/read_only_validation_architecture_review.md"
STOP_TASK_REL = "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-ISOLATED-DIAGNOSTIC-01/task.json"
QUAL_RESULT_REL = "docs/validation/ch01_return_exit_pre_pause_quiescence_isolated_diagnostic_01/runs/37adfc972e08e7549c8c71723128aa81ea2bfda3e03dac2c8c70cb000352cff7/qualification_result.json"
QUAL_LOG_REL = "docs/validation/ch01_return_exit_pre_pause_quiescence_isolated_diagnostic_01/runs/37adfc972e08e7549c8c71723128aa81ea2bfda3e03dac2c8c70cb000352cff7/stdout_stderr.log"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_harness_control_flow_totality_recovery_release.py",
    "tools/canonical_docs/test_return_exit_harness_control_flow_totality_recovery_release.py",
    "tools/canonical_docs/test_return_exit_pre_pause_quiescence_recovery_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0017.md",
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
        raise RuntimeError("R60 contract change scope escaped allowlist: " + ", ".join(unexpected))


def control_flow_totality_recovery_contract() -> dict:
    return {
        "scope": {
            "batch": "return_exit_harness_control_flow_totality_recovery_contract_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False,
        },
        "r59_stop_fact": {
            "task_id": "CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-ISOLATED-DIAGNOSTIC-01",
            "acceptance_target_id": "return_exit_pre_pause_quiescence_oracle_isolated_diagnostic",
            "authorization_revision": 1,
            "failure_stage": "harness_qualification",
            "failure_classification": "harness_defect",
            "failure_code": "typed_gdscript_while_true_requires_explicit_terminal_return",
            "engine_version": "Godot 4.6.1",
            "source_function": "_wait_for_pause_cancel_arrangement_quiescence(run: Node) -> Dictionary",
            "source_line": 261,
            "engine_error": "Not all code paths return a value.",
            "cold_import_count": 1,
            "cold_import_passed": True,
            "harness_qualification_count": 1,
            "harness_qualification_passed": False,
            "oracle_diagnostic_count": 0,
            "product_matrix_count": 0,
            "godot_project_process_count": 2,
            "automatic_retry_count": 0,
            "screenshot_count": 0,
            "outcomes_established": {"implemented": False, "independently_verified": False, "semantic_reviewed": False, "accepted": False},
            "establishes_product_failure": False,
            "r59_diagnostic_identity_rerun_allowed": False,
            "r59_unrun_product_identity_disposition": "superseded_by_r60_not_failed_not_consumed",
            "r59_unrun_product_identity_may_continue": False,
            "new_identity_resets_history": False,
            "cumulative_predecessor_history": [
                "original_acceptance_target_two_nonconvergences",
                "r56_successor_zero_run_stop",
                "r57_product_matrix_stop",
                "r58_isolated_diagnostic_stop",
                "r59_harness_qualification_stop",
            ],
        },
        "control_flow_totality_rule": {
            "typed_validation_function_requires_engine_provable_terminal_return": True,
            "infinite_loop_internal_returns_alone_sufficient": False,
            "offline_text_regression_substitutes_engine_parse_qualification": False,
            "required_function": "_wait_for_pause_cancel_arrangement_quiescence(run: Node) -> Dictionary",
            "required_runtime_loop": "while true",
            "break_allowed": False,
            "explicit_post_loop_fail_closed_return_required": True,
            "fallback_reason": "quiescence_control_flow_fallback",
            "fallback_result": {
                "ready": False,
                "snapshot": "entrance_snapshot",
                "stable_frame_count": "current_stable_frame_count",
                "elapsed_ms": "actual_elapsed_ms",
            },
            "fallback_is_analyzer_totality_only": True,
            "fallback_reached_at_runtime_classification": "harness_defect",
            "fallback_reached_at_runtime_must_stop_before_pause_or_later_stage": True,
            "fallback_is_normal_business_rejection": False,
            "legal_runtime_sequence_changed": False,
            "fixed_delay_allowed": False,
            "nineteen_snapshot_fields_preserved": True,
            "async_zero_conditions_changed": False,
            "product_timer_changes_allowed": False,
        },
        "implementation_task": {
            "task_id": "CH01-RETURN-EXIT-HARNESS-CONTROL-FLOW-TOTALITY-HARDENING-IMPLEMENTATION-01",
            "allowed_scope": ["return_exit_consumer", "r60_hash_protected_route", "spec_builders_and_runners", "offline_tests"],
            "product_files_changed": False,
            "godot_runs": 0,
            "r59_route_preserved_read_only": True,
            "formal_product_matrix_case_count_preserved": 20,
            "formal_product_matrix_screenshot_count_preserved": 8,
            "required_outcomes": ["implemented", "semantic_reviewed"],
            "old_identity_or_cross_stage_reuse_rejected": True,
        },
        "qualification_task": {
            "task_id": "CH01-RETURN-EXIT-HARNESS-CONTROL-FLOW-TOTALITY-QUALIFICATION-01",
            "acceptance_target_id": "return_exit_harness_control_flow_totality_qualification",
            "authorization_revision": 1,
            "stage_sequence": ["evidence_root", "cold_import", "harness_qualification"],
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "oracle_diagnostic_max": 0, "product_matrix_max": 0, "automatic_retries": 0, "godot_project_process_max": 2},
            "requires_engine_parse_error_count": 0,
            "requires_script_error_count": 0,
            "requires_terminal_marker_count": 1,
            "requires_authorization_and_tool_hash_match": True,
            "establishes_harness_control_flow_qualification_only": True,
            "establishes_oracle_or_product_conclusion": False,
            "stop_after_closeout_for_new_authorization": True,
        },
        "isolated_diagnostic_task": {
            "task_id": "CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-CONTROL-FLOW-ISOLATED-DIAGNOSTIC-01",
            "acceptance_target_id": "return_exit_pre_pause_quiescence_control_flow_isolated_diagnostic",
            "authorization_revision": 1,
            "stage_sequence": ["evidence_root", "cold_import", "harness_qualification", "oracle_diagnostic"],
            "fixed_case_id": "pause_return_cancel",
            "fixed_resolution": "1536x864",
            "fixed_screenshot": "pause-return-confirmation-1536x864.png",
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "oracle_diagnostic_max": 1, "product_matrix_max": 0, "automatic_retries": 0, "godot_project_process_max": 3},
            "cross_task_evidence_reuse_allowed": False,
            "requires_two_quiescent_process_frames": True,
            "requires_lifecycle_stability": True,
            "requires_full_player_profile_unchanged": True,
            "requires_nineteen_field_deep_exact_equality": True,
            "establishes_oracle_trust_only": True,
            "establishes_return_exit_product_conclusion": False,
            "stop_after_closeout_for_new_authorization": True,
        },
        "full_product_task": {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-PRE-PAUSE-QUIESCENCE-CONTROL-FLOW-PRODUCT-RECOVERY-01",
            "acceptance_target_id": "return_exit_first_version_pre_pause_quiescence_control_flow_product_recovery",
            "authorization_revision": 1,
            "stage_sequence": ["evidence_root", "cold_import", "harness_qualification", "product_validation"],
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "product_matrix_max": 1, "product_matrix_case_count": 20, "expected_screenshot_count": 8, "automatic_retries": 0, "godot_project_process_max": 22},
            "requires_closed_successful_isolated_diagnostic": True,
            "cross_task_evidence_reuse_allowed": False,
            "failure_stops_without_same_task_repair_or_rerun": True,
            "success_establishes": ["return_exit_independently_verified"],
            "does_not_prove": ["natural_five_wave_victory", "base_zero_defeat", "normal_speed_human_full_run", "shared_validation_core_overall_pass"],
        },
        "serial_and_conclusion_boundary": {
            "tasks_strictly_serial": True,
            "qualification_must_pass_and_close_before_diagnostic": True,
            "diagnostic_must_pass_and_close_before_product": True,
            "separate_execution_submission_merge_and_closeout_authorizations_required": True,
            "automatic_next_task_start": False,
            "old_failure_history_preserved": True,
            "return_exit_independently_verified": False,
            "existing_implemented_semantic_reviewed_accepted_preserved": True,
            "shared_validation_core_overall_pass_established": False,
            "d4a_stop_boundary_preserved": True,
        },
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    assert_contract_change_scope(repo)
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    make_revision(
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0016.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0017.md",
        17,
        "> PUBLISHED（已发布）：本修订继承R59全部验证与停止边界，冻结验证消费者控制流完备性规则、独立资格与后继恢复路线；旧修订保持不可变。",
        """
## R60 Return/Exit 验证消费者控制流完备性恢复合同

### R59停止事实与身份处置

- `CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-ISOLATED-DIAGNOSTIC-01`按唯一授权运行：cold import（冷导入）1次通过、Harness Qualification（验证器资格）1次失败、`oracle_diagnostic`（判定器诊断）0次、Product Validation（产品验证）矩阵0次，共2个Godot（游戏引擎）项目进程、自动重试0次、截图0张；四阶段成果均未建立。
- 固定Godot 4.6.1在`return_exit_case_consumer.gd:261`解析`_wait_for_pause_cancel_arrangement_quiescence(run: Node) -> Dictionary`时报告`Not all code paths return a value.`。失败分类为`harness_defect`（验证器缺陷），不证明Return/Exit（返回／退出）产品失败。
- R59诊断身份不得修补或重跑。R59未运行的产品身份处置为“被R60路线取代，未失败、未消耗”，但不得继续使用。原目标两次未收敛、R56零运行停止、R57产品矩阵停止、R58隔离诊断停止与R59资格停止全部保留；新任务、工作树、`run_id`（运行编号）或验收目标不得清零历史。

### 控制流完备性规则

- 带返回类型的验证函数不得只依赖`while true`内部的条件返回；必须存在Godot分析器可证明的显式最终返回路径。离线文本回归、结构搜索或Python（编程语言）测试不能替代真实引擎解析资格。
- 后继实现必须保留现有`while true`、逐处理帧采样、2秒上限和全部失败返回，并在循环后增加显式失败关闭返回；机器原因固定为`quiescence_control_flow_fallback`，结果固定为`ready=false`、入口快照、当前稳定帧数和实际耗时。
- 该末尾返回只满足分析器的控制流证明，不改变合法运行时序。禁止新增`break`、固定等待、删除或忽略完整19字段、改变三个异步计数连续两帧为0的条件、修改产品计时器或新增产品接口。
- 如果理论上不可达的`quiescence_control_flow_fallback`在运行时实际出现，必须立即分类为`harness_defect`（验证器缺陷），在点击暂停或进入任何后续阶段前停止；不得把它解释为普通业务拒绝或继续编排。

### 五任务严格串行恢复

- 离线实现任务固定为`CH01-RETURN-EXIT-HARNESS-CONTROL-FLOW-TOTALITY-HARDENING-IMPLEMENTATION-01`。只允许修改验证消费者、R60受散列保护路线、规格构造／编排和离线测试；R59路线保持字节只读，产品文件变化0、Godot运行0次。只建立验证器修复的`implemented`（已实现）与策划复审后的`semantic_reviewed`（已语义复审）。
- 独立资格任务固定为`CH01-RETURN-EXIT-HARNESS-CONTROL-FLOW-TOTALITY-QUALIFICATION-01`、`acceptance_target_id=return_exit_harness_control_flow_totality_qualification`、`authorization_revision=1`。唯一链为规范证据根→cold import最多1次→Harness Qualification最多1次；诊断与产品矩阵均为0、自动重试0、Godot项目进程上限2个。必须证明真实消费者与最低装载器在Godot 4.6.1下完成解析，`Parse Error`（解析错误）与`SCRIPT ERROR`（脚本错误）均为0、终点标记恰好一次、授权身份和工具散列一致。通过只建立验证器控制流资格，不建立判定器或产品结论。
- 独立隔离诊断任务固定为`CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-CONTROL-FLOW-ISOLATED-DIAGNOSTIC-01`、`acceptance_target_id=return_exit_pre_pause_quiescence_control_flow_isolated_diagnostic`、`authorization_revision=1`。它不得复用资格任务证据，必须重新执行证据根→冷导入最多1次→资格最多1次→固定`pause_return_cancel`诊断最多1次；自动重试0、Godot项目进程上限3个、1536×864原图1张。通过只建立暂停取消判定器可信，不建立Return/Exit产品独立验证。
- 完整产品任务固定为`CH01-RETURN-EXIT-FIRST-VERSION-PRE-PAUSE-QUIESCENCE-CONTROL-FLOW-PRODUCT-RECOVERY-01`、`acceptance_target_id=return_exit_first_version_pre_pause_quiescence_control_flow_product_recovery`、`authorization_revision=1`。它不得复用前两个任务证据，必须重新执行1／1／1／0唯一链、原20案例与8张双分辨率原图，Godot项目进程上限22个。成功只新增Return/Exit的`independently_verified`（独立验证）。
- 第一项资格失败立即终止后续路线；只有资格通过并闭环后才可另行授权隔离诊断，只有隔离诊断通过并闭环后才可另行授权完整产品验证。每项任务分别取得执行、结果提交、仅快进合入和机械收口授权，不得自动启动下一项。

### 发布与结论边界

- R60只新增本模块r17，其余33个模块逐项继承R59；Godot产品文件变化、验证器可执行行为变化和Godot运行次数均为0。
- 成果归属严格分层：R59隔离诊断任务四阶段均未建立；此前离线实现任务的`implemented`（已实现）与`semantic_reviewed`（语义复审）保持有效；Return/Exit产品既有`implemented`、`semantic_reviewed`和`accepted`（用户接受）保持有效，仅`independently_verified`仍未建立。
- 本发布不证明自然五波胜利、主城归零失败、正常速度真人完整关卡、共享验证执行核心整体PASS（通过）或D4A产品成果。
""",
    )

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    revision_path = "domains/eng/ENG-RUN-VALIDATION-001/r0017.md"
    replacements = {"ENG-RUN-VALIDATION-001": replacement(parent_modules["ENG-RUN-VALIDATION-001"], 17, revision_path, repo)}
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
                "scope": "Return/Exit验证消费者控制流完备性、独立资格、隔离诊断与完整产品恢复",
                "exclusions": "旧身份重跑、break或固定等待、字段降级、产品修改、Godot运行或后继自动启动",
                "status": "published",
                "change_type": "semantic",
            }
            break
    else:
        raise RuntimeError("ENG-RUN-VALIDATION-001 missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = control_flow_totality_recovery_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "return_exit_harness_control_flow_totality_recovery": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-harness-control-flow-totality-recovery-evidence.json"
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_return_exit_harness_control_flow_totality_recovery_contract",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        "user_approval_path": USER_APPROVAL_REL,
        "user_approval_sha256": digest(repo / USER_APPROVAL_REL),
        "architecture_review_path": ARCH_REVIEW_REL,
        "architecture_review_sha256": digest(repo / ARCH_REVIEW_REL),
        "r59_stop_task_path": STOP_TASK_REL,
        "r59_stop_task_sha256": digest(repo / STOP_TASK_REL),
        "r59_qualification_result_path": QUAL_RESULT_REL,
        "r59_qualification_result_sha256": digest(repo / QUAL_RESULT_REL),
        "r59_qualification_log_path": QUAL_LOG_REL,
        "r59_qualification_log_sha256": digest(repo / QUAL_LOG_REL),
        **contract,
    }
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["return_exit_harness_control_flow_totality_recovery_evidence"] = evidence_name
    fixed_inputs = {
        key: {"path": f"项目通用资料/正式文档/releases/{RELEASE}-assets/{name}", "sha256": digest(assets / name)}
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
    published = sorted(path for path in releases.glob("CH01-R*.json") if json.loads(path.read_text(encoding="utf-8")).get("status") == "published")
    write_json(releases / "release-index.json", {
        "schema_version": 1,
        "releases": [{"release_id": json.loads(path.read_text(encoding="utf-8"))["release_id"], "path": f"项目通用资料/正式文档/releases/{path.name}", "sha256": digest(path)} for path in published],
    })
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")
    assert_contract_change_scope(repo)


if __name__ == "__main__":
    main()

