#!/usr/bin/env python3
"""Build immutable R71 canonical-baseline hygiene recovery release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R71-CANONICAL-BASELINE-HYGIENE-RECOVERY-01"
PARENT = "CH01-R70-RETURN-EXIT-EMBEDDED-WINDOW-INPUT-SPEC-CHAIN-RECOVERY-01"
CUTOVER_PARENT = "56a374a22d2f3aeea921741dd9ea4fa2abd000c7"
TASK_ID = "GOV-CANONICAL-BASELINE-HYGIENE-RECOVERY-01"
REVIEW_ROOT = "docs/reviews/gov_canonical_baseline_hygiene_recovery_01"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]


def recovery_contract() -> dict:
    return {
        "scope": {
            "batch": "canonical_baseline_hygiene_recovery_only",
            "changed_modules": CHANGED_MODULES,
            "unchanged_module_count": 33,
            "gameplay_or_product_behavior_changed": False,
            "historical_release_bytes_changed": False,
            "model_routing_changed": False,
        },
        "startup_layer": {
            "limit_bytes": 39000,
            "high_level_dynamic_status_only": True,
            "removed_detail_remains_git_traceable": True,
        },
        "dynamic_snapshot_scan": {
            "authority_source": "releases/CURRENT immutable manifest",
            "current_module_set_scanned": True,
            "historical_published_revisions_immutable": True,
            "allowlist_added": False,
            "current_module_snapshot_injection_must_fail": True,
        },
        "gdscript_uid_pairing": {
            "exact_missing_sidecars_added": 15,
            "engine_version": "4.6.1.stable.official.14d19694e",
            "cold_import_exit_code": 0,
            "missing_sidecars_after": 0,
            "orphan_sidecars_after": 0,
            "untracked_import_sidecars_after": 0,
            "script_behavior_changed": False,
        },
        "serial_boundary": {
            "single_writer": True,
            "automatic_model_routing_successor_start": False,
            "frozen_r71_model_candidate_untouched": True,
        },
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    module_path = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0028.md"
    if not module_path.is_file():
        raise RuntimeError("missing clean ENG-RUN-VALIDATION-001 r28")

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    replacement_module = replacement(
        parent_modules["ENG-RUN-VALIDATION-001"], 28,
        "domains/eng/ENG-RUN-VALIDATION-001/r0028.md", repo,
    )
    modules = [
        replacement_module if item["module_id"] == "ENG-RUN-VALIDATION-001" else dict(item)
        for item in parent_manifest["modules"]
    ]

    assets = releases / f"{RELEASE}-assets"
    shutil.copytree(releases / f"{PARENT}-assets", assets, dirs_exist_ok=True)
    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    for index, item in enumerate(catalog["modules"]):
        if item["module_id"] == "ENG-RUN-VALIDATION-001":
            catalog["modules"][index] = {
                **item,
                **replacement_module,
                "scope": "长期运行与验证合同；动态任务事实仅由原生任务记录和实时状态承载",
                "exclusions": "任务编号、完成计数、发布时状态、后继进度及用户接受快照",
                "status": "published",
                "change_type": "semantic",
            }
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
        "unchanged_module_count": 33,
        "canonical_baseline_hygiene_recovery": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "canonical-baseline-hygiene-recovery-evidence.json"
    source_paths = {
        "dispatch": REVIEW_ROOT + "/dispatch.md",
    }
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "canonical_baseline_hygiene_recovery",
        **contract,
    }
    for label, relative in source_paths.items():
        evidence[f"{label}_path"] = relative
        evidence[f"{label}_sha256"] = digest(repo / relative)
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["canonical_baseline_hygiene_recovery_evidence"] = evidence_name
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

