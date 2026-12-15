#!/usr/bin/env python3
"""Build immutable R66 Return/Exit pre-spec compatibility product release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R66-RETURN-EXIT-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-01"
PARENT = "CH01-R65-RETURN-EXIT-QUALIFICATION-LIFECYCLE-SUCCESSOR-RECOVERY-01"
CUTOVER_PARENT = "a67ef95fa5a74e63a709664417991cc6083bb5fb"
TASK_ID = "CH01-RETURN-EXIT-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-CONTRACT-01"
REVIEW_ROOT = "docs/reviews/ch01_return_exit_pre_spec_compatibility_product_recovery_contract_01"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_pre_spec_compatibility_product_recovery_release.py",
    "tools/canonical_docs/test_return_exit_pre_spec_compatibility_product_recovery_release.py",
    "tools/canonical_docs/test_return_exit_qualification_lifecycle_successor_recovery_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0023.md",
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
        raise RuntimeError("R66 contract change scope escaped allowlist: " + ", ".join(unexpected))


def pre_spec_recovery_contract() -> dict:
    return {
        "scope": {
            "batch": "return_exit_pre_spec_compatibility_product_recovery_contract_only",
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
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-BLOCKING-MODAL-PRODUCT-RECOVERY-01",
            "lifecycle_state": "已闭环",
            "responsibility": "harness_defect",
            "failure_code": "full_product_pre_spec_shared_helper_arity_mismatch",
            "cold_import_count": 1,
            "harness_qualification_count": 1,
            "product_matrix_count": 0,
            "godot_project_process_count": 2,
            "screenshot_count": 0,
            "automatic_retry_count": 0,
            "product_stage_occupied": False,
            "outcomes_established": [],
            "task_reopen_allowed": False,
            "run_id_rerun_allowed": False,
            "cumulative_history_preserved": True
        },
        "compatibility_fix": {
            "task_id": "CH01-RETURN-EXIT-FULL-PRODUCT-PRE-SPEC-COMPATIBILITY-HARDENING-IMPLEMENTATION-01",
            "result_commit": "2851bc88087f8d92eac4ad4f0b559a8fedc57bda",
            "lifecycle_state": "已闭环",
            "explicit_successor_false_calls": [
                "_route_bound_paths",
                "_read_prerequisites"
            ],
            "offline_test_count": 19,
            "godot_runs": 0,
            "full_pre_spec_construction_proven": False,
            "establishes_product_result": False
        },
        "route_implementation": {
            "task_id": "CH01-RETURN-EXIT-PRE-SPEC-COMPATIBILITY-PRODUCT-AUTHORIZATION-ROUTE-IMPLEMENTATION-01",
            "allowed_changes": [
                "new_hash_bound_authorization_route",
                "deterministic_chain_specification",
                "product_pre_specification_and_matrix_authorization_adapter",
                "shared_qualification_route_schema_adapter_if_required",
                "offline_tests"
            ],
            "authorized_stages": [
                "environment_readiness",
                "harness_qualification",
                "product_validation"
            ],
            "derive_identity_from_canonical_evidence_root_and_frozen_route_only": True,
            "bind_all_executed_tools": True,
            "shared_tool_list_resolver_required": True,
            "real_full_pre_spec_fixture_construction_required": True,
            "fixture_not_formal_evidence": True,
            "subprocess_launch_forbidden_in_offline_tests": True,
            "validate_spec_before_stage_occupation": True,
            "unique_terminal_after_occupation": True,
            "reject_old_identity": True,
            "reject_wrong_task_target_revision_stage": True,
            "reject_duplicate_authorization_and_run_id_reset": True,
            "reject_symlink_path_escape_and_hash_drift": True,
            "product_consumer_minimum_loader_case_manifest_and_old_routes_byte_unchanged": True,
            "godot_runs": 0,
            "required_outcomes": [
                "implemented",
                "semantic_reviewed"
            ],
            "real_full_pre_spec_roundtrip_validation_required": True,
            "no_mock_replacement_of_subject_helpers": True,
            "shared_adapter_preserves_historical_schema_conflict_rejection_and_exact_tool_keyset": True,
            "roundtrip_applies_to_spec_files_only_not_cleanup_snapshot": True
        },
        "product_successor": {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-02",
            "acceptance_target_id": "return_exit_first_version_pre_spec_compatibility_product_recovery",
            "authorization_revision": 1,
            "predecessor_task_id": "CH01-RETURN-EXIT-FIRST-VERSION-BLOCKING-MODAL-PRODUCT-RECOVERY-01",
            "explicit_structural_successor": True,
            "stage_sequence": [
                "evidence_root",
                "cold_import",
                "harness_qualification",
                "product_validation"
            ],
            "budget": {
                "cold_import_max": 1,
                "harness_qualification_max": 1,
                "product_matrix_max": 1,
                "automatic_retries": 0,
                "godot_project_process_max": 22
            },
            "case_count": 20,
            "screenshot_count": 8,
            "screenshot_sizes": [
                [
                    1536,
                    864
                ],
                [
                    960,
                    540
                ]
            ],
            "cleanup_snapshot_field_count": 19,
            "fresh_own_environment_and_qualification_required": True,
            "route_implementation_must_close_first": True,
            "separate_user_execution_authorization_required": True,
            "no_same_task_repair_or_rerun": True,
            "real_mouse_path_preserved": True,
            "individual_original_image_semantic_review_required": True,
            "success_adds_only": [
                "return_exit.independently_verified"
            ],
            "preserves_existing": [
                "return_exit.implemented",
                "return_exit.semantic_reviewed",
                "return_exit.accepted"
            ],
            "does_not_prove": [
                "natural_five_wave_victory",
                "natural_base_zero_defeat",
                "normal_speed_human_full_chapter",
                "d4a_player_workflow",
                "shared_validation_core_overall_pass"
            ],
            "cleanup_snapshot_contract_source": "ENG-RUN-VALIDATION-001 r22 R58/R59 cancel_cleanup_unchanged actual/expected complete 19 fields"
        },
        "serial_boundary": {
            "task_order": [
                "CH01-RETURN-EXIT-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-CONTRACT-01",
                "CH01-RETURN-EXIT-PRE-SPEC-COMPATIBILITY-PRODUCT-AUTHORIZATION-ROUTE-IMPLEMENTATION-01",
                "CH01-RETURN-EXIT-FIRST-VERSION-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-02"
            ],
            "tasks_strictly_serial": True,
            "separate_execution_submission_merge_and_closeout_authorizations_required": True,
            "new_identity_does_not_reset_history": True,
            "automatic_successor_start": False,
            "contract_establishes_product_result": False,
            "d4a_stop_boundary_preserved": True,
            "old_stopped_identities_and_routes_not_reusable_as_execution_authorization": True
        }
    }


def _revise_module(doc_root: Path) -> None:
    make_revision(
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0022.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0023.md",
        23,
        "> PUBLISHED（已发布）：本修订继承R65全部历史边界，冻结新的完整产品验证身份、三阶段离线授权贯通及独立1／1／1／0链；旧身份禁止重开。",
        """
