#!/usr/bin/env python3
"""Build immutable R47 rogue-status D3 transactional route release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R47-ROGUE-STATUS-D3-TRANSACTIONAL-ROUTE-01"
PARENT = "CH01-R46-VALIDATION-EXECUTION-CONTRACT-CONSOLIDATION-01"
CUTOVER_PARENT = "e6918f330015606722fa52344ff9d851396abe42"
TASK_ID = "CH01-ROGUE-STATUS-D3-TRANSACTIONAL-ROUTE-FREEZE-01"
REVIEW_REL = "docs/reviews/gdd_rogue_status_d3_transactional_route_freeze_01/README.md"


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def route_contract() -> dict:
    return {
        "scope": {
            "batch": "D3",
            "status_type": "TIMED",
            "target_categories": ["tower", "hero", "enemy"],
            "player_ui_or_presentation_activated": False,
            "formal_values_activated": False,
            "later_batches_activated": False,
        },
        "repeat_rule": {
            "tower": "refresh_full_duration_no_numeric_or_layer_stacking",
            "hero": "refresh_full_duration_no_numeric_or_layer_stacking",
            "enemy": "refresh_full_duration_no_numeric_or_layer_stacking",
            "rank_changes_on_repeat": False,
            "effect_identity_source": "stable_status_id",
        },
        "transaction_owner": "D2_draft_core",
        "resolving_phase": "DRAFT_RESOLVING",
        "reentrant_confirmation_allowed": False,
        "execution_port": {
            "shape": "narrow_typed_synchronous",
            "await_allowed": False,
            "signals_allowed": False,
            "external_callbacks_allowed": False,
            "node_discovery_allowed": False,
        },
        "success_commit_order": [
            "port_applies_registry_effect",
            "D2_commits_infallible_local_state",
            "D2_publishes_confirmation_complete",
            "scene_resumes_combat",
        ],
        "failure_boundary": {
            "registry_side_effects": "zero",
            "offer_and_selection": "preserved",
            "draft_state": "open",
            "combat": "frozen",
            "skip_reroll_or_retry": False,
        },
        "typed_definition_builds_profile": True,
        "global_status_registry_public_api_changed": False,
        "scene_owns_can_apply_complete_transaction": False,
        "terminal_clear_from_resolving_allowed": True,
        "forbidden_reuse": [
            "RogueStatusSelectionApplicator",
            "RogueStatusD3SelectionApplicator",
            "EffectFactory",
            "old_product_patches",
            "old_wrappers",
            "old_frozen_specs",
            "archived_validation_entrypoints",
        ],
        "acceptance_continuity": {
            "same_acceptance_target_required": True,
            "prior_non_convergent_attempts": 2,
            "new_task_or_run_id_resets_count": False,
        },
        "future_run_budget": {
            "development_feedback": 0,
            "cold_import_max_if_host_missing_or_stale": 1,
            "harness_qualification_max": 1,
            "formal_product_matrix_max": 1,
            "automatic_retries": 0,
        },
        "top_level_failure_categories": [
            "production_defect", "harness_defect", "environment_defect",
            "contract_gap", "unclassified",
        ],
        "any_top_level_failure_stops": True,
        "implementation_authorized_by_release": False,
        "godot_runs_in_freeze_task": 0,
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
        "GD-ROGUE-STATUS-001": replacement(
            "GD-ROGUE-STATUS-001", "状态局外成长与局内三选一设计", "GD", 2,
            "domains/gd/GD-ROGUE-STATUS-001/r0002.md",
            ["GD-SCOPE-001", "GD-STATUS-001", "GD-FUTURE-001", "GD-RUN-FLOW-001", "GD-ECON-001"],
            ["ENG-ARCH-001", "ENG-STATUS-001", "ENG-ECON-001", "ENG-ROADMAP-001", "GD-LOBBY-001"],
        ),
        "ENG-STATUS-001": replacement(
            "ENG-STATUS-001", "状态效果运行与验证合同", "ENG", 4,
            "domains/eng/ENG-STATUS-001/r0004.md",
            ["ENG-ARCH-001", "GD-STATUS-001"],
            ["ENG-RUN-VALIDATION-001", "GD-ROGUE-STATUS-001"],
        ),
        "ENG-ARCH-001": replacement(
            "ENG-ARCH-001", "系统架构与数据所有权", "ENG", 6,
            "domains/eng/ENG-ARCH-001/r0006.md",
            ["GD-SCOPE-001"],
            ["ENG-RUN-VALIDATION-001", "GD-FUTURE-001", "GD-ROGUE-STATUS-001", "ENG-STATUS-001"],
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
        "GD-ROGUE-STATUS-001": {
            "owner": "策划设计窗口",
            "scope": "状态图鉴、单局状态池、毅力触发、三选一、重选、重复规则与D1至D6设计边界",
            "exclusions": "具体实现、正式状态数值、正式玩家界面与正式表现",
        },
        "ENG-STATUS-001": {
            "owner": "游戏代码设计窗口",
            "scope": "类型化状态合同、D2事务所有权、窄D3执行端口、状态注册表边界与失败原子性",
            "exclusions": "玩法选择、正式数值、玩家界面与具体产品完成度",
        },
        "ENG-ARCH-001": {
            "owner": "游戏代码设计窗口",
            "scope": "系统分层、数据所有权、状态选择到执行的调用方向与场景职责",
            "exclusions": "玩法内容、正式数值、美术与用户接受结论",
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

    transactional_route = route_contract()
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 34,
        "changed_modules": ["GD-ROGUE-STATUS-001", "ENG-STATUS-001", "ENG-ARCH-001"],
        "unchanged_module_count": 31,
        "rogue_status_d3_transactional_route": transactional_route,
    })
    write_json(plan_path, plan)

    evidence = {
        "schema_version": 1,
        "task_id": TASK_ID,
        "evidence_kind": "rogue_status_d3_transactional_route_freeze",
        "review_path": REVIEW_REL,
        "review_sha256": digest(repo / REVIEW_REL),
        **transactional_route,
    }
    evidence_name = "rogue-status-d3-transactional-route-freeze-evidence.json"
    write_json(assets / evidence_name, evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["rogue_status_d3_transactional_route_evidence"] = evidence_name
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

