#!/usr/bin/env python3
"""Build immutable R63 Return/Exit blocking-modal priority recovery release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R63-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-RECOVERY-01"
PARENT = "CH01-R62-RETURN-EXIT-HIT-TEST-RUNTIME-QUALIFICATION-RECOVERY-01"
CUTOVER_PARENT = "c2732d2049cdb0444143a957d2e3dbc3935fd99f"
TASK_ID = "CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-RECOVERY-CONTRACT-01"
REVIEW_ROOT = "docs/reviews/ch01_return_exit_blocking_modal_priority_recovery_contract_01"
REVIEW_REL = f"{REVIEW_ROOT}/design_review.md"
USER_APPROVAL_REL = f"{REVIEW_ROOT}/user_approval.md"
ARCH_REVIEW_REL = f"{REVIEW_ROOT}/read_only_validation_architecture_review.md"
DIAGNOSTIC_TASK_REL = "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-960-HIT-PATH-RECT-OBSERVER-ISOLATED-DIAGNOSTIC-01/task.json"
DIAGNOSTIC_SUMMARY_REL = "docs/validation/ch01_return_exit_960_hit_path_rect_observer_isolated_diagnostic_01/diagnostic_summary.md"
DIAGNOSTIC_REVIEW_REL = "docs/reviews/ch01_return_exit_960_hit_path_rect_observer_isolated_diagnostic_01/planning_review.md"
DIAGNOSTIC_RUN_ROOT = "docs/validation/ch01_return_exit_960_hit_path_rect_observer_isolated_diagnostic_01/runs/6c793cba3f43e4558855d80037927cd7b064f7ee2adec22531b25316ac891d5d/pause_return_cancel_960"
DIAGNOSTIC_RESULT_REL = f"{DIAGNOSTIC_RUN_ROOT}/result.json"
BEFORE_SCREENSHOT_REL = f"{DIAGNOSTIC_RUN_ROOT}/pause-return-before-click-960x540.png"
AFTER_SCREENSHOT_REL = f"{DIAGNOSTIC_RUN_ROOT}/pause-return-after-click-960x540.png"
CHANGED_MODULES = ["GD-RUN-FLOW-001", "GD-RESULTS-001", "ENG-ARCH-001", "ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_blocking_modal_priority_recovery_release.py",
    "tools/canonical_docs/test_return_exit_blocking_modal_priority_recovery_release.py",
    "tools/canonical_docs/test_return_exit_hit_test_runtime_qualification_recovery_release.py",
    "tools/canonical_docs/test_canonical_truth_validation_recovery_release.py",
    "tools/canonical_docs/test_dynamic_status_validator_decoupling_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/gd/GD-RUN-FLOW-001/r0007.md",
    "项目通用资料/正式文档/domains/gd/GD-RESULTS-001/r0004.md",
    "项目通用资料/正式文档/domains/eng/ENG-ARCH-001/r0010.md",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0020.md",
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
        raise RuntimeError("R63 contract change scope escaped allowlist: " + ", ".join(unexpected))


def blocking_modal_priority_recovery_contract() -> dict:
    return {
        "scope": {
            "batch": "return_exit_blocking_modal_priority_recovery_contract_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 30,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False,
        },
        "r62_product_defect_fact": {
            "task_id": "CH01-RETURN-EXIT-960-HIT-PATH-RECT-OBSERVER-ISOLATED-DIAGNOSTIC-01",
            "acceptance_target_id": "return_exit_pause_return_cancel_960_rect_hit_observer_isolated_diagnostic",
            "authorization_revision": 1,
            "cold_import_count": 1,
            "harness_qualification_count": 1,
            "hit_path_diagnostic_count": 1,
            "product_matrix_count": 0,
            "godot_project_process_count": 3,
            "automatic_retry_count": 0,
            "screenshot_count": 2,
            "fixed_case_id": "pause_return_cancel_960",
            "fixed_resolution": "960x540",
            "target_canvas_layer": 10,
            "occluding_canvas_layer": 12,
            "target_pressed_count": 0,
            "confirmation_visible": False,
            "responsibility": "product_defect",
            "classification_reason": "low_resolution_input_occlusion",
            "old_identity_rerun_allowed": False,
            "new_identity_resets_history": False,
            "return_exit_independently_verified": False,
        },
        "blocking_modal_contract": {
            "owned_by": "Ch01DemoScene",
            "canvas_layer_name": "Ch01BlockingModalHUD",
            "root_name": "RunBlockingModalRoot",
            "layer_order": {"gameplay_hud": 10, "hero_hud": 12, "blocking_modal": 30, "test_presentation": 80},
            "independent_validation_overlay_layers_remain_unmodified": True,
            "process_mode": "PROCESS_MODE_ALWAYS",
            "root_extent": "full_viewport",
            "root_mouse_filter": "MOUSE_FILTER_STOP",
            "backdrop": "transparent",
            "dark_overlay_allowed": False,
            "owned_surfaces": ["manual_pause_menu", "pause_restart_confirmation", "pause_return_confirmation", "victory_result", "defeat_result"],
            "visible_when": ["manual_pause", "victory", "defeat"],
            "hidden_when": ["loading", "normal_battle", "state_draft"],
            "blocking_contents_mutually_exclusive": True,
            "loading_overlay_must_release_input_before_run_ready": True,
            "lower_input_blocked_while_visible": True,
            "hero_hud_remains_visible": True,
            "hero_hud_hidden_as_fix": False,
            "hero_data_layout_or_layer_changed": False,
            "second_authoritative_pause_or_terminal_state_allowed": False,
        },
        "preserved_player_rules": {
            "pause_return_requires_confirmation": True,
            "pause_cancel_preserves_paused_scene": True,
            "victory_and_defeat_return_without_confirmation": True,
            "single_cleanup_entry_reused": True,
            "profile_projection_preserved": True,
            "reward_save_next_level_side_effects_allowed": False,
            "battle_exit_program_entry_allowed": False,
            "button_copy_or_click_coordinates_changed": False,
            "keyboard_or_controller_support_claimed": False,
            "formal_visual_acceptance_established": False,
        },
        "product_implementation_task": {
            "task_id": "CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-HARDENING-IMPLEMENTATION-01",
            "allowed_scope": ["ch01_blocking_modal_canvas", "transparent_full_viewport_input_blocker", "pause_and_result_reparenting", "offline_regressions"],
            "hero_hud_source_changed": False,
            "validation_consumer_changed": False,
            "godot_runs": 0,
            "required_outcomes": ["implemented", "semantic_reviewed"],
            "establishes_product_independently_verified": False,
        },
        "validation_route_task": {
            "task_id": "CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-VALIDATION-ROUTE-IMPLEMENTATION-01",
            "existing_twenty_case_consumer_preserved_byte_read_only": True,
            "new_focused_consumer_only": True,
            "godot_runs": 0,
            "focused_case_ids": [
                "pause_return_cancel_1536", "pause_return_cancel_960", "pause_modal_input_exclusive_960",
                "victory_result_return_1536", "victory_result_return_960",
                "defeat_result_return_1536", "defeat_result_return_960",
            ],
            "focused_screenshot_count": 6,
            "required_outcomes": ["implemented", "semantic_reviewed"],
        },
        "focused_validation_task": {
            "task_id": "CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-INDEPENDENT-VALIDATION-01",
            "acceptance_target_id": "return_exit_blocking_modal_priority_dual_viewport_recovery",
            "authorization_revision": 1,
            "stage_sequence": ["evidence_root", "cold_import", "harness_qualification", "blocking_modal_validation"],
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "focused_matrix_max": 1, "automatic_retries": 0, "godot_project_process_max": 9},
            "fixed_resolutions": ["1536x864", "960x540"],
            "fixed_case_count": 7,
            "fixed_screenshot_count": 6,
            "real_mouse_input_required": True,
            "must_prove_target_receives_overlap_click": True,
            "must_prove_hero_panel_does_not_receive_overlap_click": True,
            "must_prove_full_viewport_background_input_block": True,
            "each_modal_case_must_prove_lower_hud_hero_and_world_input_blocked": True,
            "must_prove_victory_and_defeat_return_at_both_resolutions": True,
            "establishes_blocking_modal_fix_only": True,
            "establishes_return_exit_product_independently_verified": False,
        },
        "full_product_validation_task": {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-BLOCKING-MODAL-PRODUCT-RECOVERY-01",
            "acceptance_target_id": "return_exit_first_version_blocking_modal_priority_product_recovery",
            "authorization_revision": 1,
            "stage_sequence": ["evidence_root", "cold_import", "harness_qualification", "product_validation"],
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "product_matrix_max": 1, "automatic_retries": 0, "godot_project_process_max": 22},
            "case_count": 20,
            "screenshot_count": 8,
            "focused_validation_evidence_reuse_allowed": False,
            "success_establishes_return_exit_independently_verified": True,
            "does_not_prove": ["natural_five_wave_victory", "natural_zero_hp_defeat", "normal_speed_human_full_run", "d4a", "shared_validation_core_overall_pass"],
        },
        "serial_and_conclusion_boundary": {
            "tasks_strictly_serial": True,
            "task_order": [
                TASK_ID,
                "CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-HARDENING-IMPLEMENTATION-01",
                "CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-VALIDATION-ROUTE-IMPLEMENTATION-01",
                "CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-INDEPENDENT-VALIDATION-01",
                "CH01-RETURN-EXIT-FIRST-VERSION-BLOCKING-MODAL-PRODUCT-RECOVERY-01",
            ],
            "separate_execution_submission_merge_and_closeout_authorizations_required": True,
            "focused_validation_must_close_before_full_matrix": True,
            "failure_stops_without_same_task_repair_or_rerun": True,
            "automatic_successor_start": False,
            "old_failure_history_preserved": True,
            "existing_implemented_semantic_reviewed_accepted_preserved": True,
            "shared_validation_core_overall_pass_established": False,
            "d4a_stop_boundary_preserved": True,
        },
    }


def _revise_modules(doc_root: Path) -> None:
    make_revision(
        doc_root / "domains/gd/GD-RUN-FLOW-001/r0006.md",
        doc_root / "domains/gd/GD-RUN-FLOW-001/r0007.md",
        7,
        "> PUBLISHED（已发布）：本修订继承既有单局流程，冻结手动暂停与胜负结算的统一阻断模态优先级、透明输入独占及双分辨率边界；旧修订保持不可变。",
        """
