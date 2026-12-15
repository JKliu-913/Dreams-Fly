#!/usr/bin/env python3
"""Build immutable R58 Return/Exit pause-cancel oracle recovery contract release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R58-RETURN-EXIT-PAUSE-CANCEL-ORACLE-RECOVERY-01"
PARENT = "CH01-R57-RETURN-EXIT-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01"
CUTOVER_PARENT = "e974082253866f96e6659b8c5644badb98858838"
TASK_ID = "CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-RECOVERY-CONTRACT-01"
REVIEW_REL = "docs/reviews/ch01_return_exit_pause_cancel_oracle_recovery_contract_01/design_review.md"
USER_APPROVAL_REL = "docs/reviews/ch01_return_exit_pause_cancel_oracle_recovery_contract_01/user_approval.md"
ARCH_REVIEW_REL = "docs/reviews/ch01_return_exit_pause_cancel_oracle_recovery_contract_01/read_only_validation_architecture_review.md"
STOP_REPORT_REL = "docs/validation/ch01_return_exit_first_version_authorized_qualification_capture_recovery_01/product_validation_stop_report.md"
FAILED_RESULT_REL = "docs/validation/ch01_return_exit_first_version_authorized_qualification_capture_recovery_01/runs/866967a6d6e9ec4489a73cdc23dd2d45ddaf31f6ed6974bde7a9017b423d5a51/pause_return_cancel/result.json"
STOP_TASK_REL = "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01/task.json"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_pause_cancel_oracle_recovery_release.py",
    "tools/canonical_docs/test_return_exit_pause_cancel_oracle_recovery_release.py",
    "tools/canonical_docs/test_return_exit_authorized_qualification_capture_recovery_release.py",
    "tools/canonical_docs/test_return_exit_product_matrix_authorized_layout_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0015.md",
    f"项目通用资料/正式文档/releases/{RELEASE}.json",
    "项目通用资料/正式文档/releases/CURRENT",
    "项目通用资料/正式文档/releases/release-index.json",
    "项目通用资料/项目记忆/当前状态.md",
    "项目通用资料/项目记忆/待办.md",
    "项目通用资料/项目记忆/执行回传记录.md",
    "项目通用资料/项目记忆/任务生命周期/active-index.json",
}
ALLOWED_CHANGED_PREFIXES = (
    "docs/reviews/ch01_return_exit_pause_cancel_oracle_recovery_contract_01/",
    f"项目通用资料/正式文档/releases/{RELEASE}-assets/",
    "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-RECOVERY-CONTRACT-01/",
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
        raise RuntimeError("R58 contract change scope escaped allowlist: " + ", ".join(unexpected))


def pause_cancel_oracle_recovery_contract() -> dict:
    return {
        "scope": {
            "batch": "return_exit_pause_cancel_oracle_recovery_contract_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False,
            "contract_change_scope_guard_passed": True,
        },
        "r57_stop_fact": {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01",
            "acceptance_target_id": "return_exit_first_version_authorized_qualification_capture_product_recovery",
            "authorization_revision": 1,
            "failure_classification": "harness_defect",
            "failure_code": "pause_cancel_cleanup_oracle_compares_pre_pause_snapshot_against_intentionally_paused_state",
            "cold_import_count": 1,
            "harness_qualification_count": 1,
            "product_matrix_count": 1,
            "godot_project_process_count": 13,
            "product_cases_passed": 10,
            "failed_case_id": "pause_return_cancel",
            "product_cases_failed": 1,
            "product_cases_not_run": 9,
            "automatic_retry_count": 0,
            "screenshot_count": 1,
            "failed_assertion_id": "cancel_cleanup_unchanged",
            "outcomes_established": {"implemented": False, "independently_verified": False, "semantic_reviewed": False, "accepted": False},
            "return_exit_existing_implemented_semantic_reviewed_accepted_preserved": True,
            "return_exit_independently_verified": False,
            "cumulative_history": {
                "original_target_non_convergence_count": 2,
                "r56_successor_zero_run_stop_count": 1,
                "r57_successor_matrix_stop_count": 1,
            },
            "r57_identity_rerun_allowed": False,
            "new_identity_resets_history": False,
        },
        "pause_cancel_oracle": {
            "required_order": [
                "capture_full_player_profile_before_pause",
                "real_mouse_pause",
                "assert_paused",
                "capture_full_paused_cleanup_snapshot_before_confirmation",
                "open_return_confirmation",
                "assert_confirmation_visible",
                "capture_viewport_before_cancel",
                "real_mouse_cancel",
                "reacquire_confirmation_and_capture_full_cleanup_snapshot_after_cancel",
                "assert_still_paused_and_confirmation_closed",
                "assert_profile_unchanged",
                "assert_full_paused_cleanup_snapshot_deep_equal",
            ],
            "profile_baseline_must_be_before_pause": True,
            "baseline_must_be_after_pause": True,
            "baseline_must_be_before_confirmation": True,
            "complete_snapshot_fields": [
                "return_to_lobby_requested",
                "runtime_initialized",
                "wave_in_progress",
                "current_wave_index",
                "enemy_count",
                "tower_count",
                "active_hero_count",
                "economy_balance",
                "economy_transaction_count",
                "game_paused",
                "lifecycle_generation",
                "scene_owned_timer_count",
                "minimum_feedback_tween_count",
                "active_dynamic_audio_player_count",
                "test_music_playing",
                "projectile_count",
                "impact_vfx_count",
                "registered_status_target_count",
                "registered_status_effect_count",
            ],
            "snapshot_sources": ["direct_get_run_cleanup_snapshot_before_confirmation", "direct_get_run_cleanup_snapshot_after_cancel"],
            "snapshot_fields_may_be_removed": False,
            "snapshot_fields_may_be_popped_overwritten_normalized_or_reconstructed": False,
            "field_allowlist_comparison_allowed": False,
            "projected_cleanup_summary_allowed": False,
            "json_string_or_hash_substitute_allowed": False,
            "timer_or_audio_fields_may_be_ignored": False,
            "full_snapshot_deep_exact_comparison_required": True,
            "required_assertion_id": "cancel_cleanup_unchanged",
            "required_assertion_actual_and_expected_are_complete_snapshots": True,
            "independent_runner_checks_assertion_id_field_set_and_value_equality": True,
            "product_code_or_player_rule_change_allowed": False,
        },
        "implementation_task": {
            "task_id": "CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-HARDENING-IMPLEMENTATION-01",
            "allowed_scope": ["return_exit_consumer", "hash_protected_route", "oracle_diagnostic_spec_and_runner", "offline_tests"],
            "product_files_changed": False,
            "godot_runs": 0,
            "formal_product_matrix_case_count_preserved": 20,
            "formal_product_matrix_screenshot_count_preserved": 8,
            "protected_route_allowed_identities": [
                {
                    "task_id": "CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-ISOLATED-DIAGNOSTIC-01",
                    "acceptance_target_id": "return_exit_pause_cancel_oracle_isolated_diagnostic",
                    "authorization_revision": 1,
                    "stage": "oracle_diagnostic",
                },
                {
                    "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-PAUSE-CANCEL-ORACLE-PRODUCT-RECOVERY-01",
                    "acceptance_target_id": "return_exit_first_version_pause_cancel_oracle_hardened_product_recovery",
                    "authorization_revision": 1,
                    "stage": "product_validation",
                },
            ],
            "rejected_identity_or_reuse": [
                "r57_task_target_or_revision_any_new_stage",
                "old_target_authorization_revision_3",
                "same_identity_changed_run_id_worktree_output_or_tool_name",
                "diagnostic_task_product_validation_stage",
                "product_task_oracle_diagnostic_stage",
                "cross_task_environment_qualification_or_stage_record_reuse",
            ],
            "four_field_authorization_and_evidence_root_identity_required": True,
        },
        "isolated_diagnostic_task": {
            "task_id": "CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-ISOLATED-DIAGNOSTIC-01",
            "acceptance_target_id": "return_exit_pause_cancel_oracle_isolated_diagnostic",
            "authorization_revision": 1,
            "stage": "oracle_diagnostic",
            "fixed_case_id": "pause_return_cancel",
            "fixed_resolution": "1536x864",
            "fixed_screenshot": "pause-return-confirmation-1536x864.png",
            "arbitrary_case_selection_allowed": False,
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "oracle_diagnostic_max": 1, "automatic_retries": 0, "godot_project_process_max": 3},
            "establishes_oracle_trust_only": True,
            "establishes_return_exit_product_conclusion": False,
            "diagnostic_evidence_reusable_by_product_task": False,
            "does_not_prove": ["960x540", "result_return", "lobby_exit", "two_cycle_cleanup", "twenty_case_matrix"],
            "stop_for_user_decision_after_closeout": True,
        },
        "full_product_task": {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-PAUSE-CANCEL-ORACLE-PRODUCT-RECOVERY-01",
            "acceptance_target_id": "return_exit_first_version_pause_cancel_oracle_hardened_product_recovery",
            "authorization_revision": 1,
            "explicit_successor_of_r57_target": True,
            "requires_closed_successful_isolated_diagnostic": True,
            "cross_task_environment_or_qualification_reuse_allowed": False,
            "r57_first_ten_passes_reusable_or_resumable": False,
            "budget": {"cold_import_max": 1, "harness_qualification_max": 1, "product_matrix_max": 1, "product_matrix_case_count": 20, "expected_screenshot_count": 8, "automatic_retries": 0, "godot_project_process_max": 22},
            "failure_stops_without_same_task_repair_or_rerun": True,
            "success_establishes": ["return_exit_independently_verified"],
        },
        "serial_and_conclusion_boundary": {
            "tasks_strictly_serial": True,
            "separate_lifecycle_authorizations_required": True,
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
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0014.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0015.md",
        15,
        "> PUBLISHED（已发布）：本修订继承R57全部验证与停止边界，冻结用户批准的暂停取消判定时序、隔离诊断和后续完整矩阵恢复路线；旧修订保持不可变。",
        """
