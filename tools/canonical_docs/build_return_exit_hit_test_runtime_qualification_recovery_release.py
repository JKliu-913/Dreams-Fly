#!/usr/bin/env python3
"""Build immutable R62 Return/Exit hit-test runtime qualification recovery release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R62-RETURN-EXIT-HIT-TEST-RUNTIME-QUALIFICATION-RECOVERY-01"
PARENT = "CH01-R61-RETURN-EXIT-960-HIT-PATH-DIAGNOSTIC-RECOVERY-01"
CUTOVER_PARENT = "05fbfa2ae2b2bda56e37f039b0764c469daf5c30"
TASK_ID = "CH01-RETURN-EXIT-HIT-TEST-RUNTIME-QUALIFICATION-RECOVERY-CONTRACT-01"
REVIEW_ROOT = "docs/reviews/ch01_return_exit_hit_test_runtime_qualification_recovery_contract_01"
REVIEW_REL = f"{REVIEW_ROOT}/design_review.md"
USER_APPROVAL_REL = f"{REVIEW_ROOT}/user_approval.md"
ARCH_REVIEW_REL = f"{REVIEW_ROOT}/read_only_validation_architecture_review.md"
STOP_TASK_REL = "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-960-HIT-PATH-ISOLATED-DIAGNOSTIC-01/task.json"
STOP_RETURN_REL = "docs/reviews/ch01_return_exit_960_hit_path_isolated_diagnostic_01/sealed_diagnostic_return.md"
EVIDENCE_REVIEW_REL = "docs/reviews/ch01_return_exit_960_hit_path_isolated_diagnostic_01/evidence_review.md"
EVIDENCE_ROOT = "docs/validation/ch01_return_exit_960_hit_path_isolated_diagnostic_01"
EVIDENCE_IDENTITY_REL = f"{EVIDENCE_ROOT}/.evidence-root-identity.json"
QUALIFICATION_RESULT_REL = f"{EVIDENCE_ROOT}/runs/6f46c682be1f518f4765eed6b5ed42a254810db08c8d3be629c298e13a216012/qualification_result.json"
RUN_ROOT = f"{EVIDENCE_ROOT}/runs/ad956099ba41f6e7f7c9efd61865938d0ecb74dc69c6817e8c6949d371455d20"
DIAGNOSTIC_RECEIPT_REL = f"{RUN_ROOT}/hit_path_diagnostic_receipt.json"
FAILED_RESULT_REL = f"{RUN_ROOT}/pause_return_cancel_960/result.json"
FAILED_LOG_REL = f"{RUN_ROOT}/pause_return_cancel_960/stdout_stderr.log"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_hit_test_runtime_qualification_recovery_release.py",
    "tools/canonical_docs/test_return_exit_hit_test_runtime_qualification_recovery_release.py",
    "tools/canonical_docs/test_return_exit_960_hit_path_diagnostic_recovery_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0019.md",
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
        raise RuntimeError("R62 contract change scope escaped allowlist: " + ", ".join(unexpected))


def hit_test_runtime_qualification_recovery_contract() -> dict:
    return {
        "scope": {
            "batch": "return_exit_hit_test_runtime_qualification_recovery_contract_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False,
        },
        "r61_diagnostic_stop_fact": {
            "task_id": "CH01-RETURN-EXIT-960-HIT-PATH-ISOLATED-DIAGNOSTIC-01",
            "acceptance_target_id": "return_exit_pause_return_cancel_960_hit_path_isolated_diagnostic",
            "authorization_revision": 1,
            "cold_import_count": 1,
            "cold_import_passed": True,
            "harness_qualification_count": 1,
            "harness_qualification_passed": True,
            "hit_path_diagnostic_count": 1,
            "hit_path_diagnostic_passed": False,
            "product_matrix_count": 0,
            "automatic_retry_count": 0,
            "failed_case_id": "pause_return_cancel_960",
            "godot_project_process_count": 3,
            "screenshot_count": 2,
            "script_error_count": 4,
            "terminal_classification": "harness_defect",
            "responsibility_classification": "unclassified",
            "product_or_harness_modified_during_run": False,
            "outcomes_established": {"implemented": False, "independently_verified": False, "semantic_reviewed": False, "accepted": False},
            "old_identity_rerun_allowed": False,
            "run_id_change_grants_rerun": False,
            "new_identity_resets_history": False,
        },
        "runtime_api_root_cause": {
            "qualification_loader_behavior": "preload_consumer_without_executing_hit_observer",
            "invalid_runtime_call": "Control.has_point()",
            "valid_control_method_exists": False,
            "diagnostic_observation_completed": False,
            "task_level_harness_defect_established": True,
            "original_960_responsibility_established": False,
            "original_960_responsibility": "unclassified",
            "product_failure_established": False,
        },
        "hit_test_algorithm": {
            "viewport_to_local": "control.make_canvas_position_local(viewport_point)",
            "local_rect": "Rect2(Vector2.ZERO, control.size)",
            "local_rect_hit": "Rect2(Vector2.ZERO, control.size).has_point(local_point)",
            "control_has_point_call_allowed": False,
            "direct_virtual_has_point_call_allowed": False,
            "get_global_rect_is_report_only": True,
            "required_operability_facts": ["visible_in_tree", "enabled", "effective_mouse_filter", "canvas_layer", "tree_order", "ancestor_clip_chain"],
            "static_candidates_are_auxiliary_geometry_only": True,
            "actual_receiver_authority": "passive_gui_input_trace",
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
            "task_id": "CH01-RETURN-EXIT-HIT-TEST-RUNTIME-QUALIFICATION-HARDENING-IMPLEMENTATION-01",
            "allowed_scope": ["typed_shared_geometry_observer", "return_exit_consumer_observability", "r62_hash_protected_route", "r62_runtime_loader", "spec_builders", "offline_tests"],
            "product_files_changed": False,
            "godot_runs": 0,
            "r61_route_preserved_byte_read_only": True,
            "real_mouse_sequence_changed": False,
            "twenty_case_matrix_changed": False,
            "required_outcomes": ["implemented", "semantic_reviewed"],
        },
        "runtime_qualification_task": {
            "task_id": "CH01-RETURN-EXIT-HIT-TEST-OBSERVER-RUNTIME-QUALIFICATION-01",
            "acceptance_target_id": "return_exit_hit_test_rect_observer_runtime_qualification",
            "authorization_revision": 1,
            "stage_sequence": ["evidence_root", "cold_import", "harness_qualification"],
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "hit_path_diagnostic_max": 0, "product_matrix_max": 0, "automatic_retries": 0, "godot_project_process_max": 2},
            "loader_must_execute_shared_helper": True,
            "memory_control_tree_assertions": ["button_inside_point_hits", "outside_point_misses", "clip_ancestor_chain_recorded", "child_inside_but_clipped_is_inoperable", "static_candidates_include_valid_and_exclude_clipped_or_outside"],
            "parse_error_count_required": 0,
            "script_error_count_required": 0,
            "terminal_marker_count_required": 1,
            "run_id_change_grants_rerun": False,
            "establishes_960_responsibility": False,
            "establishes_return_exit_product_independently_verified": False,
        },
        "isolated_diagnostic_task": {
            "task_id": "CH01-RETURN-EXIT-960-HIT-PATH-RECT-OBSERVER-ISOLATED-DIAGNOSTIC-01",
            "acceptance_target_id": "return_exit_pause_return_cancel_960_rect_hit_observer_isolated_diagnostic",
            "authorization_revision": 1,
            "stage_sequence": ["evidence_root", "cold_import", "harness_qualification", "hit_path_diagnostic"],
            "fixed_case_id": "pause_return_cancel_960",
            "fixed_resolution": "960x540",
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "hit_path_diagnostic_max": 1, "product_matrix_max": 0, "automatic_retries": 0, "godot_project_process_max": 3},
            "cross_task_evidence_reuse_allowed": False,
            "establishes_responsibility_evidence_only": True,
            "establishes_return_exit_product_independently_verified": False,
            "failure_or_non_reproduction_stops_without_same_task_repair_or_rerun": True,
            "required_observations": ["viewport_and_canvas_transforms", "target_local_rect", "ancestor_clip_chain", "static_rect_candidates", "actual_gui_input_trace", "target_button_signals", "confirmation_visibility_timeline", "two_original_screenshot_hashes"],
        },
        "serial_and_conclusion_boundary": {
            "tasks_strictly_serial": True,
            "implementation_must_close_before_qualification": True,
            "qualification_must_close_before_diagnostic": True,
            "separate_execution_submission_merge_and_closeout_authorizations_required": True,
            "diagnostic_closeout_requires_user_route_choice": True,
            "allowed_user_routes_after_diagnostic": ["product_fix", "harness_fix", "remain_unclassified"],
            "automatic_full_matrix_start": False,
            "full_product_matrix_in_this_route": False,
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
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0018.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0019.md",
        19,
        "> PUBLISHED（已发布）：本修订继承R61全部验证与停止边界，冻结命中测试API真实资格、共享矩形几何观察与后继隔离诊断路线；旧修订保持不可变。",
        """
