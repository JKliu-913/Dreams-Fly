#!/usr/bin/env python3
"""Build immutable R55 Return/Exit harness-rehabilitation contract release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R55-RETURN-EXIT-HARNESS-REHABILITATION-01"
PARENT = "CH01-R54-RETURN-EXIT-PRODUCT-MATRIX-AUTHORIZED-LAYOUT-01"
CUTOVER_PARENT = "3eb8a93e59d2e75606ca4e19c0147362b851ca75"
TASK_ID = "CH01-RETURN-EXIT-HARNESS-REHABILITATION-CONTRACT-01"
REVIEW_REL = "docs/reviews/ch01_return_exit_harness_rehabilitation_contract_01/design_review.md"
USER_APPROVAL_REL = "docs/reviews/ch01_return_exit_harness_rehabilitation_contract_01/user_approval.md"
STOP_AUDIT_REL = "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_02/final_stop_fact_audit.json"
STOP_CLASSIFICATION_REL = "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_02/failure_classification.md"
STOP_TASK_RECORD_REL = "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-02/task.json"
CONSUMER_REL = "validation/ch01_return_exit_explicit_token_consumer_recovery/return_exit_case_consumer.gd"
RUNNER_REL = "validation/ch01_return_exit_explicit_token_consumer_recovery/run_product_matrix.py"
SPEC_BUILDER_REL = "validation/ch01_return_exit_explicit_token_consumer_recovery/product_matrix_spec_builder.py"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
FROZEN_SOURCE_HASHES = {
    "ch01_demo_scene.gd": "59687c21440b6e2a46c6c4c565088760fc894b3ff2110565356ed683b13fac06",
    CONSUMER_REL: "6019fab8504e945fd47a7b5da6e774f52e7ab127d62491ee8584dbf32b7f62ac",
    RUNNER_REL: "81cb08c5047a29a8f1807a81c12e9a57b2da12be3636377fca8028555f37fb6e",
    SPEC_BUILDER_REL: "83fde37d312fcae6c762947e8f7f2c16dcee77be7cc42abf6701042fbbb327b5",
}


def harness_rehabilitation_contract(repo: Path) -> dict:
    for relative, expected_sha256 in FROZEN_SOURCE_HASHES.items():
        if digest(repo / relative) != expected_sha256:
            raise RuntimeError(f"R55 frozen source drift: {relative}")
    return {
        "scope": {
            "batch": "return_exit_harness_rehabilitation_contract_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "successor_implementation_authorized": False,
            "harness_qualification_authorized": False,
            "product_validation_authorized": False,
        },
        "authorization_revision_2_stop": {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-02",
            "acceptance_target_id": "return_exit_first_version_explicit_token_consumer_recovery",
            "authorization_revision": 2,
            "failed_stage": "harness_qualification",
            "top_level_classification": "harness_defect",
            "subreason": "return_exit_case_consumer_invalid_string_absolute_path_api",
            "cold_import_count": 1,
            "harness_qualification_count": 1,
            "product_matrix_count": 0,
            "godot_project_process_count": 2,
            "automatic_retry_count": 0,
            "screenshot_count": 0,
            "product_conclusion_established": False,
            "outcomes_established": {
                "implemented": False,
                "independently_verified": False,
                "semantic_reviewed": False,
                "accepted": False,
            },
            "history_preserved": True,
        },
        "byte_identity": {
            "all_frozen_sources_unchanged": True,
            "source_sha256": FROZEN_SOURCE_HASHES,
        },
        "observed_harness_gaps": {
            "consumer_path_api": {
                "path": CONSUMER_REL,
                "source_sha256": FROZEN_SOURCE_HASHES[CONSUMER_REL],
                "observed_invalid_call": "String.is_absolute()",
                "godot_4_6_api": "String.is_absolute_path()",
                "qualification_parse_failure": True,
            },
            "consumer_result_identity": {
                "path": CONSUMER_REL,
                "hardcoded_task_id": "CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-01",
                "hardcoded_authorization_revision": 1,
                "does_not_match_revision_2_spec": True,
            },
            "runner_result_validation": {
                "path": RUNNER_REL,
                "source_sha256": FROZEN_SOURCE_HASHES[RUNNER_REL],
                "spec_builder_path": SPEC_BUILDER_REL,
                "spec_builder_sha256": FROZEN_SOURCE_HASHES[SPEC_BUILDER_REL],
                "reads_structured_result": False,
                "validates_authorization_identity": False,
                "validates_case_id": False,
                "validates_assertion_counts": False,
                "validates_passed_field": False,
                "validates_terminal_marker": False,
            },
        },
        "stop_boundary": {
            "same_product_acceptance_target_non_convergence_count": 2,
            "authorization_revision_3_allowed": False,
            "direct_product_matrix_rerun_allowed": False,
            "new_task_id_resets_history": False,
            "new_run_id_resets_history": False,
            "harness_qualification_is_product_validation": False,
            "product_remains_frozen": True,
        },
        "successor_tasks": {
            "implementation_task_id": "CH01-RETURN-EXIT-HARNESS-COMPATIBILITY-IDENTITY-HARDENING-IMPLEMENTATION-01",
            "implementation_scope": [
                "consumer_path_api",
                "consumer_authorization_identity",
                "runner_structured_result_validation",
                "offline_tests",
            ],
            "implementation_godot_runs": 0,
            "implementation_product_files_changed": False,
            "qualification_task_id": "CH01-RETURN-EXIT-HARNESS-REHABILITATION-QUALIFICATION-01",
            "qualification_acceptance_target_id": "return_exit_explicit_token_consumer_harness_rehabilitation",
            "qualification_authorization_revision": 1,
            "qualification_budget": {
                "cold_import_max": 1,
                "harness_qualification_max": 1,
                "product_matrix_max": 0,
                "automatic_retries": 0,
            },
            "qualification_proves": ["consumer_parse", "minimum_project_load", "result_structure_contract"],
            "qualification_does_not_prove": ["return_exit_product_behavior", "return_exit_independent_validation", "shared_validation_core_overall_pass"],
            "stop_for_user_decision_after_qualification": True,
            "automatic_successor_start": False,
        },
        "preserved_conclusions": {
            "return_exit_independently_verified": False,
            "existing_implemented_semantic_reviewed_accepted_preserved": True,
            "shared_validation_core_overall_pass_established": False,
            "d4a_stop_boundary_preserved": True,
            "old_logs_and_evidence_preserved": True,
        },
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    make_revision(
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0011.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0012.md",
        12,
        "> PUBLISHED（已发布）：本修订继承R54全部验证与停止边界，记录Return/Exit授权修订2资格失败事实，并冻结独立验证器恢复、结果身份核对和禁止第三次相似产品验证的合同；旧修订保持不可变。",
        """