## R58 Return/Exit 暂停取消判定器恢复合同

### R57停止事实与历史保留

- `task_id=CH01-RETURN-EXIT-FIRST-VERSION-AUTHORIZED-QUALIFICATION-CAPTURE-RECOVERY-01`、`acceptance_target_id=return_exit_first_version_authorized_qualification_capture_product_recovery`、`authorization_revision=1`已执行cold import（冷导入）1次、Harness Qualification（验证器资格）1次和Product Validation（产品验证）矩阵1次，共13个Godot（游戏引擎）项目进程、自动重试0次、截图1张。
- 产品矩阵前10个案例通过，第11个`pause_return_cancel`失败，后9个案例未运行。该案例6项断言中5项通过，唯一失败为`cancel_cleanup_unchanged`。
- 失败分类固定为`harness_defect`（验证器缺陷），子原因为`pause_cancel_cleanup_oracle_compares_pre_pause_snapshot_against_intentionally_paused_state`。该停止不证明Return/Exit（返回／退出）产品缺陷，R57任务自身四阶段均未建立；Return/Exit既有`implemented`（已实现）、`semantic_reviewed`（已语义复审）与`accepted`（用户接受）继续有效，只有`independently_verified`（独立验证）仍未建立。
- R57授权身份不得重跑；新任务、验收目标、工作树、授权修订号或`run_id`（运行编号）不得解释为清零原目标两次未收敛、R56后继目标一次零运行停止或R57后继目标一次矩阵停止事实。

