#!/usr/bin/env python3
"""Build immutable R42 first-version Return/Exit release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R42-RETURN-EXIT-FIRST-VERSION-01"
PARENT = "CH01-R41-HERO-SKILL-MANUAL-WINDOW-01"
CUTOVER_PARENT = "d01c3c7e1b8b8331b15d84f593220abd8197f51c"
REVIEW_REL = "docs/reviews/gdd_return_exit_first_version_design_01/README.md"


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(canonical_json(value))


def build_lobby(doc_root: Path) -> dict:
    source = doc_root / "domains/gd/GD-LOBBY-001/r0004.md"
    target_rel = "domains/gd/GD-LOBBY-001/r0005.md"
    target = doc_root / target_rel
    text = source.read_text(encoding="utf-8")
    replacements = {
        "> PUBLISHED（已发布）：本修订保留已实现的关卡与塔入口，并把【英雄】登记为设计已激活、实现前失败关闭的下一局外系统入口。":
        "> PUBLISHED（已发布）：本修订继承已实现的关卡、塔与英雄入口，并以用户批准的第一版规则加入大厅退出程序与战斗返回大厅的目标边界。",
        "- revision（修订号）：`4`": "- revision（修订号）：`5`",
        "- 适用范围：大厅基础界面、测试关卡、只读星星摘要、塔入口、英雄目标入口与阶段实现边界":
        "- 适用范围：大厅基础界面、测试关卡、只读星星摘要、塔／英雄入口、战斗返回大厅与大厅退出程序边界",
        "- 用户已完成英雄系统设计确认；【英雄】现为下一局外系统目标入口，内部规则由 `GD-HERO-001`（英雄局外成长、编组与单局投影设计）唯一承担。":
        "- 英雄系统入口、成长与编组测试链路已经接入并获用户试玩接受；内部规则继续由 `GD-HERO-001`（英雄局外成长、编组与单局投影设计）唯一承担。",
        "- 本发布只激活英雄设计与后续开发研究候选，不证明英雄入口代码可用。程序实现合入前，【英雄】必须继续不可点击、不可跳转、不可创建伪造档案或交易。":
        "- 本发布激活 Return/Exit（返回／退出）第一版设计；只授权后续实现战斗返回大厅与大厅退出程序，不激活存档、奖励、下一关或完整循环。",
        "- 【状态】、【奖励】与【设置】继续未激活；英雄系统基本功能与测试通过前不并行启动下一局外系统。":
        "- 【状态】、【奖励】与【设置】继续未激活；【退出游戏】是大厅壳层命令，不构成【设置】入口可用。",
        "- 右上 `settings`（设置）继续只展示、不可点击。":
        "- 右上 `settings`（设置）继续只展示、不可点击；大厅首页另设独立【退出游戏】按钮。",
        "| `hero` | 已激活 | 实现合入前不可用 | 英雄 HERO／CORE 页 |":
        "| `hero` | 已激活 | 可用 | 英雄 HERO／CORE 页 |",
        "- 实现前点击／聚焦【英雄】不得发布导航、初始化英雄系统、写测试档案或扣除资源。":
        "- 【英雄】入口发布明确的英雄页面导航请求；英雄页面通过正式数据接口读取只读投影并发出交易请求。",
        "- 实现后，【英雄】可以发布一个明确的英雄页面导航请求；英雄页面自行通过正式数据接口读取只读投影并发出交易请求。":
        "- 英雄页面不可把测试1～测试4误标成正式新英雄，也不得泄漏旧 warrior（战士）命名。",
        "## 5. 失败边界": "## 6. 失败边界",
        "## 6. 英雄实现后的最低大厅验收": "## 7. Return/Exit 实现后的最低大厅验收",
        "## 7. 明确非目标": "## 8. 明确非目标",
        "- 不实现正式选关、状态系统、日常任务、宝箱、奖励领取、设置内容、账号、存档、返回／退出、下一关或完整循环。":
        "- 不实现正式选关、状态系统、日常任务、宝箱、奖励领取、设置内容、账号、存档、下一关或完整循环。",
    }
    for old, new in replacements.items():
        if old not in text:
            raise RuntimeError(f"required lobby fragment missing: {old}")
        text = text.replace(old, new, 1)
    marker = "## 6. 失败边界"
    section = """## 5. 大厅退出程序合同

