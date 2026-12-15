#!/usr/bin/env python3
"""Build immutable R61 Return/Exit 960x540 hit-path diagnostic recovery release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R61-RETURN-EXIT-960-HIT-PATH-DIAGNOSTIC-RECOVERY-01"
PARENT = "CH01-R60-RETURN-EXIT-HARNESS-CONTROL-FLOW-TOTALITY-RECOVERY-01"
CUTOVER_PARENT = "9a94f388122b2678f4f82cc3c8cea4da4b6b8f99"
TASK_ID = "CH01-RETURN-EXIT-960-HIT-PATH-DIAGNOSTIC-RECOVERY-CONTRACT-01"
REVIEW_ROOT = "docs/reviews/ch01_return_exit_960_hit_path_diagnostic_recovery_contract_01"
REVIEW_REL = f"{REVIEW_ROOT}/design_review.md"
USER_APPROVAL_REL = f"{REVIEW_ROOT}/user_approval.md"
ARCH_REVIEW_REL = f"{REVIEW_ROOT}/read_only_validation_architecture_review.md"
THREE_WAY_REVIEW_REL = "docs/reviews/ch01_return_exit_first_version_pre_pause_quiescence_control_flow_product_recovery_01/three_way_review.md"
STOP_TASK_REL = "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-PRE-PAUSE-QUIESCENCE-CONTROL-FLOW-PRODUCT-RECOVERY-01/task.json"
EVIDENCE_ROOT = "docs/validation/ch01_return_exit_first_version_pre_pause_quiescence_control_flow_product_recovery_01"
STOP_EVIDENCE_REL = f"{EVIDENCE_ROOT}/evidence_manifest.json"
RUN_ROOT = f"{EVIDENCE_ROOT}/runs/94136cd458dceb5590436e063fa6b317d0aaf858fd8e5ac9401d253ccb7fa6d7"
MATRIX_RECEIPT_REL = f"{RUN_ROOT}/matrix_receipt.json"
FAILED_RESULT_REL = f"{RUN_ROOT}/pause_return_cancel_960/result.json"
FAILED_LOG_REL = f"{RUN_ROOT}/pause_return_cancel_960/stdout_stderr.log"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_960_hit_path_diagnostic_recovery_release.py",
    "tools/canonical_docs/test_return_exit_960_hit_path_diagnostic_recovery_release.py",
    "tools/canonical_docs/test_return_exit_harness_control_flow_totality_recovery_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0018.md",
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
    tracked = subprocess.run(["git", "diff", "--name-only", "-z", CUTOVER_PARENT, "--"], cwd=repo, check=True, stdout=subprocess.PIPE).stdout.split(b"\0")
    untracked = subprocess.run(["git", "ls-files", "--others", "--exclude-standard", "-z"], cwd=repo, check=True, stdout=subprocess.PIPE).stdout.split(b"\0")
    changed = sorted({item.decode("utf-8") for item in tracked + untracked if item})
    unexpected = [relative for relative in changed if not contract_path_allowed(relative)]
    if unexpected:
        raise RuntimeError("R61 contract change scope escaped allowlist: " + ", ".join(unexpected))


def hit_path_diagnostic_recovery_contract() -> dict:
    return {
        "scope": {
            "batch": "return_exit_960_hit_path_diagnostic_recovery_contract_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False,
        },
        "r60_product_stop_fact": {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-PRE-PAUSE-QUIESCENCE-CONTROL-FLOW-PRODUCT-RECOVERY-01",
            "acceptance_target_id": "return_exit_first_version_pre_pause_quiescence_control_flow_product_recovery",
            "authorization_revision": 1,
            "cold_import_count": 1,
            "cold_import_passed": True,
            "harness_qualification_count": 1,
            "harness_qualification_passed": True,
            "product_matrix_count": 1,
            "product_matrix_passed": False,
            "automatic_retry_count": 0,
            "godot_project_process_count": 14,
            "passed_case_count": 11,
            "failed_case_ordinal": 12,
            "failed_case_id": "pause_return_cancel_960",
            "unrun_case_count": 8,
            "screenshot_count": 1,
            "terminal_classification": "product_validation_case_failure",
            "failure_domain": "unresolved_high_impact_uncertainty",
            "responsibility_classification": "unclassified",
            "product_or_harness_modified_during_run": False,
            "outcomes_established": {"implemented": False, "independently_verified": False, "semantic_reviewed": False, "accepted": False},
            "old_identity_rerun_allowed": False,
            "new_identity_resets_history": False,
        },
        "diagnostic_principles": {
            "purpose": "classify_960_hit_path_responsibility_without_changing_interaction",
            "single_fixed_case_only": True,
            "full_matrix_rerun_allowed": False,
            "real_mouse_motion_press_release_preserved": True,
            "click_count": 1,
            "click_coordinate_changes_allowed": False,
            "backup_click_allowed": False,
            "direct_signal_emit_allowed": False,
            "forced_confirmation_visibility_allowed": False,
            "new_product_test_api_allowed": False,
            "business_assertion_reduction_allowed": False,
            "diagnostic_may_establish_product_pass": False,
        },
        "required_observations": {
            "authorization_and_hashes": ["task_id", "acceptance_target_id", "authorization_revision", "stage", "case_id", "product_hash", "harness_hash", "route_hash", "execution_tool_hashes", "terminal_marker", "actual_process_count"],
            "root_viewport": ["actual_size", "visible_rect", "content_scale_size", "content_scale_mode", "content_scale_aspect", "canvas_transform"],
            "target_button": ["global_rect", "visible", "enabled", "mouse_filter", "ancestor_clip_chain", "effective_operable_rect"],
            "input": ["source_viewport_size", "computed_click_point", "motion_position", "press_position", "release_position"],
            "hit_stack": ["all_mouse_accepting_controls_at_point", "canvas_layer", "z_index", "tree_order", "mouse_filter", "visible", "clipping_ancestor", "topmost_receiver"],
            "target_signals": ["gui_input_event_count", "button_down_count", "button_up_count", "pressed_count"],
            "confirmation": ["visibility_changed_sequence", "visible_before_click", "visible_after_press", "visible_after_release", "visible_after_settle"],
            "screenshots": ["before_click_960x540", "after_click_960x540"],
            "structured_timeline_required": True,
            "stable_node_identity_required": True,
            "actual_receiver_must_be_proven_by_passive_event_trace": True,
            "static_geometry_may_not_infer_receiver": True,
            "observer_may_accept_or_mutate_input": False,
            "both_screenshots_saved_unconditionally": True,
            "screenshot_exact_dimensions_and_sha256_required": True,
        },
        "responsibility_classification": {
            "harness_defect_viewport_or_coordinate": "actual_viewport_not_960x540_or_computed_point_outside_target_effective_rect",
            "product_defect_target_clipped": "target_clipped_or_outside_operable_viewport",
            "product_defect_low_resolution_input_occlusion": "higher_input_layer_receives_point_and_target_pressed_count_zero",
            "harness_defect_delivery": "no_occluder_and_valid_target_geometry_but_injected_event_does_not_reach_target",
            "harness_defect_synthetic_sequence": "target_receives_low_level_mouse_events_but_frozen_sequence_does_not_emit_pressed",
            "product_defect_callback_or_state": "target_pressed_count_exactly_one_but_confirmation_never_visible",
            "unresolved_non_reproduction": "confirmation_appears_or_original_failure_not_reproduced",
            "ambiguous_or_missing_observation": "unresolved",
            "classification_must_be_mechanical": True,
            "inference_only_classification_allowed": False,
            "classification_priority": ["viewport_and_coordinate", "target_operability", "actual_event_receiver", "target_button_signals", "product_effect"],
            "missing_or_ambiguous_evidence_fails_closed": True,
        },
        "implementation_task": {
            "task_id": "CH01-RETURN-EXIT-960-HIT-PATH-OBSERVABILITY-HARDENING-IMPLEMENTATION-01",
            "allowed_scope": ["return_exit_consumer_observability", "r61_hash_protected_route", "diagnostic_spec_and_runner", "offline_tests"],
            "product_files_changed": False,
            "godot_runs": 0,
            "r60_route_preserved_read_only": True,
            "observation_only": True,
            "required_outcomes": ["implemented", "semantic_reviewed"],
        },
        "isolated_diagnostic_task": {
            "task_id": "CH01-RETURN-EXIT-960-HIT-PATH-ISOLATED-DIAGNOSTIC-01",
            "acceptance_target_id": "return_exit_pause_return_cancel_960_hit_path_isolated_diagnostic",
            "authorization_revision": 1,
            "stage_sequence": ["evidence_root", "cold_import", "harness_qualification", "hit_path_diagnostic"],
            "fixed_case_id": "pause_return_cancel_960",
            "fixed_resolution": "960x540",
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "hit_path_diagnostic_max": 1, "product_matrix_max": 0, "automatic_retries": 0, "godot_project_process_max": 3},
            "cross_task_evidence_reuse_allowed": False,
            "establishes_responsibility_evidence_only": True,
            "establishes_return_exit_product_independently_verified": False,
            "failure_or_non_reproduction_stops_without_same_task_repair_or_rerun": True,
        },
        "serial_and_conclusion_boundary": {
            "tasks_strictly_serial": True,
            "implementation_must_close_before_diagnostic": True,
            "separate_execution_submission_merge_and_closeout_authorizations_required": True,
            "diagnostic_closeout_requires_user_route_choice": True,
            "allowed_user_routes_after_diagnostic": ["product_fix", "harness_fix", "remain_unclassified"],
            "automatic_full_matrix_start": False,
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
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0017.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0018.md",
        18,
        "> PUBLISHED（已发布）：本修订继承R60全部验证与停止边界，冻结960×540单案例命中链观测、机械责任分类与后继停止路线；旧修订保持不可变。",
        """
