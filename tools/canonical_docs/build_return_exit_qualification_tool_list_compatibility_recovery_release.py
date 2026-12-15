#!/usr/bin/env python3
"""Build immutable R64 Return/Exit qualification tool-list compatibility release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R64-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-RECOVERY-01"
PARENT = "CH01-R63-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-RECOVERY-01"
CUTOVER_PARENT = "6e789eb3a2ee036e257d3ce3297907415b49ae76"
TASK_ID = "CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-RECOVERY-CONTRACT-01"
REVIEW_ROOT = "docs/reviews/ch01_return_exit_qualification_tool_list_compatibility_recovery_contract_01"
R63_TASK = "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-INDEPENDENT-VALIDATION-01/task.json"
R63_DIAGNOSTIC = "docs/validation/ch01_return_exit_blocking_modal_priority_independent_validation_01/diagnostic_summary.md"
R63_REVIEW = "docs/reviews/ch01_return_exit_blocking_modal_priority_independent_validation_01/planning_review.md"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_qualification_tool_list_compatibility_recovery_release.py",
    "tools/canonical_docs/test_return_exit_qualification_tool_list_compatibility_recovery_release.py",
    "tools/canonical_docs/test_return_exit_blocking_modal_priority_recovery_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0021.md",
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
        raise RuntimeError("R64 contract change scope escaped allowlist: " + ", ".join(unexpected))


def qualification_tool_list_compatibility_contract() -> dict:
    return {
        "scope": {
            "batch": "return_exit_qualification_tool_list_compatibility_contract_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False,
        },
        "r63_stop_fact": {
            "task_id": "CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-INDEPENDENT-VALIDATION-01",
            "acceptance_target_id": "return_exit_blocking_modal_priority_dual_viewport_recovery",
            "authorization_revision": 1,
            "cold_import_count": 1,
            "harness_qualification_entry_count": 1,
            "harness_qualification_godot_process_count": 0,
            "blocking_modal_validation_count": 0,
            "product_validation_count": 0,
            "godot_project_process_count": 1,
            "automatic_retry_count": 0,
            "screenshot_count": 0,
            "failure_code": "authorized_tool_hashes_invalid",
            "responsibility": "harness_defect",
            "classification_reason": "qualification_route_schema_incompatibility",
            "old_identity_consumed": True,
            "old_identity_rerun_allowed": False,
            "product_failure_established": False,
            "return_exit_independently_verified": False,
        },
        "schema_compatibility": {
            "legacy_field": "qualification.execution_tools",
            "shared_field": "shared_qualification.execution_tools",
            "single_shared_resolver_required": True,
            "spec_builder_and_qualification_entry_use_same_resolver": True,
            "legacy_only_route_supported": True,
            "shared_only_route_supported": True,
            "both_fields_rule": "ordered_type_sensitive_deep_exact",
            "field_union_allowed": False,
            "field_precedence_allowed": False,
            "unknown_alias_allowed": False,
            "empty_list_allowed": False,
            "duplicate_entries_allowed": False,
            "non_string_entries_allowed": False,
            "missing_both_fields_allowed": False,
            "route_hash_binding_preserved": True,
            "exact_execution_tool_hash_keyset_required": True,
            "r63_route_preserved_byte_read_only": True,
            "historical_route_behavior_preserved": True,
        },
        "implementation_task": {
            "task_id": "CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-HARDENING-IMPLEMENTATION-01",
            "allowed_scope": [
                "shared_tool_list_resolver",
                "formal_qualification_entry",
                "r63_authorized_chain_spec_builder",
                "offline_regressions",
            ],
            "product_files_changed": False,
            "route_manifests_changed": False,
            "r63_evidence_changed": False,
            "godot_runs": 0,
            "required_outcomes": ["implemented", "semantic_reviewed"],
            "establishes_runtime_qualification": False,
        },
        "runtime_qualification_task": {
            "task_id": "CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-QUALIFICATION-01",
            "acceptance_target_id": "return_exit_qualification_tool_list_compatibility_runtime_qualification",
            "authorization_revision": 1,
            "stage_sequence": ["evidence_root", "cold_import", "harness_qualification"],
            "budget": {
                "cold_import_max": 1,
                "harness_qualification_max": 1,
                "focused_matrix_max": 0,
                "product_matrix_max": 0,
                "automatic_retries": 0,
                "godot_project_process_max": 2,
            },
            "must_execute_r63_shared_field_path": True,
            "must_execute_legacy_field_fixture": True,
            "must_reject_conflicting_dual_fields_offline": True,
            "terminal_marker_exactly_once": True,
            "establishes_blocking_modal_product_result": False,
        },
        "focused_validation_recovery_task": {
            "task_id": "CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-QUALIFICATION-COMPATIBILITY-INDEPENDENT-VALIDATION-01",
            "acceptance_target_id": "return_exit_blocking_modal_priority_qualification_schema_recovered_dual_viewport",
            "authorization_revision": 1,
            "predecessor_identity_explicit": "return_exit_blocking_modal_priority_dual_viewport_recovery",
            "predecessor_stop_history_preserved": True,
            "stage_sequence": ["evidence_root", "cold_import", "harness_qualification", "blocking_modal_validation"],
            "budget": {
                "cold_import_max": 1,
                "harness_qualification_max": 1,
                "focused_matrix_max": 1,
                "automatic_retries": 0,
                "godot_project_process_max": 9,
            },
            "case_count": 7,
            "screenshot_count": 6,
            "qualification_task_must_close_first": True,
            "fresh_user_authorization_required": True,
            "success_establishes_blocking_modal_fix_only": True,
            "establishes_full_return_exit_product_result": False,
        },
        "serial_and_conclusion_boundary": {
            "task_order": [
                TASK_ID,
                "CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-HARDENING-IMPLEMENTATION-01",
                "CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-QUALIFICATION-01",
                "CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-QUALIFICATION-COMPATIBILITY-INDEPENDENT-VALIDATION-01",
            ],
            "tasks_strictly_serial": True,
            "separate_execution_submission_merge_and_closeout_authorizations_required": True,
            "failure_stops_without_same_task_repair_or_rerun": True,
            "automatic_successor_start": False,
            "old_failure_history_preserved": True,
            "full_twenty_case_matrix_in_this_route": False,
            "return_exit_independently_verified": False,
            "shared_validation_core_overall_pass_established": False,
            "d4a_stop_boundary_preserved": True,
        },
    }


def _revise_module(doc_root: Path) -> None:
    make_revision(
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0020.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0021.md",
        21,
        "> PUBLISHED（已发布）：本修订继承R63全部产品、验证与停止边界，冻结资格工具清单字段兼容合同、独立资格及新身份专项恢复路线；旧修订保持不可变。",
        """
