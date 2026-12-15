#!/usr/bin/env python3
"""Fail-closed validation for candidate-source discovery and section dispositions."""

from __future__ import annotations

import argparse
import fnmatch
import hashlib
import json
import re
import sys
import zipfile
from pathlib import Path, PurePosixPath
from xml.etree import ElementTree as ET


ALLOWED_EXTENSIONS = {".md", ".txt", ".docx"}
ALLOWED_ACTIONS = {
    "migrate_to_module",
    "superseded_by_formal_decision",
    "retain_pending_confirmation",
    "move_to_dynamic_layer",
    "retire",
}
PLAN_KEYS = {"schema_version", "task_id", "discovery_roots", "current_entry_roots"}
ROOT_KEYS = {"path", "extensions", "exclude_rules"}
EXCLUDE_KEYS = {"glob", "basis"}
DISPOSITION_KEYS = {"source_id", "section_id", "action", "target", "basis_ref", "note"}
ARCHIVE_MARKERS = (
    "/历史/", "/归档/", "正式文档历史", "/archive/", "/archived/", "/deprecated/", "/compat/",
)
WORD_NS = {"w": "http://schemas.openxmlformats.org/wordprocessingml/2006/main"}


class CoverageError(RuntimeError):
    pass


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def canonical_json(value: object) -> bytes:
    return (json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def read_json(path: Path) -> dict:
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as error:
        raise CoverageError(f"invalid JSON: {path}: {error}") from error
    if not isinstance(value, dict):
        raise CoverageError(f"JSON root must be an object: {path}")
    return value


def safe_relative(value: object, label: str) -> str:
    if not isinstance(value, str) or not value or "\\" in value:
        raise CoverageError(f"invalid {label}")
    path = PurePosixPath(value)
    if path.is_absolute() or any(part in {"", ".", ".."} for part in path.parts):
        raise CoverageError(f"unsafe {label}: {value}")
    return path.as_posix()


def _section_id(position: int, title: str, text: str) -> str:
    key = hashlib.sha256(f"{position}\0{title}\0{text}".encode("utf-8")).hexdigest()[:12]
    return f"SEC-{position:04d}-{key}"


def _normalize(lines: list[str]) -> str:
    return "\n".join(line.rstrip() for line in lines).strip()


def markdown_sections(text: str) -> list[dict]:
    lines = text.splitlines()
    starts = [index for index, line in enumerate(lines) if re.match(r"^#{1,6}\s+\S", line)]
    blocks: list[tuple[str, list[str]]] = []
    if starts and any(line.strip() for line in lines[: starts[0]]):
        blocks.append(("文档前言", lines[: starts[0]]))
    for position, start in enumerate(starts):
        end = starts[position + 1] if position + 1 < len(starts) else len(lines)
        title = re.sub(r"^#{1,6}\s+", "", lines[start]).strip()
        blocks.append((title, lines[start:end]))
    if not starts and text.strip():
        blocks.append(("全文", lines))
    return _make_sections(blocks)


def text_sections(text: str) -> list[dict]:
    return _make_sections([("全文", text.splitlines())]) if text.strip() else []


def docx_sections(path: Path) -> list[dict]:
    try:
        with zipfile.ZipFile(path) as archive:
            root = ET.fromstring(archive.read("word/document.xml"))
    except (OSError, KeyError, zipfile.BadZipFile, ET.ParseError) as error:
        raise CoverageError(f"invalid DOCX source: {path}: {error}") from error
    paragraphs: list[tuple[str, str]] = []
    for paragraph in root.findall(".//w:body/w:p", WORD_NS):
        text = "".join(node.text or "" for node in paragraph.findall(".//w:t", WORD_NS)).strip()
        if not text:
            continue
        style_node = paragraph.find("./w:pPr/w:pStyle", WORD_NS)
        style = style_node.get(f"{{{WORD_NS['w']}}}val", "") if style_node is not None else ""
        paragraphs.append((style, text))
    starts = [
        index for index, (style, _) in enumerate(paragraphs)
        if style.lower().startswith("heading") or style.startswith("标题") or style.lower() == "title"
    ]
    blocks: list[tuple[str, list[str]]] = []
    if starts and any(text for _, text in paragraphs[: starts[0]]):
        blocks.append(("文档前言", [text for _, text in paragraphs[: starts[0]]]))
    for position, start in enumerate(starts):
        end = starts[position + 1] if position + 1 < len(starts) else len(paragraphs)
        blocks.append((paragraphs[start][1], [text for _, text in paragraphs[start:end]]))
    if not starts and paragraphs:
        if len(paragraphs) > 1:
            raise CoverageError(f"included DOCX has no machine-detectable headings: {path}")
        blocks.append(("全文", [paragraphs[0][1]]))
    return _make_sections(blocks)


def _make_sections(blocks: list[tuple[str, list[str]]]) -> list[dict]:
    result: list[dict] = []
    for position, (title, lines) in enumerate(blocks, start=1):
        text = _normalize(lines)
        if not text:
            continue
        result.append({
            "section_id": _section_id(position, title, text),
            "position": position,
            "title": title,
            "sha256": hashlib.sha256(text.encode("utf-8")).hexdigest(),
        })
    return result


def extract_sections(path: Path) -> list[dict]:
    suffix = path.suffix.lower()
    if suffix == ".docx":
        return docx_sections(path)
    try:
        text = path.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError) as error:
        raise CoverageError(f"unreadable source: {path}: {error}") from error
    return markdown_sections(text) if suffix == ".md" else text_sections(text)


