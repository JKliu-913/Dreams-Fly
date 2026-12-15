#!/usr/bin/env python3
"""Build immutable R31 design-source coverage release."""

from __future__ import annotations

import hashlib
import json
import re
import shutil
import subprocess
from pathlib import Path


RELEASE = "CH01-R31-DESIGN-SOURCE-COVERAGE-01"
PARENT = "CH01-R30-LEGACY-DESIGN-RECOVERY-01"
CUTOVER_PARENT = "730f6056d027109d8df7e894f5010d5fac4442c0"
MODULE = "GOV-SOURCE-ROUTING-001"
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


def build_r30_evidence(repo: Path) -> dict:
    root = repo / "docs/reviews/gdd_legacy_design_recovery_01"
    readme = root / "README.md"
    matrix = root / "source-section-disposition.md"
    source_pattern = re.compile(r"^\| ([^|]+\.docx) \| `([0-9a-f]{64})` \|", re.MULTILINE)
    sources = [
        {"name": match.group(1).strip(), "sha256": match.group(2)}
        for match in source_pattern.finditer(readme.read_text(encoding="utf-8"))
    ]
    rows = [
        line for line in matrix.read_text(encoding="utf-8").splitlines()
        if line.startswith("| `SRC")
    ]
    if len(sources) != 11 or len(rows) != 181:
        raise RuntimeError("R30 stable audit count mismatch")
    return {
        "schema_version": 1,
        "evidence_kind": "legacy_recovery_structural_evidence_only",
        "release_id": PARENT,
        "declared_source_count": 11,
        "matrix_row_count": 181,
        "readme_path": readme.relative_to(repo).as_posix(),
        "readme_sha256": digest(readme),
        "matrix_path": matrix.relative_to(repo).as_posix(),
        "matrix_sha256": digest(matrix),
        "sources": sources,
        "future_manual_allowlist": False,
        "machine_discovery_proof": False,
        "grouped_rows_are_future_section_schema": False,
        "note": "R30 行数按历史审计表原始行计；未来任务必须重新机器发现并逐来源章节处置。",
    }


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
        if item["module_id"] == MODULE:
            relative = f"domains/gov/{MODULE}/r0004.md"
            module_path = doc_root / relative
            item.update({
                "revision": 4,
                "path": relative,
                "sha256": digest(module_path),
                "git_blob": blob(module_path),
            })
            catalog_item.update(item)
            catalog_item.update({
                "scope": "事实源优先级、正式基线、任务记录、兼容入口与设计来源覆盖",
                "exclusions": "动态项目状态、玩法解释与设计采用决定",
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
        "changed_modules": [MODULE],
        "unchanged_module_count": 30,
        "design_source_coverage_boundary": {
            "future_tasks_only": True,
            "machine_discovery_roots_required": True,
            "manual_source_allowlist_sufficient": False,
            "included_section_exactly_one_disposition": True,
            "supersede_or_retire_formal_basis_required": True,
            "pending_current_entry_reachability_required": True,
            "downgrade_before_validation_forbidden": True,
            "r30_audit_is_structural_evidence_not_future_allowlist": True,
        },
    })
    write_json(assets / "task-order-plan.json", plan)

    schema_source = repo / "tools/canonical_docs/design-source-coverage-schema.json"
    shutil.copy2(schema_source, assets / "design-source-coverage-schema.json")
    tools_contract = {
        "schema_version": 1,
        "authority": "immutable_source_coverage_tool_hash_contract",
        "tools": [
            {"path": path.relative_to(repo).as_posix(), "sha256": digest(path)}
            for path in (
                repo / "tools/canonical_docs/build_design_source_inventory.py",
                repo / "tools/canonical_docs/validate_design_source_coverage.py",
            )
        ],
    }
    write_json(assets / "design-source-coverage-tools.json", tools_contract)
    write_json(assets / "r30-source-coverage-evidence.json", build_r30_evidence(repo))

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