### 暂停取消权威观察时序

- `pause_return_cancel`必须按唯一不可交换顺序执行：暂停输入前保存完整`PlayerProfile`（玩家档案）→真实鼠标点击暂停→断言`is_game_paused()==true`→在返回确认尚未打开时直接调用完整`get_run_cleanup_snapshot()`（单局清理快照）并保存`paused_cleanup_before_confirmation`→真实鼠标打开返回确认→断言确认框存在且可见→保存1536×864原图且截图失败时不得继续→真实鼠标点击取消→重新查找确认框并再次直接取得完整清理快照→同时断言仍暂停、确认框关闭、暂停前档案不变且两份完整快照深度精确相等。未进入暂停时不得取得暂停态基线。
- 完整快照字段恰好冻结为：`return_to_lobby_requested`、`runtime_initialized`、`wave_in_progress`、`current_wave_index`、`enemy_count`、`tower_count`、`active_hero_count`、`economy_balance`、`economy_transaction_count`、`game_paused`、`lifecycle_generation`、`scene_owned_timer_count`、`minimum_feedback_tween_count`、`active_dynamic_audio_player_count`、`test_music_playing`、`projectile_count`、`impact_vfx_count`、`registered_status_target_count`、`registered_status_effect_count`。
- `cancel_cleanup_unchanged.actual`与`.expected`必须保留上述两次直接调用产生的完整字典；独立编排器必须核对断言编号、两边字段集合恰好为19项且值深度相等。禁止删除、弹出、覆盖、归一化或重构字段，禁止字段白名单、清理投影、自建摘要、JSON往返、字符串摘要或散列替代，尤其不得忽略`game_paused`、计时器或音频字段；不得修改产品代码和玩家规则来迁就验证器。

### 离线实现与隔离诊断

