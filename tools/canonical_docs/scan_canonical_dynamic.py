#!/usr/bin/env python3
"""Scan canonical module bodies and startup routes for unowned dynamic snapshots."""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]

BODY_PATTERNS = {
    "dated_or_versioned_release": re.compile(r"(?:20\d{2}-\d{2}-\d{2}|\bv\d+\.\d+\b|\br\d{2,}\b)"),
    "test_or_evidence_count": re.compile(r"\b\d+/\d+\s*PASS\b|\b\d+\s*张(?:原始|真实|视口|PNG|图片)"),
    "completion_snapshot": re.compile(r"(?:已完成|当前实现基线已进入|已进入\s*main|当前激活|当前运行资源|当前资源(?:为|仍为|保持)|当前实现清单)"),
    "legacy_docx_authority": re.compile(r"(?:当前唯一主 GDD|唯一玩法基线|主 GDD|Codex 补充版|正式目录只保留六份|旧版移入历史目录|正式文档gpt\+codex|最新 GDD)"),
    "current_stage_heading": re.compile(r"^##\s+.*当前阶段"),
}

ROUTE_FILES = [
    Path("AGENTS.md"),
    Path("项目通用资料/项目记忆/README.md"),
    Path("项目通用资料/项目记忆/系统化开发执行口径.md"),
    Path("项目通用资料/项目记忆/窗口职责.md"),
    Path("项目通用资料/项目记忆/待办.md"),
    Path(".agents/skills/tower-defense-project-memory-handoff/SKILL.md"),
    Path(".agents/skills/tower-defense-codex-mode-advisor/SKILL.md"),
    Path(".agents/skills/tower-defense-modular-scene-assetkit/SKILL.md"),
    Path(".agents/skills/project-document-toolchain/SKILL.md"),
]

ROUTE_PATTERNS = {
    "document_version_snapshot": re.compile(r"(?:主 GDD\s*v\d|Ch01\s*v\d|当前状态\s*r\d)"),
    "test_count_snapshot": re.compile(r"\b\d+/\d+\s*PASS\b"),
    "node_completion_snapshot": re.compile(r"(?:C2A|C2B|B3\.4|B3\.5).{0,80}(?:已完成|已实现|PASS)"),
}


# Exact matches may be allowed only with a durable reason. The current canonical
# body needs no exceptions; stable schema terms, test_value contracts, negative
# gates and asset_status enumerations do not match the snapshot patterns above.
ALLOWED_MATCHES: dict[tuple[str, int, str], str] = {}


def current_module_paths(root: Path) -> list[Path]:
    """Resolve the exact canonical module set through the immutable CURRENT release."""
    releases = root / "项目通用资料/正式文档/releases"
    pointer = releases / "CURRENT"
    if not pointer.is_file() or pointer.is_symlink():
        raise ValueError("missing or unsafe CURRENT release pointer")
    release_id = pointer.read_text(encoding="ascii").strip()
    if not release_id or "/" in release_id or "\\" in release_id:
        raise ValueError("invalid CURRENT release pointer")
    manifest_path = releases / f"{release_id}.json"
    if not manifest_path.is_file() or manifest_path.is_symlink():
        raise ValueError("missing or unsafe CURRENT release manifest")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    if manifest.get("release_id") != release_id or manifest.get("status") != "published":
        raise ValueError("CURRENT release manifest identity mismatch")
    modules = manifest.get("modules")
    if not isinstance(modules, list) or not modules:
        raise ValueError("CURRENT release has no module set")
    seen_ids: set[str] = set()
    seen_paths: set[str] = set()
    resolved: list[Path] = []
    doc_root = root / "项目通用资料/正式文档"
    for item in modules:
        if not isinstance(item, dict):
            raise ValueError("invalid CURRENT module entry")
        module_id = item.get("module_id")
        relative = item.get("path")
        if not isinstance(module_id, str) or not isinstance(relative, str):
            raise ValueError("invalid CURRENT module identity or path")
        if module_id in seen_ids or relative in seen_paths:
            raise ValueError("duplicate CURRENT module identity or path")
        path = doc_root / relative
        if not path.is_file() or path.is_symlink() or doc_root.resolve() not in path.resolve().parents:
            raise ValueError(f"missing or unsafe CURRENT module path: {relative}")
        seen_ids.add(module_id)
        seen_paths.add(relative)
        resolved.append(path)
    return sorted(resolved)


def scan_repo(root: Path, include_routes: bool = True) -> list[str]:
    failures: list[str] = []
    try:
        module_paths = current_module_paths(root)
    except (OSError, UnicodeError, ValueError, json.JSONDecodeError) as error:
        return [f"canonical_release_resolution:{error}"]
    for path in module_paths:
        lines = path.read_text(encoding="utf-8").splitlines()
        body = False
        for number, line in enumerate(lines, 1):
            if line == "## 正式合同":
                body = True
                continue
            if not body:
                continue
            for label, pattern in BODY_PATTERNS.items():
                if pattern.search(line):
                    key = (str(path.relative_to(root)), number, label)
                    if key not in ALLOWED_MATCHES:
                        failures.append(f"{path.relative_to(root)}:{number}:{label}:{line}")
    if include_routes:
        for relative in ROUTE_FILES:
            path = root / relative
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                if "不再保存" in line or "不得保存" in line:
                    continue
                for label, pattern in ROUTE_PATTERNS.items():
                    if pattern.search(line):
                        failures.append(f"{relative}:{number}:{label}:{line}")
    return failures


def main() -> int:
    failures = scan_repo(ROOT)
    if failures:
        print("FAIL: unowned dynamic snapshots remain", file=sys.stderr)
        print("\n".join(failures), file=sys.stderr)
        return 1
    print("PASS: zero unowned dynamic snapshots in canonical modules and routing layer")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