- 【退出游戏】只在大厅提供；战斗暂停菜单第一版不直接退出程序，玩家须先返回大厅。
- 点击【退出游戏】必须显示二次确认，并明确提示当前测试档案只存在于内存，退出程序后不会保留。
- 取消确认不发布退出请求，也不改变档案、编组、货币、页面或交易。
- 确认后才请求退出程序；不得在退出前偷偷写入文件、偏好设置或其它持久化介质。
- 同一进程内从战斗返回大厅时，合法 `PlayerProfile`（玩家档案）、英雄编组、塔成长测试数据和星星投影继续保留；该事实不等于 Save（存档）或跨进程恢复。

## 6. 失败边界"""
    text = text.replace(marker, section, 1)
    acceptance_marker = "- 机器证据证明导航、数据和无副作用；用户试玩只判断页面层级、信息清晰度和入口体验，不推导正式美术、技能、数值、存储或英雄内容完成。"
    acceptance_addition = acceptance_marker + "\n- 【退出游戏】的取消路径必须保持进程运行且零副作用；确认路径必须在真实按钮输入后退出进程，并留下可判定退出码。\n- 从战斗返回大厅后，内存档案投影保持，单局对象／计时器／投射物／波次不得残留；退出程序重启后不宣称恢复档案。"
    if acceptance_marker not in text:
        raise RuntimeError("lobby acceptance marker missing")
    text = text.replace(acceptance_marker, acceptance_addition, 1)
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(text, encoding="utf-8")
    return {
        "module_id": "GD-LOBBY-001",
        "title": "大厅基础框架设计",
        "domain": "GD",
        "revision": 5,
        "path": target_rel,
        "sha256": digest(target),
        "git_blob": blob(target),
        "dependencies": ["GD-SCOPE-001"],
        "related": ["GD-FUTURE-001", "GD-TOWER-META-001", "GD-HERO-001", "ENG-ROADMAP-001", "ENG-ARCH-001"],
    }


def build_run_flow(doc_root: Path) -> dict:
    source = doc_root / "domains/gd/GD-RUN-FLOW-001/r0002.md"
    target_rel = "domains/gd/GD-RUN-FLOW-001/r0003.md"
    target = doc_root / target_rel
    text = source.read_text(encoding="utf-8")
    replacements = {
        "> PUBLISHED（已发布）：本文件是不可变正式修订；默认权威由 `releases/CURRENT`（当前发布指针）解析。":
        "> PUBLISHED（已发布）：本修订继承加载、准备、开波、暂停与重开合同，并加入用户批准的第一版战斗返回大厅、确认与单局清理边界。",
        "- revision（修订号）：`2`": "- revision（修订号）：`3`",
        "- 适用范围：加载、准备、开波、暂停、重开与单局生命周期":
        "- 适用范围：加载、准备、开波、暂停、重开、返回大厅与单局生命周期",
        "- change_type（变更类型）：`editorial`（编辑迁移）":
        "- change_type（变更类型）：`semantic`（语义）",
        "- 当前不制作 Return（返回）按钮，待 Lobby（大厅）完成后再加入；暂停菜单当前也不提供 Exit（退出），第一版只保留继续与重新开始。":
        "- 暂停菜单提供 Return（返回大厅）但不提供 Exit（退出游戏）。点击返回必须二次确认并明确提示“本局进度不会保留”；取消确认保持原暂停现场且零副作用。",
        "- 第一版不加入战斗加速、下一关、永久奖励或局外成长。":
        "- Return（返回大厅）不等于胜利、失败或结算，不发放奖励、不进入下一关、不自动保存。第一版仍不加入战斗加速或战斗中直接退出程序。",
    }
    for old, new in replacements.items():
        if old not in text:
            raise RuntimeError(f"required run-flow fragment missing: {old}")
        text = text.replace(old, new, 1)
    marker = "- 暂停冻结正式战斗计时、敌人、塔、英雄、投射物、波次生成和英雄冷却；正式相机始终保持固定世界构图。"
    addition = marker + "\n\n- 确认返回后先阻止新的单局推进，再由单局所有者清理波次、敌人、塔、英雄、投射物、计时器、冷却、待确认部署、信号连接与其它 run-scoped（单局域）状态，完成后才切换到大厅。\n\n- 返回大厅时，同一程序进程内合法 `PlayerProfile`（玩家档案）、英雄编组、塔成长测试数据与星星投影继续存在；不得把进程内保留写作磁盘存储或跨进程恢复。"
    if marker not in text:
        raise RuntimeError("run-flow pause marker missing")
    text = text.replace(marker, addition, 1)
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(text, encoding="utf-8")
    return {
        "module_id": "GD-RUN-FLOW-001",
        "title": "加载与单局流程设计",
        "domain": "GD",
        "revision": 3,
        "path": target_rel,
        "sha256": digest(target),
        "git_blob": blob(target),
        "dependencies": ["GD-SCOPE-001", "GD-MAP-001"],
        "related": ["GD-RESULTS-001", "ENG-RUN-VALIDATION-001"],
    }


