#!/usr/bin/env python3
"""Build immutable R59 Return/Exit pre-pause quiescence recovery release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R59-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-RECOVERY-01"
PARENT = "CH01-R58-RETURN-EXIT-PAUSE-CANCEL-ORACLE-RECOVERY-01"
CUTOVER_PARENT = "258bfa75d5fe7cdf9ea79d77432c51179a75dfc3"
TASK_ID = "CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-RECOVERY-CONTRACT-01"
REVIEW_ROOT = "docs/reviews/ch01_return_exit_pre_pause_quiescence_recovery_contract_01"
REVIEW_REL = f"{REVIEW_ROOT}/design_review.md"
USER_APPROVAL_REL = f"{REVIEW_ROOT}/user_approval.md"
ARCH_REVIEW_REL = f"{REVIEW_ROOT}/read_only_validation_architecture_review.md"
STOP_REPORT_REL = "docs/validation/ch01_return_exit_pause_cancel_oracle_isolated_diagnostic_01/diagnostic_stop_report.md"
FAILED_RESULT_REL = "docs/validation/ch01_return_exit_pause_cancel_oracle_isolated_diagnostic_01/runs/7f74e28aede658df81d9373de735084acf66152922677a9959c46ea3b525d6d7/pause_return_cancel/result.json"
STOP_TASK_REL = "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-ISOLATED-DIAGNOSTIC-01/task.json"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_pre_pause_quiescence_recovery_release.py",
    "tools/canonical_docs/test_return_exit_pre_pause_quiescence_recovery_release.py",
    "tools/canonical_docs/test_return_exit_pause_cancel_oracle_recovery_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0016.md",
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
        raise RuntimeError("R59 contract change scope escaped allowlist: " + ", ".join(unexpected))


def pre_pause_quiescence_recovery_contract() -> dict:
    complete_fields = [
        "return_to_lobby_requested", "runtime_initialized", "wave_in_progress", "current_wave_index",
        "enemy_count", "tower_count", "active_hero_count", "economy_balance",
        "economy_transaction_count", "game_paused", "lifecycle_generation", "scene_owned_timer_count",
        "minimum_feedback_tween_count", "active_dynamic_audio_player_count", "test_music_playing",
        "projectile_count", "impact_vfx_count", "registered_status_target_count", "registered_status_effect_count",
    ]
    return {
        "scope": {
            "batch": "return_exit_pre_pause_quiescence_recovery_contract_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False,
            "dynamic_truth_correction_included": True,
        },
        "r58_stop_fact": {
            "task_id": "CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-ISOLATED-DIAGNOSTIC-01",
            "acceptance_target_id": "return_exit_pause_cancel_oracle_isolated_diagnostic",
            "authorization_revision": 1,
            "failure_classification": "harness_defect",
            "failure_code": "pause_cancel_oracle_arrangement_samples_transient_process_always_test_audio_release_timers_before_quiescence",
            "cold_import_count": 1,
            "harness_qualification_count": 1,
            "oracle_diagnostic_count": 1,
            "product_matrix_count": 0,
            "godot_project_process_count": 3,
            "automatic_retry_count": 0,
            "screenshot_count": 1,
            "assertions_passed": 6,
            "assertions_failed": 1,
            "failed_assertion_id": "cancel_cleanup_unchanged",
            "complete_snapshot_field_count": 19,
            "only_changed_field": "scene_owned_timer_count",
            "before_value": 2,
            "after_value": 0,
            "transient_sources": ["loading_start", "loading_complete"],
            "transient_timer_seconds": 0.42,
            "transient_timer_process_mode": "PROCESS_MODE_ALWAYS",
            "establishes_product_failure": False,
            "outcomes_established": {"implemented": False, "independently_verified": False, "semantic_reviewed": False, "accepted": False},
            "r58_identity_rerun_allowed": False,
            "new_identity_resets_history": False,
            "cumulative_predecessor_history": [
                "original_acceptance_target_two_nonconvergences",
                "r56_successor_zero_run_stop",
                "r57_product_matrix_stop",
                "r58_isolated_diagnostic_stop",
            ],
            "r58_unrun_product_identity_disposition": "superseded_not_failed_not_consumed",
        },
        "pre_pause_quiescence_gate": {
            "uses_existing_product_snapshot_only": True,
            "new_product_interface_allowed": False,
            "product_code_or_player_rule_change_allowed": False,
            "fixed_delay_allowed": False,
            "timeout_milliseconds": 2000,
            "required_consecutive_process_frames": 2,
            "required_zero_fields": [
                "scene_owned_timer_count", "minimum_feedback_tween_count", "active_dynamic_audio_player_count",
            ],
            "required_stable_field": "lifecycle_generation",
            "save_initial_lifecycle_generation": True,
            "required_state": {
                "runtime_initialized": True,
                "game_paused": False,
                "return_to_lobby_requested": False,
                "wave_in_progress": False,
                "current_wave_index": -1,
            },
            "poll_each_process_frame": True,
            "entrance_immediate_sample_counts_as_stable_frame": False,
            "sample_only_after_distinct_await_process_frame": True,
            "nonzero_async_count_resets_stable_frame_count": True,
            "second_qualifying_sample_must_arrive_within_timeout": True,
            "per_frame_scene_instance_valid_required": True,
            "per_frame_run_ready_required": True,
            "per_frame_result_panels_hidden_required": True,
            "timeout_or_state_drift_fails_closed": True,
            "pause_click_after_failure_allowed": False,
            "arrangement_snapshot_may_replace_paused_baseline": False,
            "success_snapshot_is_second_qualifying_raw_snapshot": True,
            "timeout_classification": "harness_environment_arrangement_failure",
            "timeout_extension_or_same_identity_rerun_allowed": False,
        },
        "preserved_pause_cancel_oracle": {
            "required_order_after_quiescence": [
                "capture_full_player_profile_before_pause", "real_mouse_pause", "assert_paused",
                "capture_full_paused_cleanup_snapshot_before_confirmation", "open_return_confirmation",
                "assert_confirmation_visible", "capture_viewport_before_cancel", "real_mouse_cancel",
                "reacquire_confirmation_and_capture_full_cleanup_snapshot_after_cancel",
                "assert_still_paused_and_confirmation_closed", "assert_profile_unchanged",
                "assert_full_paused_cleanup_snapshot_deep_equal",
            ],
            "complete_snapshot_fields": complete_fields,
            "snapshot_field_count": 19,
            "snapshot_fields_may_be_removed_ignored_or_normalized": False,
            "full_snapshot_deep_exact_comparison_required": True,
            "required_assertion_id": "cancel_cleanup_unchanged",
            "real_mouse_path_required": True,
            "capture_before_cancel_required": True,
        },
        "implementation_task": {
            "task_id": "CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-HARNESS-IMPLEMENTATION-01",
            "allowed_scope": ["return_exit_consumer", "new_hash_protected_route", "spec_builders_and_runners", "offline_tests"],
            "internal_interface": "_wait_for_pause_cancel_arrangement_quiescence(run: Node) -> Dictionary",
            "required_result_fields": ["ready", "reason", "snapshot", "stable_frame_count", "elapsed_ms"],
            "product_files_changed": False,
            "godot_runs": 0,
            "formal_product_matrix_case_count_preserved": 20,
            "formal_product_matrix_screenshot_count_preserved": 8,
            "r58_route_preserved_read_only": True,
            "protected_route_allowed_identities": [
                {
                    "task_id": "CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-ISOLATED-DIAGNOSTIC-01",
                    "acceptance_target_id": "return_exit_pre_pause_quiescence_oracle_isolated_diagnostic",
                    "authorization_revision": 1,
                    "stage": "oracle_diagnostic",
                },
                {
                    "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-PRE-PAUSE-QUIESCENCE-PRODUCT-RECOVERY-01",
                    "acceptance_target_id": "return_exit_first_version_pre_pause_quiescence_product_recovery",
                    "authorization_revision": 1,
                    "stage": "product_validation",
                },
            ],
            "old_identity_or_cross_stage_reuse_rejected": True,
        },
        "isolated_diagnostic_task": {
            "task_id": "CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-ISOLATED-DIAGNOSTIC-01",
            "acceptance_target_id": "return_exit_pre_pause_quiescence_oracle_isolated_diagnostic",
            "authorization_revision": 1,
            "stage": "oracle_diagnostic",
            "fixed_case_id": "pause_return_cancel",
            "fixed_resolution": "1536x864",
            "fixed_screenshot": "pause-return-confirmation-1536x864.png",
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "oracle_diagnostic_max": 1, "automatic_retries": 0, "godot_project_process_max": 3},
            "stage_sequence": ["evidence_root", "cold_import", "harness_qualification", "oracle_diagnostic"],
            "establishes_oracle_trust_only": True,
            "establishes_return_exit_product_conclusion": False,
            "cross_task_evidence_reuse_allowed": False,
            "stop_for_user_decision_after_closeout": True,
        },
        "full_product_task": {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-PRE-PAUSE-QUIESCENCE-PRODUCT-RECOVERY-01",
            "acceptance_target_id": "return_exit_first_version_pre_pause_quiescence_product_recovery",
            "authorization_revision": 1,
            "explicit_successor_preserves_all_predecessor_history": True,
            "requires_closed_successful_isolated_diagnostic": True,
            "cross_task_environment_or_qualification_reuse_allowed": False,
            "predecessor_case_passes_reusable_or_resumable": False,
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "product_matrix_max": 1, "product_matrix_case_count": 20, "expected_screenshot_count": 8, "automatic_retries": 0, "godot_project_process_max": 22},
            "stage_sequence": ["evidence_root", "cold_import", "harness_qualification", "product_validation"],
            "failure_stops_without_same_task_repair_or_rerun": True,
            "success_establishes": ["return_exit_independently_verified"],
        },
        "serial_and_conclusion_boundary": {
            "tasks_strictly_serial": True,
            "separate_execution_submission_merge_and_closeout_authorizations_required": True,
            "automatic_next_task_start": False,
            "old_failure_history_preserved": True,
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
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0015.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0016.md",
        16,
        "> PUBLISHED（已发布）：本修订继承R58全部验证与停止边界，冻结用户批准的暂停前条件式静止门禁、新后继身份与动态事实纠偏；旧修订保持不可变。",
        """