- 离线实现任务固定为`CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-HARDENING-IMPLEMENTATION-01`，只允许修改Return/Exit验证消费者、受散列保护路线、固定隔离诊断规格／编排和离线测试；产品文件变化0、Godot运行0次。
- R58受散列保护路线只列出本节两个新任务的四字段授权身份。它必须共同通过路线白名单、规范证据根身份和四字段授权键拒绝R57任务／目标／修订号的任何新阶段、原目标`authorization_revision=3`、同一身份更换`run_id`／工作树／输出目录／工具名、诊断任务申请`product_validation`、产品任务申请`oracle_diagnostic`及任何跨任务环境／资格／阶段记录复用。
- 隔离诊断任务固定为`CH01-RETURN-EXIT-PAUSE-CANCEL-ORACLE-ISOLATED-DIAGNOSTIC-01`、`acceptance_target_id=return_exit_pause_cancel_oracle_isolated_diagnostic`、`authorization_revision=1`、`stage=oracle_diagnostic`。
- `oracle_diagnostic`只允许`pause_return_cancel`、1536×864和`pause-return-confirmation-1536x864.png`，不得接受任意案例、分辨率、截图或可配置缩小矩阵。预算为cold import最多1次、资格最多1次、诊断最多1次、自动重试0次、Godot项目进程上限3个。
- 隔离诊断通过只建立暂停取消判定器可信，不建立Return/Exit产品独立验证，也不证明960×540、胜负结算返回、大厅退出、双循环清理或完整20案例矩阵。其截图、冷导入与资格证据不得计入完整产品任务；闭环后必须停止并等待用户决定。

### 完整产品恢复

- 完整产品任务固定为`CH01-RETURN-EXIT-FIRST-VERSION-PAUSE-CANCEL-ORACLE-PRODUCT-RECOVERY-01`、`acceptance_target_id=return_exit_first_version_pause_cancel_oracle_hardened_product_recovery`、`authorization_revision=1`，是R57目标的显式后继。
- 只有隔离诊断成功闭环并取得新的用户授权后才能启动。该任务不得跨任务复用环境或资格结果，不得续跑第11项或复用R57前10项PASS（通过），必须在自身身份下执行规范证据根→cold import最多1次→资格最多1次→原顺序20案例产品矩阵最多1次→自动重试0次；8张原图和Godot项目进程上限22个保持不变。
- 任一环境、资格、身份、案例、截图、超时或结构化结果失败立即停止；不得在同一任务修补后重跑。成功只新增Return/Exit的`independently_verified`（独立验证），既有`implemented`、`semantic_reviewed`与`accepted`沿原证据保留。
- 本恢复不证明自然五波胜利、主城归零失败、正常速度真人完整关卡或共享验证执行核心整体PASS（通过），D4A停止边界保持不变。

### 发布边界

- R58只新增本模块r15，其余33个模块逐项继承R57；Godot产品文件变化、验证工具可执行行为变化和Godot运行次数均为0。
- R58合同、离线实现、隔离诊断和完整产品验证严格串行，每项分别取得结果提交、仅快进合入和机械收口授权；不得自动启动下一任务。
""",
    )

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    revision_path = "domains/eng/ENG-RUN-VALIDATION-001/r0015.md"
    replacements = {"ENG-RUN-VALIDATION-001": replacement(parent_modules["ENG-RUN-VALIDATION-001"], 15, revision_path, repo)}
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
                "scope": "Return/Exit暂停取消完整快照判定、隔离诊断与后续完整产品恢复",
                "exclusions": "字段删除、白名单降级、旧身份重跑、产品修改、Godot运行或后继自动启动",
                "status": "published",
                "change_type": "semantic",
            }
            break
    else:
        raise RuntimeError("ENG-RUN-VALIDATION-001 missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = pause_cancel_oracle_recovery_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "return_exit_pause_cancel_oracle_recovery": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-pause-cancel-oracle-recovery-evidence.json"
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_return_exit_pause_cancel_oracle_recovery_contract",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        "user_approval_path": USER_APPROVAL_REL,
        "user_approval_sha256": digest(repo / USER_APPROVAL_REL),
        "architecture_review_path": ARCH_REVIEW_REL,
        "architecture_review_sha256": digest(repo / ARCH_REVIEW_REL),
        "r57_stop_report_path": STOP_REPORT_REL,
        "r57_stop_report_sha256": digest(repo / STOP_REPORT_REL),
        "r57_failed_result_path": FAILED_RESULT_REL,
        "r57_failed_result_sha256": digest(repo / FAILED_RESULT_REL),
        "r57_stop_task_path": STOP_TASK_REL,
        "r57_stop_task_sha256": digest(repo / STOP_TASK_REL),
        **contract,
    }
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["return_exit_pause_cancel_oracle_recovery_evidence"] = evidence_name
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