## R63 阻断模态输入优先级

- 手动暂停、Victory（胜利）和Defeat（失败）结算属于阻断型单局界面；显示期间必须高于普通HUD（抬头显示）、英雄界面和世界输入，并独占整个视口的鼠标输入。
- 阻断层必须覆盖全视口且保持透明，不新增暗幕或正式视觉风格。玩家仍可看见英雄界面，但英雄卡、技能、部署、塔、波次和底层暂停按钮都不得收到穿透输入。
- 手动暂停、Victory（胜利）与Defeat（失败）三类阻断内容互斥；Loading（加载）、正常战斗和`STATE_DRAFT`（状态选择阶段）下阻断根必须隐藏，层80加载遮罩须在单局就绪前释放输入。
- 暂停菜单、暂停重开确认和暂停返回确认共用手动暂停状态；胜负结算继续只读取既有终局状态。阻断层不得保存第二份暂停、终局或返回权威状态。
- 暂停返回仍需二次确认，取消后保持原暂停现场且零副作用；胜负结算返回仍不二次确认并复用唯一终止态清理入口。
- 1536×864与960×540必须保持相同输入优先级；不得通过隐藏英雄界面、移动冻结点击点或改变玩家规则规避遮挡。
""",
    )
    make_revision(
        doc_root / "domains/gd/GD-RESULTS-001/r0003.md",
        doc_root / "domains/gd/GD-RESULTS-001/r0004.md",
        4,
        "> PUBLISHED（已发布）：本修订继承既有胜负结算规则，冻结结算界面相对常驻英雄界面的输入与显示优先级；旧修订保持不可变。",
        """