## R66 Return/Exit（返回／退出）完整产品预规格兼容恢复合同

### 历史与本次范围

- R65（第65版正式发布）的七案例双分辨率专项已通过并闭环，只证明阻断模态优先级，不替代完整产品矩阵。此前所有累计停止事实逐项继承；旧任务、旧路线及历史证据保持不可变。
- 原完整产品任务`CH01-RETURN-EXIT-FIRST-VERSION-BLOCKING-MODAL-PRODUCT-RECOVERY-01`已停止并闭环：cold import（冷导入）1次、Harness Qualification（验证器资格）1次通过，产品预规格在阶段占用前以`full_product_pre_spec_shared_helper_arity_mismatch`停止；Product Validation（产品验证）0次、Godot（游戏引擎）项目进程2个、截图0张、自动重试0次。只建立`harness_defect`（验证器缺陷）分类，任务四阶段均未建立。
- 参数兼容修复`2851bc88087f8d92eac4ad4f0b559a8fedc57bda`已合入闭环，补齐`_route_bound_paths`与`_read_prerequisites`的`successor=False`参数；19项离线回归通过、Godot运行0次。文本回归不证明完整预规格构造已经可执行，不恢复旧身份的运行机会。
- 本合同只新增本模块r23，其余33个模块逐项继承R65；产品、验证器行为、路线清单变化0，Godot运行0次。

### 新授权身份与三任务顺序

- 顺序固定为本合同→`CH01-RETURN-EXIT-PRE-SPEC-COMPATIBILITY-PRODUCT-AUTHORIZATION-ROUTE-IMPLEMENTATION-01`（离线授权路线实现）→`CH01-RETURN-EXIT-FIRST-VERSION-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-02`（完整独立产品验证）；前项闭环后另取下一项执行授权。
- 新产品身份固定为`task_id=CH01-RETURN-EXIT-FIRST-VERSION-PRE-SPEC-COMPATIBILITY-PRODUCT-RECOVERY-02`、`acceptance_target_id=return_exit_first_version_pre_spec_compatibility_product_recovery`、`authorization_revision=1`（授权修订号1）；是旧完整产品任务的显式结构性后继，不清零任何累计停止历史。
- 禁止重开旧任务、重建旧身份、更换`run_id`（运行编号）获得第二次执行机会、复用旧环境或资格结果；新身份只由规范证据根身份标记与R66（第66版正式发布）受散列保护路线共同派生，案例清单不是平行授权源。旧路线不得作为新执行或重跑授权，但允许按冻结散列只读引用既有案例与判据。

### 后继离线实现必须贯通三个阶段

