#!/usr/bin/env python3
"""Build immutable R67 Return/Exit lobby cancel input diagnostic release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R67-RETURN-EXIT-LOBBY-CANCEL-INPUT-DIAGNOSTIC-01"
PARENT = "CH01-R66-RETURN-EXIT-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-01"
CUTOVER_PARENT = "d528cb01e857699a8b6cb931c7358bbcca97de9b"
TASK_ID = "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-DIAGNOSTIC-CONTRACT-01"
REVIEW_ROOT = "docs/reviews/ch01_return_exit_lobby_cancel_input_diagnostic_contract_01"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_lobby_cancel_input_diagnostic_release.py",
    "tools/canonical_docs/test_return_exit_lobby_cancel_input_diagnostic_release.py",
    "tools/canonical_docs/test_return_exit_pre_spec_compatibility_product_recovery_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0024.md",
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
        raise RuntimeError("R67 contract change scope escaped allowlist: " + ", ".join(unexpected))


def lobby_cancel_diagnostic_contract() -> dict:
    return {
        "scope": {
            "batch": "return_exit_lobby_cancel_input_diagnostic_contract_only",
            "changed_modules": [
                "ENG-RUN-VALIDATION-001"
            ],
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "route_manifests_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False
        },
        "predecessor_stop": {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-02",
            "lifecycle_state": "已闭环",
            "result_commit": "7988bbd9e5208a5dd76f5a9984617e5e3be9327f",
            "mechanical_commit": "d528cb01e857699a8b6cb931c7358bbcca97de9b",
            "responsibility": "unclassified",
            "failure_code": "confirmation_dialog_cancel_delivery_or_product_close_unresolved",
            "cold_import_count": 1,
            "harness_qualification_count": 1,
            "product_matrix_count": 1,
            "godot_project_process_count": 20,
            "product_case_process_count": 18,
            "passed_case_count": 17,
            "failed_case_index": 18,
            "failed_case": "lobby_exit_cancel",
            "not_run_cases": [
                "lobby_exit_confirm",
                "battle_has_no_exit"
            ],
            "screenshot_count": 7,
            "expected_screenshot_count": 8,
            "automatic_retry_count": 0,
            "outcomes_established": [],
            "task_reopen_allowed": False,
            "run_id_rerun_allowed": False,
            "cumulative_history_preserved": True
        },
        "observer": {
            "interface": "dialog_input_facts(dialog: ConfirmationDialog, target: Button, injection_viewport: Viewport, injection_point: Vector2) -> Dictionary",
            "verification_only": True,
            "typed_parameters": True,
            "signals_and_read_only_facts_only": True,
            "forbidden_mutations": [
                "focus",
                "mouse_filter",
                "window_embedding",
                "layout",
                "visibility"
            ],
            "required_facts": [
                "root_and_dialog_viewports",
                "actual_embedding",
                "window_position_size_and_transforms",
                "button_local_rect_and_operability",
                "original_injection_point_and_target_space_point",
                "root_and_dialog_control_gui_input_traces",
                "button_down_up_pressed_counts",
                "dialog_canceled_count",
                "visible_before_down_up_and_next_two_process_frames",
                "exit_request_count",
                "complete_player_profile_before_after",
                "observer_connection_success",
                "event_sequence_timestamp_frame",
                "stable_object_callback_fields",
                "no_dereference_after_node_release"
            ],
            "cross_viewport_transform_required": True,
            "bind_observations_to_same_dialog_and_button_instances": True,
            "no_instance_replacement_or_scene_switch": True,
            "direct_cross_viewport_rect_comparison_forbidden": True,
            "zero_target_events_alone_not_classification": True
        },
        "route_implementation": {
            "task_id": "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-IMPLEMENTATION-01",
            "allowed_changes": [
                "dedicated_observer",
                "narrow_consumer",
                "runtime_qualification_loader",
                "hash_bound_route",
                "deterministic_spec_builder",
                "diagnostic_orchestrator",
                "necessary_authorization_schema_adapter",
                "offline_tests"
            ],
            "authorized_stages": [
                "environment_readiness",
                "harness_qualification",
                "dialog_input_diagnostic"
            ],
            "canonical_evidence_root_and_four_field_identity": True,
            "validate_before_stage_occupation": True,
            "unique_terminal_after_occupation": True,
            "all_executed_tools_hash_bound": True,
            "actual_spec_construction_roundtrip_prerequisite_and_result_validation": True,
            "fixture_forbids_engine_and_formal_evidence_root": True,
            "fixed_case": "lobby_exit_cancel",
            "viewport": [
                1536,
                864
            ],
            "original_scene_arrangement_open_screenshot_and_wait_preserved": True,
            "original_button_center_calculation": "get_global_rect().get_center()",
            "original_injection_viewport": "root",
            "mouse_sequence": [
                "motion",
                "press",
                "release"
            ],
            "mouse_sequence_count": 1,
            "post_click_process_frames": 2,
            "alternate_point_viewport_click_retry_forbidden": True,
            "product_old_consumer_twenty_case_manifest_old_routes_and_historical_evidence_byte_unchanged": True,
            "godot_runs": 0,
            "required_outcomes": [
                "implemented",
                "semantic_reviewed"
            ],
            "offline_negative_cases": [
                "wrong_coordinate_space",
                "missing_event_trace",
                "duplicate_signal",
                "premature_visibility_read",
                "wrong_identity",
                "duplicate_occupation",
                "old_identity_reuse",
                "tool_hash_drift",
                "path_escape",
                "non_fixed_case"
            ]
        },
        "qualification": {
            "task_id": "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-01",
            "acceptance_target_id": "return_exit_lobby_cancel_input_observer_runtime_qualification",
            "authorization_revision": 1,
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
            "existing_engine_identity_lock_required": True,
            "isolated_real_dialog_not_formal_lobby": True,
            "actual_observer_execution_not_preload": True,
            "required_assertions": [
                "known_position_and_scale_coordinate_conversion",
                "correct_click_delivery",
                "wrong_coordinate_miss",
                "canceled_signal_count",
                "deferred_hide_timeline"
            ],
            "parse_and_script_errors": 0,
            "success_endpoint_count": 1,
            "identity_environment_source_and_full_tool_hashes_equal": True,
            "fresh_own_evidence_required": True,
            "stop_on_any_failure": True,
            "same_task_repair_or_rerun": False,
            "proves_only": "observer_runtime_qualification"
        },
        "diagnostic": {
            "task_id": "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-ISOLATED-DIAGNOSTIC-01",
            "acceptance_target_id": "return_exit_lobby_cancel_input_delivery_isolated_diagnostic",
            "authorization_revision": 1,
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
            "engine_version": "4.6.1",
            "existing_engine_identity_lock_required": True,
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
            "individual_original_review_and_sha256_required": True,
            "fresh_own_environment_and_qualification_required": True,
            "qualification_must_close_first": True,
            "separate_execution_authorization_required": True,
            "stop_on_environment_qualification_identity_observation_capture_timeout_failure": True,
            "same_task_repair_or_rerun": False,
            "complete_profile_unchanged_and_zero_exit_requests_required": True,
            "only_complete_unique_responsibility_establishes": [
                "independently_verified",
                "semantic_reviewed"
            ],
            "product_independently_verified": False,
            "route_ends_after_diagnosis": True
        },
        "classification": {
            "harness_defect": [
                "proven_wrong_injection_coordinate_or_viewport",
                "undelivered_input_with_product_occlusion_disabling_clipping_excluded"
            ],
            "product_defect": [
                "proven_product_inoperability_or_product_input_interception",
                "valid_cancel_click_and_builtin_cancel_chain_but_visible_at_original_endpoint"
            ],
            "unclassified": [
                "missing_observation",
                "conflicting_observation",
                "abnormal_counts",
                "environment_mismatch",
                "original_failure_not_reproduced"
            ],
            "zero_target_events_alone_insufficient": True,
            "coordinate_geometry_alone_not_delivery_proof": True,
            "no_preassigned_responsibility": True,
            "product_close_failure_requires_same_instances_and_exact_signal_counts": {
                "button_down": 1, "button_up": 1, "pressed": 1, "canceled": 1
            },
            "instance_conflict_or_abnormal_signal_counts_remain_unclassified": True
        },
        "serial_boundary": {
            "task_order": [
                "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-DIAGNOSTIC-CONTRACT-01",
                "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-IMPLEMENTATION-01",
                "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-01",
                "CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-ISOLATED-DIAGNOSTIC-01"
            ],
            "tasks_strictly_serial": True,
            "separate_execution_submission_merge_and_closeout_authorizations_required": True,
            "new_identity_does_not_reset_history": True,
            "automatic_successor_start": False,
            "contract_establishes_product_result": False,
            "full_product_matrix_runs": 0,
            "d4a_stop_boundary_preserved": True,
            "existing_product_outcomes_preserved": True,
            "three_role_reviews_in_one_record": [
                "planning",
                "code",
                "management"
            ],
            "future_fix_or_full_matrix_requires_new_decision": True
        }
    }


def _revise_module(doc_root: Path) -> None:
    make_revision(
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0023.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0024.md",
        24,
        "> PUBLISHED（已发布）：本修订继承R66累计停止边界，冻结大厅取消输入只读观测、独立真实资格与固定单案例诊断；不授权产品修复或完整矩阵。",
        """
