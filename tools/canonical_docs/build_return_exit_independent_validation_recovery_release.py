#!/usr/bin/env python3
"""Build immutable R53 Return/Exit independent-validation recovery release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R53-RETURN-EXIT-INDEPENDENT-VALIDATION-RECOVERY-01"
PARENT = "CH01-R52-DYNAMIC-STATUS-VALIDATOR-DECOUPLING-01"
CUTOVER_PARENT = "e9ec4bf3e936d785d47d08023da4711b4faec6f5"
TASK_ID = "CH01-RETURN-EXIT-INDEPENDENT-VALIDATION-RECOVERY-CONTRACT-01"
REVIEW_REL = "docs/reviews/ch01_return_exit_independent_validation_recovery_contract_01/design_review.md"
USER_APPROVAL_REL = "docs/reviews/ch01_return_exit_independent_validation_recovery_contract_01/user_approval.md"
CHANGED_MODULES = ["ENG-ARCH-001", "ENG-RUN-VALIDATION-001"]


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def recovery_contract() -> dict:
    return {
        "scope": {
            "batch": "return_exit_independent_validation_recovery_contract_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 32,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "implementation_authorized": False,
            "product_validation_authorized": False,
        },
        "validation_seam": {
            "owner": "formal_ch01_scene",
            "signature": "request_validation_result_for_test(outcome: StringName) -> bool",
            "activation_argument": "--ch01-validation-contract=return-exit-v1",
            "activation_occurrence_required": 1,
            "accepted_outcomes": ["victory", "defeat"],
            "preconditions": [
                "run_ready",
                "clean_prepare_phase",
                "not_paused",
                "not_terminal",
                "no_deployment_preview",
                "no_return_request",
                "no_restart_request",
            ],
            "failure_has_zero_side_effects": True,
            "success_delegates_existing_terminal_flow_only": True,
            "adds_persistent_state": False,
        },
        "forbidden_expansion": {
            "automatic_terminal_command": False,
            "player_button": False,
            "keyboard_shortcut": False,
            "debug_menu": False,
            "reward": False,
            "save": False,
            "next_level": False,
            "second_cleanup_path": False,
        },
        "history_preservation": {
            "route": "user_approved_structural_recovery",
            "old_patch_replayed": False,
            "old_evidence_deleted_or_rewritten": False,
            "new_identity_resets_non_convergence_history": False,
            "old_private_terminal_entry_consumer_is_approved": False,
            "old_pressed_emit_fixture_is_approved": False,
        },
        "serial_tasks": {
            "contract_task_id": TASK_ID,
            "implementation_task_id": "CH01-RETURN-EXIT-VALIDATION-SEAM-CONSUMER-MIGRATION-IMPLEMENTATION-01",
            "validation_task_id": "CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-01",
            "implementation_task_initialized_or_authorized": False,
            "validation_task_initialized_or_authorized": False,
            "automatic_successor_start": False,
        },
        "future_validation": {
            "acceptance_target_id": "return_exit_first_version_explicit_token_consumer_recovery",
            "authorization_revision": 1,
            "stage_order": [
                "evidence_root_preparation",
                "cold_import",
                "harness_qualification",
                "product_validation",
            ],
            "budget": {
                "cold_import_max": 1,
                "harness_qualification_max": 1,
                "product_matrix_max": 1,
                "automatic_retries": 0,
            },
            "top_level_failure_stops_without_same_task_repair_rerun": True,
            "qualify_harness_substitutes_product_matrix": False,
            "natural_five_wave_victory_verified": False,
            "base_zero_defeat_verified": False,
            "normal_speed_human_full_run_verified": False,
            "shared_validation_core_overall_pass_established": False,
        },
        "preserved_contracts": {
            "gd_run_flow_revision": 6,
            "gd_results_revision": 3,
            "gd_lobby_revision": 6,
            "player_rules_changed": False,
            "return_exit_independently_verified": False,
            "existing_implemented_semantic_reviewed_accepted_preserved": True,
            "d4a_stop_boundary_preserved": True,
        },
    }


def make_revision(source: Path, target: Path, revision: int, preface: str, appendix: str) -> None:
    text = source.read_text(encoding="utf-8")
    lines = text.splitlines()
    lines[2] = preface
    for index, line in enumerate(lines):
        if line.startswith("- revision（修订号）："):
            lines[index] = f"- revision（修订号）：`{revision}`"
            break
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text("\n".join(lines).rstrip() + "\n\n" + appendix.strip() + "\n", encoding="utf-8")


def replacement(old: dict, revision: int, path: str, repo: Path) -> dict:
    module_path = repo / "项目通用资料/正式文档" / path
    return {
        "module_id": old["module_id"],
        "title": old["title"],
        "domain": old["domain"],
        "revision": revision,
        "path": path,
        "sha256": digest(module_path),
        "git_blob": blob(module_path),
        "dependencies": list(old["dependencies"]),
        "related": list(old["related"]),
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    make_revision(
        doc_root / "domains/eng/ENG-ARCH-001/r0008.md",
        doc_root / "domains/eng/ENG-ARCH-001/r0009.md",
        9,
        "> PUBLISHED（已发布）：本修订继承D4A鼠标玩家入口合同，并冻结Return/Exit独立验证专用终局入口的所有权、显式令牌、失败原子性与唯一终局委托；旧修订保持不可变。",
        """
