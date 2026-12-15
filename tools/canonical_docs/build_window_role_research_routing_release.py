#!/usr/bin/env python3
"""Build immutable R38 window-role and design-gap routing release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R38-WINDOW-ROLE-RESEARCH-ROUTING-01"
PARENT = "CH01-R37-HERO-SYSTEM-DESIGN-01"
CUTOVER_PARENT = "a225379962fa8fb460aa5190dfe44ec3166ebbfe"
CHANGED = ("GOV-WINDOWS-001", "GOV-DESIGN-REVIEW-001")
REVIEW_REL = "docs/reviews/gov_window_role_research_routing_01/README.md"


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def module_item(
    doc_root: Path,
    module_id: str,
    title: str,
    revision: int,
    dependencies: list[str],
    related: list[str],
) -> dict:
    relative = f"domains/gov/{module_id}/r{revision:04d}.md"
    path = doc_root / relative
    return {
        "module_id": module_id,
        "title": title,
        "domain": "GOV",
        "revision": revision,
        "path": relative,
        "sha256": digest(path),
        "git_blob": blob(path),
        "dependencies": dependencies,
        "related": related,
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_assets = releases / f"{PARENT}-assets"
    assets = releases / f"{RELEASE}-assets"
    if assets.exists():
        shutil.rmtree(assets)
    shutil.copytree(parent_assets, assets)

    replacements = {
        "GOV-WINDOWS-001": module_item(
            doc_root,
            "GOV-WINDOWS-001",
            "窗口职责与外部顾问边界",
            4,
            ["GOV-SOURCE-ROUTING-001"],
            ["GOV-TASK-LIFECYCLE-001", "GOV-DESIGN-REVIEW-001"],
        ),
        "GOV-DESIGN-REVIEW-001": module_item(
            doc_root,
            "GOV-DESIGN-REVIEW-001",
            "用户设计复核与开发研究边界",
            3,
            ["GOV-WINDOWS-001"],
            ["GD-MARKET-CONTEXT-001"],
        ),
    }
    modules = [replacements.get(item["module_id"], dict(item)) for item in parent_manifest["modules"]]

    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    overrides = {
        "GOV-WINDOWS-001": {
            "owner": "当前管理窗口",
            "scope": "固定窗口岗位矩阵、自有任务路由、专业风险责任和外部顾问边界",
            "exclusions": "具体内容优先级、当前阶段、专业实现方案、研究预算与新生命周期状态",
        },
        "GOV-DESIGN-REVIEW-001": {
            "owner": "当前管理窗口",
            "scope": "用户设计复核、设计决定缺口分类、外部探索与开发研究权责",
            "exclusions": "具体设计结论、市场验证、研究来源预算与技术实现选择",
        },
    }
    for index, item in enumerate(catalog["modules"]):
        replacement = replacements.get(item["module_id"])
        if replacement is not None:
            catalog["modules"][index] = {
                **replacement,
                **overrides[item["module_id"]],
                "status": "published",
                "change_type": "semantic",
            }
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    boundary = {
        "role_matrix_complete": True,
        "self_dispatch_for_owned_task_forbidden": True,
        "community_research_routine_prerequisite": False,
        "missing_document_equals_missing_design_decision": False,
        "user_choice_required_before_gpt_exploration": True,
        "delivery_task_window_direction_match_required": True,
        "new_warning_gate_added": False,
        "lifecycle_algorithm_changed": False,
        "research_trigger_or_budget_changed": False,
    }
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 33,
        "changed_modules": list(CHANGED),
        "unchanged_module_count": 31,
        "window_role_research_routing_boundary": boundary,
    })
    write_json(plan_path, plan)

    review_path = repo / REVIEW_REL
    evidence = {
        "schema_version": 1,
        "task_id": "GOV-WINDOW-ROLE-RESEARCH-ROUTING-01",
        "evidence_kind": "window_role_research_and_design_gap_routing_review",
        "review_path": REVIEW_REL,
        "review_sha256": digest(review_path),
        **boundary,
    }
    write_json(assets / "window-role-research-routing-evidence.json", evidence)

    fixed_names = {
        "catalog": "module-catalog.json",
        "legacy_mapping": "source-to-module-map.json",
        "dynamic_dispositions": "dynamic-dispositions.json",
        "implementation_roadmap": "implementation-roadmap.md",
        "phase2_closeout": "phase2-closeout.md",
        "module_schema": "module-schema.md",
        "task_record_schema": "task-record-schema.json",
        "task_record_tools": "task-record-tools.json",
        "task_order_plan": "task-order-plan.json",
        "design_source_coverage_schema": "design-source-coverage-schema.json",
        "design_source_coverage_tools": "design-source-coverage-tools.json",
        "r30_source_coverage_evidence": "r30-source-coverage-evidence.json",
        "lobby_source_plan": "lobby-source-plan.json",
        "lobby_source_inventory": "lobby-source-inventory.json",
        "lobby_section_dispositions": "lobby-section-dispositions.json",
        "tower_meta_design_evidence": "tower-meta-design-evidence.json",
        "tower_meta_storage_deferral_evidence": "tower-meta-storage-deferral-evidence.json",
        "tower_choice_tooltip_evidence": "tower-choice-tooltip-evidence.json",
        "hero_system_design_evidence": "hero-system-design-evidence.json",
        "window_role_research_routing_evidence": "window-role-research-routing-evidence.json",
    }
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
    index_path = releases / "release-index.json"
    release_index = json.loads(index_path.read_text(encoding="utf-8"))
    release_index["releases"] = [item for item in release_index["releases"] if item["release_id"] != RELEASE]
    release_index["releases"].append({
        "release_id": RELEASE,
        "path": f"项目通用资料/正式文档/releases/{RELEASE}.json",
        "sha256": digest(manifest_path),
    })
    write_json(index_path, release_index)
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")


if __name__ == "__main__":
    main()

