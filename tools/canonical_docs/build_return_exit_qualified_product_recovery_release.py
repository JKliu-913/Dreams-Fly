#!/usr/bin/env python3
"""Build immutable R56 Return/Exit qualified product-recovery contract release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R56-RETURN-EXIT-QUALIFIED-PRODUCT-RECOVERY-01"
PARENT = "CH01-R55-RETURN-EXIT-HARNESS-REHABILITATION-01"
CUTOVER_PARENT = "23b710695bce2d0da5d0c835824cf974ee851352"
TASK_ID = "CH01-RETURN-EXIT-QUALIFIED-PRODUCT-RECOVERY-CONTRACT-01"
REVIEW_REL = "docs/reviews/ch01_return_exit_qualified_product_recovery_contract_01/design_review.md"
USER_APPROVAL_REL = "docs/reviews/ch01_return_exit_qualified_product_recovery_contract_01/user_approval.md"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_qualified_product_recovery_release.py",
    "tools/canonical_docs/test_return_exit_qualified_product_recovery_release.py",
    "tools/canonical_docs/test_return_exit_harness_rehabilitation_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0013.md",
    f"项目通用资料/正式文档/releases/{RELEASE}.json",
    "项目通用资料/正式文档/releases/CURRENT",
    "项目通用资料/正式文档/releases/release-index.json",
    "项目通用资料/项目记忆/当前状态.md",
    "项目通用资料/项目记忆/待办.md",
    "项目通用资料/项目记忆/执行回传记录.md",
    "项目通用资料/项目记忆/任务生命周期/active-index.json",
}
ALLOWED_CHANGED_PREFIXES = (
    "docs/reviews/ch01_return_exit_qualified_product_recovery_contract_01/",
    f"项目通用资料/正式文档/releases/{RELEASE}-assets/",
    "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-QUALIFIED-PRODUCT-RECOVERY-CONTRACT-01/",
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
        raise RuntimeError("R56 contract change scope escaped allowlist: " + ", ".join(unexpected))


def qualified_product_recovery_contract() -> dict:
    return {
        "scope": {
            "batch": "return_exit_qualified_product_recovery_contract_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False,
            "contract_change_scope_guard_passed": True,
        },
        "preserved_history": {
            "old_acceptance_target_id": "return_exit_first_version_explicit_token_consumer_recovery",
            "non_convergence_count": 2,
            "authorization_revision_3_allowed": False,
            "direct_old_matrix_rerun_allowed": False,
            "new_identity_resets_history": False,
            "old_evidence_rewritten_or_deleted": False,
        },
        "r55_qualification_fact": {
            "task_id": "CH01-RETURN-EXIT-HARNESS-REHABILITATION-QUALIFICATION-01",
            "acceptance_target_id": "return_exit_explicit_token_consumer_harness_rehabilitation",
            "authorization_revision": 1,
            "cold_import_count": 1,
            "harness_qualification_count": 1,
            "product_matrix_count": 0,
            "automatic_retry_count": 0,
            "godot_project_process_count": 2,
            "screenshot_count": 0,
            "qualified": True,
            "proves": ["consumer_parse", "minimum_project_load", "result_structure_contract"],
            "does_not_prove": [
                "return_exit_product_behavior",
                "return_exit_independent_validation",
                "shared_validation_core_overall_pass",
            ],
            "reusable_as_future_product_prerequisite": False,
        },
        "successor_tasks": {
            "implementation_task_id": "CH01-RETURN-EXIT-AUTHORIZATION-IDENTITY-EXTERNALIZATION-IMPLEMENTATION-01",
            "implementation_scope": [
                "authorization_identity_externalization",
                "canonical_evidence_root_identity_derivation",
                "r56_route_manifest",
                "offline_failure_closed_tests",
            ],
            "implementation_product_files_changed": False,
            "implementation_godot_runs": 0,
            "validation_task_id": "CH01-RETURN-EXIT-FIRST-VERSION-QUALIFIED-PRODUCT-RECOVERY-01",
            "acceptance_target_id": "return_exit_first_version_qualified_harness_product_recovery",
            "authorization_revision": 1,
            "new_target_is_explicit_successor": True,
            "old_non_convergence_history_preserved": True,
            "tasks_strictly_serial": True,
            "separate_lifecycle_authorizations_required": True,
        },
        "identity_externalization_contract": {
            "authorization_sources": ["canonical_evidence_root_identity_marker", "r56_route_manifest"],
            "stage": "product_validation",
            "case_manifest_is_authorization_source": False,
            "arbitrary_acceptance_target_allowed": False,
            "old_acceptance_target_reuse_allowed": False,
            "wrong_task_or_revision_allowed": False,
            "path_escape_or_symlink_allowed": False,
            "duplicate_stage_reservation_allowed": False,
            "spec_drift_allowed": False,
            "missing_identity_allowed": False,
            "consumer_result_identity_must_match": True,
        },
        "validation_chain": {
            "stage_order": ["evidence_root_preparation", "cold_import", "harness_qualification", "product_validation"],
            "budget": {
                "cold_import_max": 1,
                "harness_qualification_max": 1,
                "product_matrix_max": 1,
                "product_matrix_case_count": 20,
                "expected_screenshot_count": 8,
                "godot_project_process_max": 22,
                "automatic_retries": 0,
            },
            "failure_stops_without_same_task_repair_or_rerun": True,
            "product_and_harness_frozen_during_validation": True,
            "original_viewport_images_require_individual_review": True,
        },
        "preserved_conclusions": {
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
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0012.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0013.md",
        13,
        "> PUBLISHED（已发布）：本修订继承R55全部验证与停止边界，冻结用户批准的Return/Exit资格后完整产品恢复路线、授权身份外置及一次性1／1／1／0验证链；旧修订保持不可变。",
        """