## R64 Return/Exit 资格工具清单字段兼容恢复合同

### R63停止事实

- `CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-INDEPENDENT-VALIDATION-01`已执行cold import（冷导入）1次并通过；Harness Qualification（验证器资格）入口调用1次，在阶段占用和Godot（游戏引擎）启动前以`authorized_tool_hashes_invalid`（授权工具散列无效）失败关闭；七案例`blocking_modal_validation`（阻断模态验证）0次、Product Validation（产品验证）0次、自动重试0次、截图0张，总Godot项目进程1个。
- 根因固定为R63规格构造器从`shared_qualification.execution_tools`（共享资格执行工具）生成14项散列，而正式资格入口只读取不存在的`qualification.execution_tools`（资格执行工具）。14项工具字节及散列一致；责任分类为`harness_defect`（验证器缺陷），细分`qualification_route_schema_incompatibility`（资格路线结构不兼容），不建立产品失败。
- 旧专项身份已经消耗；不得修补、换`run_id`（运行编号）、更换工作树或重跑。新身份是显式后继，不能清零历史。

### 唯一解析与历史兼容

- 后继实现必须提供一个共享、失败关闭的工具清单解析器；正式资格入口和授权链规格构造器只能使用该解析器，禁止各自选择字段。
- 仅含`qualification.execution_tools`的历史路线按原语义解析；仅含`shared_qualification.execution_tools`的R63类型路线按同一规范结果解析。
- 两字段同时存在时，数组顺序、数量、元素类型和字符串值必须类型敏感地深度精确一致；任何差异、空数组、重复项、非字符串、未知别名或两字段都缺失必须在阶段占用和Godot启动前失败关闭。
- 禁止字段并集、优先级覆盖、静默回退或任意别名。规范结果继续受路线清单散列、四字段授权身份和逐工具精确散列键集约束。
- R63路线、历史路线和旧证据保持字节只读；兼容修复不得改写历史以伪造原任务可运行。