## R61 Return/Exit 960×540命中链诊断恢复合同

### R60停止事实与未分类边界

- `CH01-RETURN-EXIT-FIRST-VERSION-PRE-PAUSE-QUIESCENCE-CONTROL-FLOW-PRODUCT-RECOVERY-01`已按唯一1／1／1／0链运行：cold import（冷导入）1次通过、Harness Qualification（验证器资格）1次通过、Product Validation（产品验证）矩阵1次在第12个`pause_return_cancel_960`案例失败关闭、自动重试0次；共14个Godot（游戏引擎）项目进程、前11案例通过、后8案例未运行、截图1张。
- 960×540案例中静止门禁与暂停建立通过，真实鼠标点击返回大厅后确认框未被观察为可见；1536×864同类案例通过。终态为`product_validation_case_failure`，责任域保持`unresolved_high_impact_uncertainty`（未解决的高影响不确定性）与`unclassified`（未分类），不得宣称产品或验证器缺陷。
- 旧身份不得修补、重跑或以新`run_id`（运行编号）续跑；新任务、工作树和验收目标不得清零累计停止历史。该任务四阶段成果均未建立，Return/Exit（返回／退出）产品`independently_verified`（独立验证）仍未建立。

### 单案例命中链观测合同

- 后继实现只能增加观测、R61受散列保护路线、固定诊断规格／编排和离线测试；产品文件变化0、Godot运行0次，R60路线保持只读。
- 固定诊断必须保留一次真实鼠标移动→按下→释放链。禁止改变点击坐标、增加备用点击、直接发射按钮信号、强制显示确认框、新增产品测试接口或降低业务断言。
- 结构化时间线必须记录：实际根视口尺寸、可见矩形、内容缩放与画布变换；返回按钮全局矩形、可见／启用／鼠标过滤、祖先裁剪链和有效可操作矩形；计算点击点与移动／按下／释放位置；点击点上全部可接收鼠标的`Control`（控件）及其`CanvasLayer`（画布层）、z顺序、树顺序、`mouse_filter`、裁剪祖先和最终接收者；目标`gui_input`、`button_down`、`button_up`与`pressed`次数；确认框`visibility_changed`（可见性变化）序列及按下、释放、稳定后的可见状态；点击前后两张960×540真实视口原图。
- 所有节点观测必须携带稳定对象身份；实际事件接收者必须由被动事件轨迹证明，诊断不得只凭节点名、静态层级、矩形重叠、日志文本或截图猜测接收者。观测器不得调用`accept_event()`、改变`mouse_filter`或增加新的可接收输入控件。
- 点击前与点击释放后两张960×540真实视口原图必须无条件保存，并记录精确尺寸与SHA-256（文件散列）；不得因确认框未出现或断言失败而跳过后图。