- 路线须覆盖`environment_readiness`（环境就绪）、`harness_qualification`（验证器资格）、`product_validation`（产品验证）全部阶段；沿用共享资格工具清单解析器并绑定全部实际执行工具散列。只有现有资格结构确实不能解析新路线时，才增加必要适配；保留历史合法结构、冲突拒绝、精确工具散列键集及共享帮助器绑定，不以旧工具数量代替依赖核对，不扩大任意身份白名单。
- 修改限于新路线、确定性链规格、产品预规格与矩阵授权适配、必要共享资格路线适配及离线测试；产品、真实鼠标消费者、最低装载器、案例清单、旧路线字节保持不变，Godot运行0次。
- 必须在隔离离线夹具实际调用三阶段构造与校验入口，完整预规格必须构造后回读校验规范结果，贯通身份、前序结果、源码／工具散列、20案例与8张截图；不能仅搜索参数文本或把被测入口及帮助器替换为模拟返回。夹具明确标记非正式证据，禁止启动子进程、引擎或占用真实任务证据根，不伪造正式运行事实。序列化回读仅适用于规格文件，完整19字段清理快照仍须直接读取和精确比较，禁止序列化往返或重构快照。
- 覆盖正确身份及旧身份、错误任务／目标／修订／阶段、重复授权、符号链接、路径逃逸、前序结果与工具散列漂移、字段缺失等反例；先完整验证规格及前序证据再占用阶段，非法输入不得产生阶段记录。占用后成功、失败、异常或超时均写入唯一终态，不得修补重跑。

### 完整独立验证预算与判据

- 唯一链为自身规范证据根→cold import最多1次→Harness Qualification最多1次→Product Validation矩阵最多1次；自动重试0次、20个案例子进程上限、全任务Godot项目进程上限22个，不跨任务复用前序证据。
- 保持20案例、8张双分辨率原图、完整19字段清理快照和真实鼠标路径。19字段指继承R58／R59的`cancel_cleanup_unchanged.actual`与`.expected`完整字典，来源为父模块r22中暂停取消判据，不是前述19项离线回归数量。1536×864与960×540原图逐张核对散列、精确尺寸、文案、遮挡、互斥层、按钮及战斗无退出入口；汇总图不替代原图。
- 保持既有令牌拒绝、非法状态、暂停返回取消／确认、双循环清理、胜负结算返回、大厅退出、完整玩家档案及零奖励／保存副作用判据；既有截图时序、暂停前静止、暂停态基线及完整精确比较不降低。
- 任一环境、资格、身份、规格、案例、截图、超时或结构化结果失败立即停止，不得同任务修补、换运行编号或重跑。退出码0不能代替结构化断言与独立语义复审。

### 结论与收口

- 成功只新增Return/Exit产品`independently_verified`（独立验证）；既有`implemented`（已实现）、`semantic_reviewed`（语义复审）、`accepted`（用户接受）沿原证据保留。合同或离线路线通过均不建立产品结论。
- 不证明自然五波胜利、主城归零失败、正常速度真人完整关卡、D4A（第四阶段A切片）玩家流程或共享验证核心整体通过，D4A停止边界不变。
- 三项任务分别取得执行、结果提交、严格仅快进合入和第二笔机械收口授权；不得自动启动后继。当前批准只执行本合同，后续产品验证仍须单独授权。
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
        parent_modules["ENG-RUN-VALIDATION-001"], 23,
        "domains/eng/ENG-RUN-VALIDATION-001/r0023.md", repo,
    )
    modules = [
        replacement_module if item["module_id"] == "ENG-RUN-VALIDATION-001" else dict(item)
        for item in parent_manifest["modules"]
    ]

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
                **replacement_module,
                "scope": "完整产品预规格兼容结构性后继、三阶段新授权路线与20案例验证边界",
                "exclusions": "产品规则修改、旧身份重开、历史清零、自动后继或本合同直接运行产品验证",
                "status": "published",
                "change_type": "semantic",
            }
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = pre_spec_recovery_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "return_exit_pre_spec_compatibility_product_recovery": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-pre-spec-compatibility-product-recovery-evidence.json"
    source_paths = {
        "review": "docs/reviews/ch01_return_exit_pre_spec_compatibility_product_recovery_contract_01/design_review.md",
        "user_approval": "docs/reviews/ch01_return_exit_pre_spec_compatibility_product_recovery_contract_01/user_approval.md",
        "architecture_review": "docs/reviews/ch01_return_exit_pre_spec_compatibility_product_recovery_contract_01/read_only_validation_architecture_review.md",
        "predecessor_task": "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-BLOCKING-MODAL-PRODUCT-RECOVERY-01/task.json",
        "compatibility_fix_task": "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FULL-PRODUCT-PRE-SPEC-COMPATIBILITY-HARDENING-IMPLEMENTATION-01/task.json",
        "focused_validation_task": "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-QUALIFICATION-COMPATIBILITY-INDEPENDENT-VALIDATION-01/task.json"
    }
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_return_exit_pre_spec_compatibility_product_recovery_contract",
        **contract,
    }
    for label, relative in source_paths.items():
        evidence[f"{label}_path"] = relative
        evidence[f"{label}_sha256"] = digest(repo / relative)
    write_json(assets / evidence_name, evidence)

    fixed_names = {
        key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()
    }
    fixed_names["return_exit_pre_spec_compatibility_product_recovery_evidence"] = evidence_name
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