## 14. Return/Exit 独立验证专用终局入口所有权

- 第一章正式场景是窄验证入口 `request_validation_result_for_test(outcome: StringName) -> bool` 的唯一所有者；验证器、界面、大厅和注册服务不得复制终局写入权。
- 入口只有在启动参数中恰好存在一次 `--ch01-validation-contract=return-exit-v1` 时才可调用；缺失、重复或不同值都视为未授权。普通启动不得增加持久状态、玩家可见控件、快捷键、调试菜单或自动终局行为。
- 入口只接受 `victory` 与 `defeat`，并要求单局已就绪、处于干净 `PREPARE`（准备）阶段、未暂停、未终局、无塔／英雄部署预览、无返回请求且无重开请求。任一条件不满足必须返回 `false`，且终局状态、场景树、档案、交易、计时、清理计数与请求标志全部零变化。
- 成功只能返回 `true` 并委托既有胜利／失败终局流程；不得新建第二套清理、结算、奖励、保存、下一关或退出流程。接口本身不得成为自动终局命令。
- 后续消费者只能借该入口建立可重复的结算页前置条件；真正的 Return/Exit 玩家链仍必须使用真实 `Viewport.push_input`（视口输入注入）点击现有控件，并由独立判定器观察现有唯一清理结果。
- 该结构性恢复不重放旧补丁、不删除或改写旧日志和封存源码，也不把新任务编号、验收目标或授权修订号解释为清零历史未收敛次数。
""",
    )
    make_revision(
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0009.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0010.md",
        10,
        "> PUBLISHED（已发布）：本修订继承R51正式事实纠偏与D4A停止边界，并冻结Return/Exit显式令牌验证接缝、消费者迁移和独立产品验证的串行恢复合同；旧修订保持不可变。",
        """
## Return/Exit 独立验证结构性恢复合同

### 新验证接缝

- 接口固定为 `request_validation_result_for_test(outcome: StringName) -> bool`；仅当启动参数中恰好存在一次 `--ch01-validation-contract=return-exit-v1` 时可用，只接受 `victory`、`defeat`。
- 调用前必须同时满足：单局已就绪、干净 `PREPARE`（准备）阶段、未暂停、未终局、无部署预览、无返回请求、无重开请求。未知结果、缺少或重复令牌及任一前置条件失败都必须返回 `false` 且无副作用。
- 成功只委托既有胜利／失败终局流程并返回 `true`；禁止新增自动终局命令、玩家按钮、快捷键、调试菜单、奖励、存储、下一关或第二套清理逻辑。

### 历史与消费者迁移边界

- 旧 Return/Exit 独立验证路线、验证专用结果入口候选及其环境／资格停止事实全部保留；本次用户批准的是新结构性恢复，不重放旧补丁、不改写旧证据，也不以新身份重置累计未收敛事实。
- 实现任务固定为 `CH01-RETURN-EXIT-VALIDATION-SEAM-CONSUMER-MIGRATION-IMPLEMENTATION-01`。消费者必须用真实 `Viewport.push_input`（视口输入注入）点击控件，不得引用旧 `_trigger_victory`／`_trigger_defeat` 私有入口或旧 `pressed.emit()` 夹具；点击后重新查找节点，信号结果保存在稳定对象字段中。
- 所有 GDScript（Godot脚本语言）变量、参数和返回值保持显式类型。Python（编程语言）只用 `subprocess.run(shell=False)`（无Shell子进程）与固定参数数组编排，Godot用户参数固定放在 `--` 之后；不得承担业务判定或自动重试。
- 旧日志、补丁和封存源码保持不变。新替代链通过前，不得退役旧活动夹具；通过后仍须先证明调用方为零、正式替代可解析且恢复路径已证明，再另行决定退役。

