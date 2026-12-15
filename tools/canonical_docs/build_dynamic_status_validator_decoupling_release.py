#!/usr/bin/env python3
"""Build immutable R52 dynamic-status validator decoupling release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R52-DYNAMIC-STATUS-VALIDATOR-DECOUPLING-01"
PARENT = "CH01-R51-CANONICAL-TRUTH-VALIDATION-RECOVERY-01"
CUTOVER_PARENT = "8fa279a79550a66cadde3145de5b28012e33a439"
TASK_ID = "CH01-DYNAMIC-STATUS-VALIDATOR-DECOUPLING-GOVERNANCE-01"
REVIEW_REL = "docs/reviews/ch01_dynamic_status_validator_decoupling_governance_01/design_review.md"
USER_APPROVAL_REL = "docs/reviews/ch01_dynamic_status_validator_decoupling_governance_01/user_approval.md"
CHANGED_MODULES = ["GOV-DOC-SYNC-001"]


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def decoupling_contract() -> dict:
    return {
        "scope": {
            "batch": "dynamic_status_validator_decoupling_governance_only",
            "changed_modules": CHANGED_MODULES,
            "godot_product_files_changed": False,
            "godot_validation_tools_changed": False,
            "godot_runs": 0,
            "prior_dynamic_candidate_applied": False,
        },
        "dynamic_timestamp": {
            "metadata_is_immutable_release_input": False,
            "required_line": "更新时间：YYYY-MM-DD",
            "exactly_one": True,
            "strict_calendar_date": True,
            "historical_date_equality_required": False,
            "wall_clock_freshness_checked": False,
            "semantic_facts_checked_separately": True,
            "r51_status_updated_on_role": "historical_release_evidence_only",
        },
        "successor_boundary": {
            "source_task_id": "CH01-DYNAMIC-STATE-REAL-ENVIRONMENT-QUALIFICATION-SYNC-01",
            "dynamic_sync_automatic": False,
            "separate_replay_and_validation_required": True,
            "product_task_authorized": False,
        },
    }


def replacement(old: dict) -> dict:
    path = "domains/gov/GOV-DOC-SYNC-001/r0003.md"
    module_path = Path(__file__).resolve().parents[2] / "项目通用资料/正式文档" / path
    return {
        "module_id": old["module_id"],
        "title": old["title"],
        "domain": old["domain"],
        "revision": 3,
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
    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    new_module = replacement(parent_modules["GOV-DOC-SYNC-001"])
    modules = [new_module if item["module_id"] == "GOV-DOC-SYNC-001" else dict(item) for item in parent_manifest["modules"]]

    assets = releases / f"{RELEASE}-assets"
    if assets.exists():
        shutil.rmtree(assets)
    shutil.copytree(releases / f"{PARENT}-assets", assets)

    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    for index, item in enumerate(catalog["modules"]):
        if item["module_id"] == "GOV-DOC-SYNC-001":
            catalog["modules"][index] = {
                **item,
                **new_module,
                "owner": "当前管理窗口",
                "scope": "正式文档同步、动态状态元数据及不可变发布证据解耦",
                "exclusions": "具体动态完成度、产品验收结论、Godot产品或验证工具行为",
                "status": "published",
                "change_type": "semantic",
            }
            break
    else:
        raise RuntimeError("GOV-DOC-SYNC-001 missing from parent catalog")
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = decoupling_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "dynamic_status_validator_decoupling": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "dynamic-status-validator-decoupling-evidence.json"
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_approved_dynamic_status_validator_decoupling_governance",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        "user_approval_path": USER_APPROVAL_REL,
        "user_approval_sha256": digest(repo / USER_APPROVAL_REL),
        **contract,
    }
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["dynamic_status_validator_decoupling_evidence"] = evidence_name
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