## R62 Return/Exit 命中测试API真实资格恢复合同

### R61停止事实与责任边界

- `CH01-RETURN-EXIT-960-HIT-PATH-ISOLATED-DIAGNOSTIC-01`已运行唯一1／1／1／0链：cold import（冷导入）1次通过、Harness Qualification（验证器资格）1次通过、`hit_path_diagnostic`（命中链诊断）1次失败、Product Validation（产品验证）0次、自动重试0次；共3个Godot（游戏引擎）项目进程和2张960×540原图。
- 首个顶层失败为诊断运行时调用Godot 4.6.1不存在的`Control.has_point()`，产生4次`SCRIPT ERROR`（脚本错误），使目标按钮事实与静态候选采集不完整。该事实只建立任务级`harness_defect`（验证器缺陷）；原960×540点击责任继续保持`unclassified`（未分类），不得宣称产品失败。
- R61诊断身份已经消耗，不得修补重跑或通过新`run_id`（运行编号）取得第二次机会；新任务、工作树和验收目标不得清零累计停止历史。该任务四阶段成果均未建立，Return/Exit（返回／退出）产品`independently_verified`（独立验证）仍未建立。

### 命中几何与事件权威

- 视口点继续通过`make_canvas_position_local()`转换为每个`Control`（控件）的局部点；基础矩形命中固定使用`Rect2(Vector2.ZERO, control.size).has_point(local_point)`。
- 禁止调用不存在的`Control.has_point()`，也不得直接调用可覆写的`_has_point()`作为静态几何事实。`get_global_rect()`只作报告事实，不能独立决定可点击性。
- 可操作性必须合并递归可见、启用状态、有效`mouse_filter`、`CanvasLayer`（画布层）、树顺序、视口边界和完整祖先裁剪链。点位于子控件局部矩形内但超出裁剪父级时必须判为不可操作。
- 静态矩形候选只作辅助几何事实；实际事件接收者必须继续由被动`gui_input`（图形用户界面输入）轨迹证明，不能从矩形、节点名、静态层级、日志或截图推断。