## R56 Return/Exit 资格后完整产品恢复合同

### 历史与用户决定

- 原`acceptance_target_id=return_exit_first_version_explicit_token_consumer_recovery`已发生两次未收敛；禁止`authorization_revision=3`、禁止直接重跑原Product Validation（产品验证）矩阵，且新任务、工作树、`run_id`（运行编号）或目标名称不得解释为清零历史。
- R55独立Harness Qualification（验证器资格）已按cold import（冷导入）1次、资格1次、产品矩阵0次、自动重试0次、Godot（游戏引擎）项目进程2个和截图0张通过；该PASS只证明消费者解析、最低项目装载和结果结构合同，不证明Return/Exit产品行为或产品独立验证，也不能直接复用为新身份的产品前序证据。
- 用户已在上述历史完整保留的前提下选择完整恢复路线。新目标是旧目标的显式后继，不覆盖旧任务记录、停止分类、日志或证据。

### 授权身份外置

- 离线实现任务固定为`CH01-RETURN-EXIT-AUTHORIZATION-IDENTITY-EXTERNALIZATION-IMPLEMENTATION-01`。它只允许修改产品矩阵规格构造器、编排器、R56路线清单及离线测试；Godot产品文件变化0、Godot运行0次。
- 规格与编排不得再写死旧任务编号、旧验收目标或授权修订2。授权身份只能由`canonical_evidence_root_identity_marker`（规范证据根身份标记）与R56路线清单共同派生；`stage`固定为`product_validation`。
- R56路线清单冻结新验收目标、授权修订1、既有20个case（案例）、8张截图、消费者结果结构、terminal marker（终点标记）和旧目标两次停止关联。`case_manifest.json`（案例清单）只承担案例与截图oracle（判定依据），不得成为平行授权源。
- 任意目标、错误任务或修订、旧目标复用、路径逃逸、符号链接、重复阶段占用、规格漂移、身份缺失或消费者结果身份不一致必须在Godot启动前失败关闭。

### 新产品恢复身份与预算

- 独立产品验证任务固定为`CH01-RETURN-EXIT-FIRST-VERSION-QUALIFIED-PRODUCT-RECOVERY-01`、`acceptance_target_id=return_exit_first_version_qualified_harness_product_recovery`、`authorization_revision=1`。该新身份不重置旧目标累计两次未收敛事实。
- 阶段严格为唯一证据根准备→cold import最多1次→Harness Qualification最多1次→Product Validation矩阵最多1次；自动重试0。矩阵固定20个案例和8张1536×864／960×540真实视口原图，整个任务Godot项目进程上限22个。
- 任一环境、资格、身份、案例、超时、结构化结果或截图失败立即停止；不得在同一任务修改产品、验证器或环境后重跑。验证期间产品和验证器候选冻结。
- 20案例继续覆盖令牌与非法状态拒绝、暂停返回、两次大厅—战斗循环清理、胜负结算返回、大厅退出及战斗无退出入口；8张原图必须逐张语义复审，汇总图不能替代。

### 成果与串行边界

- 产品矩阵成功只新增Return/Exit的`independently_verified`（独立验证）；既有`implemented`（已实现）、`semantic_reviewed`（语义复审）和`accepted`（用户接受）沿原证据保留。
- 本恢复不证明自然完成五波胜利、主城归零失败、正常速度真人完整关卡或共享验证执行核心整体PASS（通过）。D4A停止边界保持不变。
- R56合同、身份外置实现和独立产品验证三个任务严格串行；每项分别取得结果提交、仅快进合入和机械收口授权。R56闭环后不得自动启动身份外置实现。
- R56只新增本模块r13，其余33个模块逐项继承R55；Godot产品文件变化、验证工具可执行行为变化和Godot运行次数均为0。
""",
    )

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    revision_path = "domains/eng/ENG-RUN-VALIDATION-001/r0013.md"
    replacements = {
        "ENG-RUN-VALIDATION-001": replacement(parent_modules["ENG-RUN-VALIDATION-001"], 13, revision_path, repo)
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
                "scope": "Return/Exit资格后完整产品恢复、授权身份外置与一次性验证链",
                "exclusions": "旧目标修订3、原矩阵直接重跑、产品修改、Godot运行或后继任务自动启动",
                "status": "published",
                "change_type": "semantic",
            }
            break
    else:
        raise RuntimeError("ENG-RUN-VALIDATION-001 missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = qualified_product_recovery_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "return_exit_qualified_product_recovery": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-qualified-product-recovery-evidence.json"
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_return_exit_qualified_product_recovery_contract",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        "user_approval_path": USER_APPROVAL_REL,
        "user_approval_sha256": digest(repo / USER_APPROVAL_REL),
        **contract,
    }
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["return_exit_qualified_product_recovery_evidence"] = evidence_name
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
    assert_contract_change_scope(repo)


if __name__ == "__main__":
    main()

