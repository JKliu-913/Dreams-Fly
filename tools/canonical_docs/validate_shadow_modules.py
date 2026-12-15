#!/usr/bin/env python3
"""Fail-closed validation and targeted resolution for the shadow module tree."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path

from build_shadow_modules import extract_chunks


ID_RE = re.compile(r"^(GD|ENG|ART|GOV)-[A-Z0-9-]+-\d{3}$")
DOMAIN_DIRS = {"GD": "gd", "ENG": "eng", "ART": "art", "GOV": "gov"}
FRAGMENT_RE = re.compile(
    r"<!-- source-fragment (?P<meta>\{.*?\}) -->\n(?P<body>.*?)\n<!-- /source-fragment -->",
    re.DOTALL,
)


class ValidationError(RuntimeError):
    pass


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def file_digest(path: Path) -> str:
    return digest(path.read_bytes())


def format_links(items: list[str]) -> str:
    return "、".join(f"`{item}`" for item in items) if items else "无"


def index_unique_modules(modules: list[dict]) -> dict[str, dict]:
    indexed: dict[str, dict] = {}
    for module in modules:
        module_id = module.get("module_id", "")
        if not ID_RE.fullmatch(module_id):
            raise ValidationError(f"invalid module_id: {module_id}")
        if module_id in indexed:
            raise ValidationError(f"duplicate module_id: {module_id}")
        indexed[module_id] = module
    return indexed


def validate_links(indexed: dict[str, dict]) -> None:
    for module_id, module in indexed.items():
        domain = module.get("domain")
        if domain not in DOMAIN_DIRS or not module_id.startswith(f"{domain}-"):
            raise ValidationError(f"module domain mismatch: {module_id}")
        revision = module.get("revision")
        if not isinstance(revision, int) or isinstance(revision, bool) or revision < 1:
            raise ValidationError(f"invalid revision: {module_id}")
        expected_path = f"domains/{DOMAIN_DIRS[domain]}/{module_id}.md"
        if module.get("path") != expected_path:
            raise ValidationError(f"module path mismatch: {module_id}")
        for field in ("dependencies", "related"):
            links = module.get(field)
            if not isinstance(links, list):
                raise ValidationError(f"invalid {field}: {module_id}")
            if len(links) != len(set(links)):
                raise ValidationError(f"duplicate {field}: {module_id}")
            if module_id in links:
                raise ValidationError(f"self reference in {field}: {module_id}")
            unknown = sorted(set(links) - set(indexed))
            if unknown:
                label = "dependency" if field == "dependencies" else "related"
                raise ValidationError(f"unknown {label} {unknown} from {module_id}")


def dependency_order(indexed: dict[str, dict]) -> list[str]:
    visiting: set[str] = set()
    visited: set[str] = set()
    order: list[str] = []

    def visit(module_id: str) -> None:
        if module_id in visiting:
            raise ValidationError(f"dependency cycle at {module_id}")
        if module_id in visited:
            return
        visiting.add(module_id)
        for dependency in indexed[module_id].get("dependencies", []):
            if dependency not in indexed:
                raise ValidationError(f"unknown dependency {dependency} from {module_id}")
            visit(dependency)
        visiting.remove(module_id)
        visited.add(module_id)
        order.append(module_id)

    for module_id in indexed:
        visit(module_id)
    return order


def parse_fragments(text: str) -> dict[tuple[str, str], dict]:
    result: dict[tuple[str, str], dict] = {}
    for match in FRAGMENT_RE.finditer(text):
        metadata = json.loads(match.group("meta"))
        key = (metadata["source"], metadata["section"])
        if key in result:
            raise ValidationError(f"duplicate source fragment: {key}")
        body = match.group("body").strip()
        actual = digest(body.encode("utf-8"))
        if metadata["sha256"] != actual:
            raise ValidationError(f"fragment hash mismatch: {key}")
        result[key] = {"sha256": actual, "body": body}
    return result


def validate(repo: Path) -> dict:
    root = repo / "项目通用资料/正式文档"
    catalog = json.loads((root / "catalog/module-catalog.json").read_text(encoding="utf-8"))
    mapping = json.loads((root / "migration/source-to-module-map.json").read_text(encoding="utf-8"))
    manifests = list((root / "releases").glob("*.json"))
    if len(manifests) != 1:
        raise ValidationError(f"expected one shadow manifest, found {len(manifests)}")
    manifest = json.loads(manifests[0].read_text(encoding="utf-8"))
    if manifest.get("status") != "draft_shadow" or manifest.get("authority") != "none_shadow_only":
        raise ValidationError("shadow manifest must not claim canonical authority")

    indexed = index_unique_modules(catalog["modules"])
    validate_links(indexed)
    order = dependency_order(indexed)
    manifest_index = index_unique_modules(manifest["modules"])
    if set(indexed) != set(manifest_index):
        raise ValidationError("catalog and manifest module sets differ")
    plan_path = repo / "tools/canonical_docs/shadow-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    expected_build_plan = {"path": "tools/canonical_docs/shadow-plan.json", "sha256": file_digest(plan_path)}
    if mapping.get("build_plan") != expected_build_plan or manifest.get("build_plan") != expected_build_plan:
        raise ValidationError("build plan mismatch")
    commits = {plan.get("canonical_commit"), mapping.get("canonical_commit"), manifest.get("canonical_commit")}
    if len(commits) != 1:
        raise ValidationError("source commit mismatch")
    if manifest.get("release_id") != plan.get("shadow_release_id"):
        raise ValidationError("release id mismatch with build plan")

    all_fragments: dict[tuple[str, str], dict] = {}
    for module_id, module in indexed.items():
        if module.get("status") != "shadow" or module.get("change_type") != "editorial":
            raise ValidationError(f"unexpected Phase 1 module lifecycle metadata: {module_id}")
        if not isinstance(module.get("successors"), list):
            raise ValidationError(f"invalid successors metadata: {module_id}")
        path = root / module["path"]
        if not path.is_file():
            raise ValidationError(f"missing module file: {path}")
        text = path.read_text(encoding="utf-8")
        required_lines = [
            f"# {module_id}（{module['title']}）",
            f"- module_id（模块编号）：`{module_id}`",
            f"- 中文名称：{module['title']}",
            f"- domain（逻辑域）：`{module['domain']}`",
            f"- revision（修订号）：`{module['revision']}`",
            f"- owner（所有者）：{module['owner']}",
            f"- 适用范围：{module['scope']}",
            f"- 永久排除：{module['exclusions']}",
            f"- dependencies（硬依赖）：{format_links(module['dependencies'])}",
            f"- related（关联）：{format_links(module['related'])}",
            "- status（状态）：`shadow`（影子）",
            "- change_type（变更类型）：`editorial`（编辑迁移）",
            "- successors（后继模块）：无",
        ]
        for line in required_lines:
            if line not in text:
                raise ValidationError(f"module header mismatch in {module_id}: {line}")
        manifest_entry = manifest_index[module_id]
        if (
            manifest_entry.get("revision") != module["revision"]
            or manifest_entry.get("domain") != module["domain"]
            or manifest_entry.get("path") != module["path"]
            or manifest_entry.get("title") != module["title"]
        ):
            raise ValidationError(f"manifest mapping mismatch: {module_id}")
        if manifest_entry["sha256"] != file_digest(path):
            raise ValidationError(f"manifest hash mismatch: {module_id}")
        for key, value in parse_fragments(text).items():
            if key in all_fragments:
                raise ValidationError(f"source fragment appears in multiple outputs: {key}")
            all_fragments[key] = {"target": module_id, **value}

    dynamic_path = root / "dynamic/当前状态_DOCX影子抽取.md"
    for key, value in parse_fragments(dynamic_path.read_text(encoding="utf-8")).items():
        if key in all_fragments:
            raise ValidationError(f"source fragment appears in module and dynamic layer: {key}")
        all_fragments[key] = {"target": "DYNAMIC-CURRENT", **value}

    expected: dict[tuple[str, str], dict] = {}
    for entry in mapping["sections"]:
        key = (entry["source"], entry["section"])
        if key in expected:
            raise ValidationError(f"duplicate mapping entry: {key}")
        expected[key] = entry
    if set(expected) != set(all_fragments):
        missing = sorted(set(expected) - set(all_fragments))
        extra = sorted(set(all_fragments) - set(expected))
        raise ValidationError(f"fragment coverage mismatch; missing={missing}; extra={extra}")
    for key, entry in expected.items():
        actual = all_fragments[key]
        if actual["target"] != entry["target"] or actual["sha256"] != entry["content_sha256"]:
            raise ValidationError(f"mapping mismatch: {key}")

    source_index = {source["path"]: source for source in mapping["sources"]}
    manifest_sources = {source["path"]: source for source in manifest["source_docx"]}
    if set(source_index) != set(manifest_sources):
        raise ValidationError("source lists differ between mapping and manifest")
    recomputed_keys: set[tuple[str, str]] = set()
    for source_path, source in source_index.items():
        path = repo / source_path
        if not path.is_file() or file_digest(path) != source["sha256"]:
            raise ValidationError(f"source DOCX hash mismatch: {source_path}")
        if manifest_sources[source_path]["sha256"] != source["sha256"]:
            raise ValidationError(f"source DOCX manifest mismatch: {source_path}")
        chunks = extract_chunks(path)
        if len(chunks) != source["section_count"]:
            raise ValidationError(f"source section count mismatch: {source_path}")
        for chunk in chunks:
            key = (source_path, chunk["key"])
            recomputed_keys.add(key)
            if key not in expected:
                raise ValidationError(f"unmapped source section: {key}")
            if digest(chunk["body"].encode("utf-8")) != expected[key]["content_sha256"]:
                raise ValidationError(f"source section content mismatch: {key}")
    if recomputed_keys != set(expected):
        raise ValidationError("mapping contains sections not present in source DOCX")

    status = manifest["current_status_snapshot"]
    if not status.get("historical_snapshot_only"):
        raise ValidationError("status snapshot must be marked historical only")
    if file_digest(repo / status["path"]) != status["sha256"]:
        raise ValidationError("current status snapshot hash mismatch")

    return {
        "release_id": manifest["release_id"],
        "module_count": len(indexed),
        "source_count": len(source_index),
        "section_count": len(expected),
        "dependency_order": order,
    }


def resolve(repo: Path, requested: list[str], release_id: str | None) -> dict:
    validation = validate(repo)
    root = repo / "项目通用资料/正式文档"
    catalog = json.loads((root / "catalog/module-catalog.json").read_text(encoding="utf-8"))
    indexed = index_unique_modules(catalog["modules"])
    dependency_order(indexed)
    manifests = list((root / "releases").glob("*.json"))
    selected = []
    for path in manifests:
        manifest = json.loads(path.read_text(encoding="utf-8"))
        if release_id is None or manifest.get("release_id") == release_id:
            selected.append(manifest)
    if len(selected) != 1:
        raise ValidationError(f"release resolution expected one manifest, found {len(selected)}")
    manifest = selected[0]
    manifest_index = index_unique_modules(manifest["modules"])
    if len(requested) != len(set(requested)):
        raise ValidationError("duplicate requested module ids")
    unknown = sorted(set(requested) - set(indexed))
    if unknown:
        raise ValidationError(f"unknown module ids: {unknown}")
    absent = sorted(set(requested) - set(manifest_index))
    if absent:
        raise ValidationError(f"module ids absent from release {manifest['release_id']}: {absent}")
    deprecated = [item for item in requested if indexed[item].get("status") == "deprecated"]
    if deprecated:
        details = {item: indexed[item].get("successors", []) for item in deprecated}
        raise ValidationError(f"deprecated module ids require successor selection: {details}")
    closure: set[str] = set()

    def add(module_id: str) -> None:
        for dependency in indexed[module_id].get("dependencies", []):
            add(dependency)
        closure.add(module_id)

    for module_id in requested:
        add(module_id)
    return {
        "release_id": manifest["release_id"],
        "release_status": manifest["status"],
        "authority": manifest["authority"],
        "requested": [{"module_id": item, "title": indexed[item]["title"]} for item in requested],
        "load": [
            {
                "module_id": item,
                "title": indexed[item]["title"],
                "revision": manifest_index[item]["revision"],
                "path": manifest_index[item]["path"],
                "sha256": manifest_index[item]["sha256"],
            }
            for item in dependency_order({key: indexed[key] for key in sorted(closure)})
        ],
        "validation": {"module_count": validation["module_count"], "section_count": validation["section_count"]},
    }


def resolve_legacy(repo: Path, source: str, section: str) -> dict:
    validation = validate(repo)
    root = repo / "项目通用资料/正式文档"
    mapping = json.loads((root / "migration/source-to-module-map.json").read_text(encoding="utf-8"))
    matches = [item for item in mapping["sections"] if item["source"] == source and item["section"] == section]
    if len(matches) != 1:
        raise ValidationError(f"legacy reference expected one mapping, found {len(matches)}")
    match = matches[0]
    if match["target"] == "DYNAMIC-CURRENT":
        target = {
            "layer": "dynamic",
            "path": "项目通用资料/项目记忆/当前状态.md",
            "note": "影子映射只表示未来归属；实时内容必须读取当前状态.md",
        }
    else:
        catalog = json.loads((root / "catalog/module-catalog.json").read_text(encoding="utf-8"))
        indexed = index_unique_modules(catalog["modules"])
        module = indexed[match["target"]]
        target = {
            "layer": "module",
            "module_id": module["module_id"],
            "title": module["title"],
            "revision": module["revision"],
            "path": module["path"],
        }
    return {
        "source": source,
        "section": section,
        "heading": match["heading"],
        "content_sha256": match["content_sha256"],
        "target": target,
        "validation": {"module_count": validation["module_count"], "section_count": validation["section_count"]},
    }


def self_test() -> None:
    valid = [
        {"module_id": "GD-TEST-001", "dependencies": []},
        {"module_id": "ENG-TEST-001", "dependencies": ["GD-TEST-001"]},
    ]
    indexed = index_unique_modules(valid)
    if dependency_order(indexed) != ["GD-TEST-001", "ENG-TEST-001"]:
        raise ValidationError("self-test dependency order failed")
    cases = [
        ([valid[0], valid[0]], "duplicate module_id"),
        ([{"module_id": "BAD", "dependencies": []}], "invalid module_id"),
        ([{"module_id": "GD-TEST-001", "dependencies": ["ENG-MISSING-001"]}], "unknown dependency"),
        ([
            {"module_id": "GD-TEST-001", "dependencies": ["ENG-TEST-001"]},
            {"module_id": "ENG-TEST-001", "dependencies": ["GD-TEST-001"]},
        ], "dependency cycle"),
    ]
    for modules, expected in cases:
        try:
            dependency_order(index_unique_modules(modules))
        except ValidationError as error:
            if expected not in str(error):
                raise ValidationError(f"self-test expected {expected}, got {error}") from error
        else:
            raise ValidationError(f"self-test failed to reject {expected}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--release")
    parser.add_argument("--resolve", nargs="*")
    parser.add_argument("--legacy-ref", nargs=2, metavar=("SOURCE", "SECTION"))
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    try:
        if args.self_test:
            self_test()
        if args.resolve is not None and args.legacy_ref is not None:
            raise ValidationError("choose --resolve or --legacy-ref, not both")
        if args.resolve is not None:
            result = resolve(args.repo.resolve(), args.resolve, args.release)
        elif args.legacy_ref is not None:
            result = resolve_legacy(args.repo.resolve(), args.legacy_ref[0], args.legacy_ref[1])
        else:
            result = validate(args.repo.resolve())
    except (ValidationError, KeyError, json.JSONDecodeError) as error:
        print(f"FAIL: {error}", file=sys.stderr)
        return 1
    print(json.dumps({"result": "PASS", **result}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

