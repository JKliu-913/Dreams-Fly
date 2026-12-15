#!/usr/bin/env python3
"""Build immutable R45 high-impact uncertainty three-way review release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R45-HIGH-IMPACT-UNCERTAINTY-THREE-WAY-REVIEW-01"
PARENT = "CH01-R44-STATUS-META-DRAFT-DESIGN-01"
CUTOVER_PARENT = "af6824f3c26b9b57337f32e6dc5c64832232d9f5"
TASK_ID = "GOV-HIGH-IMPACT-UNCERTAINTY-THREE-WAY-REVIEW-01"
REVIEW_REL = "docs/reviews/gov_high_impact_uncertainty_three_way_review_01/README.md"


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def boundary() -> dict:
    return {
        "triggered_formal_outcomes": [
            "product_design_or_implementation",
            "validation_method_or_oracle",
            "failure_classification",
            "task_state",
            "commit_or_merge_decision",
            "user_acceptance",
            "formal_conclusion",
        ],
        "review_parties": [
            "planning_window",
            "relevant_professional_execution_window",
            "management_window",
        ],
        "required_output_fields": [
            "proposition",
            "known_evidence",
            "missing_evidence",
            "misjudgment_impact",
            "options",
            "party_conclusions_and_counterevidence",
            "owner",
            "user_decision_required",
        ],
        "unresolved_round_limit": 2,
        "unresolved_routes_to_user_by_management": True,
        "review_incomplete_freezes": [
            "product_change",
            "validation_oracle_change",
            "failure_classification_change",
            "task_state_change",
            "commit",
            "merge",
            "derived_task",
        ],
        "review_resets_failures_usage_or_evidence": False,
        "mechanical_facts_require_direct_verification": True,
        "isolated_hypothesis_may_change_formal_conclusion": False,
        "majority_vote_allowed": False,
        "task_rename_bypass_allowed": False,
        "new_lifecycle_state_added": False,
        "new_failure_classification_added": False,
        "new_standing_window_added": False,
        "context_guard_implemented": False,
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))

    module_path = doc_root / "domains/gov/GOV-CLOSEOUT-001/r0005.md"
    replacement = {
        "module_id": "GOV-CLOSEOUT-001",
        "title": "停止、复盘与节点收口",
        "domain": "GOV",
        "revision": 5,
        "path": "domains/gov/GOV-CLOSEOUT-001/r0005.md",
        "sha256": digest(module_path),
        "git_blob": blob(module_path),
        "dependencies": ["GOV-TASK-LIFECYCLE-001"],
        "related": ["ENG-RUN-VALIDATION-001"],
    }
    modules = [
        replacement if item["module_id"] == "GOV-CLOSEOUT-001" else dict(item)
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
        if item["module_id"] == "GOV-CLOSEOUT-001":
            catalog["modules"][index] = {
                **item,
                **replacement,
                "owner": "当前管理窗口",
                "scope": "停止条件、用量预算、高影响不确定事实会审、节点复盘、证据语义和任务收口",
                "exclusions": "具体节点完成度、测试计数、账户计费归因和专业内容决定",
                "status": "published",
                "change_type": "semantic",
            }
            break
    else:
        raise RuntimeError("GOV-CLOSEOUT-001 missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    review_boundary = boundary()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": ["GOV-CLOSEOUT-001"],
        "unchanged_module_count": 33,
        "high_impact_uncertainty_review_boundary": review_boundary,
    })
    write_json(plan_path, plan)

    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "high_impact_uncertainty_three_way_review_governance",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        **review_boundary,
    }
    evidence_name = "high-impact-uncertainty-three-way-review-evidence.json"
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["high_impact_uncertainty_review_evidence"] = evidence_name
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