### 机械责任分类

- 实际根视口不是960×540，或换算后的点击点不在目标有效矩形内：`harness_defect`（验证器缺陷）。
- 目标按钮被产品布局裁剪或位于可操作视口之外：`product_defect`（产品缺陷）。
- 更高输入层控件在点击点实际收取事件且目标`pressed`为0：`product_defect`，细分为低分辨率输入遮挡。
- 无遮挡且目标几何有效，但注入事件未到达目标：`harness_defect`；目标收到低层鼠标事件但冻结合成序列未产生`pressed`，同样为`harness_defect`。
- 目标`pressed`恰好1次但确认框始终未显示：`product_defect`。
- 分类顺序固定为视口与坐标→目标可操作性→真实事件接收者→目标按钮信号→产品后效。若确认框正常显示、原故障未复现、观测缺失、事件次数异常、观测器干扰或条件同时冲突，证据失败关闭且责任保持未分类；不得建立产品PASS（通过）。

### 串行任务与结论边界

- 离线实现任务固定为`CH01-RETURN-EXIT-960-HIT-PATH-OBSERVABILITY-HARDENING-IMPLEMENTATION-01`。只建立该观测实现的`implemented`（已实现）与策划复审后的`semantic_reviewed`（已语义复审）。
- 隔离诊断任务固定为`CH01-RETURN-EXIT-960-HIT-PATH-ISOLATED-DIAGNOSTIC-01`、`acceptance_target_id=return_exit_pause_return_cancel_960_hit_path_isolated_diagnostic`、`authorization_revision=1`。唯一链为规范证据根→冷导入最多1次→资格最多1次→`hit_path_diagnostic`（命中链诊断）最多1次；固定`pause_return_cancel_960`与960×540，产品矩阵0次、自动重试0、Godot项目进程上限3个。
- 诊断只建立责任证据与该诊断结论，不建立Return/Exit产品独立验证，也不证明20案例、8张原图、胜负结算返回、大厅退出、双循环清理或共享验证执行核心整体通过。
- 诊断闭环后必须停止，由用户在产品修复、验证器修复或继续未分类中明确选择。合同、实现与诊断分别取得执行、结果提交、仅快进合入和机械收口授权；不得自动启动完整矩阵。

