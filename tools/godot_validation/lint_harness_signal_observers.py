#!/usr/bin/env python3
"""Fail-closed static lint for GDScript signal-observer lambda captures.

The policy rejects anonymous/nested functions that directly rebind a local
declared in an enclosing function scope.  Read-only captures and mutations of
container contents remain legal because they do not rebind the captured local.
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass, field
import hashlib
import json
import os
from pathlib import Path
import re
import tempfile
from typing import Any, Iterable


REPORT_SCHEMA_VERSION = 1
POLICY_VERSION = "gdscript_lambda_outer_local_rebinding_v1"

_IDENTIFIER = r"[A-Za-z_][A-Za-z0-9_]*"
_FUNCTION_TOKEN_RE = re.compile(r"\bfunc\b")
_LOCAL_DECLARATION_RE = re.compile(r"\bvar[ \t]+(" + _IDENTIFIER + r")\b")
_FOR_DECLARATION_RE = re.compile(r"\bfor[ \t]+(" + _IDENTIFIER + r")[ \t]+in\b")
_ASSIGNMENT_RE = re.compile(
    r"(?<![A-Za-z0-9_.])(" + _IDENTIFIER + r")[ \t]*(\+=|-=|\*\*=|\*=|/=|%=|&=|\|=|\^=|<<=|>>=|=(?!=))"
)


class LintInputError(ValueError):
    """Raised when a lint command specification cannot be trusted."""


@dataclass
class Scope:
    kind: str
    name: str
    start: int
    body_start: int
    end: int
    line: int
    indent: int
    params: set[str] = field(default_factory=set)
    declarations: set[str] = field(default_factory=set)
    parent: "Scope | None" = None


def _sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _write_json_atomic(path: Path, value: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(
        "w", encoding="utf-8", dir=path.parent, delete=False
    ) as temporary:
        json.dump(value, temporary, ensure_ascii=False, indent=2, sort_keys=True)
        temporary.write("\n")
        temporary_path = Path(temporary.name)
    os.replace(temporary_path, path)


def _mask_strings_and_comments(source: str) -> tuple[str, list[dict[str, Any]]]:
    masked = list(source)
    errors: list[dict[str, Any]] = []
    index = 0
    line = 1
    length = len(source)
    while index < length:
        character = source[index]
        if character == "\n":
            line += 1
            index += 1
            continue
        if character == "#":
            while index < length and source[index] != "\n":
                masked[index] = " "
                index += 1
            continue
        if character not in ("'", '"'):
            index += 1
            continue
        quote = character
        start_line = line
        triple = source.startswith(quote * 3, index)
        delimiter_length = 3 if triple else 1
        for offset in range(delimiter_length):
            masked[index + offset] = " "
        index += delimiter_length
        closed = False
        while index < length:
            if source[index] == "\n":
                if not triple:
                    break
                line += 1
                index += 1
                continue
            if source[index] == "\\":
                masked[index] = " "
                index += 1
                if index < length:
                    if source[index] == "\n":
                        line += 1
                    masked[index] = " " if source[index] != "\n" else "\n"
                    index += 1
                continue
            if source.startswith(quote * delimiter_length, index):
                for offset in range(delimiter_length):
                    masked[index + offset] = " "
                index += delimiter_length
                closed = True
                break
            masked[index] = " "
            index += 1
        if not closed:
            errors.append({
                "code": "unterminated_string",
                "line": start_line,
                "message": "string literal is not terminated",
            })
            if not triple:
                while index < length and source[index] != "\n":
                    masked[index] = " "
                    index += 1
    return "".join(masked), errors


def _line_offsets(source: str) -> list[int]:
    offsets = [0]
    for match in re.finditer("\n", source):
        offsets.append(match.end())
    return offsets


def _line_number(offsets: list[int], position: int) -> int:
    import bisect

    return bisect.bisect_right(offsets, position)


def _line_end(source: str, position: int) -> int:
    end = source.find("\n", position)
    return len(source) if end < 0 else end


def _line_indent(source: str, line_start: int) -> int:
    end = line_start
    while end < len(source) and source[end] in " \t":
        end += 1
    return len(source[line_start:end].expandtabs(4))


def _find_matching(masked: str, opening: int, left: str, right: str) -> int | None:
    depth = 0
    for index in range(opening, len(masked)):
        character = masked[index]
        if character == left:
            depth += 1
        elif character == right:
            depth -= 1
            if depth == 0:
                return index
    return None


def _block_end(source: str, masked: str, declaration_line_start: int, indent: int) -> int:
    position = _line_end(source, declaration_line_start)
    if position < len(source):
        position += 1
    while position < len(source):
        end = _line_end(source, position)
        visible = masked[position:end]
        if visible.strip() and _line_indent(source, position) <= indent:
            return position
        position = end + (1 if end < len(source) else 0)
    return len(source)


def _parameter_names(masked: str, opening: int, closing: int) -> set[str]:
    parameters: set[str] = set()
    text = masked[opening + 1 : closing]
    for part in text.split(","):
        match = re.match(r"[ \t\n]*(" + _IDENTIFIER + r")\b", part)
        if match:
            parameters.add(match.group(1))
    return parameters


def _case_id(function_name: str) -> str:
    match = re.match(r"_case_([ab])(\d{2})(?:_(.*))?$", function_name, re.IGNORECASE)
    if not match:
        return function_name
    suffix = ("_" + match.group(3)) if match.group(3) else ""
    return match.group(1).upper() + match.group(2) + suffix


def _find_scopes(source: str, masked: str, offsets: list[int]) -> tuple[list[Scope], list[dict[str, Any]]]:
    scopes: list[Scope] = []
    errors: list[dict[str, Any]] = []
    for token in _FUNCTION_TOKEN_RE.finditer(masked):
        start = token.start()
        line = _line_number(offsets, start)
        line_start = offsets[line - 1]
        after = token.end()
        name_match = re.match(r"[ \t]+(" + _IDENTIFIER + r")[ \t]*\(", masked[after:])
        if name_match:
            name = name_match.group(1)
            opening = after + name_match.end() - 1
            kind = "function"
        else:
            anonymous_match = re.match(r"[ \t]*\(", masked[after:])
            if not anonymous_match:
                errors.append({
                    "code": "ambiguous_func_syntax",
                    "line": line,
                    "message": "func token is neither a named function nor an anonymous function",
                })
                continue
            name = "<lambda>"
            opening = after + anonymous_match.end() - 1
            kind = "lambda"
        closing = _find_matching(masked, opening, "(", ")")
        if closing is None:
            errors.append({
                "code": "unterminated_func_parameters",
                "line": line,
                "message": "function parameter list is not terminated",
            })
            continue
        cursor = closing + 1
        while cursor < len(masked) and masked[cursor] in " \t\r\n":
            cursor += 1
        if masked.startswith("->", cursor):
            cursor += 2
            while cursor < len(masked) and masked[cursor] != ":":
                if masked[cursor] == "\n" and kind == "lambda":
                    break
                cursor += 1
        if cursor >= len(masked) or masked[cursor] != ":":
            errors.append({
                "code": "missing_func_body_colon",
                "line": line,
                "message": "function signature has no trustworthy body colon",
            })
            continue
        colon = cursor
        body_line_end = _line_end(source, colon)
        inline = bool(masked[colon + 1 : body_line_end].strip())
        body_start = colon + 1
        indent = _line_indent(source, line_start)
        end = body_line_end if inline else _block_end(source, masked, line_start, indent)
        scopes.append(Scope(
            kind=kind,
            name=name,
            start=start,
            body_start=body_start,
            end=end,
            line=line,
            indent=indent,
            params=_parameter_names(masked, opening, closing),
        ))
    scopes.sort(key=lambda item: (item.start, -(item.end - item.start)))
    for scope in scopes:
        candidates = [
            other for other in scopes
            if other is not scope and other.start < scope.start and scope.end <= other.end
        ]
        if candidates:
            scope.parent = max(candidates, key=lambda item: item.start)
    return scopes, errors


def _excluded_child_ranges(scope: Scope, scopes: list[Scope]) -> list[tuple[int, int]]:
    return sorted(
        (child.start, child.end)
        for child in scopes
        if child.parent is scope
    )


def _outside_ranges(position: int, ranges: list[tuple[int, int]]) -> bool:
    return not any(start <= position < end for start, end in ranges)


def _collect_declarations(masked: str, scopes: list[Scope]) -> None:
    for scope in scopes:
        declarations = set(scope.params)
        child_ranges = _excluded_child_ranges(scope, scopes)
        body = masked[scope.body_start : scope.end]
        for pattern in (_LOCAL_DECLARATION_RE, _FOR_DECLARATION_RE):
            for match in pattern.finditer(body):
                absolute = scope.body_start + match.start()
                if _outside_ranges(absolute, child_ranges):
                    declarations.add(match.group(1))
        scope.declarations = declarations


def _enclosing_case(scope: Scope) -> str:
    current: Scope | None = scope
    while current is not None:
        if current.kind == "function":
            return _case_id(current.name)
        current = current.parent
    return "<module>"


def _outer_declaration(scope: Scope, name: str) -> Scope | None:
    current = scope.parent
    while current is not None:
        if name in current.declarations:
            return current
        current = current.parent
    return None


def _delimiter_errors(masked: str, offsets: list[int]) -> list[dict[str, Any]]:
    errors: list[dict[str, Any]] = []
    pairs = {")": "(", "]": "[", "}": "{"}
    stack: list[tuple[str, int]] = []
    for index, character in enumerate(masked):
        if character in "([{":
            stack.append((character, index))
        elif character in pairs:
            if not stack or stack[-1][0] != pairs[character]:
                errors.append({
                    "code": "unmatched_delimiter",
                    "line": _line_number(offsets, index),
                    "message": "unmatched closing delimiter %s" % character,
                })
            else:
                stack.pop()
    for character, index in stack:
        errors.append({
            "code": "unclosed_delimiter",
            "line": _line_number(offsets, index),
            "message": "unclosed delimiter %s" % character,
        })
    return errors


def lint_gdscript_text(source: str, path: str) -> dict[str, Any]:
    masked, errors = _mask_strings_and_comments(source)
    offsets = _line_offsets(source)
    errors.extend(_delimiter_errors(masked, offsets))
    scopes, scope_errors = _find_scopes(source, masked, offsets)
    errors.extend(scope_errors)
    _collect_declarations(masked, scopes)
    hits: list[dict[str, Any]] = []
    for scope in scopes:
        if scope.kind != "lambda":
            continue
        child_ranges = _excluded_child_ranges(scope, scopes)
        body = masked[scope.body_start : scope.end]
        for match in _ASSIGNMENT_RE.finditer(body):
            absolute = scope.body_start + match.start()
            if not _outside_ranges(absolute, child_ranges):
                continue
            name = match.group(1)
            if name in scope.declarations:
                continue
            outer = _outer_declaration(scope, name)
            if outer is None:
                continue
            hits.append({
                "path": path,
                "case_id": _enclosing_case(scope),
                "line": _line_number(offsets, absolute),
                "column": absolute - offsets[_line_number(offsets, absolute) - 1] + 1,
                "name": name,
                "operator": match.group(2),
                "outer_scope": outer.name,
                "rule": "lambda_rebinds_outer_local",
            })
    for error in errors:
        error["path"] = path
    hits.sort(key=lambda item: (item["path"], item["case_id"], item["line"], item["column"], item["name"]))
    errors.sort(key=lambda item: (item["path"], item["line"], item["code"]))
    return {"hits": hits, "errors": errors}


def _is_gdscript_path(path: Path) -> bool:
    name = path.name
    return name.endswith(".gd") or name.endswith(".gd.source.txt")


def lint_paths(paths: Iterable[Path]) -> dict[str, Any]:
    source_records: list[dict[str, Any]] = []
    hits: list[dict[str, Any]] = []
    errors: list[dict[str, Any]] = []
    for raw_path in sorted(paths, key=lambda item: str(item.resolve())):
        path = raw_path.resolve()
        applicable = _is_gdscript_path(path)
        record: dict[str, Any] = {
            "path": str(path),
            "applicable": applicable,
            "sha256": _sha256_file(path),
        }
        source_records.append(record)
        if not applicable:
            continue
        try:
            scanned = lint_gdscript_text(path.read_text(encoding="utf-8"), str(path))
        except (OSError, UnicodeError) as error:
            errors.append({
                "path": str(path),
                "line": 0,
                "code": "source_read_error",
                "message": repr(error),
            })
            continue
        hits.extend(scanned["hits"])
        errors.extend(scanned["errors"])
    hits.sort(key=lambda item: (item["path"], item["case_id"], item["line"], item["column"], item["name"]))
    errors.sort(key=lambda item: (item["path"], item["line"], item["code"]))
    normalized = {
        "schema_version": REPORT_SCHEMA_VERSION,
        "policy_version": POLICY_VERSION,
        "sources": source_records,
        "hits": hits,
        "errors": errors,
    }
    digest = hashlib.sha256(
        json.dumps(normalized, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
    ).hexdigest()
    return {
        **normalized,
        "hit_count": len(hits),
        "error_count": len(errors),
        "passed": not hits and not errors,
        "scan_digest": digest,
    }


def lint_spec(spec: dict[str, Any]) -> dict[str, Any]:
    sources = spec.get("harness_sources")
    if not isinstance(sources, list) or not sources:
        raise LintInputError("harness_sources must be a non-empty JSON array")
    if not all(isinstance(item, str) and item for item in sources):
        raise LintInputError("harness_sources entries must be non-empty strings")
    if len(set(sources)) != len(sources):
        raise LintInputError("harness_sources must not contain duplicates")
    paths = [Path(item) for item in sources]
    for path in paths:
        if not path.is_absolute() or not path.is_file():
            raise LintInputError("harness source must be an existing absolute file: %s" % path)
    return lint_paths(paths)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--spec", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    arguments = parser.parse_args()
    try:
        spec_value: Any = json.loads(arguments.spec.read_text(encoding="utf-8"))
        if not isinstance(spec_value, dict):
            raise LintInputError("command spec must be a JSON object")
        report = lint_spec(spec_value)
        _write_json_atomic(arguments.output.resolve(), report)
    except (OSError, UnicodeError, json.JSONDecodeError, LintInputError) as error:
        print("HARNESS_FATAL: %s" % error)
        return 2
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())