### 离线实现与真实资格

- 离线实现任务固定为`CH01-RETURN-EXIT-HIT-TEST-RUNTIME-QUALIFICATION-HARDENING-IMPLEMENTATION-01`。只允许修改强类型共享几何帮助器、验证消费者观测、R62受散列保护路线、专用最低装载器、规格构造／编排与离线测试；R61路线及历史证据保持字节只读，产品文件变化0、Godot运行0次，真实鼠标链和原20案例业务断言不变。
- 共享帮助器至少提供`control_point_facts(control: Control, viewport: Viewport, viewport_point: Vector2) -> Dictionary`与`static_candidates(scope: Node, viewport: Viewport, viewport_point: Vector2) -> Array[Dictionary]`，统一生成局部点、局部矩形命中、可见性、启用状态、有效鼠标过滤、画布层、树顺序、祖先裁剪链和有效可操作性。
- 独立真实资格身份固定为`CH01-RETURN-EXIT-HIT-TEST-OBSERVER-RUNTIME-QUALIFICATION-01`、`acceptance_target_id=return_exit_hit_test_rect_observer_runtime_qualification`、`authorization_revision=1`。唯一链为规范证据根→冷导入最多1次→资格最多1次；诊断0次、产品矩阵0次、自动重试0次、Godot项目进程上限2个。
- R62专用最低装载器不得只`preload`（预加载）；必须在内存控件树中真实调用共享帮助器并证明Button（按钮）内部点命中、外部点不命中、裁剪祖先链被记录、子控件矩形内但裁剪父级外的点不可操作、静态候选包含合法目标且排除裁剪／外部目标这五类断言。`Parse Error`（解析错误）与`SCRIPT ERROR`均须为0，授权身份与全部工具散列一致，唯一终点标记恰好一次。
- 资格通过只建立命中几何观察帮助器的`independently_verified`（独立验证）与`semantic_reviewed`（语义复审），不建立960×540责任或Return/Exit产品结论；改变`run_id`不能获得第二次运行机会。

### 960×540隔离诊断与责任分类