## R67 Return/Exit（返回／退出）大厅退出取消输入诊断合同

### 停止事实与范围

- 本修订仅新增`ENG-RUN-VALIDATION-001`（单局实现与验证合同）r24，其余33个模块逐项继承R66（第66版正式发布）。旧修订、历史路线和累计停止证据不变；新编号不清零历史。
- R66任务`CH01-RETURN-EXIT-FIRST-VERSION-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-02`已闭环：冷导入1次、验证器资格1次通过、完整产品矩阵1次、Godot（游戏引擎）项目进程20个；前17案例通过，第18个`lobby_exit_cancel`（大厅退出取消）失败，后2案例未运行；7张原图、自动重试0，四阶段成果均未建立。
- 责任仍为`unclassified`（未分类），失败编号`confirmation_dialog_cancel_delivery_or_product_close_unresolved`。现有证据不能唯一证明取消输入已送达，也不能唯一证明产品关闭行为错误。旧身份不得重跑或换运行编号重新占用。
- 本合同只改正式文档、发布工具、批准／复审证据、索引、当前指针和动态状态。产品、验证器可执行行为变化0，Godot运行0次。整条R67路线完整产品矩阵运行0次；既有20案例消费者、产品文件、案例清单及旧路线保持字节不变。

### 四项任务与两个执行身份

