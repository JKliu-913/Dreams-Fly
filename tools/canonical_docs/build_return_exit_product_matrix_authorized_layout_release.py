#!/usr/bin/env python3
"""Build immutable R54 Return/Exit authorized product-matrix layout release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R54-RETURN-EXIT-PRODUCT-MATRIX-AUTHORIZED-LAYOUT-01"
PARENT = "CH01-R53-RETURN-EXIT-INDEPENDENT-VALIDATION-RECOVERY-01"
CUTOVER_PARENT = "3eb8a93e59d2e75606ca4e19c0147362b851ca75"
TASK_ID = "CH01-RETURN-EXIT-PRODUCT-MATRIX-AUTHORIZED-LAYOUT-CONTRACT-01"
REVIEW_REL = "docs/reviews/ch01_return_exit_product_matrix_authorized_layout_contract_01/design_review.md"
USER_APPROVAL_REL = "docs/reviews/ch01_return_exit_product_matrix_authorized_layout_contract_01/user_approval.md"
STOP_EVIDENCE_REL = "docs/validation/ch01_return_exit_first_version_independent_validation_recovery_01/preflight_failure.json"
STOP_TASK_RECORD_REL = "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-01/task.json"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]


def authorized_layout_contract() -> dict:
    return {
        "scope": {
            "batch": "return_exit_product_matrix_authorized_layout_contract_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "implementation_authorized": False,
            "product_validation_authorized": False,
        },
        "authorization_revision_1_stop": {
            "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-01",
            "acceptance_target_id": "return_exit_first_version_explicit_token_consumer_recovery",
            "authorization_revision": 1,
            "failed_stage": "offline_preflight",
            "top_level_classification": "harness_defect",
            "subreason": "matrix_evidence_root_layout_incompatible_with_canonical_bootstrap",
            "cold_import_count": 0,
            "harness_qualification_count": 0,
            "product_matrix_count": 0,
            "godot_process_count": 0,
            "automatic_retry_count": 0,
            "product_conclusion_established": False,
            "history_preserved": True,
        },
        "canonical_evidence_root": {
            "bootstrap_owner": "evidence_root_bootstrap.py",
            "leaf_derivation": "task_id.lower().replace('-', '_')",
            "location": "project_root/docs/validation/<task_leaf>",
            "direct_child_required": True,
            "identity_marker": ".evidence-root-identity.json",
            "identity_fields": ["task_id", "acceptance_target_id", "authorization_revision"],
            "consumer_creates_or_repairs_root": False,
            "second_uppercase_task_root_allowed": False,
            "symbolic_link_allowed": False,
            "path_escape_allowed": False,
        },
        "product_stage_reservation": {
            "layout_owner": "reserve_authorized_run_layout",
            "identity_fields": ["task_id", "acceptance_target_id", "authorization_revision", "stage"],
            "stage": "product_validation",
            "pre_spec_validated_before_reservation": True,
            "prior_evidence_validated_before_reservation": True,
            "output_directory_derived_from_authorization_key": True,
            "run_id_is_label_only": True,
            "reservation_is_at_most_once": True,
            "terminal_record_required_for": ["success", "case_failure", "timeout", "launch_error", "exception"],
            "rerun_after_reservation": False,
        },
        "product_pre_spec": {
            "single_authoritative_spec": True,
            "bindings": [
                "product_hash",
                "harness_hash",
                "engine_identity",
                "environment_result",
                "qualification_result",
                "case_manifest",
                "authorization_identity",
                "expected_screenshot_set",
            ],
            "arbitrary_blank_output_directory_argument": False,
            "unknown_or_drifted_input_fails_before_reservation": True,
        },
        "orchestration_boundary": {
            "python_subprocess_shell": False,
            "fixed_argument_arrays": True,
            "godot_user_arguments_after_double_dash": True,
            "python_decides_product_business_result": False,
            "receipt_fields": ["case_id", "process_status", "result_file_hash", "screenshot_hashes"],
            "product_pass_sources": ["gdscript_structured_assertions", "independent_semantic_review"],
        },
        "successor_tasks": {
            "implementation_task_id": "CH01-RETURN-EXIT-PRODUCT-MATRIX-AUTHORIZED-LAYOUT-IMPLEMENTATION-01",
            "validation_task_id": "CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-02",
            "acceptance_target_id": "return_exit_first_version_explicit_token_consumer_recovery",
            "authorization_revision": 2,
            "inherits_revision_1_stop": True,
            "stage_order": ["evidence_root_preparation", "cold_import", "harness_qualification", "product_validation"],
            "budget": {
                "cold_import_max": 1,
                "harness_qualification_max": 1,
                "product_matrix_max": 1,
                "product_matrix_case_count": 20,
                "godot_process_max": 22,
                "automatic_retries": 0,
            },
            "automatic_successor_start": False,
        },
        "preserved_conclusions": {
            "return_exit_independently_verified": False,
            "existing_implemented_semantic_reviewed_accepted_preserved": True,
            "shared_validation_core_overall_pass_established": False,
            "d4a_stop_boundary_preserved": True,
            "natural_five_wave_victory_verified": False,
            "base_zero_defeat_verified": False,
            "normal_speed_human_full_run_verified": False,
        },
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    make_revision(
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0010.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0011.md",
        11,
        "> PUBLISHED（已发布）：本修订继承R53显式令牌验证接缝与全部历史停止边界，并冻结Return/Exit产品矩阵唯一证据根、授权阶段占用、预规格绑定和机械回执合同；旧修订保持不可变。",
        """