## R63 结算界面阻断优先级

- Victory（胜利）与Defeat（失败）的标题、结算面板、重来和【返回大厅】入口必须位于统一阻断模态层；在1536×864和960×540均高于常驻英雄界面且可由真实鼠标到达。
- 结算显示期间，全视口透明输入阻断必须防止底层HUD（抬头显示）、英雄卡、技能、部署和世界接收鼠标；英雄界面可以继续可见，但不能遮挡或截获结算按钮输入。
- Victory（胜利）与Defeat（失败）内容互斥，并与手动暂停内容互斥；每个结算案例都必须证明底层普通HUD、英雄控件和世界输入没有响应。
- 本修订不改变星级、鼓励文案、重来、直接返回大厅、唯一清理、奖励、保存、下一关或玩家档案规则，也不建立正式视觉接受。
""",
    )
    make_revision(
        doc_root / "domains/eng/ENG-ARCH-001/r0009.md",
        doc_root / "domains/eng/ENG-ARCH-001/r0010.md",
        10,
        "> PUBLISHED（已发布）：本修订继承既有系统所有权，冻结第一章阻断模态画布、透明输入根及暂停／终局界面的单一场景所有权；旧修订保持不可变。",
        """
## 15. 第一章阻断模态所有权与层级

- `Ch01DemoScene`（第一章演示场景）唯一拥有`Ch01BlockingModalHUD`（第一章阻断模态画布）和`RunBlockingModalRoot`（单局阻断模态根）。界面节点不得复制暂停、胜负、返回或清理状态。
- 层级固定为普通HUD层10 < 英雄界面层12 < 阻断模态层30 < `TestPresentationLayer`（流程测试表现层）层80。阻断模态画布使用`PROCESS_MODE_ALWAYS`（始终处理模式）；全视口根使用`MOUSE_FILTER_STOP`（停止鼠标穿透）。既有独立验证叠加层保持原层级，不由本修订统一为层80。
- 根保持透明；不得以半透明暗幕、隐藏英雄界面、降低英雄画布层或修改点击坐标代替输入所有权修复。
- 手动暂停菜单及其确认、Victory（胜利）和Defeat（失败）标题与结算面板都是阻断模态根的子树。三类阻断内容必须互斥；根只从场景既有手动暂停和终局状态派生可见性，在Loading（加载）、正常战斗和`STATE_DRAFT`（状态选择阶段）下隐藏。层80加载遮罩必须在单局就绪前释放输入，不得与暂停或终局模态同时接收输入。
- 阻断模态显示时，子控件处理合法按钮输入，根消费其余视口输入；普通HUD、英雄界面与世界不得成为实际接收者。隐藏时根及其子树均不得影响正常输入。
""",
    )
    make_revision(
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0019.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0020.md",
        20,
        "> PUBLISHED（已发布）：本修订继承R62全部验证与停止边界，冻结阻断模态产品修复、专项双分辨率验证及后继完整矩阵路线；旧修订保持不可变。",
        """