## R55 Return/Exit 验证器恢复合同

### 授权修订2停止事实

- `task_id=CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-02`、`acceptance_target_id=return_exit_first_version_explicit_token_consumer_recovery`、`authorization_revision=2`已在Harness Qualification（验证器资格）阶段以`harness_defect`（验证器缺陷）失败关闭，子原因为`return_exit_case_consumer_invalid_string_absolute_path_api`。
- 实际计数固定为：cold import（冷导入）1次、Harness Qualification（验证器资格）1次、Product Validation（产品验证）矩阵0次、Godot（游戏引擎）项目进程2个、自动重试0次、截图0张。该轮不建立产品通过或失败，任务自身`implemented / independently_verified / semantic_reviewed / accepted`（已实现／已独立验证／已语义复审／已接受）全部未建立。

### 已观察验证器缺口

- 冻结消费者`validation/ch01_return_exit_explicit_token_consumer_recovery/return_exit_case_consumer.gd`调用Godot 4.6.1不存在的`String.is_absolute()`；合法接口为`String.is_absolute_path()`。该解析错误使最低项目装载资格失败。
- 同一消费者的结构化结果硬编码`CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-01`与`authorization_revision=1`，不能作为授权修订2或未来独立资格身份的可信回执。
- `run_product_matrix.py`（产品矩阵编排器）当前只检查进程返回码、结果文件存在和截图存在，没有读取并核对GDScript结构化结果中的授权身份、case id（案例编号）、`passed`、断言数量及terminal marker（终点标记）。仅修复路径API后直接重跑仍不足以建立可信产品证据。

