#!/usr/bin/env python3
"""Build immutable R41 hero-skill manual-window release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R41-HERO-SKILL-MANUAL-WINDOW-01"
PARENT = "CH01-R40-TASK-USAGE-BUDGET-PAUSE-01"
CUTOVER_PARENT = "3be076074488ba55bd0902c275d8d71452c01f12"
MODULE_ID = "GD-HERO-001"
REVIEW_REL = "docs/reviews/gdd_hero_skill_manual_window_sync_01/README.md"
ACCEPTANCE_REL = "docs/validation/ch01_hero_skill_player_visible_feedback_implementation_01/user_acceptance.md"


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def build_module(doc_root: Path) -> dict:
    source = doc_root / "domains/gd/GD-HERO-001/r0003.md"
    target_rel = "domains/gd/GD-HERO-001/r0004.md"
    target = doc_root / target_rel
    text = source.read_text(encoding="utf-8")
    replacements = {
        "> PUBLISHED（已发布）：本修订在保留巨噬细胞射手既有单英雄运行合同的前提下，建立英雄局外成长、编组、技能能力、主城分支与单局快照的正式设计；旧抽牌／洗牌／弃牌／轮转方向由用户决定明确取代。":
        "> PUBLISHED（已发布）：本修订继承英雄系统既有设计，并以用户试玩接受结果明确需要目标的自动技能在有效目标出现后先提供完整配置化手动释放窗口；旧“首个目标出现即自动释放”语义被取代。",
        "- revision（修订号）：`3`": "- revision（修订号）：`4`",
        "COOLDOWN\n→ AUTO_CAST_WAIT\n→ CASTING\n→ COOLDOWN":
        "COOLDOWN\n→ AUTO_READY_NO_TARGET（需要目标且当前无目标）\n→ AUTO_CAST_WAIT（目标有效并提供完整手动窗口）\n→ CASTING\n→ COOLDOWN",
        "- 冷却结束后玩家可立即手动提前释放；若不操作，`auto_cast_delay` 结束后自动释放。":
        "- 冷却结束且具备释放条件后，玩家在完整 `auto_cast_delay` 内可以手动提前释放；若不操作，窗口结束后才自动释放。",
        "- 技术上需要目标而当前没有合法目标时进入 `AUTO_READY_NO_TARGET`；不重新计时，第一个合法目标出现后立即自动释放。":
        "- 技术上需要目标而当前没有合法目标时进入 `AUTO_READY_NO_TARGET`；第一个合法目标出现后进入 `AUTO_CAST_WAIT`，并从完整 `auto_cast_delay` 开始计时。倒计时内目标失效则回到 `AUTO_READY_NO_TARGET` 并取消本次计时；之后出现新合法目标时重新获得完整窗口。",
    }
    for old, new in replacements.items():
        if old not in text:
            raise RuntimeError(f"required source fragment missing: {old}")
        text = text.replace(old, new, 1)
    marker = "- 统一状态标识使用 `COOLDOWN`、`AUTO_CAST_WAIT`、`AUTO_READY_NO_TARGET`、`TARGETING`、`CASTING`；旧 `AUTO_WAIT`／`AUTO_READY` 只作来源术语，不进入新接口。"
    addition = marker + "\n- `auto_cast_delay` 继续配置化；当前四类 `workflow_test`（流程测试）技能统一使用5秒 `test_value`（测试值）以支持人工试玩，不构成正式平衡值。"
    if marker not in text:
        raise RuntimeError("state marker missing")
    text = text.replace(marker, addition, 1)
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(text, encoding="utf-8")
    return {
        "module_id": MODULE_ID,
        "title": "英雄局外成长、编组与单局投影设计",
        "domain": "GD",
        "revision": 4,
        "path": target_rel,
        "sha256": digest(target),
        "git_blob": blob(target),
        "dependencies": ["GD-SCOPE-001", "GD-WORLD-001", "GD-ECON-001", "GD-FUTURE-001", "GD-LOBBY-001"],
        "related": ["GD-STATUS-001", "ENG-ARCH-001", "ENG-COMBAT-001", "ENG-ECON-001", "ENG-ROADMAP-001", "ART-HERO-001"],
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    replacement = build_module(doc_root)
    modules = [replacement if item["module_id"] == MODULE_ID else dict(item) for item in parent_manifest["modules"]]

    assets = releases / f"{RELEASE}-assets"
    if assets.exists():
        shutil.rmtree(assets)
    shutil.copytree(releases / f"{PARENT}-assets", assets)

    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    for index, item in enumerate(catalog["modules"]):
        if item["module_id"] == MODULE_ID:
            catalog["modules"][index] = {
                **replacement,
                "owner": "策划设计窗口",
                "scope": "英雄身份、激活、局外成长、五人编组、常驻英雄卡、派遣、技能能力、主城分支与安全单局投影",
                "exclusions": "Godot实现、正式数值、正式第二英雄、正式美术音频、正式存储与多英雄并行完成度",
                "status": "published",
                "change_type": "semantic",
            }
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    boundary = {
        "target_required_no_target_state": "AUTO_READY_NO_TARGET",
        "valid_target_starts_full_manual_window": True,
        "workflow_test_manual_window_seconds": 5.0,
        "workflow_test_manual_window_is_formal_balance": False,
        "auto_cast_after_window_if_no_manual_input": True,
        "target_loss_cancels_current_countdown": True,
        "new_valid_target_restarts_full_window": True,
        "manual_targeting_pauses_countdown": True,
        "manual_cancel_restores_remaining_time": True,
        "formal_skill_values_changed": False,
        "multi_hero_runtime_activated": False,
    }
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 33,
        "changed_modules": [MODULE_ID],
        "unchanged_module_count": 32,
        "hero_skill_manual_window_boundary": boundary,
    })
    write_json(plan_path, plan)

    review_path = repo / REVIEW_REL
    acceptance_path = repo / ACCEPTANCE_REL
    evidence = {
        "schema_version": 1,
        "task_id": "GDD-HERO-SKILL-MANUAL-WINDOW-SYNC-01",
        "evidence_kind": "user_accepted_hero_skill_manual_window_sync",
        "review_path": REVIEW_REL,
        "review_sha256": digest(review_path),
        "user_acceptance_path": ACCEPTANCE_REL,
        "user_acceptance_sha256": digest(acceptance_path),
        **boundary,
    }
    write_json(assets / "hero-skill-manual-window-evidence.json", evidence)

    fixed_names = {
        key: Path(value["path"]).name
        for key, value in parent_manifest["fixed_inputs"].items()
    }
    fixed_names["hero_skill_manual_window_evidence"] = "hero-skill-manual-window-evidence.json"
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
    manifest_paths = sorted(
        path for path in releases.glob("CH01-R*.json")
        if json.loads(path.read_text(encoding="utf-8")).get("status") == "published"
    )
    write_json(releases / "release-index.json", {
        "schema_version": 1,
        "releases": [{
            "release_id": json.loads(path.read_text(encoding="utf-8"))["release_id"],
            "path": f"项目通用资料/正式文档/releases/{path.name}",
            "sha256": digest(path),
        } for path in manifest_paths],
    })
    (releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")


if __name__ == "__main__":
    main()