def main() -> None:
    repo = Path(__file__).resolve().parents[2]
    doc_root = repo / "项目通用资料/正式文档"
    releases = doc_root / "releases"
    parent_manifest = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
    replacements = {
        item["module_id"]: item
        for item in (build_lobby(doc_root), build_run_flow(doc_root))
    }
    modules = [replacements.get(item["module_id"], dict(item)) for item in parent_manifest["modules"]]

    assets = releases / f"{RELEASE}-assets"
    if assets.exists():
        shutil.rmtree(assets)
    shutil.copytree(releases / f"{PARENT}-assets", assets)

    catalog_path = assets / "module-catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    catalog["authority_pointer"] = f"releases/{RELEASE}.json"
    catalog_replacements = {
        "GD-LOBBY-001": {
            **replacements["GD-LOBBY-001"],
            "owner": "策划设计窗口",
            "scope": "大厅基础界面、测试关卡、塔／英雄入口、战斗返回大厅与大厅退出程序边界",
            "exclusions": "正式选关、状态／奖励、存档、正式美术音频、数值平衡与完整循环",
            "status": "published",
            "change_type": "semantic",
        },
        "GD-RUN-FLOW-001": {
            **replacements["GD-RUN-FLOW-001"],
            "owner": "策划设计窗口",
            "scope": "加载、准备、开波、暂停、重开、返回大厅与单局生命周期",
            "exclusions": "运行接口、存档、奖励、下一关与当前实现完成度",
            "status": "published",
            "change_type": "semantic",
        },
    }
    for index, item in enumerate(catalog["modules"]):
        if item["module_id"] in catalog_replacements:
            catalog["modules"][index] = catalog_replacements[item["module_id"]]
    write_json(catalog_path, catalog)
    write_json(doc_root / "catalog/module-catalog.json", catalog)

    boundary = {
        "battle_return_location": "pause_menu",
        "battle_return_requires_confirmation": True,
        "battle_return_warning": "current_run_not_preserved",
        "cancel_has_no_side_effects": True,
        "confirmed_return_cleans_run_scope": True,
        "confirmed_return_target": "lobby",
        "in_process_profile_memory_preserved": True,
        "disk_save_activated": False,
        "lobby_exit_requires_confirmation": True,
        "lobby_exit_warns_memory_loss": True,
        "battle_direct_exit_available": False,
        "reward_next_level_or_auto_save_activated": False,
        "settings_activated": False,
    }
    plan_path = assets / "task-order-plan.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    plan.update({
        "release_id": RELEASE,
        "parent_release_id": PARENT,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 33,
        "changed_modules": ["GD-LOBBY-001", "GD-RUN-FLOW-001"],
        "unchanged_module_count": 31,
        "return_exit_first_version_boundary": boundary,
    })
    write_json(plan_path, plan)

    review_path = repo / REVIEW_REL
    evidence = {
        "schema_version": 1,
        "task_id": "GDD-RETURN-EXIT-FIRST-VERSION-DESIGN-01",
        "evidence_kind": "user_approved_return_exit_first_version_design",
        "review_path": REVIEW_REL,
        "review_sha256": digest(review_path),
        **boundary,
    }
    write_json(assets / "return-exit-first-version-evidence.json", evidence)

    fixed_names = {key: Path(value["path"]).name for key, value in parent_manifest["fixed_inputs"].items()}
    fixed_names["return_exit_first_version_evidence"] = "return-exit-first-version-evidence.json"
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

