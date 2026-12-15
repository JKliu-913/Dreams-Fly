#!/usr/bin/env python3
"""Build immutable R70 Return/Exit embedded-input spec-chain recovery release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import make_revision, replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R70-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-SPEC-CHAIN-RECOVERY-01"
PARENT = "CH01-R69-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-RECOVERY-01"
CUTOVER_PARENT = "b27b8d6ca22c07604e2f33e457fc8d345917f268"
TASK_ID = "CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-SPEC-CHAIN-RECOVERY-CONTRACT-01"
REVIEW_ROOT = "docs/reviews/ch01_return_exit_embedded_window_input_spec_chain_recovery_contract_01"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]
ALLOWED_CHANGED_EXACT = {
    "tools/canonical_docs/build_return_exit_embedded_window_input_spec_chain_recovery_release.py",
    "tools/canonical_docs/test_return_exit_embedded_window_input_spec_chain_recovery_release.py",
    "tools/canonical_docs/test_return_exit_embedded_window_input_chain_recovery_release.py",
    "tools/canonical_docs/release_test_support.py",
    "tools/canonical_docs/validate_canonical_release.py",
    "项目通用资料/正式文档/catalog/module-catalog.json",
    "项目通用资料/正式文档/domains/eng/ENG-RUN-VALIDATION-001/r0027.md",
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
        ["git", "diff", "--name-only", "-z", CUTOVER_PARENT, "--"], cwd=repo, check=True, stdout=subprocess.PIPE
    ).stdout.split(b"\0")
    untracked = subprocess.run(
        ["git", "ls-files", "--others", "--exclude-standard", "-z"], cwd=repo, check=True, stdout=subprocess.PIPE
    ).stdout.split(b"\0")
    changed = sorted({item.decode("utf-8") for item in tracked + untracked if item})
    unexpected = [relative for relative in changed if not contract_path_allowed(relative)]
    if unexpected:
        raise RuntimeError("R70 contract change scope escaped allowlist: " + ", ".join(unexpected))


def recovery_contract() -> dict:
    return {
        "scope": {
            "batch": "return_exit_embedded_window_input_spec_chain_recovery_contract_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 33,
            "godot_product_files_changed": False,
            "observer_loader_consumer_case_files_changed": False,
            "godot_validation_executable_behavior_changed": False,
            "route_manifests_changed": False,
            "godot_runs": 0,
            "automatic_successor_start": False,
        },
        "predecessor_stop": {
            "task_id": "CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-QUALIFICATION-01",
            "acceptance_target_id": "return_exit_embedded_window_input_chain_observer_qualification",
            "authorization_revision": 1,
            "lifecycle_state": "已闭环",
            "canonical_baseline": "20d340dc0d467e14bde9a19cf14206c36a64c4ef",
            "result_commit": "e52263c7e39b9c5cb2de98637494350f89a53929",
            "mechanical_commit": CUTOVER_PARENT,
            "cold_import_count": 0,
            "harness_qualification_count": 0,
            "dialog_input_diagnostic_count": 0,
            "product_matrix_count": 0,
            "godot_project_process_count": 0,
            "screenshot_count": 0,
            "automatic_retry_count": 0,
            "failure_classification": "contract_gap",
            "failure_reason": "qualification_spec_construction_unavailable",
            "missing_capabilities": [
                "environment_readiness_spec_construction",
                "qualification_spec_derivation_from_real_cold_import_result",
                "prerequisite_result_binding",
                "engine_and_evidence_root_binding",
                "official_orchestration_entry",
            ],
            "outcomes_established": [],
            "task_reopen_allowed": False,
            "run_id_rerun_allowed": False,
            "counts_reset_by_successor": False,
            "cumulative_history_preserved": True,
        },
        "successor_identity": {
            "task_id": "CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-QUALIFICATION-RECOVERY-02",
            "acceptance_target_id": "return_exit_embedded_window_input_chain_observer_qualification",
            "authorization_revision": 2,
            "structural_successor_of_task": "CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-QUALIFICATION-01",
            "inherits_revision_1_zero_run_stop": True,
            "stage_sequence": ["environment_readiness", "harness_qualification"],
            "allowed_stages": ["environment_readiness", "harness_qualification"],
            "diagnostic_stage_allowed": False,
            "product_validation_stage_allowed": False,
            "four_field_identity_required": True,
        },
        "offline_implementation": {
            "task_id": "CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-SPEC-BUILDER-HARDENING-IMPLEMENTATION-01",
            "godot_runs": 0,
            "allowed_changes": ["r70_route_manifest", "deterministic_spec_builder", "offline_tests"],
            "product_changed": False,
            "observer_changed": False,
            "minimum_loader_changed": False,
            "diagnostic_consumer_changed": False,
            "qualification_fixture_or_assertion_changed": False,
            "shared_qualification_entry_changed": False,
            "r69_route_changed": False,
        },
        "evidence_root_and_identity": {
            "canonical_identity_marker_required": True,
            "identity_marker_fields": ["task_id", "acceptance_target_id", "authorization_revision"],
            "stage_source": "hash_protected_route_and_spec_builder",
            "authorization_identity_fields": ["task_id", "acceptance_target_id", "authorization_revision", "stage"],
            "run_id_role": "label_only_never_authorization",
            "normalized_lowercase_underscore_task_root_required": True,
            "arbitrary_output_directory_allowed": False,
            "symlink_allowed": False,
            "path_escape_allowed": False,
            "identity_marker_must_match_route_and_spec": True,
        },
        "environment_spec": {
            "stage": "environment_readiness",
            "build_before_stage_occupancy": True,
            "complete_validation_before_stage_occupancy": True,
            "binds": [
                "task_identity", "canonical_baseline", "candidate_head", "engine_identity",
                "route_manifest_hash", "cold_import_capture_tool_hash", "spec_builder_hash",
            ],
            "future_result_hash_prefill_allowed": False,
            "successful_terminal_required_for_qualification_derivation": True,
        },
        "qualification_spec": {
            "stage": "harness_qualification",
            "derive_only_from_verified_real_environment_spec_and_result": True,
            "binds": [
                "task_identity", "canonical_baseline", "candidate_head", "engine_identity",
                "environment_spec_hash", "environment_result_hash", "route_manifest_hash",
                "observer_source_hash", "minimum_loader_source_hash", "dependency_hashes",
                "qualification_entry_hash", "spec_builder_hash", "complete_execution_tool_hashes",
            ],
            "precomputed_or_future_prerequisite_hash_allowed": False,
            "serialization_round_trip_exact": True,
            "user_arguments_after_separator": True,
        },
        "occupancy_and_terminal": {
            "validate_before_occupy": True,
            "authorization_key": "task_id+acceptance_target_id+authorization_revision+stage",
            "exclusive_stage_occupancy": True,
            "one_terminal_after_occupancy": True,
            "terminal_required_for": ["success", "failure", "timeout", "exception"],
            "duplicate_occupancy_rejected": True,
            "run_id_change_cannot_reexecute": True,
            "unknown_impact_invalidates_evidence": True,
        },
        "qualification_budget": {
            "cold_import_max": 1,
            "harness_qualification_max": 1,
            "dialog_input_diagnostic_max": 0,
            "product_matrix_max": 0,
            "automatic_retry_max": 0,
            "godot_project_process_max": 2,
        },
        "offline_counterexamples": [
            "closed_revision_1_identity", "wrong_task", "wrong_target", "wrong_revision", "wrong_stage",
            "noncanonical_evidence_root", "identity_marker_drift", "path_escape", "symlink",
            "environment_prerequisite_drift", "engine_identity_drift", "candidate_head_drift",
            "route_hash_drift", "source_hash_drift", "tool_hash_drift", "future_hash_prefill",
            "duplicate_occupancy", "run_id_reexecution", "terminal_missing_after_failure", "no_engine_start",
        ],
        "serial_boundary": {
            "tasks": 3,
            "previous_closed_before_next": True,
            "separate_execution_submission_merge_and_closeout_authorizations_required": True,
            "automatic_successor_start": False,
            "account_usage_pause_delta_percentage_points": 10,
            "full_product_matrix_runs": 0,
            "existing_product_outcomes_preserved": True,
            "r69_observer_contract_preserved": True,
            "d4a_stop_boundary_preserved": True,
        },
    }


def _revise_module(doc_root: Path) -> None:
    make_revision(
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0026.md",
        doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0027.md",
        27,
        "> PUBLISHED（已发布）：R70嵌入窗口输入规格链恢复合同；末尾R70节冻结零运行停止事实、完整确定性规格链与授权修订2后继资格。",
        r'''
## R70 Return/Exit（返回／退出）嵌入窗口输入规格链恢复合同

### 零运行停止事实与后继身份

R69（第69版）观察器实现已闭环，但资格任务`CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-QUALIFICATION-01`在正式证据根、阶段占用和Godot（游戏引擎）启动前停止。其规格构造器缺少环境就绪规格、从真实冷导入结果派生资格规格、前序结果／引擎／证据根绑定及正式编排入口，分类为`contract_gap`（合同缺口）／`qualification_spec_construction_unavailable`（资格规格构造不可用），不证明观察器或产品失败。

停止事实固定为冷导入0、Harness Qualification（验证器资格）0、诊断0、Product Validation（产品验证）0、Godot项目进程0、截图0、自动重试0，四阶段成果均未建立。该任务已闭环且永久禁止重开；更换`run_id`（运行编号）不得增加机会，后继编号不得清零累计历史。

新资格后继固定`task_id=CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-QUALIFICATION-RECOVERY-02`、`acceptance_target_id=return_exit_embedded_window_input_chain_observer_qualification`、`authorization_revision=2`（授权修订2），只允许`environment_readiness`（环境就绪）和`harness_qualification`（验证器资格）两个阶段。诊断与产品矩阵均不授权。

### 确定性规格链与占用

离线实现任务固定`CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-SPEC-BUILDER-HARDENING-IMPLEMENTATION-01`，仅可新增R70受散列保护路线、确定性规格构造器与离线测试，Godot运行0次。产品、R69观察器、最低装载器、诊断消费者、夹具／断言、共享资格入口和R69路线保持字节不变。

规范证据根身份标记固定包含`task_id + acceptance_target_id + authorization_revision`（任务＋目标＋授权修订）三字段；`stage`（阶段）只能由受散列保护路线与规格构造器加入，最终阶段授权键才由`task_id + acceptance_target_id + authorization_revision + stage`四字段组成。任务根使用小写下划线规范形式。`run_id`只作标签，任意输出目录、符号链接、路径逃逸、旧闭环身份、错误任务／目标／修订／阶段均失败关闭。

环境规格必须在阶段占用前完成构造和完整验证，绑定任务身份、正式基线、候选提交、固定引擎身份、路线清单、冷导入采集器和规格构造器散列；不得预填未来结果散列。只有真实环境规格及其唯一成功终态通过身份、候选、引擎与散列核验，才可派生资格规格。

资格规格必须绑定任务身份、正式基线、候选提交、引擎身份、环境规格与真实结果散列、路线、观察器、最低装载器、依赖、正式资格入口、规格构造器及完整执行工具散列；序列化回读须深度精确一致，所有Godot用户参数位于`--`后。禁止预先计算或填入尚不存在的前序结果散列。

任何阶段都必须先验证规格再按四字段授权键排他占用；占用后的成功、失败、超时或异常均写入唯一终态。重复占用、改变运行编号重试、前序结果／引擎／候选／路线／源码／工具漂移或未知影响均使证据失效。

### 预算、离线验收与串行边界

后继资格预算为冷导入最多1次、资格最多1次、诊断0次、产品矩阵0次、自动重试0次，Godot项目进程上限2个。离线测试覆盖旧身份、错误身份和阶段、非规范根、标记漂移、路径逃逸、符号链接、前序／引擎／候选／路线／源码／工具漂移、未来散列预填、重复占用、运行编号扩权及失败后缺少终态，并证明实现任务Godot启动0次。

三项任务严格串行：R70合同→离线规格链实现→授权修订2独立资格。每项分别完成候选回传、策划复审、结果提交、严格仅快进合入、合入核验与第二笔机械收口；前项未闭环不启动后项。本合同不预授权实现或运行，不修改产品与R69验证行为，不建立观察器运行资格、正式大厅责任或Return/Exit产品独立验证。既有产品结论、D4A（第四阶段A切片）停止边界和全部历史继续保留。
''',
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
        parent_modules["ENG-RUN-VALIDATION-001"], 27,
        "domains/eng/ENG-RUN-VALIDATION-001/r0027.md", repo,
    )
    modules = [replacement_module if item["module_id"] == "ENG-RUN-VALIDATION-001" else dict(item) for item in parent_manifest["modules"]]

    assets = releases / f"{RELEASE}-assets"
    shutil.copytree(releases / f"{PARENT}-assets", assets, dirs_exist_ok=True)
    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    for index, item in enumerate(catalog["modules"]):
        if item["module_id"] == "ENG-RUN-VALIDATION-001":
            catalog["modules"][index] = {
                **item, **replacement_module,
                "scope": "R69零运行停止继承、确定性环境／资格规格链与授权修订2后继资格",
                "exclusions": "产品、观察器、最低装载器、消费者、案例、旧路线、Godot运行及自动后继",
                "status": "published", "change_type": "semantic",
            }
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = recovery_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE, "parent_release_id": PARENT, "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34, "changed_modules": CHANGED_MODULES, "unchanged_module_count": 33,
        "return_exit_embedded_window_input_spec_chain_recovery": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "return-exit-embedded-window-input-spec-chain-recovery-evidence.json"
    source_paths = {
        "review": REVIEW_ROOT + "/design_review.md",
        "user_approval": REVIEW_ROOT + "/user_approval.md",
        "architecture_review": REVIEW_ROOT + "/read_only_validation_architecture_review.md",
        "predecessor_task": "项目通用资料/项目记忆/任务生命周期/tasks/CH01-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-CHAIN-QUALIFICATION-01/task.json",
        "predecessor_stop": "docs/reviews/ch01_return_exit_embedded_window_input_chain_qualification_01/preflight_stop.md",
    }
    evidence = {"schema_version": 1, "task_id": TASK_ID, "evidence_kind": "user_approved_return_exit_embedded_window_input_spec_chain_recovery_contract", **contract}
    for label, relative in source_paths.items():
        evidence[f"{label}_path"] = relative
        evidence[f"{label}_sha256"] = digest(repo / relative)
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["return_exit_embedded_window_input_spec_chain_recovery_evidence"] = evidence_name
    fixed_inputs = {
        key: {"path": f"项目通用资料/正式文档/releases/{RELEASE}-assets/{name}", "sha256": digest(assets / name)}
        for key, name in fixed_names.items()
    }
    status_bytes = subprocess.run(
        ["git", "show", f"{CUTOVER_PARENT}:项目通用资料/项目记忆/当前状态.md"],
        cwd=repo, check=True, stdout=subprocess.PIPE,
    ).stdout
    manifest = {
        "schema_version": 3, "release_id": RELEASE, "status": "published",
        "authority": "canonical_markdown_modules", "cutover_parent_commit": CUTOVER_PARENT,
        "atomic_cutover_commit": "verified_by_git_parent_and_execution_return_not_self_referenced",
        "parent_release_id": PARENT, "modules": modules, "fixed_inputs": fixed_inputs,
        "historical_status_snapshot": {
            "historical_snapshot_only": True, "path": "项目通用资料/项目记忆/当前状态.md",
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