- 严格顺序：`CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-DIAGNOSTIC-CONTRACT-01`（合同发布）→`CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-IMPLEMENTATION-01`（离线观察器实现）→`CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-OBSERVER-QUALIFICATION-01`（独立真实资格）→`CH01-RETURN-EXIT-LOBBY-CANCEL-INPUT-ISOLATED-DIAGNOSTIC-01`（独立单案例诊断）。
- 资格身份固定为`acceptance_target_id=return_exit_lobby_cancel_input_observer_runtime_qualification`、`authorization_revision=1`（授权修订号1）；预算冷导入最多1、资格最多1、诊断0、产品矩阵0、自动重试0，引擎进程上限2。
- 诊断身份固定为`acceptance_target_id=return_exit_lobby_cancel_input_delivery_isolated_diagnostic`、`authorization_revision=1`；自身规范证据根重新执行冷导入最多1、资格最多1、`dialog_input_diagnostic`（对话框输入诊断）最多1，产品矩阵0、自动重试0，引擎进程上限3，不跨任务复用前序结果。
- 两项运行均使用固定Godot 4.6.1及现有引擎身份锁。所有引擎用户参数放在`--`后。每项独立工作树、单一写入者，前项闭环且另获执行授权才能启动下一项。

### 被动观察接口与事实