## R63 Return/Exit 阻断模态输入优先级恢复合同

### R62责任结论

- `CH01-RETURN-EXIT-960-HIT-PATH-RECT-OBSERVER-ISOLATED-DIAGNOSTIC-01`已完成唯一1／1／1／0链：cold import（冷导入）1次、Harness Qualification（验证器资格）1次、`hit_path_diagnostic`（命中链诊断）1次、Product Validation（产品验证）0次；共3个Godot（游戏引擎）项目进程、2张960×540原图、自动重试0次。
- 原点击点位于画布层10的`PauseMenuReturnLobbyButton`有效矩形内，但画布层12的`HeroCardSlotPanel`实际收取唯一鼠标移动、按下与释放；目标按钮事件／信号为0，确认框始终不可见。责任唯一归为`product_defect`（产品缺陷），细分`low_resolution_input_occlusion`（低分辨率输入遮挡）。
- 旧诊断身份已消耗且不得重跑；新任务、工作树或验收目标不得清零全部累计停止历史。该诊断不建立Return/Exit产品`independently_verified`（独立验证）。

### 合同、实现与验证路线

- 阻断模态层级固定为普通HUD层10 < 英雄界面层12 < 阻断模态层30 < `TestPresentationLayer`（流程测试表现层）层80；透明全视口根使用始终处理和`MOUSE_FILTER_STOP`（停止鼠标穿透）。既有独立验证叠加层保持原层级。英雄界面继续可见，但不得接收模态区域或背景区域输入；Loading（加载）、正常战斗和`STATE_DRAFT`（状态选择阶段）下阻断根隐藏，暂停、胜利与失败内容互斥。
- 产品实现任务固定为`CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-HARDENING-IMPLEMENTATION-01`；只实现阻断模态画布、透明输入根、暂停／结算子树迁移及离线回归，英雄界面源文件和验证消费者不变，Godot运行0次。
- 验证路线实现任务固定为`CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-VALIDATION-ROUTE-IMPLEMENTATION-01`；既有20案例消费者保持字节只读，只新增七案例窄消费者、受散列保护路线和离线测试，Godot运行0次。

### 双分辨率专项验证

- 专项身份固定为`CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-INDEPENDENT-VALIDATION-01`、`acceptance_target_id=return_exit_blocking_modal_priority_dual_viewport_recovery`、`authorization_revision=1`。
- 唯一链为规范证据根→冷导入最多1次→资格最多1次→七案例`blocking_modal_validation`最多1次；自动重试0、Godot项目进程上限9个，固定1536×864与960×540以及6张暂停／胜利／失败原图。
- 必须以真实鼠标证明两个分辨率的暂停返回可打开确认、960×540重叠点不再到达英雄详情面板、模态外底层暂停按钮不能恢复战斗，以及胜负结算在两个分辨率均可直接返回大厅并完成唯一清理；七个案例都必须断言底层普通HUD、英雄控件和世界输入没有响应。
- 通过只建立阻断模态优先级修复的独立验证，不建立完整Return/Exit产品结论。

### 完整产品验证