### 后继任务

- 离线实现任务固定为`CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-HARDENING-IMPLEMENTATION-01`；只允许修改共享解析器、正式资格入口、R63授权链规格构造器和离线测试。产品文件与路线清单变化0、Godot运行0次；只建立该验证器修复的`implemented`（已实现）与`semantic_reviewed`（已语义复审）。
- 独立资格任务固定为`CH01-RETURN-EXIT-QUALIFICATION-TOOL-LIST-COMPATIBILITY-QUALIFICATION-01`、`acceptance_target_id=return_exit_qualification_tool_list_compatibility_runtime_qualification`、`authorization_revision=1`。唯一链为规范证据根→cold import最多1次→资格最多1次；专项与产品矩阵0次、自动重试0次、Godot项目进程上限2个。资格必须真实执行R63共享字段路径，同时以离线反例证明历史字段可用、冲突双字段拒绝和唯一终点标记。
- 新专项任务固定为`CH01-RETURN-EXIT-BLOCKING-MODAL-PRIORITY-QUALIFICATION-COMPATIBILITY-INDEPENDENT-VALIDATION-01`、`acceptance_target_id=return_exit_blocking_modal_priority_qualification_schema_recovered_dual_viewport`、`authorization_revision=1`。它是旧专项目标的显式后继；只有独立资格闭环并另取用户授权后，才可在自身身份下执行原七案例、六张原图和最多9个Godot项目进程的1／1／1／0链。

### 发布与结论边界

- R64只新增本模块r21，其余33个模块逐项继承R63；产品文件变化0、验证器可执行行为变化0、Godot运行0次。本发布不授权后继实现、资格或专项验证。
- 本路线不运行完整20案例产品矩阵。专项恢复成功只建立阻断模态优先级修复的独立验证，不建立完整Return/Exit产品结论。
- Return/Exit产品既有`implemented`、`semantic_reviewed`与`accepted`保持有效，`independently_verified`仍未建立；共享验证执行核心整体PASS（通过）与D4A（三选一玩家入口）产品成果仍未建立。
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
        parent_modules["ENG-RUN-VALIDATION-001"],
        21,
        "domains/eng/ENG-RUN-VALIDATION-001/r0021.md",
        repo,
    )
    modules = [replacement_module if item["module_id"] == "ENG-RUN-VALIDATION-001" else dict(item) for item in parent_manifest["modules"]]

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
                "scope": "R63资格工具清单字段不兼容停止事实、唯一解析与严格串行恢复路线",
                "exclusions": "产品规则、验证器实现、旧身份重跑、历史清零或自动专项矩阵",
                "status": "published",
                "change_type": "semantic",
            }
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = qualification_tool_list_compatibility_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "return_exit_qualification_tool_list_compatibility_recovery": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-qualification-tool-list-compatibility-recovery-evidence.json"
    source_paths = {
        "review": f"{REVIEW_ROOT}/design_review.md",
        "user_approval": f"{REVIEW_ROOT}/user_approval.md",
        "architecture_review": f"{REVIEW_ROOT}/read_only_validation_architecture_review.md",
        "r63_task": R63_TASK,
        "r63_diagnostic": R63_DIAGNOSTIC,
        "r63_planning_review": R63_REVIEW,
    }
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_return_exit_qualification_tool_list_compatibility_recovery_contract",
        **contract,
    }
    for label, relative in source_paths.items():
        evidence[f"{label}_path"] = relative
        evidence[f"{label}_sha256"] = digest(repo / relative)
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["return_exit_qualification_tool_list_compatibility_recovery_evidence"] = evidence_name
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
    published = sorted(path for path in releases.glob("CH01-R*.json") if json.loads(path.read_text(encoding="utf-8")).get("status") == "published")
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