新增验证专用接口，不进入产品公开接口：

`dialog_input_facts(dialog: ConfirmationDialog, target: Button, injection_viewport: Viewport, injection_point: Vector2) -> Dictionary`

确认对话框属于`Window`（窗口）体系，不得当作`Control`（控件）调用。其中`ConfirmationDialog`（确认对话框）、`Button`（按钮）、`Viewport`（视口）与坐标参数均强类型。帮助器仅连接信号并读取事实，不修改焦点、输入过滤、窗口嵌入方式、控件布局或可见性。

必须记录根视口与对话框所属视口、实际嵌入状态、窗口位置／尺寸／变换、按钮局部矩形与可操作状态、原注入点及其在目标坐标系中的位置。坐标比较通过所属视口变换完成，不直接比较不同视口的矩形；几何命中不等于事件已送达。

必须记录根视口与对话框内部控件的实际`gui_input`（界面输入）轨迹；按钮按下、释放、`pressed`（触发）及对话框`canceled`（取消）信号次数。可见性按点击前、按下后、释放后、随后两个处理帧分别记录，并保留退出请求数及完整`PlayerProfile`（玩家档案）前后投影。全部观察绑定同一对话框与目标按钮实例，保留实例身份并核对期间无实例替换或场景切换，不得拼接不同实例的输入、信号或可见性。

观察连接成功情况、事件序号、时间戳、帧号均须记录；回调结果存于稳定对象字段，节点释放后不再解引用。任何必要观测缺失不得以默认零值或几何推断补齐。

### 原操作与离线贯通

- 专用窄消费者只复现`lobby_exit_cancel`（大厅退出取消），固定1536×864。保持旧消费者场景准备、打开确认框、截图、`get_global_rect().get_center()`（全局矩形中心）计算、根视口注入及等待两个处理帧的操作语义。
- 取消动作固定一次鼠标移动→按下→释放；不改点击位置、不尝试备用视口、不补点、不自动重试、不直接发信号或强制隐藏窗口。转换后的坐标仅用于观察，不回写原注入点。
- 新增专用帮助器、窄消费者、真实资格装载器、受散列保护路线与确定性规格构造器。授权链覆盖`environment_readiness`（环境就绪）、`harness_qualification`（验证器资格）及固定诊断阶段；规范证据根与任务／目标／修订／阶段四字段身份唯一占用，运行编号只作标签。
- 完整验证规格、身份、路径及前序证据后才占用阶段；占用后成功、失败、超时、异常均写唯一终态。执行工具和源码散列必须完整绑定；拒绝旧身份、错误阶段、重复占用、符号链接／路径逃逸及漂移。
- 离线实现必须实际贯通规格构造、序列化回读、前序证据绑定和诊断结果校验；模拟夹具不得启动引擎或占用正式证据根。只建立实现与复审结论，Godot运行0次。
- 离线反例覆盖错误坐标空间、缺失事件、信号重复、提前读取显示状态、错误身份、重复占用、旧身份复用、工具散列漂移、路径逃逸和非固定案例。原点击序列、产品、旧消费者、20案例清单与历史路线进行字节一致性检查。

### 真实资格与单案例证据

- 专用装载器必须实际创建独立测试对话框并调用观察器：已知位置和缩放下的坐标转换、正确点击送达、错误坐标未命中、取消信号计数及延迟隐藏记录均须断言。只预加载脚本不足以通过，不操作正式大厅；资格夹具的正反点击不授权诊断补点。
- 必须无`Parse Error`（解析错误）与`SCRIPT ERROR`（脚本错误），身份、环境、源码及完整工具散列一致，成功终点标记恰好一次。通过只证明观察器具备运行资格，不建立大厅故障责任。
- 单案例保持原取消操作，保存点击前、点击后两张1536×864真实视口原图，逐张检查并记录散列；同时要求完整玩家档案前后不变、退出请求0。原两个处理帧观察终点不能因延迟隐藏而擅自延后。
- 任一环境、资格、身份、必要观测、截图或超时失败立即停止，不在同一任务修补或重跑。路线在诊断结论及建议回传后结束。