## R59 Return/Exit 暂停前条件式静止门禁恢复合同

### R58停止事实与根因

- `CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-ISOLATED-DIAGNOSTIC-01`按1／1／1／0唯一预算运行：cold import（冷导入）1次、Harness Qualification（验证器资格）1次、固定`pause_return_cancel`诊断1次、完整Product Validation（产品验证）0次，共3个Godot（游戏引擎）项目进程、自动重试0次、截图1张。
- 7项断言中6项通过，唯一失败`cancel_cleanup_unchanged`的完整19字段只有`scene_owned_timer_count`从2变为0。两个对象是`loading_start`与`loading_complete`流程测试音效的0.42秒`PROCESS_MODE_ALWAYS`（始终处理模式）释放计时器；失败分类固定为`harness_defect`（验证器缺陷），不证明产品失败。
- 结构化失败码固定为`pause_cancel_oracle_arrangement_samples_transient_process_always_test_audio_release_timers_before_quiescence`。R58诊断身份不得重跑，新身份不得清零原目标两次未收敛、R56零运行停止、R57矩阵停止与R58隔离诊断停止的累计历史。R58未运行的产品身份由R59路线取代，但不得记为失败或已消耗。Return/Exit（返回／退出）既有`implemented`（已实现）、`semantic_reviewed`（语义复审）和`accepted`（用户接受）保持有效，`independently_verified`（独立验证）仍未建立。