## R54 Return/Exit 授权矩阵布局合同

### 授权修订1停止事实

- `task_id=CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-01`、`acceptance_target_id=return_exit_first_version_explicit_token_consumer_recovery`、`authorization_revision=1`在`offline_preflight`（离线预检）以`harness_defect`（验证器缺陷）停止，子原因固定为`matrix_evidence_root_layout_incompatible_with_canonical_bootstrap`。
- 实际计数固定为：cold import（冷导入）0次、Harness Qualification（验证器资格）0次、Product Validation（产品验证）矩阵0次、Godot（游戏引擎）进程0次、自动重试0次。该轮不建立产品通过或失败，历史事实不得被授权修订2重置或覆盖。

### 唯一任务证据根

- `evidence_root_bootstrap.py`（证据根准备器）继续是唯一任务证据根创建者，叶目录严格由`task_id.lower().replace('-', '_')`派生，并且必须是`project_root/docs/validation`的直接普通子目录，带有匹配`task_id + acceptance_target_id + authorization_revision`的`.evidence-root-identity.json`身份标记。
- 后续矩阵入口必须直接消费该已验证任务根；不得接收任意空白输出目录，不得创建、修补或接受第二套大写连字符任务根、符号链接、路径别名逃逸或祖先目录逃逸。

### 产品预规格与阶段占用

- 唯一产品pre-spec（预规格）必须绑定product hash（产品哈希）、harness hash（验证器哈希）、engine identity（引擎身份）、环境结果、资格结果、20案例清单、四字段授权身份及预期截图集合。任一缺失、漂移、未知影响或前序失败，必须在占用产品阶段前失败关闭且Godot启动0次。
- 规格与前序证据全部通过后，矩阵编排器才可调用共享`reserve_authorized_run_layout`（授权运行布局占用器），以`task_id + acceptance_target_id + authorization_revision + stage=product_validation`唯一派生authorization key（授权键）、阶段记录和输出目录；`run_id`（运行编号）只能作为显示标签。
- 阶段一旦占用，无论成功、案例失败、超时、启动异常或编排异常，都必须写入唯一`completed`终态；不得因更换`run_id`、目录、工作树或进程再次运行同一授权身份。

### 编排与判定边界

- 每个Godot用户参数继续位于`--`之后。Python（编程语言）只使用`subprocess.run(shell=False)`（无Shell子进程）和固定参数数组，负责前置证据／哈希核对、运行回执与机械聚合，不承担Return/Exit业务判定。
- 机械回执至少记录case id（案例编号）、进程状态、结果文件哈希与截图哈希。产品PASS（通过）仍必须同时依赖GDScript（Godot脚本语言）结构化断言和独立语义复审，Python成功退出或汇总计数不能单独通过。

### 后继任务与发布边界

- 编排实现任务固定为`CH01-RETURN-EXIT-PRODUCT-MATRIX-AUTHORIZED-LAYOUT-IMPLEMENTATION-01`，只能修改冻结矩阵编排器、规范化规格构造入口与离线测试；不得修改`ch01_demo_scene.gd`、消费者GDScript、案例集合或产品规则，Godot运行0次。
- 独立验证任务固定为`CH01-RETURN-EXIT-FIRST-VERSION-INDEPENDENT-VALIDATION-RECOVERY-02`，沿用原验收目标并使用`authorization_revision=2`。预算固定为冷导入最多1次、资格最多1次、20案例产品矩阵正式调用最多1次、自动重试0，整个任务Godot进程上限22。
- R54只新增本模块r11，其余33个模块逐项继承R53；Godot产品文件变化、验证工具可执行行为变化和Godot运行次数均为0。本发布不授权后继实现或产品验证，不自动启动下一任务。
- Return/Exit（返回／退出）的`independently_verified`（独立验证）仍未建立；既有`implemented`（已实现）、`semantic_reviewed`（语义复审）与`accepted`（用户接受）沿原证据保留。共享验证执行核心整体PASS仍未建立，D4A最终停止边界不变。
- 后续通过不证明自然完成五波胜利、主城归零失败、正常速度真人完整关卡或共享验证执行核心整体通过。
""",
    )

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    revision_path = "domains/eng/ENG-RUN-VALIDATION-001/r0011.md"
    replacements = {
        "ENG-RUN-VALIDATION-001": replacement(parent_modules["ENG-RUN-VALIDATION-001"], 11, revision_path, repo)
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
                "scope": "Return/Exit产品矩阵唯一证据根、授权阶段占用、预规格与机械回执",
                "exclusions": "Godot运行、产品或消费者修改、业务判定、后继任务自动启动",
                "status": "published",
                "change_type": "semantic",
            }
            break
    else:
        raise RuntimeError("ENG-RUN-VALIDATION-001 missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = authorized_layout_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "return_exit_product_matrix_authorized_layout": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-product-matrix-authorized-layout-evidence.json"
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_return_exit_product_matrix_authorized_layout_contract",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        "user_approval_path": USER_APPROVAL_REL,
        "user_approval_sha256": digest(repo / USER_APPROVAL_REL),
        "stop_evidence_path": STOP_EVIDENCE_REL,
        "stop_evidence_sha256": digest(repo / STOP_EVIDENCE_REL),
        "stop_task_record_path": STOP_TASK_RECORD_REL,
        "stop_task_record_sha256": digest(repo / STOP_TASK_RECORD_REL),
        **contract,
    }
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["return_exit_product_matrix_authorized_layout_evidence"] = evidence_name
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