### 三任务串行与未来产品验证

- 合同任务、接口与消费者实现任务、独立产品验证任务严格串行；每个任务分别取得执行、结果提交、仅快进合入和机械收口授权。R53只发布合同，不初始化或授权后两个任务。
- 独立验证任务固定为 `CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-01`，`acceptance_target_id=return_exit_first_version_explicit_token_consumer_recovery`，`authorization_revision=1`；新验收身份不覆盖历史未收敛事实。
- 唯一任务证据根必须先离线创建。总预算固定为cold import（冷导入）最多1次、Harness Qualification（验证器资格）最多1次、Product Validation（产品验证）固定矩阵最多1次、自动重试0；任一顶层失败立即分类并停止，不得在同一任务修补后重跑。
- 产品矩阵必须覆盖：无令牌、未知结果、未初始化、暂停中与重复终局拒绝且状态不变；暂停返回二次确认及取消；胜利／失败结算页真实鼠标返回；两次大厅—战斗—暂停返回循环及完整运行对象清理；完整 `PlayerProfile`（玩家档案）内存投影一致且无奖励、保存、下一关或交易；大厅退出取消／确认；战斗界面无退出程序入口。
- 1536×864与960×540真实视口证据必须覆盖暂停确认、胜利／失败返回和大厅退出确认。通过只新建立 Return/Exit 的 `independently_verified`（独立验证）；既有 `implemented`（已实现）、`semantic_reviewed`（语义复审）和 `accepted`（用户接受）沿原证据保留。
- `qualify_harness.py`（验证器资格入口）不能代替产品矩阵。本恢复不证明自然完成五波胜利、主城归零失败或正常速度真人完整关卡，也不建立共享验证执行核心整体PASS（通过）。

### R53 发布边界

- R53只新增 `ENG-ARCH-001` r9与本模块r10；`GD-RUN-FLOW-001` r6、`GD-RESULTS-001` r3、`GD-LOBBY-001` r6及其余29个模块逐项继承R52。
- Godot（游戏引擎）产品文件变化、Godot验证可执行行为变化和Godot运行次数均为0。Return/Exit独立验证继续未建立，D4A最终停止边界保持不变。
""",
    )

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    revisions = {
        "ENG-ARCH-001": (9, "domains/eng/ENG-ARCH-001/r0009.md"),
        "ENG-RUN-VALIDATION-001": (10, "domains/eng/ENG-RUN-VALIDATION-001/r0010.md"),
    }
    replacements = {key: replacement(parent_modules[key], revision, path, repo) for key, (revision, path) in revisions.items()}
    modules = [replacements.get(item["module_id"], dict(item)) for item in parent_manifest["modules"]]

    assets = releases / f"{RELEASE}-assets"
    if assets.exists():
        shutil.rmtree(assets)
    shutil.copytree(releases / f"{PARENT}-assets", assets)

    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    metadata = {
        "ENG-ARCH-001": ("Return/Exit显式令牌验证接缝、终局所有权与失败原子性", "产品实现、玩家规则、第二套终局或清理流程"),
        "ENG-RUN-VALIDATION-001": ("Return/Exit消费者迁移、串行恢复和独立验证合同", "Godot运行、消费者实现、产品验证或历史次数清零"),
    }
    seen = set()
    for index, item in enumerate(catalog["modules"]):
        module_id = item["module_id"]
        if module_id in replacements:
            scope, exclusions = metadata[module_id]
            catalog["modules"][index] = {**item, **replacements[module_id], "scope": scope, "exclusions": exclusions, "status": "published", "change_type": "semantic"}
            seen.add(module_id)
    if seen != set(replacements):
        raise RuntimeError("target module missing from parent catalog")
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
        "unchanged_module_count": 32,
        "return_exit_independent_validation_recovery": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-independent-validation-recovery-evidence.json"
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_return_exit_independent_validation_structural_recovery_contract",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        "user_approval_path": USER_APPROVAL_REL,
        "user_approval_sha256": digest(repo / USER_APPROVAL_REL),
        **contract,
    }
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["return_exit_independent_validation_recovery_evidence"] = evidence_name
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
    write_json(releases / "release-index.json", {"schema_version": 1, "releases": [{"release_id": json.loads(path.read_text(encoding="utf-8"))["release_id"], "path": f"项目通用资料/正式文档/releases/{path.name}", "sha256": digest(path)} for path in published]})
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")


if __name__ == "__main__":
    main()

