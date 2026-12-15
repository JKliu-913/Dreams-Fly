#!/usr/bin/env python3
"""Build immutable R68 Return/Exit lobby cancel input diagnostic release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R68-RETURN-EXIT-LOBBY-CANCEL-QUALIFICATION-VIEWPORT-SIGNAL-RECOVERY-01"
PARENT = "CH01-R67-RETURN-EXIT-LOBBY-CANCEL-INPUT-DIAGNOSTIC-01"
CUTOVER_PARENT = "3cd46818185b2f5ad658291a4d256aaef0ff724d"
TASK_ID = "CH01-RETURN-EXIT-LOBBY-CANCEL-QUALIFICATION-VIEWPORT-SIGNAL-RECOVERY-CONTRACT-01"
REVIEW_ROOT = "docs/reviews/ch01_return_exit_lobby_cancel_qualification_viewport_signal_recovery_contract_01"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_lobby_cancel_qualification_viewport_signal_recovery_release.py",
    "tools/canonical_docs/test_return_exit_lobby_cancel_qualification_viewport_signal_recovery_release.py",
    "tools/canonical_docs/test_return_exit_lobby_cancel_input_diagnostic_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0025.md",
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
        raise RuntimeError("R68 contract change scope escaped allowlist: " + ", ".join(unexpected))


def recovery_contract() -> dict:
    return json.loads(r'''{
  "scope": {
    "batch": "return_exit_lobby_cancel_qualification_viewport_signal_recovery_contract_only",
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
    "task_id": "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-01",
    "acceptance_target_id": "return_exit_lobby_cancel_input_observer_runtime_qualification",
    "authorization_revision": 1,
    "lifecycle_state": "已闭环",
    "result_commit": "45d2dcfdf9631abd5f21a66352554e40d86cf52b",
    "mechanical_commit": "3cd46818185b2f5ad658291a4d256aaef0ff724d",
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
    "failure_reason": "cancel_signal_counts_invalid",
    "individual_counts_observed": false,
    "infer_missing_counts": false,
    "outcomes_established": [],
    "task_reopen_allowed": false,
    "run_id_rerun_allowed": false,
    "r66_responsibility": "unclassified",
    "cumulative_history_preserved": true,
    "old_diagnostic": {
      "task_id": "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-ISOLATED-DIAGNOSTIC-01",
      "authorization_revision": 1,
      "consumed": false,
      "status": "superseded_by_r68_revision_2",
      "start_allowed": false
    }
  },
  "viewport_separation": {
    "root_cause": "root_push_input_does_not_propagate_to_embedded_window",
    "dialog_is_viewport": true,
    "qualification_injection_viewport": "target.get_viewport()",
    "qualification_point": "target.get_global_transform_with_canvas() * (target.size / 2.0)",
    "qualification_injection": "target_viewport.push_input(event, true)",
    "diagnostic_injection_viewport": "root",
    "diagnostic_point": "get_global_rect().get_center()",
    "diagnostic_original_mouse_sequence": [
      "motion",
      "press",
      "release"
    ],
    "diagnostic_sequence_count": 1,
    "diagnostic_post_click_process_frames": 2,
    "diagnostic_alternate_viewport_or_point": false
  },
  "implementation": {
    "task_id": "CH01-RETURN-EXIT-LOBBY-CANCEL-QUALIFICATION-VIEWPORT-SIGNAL-HARDENING-IMPLEMENTATION-01",
    "new_v2_observer": true,
    "new_v2_loader": true,
    "new_v2_diagnostic_consumer": true,
    "v2_consumer_scope": "read_only_observer_wiring_and_existing_r67_classification",
    "revision_2_executes_hash_bound_v2_consumer": true,
    "v2_diagnostic_original_arrangement_click_capture_and_wait_semantics_unchanged": true,
    "new_hash_bound_r68_route": true,
    "new_deterministic_spec_builder": true,
    "old_route_loader_observer_consumer_evidence_byte_unchanged": true,
    "shared_qualification_entry_byte_unchanged": true,
    "product_and_original_twenty_cases_byte_unchanged": true,
    "godot_runs": 0,
    "offline_negative_cases": [
      "wrong_viewport",
      "wrong_local_coordinates",
      "missing_negative_click",
      "missing_or_duplicate_facts",
      "wrong_identity",
      "old_identity_reuse",
      "duplicate_occupation",
      "tool_hash_drift",
      "path_escape",
      "engine_launch"
    ],
    "strongly_typed_signal_trace_fields": [
      "event_sequence",
      "signal_name",
      "frame",
      "timestamp"
    ],
    "signal_counts": [
      "button_down",
      "button_up",
      "pressed",
      "canceled"
    ],
    "facts_prefix": "HARNESS_OBSERVER_FACTS:",
    "facts_count_before_success_or_runtime_failure": 1,
    "split_failure_reasons": [
      "specific_signal_count",
      "missing_event",
      "wrong_coordinates",
      "invalid_hide_timing"
    ],
    "observer_signals_and_read_only_facts_only": true,
    "forbidden_observer_mutations": [
      "focus",
      "mouse_filter",
      "window_embedding",
      "layout",
      "visibility"
    ]
  },
  "qualification": {
    "task_id": "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-RECOVERY-02",
    "acceptance_target_id": "return_exit_lobby_cancel_input_observer_runtime_qualification",
    "authorization_revision": 2,
    "inherits_revision_1_failure": true,
    "stage_sequence": [
      "evidence_root",
      "cold_import",
      "harness_qualification"
    ],
    "budget": {
      "cold_import_max": 1,
      "harness_qualification_max": 1,
      "dialog_input_diagnostic_max": 0,
      "product_matrix_max": 0,
      "automatic_retries": 0,
      "godot_project_process_max": 2
    },
    "engine_version": "4.6.1",
    "actual_isolated_dialog_and_observer_execution": true,
    "ordered_clicks": [
      "fixed_external_point",
      "fixed_internal_point"
    ],
    "each_click_sequence": [
      "motion",
      "press",
      "release"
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
    "visible_before_click": true,
    "visible_before_release_stack_returns": true,
    "deferred_hidden_in_following_process_frames": true,
    "parse_script_fatal_leak_counts": 0,
    "success_endpoint_count": 1,
    "identity_environment_route_sources_full_tools_hashes_equal": true,
    "change_run_id_does_not_reauthorize": true,
    "stop_entire_route_on_failure": true,
    "revision_3_or_new_task_rerun_allowed": false,
    "same_task_repair_or_rerun": false,
    "proves_only": "observer_runtime_qualification",
    "establishes": [
      "independently_verified"
    ]
  },
  "diagnostic": {
    "task_id": "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-ISOLATED-DIAGNOSTIC-RECOVERY-02",
    "acceptance_target_id": "return_exit_lobby_cancel_input_delivery_isolated_diagnostic",
    "authorization_revision": 2,
    "old_revision_1_unconsumed_but_superseded": true,
    "stage_sequence": [
      "evidence_root",
      "cold_import",
      "harness_qualification",
      "dialog_input_diagnostic"
    ],
    "budget": {
      "cold_import_max": 1,
      "harness_qualification_max": 1,
      "dialog_input_diagnostic_max": 1,
      "product_matrix_max": 0,
      "automatic_retries": 0,
      "godot_project_process_max": 3
    },
    "fixed_case": "lobby_exit_cancel",
    "viewport": [
      1536,
      864
    ],
    "screenshots": [
      "before_cancel",
      "after_cancel"
    ],
    "screenshot_count": 2,
    "individual_original_review_and_sha256_required": true,
    "fresh_own_environment_and_qualification_required": true,
    "qualification_pass_and_closeout_required": true,
    "separate_execution_authorization_required": true,
    "required_facts": [
      "viewport_relationships",
      "coordinate_transforms",
      "actual_gui_input_trace",
      "four_signal_counts",
      "ordered_signal_trace",
      "visible_before_down_up_next_frame_1_next_frame_2",
      "exit_request_count",
      "full_player_profile_before_after",
      "observer_connections_and_same_instances"
    ],
    "zero_exit_requests_and_profile_unchanged": true,
    "alternate_click_target_viewport_signal_emit_force_hide": false,
    "stop_on_any_failure": true,
    "same_task_repair_or_rerun": false,
    "only_complete_unique_responsibility_establishes": [
      "independently_verified",
      "semantic_reviewed"
    ],
    "product_independently_verified": false
  },
  "classification": {
    "inherited_from": "R67",
    "harness_defect": [
      "proven_wrong_injection_coordinate_or_viewport",
      "undelivered_input_with_product_occlusion_disabling_clipping_excluded"
    ],
    "product_defect": [
      "proven_product_inoperability_or_product_input_interception",
      "exact_cancel_chain_once_but_visible_at_original_endpoint"
    ],
    "unclassified": [
      "missing_observation",
      "conflicting_observation",
      "abnormal_counts",
      "environment_mismatch",
      "original_failure_not_reproduced"
    ],
    "zero_target_events_alone_insufficient": true,
    "same_dialog_and_button_instances_required": true,
    "distinct_delivery_and_non_delivery_evidence_predicates": true,
    "product_close_requires_exact_single_chain_and_original_endpoint_visible": true,
    "non_delivery_requires_complete_observation_and_positive_exclusion_evidence": true,
    "missing_observation_must_not_default_to_zero": true
  },
  "serial_boundary": {
    "task_order": [
      "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-01",
      "CH01-RETURN-EXIT-LOBBY-CANCEL-QUALIFICATION-VIEWPORT-SIGNAL-RECOVERY-CONTRACT-01",
      "CH01-RETURN-EXIT-LOBBY-CANCEL-QUALIFICATION-VIEWPORT-SIGNAL-HARDENING-IMPLEMENTATION-01",
      "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-RECOVERY-02",
      "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-ISOLATED-DIAGNOSTIC-RECOVERY-02"
    ],
    "tasks_strictly_serial": true,
    "separate_execution_submission_merge_and_closeout_authorizations_required": true,
    "automatic_successor_start": false,
    "usage_check_before_each_run": true,
    "task_usage_delta_pause_percentage_points": 10,
    "new_identity_does_not_reset_history": true,
    "full_product_matrix_runs": 0,
    "existing_product_outcomes_preserved": true,
    "d4a_stop_boundary_preserved": true,
    "no_full_matrix_eight_images_human_level_or_shared_core_conclusion": true
  }
}''')


def _revise_module(doc_root: Path) -> None:
    make_revision(
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0024.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0025.md",
        25,
        "> PUBLISHED（已发布）：R68资格视口与信号恢复合同；旧R67授权修订1已停止或取代，当前执行边界以末尾R68节为准。",
        r'''
## R68 Return/Exit（返回／退出）大厅取消观察器视口与信号资格恢复合同

### 生效范围与历史取代

本节为当前恢复路线；上文R67（第67版）四任务与授权修订1仅作历史，不再授权启动。其被动观察、同实例绑定、分类标准与鼠标操作语义继续继承，身份、资格夹具视口及信号事实输出按本节执行。旧修订与旧路线字节不变。
本发布父级固定R67，只新增`ENG-RUN-VALIDATION-001`（单局实现与验证合同）r25，其余33模块逐项继承。合同任务产品、验证器可执行行为、路线清单变化0，Godot（游戏引擎）运行0次。

- 前置资格任务`CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-01`已停止闭环；冷导入1次通过、验证器资格1次失败、Godot进程2个、诊断0、产品矩阵0、截图0、自动重试0。责任为`harness_defect`（验证器缺陷），失败原因为`cancel_signal_counts_invalid`。
- 前置任务的`implemented`（已实现）、`independently_verified`（独立验证）、`semantic_reviewed`（语义复审）及`accepted`（用户接受）全部未建立。缺失的四项分项信号计数不得事后推测。
- R66（第66版）原大厅取消责任仍为`unclassified`（未分类），累计失败、停止次数及旧证据永久保留。资格修订1永久禁止重跑；原R67诊断身份未消耗但已被R68修订2取代，不得继续启动。

### 两种视口路径

`ConfirmationDialog`（确认对话框）自身是独立视口。根视口的`Viewport.push_input()`（视口输入注入）不会把事件传播到嵌入式窗口，因此旧最低装载器不能以根视口证明目标按钮信号链。
资格夹具从按钮局部中心通过`target.get_global_transform_with_canvas() * (target.size / 2.0)`（按钮局部中心至所属视口变换）得到局部视口坐标，以`target.get_viewport()`（目标所属视口）执行`target_viewport.push_input(event, true)`。
正式大厅诊断继续保留原根视口、原`get_global_rect().get_center()`（原按钮中心计算）、一次移动→按下→释放和其后两个处理帧。不得把资格夹具的正确注入路径移植为正式诊断的补点；不得改点击位置、备用视口、直接发信号、强制隐藏或自动重试。

### 离线版本与可观测性

离线实现任务固定`CH01-RETURN-EXIT-LOBBY-CANCEL-QUALIFICATION-VIEWPORT-SIGNAL-HARDENING-IMPLEMENTATION-01`。新增v2（第二版）观察器、v2最低装载器、v2诊断消费者、受散列保护R68路线和确定性规格构造器。R67路线、旧观察器、旧最低装载器、旧诊断消费者、历史证据、产品、原20案例及共享`qualify_harness.py`（资格入口）保持字节不变；Godot运行0次。
v2诊断消费者是授权修订2唯一散列绑定执行入口；新增范围仅为接入v2只读观察、结果输出及R67既定分类分支。场景准备、打开确认、原按钮中心、根视口注入、单次移动→按下→释放、截图时点与随后两个处理帧保持原操作语义。旧消费者作为历史工件保留，不能宣称旧文件已经具备v2轨迹。不得在Python（编程语言）编排器中补写业务分类或伪造缺失观测。
观察器只连接信号并读取事实；不改焦点、鼠标过滤、窗口嵌入、布局或可见性。强类型有序信号轨迹记录事件序号、信号名、帧号、时间戳；分别记录`button_down`（按下）、`button_up`（释放）、`pressed`（按钮触发）与`canceled`（对话框取消）计数。轨迹保存实际发生顺序，不从计数或预期顺序合成。
最低装载器先真实注入一次固定外部点，再注入一次固定内部点；每次均为移动→按下→释放，禁止通过直接调用回调充当输入。在运行入口成功或失败退出前恰好输出一次`HARNESS_OBSERVER_FACTS:`（机器可读观察事实）；失败原因按具体计数、事件缺失、坐标错误、隐藏时序错误细分，不再使用单一联合错误。
离线回归覆盖目标视口、局部坐标、真实负向点击、事实输出、身份排他、重复占用、旧身份拒绝、散列漂移、路径逃逸、历史字节一致及零引擎启动。后续规格从自身规范证据根与真实前序结果派生，四字段身份、先完整验证后占用、唯一终态、完整执行工具散列和引擎参数置于`--`之后继续继承。

### 授权修订2真实资格

- 任务：`CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-RECOVERY-02`。
- 身份：`acceptance_target_id=return_exit_lobby_cancel_input_observer_runtime_qualification`；`authorization_revision=2`（授权修订2），显式继承修订1失败。
- 唯一链：规范证据根→冷导入最多1次→Harness Qualification（验证器资格）最多1次；诊断0、产品矩阵0、自动重试0，项目进程上限2，固定Godot 4.6.1与现有引擎身份锁。
- 外部点注入后四项信号全为0且对话框仍显示；内部点注入后四项各恰好1次。对话框点击前可见，释放调用栈结束前仍可见，随后处理帧内按官方延迟隐藏语义关闭。
- 无解析错误、脚本错误、验证器致命错误或泄漏；成功终点标记恰好一次。授权身份、环境结果、路线、源码与完整工具散列必须一致，改变运行编号不增加机会。
- 修订2资格任一失败立即停止整条路线，禁止授权修订3、新编号重跑或同任务修补。通过只建立观察器资格范围的独立验证，不建立正式大厅责任或返回／退出产品结论。闭环后另取诊断执行授权。

### 授权修订2单案例诊断

- 任务：`CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-ISOLATED-DIAGNOSTIC-RECOVERY-02`。
- 身份：`acceptance_target_id=return_exit_lobby_cancel_input_delivery_isolated_diagnostic`；`authorization_revision=2`。原修订1未消耗但已被取代。
- 自身证据根重新执行冷导入最多1次、资格最多1次、固定`dialog_input_diagnostic`（对话框输入诊断）最多1次；自动重试0、产品矩阵0，项目进程上限3，禁止复用资格任务结果。
- 固定`lobby_exit_cancel`（大厅退出取消）、1536×864、原按钮中心与根视口一次移动→按下→释放。保存点击前后两张真实原图，逐张复审并记录散列。
- 记录视口关系、坐标转换、真实输入轨迹、四项计数与有序信号、点击前／按下后／释放后／随后两处理帧共五时点可见性、退出请求数和完整PlayerProfile（玩家档案）前后投影。绑定同一对话框和按钮实例，节点释放后不再解引用。
- 责任继承R67：明确坐标或注入视口错误，或排除产品遮挡、禁用、裁剪后证明输入未送达，才归验证器缺陷；产品控件不可操作／被产品层截获，或完整取消链四项各一次但原终点仍显示，才归`product_defect`（产品缺陷）。
- 观测缺失、冲突、次数异常、环境不一致或故障未复现仍未分类；仅凭目标事件为0不能直接定责。只有完整且唯一责任才建立该诊断的独立验证与复审后的语义复审。任何分类均不建立返回／退出产品独立验证，不运行完整矩阵。
- v2分类器将“已送达取消链”与“未送达输入”分成独立证据条件：前者必须四信号各一、同实例且原终点仍显示；后者必须完整记录实际注入、目标可操作性和视口／坐标事实，取得排除产品遮挡、禁用、裁剪的正向证据后，才可结合目标事件及四信号为零定责。已直接证明注入视口或坐标错误时仍按R67规则处理。缺失信号记录不得默认为零，异常或相互冲突的计数仍未分类；未送达分支不得复用“四信号各一”的有效性条件。五个可见性时点必须由对应操作时点的只读采样建立，不能将目标信号未到达后的默认布尔值当作事实。

### 串行生命周期与技术依据

五个节点为停止任务收口→R68合同→离线实现→修订2资格→修订2诊断。每项独立工作树、单一写入者，分别取得执行、结果提交、仅快进合入及第二笔机械收口授权；前置未闭环不得启动后继。每次运行前核对账户用量，沿用任务增量10个百分点暂停门禁。
整条路线不证明完整20案例、8张双分辨率截图、正常速度真人关卡、D4A（第四阶段A切片）或共享验证执行核心整体通过；既有产品实现、语义复审、用户接受及D4A停止边界保持原证据范围。

依据：[Viewport（视口）4.6文档](https://docs.godotengine.org/en/4.6/classes/class_viewport.html#class-viewport-method-push-input)、[BaseButton（基础按钮）4.6.1源码](https://github.com/godotengine/godot/blob/4.6.1-stable/scene/gui/base_button.cpp)、[Dialogs（对话框）4.6.1源码](https://github.com/godotengine/godot/blob/4.6.1-stable/scene/gui/dialogs.cpp)。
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
        parent_modules["ENG-RUN-VALIDATION-001"], 25,
        "domains/eng/ENG-RUN-VALIDATION-001/r0025.md", repo,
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
                "scope": "大厅取消资格视口隔离、分项信号轨迹、修订2身份与停止边界",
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
        "return_exit_lobby_cancel_qualification_viewport_signal_recovery": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-lobby-cancel-qualification-viewport-signal-recovery-evidence.json"
    source_paths = {
        "review": "docs/reviews/ch01_return_exit_lobby_cancel_qualification_viewport_signal_recovery_contract_01/design_review.md",
        "user_approval": "docs/reviews/ch01_return_exit_lobby_cancel_qualification_viewport_signal_recovery_contract_01/user_approval.md",
        "architecture_review": "docs/reviews/ch01_return_exit_lobby_cancel_qualification_viewport_signal_recovery_contract_01/read_only_validation_architecture_review.md",
        "predecessor_task": "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-01/task.json",
        "predecessor_stop": "docs/validation/ch01_return_exit_lobby_cancel_input_observer_qualification_01/qualification_stop_summary.md"
    }
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_return_exit_lobby_cancel_qualification_viewport_signal_recovery_contract",
        **contract,
    }
    for label, relative in source_paths.items():
        evidence[f"{label}_path"] = relative
        evidence[f"{label}_sha256"] = digest(repo / relative)
    write_json(assets / evidence_name, evidence)

    fixed_names = {
        key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()
    }
    fixed_names["return_exit_lobby_cancel_qualification_viewport_signal_recovery_evidence"] = evidence_name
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