- 隔离诊断身份固定为`CH01-RETURN-EXIT-960-HIT-PATH-RECT-OBSERVER-ISOLATED-DIAGNOSTIC-01`、`acceptance_target_id=return_exit_pause_return_cancel_960_rect_hit_observer_isolated_diagnostic`、`authorization_revision=1`。唯一链为规范证据根→冷导入最多1次→资格最多1次→`hit_path_diagnostic`最多1次；固定`pause_return_cancel_960`、960×540、原点击点和一次真实鼠标移动→按下→释放，产品矩阵0次、自动重试0次、Godot项目进程上限3个。
- 诊断必须记录视口与画布变换、目标局部矩形、裁剪祖先链、静态矩形候选、真实事件接收轨迹、目标按钮信号、确认框可见性时间线及点击前后两张960×540原图散列。
- 视口／坐标错误，或几何有效且事件未到达目标，归`harness_defect`；目标被裁剪、处于可操作视口外、被更高输入层实际遮挡，或`pressed`恰好一次但确认框不显示，归`product_defect`（产品缺陷）。观测缺失、冲突、次数异常或原故障未复现时继续`unclassified`并失败关闭。
- 分类顺序保持视口／坐标→目标可操作性→实际接收者→按钮信号→产品后效。只有结构化观测完整且唯一归为`harness_defect`或`product_defect`时，才建立诊断任务的独立验证与语义复审；无论分类为何，都不建立Return/Exit产品独立验证。

### 串行与停止边界

- 合同、离线实现、真实资格和隔离诊断严格串行；每项分别取得执行、结果提交、仅快进合入和机械收口授权。真实资格闭环后才允许诊断，诊断闭环后必须停下由用户选择产品修复、验证器修复或继续未分类。
- 本路线不运行完整产品矩阵，不证明20案例、8张原图、胜负结算返回、大厅退出、双循环清理或共享验证执行核心整体通过；不得自动启动完整矩阵。

### 发布范围

- R62只新增本模块r19，其余33个模块逐项继承R61；Godot产品文件变化、验证器可执行行为变化和Godot运行次数均为0。
- 既有Return/Exit产品`implemented`、`semantic_reviewed`与`accepted`（用户接受）保持有效，`independently_verified`仍未建立；D4A停止边界不变。
""",
    )

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    revision_path = "domains/eng/ENG-RUN-VALIDATION-001/r0019.md"
    replacements = {"ENG-RUN-VALIDATION-001": replacement(parent_modules["ENG-RUN-VALIDATION-001"], 19, revision_path, repo)}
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
            catalog["modules"][index] = {**item, **replacements["ENG-RUN-VALIDATION-001"], "scope": "Return/Exit命中测试API真实资格、共享矩形几何观察与960×540后继诊断路线", "exclusions": "旧身份重跑、产品或鼠标链修改、静态候选代替事件轨迹、完整矩阵或后继自动启动", "status": "published", "change_type": "semantic"}
            break
    else:
        raise RuntimeError("ENG-RUN-VALIDATION-001 missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = hit_test_runtime_qualification_recovery_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({"release_id": RELEASE, "parent_release_id": PARENT, "cutover_parent_commit": CUTOVER_PARENT, "module_count": 34, "changed_modules": CHANGED_MODULES, "unchanged_module_count": 33, "return_exit_hit_test_runtime_qualification_recovery": contract})
    write_json(plan_path, plan)

    evidence_name = "return-exit-hit-test-runtime-qualification-recovery-evidence.json"
    source_paths = {
        "review": REVIEW_REL,
        "user_approval": USER_APPROVAL_REL,
        "architecture_review": ARCH_REVIEW_REL,
        "r61_stop_task": STOP_TASK_REL,
        "r61_stop_return": STOP_RETURN_REL,
        "r61_evidence_review": EVIDENCE_REVIEW_REL,
        "r61_evidence_identity": EVIDENCE_IDENTITY_REL,
        "r61_qualification_result": QUALIFICATION_RESULT_REL,
        "r61_diagnostic_receipt": DIAGNOSTIC_RECEIPT_REL,
        "r61_failed_result": FAILED_RESULT_REL,
        "r61_failed_log": FAILED_LOG_REL,
    }
    evidence = {"schema_version": 1, "task_id": TASK_ID, "evidence_kind": "user_approved_return_exit_hit_test_runtime_qualification_recovery_contract", **contract}
    for label, relative in source_paths.items():
        evidence[f"{label}_path"] = relative
        evidence[f"{label}_sha256"] = digest(repo / relative)
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["return_exit_hit_test_runtime_qualification_recovery_evidence"] = evidence_name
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