### 暂停前条件式静止门禁

- 消费者取得单局就绪后、点击暂停前，先保存初始`lifecycle_generation`，然后每次必须先`await process_frame`（等待处理帧），再直接读取一次真实完整`get_run_cleanup_snapshot()`（单局清理快照）；函数入口的即时读取不得计入稳定帧。只有两个彼此独立的处理帧中，`scene_owned_timer_count`、`minimum_feedback_tween_count`和`active_dynamic_audio_player_count`连续两个处理帧均为0，才可继续；任一计数非0必须把连续计数重置为0。
- 每帧必须确认场景实例仍有效、单局仍就绪、`runtime_initialized=true`、`game_paused=false`、`return_to_lobby_requested=false`、`wave_in_progress=false`、`current_wave_index=-1`、胜利与失败结算层均不可见，且`lifecycle_generation`与入口保存值不变。场景释放、任一条件漂移或第二个合格采样未在2秒内到达时失败关闭，且不得点击暂停。
- 成功返回的`snapshot`必须是第二个合格处理帧的完整原始快照，仅作为案例安排证据；它不能替代暂停后的权威基线。超时按验证器／环境安排失败分类，禁止延长时限、现场修补或重跑同一身份。
- 禁止固定0.5秒或其它固定延时，禁止新增产品测试接口、修改产品计时器／测试音效时长或玩家规则。静止门禁只安排案例起点，不是暂停后的权威基线，也不能替代后续业务断言。

### R58零副作用标准继续有效

