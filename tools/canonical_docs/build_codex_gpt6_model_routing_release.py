#!/usr/bin/env python3
"""Build immutable R72 GPT-6 model-routing release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from build_return_exit_independent_validation_recovery_release import replacement, write_json
from validate_canonical_release import digest


RELEASE = "CH01-R72-CODEX-GPT6-MODEL-ROUTING-01"
PARENT = "CH01-R71-CANONICAL-BASELINE-HYGIENE-RECOVERY-01"
CUTOVER_PARENT = "554becd2f99fde97516765507e5a7de0fbe9cc36"
TASK_ID = "GOV-CODEX-GPT6-MODEL-ROUTING-01"
REVIEW_ROOT = "docs/reviews/gov_codex_gpt6_model_routing_01"
CHANGED_MODULES = ["ENG-RUN-VALIDATION-001"]


def routing_contract() -> dict:
    return {
        "scope": {
            "future_new_dispatches_only": True,
            "default_recommendation": "gpt-6-sol",
            "select_by_task_shape_not_window": True,
            "r70_r27_r71_and_existing_dispatches_frozen": True,
            "window_persistent_defaults_remotely_changed": False,
            "window_roles_changed": False,
            "lifecycle_algorithm_changed": False,
            "godot_or_game_content_changed": False,
        },
        "routing": {
            "mechanical_or_small_explicit": {"model": "gpt-6-luna", "effort": ["low", "medium"]},
            "ordinary_implementation": {"model": "gpt-6-sol", "effort": ["medium"]},
            "cross_module_or_complex_validation": {"model": "gpt-6-sol", "effort": ["high"]},
            "architecture_unknown_cause_high_risk": {"model": "gpt-6-astra", "effort": ["high"]},
        },
        "limits": {
            "maximum_reasoning_effort": "high",
            "standard_speed_fast_off": True,
            "silent_downgrade_allowed": False,
            "unavailable_model_blocks_task": True,
            "availability_source": "current_codex_interface_and_workspace_rollout",
            "remote_persistent_default_claim_allowed": False,
            "discussion_messages_apply_model_override": False,
            "formal_visual_output_uses_imagegen": True,
        },
        "usage_gate": {
            "account_week_used_percent_at_start": 64,
            "hard_pause_at_used_percent": 74,
            "measurement_confidence": "account_delta_visible_conservative_upper_bound",
            "task_exact_attribution_claimed": False,
        },
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    module_path = doc_root / "domains/eng/ENG-RUN-VALIDATION-001/r0029.md"
    if not module_path.is_file():
        raise RuntimeError("missing ENG-RUN-VALIDATION-001 r29")

    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_modules = {item["module_id"]: item for item in parent_manifest["modules"]}
    replacement_module = replacement(
        parent_modules["ENG-RUN-VALIDATION-001"], 29,
        "domains/eng/ENG-RUN-VALIDATION-001/r0029.md", repo,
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
                "scope": "既有单局验证合同与 R72 之后新正式派单的 GPT-6 任务形状路由",
                "exclusions": "R70/r27/R71 历史配置、既有派单改写、窗口持久 UI 设置、玩法与 Godot 生产内容",
                "status": "published",
                "change_type": "semantic",
            }
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    contract = routing_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": CHANGED_MODULES,
        "unchanged_module_count": 33,
        "codex_gpt6_model_routing": contract,
    })
    write_json(plan_path, plan)

    evidence_name = "codex-gpt6-model-routing-evidence.json"
    source_paths = {
        "review": REVIEW_ROOT + "/README.md",
    }
    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "user_authorized_planning_reviewed_codex_gpt6_model_routing",
        **contract,
    }
    for label, relative in source_paths.items():
        evidence[f"{label}_path"] = relative
        evidence[f"{label}_sha256"] = digest(repo / relative)
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["codex_gpt6_model_routing_evidence"] = evidence_name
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

