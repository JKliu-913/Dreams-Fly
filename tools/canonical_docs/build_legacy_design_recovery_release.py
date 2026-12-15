#!/usr/bin/env python3
"""Build the immutable R30 legacy-design recovery release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path


RELEASE = "CH01-R30-LEGACY-DESIGN-RECOVERY-01"
PARENT = "CH01-R29-DEVELOPMENT-RESEARCH-EVIDENCE-01"
CUTOVER_PARENT = "625d1b2dec6c274ca1bd601063f8632012ff135b"
CHANGED = {
    "GD-WORLD-001": {
        "revision": 3,
        "related": ["GD-SCOPE-001", "GD-FUTURE-001"],
        "scope": "世界观、单位身份、长期章节题材与叙事表现边界",
        "exclusions": "运行实现、当前完成度、旧关卡数值与资源交付状态",
    },
    "GD-FUTURE-001": {
        "revision": 3,
        "related": ["ENG-ROADMAP-001", "ENG-ARCH-001"],
        "scope": "尚未激活系统的已确认设计边界、历史设计记忆与进入条件",
        "exclusions": "当前激活状态、具体实现授权、未确认数值与旧版本进度",
    },
    "ENG-ARCH-001": {
        "revision": 4,
        "related": ["ENG-RUN-VALIDATION-001", "GD-FUTURE-001"],
        "scope": "运行架构、系统分解、数据边界、命名与迁移规则",
        "exclusions": "当前完成度、测试计数与设计方向",
    },
}
INHERITED_ASSETS = (
    "dynamic-dispositions.json",
    "implementation-roadmap.md",
    "module-schema.md",
    "phase2-closeout.md",
    "source-to-module-map.json",
    "task-record-schema.json",
    "task-record-tools.json",
)


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def blob(path: Path) -> str:
    data = path.read_bytes()
    return hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()


def write_json(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    parent_catalog = json.loads((doc_root / "catalog/module-catalog.json").read_text(encoding="utf-8"))
    parent_catalog_index = {item["module_id"]: item for item in parent_catalog["modules"]}

    assets = releases / f"{RELEASE}-assets"
    assets.mkdir(parents=True, exist_ok=True)
    parent_assets = releases / f"{PARENT}-assets"
    for name in INHERITED_ASSETS:
        shutil.copy2(parent_assets / name, assets / name)

    modules = []
    catalog_modules = []
    for parent_item in parent_manifest["modules"]:
        item = dict(parent_item)
        catalog_item = dict(parent_catalog_index[item["module_id"]])
        change = CHANGED.get(item["module_id"])
        if change:
            revision = change["revision"]
            relative = f"domains/{item['domain'].lower()}/{item['module_id']}/r{revision:04d}.md"
            module_path = doc_root / relative
            item.update({
                "revision": revision,
                "path": relative,
                "sha256": digest(module_path),
                "git_blob": blob(module_path),
                "related": change["related"],
            })
            catalog_item.update(item)
            catalog_item.update({
                "owner": catalog_item["owner"],
                "scope": change["scope"],
                "exclusions": change["exclusions"],
                "status": "published",
                "change_type": "semantic",
            })
        modules.append(item)
        catalog_modules.append(catalog_item)

    catalog = {
        "schema_version": 2,
        "authority_pointer": f"releases/{RELEASE}.json",
        "modules": catalog_modules,
    }
    write_json(assets / "module-catalog.json", catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    parent_plan = json.loads((parent_assets / "task-order-plan.json").read_text(encoding="utf-8"))
    plan = dict(parent_plan)
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "changed_modules": sorted(CHANGED),
        "unchanged_module_count": 28,
        "legacy_design_recovery_boundary": {
            "declared_source_count": 11,
            "section_disposition_rows": 181,
            "gameplay_implementation_activated": False,
            "unresolved_design_gaps_preserved": True,
            "fixed_manager_tree_required": False,
            "universal_debug_overlay_required": False,
        },
    })
    write_json(assets / "task-order-plan.json", plan)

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
    index = json.loads(index_path.read_text(encoding="utf-8"))
    index["releases"] = [item for item in index["releases"] if item["release_id"] != RELEASE]
    index["releases"].append({
        "release_id": RELEASE,
        "path": f"项目通用资料/正式文档/releases/{RELEASE}.json",
        "sha256": digest(manifest_path),
    })
    write_json(index_path, index)
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")


if __name__ == "__main__":
    main()