- 完整恢复身份固定为`CH01-RETURN-EXIT-FIRST-VERSION-BLOCKING-MODAL-PRODUCT-RECOVERY-01`、`acceptance_target_id=return_exit_first_version_blocking_modal_priority_product_recovery`、`authorization_revision=1`。
- 专项任务闭环后才可另取授权执行自身的1／1／1／0链；原20案例、8张双分辨率原图、真实鼠标路径、自动重试0及Godot项目进程上限22个保持不变，不跨任务复用环境或资格结果。
- 成功只新增Return/Exit产品`independently_verified`；不证明自然五波胜利、主城归零失败、正常速度真人完整关卡、D4A（三选一玩家入口）或共享验证执行核心整体通过。

### 串行与发布范围

- R63合同、产品实现、验证路线实现、专项验证和完整产品验证严格串行；每项分别取得执行、结果提交、仅快进合入和机械收口授权。任一失败立即停止，不在同任务修补重跑。
- R63只新增`GD-RUN-FLOW-001` r7、`GD-RESULTS-001` r4、`ENG-ARCH-001` r10和本模块r20，其余30个模块逐项继承R62；产品与验证器行为变化0、Godot运行0次。
""",
    )


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    assert_contract_change_scope(repo)
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    _revise_modules(doc_root)

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    specs = {
        "GD-RUN-FLOW-001": (7, "domains/gd/GD-RUN-FLOW-001/r0007.md", "暂停与胜负结算阻断模态优先级", "玩家规则变化、正式视觉、键盘／手柄或产品实现"),
        "GD-RESULTS-001": (4, "domains/gd/GD-RESULTS-001/r0004.md", "胜负结算相对常驻界面的显示与输入优先级", "星级、奖励、保存、下一关或正式视觉变化"),
        "ENG-ARCH-001": (10, "domains/eng/ENG-ARCH-001/r0010.md", "第一章阻断模态画布、透明输入根与场景所有权", "第二权威状态、隐藏英雄界面或降低其层级"),
        "ENG-RUN-VALIDATION-001": (20, "domains/eng/ENG-RUN-VALIDATION-001/r0020.md", "R62产品缺陷事实、专项验证与完整恢复路线", "旧身份重跑、历史清零、同任务修补重跑或自动后继"),
    }
    replacements = {module_id: replacement(parent_modules[module_id], revision, path, repo) for module_id, (revision, path, _scope, _exclusions) in specs.items()}
    modules = [replacements.get(item["module_id"], dict(item)) for item in parent_manifest["modules"]]

    assets = releases / f"{RELEASE}-assets"
    if assets.exists():
        shutil.rmtree(assets)
    shutil.copytree(releases / f"{PARENT}-assets", assets)
    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    for index, item in enumerate(catalog["modules"]):
        if item["module_id"] in specs:
            _revision, _path, scope, exclusions = specs[item["module_id"]]
            catalog["modules"][index] = {**item, **replacements[item["module_id"]], "scope": scope, "exclusions": exclusions, "status": "published", "change_type": "semantic"}
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = blocking_modal_priority_recovery_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({"release_id": RELEASE, "parent_release_id": PARENT, "cutover_parent_commit": CUTOVER_PARENT, "module_count": 34, "changed_modules": CHANGED_MODULES, "unchanged_module_count": 30, "return_exit_blocking_modal_priority_recovery": contract})
    write_json(plan_path, plan)

    evidence_name = "return-exit-blocking-modal-priority-recovery-evidence.json"
    source_paths = {
        "review": REVIEW_REL,
        "user_approval": USER_APPROVAL_REL,
        "architecture_review": ARCH_REVIEW_REL,
        "r62_diagnostic_task": DIAGNOSTIC_TASK_REL,
        "r62_diagnostic_summary": DIAGNOSTIC_SUMMARY_REL,
        "r62_diagnostic_review": DIAGNOSTIC_REVIEW_REL,
        "r62_diagnostic_result": DIAGNOSTIC_RESULT_REL,
        "r62_before_screenshot": BEFORE_SCREENSHOT_REL,
        "r62_after_screenshot": AFTER_SCREENSHOT_REL,
    }
    evidence = {"schema_version": 1, "task_id": TASK_ID, "evidence_kind": "user_approved_return_exit_blocking_modal_priority_recovery_contract", **contract}
    for label, relative in source_paths.items():
        evidence[f"{label}_path"] = relative
        evidence[f"{label}_sha256"] = digest(repo / relative)
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["return_exit_blocking_modal_priority_recovery_evidence"] = evidence_name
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