def validate_plan(plan: dict) -> None:
    if set(plan) != PLAN_KEYS or plan.get("schema_version") != 1:
        raise CoverageError("invalid plan fields or schema")
    task_id = plan.get("task_id")
    if not isinstance(task_id, str) or not re.fullmatch(r"[A-Z0-9-]+", task_id):
        raise CoverageError("invalid task_id")
    roots = plan.get("discovery_roots")
    entries = plan.get("current_entry_roots")
    if not isinstance(roots, list) or not roots or not isinstance(entries, list) or not entries:
        raise CoverageError("plan requires discovery_roots and current_entry_roots")
    seen: set[str] = set()
    for root in roots:
        if not isinstance(root, dict) or set(root) != ROOT_KEYS:
            raise CoverageError("invalid discovery root fields")
        relative = safe_relative(root.get("path"), "discovery root")
        if relative in seen:
            raise CoverageError(f"duplicate discovery root: {relative}")
        seen.add(relative)
        extensions = root.get("extensions")
        if not isinstance(extensions, list) or not extensions or set(extensions) - ALLOWED_EXTENSIONS:
            raise CoverageError(f"invalid extensions for {relative}")
        if len(extensions) != len(set(extensions)):
            raise CoverageError(f"duplicate extension for {relative}")
        rules = root.get("exclude_rules")
        if not isinstance(rules, list):
            raise CoverageError(f"invalid exclude rules for {relative}")
        for rule in rules:
            if not isinstance(rule, dict) or set(rule) != EXCLUDE_KEYS:
                raise CoverageError("invalid exclude rule fields")
            if not isinstance(rule.get("glob"), str) or not rule["glob"]:
                raise CoverageError("exclude glob required")
            if not isinstance(rule.get("basis"), str) or not rule["basis"].strip():
                raise CoverageError("exclude basis required")
    normalized_entries = [safe_relative(item, "current entry root") for item in entries]
    if len(normalized_entries) != len(set(normalized_entries)):
        raise CoverageError("duplicate current entry root")