- 静止成立后唯一顺序保持为：暂停前保存完整`PlayerProfile`（玩家档案）→真实鼠标点击暂停→断言暂停→确认框打开前保存完整19字段暂停态基线→打开返回确认→断言可见→保存1536×864原图→真实鼠标取消→重新查找确认框并保存第二份完整快照→断言仍暂停、确认框关闭、档案不变及完整快照深度精确相等。
- 完整19字段集合、`cancel_cleanup_unchanged`断言、真实鼠标路径和截图失败停止全部保持R58原合同。禁止删除、忽略、白名单化、归一化或散列替代任何字段，尤其不得忽略计时器、动态音频或`game_paused`。

### 后继任务与新身份

- 离线实现任务固定为`CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-HARNESS-IMPLEMENTATION-01`。新增内部接口`_wait_for_pause_cancel_arrangement_quiescence(run: Node) -> Dictionary`，返回`ready`、`reason`、`snapshot`、`stable_frame_count`和`elapsed_ms`；只允许修改消费者、新受散列保护路线、规格／编排和离线测试，产品文件变化0、Godot运行0次。
- 隔离诊断任务固定为`CH01-RETURN-EXIT-PRE-PAUSE-QUIESCENCE-ISOLATED-DIAGNOSTIC-01`、`acceptance_target_id=return_exit_pre_pause_quiescence_oracle_isolated_diagnostic`、`authorization_revision=1`。唯一阶段顺序为规范证据根→cold import→Harness Qualification→`oracle_diagnostic`；预算为cold import最多1次、资格最多1次、固定1536×864诊断最多1次、自动重试0次、Godot项目进程上限3个。通过只建立判定器可信，闭环后停止等待用户决定。
- 完整产品任务固定为`CH01-RETURN-EXIT-FIRST-VERSION-PRE-PAUSE-QUIESCENCE-PRODUCT-RECOVERY-01`、`acceptance_target_id=return_exit_first_version_pre_pause_quiescence_product_recovery`、`authorization_revision=1`。只有隔离诊断成功闭环并另取授权后才能启动；不得跨任务复用环境或资格结果，唯一阶段顺序为规范证据根→cold import→Harness Qualification→Product Validation，必须重新执行1／1／1／0链、原顺序20案例和8张原图，Godot项目进程上限22个。
- R58受散列保护路线保持只读。R59新路线必须拒绝所有旧身份、跨阶段申请、重复占用、散列漂移和跨任务证据复用。任一失败立即停止，不得同任务修补重跑。

### 发布与结论边界

- R59只新增本模块r16，其余33个模块逐项继承R58；Godot产品文件变化、验证器可执行行为变化和Godot运行次数均为0。
- 四项任务严格串行，每项分别取得执行、结果提交、仅快进合入和机械收口授权；不得自动启动下一项。
- 本发布不建立Return/Exit独立验证、共享验证执行核心整体PASS（通过）、正常速度真人完整关卡或D4A产品成果。
""",
    )

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    revision_path = "domains/eng/ENG-RUN-VALIDATION-001/r0016.md"
    replacements = {"ENG-RUN-VALIDATION-001": replacement(parent_modules["ENG-RUN-VALIDATION-001"], 16, revision_path, repo)}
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
                "scope": "Return/Exit暂停前条件式静止门禁、隔离诊断与完整产品恢复",
                "exclusions": "固定延时、字段降级、旧身份重跑、产品修改、Godot运行或后继自动启动",
                "status": "published",
                "change_type": "semantic",
            }
            break
    else:
        raise RuntimeError("ENG-RUN-VALIDATION-001 missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = pre_pause_quiescence_recovery_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "return_exit_pre_pause_quiescence_recovery": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-pre-pause-quiescence-recovery-evidence.json"
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_return_exit_pre_pause_quiescence_recovery_contract",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        "user_approval_path": USER_APPROVAL_REL,
        "user_approval_sha256": digest(repo / USER_APPROVAL_REL),
        "architecture_review_path": ARCH_REVIEW_REL,
        "architecture_review_sha256": digest(repo / ARCH_REVIEW_REL),
        "r58_stop_report_path": STOP_REPORT_REL,
        "r58_stop_report_sha256": digest(repo / STOP_REPORT_REL),
        "r58_failed_result_path": FAILED_RESULT_REL,
        "r58_failed_result_sha256": digest(repo / FAILED_RESULT_REL),
        "r58_stop_task_path": STOP_TASK_REL,
        "r58_stop_task_sha256": digest(repo / STOP_TASK_REL),
        **contract,
    }
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["return_exit_pre_pause_quiescence_recovery_evidence"] = evidence_name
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

