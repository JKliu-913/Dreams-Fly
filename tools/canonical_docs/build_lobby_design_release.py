#!/usr/bin/env python3
"""Build immutable R32 lobby design-contract release and source coverage."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_design_source_coverage import build_inventory, canonical_json, validate_coverage


RELEASE = "CH01-R32-LOBBY-DESIGN-CONTRACT-01"
PARENT = "CH01-R31-DESIGN-SOURCE-COVERAGE-01"
CUTOVER_PARENT = "46e675142c1401ffd393020890ca3e92578e5729"
MODULE = "GD-LOBBY-001"
SOURCE_MODULE = "GD-FUTURE-001"
LOBBY_SECTION_TITLE = "14.2 Lobby（大厅）已确认的当前设计边界"
INHERITED_ASSETS = (
    "dynamic-dispositions.json",
    "implementation-roadmap.md",
    "module-schema.md",
    "phase2-closeout.md",
    "source-to-module-map.json",
    "task-record-schema.json",
    "task-record-tools.json",
    "design-source-coverage-schema.json",
    "design-source-coverage-tools.json",
    "r30-source-coverage-evidence.json",
)


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def blob(path: Path) -> str:
    data = path.read_bytes()
    return hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_catalog = json.loads((releases / f"{PARENT}-assets/module-catalog.json").read_text(encoding="utf-8"))

    assets = releases / f"{RELEASE}-assets"
    assets.mkdir(parents=True, exist_ok=True)
    parent_assets = releases / f"{PARENT}-assets"
    for name in INHERITED_ASSETS:
        shutil.copy2(parent_assets / name, assets / name)

    plan = {
        "schema_version": 1,
        "task_id": "CH01-LOBBY-DESIGN-CONTRACT-01",
        "discovery_roots": [{
            "path": "项目通用资料/正式文档/domains/gd/GD-FUTURE-001",
            "extensions": [".md"],
            "exclude_rules": [
                {"glob": "r0002.md", "basis": "旧不可变修订；大厅迁移以R31实际发布的r0003为唯一来源"},
            ],
        }],
        "current_entry_roots": ["项目通用资料/正式文档", "项目通用资料/项目记忆"],
    }
    inventory = build_inventory(repo, plan)
    source_plan = assets / "lobby-source-plan.json"
    source_inventory = assets / "lobby-source-inventory.json"
    source_dispositions = assets / "lobby-section-dispositions.json"
    write_json(source_plan, plan)
    write_json(source_inventory, inventory)

    included = [item for item in inventory["sources"] if item["included"]]
    if len(included) != 1 or included[0]["path"] != "项目通用资料/正式文档/domains/gd/GD-FUTURE-001/r0003.md":
        raise RuntimeError("lobby source discovery boundary mismatch")
    rows = []
    lobby_count = 0
    for section in included[0]["sections"]:
        is_lobby = section["title"] == LOBBY_SECTION_TITLE
        lobby_count += int(is_lobby)
        rows.append({
            "source_id": included[0]["source_id"],
            "section_id": section["section_id"],
            "action": "migrate_to_module",
            "target": f"module:{MODULE}@r1" if is_lobby else f"module:{SOURCE_MODULE}@r3",
            "basis_ref": None,
            "note": "大厅已确认边界迁入独立大厅模块" if is_lobby else "非大厅章节继续由原未来预留模块承担",
        })
    if lobby_count != 1:
        raise RuntimeError("lobby source section must resolve exactly once")
    disposition = {
        "schema_version": 1,
        "task_id": plan["task_id"],
        "inventory_sha256": digest(source_inventory),
        "dispositions": rows,
    }
    write_json(source_dispositions, disposition)

    module_path = doc_root / "domains/gd/GD-LOBBY-001/r0001.md"
    module_item = {
        "module_id": MODULE,
        "title": "大厅基础框架设计",
        "domain": "GD",
        "revision": 1,
        "path": "domains/gd/GD-LOBBY-001/r0001.md",
        "sha256": digest(module_path),
        "git_blob": blob(module_path),
        "dependencies": ["GD-SCOPE-001"],
        "related": ["GD-FUTURE-001", "ENG-ROADMAP-001", "ENG-ARCH-001"],
    }
    modules = [dict(item) for item in parent_manifest["modules"]] + [module_item]
    catalog_modules = [dict(item) for item in parent_catalog["modules"]] + [{
        **module_item,
        "owner": "策划设计窗口",
        "scope": "大厅基础界面、测试呈现、只读货币展示、入口展示与首批实现边界",
        "exclusions": "子系统规则、存档实现、正式美术音频、数值平衡与按钮跳转",
        "status": "published",
        "change_type": "semantic",
    }]
    catalog = {"schema_version": 2, "authority_pointer": f"releases/{RELEASE}.json", "modules": catalog_modules}
    write_json(assets / "module-catalog.json", catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    parent_plan = json.loads((parent_assets / "task-order-plan.json").read_text(encoding="utf-8"))
    release_plan = dict(parent_plan)
    release_plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 32,
        "changed_modules": [MODULE],
        "unchanged_module_count": 31,
        "lobby_design_boundary": {
            "design_contract_activated": True,
            "godot_implementation_activated": False,
            "visible_currency_ids": ["star_balance"],
            "display_only_entry_ids": ["level", "hero", "tower", "status", "reward", "settings"],
            "child_systems_activated": False,
            "formal_art_or_audio_activated": False,
        },
    })
    write_json(assets / "task-order-plan.json", release_plan)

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
    }
    fixed_inputs = {
        key: {"path": f"项目通用资料/正式文档/releases/{RELEASE}-assets/{name}", "sha256": digest(assets / name)}
        for key, name in fixed_names.items()
    }
    status_bytes = subprocess.run(
        ["git", "show", f"{CUTOVER_PARENT}:项目通用资料/项目记忆/当前状态.md"],
        cwd=repo, check=True, stdout=subprocess.PIPE,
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
    release_index_path = releases / "release-index.json"
    release_index = json.loads(release_index_path.read_text(encoding="utf-8"))
    release_index["releases"] = [item for item in release_index["releases"] if item["release_id"] != RELEASE]
    release_index["releases"].append({
        "release_id": RELEASE,
        "path": f"项目通用资料/正式文档/releases/{RELEASE}.json",
        "sha256": digest(manifest_path),
    })
    write_json(release_index_path, release_index)
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")
    validate_coverage(repo, source_plan, source_inventory, source_dispositions)


if __name__ == "__main__":
    main()