### 唯一责任分类与结论

- `harness_defect`（验证器缺陷）：明确证明注入坐标或视口错误；或输入未送达且已排除产品遮挡、禁用与裁剪。仅凭目标事件为0不能直接定责。
- `product_defect`（产品缺陷）：明确证明产品控件不可操作或被产品层截获；或有效取消点击及内建取消链已触发，但原观察终点仍未关闭。后者必须证明同一对话框点击前可见、真实输入到达该目标按钮、该按钮按下／释放／触发及该对话框取消各恰好一次、期间无实例替换或场景切换，原随后两个处理帧后仍以同一可见性字段判定未关闭。实例绑定缺失／冲突、信号次数异常或场景切换均保持未分类并失败关闭。
- `unclassified`（未分类）：观测缺失、相互冲突、次数异常、环境不一致或原故障未复现。不得通过新编号、默认值或单一几何条件预设责任。
- 只有观测完整且责任唯一，才建立诊断的`independently_verified`（独立验证）及复审后的`semantic_reviewed`（语义复审）；这不建立完整返回／退出系统产品通过，不证明20案例、8张双分辨率原图、正常速度真人完整关卡、D4A（第四阶段A切片）或共享验证核心整体通过。既有产品实现、复审及接受结论沿原证据保留。
- 策划复审合同与结论，程序审查观察器和运行证据，管理复核授权与累计历史；三方意见进入同一评审记录。候选回传→复审→单独结果提交授权→单独仅快进合入授权→合入核验→单独第二笔机械收口授权，不合并授权，不自动启动后继修复或完整矩阵。

### 官方技术依据

`Viewport.push_input()`（视口输入注入）的坐标语义以[Godot 4.6视口文档](https://docs.godotengine.org/en/4.6/classes/class_viewport.html#class-viewport-method-push-input)为准；默认参数并不等于已经将任意控件坐标转换为所属视口坐标。内建取消处理安排延迟隐藏并发出取消信号，实际隐藏延后执行，依据[Godot 4.6.1取消处理源码](https://github.com/godotengine/godot/blob/4.6.1-stable/scene/gui/dialogs.cpp)。这两项技术依据指导观察，不预判本项目责任。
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
        parent_modules["ENG-RUN-VALIDATION-001"], 24,
        "domains/eng/ENG-RUN-VALIDATION-001/r0024.md", repo,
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
                "scope": "大厅取消输入被动观察、真实资格、固定单案例诊断及保守责任分类",
                "exclusions": "产品或旧消费者修改、旧身份重开、历史清零、自动后继及完整产品矩阵",
                "status": "published",
                "change_type": "semantic",
            }
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = lobby_cancel_diagnostic_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "return_exit_lobby_cancel_input_diagnostic": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-lobby-cancel-input-diagnostic-evidence.json"
    source_paths = {
        "review": "docs/reviews/ch01_return_exit_lobby_cancel_input_diagnostic_contract_01/design_review.md",
        "user_approval": "docs/reviews/ch01_return_exit_lobby_cancel_input_diagnostic_contract_01/user_approval.md",
        "architecture_review": "docs/reviews/ch01_return_exit_lobby_cancel_input_diagnostic_contract_01/read_only_validation_architecture_review.md",
        "predecessor_task": "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-02/task.json",
        "predecessor_stop": "docs/validation/ch01_return_exit_first_version_pre_spec_compatibility_product_recovery_02/product_validation_stop_report.md"
    }
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_return_exit_lobby_cancel_input_diagnostic_contract",
        **contract,
    }
    for label, relative in source_paths.items():
        evidence[f"{label}_path"] = relative
        evidence[f"{label}_sha256"] = digest(repo / relative)
    write_json(assets / evidence_name, evidence)

    fixed_names = {
        key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()
    }
    fixed_names["return_exit_lobby_cancel_input_diagnostic_evidence"] = evidence_name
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

