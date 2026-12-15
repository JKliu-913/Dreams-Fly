#!/usr/bin/env python3
"""Build immutable R46 validation execution contract release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R46-VALIDATION-EXECUTION-CONTRACT-CONSOLIDATION-01"
PARENT = "CH01-R45-HIGH-IMPACT-UNCERTAINTY-THREE-WAY-REVIEW-01"
CUTOVER_PARENT = "e14f25182e56b5ff403ead1e5cbb4f50442b0285"
TASK_ID = "GOV-VALIDATION-EXECUTION-CONTRACT-CONSOLIDATION-01"
REVIEW_REL = "docs/reviews/gov_validation_execution_contract_consolidation_01/README.md"


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def contract() -> dict:
    return {
        "non_convergence": {
            "acceptance_target_attempt_limit": 2,
            "new_evidence_exception_allowed": False,
            "new_task_or_run_id_resets_count": False,
            "harness_rename_resets_count": False,
        },
        "stages": ["development_feedback", "harness_qualification", "formal_matrix"],
        "development_feedback_requires_predispatch_budget": True,
        "development_feedback_bypasses_stop_gate": False,
        "authorization_identity_fields": [
            "task_id",
            "acceptance_target_id",
            "authorization_revision",
            "stage",
        ],
        "run_id_is_authority": False,
        "controlled_entry_guarantee": "at_most_once",
        "global_exactly_once_claimed": False,
        "formal_matrix_automatic_retries": 0,
        "single_authoritative_pre_spec": True,
        "effective_spec_source": "deterministic_real_stage_results",
        "future_hash_prefill_allowed": False,
        "parallel_manual_spec_allowed": False,
        "evidence_layers": [
            "environment_readiness",
            "harness_qualification",
            "product_validation",
        ],
        "invalidation_policy": "explicit_dependencies_fail_closed",
        "unknown_missing_or_unclear_impact_invalidates": True,
        "python_change_always_requires_cold_import": False,
        "task_record_or_notice_change_triggers_godot": False,
        "receipt_dimensions": ["preparation", "execution", "product_judgment", "acceptance"],
        "receipt_dimensions_role": "telemetry_only",
        "top_level_failure_categories": [
            "production_defect",
            "harness_defect",
            "environment_defect",
            "contract_gap",
            "unclassified",
        ],
        "case_not_run_continue_requirements": [
            "infrastructure_healthy",
            "cases_independent",
            "predispatch_approved",
        ],
        "global_stop_markers": [
            "Parse Error",
            "SCRIPT ERROR",
            "freed-object",
            "ObjectDB leak",
            "shared_fixture_invalid",
            "environment_invalid",
            "top_level_failure",
        ],
        "qualification_entry": "tools/godot_validation/qualify_harness.py",
        "exit_zero_alone_passes": False,
        "check_only_role": "auxiliary_signal_only",
        "minimum_project_load_required_for_global_classes": True,
        "consumer_migration_expands_product_scope": False,
        "tool_pass_promotes_product_outcomes": False,
        "retained_evidence": ["raw_logs", "task_returns", "patches"],
        "retire_conditions": ["zero_callers", "replacement_reachable", "recoverable"],
        "godot_runs_in_governance_task": 0,
    }


def replacement(module_id: str, title: str, domain: str, revision: int, path: str,
                dependencies: list[str], related: list[str]) -> dict:
    module_path = Path(__file__).resolve().parents[2] / "项目通用资料/正式文档" / path
    return {
        "module_id": module_id,
        "title": title,
        "domain": domain,
        "revision": revision,
        "path": path,
        "sha256": digest(module_path),
        "git_blob": blob(module_path),
        "dependencies": dependencies,
        "related": related,
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))

    replacements = {
        "GOV-CLOSEOUT-001": replacement(
            "GOV-CLOSEOUT-001", "停止、复盘与节点收口", "GOV", 6,
            "domains/gov/GOV-CLOSEOUT-001/r0006.md",
            ["GOV-TASK-LIFECYCLE-001"], ["ENG-RUN-VALIDATION-001"],
        ),
        "ENG-RUN-VALIDATION-001": replacement(
            "ENG-RUN-VALIDATION-001", "单局实现与验证合同", "ENG", 6,
            "domains/eng/ENG-RUN-VALIDATION-001/r0006.md",
            ["GD-RUN-FLOW-001", "GD-RESULTS-001", "ENG-ARCH-001"],
            ["GD-FEEDBACK-001"],
        ),
    }
    modules = [replacements.get(item["module_id"], dict(item)) for item in parent_manifest["modules"]]

    assets = releases / f"{RELEASE}-assets"
    if assets.exists():
        shutil.rmtree(assets)
    shutil.copytree(releases / f"{PARENT}-assets", assets)

    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    catalog_metadata = {
        "GOV-CLOSEOUT-001": {
            "owner": "当前管理窗口",
            "scope": "停止条件、验证执行授权、用量预算、高影响不确定事实会审、节点复盘、证据语义和任务收口",
            "exclusions": "具体节点完成度、测试计数、账户计费归因和专业内容决定",
        },
        "ENG-RUN-VALIDATION-001": {
            "owner": "游戏代码设计窗口",
            "scope": "完整单局实现顺序、结果页验收、证据门禁、复杂运行与确定性验证执行",
            "exclusions": "当前PASS计数与用户接受结论",
        },
    }
    seen: set[str] = set()
    for index, item in enumerate(catalog["modules"]):
        module_id = item["module_id"]
        if module_id in replacements:
            catalog["modules"][index] = {
                **item,
                **replacements[module_id],
                **catalog_metadata[module_id],
                "status": "published",
                "change_type": "semantic",
            }
            seen.add(module_id)
    if seen != set(replacements):
        raise RuntimeError("target module missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    execution_contract = contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": ["ENG-RUN-VALIDATION-001", "GOV-CLOSEOUT-001"],
        "unchanged_module_count": 32,
        "validation_execution_contract": execution_contract,
    })
    write_json(plan_path, plan)

    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "validation_execution_contract_consolidation",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        **execution_contract,
    }
    evidence_name = "validation-execution-contract-evidence.json"
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["validation_execution_contract_evidence"] = evidence_name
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


if __name__ == "__main__":
    main()