def build_inventory(repo: Path, plan: dict) -> dict:
    validate_plan(plan)
    sources: list[dict] = []
    discovered_paths: set[str] = set()
    for root_spec in plan["discovery_roots"]:
        root_rel = safe_relative(root_spec["path"], "discovery root")
        root = repo / root_rel
        if not root.is_dir():
            raise CoverageError(f"missing discovery root: {root_rel}")
        extensions = set(root_spec["extensions"])
        for path in sorted(item for item in root.rglob("*") if item.is_file() and item.suffix.lower() in extensions):
            relative = path.relative_to(repo).as_posix()
            if relative in discovered_paths:
                raise CoverageError(f"source discovered by multiple roots: {relative}")
            discovered_paths.add(relative)
            within = path.relative_to(root).as_posix()
            matches = [rule for rule in root_spec["exclude_rules"] if fnmatch.fnmatch(within, rule["glob"])]
            if len(matches) > 1:
                raise CoverageError(f"multiple exclusion rules match: {relative}")
            included = not matches
            sections = extract_sections(path) if included else []
            if included and not sections:
                raise CoverageError(f"included source has no sections: {relative}")
            lifecycle = "archived" if any(marker in f"/{relative.lower()}/" for marker in ARCHIVE_MARKERS) else "current_candidate"
            if included and lifecycle != "current_candidate":
                raise CoverageError(f"source already downgraded before disposition: {relative}")
            sources.append({
                "source_id": "SRC-" + hashlib.sha256(relative.encode("utf-8")).hexdigest()[:16].upper(),
                "path": relative,
                "sha256": digest(path),
                "size": path.stat().st_size,
                "included": included,
                "exclusion_basis": matches[0]["basis"] if matches else None,
                "lifecycle": lifecycle,
                "sections": sections,
            })
    if not sources:
        raise CoverageError("discovery produced no candidate sources")
    return {
        "schema_version": 1,
        "task_id": plan["task_id"],
        "plan_sha256": hashlib.sha256(canonical_json(plan)).hexdigest(),
        "discovery_roots": plan["discovery_roots"],
        "current_entry_roots": plan["current_entry_roots"],
        "sources": sources,
        "summary": {
            "discovered_source_count": len(sources),
            "included_source_count": sum(bool(item["included"]) for item in sources),
            "excluded_source_count": sum(not item["included"] for item in sources),
            "included_section_count": sum(len(item["sections"]) for item in sources if item["included"]),
        },
    }


def _resolve_reference(repo: Path, reference: str, current_entries: list[str], *, pending: bool = False) -> None:
    if not isinstance(reference, str) or not reference:
        raise CoverageError("formal reference required")
    if reference.startswith("module:"):
        match = re.fullmatch(r"module:((?:GD|ENG|ART|GOV)-[A-Z0-9-]+-\d{3})@r(\d+)", reference)
        if not match:
            raise CoverageError(f"invalid module reference: {reference}")
        release_id = (repo / "项目通用资料/正式文档/releases/CURRENT").read_text(encoding="ascii").strip()
        manifest = read_json(repo / f"项目通用资料/正式文档/releases/{release_id}.json")
        modules = {item["module_id"]: item for item in manifest.get("modules", [])}
        item = modules.get(match.group(1))
        if item is None or item.get("revision") != int(match.group(2)):
            raise CoverageError(f"unresolved module reference: {reference}")
        return
    if reference.startswith("release:"):
        release_id = reference.removeprefix("release:")
        if not (repo / f"项目通用资料/正式文档/releases/{release_id}.json").is_file():
            raise CoverageError(f"unresolved release reference: {reference}")
        return
    if reference.startswith("task-return:"):
        match = re.fullmatch(r"task-return:([A-Z0-9-]+)/(\d{6})", reference)
        if not match:
            raise CoverageError(f"invalid task-return reference: {reference}")
        task_root = repo / f"项目通用资料/项目记忆/任务生命周期/tasks/{match.group(1)}"
        task = read_json(task_root / "task.json")
        returns = {item["sequence"]: item for item in task.get("returns", [])}
        sequence = int(match.group(2))
        item = returns.get(sequence)
        path = task_root / f"returns/{sequence:06d}.md"
        if item is None or not path.is_file() or digest(path) != item.get("sha256"):
            raise CoverageError(f"unresolved task-return reference: {reference}")
        return
    if reference.startswith("file:"):
        location = reference.removeprefix("file:")
        if "#" not in location:
            raise CoverageError(f"file reference lacks heading: {reference}")
        relative, heading = location.rsplit("#", 1)
        relative = safe_relative(relative, "file reference")
        if pending and not any(relative == root or relative.startswith(root.rstrip("/") + "/") for root in current_entries):
            raise CoverageError(f"pending item is not reachable from current entry: {reference}")
        if any(marker in f"/{relative.lower()}/" for marker in ARCHIVE_MARKERS):
            raise CoverageError(f"reference points to archived/compat source: {reference}")
        path = repo / relative
        if not path.is_file() or path.suffix.lower() != ".md":
            raise CoverageError(f"unresolved file reference: {reference}")
        headings = {line.lstrip("#").strip() for line in path.read_text(encoding="utf-8").splitlines() if line.startswith("#")}
        if heading not in headings:
            raise CoverageError(f"unresolved file heading: {reference}")
        return
    raise CoverageError(f"unsupported formal reference: {reference}")


