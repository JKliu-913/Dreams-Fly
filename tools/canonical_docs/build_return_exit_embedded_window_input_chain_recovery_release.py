#!/usr/bin/env python3
"""Build immutable R69 Return/Exit lobby cancel input diagnostic release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R69-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-RECOVERY-01"
PARENT = "CH01-R68-RETURN-EXIT-LOBBY-CANCEL-QUALIFICATION-VIEWPORT-SIGNAL-RECOVERY-01"
CUTOVER_PARENT = "4da969d6aaff9071945b958e0e7d2863eb9cd1ae"
TASK_ID = "CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-RECOVERY-CONTRACT-01"
REVIEW_ROOT = "docs/reviews/ch01_return_exit_embedded_window_input_chain_recovery_contract_01"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_embedded_window_input_chain_recovery_release.py",
    "tools/canonical_docs/test_return_exit_embedded_window_input_chain_recovery_release.py",
    "tools/canonical_docs/test_return_exit_lobby_cancel_input_diagnostic_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0026.md",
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
        raise RuntimeError("R69 contract change scope escaped allowlist: " + ", ".join(unexpected))


def recovery_contract() -> dict:
    return json.loads(r'''{
  "scope": {
    "batch": "return_exit_embedded_window_input_chain_recovery_contract_only",
    "changed_modules": [
      "ENG-RUN-VALIDATION-001"
    ],
    "unchanged_module_count": 33,
    "godot_product_files_changed": false,
    "godot_validation_executable_behavior_changed": false,
    "route_manifests_changed": false,
    "godot_runs": 0,
    "automatic_successor_start": false
  },
  "predecessor_stop": {
    "task_id": "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-RECOVERY-02",
    "acceptance_target_id": "return_exit_lobby_cancel_input_observer_runtime_qualification",
    "authorization_revision": 2,
    "lifecycle_state": "已闭环",
    "result_commit": "d274de33c29843f8e2f366c2ee9bf096415bac83",
    "mechanical_commit": "4da969d6aaff9071945b958e0e7d2863eb9cd1ae",
    "cold_import_count": 1,
    "cold_import_pass": true,
    "harness_qualification_count": 1,
    "harness_qualification_pass": false,
    "godot_project_process_count": 2,
    "dialog_input_diagnostic_count": 0,
    "product_matrix_count": 0,
    "screenshot_count": 0,
    "automatic_retry_count": 0,
    "responsibility": "harness_defect",
    "failure_reason": "dialog_not_visible_at_button_up",
    "button_up_visibility": {},
    "empty_visibility_means": "observation_not_established_not_early_hide",
    "old_logs_uniquely_reconstruct_input": false,
    "infer_missing_counts": false,
    "outcomes_established": [],
    "task_reopen_allowed": false,
    "run_id_rerun_allowed": false,
    "old_target_revision_3_allowed": false,
    "r66_responsibility": "unclassified",
    "cumulative_history_preserved": true,
    "old_diagnostic": {
      "task_id": "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-ISOLATED-DIAGNOSTIC-RECOVERY-02",
      "authorization_revision": 2,
      "consumed": false,
      "status": "superseded_by_r69_structural_successor",
      "start_allowed": false
    },
    "prior_qualification_revision_1_preserved": true
  },
  "technical_correction": {
    "engine_version": "4.6.1",
    "source_commit": "14d19694e0c88a3f9e82d899a0400f27a24c176e",
    "push_input_embedded_window_forwarding": true,
    "no_propagation_documentation_method": "push_unhandled_input",
    "root_updates_hover_before_forwarding": true,
    "direct_attached_window_injection_can_skip_hover": true,
    "button_activation_requires_real_hover": true,
    "source_mechanism_is_not_unique_historical_reconstruction": true
  },
  "coordinates": {
    "interface": "dialog_input_facts(dialog: ConfirmationDialog, target: Button, injection_viewport: Viewport, injection_point: Vector2) -> Dictionary",
    "supported_topology": "same_root_window_direct_embedded_dialog",
    "qualification_injection_viewport": "root",
    "qualification_point": "root.get_screen_transform().affine_inverse() * target.get_viewport().get_screen_transform() * target.get_global_transform_with_canvas() * (target.size / 2.0)",
    "observed_point_inverse": "target.get_global_transform_with_canvas().affine_inverse() * target.get_viewport().get_screen_transform().affine_inverse() * injection_viewport.get_screen_transform() * injection_point",
    "include_window_offset_and_scale": true,
    "singular_or_unsupported": "unknown_and_stop_classification",
    "diagnostic_injection_viewport": "root",
    "diagnostic_point": "cancel_button.get_global_rect().get_center()",
    "diagnostic_point_correction_allowed": false,
    "sequence": [
      "motion",
      "press",
      "release"
    ],
    "sequence_count_per_point": 1,
    "synthetic_hover_signals_backup_clicks_allowed": false,
    "diagnostic_following_process_frames": 2
  },
  "implementation": {
    "task_id": "CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-OBSERVER-IMPLEMENTATION-01",
    "new_version_files": [
      "observer",
      "qualification_loader",
      "diagnostic_consumer",
      "hash_protected_route",
      "deterministic_spec_builder_and_orchestrator"
    ],
    "shared_qualification_entry_byte_unchanged": true,
    "old_route_loader_observer_consumer_evidence_byte_unchanged": true,
    "product_and_original_20_case_consumer_byte_unchanged": true,
    "godot_runs": 0,
    "diagnostic_original_arrangement_click_capture_wait_semantics_unchanged": true,
    "four_field_identity": true,
    "validate_before_occupy": true,
    "unique_terminal": true,
    "full_execution_tool_hashes": true,
    "real_prerequisite_result_binding": true,
    "user_arguments_after_separator": true,
    "fixtures_no_engine_or_formal_root": true
  },
  "observation": {
    "records": [
      "injection",
      "dialog_input",
      "target_gui_input",
      "hover_state",
      "button_down",
      "button_up",
      "pressed",
      "canceled",
      "ordered_signal_trace",
      "visibility_before",
      "visibility_after_press",
      "visibility_after_release",
      "visibility_process_frame_1",
      "visibility_process_frame_2"
    ],
    "injection_and_reception_distinguished": true,
    "stable_object_callback_fields": true,
    "same_dialog_and_button_instance": true,
    "no_dereference_after_release": true,
    "freeze_all_failure_snapshots_before_fixture_free": true,
    "facts_marker": "HARNESS_OBSERVER_FACTS:",
    "facts_marker_count_success_or_failure": 1,
    "trace_fields": [
      "event_sequence",
      "signal_name",
      "process_frame",
      "timestamp_ms"
    ],
    "actual_callback_order_only": true,
    "signal_counts_match_trace": true,
    "input_counts_match_records": true,
    "no_default_zero_or_empty_as_fact": true,
    "failure_reasons_separate": [
      "input_not_received",
      "button_down_not_observed",
      "button_up_not_observed",
      "observation_callback_missing",
      "not_visible_at_callback",
      "deferred_hide_incomplete"
    ]
  },
  "qualification": {
    "task_id": "CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-QUALIFICATION-01",
    "acceptance_target_id": "return_exit_embedded_window_input_chain_observer_qualification",
    "authorization_revision": 1,
    "structural_successor_of": "return_exit_lobby_cancel_input_observer_runtime_qualification",
    "inherited_failed_revisions": [
      1,
      2
    ],
    "viewport": [
      1536,
      864
    ],
    "fixtures": [
      {
        "position": [
          240,
          160
        ],
        "size": [
          480,
          240
        ],
        "content_scale": 1
      },
      {
        "position": [
          720,
          360
        ],
        "size": [
          480,
          240
        ],
        "content_scale": 1.25
      }
    ],
    "independent_sequential_fixtures_same_process": true,
    "layout_ready_timeout_ms": 2000,
    "layout_frozen_before_input": true,
    "ordered_clicks": [
      "fixed_point_inside_dialog_outside_button",
      "mapped_cancel_button_local_center"
    ],
    "external_expected": {
      "button_down": 0,
      "button_up": 0,
      "pressed": 0,
      "canceled": 0,
      "dialog_visible": true
    },
    "internal_expected": {
      "button_down": 1,
      "button_up": 1,
      "pressed": 1,
      "canceled": 1
    },
    "real_hover_after_motion": true,
    "visible_when_release_call_returns": true,
    "deferred_hidden_in_following_process_frames": true,
    "independent_numeric_coordinate_oracle": true,
    "max_coordinate_error_pixels": 0.01,
    "qualification_no_formal_lobby": true,
    "stop_entire_route_on_failure": true,
    "no_same_task_patch_or_rerun": true,
    "budget": {
      "cold_import_max": 1,
      "harness_qualification_max": 1,
      "dialog_input_diagnostic_max": 0,
      "product_matrix_max": 0,
      "automatic_retry_max": 0,
      "godot_project_process_max": 2
    },
    "proves_only": "new_input_chain_and_observer_runtime_qualification"
  },
  "diagnostic": {
    "task_id": "CH01-RETURN-EXIT-LOBBY-CANCEL-EMBEDDED-INPUT-CHAIN-DIAGNOSTIC-01",
    "acceptance_target_id": "return_exit_lobby_cancel_embedded_window_input_chain_diagnostic",
    "authorization_revision": 1,
    "structural_successor_of": "return_exit_lobby_cancel_input_delivery_isolated_diagnostic",
    "old_revision_1_and_2_unused_superseded": true,
    "case_id": "lobby_exit_cancel",
    "stage": "dialog_input_diagnostic",
    "viewport": [
      1536,
      864
    ],
    "screenshot_count": 2,
    "screenshots": [
      "before_original_cancel_click",
      "after_original_two_frame_endpoint"
    ],
    "each_original_size_content_hash_review": true,
    "fresh_own_environment_and_qualification_required": true,
    "qualification_closed_and_separate_execution_authorization_required": true,
    "complete_player_profile_unchanged": true,
    "exit_request_count": 0,
    "budget": {
      "cold_import_max": 1,
      "harness_qualification_max": 1,
      "dialog_input_diagnostic_max": 1,
      "product_matrix_max": 0,
      "automatic_retry_max": 0,
      "godot_project_process_max": 3
    },
    "product_independently_verified": false,
    "no_automatic_repair_or_matrix": true
  },
  "classification": {
    "allowed": [
      "harness_defect",
      "product_defect",
      "unclassified"
    ],
    "different_viewports_alone_insufficient": true,
    "geometry_alone_cannot_prove_delivery_or_exclude_occlusion": true,
    "missing_conflicting_abnormal_or_unreproduced": "unclassified",
    "delivery_and_non_delivery_distinct": true,
    "harness_defect": "proven_wrong_mapped_coordinate_or_forwarding_path_or_non_delivery_with_positive_product_occlusion_disabled_clipping_exclusion",
    "product_defect": "proven_product_inoperability_or_interception_or_valid_cancel_chain_each_once_and_original_endpoint_still_visible",
    "no_business_decision_in_python": true,
    "business_decision_owner": "GDScript"
  },
  "result_gate": {
    "reject_logs": [
      "Parse Error",
      "SCRIPT ERROR",
      "fatal",
      "leak"
    ],
    "required": [
      "process_success",
      "complete_assertions_pass",
      "valid_evidence",
      "unique_responsibility",
      "single_endpoint_marker",
      "qualified_original_screenshots",
      "authorization_and_all_hashes_match"
    ],
    "invalid_evidence_cannot_succeed": true,
    "counts_duplicates_missing_wrong_stage_invalid": true
  },
  "offline_counterexamples": [
    "window_translation_omitted",
    "window_scale_omitted",
    "singular_transform",
    "unsupported_input_topology",
    "missing_callback",
    "empty_trace_nonzero_count",
    "duplicate_signal",
    "wrong_observation_stage",
    "success_endpoint_with_error_log",
    "invalid_evidence_claiming_success",
    "wrong_identity",
    "sealed_identity",
    "duplicate_stage_occupancy",
    "path_escape",
    "symlink",
    "tool_hash_drift",
    "spec_serialization_round_trip",
    "actual_prerequisite_result_binding",
    "no_engine_start"
  ],
  "serial_boundary": {
    "tasks": 4,
    "independent_worktrees_single_writer": true,
    "previous_closed_before_next": true,
    "separate_execution_submission_merge_and_closeout_authorizations_required": true,
    "automatic_successor_start": false,
    "full_product_matrix_runs": 0,
    "account_usage_pause_delta_percentage_points": 10,
    "existing_product_outcomes_preserved": true,
    "d4a_stop_boundary_preserved": true,
    "no_full_matrix_eight_images_human_level_or_shared_core_conclusion": true
  }
}''')

def _revise_module(doc_root: Path) -> None:
    make_revision(
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0025.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0026.md",
        26,
        "> PUBLISHED（已发布）：R69输入链与观察证据恢复合同；末尾R69节取代R68错误技术前提和旧执行身份。",
        r'''
## R69 Return/Exit（返回／退出）大厅取消输入链与观察证据恢复合同

### 生效范围、前提纠偏与停止历史

本节取代上文R68（第68版）的错误不转发前提及资格夹具目标视口注入路线；旧修订、源码和证据保持字节不变。R69（第69版）父发布固定R68，只新增`ENG-RUN-VALIDATION-001`（单局实现与验证合同）r26，其余33模块逐项继承。本合同任务产品、验证器行为与路线清单变化0，Godot（游戏引擎）运行0次。

固定Godot 4.6.1源码中的`Viewport.push_input()`（视口输入注入）支持正常嵌入窗口转发；文档“不传播到嵌入窗口”属于`push_unhandled_input()`（未处理输入注入），不能用于否定前者。根视口先更新悬停再转发，直接向已附着窗口注入可能跳过悬停，而按钮激活依赖真实悬停；这是源码支持的诊断机制，不等于旧日志已唯一还原当次过程。

资格前置`CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-RECOVERY-02`已停止闭环：冷导入1次通过、资格1次失败、项目进程2个，诊断／矩阵／截图／自动重试均0，失败原因为`dialog_not_visible_at_button_up`。空的`button_up_visibility={}`（按钮抬起可见性记录）只证明观察未建立，不能改写为窗口提前隐藏，也不能推测缺失信号计数。分类为`harness_defect`（验证器缺陷）；四阶段成果全部未建立，R66（第66版）大厅责任仍为`unclassified`（未分类）。

旧资格修订1、修订2及此前全部未收敛／停止事实永久保留；封存R68资格身份，旧目标授权修订3、换运行编号和修补重跑均禁止。R68诊断修订2未消耗、已被R69结构性后继取代，不再启动；R67（第67版）旧诊断修订1同样保持未消耗但已取代。新目标明确关联旧目标，不清零历史。

### 离线实现与坐标输入

实现任务固定`CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-OBSERVER-IMPLEMENTATION-01`。新增独立版本观察器、资格装载器、诊断消费者、受散列保护路线和确定性规格构造／编排；旧版本、历史证据、产品、原20案例消费者及共享`qualify_harness.py`（资格入口）字节不变，Godot运行0次。

验证专用强类型接口保持：
`dialog_input_facts(dialog: ConfirmationDialog, target: Button, injection_viewport: Viewport, injection_point: Vector2) -> Dictionary`（对话框输入事实）。只支持同一根窗口、直接嵌入对话框的拓扑。换算同时使用源／目标视口屏幕变换与目标控件画布变换，包含窗口偏移与缩放。根视口点击点固定为：

`root.get_screen_transform().affine_inverse() * target.get_viewport().get_screen_transform() * target.get_global_transform_with_canvas() * (target.size / 2.0)`

观察原注入点时反向映射到目标局部：

`target.get_global_transform_with_canvas().affine_inverse() * target.get_viewport().get_screen_transform().affine_inverse() * injection_viewport.get_screen_transform() * injection_point`

任一变换不可逆、拓扑不支持或事实不可获得，记录未知并停止定责。不得用跨视口矩形直接比较，也不得以几何命中代替真实事件接收。

资格使用正确换算后的根视口点，以`root.push_input(event, true)`（根视口局部坐标注入）完成一次移动→按下→释放，通过引擎正常转发建立真实悬停与按钮状态；禁止直接发信号、手动伪造悬停、备用点击或补点。正式大厅诊断保持旧场景准备、打开确认框、原`cancel_button.get_global_rect().get_center()`（原取消按钮中心）、根视口、一次移动→按下→释放及随后两个处理帧；正确映射只用于观察，不改其注入点、输入路径或观察终点。

### 完整观察与失败关闭

观察器仅连接信号、读取事实，不修改焦点、输入过滤、嵌入状态、控件布局或可见性。实际记录每次注入、对话框输入、目标`gui_input`（界面输入）、悬停状态，四项`button_down`（按下）、`button_up`（抬起）、`pressed`（按钮触发）、`canceled`（对话框取消）的分项计数及有序轨迹。注入与实际接收分别标识，所有回调结果保存在稳定对象字段，绑定同一对话框／按钮实例，释放后不解引用。

轨迹记实际事件序号、信号名、处理帧号与时间戳，禁止预写按钮触发和对话框取消顺序。五个可见性时点为点击前、按下后、释放后、随后第1与第2处理帧，均为实际采样；资格额外锁定释放调用栈返回时仍可见与后续帧隐藏。

成功或失败均恰好输出一次`HARNESS_OBSERVER_FACTS:`（机器可读观察事实）。所有失败出口在释放夹具前冻结完整观察快照。分别报告输入未收到、按下未发生、抬起未发生、观察回调缺失、回调时不可见、延迟隐藏未完成；空字典或默认零值不得充当实际观察事实。

信号计数逐项与实际轨迹一致，输入计数与事件记录一致；缺失、重复、错误阶段或矛盾使证据无效。诊断编排拒绝`Parse Error`（解析错误）、`SCRIPT ERROR`（脚本错误）、致命错误及泄漏标记。只有进程成功、完整断言通过、证据有效、责任唯一、终点标记恰好一次、截图合格及身份／散列一致，才记录诊断成功。产品业务判断由GDScript（引擎脚本）承担；Python（编排语言）只核对结构、身份、散列和回执，不能补造业务结论。

### 独立真实资格

- 任务：`CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-QUALIFICATION-01`。
- 验收身份：`acceptance_target_id=return_exit_embedded_window_input_chain_observer_qualification`，`authorization_revision=1`（授权修订1），是旧`return_exit_lobby_cancel_input_observer_runtime_qualification`目标的显式结构性后继，承接修订1和修订2失败。
- 自身规范证据根→冷导入最多1次→Harness Qualification（验证器资格）最多1次；诊断／产品矩阵0，自动重试0，项目进程上限2，固定Godot 4.6.1与既有引擎身份锁。
- 同一资格进程依次建立两个独立夹具：根视口1536×864，对话框位置分别(240,160)、(720,360)，尺寸均480×240，内容缩放分别1、1.25。布局完成且满足冻结尺寸才输入，准备超过2秒立即失败。
- 各夹具先点击对话框内、按钮外的固定点，四项信号均0且仍显示；再点击正确转换的取消按钮中心，正常根视口转发，移动后具有真实悬停，四信号各恰好1次且计数与轨迹一致。
- 释放调用栈返回时仍可见，随后处理帧完成隐藏。不同位置／缩放坐标符合独立数值判据，误差不超过0.01像素；不能用受测换算函数作为唯一判据。夹具不操作正式大厅。
- 无解析／脚本／致命／泄漏日志，身份、真实前序环境结果、源码和完整工具散列一致，成功终点标记恰好一次。任一失败立即结束整条路线，不在同一任务内修补重跑，也不更换运行编号增加机会。
- 通过只建立新输入链与观察器资格范围的独立验证及复审结论；不建立正式大厅责任或返回／退出产品结论。闭环后另取诊断执行授权。

### 大厅单案例诊断与责任

- 任务：`CH01-RETURN-EXIT-LOBBY-CANCEL-EMBEDDED-INPUT-CHAIN-DIAGNOSTIC-01`。
- 身份：`acceptance_target_id=return_exit_lobby_cancel_embedded_window_input_chain_diagnostic`，`authorization_revision=1`；明确后继于`return_exit_lobby_cancel_input_delivery_isolated_diagnostic`，旧诊断修订1／2均保持未消耗且已取代。
- 自身规范证据根重新冷导入最多1次、资格最多1次、固定`dialog_input_diagnostic`（对话框输入诊断）最多1次；自动重试0，产品矩阵0，项目进程上限3，不跨任务复用结果。
- 固定`lobby_exit_cancel`（大厅退出取消）、1536×864、原输入路径和两帧终点。保存点击前后两张真实原图，逐张检查尺寸、内容和散列；退出请求为0且完整PlayerProfile（玩家档案）前后投影一致。
- 完整记录根／目标视口、实际嵌入、窗口位置尺寸变换、控件局部矩形与可操作性、原点及映射点、连接成功、真实输入／悬停／信号轨迹、五时点可见性及档案。
- 不以注入和目标视口不同自动判错。明确证明映射坐标或正常转发路径错误，或正向排除产品遮挡、禁用、裁剪后证明输入未送达，才归验证器缺陷；几何命中不能单独排除遮挡。
- 明确产品控件不可操作或被产品输入层截获，或有效取消链四项各1次但原观察终点仍显示，才归`product_defect`（产品缺陷）。已送达与未送达分支使用不同证据条件，不能要求未送达分支四信号各1次。
- 证据缺失、冲突、次数异常、环境不一致或原故障未复现均未分类且失败关闭。只有观测完整、有效且责任唯一才建立诊断独立验证与复审后语义结论；任何结果不建立完整返回／退出产品通过，不自动修复或运行20案例矩阵。

### 离线验收、发布与授权

离线反例覆盖窗口平移／缩放遗漏、不可逆变换、错误拓扑、缺失回调、空轨迹与非零计数冲突、重复信号、错误阶段、合法终点伴随错误日志、无效证据申请成功。实际贯通规格构造、序列化回读、前序结果绑定和结果校验；模拟夹具不启动引擎、不占用正式证据根。

四字段身份、先验证后占用、唯一终态、规范根、路径逃逸／符号链接／散列漂移／重复执行拒绝和完整执行工具散列继续生效。拒绝所有封存身份，后续规格从真实前序结果派生，所有引擎用户参数在`--`后。

四任务严格串行、独立工作树、单一写入者；分别执行候选回传→策划复审→结果提交授权→仅快进合入授权→合入核验→独立机械收口授权。前置未闭环不启动后继；合同不预授权实现、运行或任何完整矩阵。沿用账户周期任务增量10个百分点暂停门禁。合同与方案推荐5.6 Sol（执行模型），实现与运行推荐5.6 Terra（执行模型），Agent（执行模式）、high（高推理强度）、标准速度及一个只读质量评审。

返回／退出既有产品实现、语义复审、用户接受以及D4A（第四阶段A切片）停止边界不变；不证明完整20案例、8张双分辨率原图、正常速度真人关卡或共享验证执行核心整体通过。

依据：[Viewport（视口）未处理输入文档](https://docs.godotengine.org/en/4.6/classes/class_viewport.html#class-viewport-method-push-unhandled-input)、[固定版本视口源码](https://github.com/godotengine/godot/blob/14d19694e0c88a3f9e82d899a0400f27a24c176e/scene/main/viewport.cpp#L3226)、[窗口源码](https://github.com/godotengine/godot/blob/14d19694e0c88a3f9e82d899a0400f27a24c176e/scene/main/window.cpp)、[按钮源码](https://github.com/godotengine/godot/blob/14d19694e0c88a3f9e82d899a0400f27a24c176e/scene/gui/base_button.cpp)、[对话框源码](https://github.com/godotengine/godot/blob/14d19694e0c88a3f9e82d899a0400f27a24c176e/scene/gui/dialogs.cpp)。
''',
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
        parent_modules["ENG-RUN-VALIDATION-001"], 26,
        "domains/eng/ENG-RUN-VALIDATION-001/r0026.md", repo,
    )
    modules = [
        replacement_module if item["module_id"] == "ENG-RUN-VALIDATION-001" else dict(item)
        for item in parent_manifest["modules"]
    ]

    assets = releases / f"{RELEASE}-assets"
    # Only the unpublished candidate directory is rebuilt; parent assets stay read-only.
    shutil.copytree(releases / f"{PARENT}-assets", assets, dirs_exist_ok=True)
    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    for index, item in enumerate(catalog["modules"]):
        if item["module_id"] == "ENG-RUN-VALIDATION-001":
            catalog["modules"][index] = {
                **item,
                **replacement_module,
                "scope": "大厅取消根视口转发、坐标换算、完整观察、双夹具资格与结构性后继身份",
                "exclusions": "产品或旧消费者修改、旧身份重开、历史清零、自动后继及完整产品矩阵",
                "status": "published",
                "change_type": "semantic",
            }
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = recovery_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "return_exit_embedded_window_input_chain_recovery": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-embedded-window-input-chain-recovery-evidence.json"
    source_paths = {
        "review": "docs/reviews/ch01_return_exit_embedded_window_input_chain_recovery_contract_01/design_review.md",
        "user_approval": "docs/reviews/ch01_return_exit_embedded_window_input_chain_recovery_contract_01/user_approval.md",
        "architecture_review": "docs/reviews/ch01_return_exit_embedded_window_input_chain_recovery_contract_01/read_only_validation_architecture_review.md",
        "predecessor_task": "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-RECOVERY-02/task.json",
        "predecessor_stop": "docs/reviews/ch01_return_exit_lobby_cancel_input_observer_qualification_recovery_02/qualification_stop.md"
    }
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_return_exit_embedded_window_input_chain_recovery_contract",
        **contract,
    }
    for label, relative in source_paths.items():
        evidence[f"{label}_path"] = relative
        evidence[f"{label}_sha256"] = digest(repo / relative)
    write_json(assets / evidence_name, evidence)

    fixed_names = {
        key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()
    }
    fixed_names["return_exit_embedded_window_input_chain_recovery_evidence"] = evidence_name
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