### 发布范围

- R61只新增本模块r18，其余33个模块逐项继承R60；Godot产品文件变化、验证器可执行行为变化和Godot运行次数均为0。
- 既有Return/Exit产品`implemented`、`semantic_reviewed`与`accepted`（用户接受）保持有效，`independently_verified`仍未建立；D4A停止边界不变。
""",
    )

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    revision_path = "domains/eng/ENG-RUN-VALIDATION-001/r0018.md"
    replacements = {"ENG-RUN-VALIDATION-001": replacement(parent_modules["ENG-RUN-VALIDATION-001"], 18, revision_path, repo)}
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
            catalog["modules"][index] = {**item, **replacements["ENG-RUN-VALIDATION-001"], "scope": "Return/Exit 960×540单案例命中链观测、机械责任分类与后继停止路线", "exclusions": "旧身份或矩阵重跑、交互变更、推断式判责、产品修改、Godot运行或后继自动启动", "status": "published", "change_type": "semantic"}
            break
    else:
        raise RuntimeError("ENG-RUN-VALIDATION-001 missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = hit_path_diagnostic_recovery_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({"release_id": RELEASE, "parent_release_id": PARENT, "cutover_parent_commit": CUTOVER_PARENT, "module_count": 34, "changed_modules": CHANGED_MODULES, "unchanged_module_count": 33, "return_exit_960_hit_path_diagnostic_recovery": contract})
    write_json(plan_path, plan)

    evidence_name = "return-exit-960-hit-path-diagnostic-recovery-evidence.json"
    source_paths = {
        "review": REVIEW_REL,
        "user_approval": USER_APPROVAL_REL,
        "architecture_review": ARCH_REVIEW_REL,
        "three_way_review": THREE_WAY_REVIEW_REL,
        "r60_stop_task": STOP_TASK_REL,
        "r60_stop_evidence": STOP_EVIDENCE_REL,
        "r60_matrix_receipt": MATRIX_RECEIPT_REL,
        "r60_failed_result": FAILED_RESULT_REL,
        "r60_failed_log": FAILED_LOG_REL,
    }
    evidence = {"schema_version": 1, "task_id": TASK_ID, "evidence_kind": "user_approved_return_exit_960_hit_path_diagnostic_recovery_contract", **contract}
    for label, relative in source_paths.items():
        evidence[f"{label}_path"] = relative
        evidence[f"{label}_sha256"] = digest(repo / relative)
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["return_exit_960_hit_path_diagnostic_recovery_evidence"] = evidence_name
    fixed_inputs = {key: {"path": f"项目通用资料/正式文档/releases/{RELEASE}-assets/{name}", "sha256": digest(assets / name)} for key, name in fixed_names.items()}
    status_bytes = subprocess.run(["git", "show", f"{CUTOVER_PARENT}:项目通用资料/项目记忆/当前状态.md"], cwd=repo, check=True, stdout=subprocess.PIPE).stdout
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
        "historical_status_snapshot": {"historical_snapshot_only": True, "path": "项目通用资料/项目记忆/当前状态.md", "sha256_at_cutover_parent": hashlib.sha256(status_bytes).hexdigest(), "note": "仅记录构建时父基线；实时状态必须读取稳定路径。"},
    }
    manifest_path = releases / f"{RELEASE}.json"
    write_json(manifest_path, manifest)
    published = sorted(path for path in releases.glob("CH01-R*.json") if json.loads(path.read_text(encoding="utf-8")).get("status") == "published")
    write_json(releases / "release-index.json", {"schema_version": 1, "releases": [{"release_id": json.loads(path.read_text(encoding="utf-8"))["release_id"], "path": f"项目通用资料/正式文档/releases/{path.name}", "sha256": digest(path)} for path in published]})
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")
    assert_contract_change_scope(repo)


if __name__ == "__main__":
    main()

