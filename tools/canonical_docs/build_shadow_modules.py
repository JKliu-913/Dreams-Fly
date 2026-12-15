#!/usr/bin/env python3
"""Build a read-only shadow Markdown projection from the frozen DOCX release.

This command never edits the source DOCX files. It is intentionally deterministic:
the plan, source bytes and script version determine every generated shadow file.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
from collections import defaultdict
from pathlib import Path

from docx import Document
from docx.document import Document as DocumentObject
from docx.table import Table
from docx.text.paragraph import Paragraph
from docx.oxml.table import CT_Tbl
from docx.oxml.text.paragraph import CT_P


DOMAIN_DIRS = {"GD": "gd", "ENG": "eng", "ART": "art", "GOV": "gov"}
HEADING_RE = re.compile(r"Heading\s+(\d+)", re.IGNORECASE)


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: Path) -> str:
    return sha256_bytes(path.read_bytes())


def iter_blocks(parent: DocumentObject):
    for child in parent.element.body.iterchildren():
        if isinstance(child, CT_P):
            yield Paragraph(child, parent)
        elif isinstance(child, CT_Tbl):
            yield Table(child, parent)


def heading_level(paragraph: Paragraph) -> int | None:
    match = HEADING_RE.fullmatch(paragraph.style.name or "")
    return int(match.group(1)) if match else None


def escape_cell(value: str) -> str:
    return " ".join(value.split()).replace("|", "\\|")


def table_markdown(table: Table) -> str:
    rows = [[escape_cell(cell.text) for cell in row.cells] for row in table.rows]
    if not rows:
        return ""
    width = max(len(row) for row in rows)
    rows = [row + [""] * (width - len(row)) for row in rows]
    lines = ["| " + " | ".join(rows[0]) + " |", "| " + " | ".join(["---"] * width) + " |"]
    lines.extend("| " + " | ".join(row) + " |" for row in rows[1:])
    return "\n".join(lines)


def paragraph_markdown(paragraph: Paragraph) -> str:
    text = paragraph.text.strip()
    if not text:
        return ""
    style = paragraph.style.name or ""
    if "List Bullet" in style:
        return f"- {text}"
    if "List Number" in style:
        return f"1. {text}"
    return text


def extract_chunks(path: Path) -> list[dict]:
    document = Document(path)
    chunks: list[dict] = [{"key": "__preamble__", "heading": "文档前置内容", "level": 0, "parts": []}]
    current = chunks[0]
    occurrence: defaultdict[str, int] = defaultdict(int)
    for block in iter_blocks(document):
        if isinstance(block, Paragraph):
            level = heading_level(block)
            text = block.text.strip()
            if level is not None and text:
                occurrence[text] += 1
                suffix = f"#{occurrence[text]}" if occurrence[text] > 1 else ""
                current = {"key": text + suffix, "heading": text, "level": level, "parts": []}
                chunks.append(current)
                continue
            rendered = paragraph_markdown(block)
        else:
            rendered = table_markdown(block)
        if rendered:
            current["parts"].append(rendered)
    for chunk in chunks:
        chunk["body"] = "\n\n".join(chunk.pop("parts")).strip()
    return chunks


def resolve_target(source: dict, chunk: dict) -> str:
    if chunk["key"] == "__preamble__":
        return source["default_target"]
    matches = [rule for rule in source.get("rules", []) if chunk["heading"].startswith(rule["prefix"])]
    if not matches:
        return source["default_target"]
    matches.sort(key=lambda rule: len(rule["prefix"]), reverse=True)
    return matches[0]["target"]


def module_header(module: dict) -> str:
    def values(items: list[str]) -> str:
        return "、".join(f"`{item}`" for item in items) if items else "无"

    return "\n".join([
        f"# {module['module_id']}（{module['title']}）",
        "",
        "> SHADOW（影子）：本文件是 Phase 1 机械抽取候选；当前正式权威仍是 `项目通用资料/正式文档gpt+codex/` 中冻结的 DOCX（Word 文档）。",
        "",
        f"- module_id（模块编号）：`{module['module_id']}`",
        f"- 中文名称：{module['title']}",
        f"- domain（逻辑域）：`{module['domain']}`",
        f"- revision（修订号）：`{module['revision']}`",
        f"- owner（所有者）：{module['owner']}",
        f"- 适用范围：{module['scope']}",
        f"- 永久排除：{module['exclusions']}",
        f"- dependencies（硬依赖）：{values(module['dependencies'])}",
        f"- related（关联）：{values(module['related'])}",
        "- status（状态）：`shadow`（影子）",
        "- change_type（变更类型）：`editorial`（编辑迁移）",
        "- successors（后继模块）：无",
        "",
        "## 机械来源片段",
        "",
        "下列片段按原 DOCX 的正文顺序抽取；Phase 2（阶段 2）前不得据此宣称已经完成语义去重或权威切换。",
        "",
    ])


def fragment_text(source_rel: str, chunk: dict) -> tuple[str, str]:
    body = chunk["body"]
    digest = sha256_bytes(body.encode("utf-8"))
    heading = chunk["heading"]
    marker = json.dumps({"source": source_rel, "section": chunk["key"], "sha256": digest}, ensure_ascii=False, sort_keys=True)
    parts = [f"### {Path(source_rel).name}｜{heading}", "", f"<!-- source-fragment {marker} -->"]
    if body:
        parts.extend(["", body])
    parts.extend(["", "<!-- /source-fragment -->", ""])
    return "\n".join(parts), digest


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--plan", type=Path, required=True)
    args = parser.parse_args()

    repo = args.repo.resolve()
    plan = json.loads(args.plan.read_text(encoding="utf-8"))
    output_root = repo / plan["output_root"]
    (output_root / "domains").mkdir(parents=True, exist_ok=True)
    (output_root / "catalog").mkdir(exist_ok=True)
    (output_root / "releases").mkdir(exist_ok=True)
    (output_root / "migration").mkdir(exist_ok=True)
    (output_root / "dynamic").mkdir(exist_ok=True)
    for domain_dir in DOMAIN_DIRS.values():
        directory = output_root / "domains" / domain_dir
        directory.mkdir(parents=True, exist_ok=True)
        for generated in directory.glob("*.md"):
            if generated.name != "README.md":
                generated.unlink()

    module_by_id = {module["module_id"]: module for module in plan["modules"]}
    module_fragments: defaultdict[str, list[str]] = defaultdict(list)
    module_refs: defaultdict[str, list[dict]] = defaultdict(list)
    dynamic_fragments: list[str] = []
    section_index: list[dict] = []
    source_records: list[dict] = []

    for source in plan["sources"]:
        source_rel = source["file"]
        source_path = repo / source_rel
        chunks = extract_chunks(source_path)
        source_records.append({
            "path": source_rel,
            "sha256": sha256_file(source_path),
            "size_bytes": source_path.stat().st_size,
            "section_count": len(chunks),
        })
        for chunk in chunks:
            target = resolve_target(source, chunk)
            fragment, digest = fragment_text(source_rel, chunk)
            record = {
                "source": source_rel,
                "section": chunk["key"],
                "heading": chunk["heading"],
                "heading_level": chunk["level"],
                "target": target,
                "content_sha256": digest,
            }
            section_index.append(record)
            if target == "DYNAMIC-CURRENT":
                dynamic_fragments.append(fragment)
            else:
                if target not in module_by_id:
                    raise SystemExit(f"unknown target {target} for {source_rel}::{chunk['key']}")
                module_fragments[target].append(fragment)
                module_refs[target].append({"source": source_rel, "section": chunk["key"], "content_sha256": digest})

    catalog_modules = []
    manifest_modules = []
    for module in plan["modules"]:
        module_id = module["module_id"]
        domain_dir = DOMAIN_DIRS[module["domain"]]
        relative = Path("domains") / domain_dir / f"{module_id}.md"
        path = output_root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(module_header(module) + "\n".join(module_fragments[module_id]), encoding="utf-8")
        digest = sha256_file(path)
        catalog_entry = dict(module)
        catalog_entry.update({
            "path": str(relative),
            "status": "shadow",
            "change_type": "editorial",
            "successors": [],
            "source_refs": module_refs[module_id],
        })
        catalog_modules.append(catalog_entry)
        manifest_modules.append({
            "module_id": module_id,
            "title": module["title"],
            "domain": module["domain"],
            "revision": module["revision"],
            "path": str(relative),
            "sha256": digest,
        })

    dynamic_path = output_root / "dynamic" / "当前状态_DOCX影子抽取.md"
    dynamic_path.write_text(
        "# 当前状态 DOCX（Word 文档）影子抽取\n\n"
        "> 本文件仅用于 Phase 1 覆盖审计，不是模块，也不替代 `项目通用资料/项目记忆/当前状态.md`。\n\n"
        + "\n".join(dynamic_fragments),
        encoding="utf-8",
    )

    catalog = {"schema_version": 1, "status": "shadow", "modules": catalog_modules}
    (output_root / "catalog" / "module-catalog.json").write_text(
        json.dumps(catalog, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8"
    )
    plan_rel = str(args.plan.resolve().relative_to(repo))
    plan_sha256 = sha256_file(args.plan.resolve())
    build_plan = {"path": plan_rel, "sha256": plan_sha256}
    migration = {
        "schema_version": 1,
        "canonical_commit": plan["canonical_commit"],
        "build_plan": build_plan,
        "sources": source_records,
        "sections": section_index,
    }
    (output_root / "migration" / "source-to-module-map.json").write_text(
        json.dumps(migration, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8"
    )

    status_path = repo / "项目通用资料/项目记忆/当前状态.md"
    manifest = {
        "schema_version": 1,
        "release_id": plan["shadow_release_id"],
        "status": "draft_shadow",
        "canonical_commit": plan["canonical_commit"],
        "build_plan": build_plan,
        "authority": "none_shadow_only",
        "modules": manifest_modules,
        "source_docx": source_records,
        "current_status_snapshot": {
            "path": str(status_path.relative_to(repo)),
            "sha256": sha256_file(status_path),
            "historical_snapshot_only": True,
        },
    }
    manifest_path = output_root / "releases" / f"{plan['shadow_release_id']}.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")

    inventory_lines = [
        "# Phase 0（阶段 0）只读清点",
        "",
        f"- Canonical commit（正式提交）：`{plan['canonical_commit']}`",
        f"- 冻结 DOCX（Word 文档）：{len(source_records)} 份",
        f"- 机械章节片段：{len(section_index)} 个",
        f"- 影子模块：{len(catalog_modules)} 个",
        f"- 草案发布清单：`{plan['shadow_release_id']}`",
        "",
        "## 来源文件",
        "",
        "| 文件 | 字节 | SHA-256（文件哈希） | 章节片段 |",
        "| --- | ---: | --- | ---: |",
    ]
    inventory_lines.extend(
        f"| `{record['path']}` | {record['size_bytes']} | `{record['sha256']}` | {record['section_count']} |"
        for record in source_records
    )
    inventory_lines.extend([
        "",
        "## 边界",
        "",
        "本清点和影子抽取不改变权威顺序、不修改 DOCX、不改变玩法语义，也不授予任何实现、验证、复审或用户接受状态。",
        "",
    ])
    (output_root / "migration" / "phase0-inventory.md").write_text("\n".join(inventory_lines), encoding="utf-8")

    dynamic_patterns = {
        "验证计数": re.compile(r"\b\d+/\d+\s*PASS\b", re.IGNORECASE),
        "成果状态快照": re.compile(
            r"(?:implemented\s*/\s*independently_verified|已完成实现|已实现并通过|已开始实现|已语义复审|用户\s*accepted|accepted（)",
            re.IGNORECASE,
        ),
        "阶段快照": re.compile(r"(?:当前阶段|PHASE\s*[A-Z].{0,28}(?:已|完成|开始)|\b[ABC]\d(?:\.\d)?\s*(?:已|完成))", re.IGNORECASE),
        "版本日期发布主题": re.compile(r"(?:\bv\d+(?:\.\d+)+\b|\br\d+\b|20\d{2}-\d{2}-\d{2}|同步版|统一定稿版)", re.IGNORECASE),
        "当前实现或资源快照": re.compile(
            r"(?:当前正式|当前运行资源|当前只提供|当前使用|production_wip|import_candidate|legacy_wip|\bfinal\b)",
            re.IGNORECASE,
        ),
    }
    contamination = [
        "# 影子模块动态污染候选",
        "",
        "> 本报告只用于 Phase 2（阶段 2）语义去重。命中不自动等于错误；四阶段状态词的结构定义等稳定规则可以保留，但具体完成度、PASS（通过）计数和当前资源快照必须移出长期模块。",
        "",
        "> 固定 SHADOW（影子）免责声明、模块头 schema（结构定义）和机器元数据不计入候选；报告只扫描机械来源片段正文。",
        "",
        "| 模块 | 行 | 分类 | 候选文本 |",
        "| --- | ---: | --- | --- |",
    ]
    category_counts = {name: 0 for name in dynamic_patterns}
    candidate_count = 0
    for entry in catalog_modules:
        path = output_root / entry["path"]
        in_fragment = False
        for line_number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if line.startswith("<!-- source-fragment "):
                in_fragment = True
                continue
            if line == "<!-- /source-fragment -->":
                in_fragment = False
                continue
            if not in_fragment:
                continue
            categories = [name for name, pattern in dynamic_patterns.items() if pattern.search(line)]
            if categories:
                compact = " ".join(line.split()).replace("|", "\\|")
                label = "、".join(categories)
                contamination.append(f"| `{entry['module_id']}` | {line_number} | {label} | {compact} |")
                candidate_count += 1
                for category in categories:
                    category_counts[category] += 1
    contamination.extend([
        "",
        f"候选命中：{candidate_count} 条（同一行可属于多个分类）。",
        "",
        "## 分类计数",
        "",
    ])
    contamination.extend(f"- {name}：{count} 条" for name, count in category_counts.items())
    contamination.extend([
        "",
        "## Phase 2 人工复核清单",
        "",
        "- [ ] 逐条区分稳定规则、设计合同与需要迁出长期模块的动态快照。",
        "- [ ] 版本号、日期和发布主题只保留在不可变 manifest、兼容映射或历史引用中。",
        "- [ ] 当前阶段、实现／验证／复审状态和 PASS 计数路由到动态状态或任务证据。",
        "- [ ] 具体资源当前状态路由到资源包状态索引；asset_status 枚举规则保留在 ART 合同。",
        "- [ ] 所有删除或路由化动作完成后复跑本报告，并由策划做语义复审。",
        "",
    ])
    (output_root / "migration" / "shadow-dynamic-contamination.md").write_text(
        "\n".join(contamination), encoding="utf-8"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