### 停止门禁与产品冻结

- 同一Return/Exit产品验收目标已两次未收敛；不得创建`authorization_revision=3`、不得直接重跑原产品矩阵，也不得通过新`task_id`、新`run_id`、新工作树或验证器改名重置历史。
- 产品文件与R53验证专用终局接缝继续冻结。验证器恢复资格不是Product Validation（产品验证），不得建立或改变Return/Exit产品四阶段结论。

### 独立恢复任务

- 离线实现任务固定为`CH01-RETURN-EXIT-HARNESS-COMPATIBILITY-IDENTITY-HARDENING-IMPLEMENTATION-01`，只允许修正消费者路径API与授权身份、让矩阵编排器严格核对结构化结果，并增加离线测试；产品文件变化0、Godot运行0次。
- 独立资格任务固定为`CH01-RETURN-EXIT-HARNESS-REHABILITATION-QUALIFICATION-01`，使用`acceptance_target_id=return_exit_explicit_token_consumer_harness_rehabilitation`与`authorization_revision=1`。预算固定为新cold import最多1次、Harness Qualification最多1次、Product Validation矩阵0次、自动重试0次。
- 独立资格只证明消费者可解析、最低项目装载和结果结构合同可信；不证明Return/Exit产品行为、产品独立验证或共享验证执行核心整体通过。资格任务结束后必须停止并交用户判断，不得自动启动任何产品验证。

### 发布与保留边界

- R55只新增本模块r12，其余33个模块逐项继承R54；Godot产品文件变化、验证工具可执行行为变化和Godot运行次数均为0。本发布不授权后继实现、验证器资格或产品验证。
- Return/Exit的`independently_verified`（独立验证）仍未建立；既有`implemented`（已实现）、`semantic_reviewed`（语义复审）与`accepted`（用户接受）保持有效。共享验证执行核心整体PASS（通过）仍未建立，D4A最终停止边界及旧日志、证据与任务事实保持不变。
""",
    )

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    revision_path = "domains/eng/ENG-RUN-VALIDATION-001/r0012.md"
    replacements = {
        "ENG-RUN-VALIDATION-001": replacement(parent_modules["ENG-RUN-VALIDATION-001"], 12, revision_path, repo)
    }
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
                "scope": "Return/Exit授权修订2停止事实、验证器恢复身份与结构化结果可信性",
                "exclusions": "产品修改、Godot运行、授权修订3、第三次产品矩阵或后继任务自动启动",
                "status": "published",
                "change_type": "semantic",
            }
            break
    else:
        raise RuntimeError("ENG-RUN-VALIDATION-001 missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = harness_rehabilitation_contract(repo)
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "return_exit_harness_rehabilitation": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-harness-rehabilitation-evidence.json"
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_return_exit_harness_rehabilitation_contract",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        "user_approval_path": USER_APPROVAL_REL,
        "user_approval_sha256": digest(repo / USER_APPROVAL_REL),
        "stop_audit_path": STOP_AUDIT_REL,
        "stop_audit_sha256": digest(repo / STOP_AUDIT_REL),
        "stop_classification_path": STOP_CLASSIFICATION_REL,
        "stop_classification_sha256": digest(repo / STOP_CLASSIFICATION_REL),
        "stop_task_record_path": STOP_TASK_RECORD_REL,
        "stop_task_record_sha256": digest(repo / STOP_TASK_RECORD_REL),
        **contract,
    }
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["return_exit_harness_rehabilitation_evidence"] = evidence_name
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
        path
        for path in releases.glob("CH01-R*.json")
        if json.loads(path.read_text(encoding="utf-8")).get("status") == "published"
    )
    write_json(
        releases / "release-index.json",
        {
            "schema_version": 1,
            "releases": [
                {
                    "release_id": json.loads(path.read_text(encoding="utf-8"))["release_id"],
                    "path": f"项目通用资料/正式文档/releases/{path.name}",
                    "sha256": digest(path),
                }
                for path in published
            ],
        },
    )
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")


if __name__ == "__main__":
    main()