def validate_coverage(repo: Path, plan_path: Path, inventory_path: Path, disposition_path: Path) -> dict:
    plan = read_json(plan_path)
    inventory = read_json(inventory_path)
    expected = build_inventory(repo, plan)
    if inventory != expected:
        raise CoverageError("inventory does not match machine discovery")
    dispositions = read_json(disposition_path)
    if set(dispositions) != {"schema_version", "task_id", "inventory_sha256", "dispositions"} or dispositions.get("schema_version") != 1:
        raise CoverageError("invalid disposition document")
    if dispositions.get("task_id") != plan["task_id"] or dispositions.get("inventory_sha256") != digest(inventory_path):
        raise CoverageError("disposition identity/inventory hash mismatch")
    rows = dispositions.get("dispositions")
    if not isinstance(rows, list):
        raise CoverageError("dispositions must be a list")
    expected_keys = {
        (source["source_id"], section["section_id"])
        for source in inventory["sources"] if source["included"]
        for section in source["sections"]
    }
    seen: set[tuple[str, str]] = set()
    for row in rows:
        if not isinstance(row, dict) or set(row) != DISPOSITION_KEYS:
            raise CoverageError("invalid disposition fields")
        key = (row.get("source_id"), row.get("section_id"))
        if key in seen:
            raise CoverageError(f"duplicate section disposition: {key}")
        seen.add(key)
        if key not in expected_keys:
            raise CoverageError(f"unknown source section disposition: {key}")
        action = row.get("action")
        if action not in ALLOWED_ACTIONS or not isinstance(row.get("note"), str) or not row["note"].strip():
            raise CoverageError(f"invalid disposition action/note: {key}")
        target = row.get("target")
        basis = row.get("basis_ref")
        if action == "migrate_to_module":
            _resolve_reference(repo, target, plan["current_entry_roots"])
            if not str(target).startswith("module:"):
                raise CoverageError("migration target must be a module")
        elif action == "superseded_by_formal_decision":
            _resolve_reference(repo, target, plan["current_entry_roots"])
            _resolve_reference(repo, basis, plan["current_entry_roots"])
        elif action == "retain_pending_confirmation":
            _resolve_reference(repo, target, plan["current_entry_roots"], pending=True)
            if basis not in {None, ""}:
                _resolve_reference(repo, basis, plan["current_entry_roots"])
        elif action == "move_to_dynamic_layer":
            _resolve_reference(repo, target, plan["current_entry_roots"], pending=True)
            if not str(target).startswith("file:"):
                raise CoverageError("dynamic-layer target must be a current file section")
            _resolve_reference(repo, basis, plan["current_entry_roots"])
        else:
            if target != "none":
                raise CoverageError("retired section target must be none")
            _resolve_reference(repo, basis, plan["current_entry_roots"])
    if seen != expected_keys:
        missing = sorted(expected_keys - seen)
        raise CoverageError(f"missing section dispositions: {missing[:5]}")
    return {
        "task_id": plan["task_id"],
        "source_count": inventory["summary"]["included_source_count"],
        "section_count": len(expected_keys),
        "disposition_count": len(rows),
        "coverage_percent": 100,
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--plan", type=Path, required=True)
    parser.add_argument("--inventory", type=Path, required=True)
    parser.add_argument("--dispositions", type=Path, required=True)
    args = parser.parse_args()
    try:
        result = validate_coverage(args.repo.resolve(), args.plan.resolve(), args.inventory.resolve(), args.dispositions.resolve())
    except CoverageError as error:
        print(f"FAIL: {error}", file=sys.stderr)
        return 1
    print("PASS: " + json.dumps(result, ensure_ascii=False, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

