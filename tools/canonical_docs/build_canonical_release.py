#!/usr/bin/env python3
"""Build the immutable Phase 2 canonical Markdown release from Phase 1 shadow inputs."""

from __future__ import annotations

import hashlib
import json
import re
import shutil
import subprocess
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
DOC_ROOT = ROOT / "项目通用资料/正式文档"
RELEASE_ID = "CH01-R26-CANONICAL-01"
CUTOVER_PARENT = "3af4fa28836ee022df417a2846097f9535c79f8f"


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def git_blob(data: bytes) -> str:
    header = f"blob {len(data)}\0".encode()
    return hashlib.sha1(header + data).hexdigest()


def links(values: list[str]) -> str:
    return "、".join(f"`{value}`" for value in values) if values else "无"


def parse_candidates() -> list[dict[str, str | int]]:
    path = DOC_ROOT / "migration/shadow-dynamic-contamination.md"
    rows: list[dict[str, str | int]] = []
    pattern = re.compile(r"^\| `([^`]+)` \| (\d+) \| ([^|]+) \| (.*) \|$")
    for raw in path.read_text(encoding="utf-8").splitlines():
        match = pattern.match(raw)
        if match:
            rows.append({
                "module_id": match.group(1),
                "shadow_line": int(match.group(2)),
                "classification": match.group(3).strip(),
                "text": match.group(4).replace("\\|", "|"),
            })
    if len(rows) != 78:
        raise RuntimeError(f"expected 78 contamination candidates, found {len(rows)}")
    return rows


RETAIN_KEYS = {
    ("GD-WORLD-001", 69), ("GD-WORLD-001", 111), ("GD-WORLD-001", 125),
    ("GD-SCOPE-001", 31), ("GD-SCOPE-001", 46), ("GD-SCOPE-001", 90),
    ("GD-SCOPE-001", 94), ("GD-MAP-001", 38), ("GD-FEEDBACK-001", 35),
    ("GD-BALANCE-001", 27), ("GD-STATUS-001", 77),
    ("ART-HERO-001", 74), ("ART-ASSET-DELIVERY-001", 25),
    ("GOV-SOURCE-ROUTING-001", 43), ("GOV-TASK-LIFECYCLE-001", 93),
    ("GOV-TASK-LIFECYCLE-001", 125), ("GOV-CLOSEOUT-001", 25),
    ("GOV-CLOSEOUT-001", 37), ("GOV-CLOSEOUT-001", 41),
    ("GOV-CLOSEOUT-001", 55), ("GOV-CLOSEOUT-001", 67),
    ("GOV-DOC-SYNC-001", 39),
}


REPLACEMENTS: dict[tuple[str, int], tuple[str, str, str]] = {
    ("GD-WORLD-001", 55): (
        "split", "保留世界观身份，资源实例状态改由资源包状态索引提供",
        "基础防御塔代表免疫防线中的长期驻守、稳定火力或防御设施；它们在道路外部署并承担持续布局价值。Ch01-1 的基础塔身份为抗体发射节点，旧中性灰盒仅有历史机制验证意义。",
    ),
    ("GD-SCOPE-001", 25): (
        "split", "保留首版范围，完成度与接受状态迁入当前状态",
        "Ch01-1 的首版范围固定为 1 个基础塔抗体发射节点、1 张英雄卡巨噬细胞射手、3 类普通敌人与 5 波战斗；Loading（加载）、单局流程、评星、胜负结算和最低反馈属于该范围。",
    ),
    ("GD-SCOPE-001", 32): (
        "split", "保留基础塔职责，具体资源实例状态迁入资源包状态索引",
        "| 基础塔 | 抗体发射节点；道路外部署、远程单体稳定输出。 |",
    ),
    ("GD-SCOPE-001", 76): (
        "split", "保留范围排除，当前接入与资源快照迁出",
        "- 不加入正式经济平衡或高地玩法；局内地图、单位、HUD、VFX 与可读性精修必须由独立任务激活。",
    ),
    ("GD-TOWER-001", 27): (
        "split", "保留塔身份、职责与旧名称禁用，资源实例状态迁出",
        "- Ch01-1 只提供一个基础塔：抗体发射节点。其职责为道路外部署、远程、单体、稳定输出；不得使用旧 macrophage-warrior 的角色、美术、UI 图标或近战语义。",
    ),
    ("GD-ENEMIES-WAVES-001", 25): (
        "split", "保留敌人职责、测试值与范围排除，资源实例状态迁出",
        "- 首关使用胆红素软泥怪、胆红素疾滴和胆红素浓积团，分别承担基础、速度和耐久压力；三者均为普通敌人体量。护甲测试值为：胆红素软泥怪 = 0；胆红素疾滴 = 1；胆红素浓积团 = 4。分裂、再生及其他复杂能力不进入首版范围。",
    ),
    ("GD-STATUS-001", 67): (
        "split", "保留 Debug-only 与非正式内容边界，验证计数和接受状态迁入任务证据／当前状态",
        "- 该面板与五份 StatusEffectProfile（状态效果配置）只服务调试试玩：不构成正式 Buff（增益）／Debuff（减益）库、正式触发来源、图标、视觉特效、音频或平衡基线，也不改变任何资源 asset_status（资源状态）。",
    ),
    ("GD-STATUS-001", 119): (
        "split", "把阶段完成表述改为长期验收合同",
        "状态反馈必须独立验证：有／无护甲条条件、护甲条与生命条的固定上下关系、无数字首版、暂停／继续冻结与恢复、胜败或场景卸载后的运行时状态清理、固定相机及相关回归。",
    ),
    ("ENG-ARCH-001", 50): (
        "replace_with_dependency", "移除文档版本绑定，改为当前发布中的 GD 模块依赖",
        "工程执行合同只补充阶段拆分、数据／运行合同、验证、回传和停止条件，不另设玩法规则；玩法边界由当前发布的 GD（游戏设计）模块提供。",
    ),
    ("ENG-ARCH-001", 58): (
        "replace_with_dependency", "旧 DOCX 版本引用改为正式发布依赖路由",
        "- 玩法基线必须从 `CURRENT`（当前发布指针）解析目标 GD（游戏设计）模块及其硬依赖。",
    ),
    ("ENG-ARCH-001", 60): (
        "split", "保留地图运行合同，删除“当前”快照措辞",
        "- Ch01 地图运行合同为单条 ordered Path2D（有序路径节点）、无交汇、两个回环、核心 104 px、单侧包边 16 px、总宽 136 px。",
    ),
    ("ENG-ARCH-001", 64): (
        "split", "保留基础塔运行身份与旧名禁用，资源状态迁出",
        "- 基础塔运行身份为抗体发射节点：道路外部署、远程单体稳定输出；不得复用 warrior 正式身份。",
    ),
    ("ENG-ARCH-001", 74): (
        "retain_stable", "R4 是合同内标识，不是发布版本快照",
        "| R4 Runtime | 地图图层、单条 Path2D、入口、主城锚点。 | 路径连续、无交汇、两个回环、视觉与几何一致。 |",
    ),
    ("ENG-RUN-VALIDATION-001", 45): (
        "replace_with_dependency", "移除 DOCX 版本绑定，保留首版范围验证门禁",
        "1. 完整关卡规格以当前发布的 `GD-SCOPE-001`（项目定位与第一版范围）为边界；不得自动扩展第二座塔、第二名英雄、大型敌人、Boss（首领）、技能、肉鸽或局外成长。",
    ),
    ("ENG-RUN-VALIDATION-001", 47): (
        "split", "保留资源精修与门禁规则，当前接入快照迁出",
        "1. 基础塔后续资源精修、独立复审和资源状态晋级必须另行派单；旧灰盒只保留历史回归对照。",
    ),
    ("ENG-RUN-VALIDATION-001", 49): (
        "split", "保留数值状态门禁，当前接入快照迁出",
        "1. 三类敌人与五波的 test_value（测试值）不得因节奏复审、数值调整或美术精修而自动写成 balance_candidate（平衡候选值）、balanced_baseline（阶段平衡基线）或 final（最终）。",
    ),
    ("ENG-RUN-VALIDATION-001", 53): (
        "split", "把当前实现措辞改为长期加载与结算合同",
        "1. Loading（加载）完整显示加载图且进度映射真实初始化；表现替换仍必须映射真实进度。Victory（胜利）显示 1–3 星与重来；Defeat（失败）显示固定鼓励文案与“重来一次”；Return（返回）入口须另行激活。",
    ),
    ("ENG-RUN-VALIDATION-001", 55): (
        "split", "保留 VFX 与音频激活门禁，资源实例状态迁出",
        "1. VFX（视觉特效）与音频必须先完成需求清单和用户审核，再按获批资源状态接入。",
    ),
    ("ENG-COMBAT-001", 50): (
        "split", "保留永久、唯一来源、单位本地合同与四阶段门禁，阶段快照迁出",
        "• 永久 Modifier / Effect（修正／效果）必须保持唯一来源、单位本地；临时效果、持续时间、叠层、状态 UI / VFX、跨单位影响、多来源组合、经济与局外系统必须逐项激活。成果仍须分别记录 implemented、independently_verified、semantic_reviewed 与 accepted，技术 PASS 不得推导阶段完成。",
    ),
    ("ENG-STATUS-001", 69): (
        "split", "保留状态反馈与清理合同，完成度、计数和接受状态迁出",
        "- 最小玩家可读状态反馈必须满足：护甲条仅在 armor_max > 0 时显示于生命条上方，首版无数字；Pause/Resume（暂停／继续）冻结状态时间，终局与场景卸载清理对应状态。",
    ),
    ("ENG-STATUS-001", 85): (
        "split", "保留回归和入口门禁，当前完成表述迁出",
        "- 状态效果变更必须运行 B1／B2 相关回归、五波、Victory（胜利）、Defeat（失败）、Restart（重新开始）与重复进入关卡回归；Exit（退出）或 Return（返回）须由设计模块明确激活。技术 PASS（通过）不等于正式平衡、正式美术或用户 accepted（接受）。",
    ),
    ("ART-TOWER-001", 27): (
        "split", "保留视觉方向与旧图禁用，当前接入和资源实例状态迁出",
        "- 抗体发射节点使用已确认的概念方向；不得使用旧 warrior 角色图，也不得因技术通过自动标记为 final（最终）。",
    ),
    ("ART-TOWER-001", 31): (
        "split", "保留精修与晋级门禁，当前资源快照迁出",
        "- 基础塔后续精修、状态晋级和扩展形态必须按真实资源、manifest（清单）、实机证据和用户审核另行判断。",
    ),
    ("ART-CH01-FEEDBACK-001", 29): (
        "split", "保留 UI 与反馈合同，具体资源实例状态迁出",
        "- 英雄卡 UI 必须独立于基础塔建造按钮，显示 READY、DEPLOYING、DEPLOYED、COOLDOWN 与剩余秒数。临时射速效果生效时，英雄头顶显示短时状态图标，英雄卡槽显示剩余秒数，并以射击节奏／枪口亮度提供轻量反馈；不得用 Debug（调试）视觉替代正式资源。",
    ),
    ("ART-CH01-FEEDBACK-001", 49): (
        "split", "保留塔视觉与审核门禁，当前资源实例状态迁出",
        "- 抗体发射节点的身份、轮廓、攻击表现、一次升级方向与 UI icon（界面图标）属于已确认设计；后续精修、替换或状态晋级仍须按真实资源、manifest（清单）、实机证据和用户审核执行。",
    ),
    ("ART-CH01-FEEDBACK-001", 59): (
        "split", "保留敌人视觉职责与变更审核，当前资源实例状态迁出",
        "- 胆红素软泥怪、胆红素疾滴和胆红素浓积团分别表达基础、速度和耐久压力；轮廓、色彩、动作、尺寸或状态晋级发生改变时须另交用户审核。",
    ),
    ("ART-CH01-FEEDBACK-001", 75): (
        "move_current_status", "UI 候选选择属于动态未决事项",
        "",
    ),
    ("ART-CH01-FEEDBACK-001", 95): (
        "split", "改为资源交付稳定门禁，不保存具体实例状态",
        "- 新资源必须由任务单指定初始 asset_status（资源状态）；实机复审通过后才可申请晋级，技术 PASS 不自动晋级。",
    ),
    ("GOV-SOURCE-ROUTING-001", 39): (
        "move_manifest_history", "旧发布依据迁入发布与兼容历史",
        "",
    ),
    ("GOV-SOURCE-ROUTING-001", 45): (
        "split", "保留单位身份边界，具体资源实例状态迁出",
        "| 身份边界：巨噬细胞射手是英雄卡，不归类为塔；抗体发射节点是基础塔，两者保持独立部署、管理与生命周期。 |",
    ),
    ("GOV-SOURCE-ROUTING-001", 54): (
        "replace_with_dependency", "切换为 CURRENT→正式发布清单→模块路由",
        "- 当前正式规则必须从 `项目通用资料/正式文档/releases/CURRENT` 解析正式 Manifest（发布清单），再加载目标模块及 dependencies（硬依赖）。",
    ),
}


HIGH_RISK_APPEND = {
    "GD-RUN-FLOW-001": """
## 固定相机合同

正式战斗相机使用固定世界取景。英雄、敌人、塔或其他角色在部署、交战、受伤、死亡、冷却、Victory（胜利）或 Defeat（失败）期间均不得驱动相机跟随、重新居中或移动。验证应调整测试角色或使用独立的证据 overlay／viewport（叠加层／视口），不得移动正式 Demo（演示版本）相机。
""",
    "ENG-RUN-VALIDATION-001": """
## 固定相机与探针兼容

- 真实视口证据必须保持正式固定相机；需要展示视野外信息时使用证据专用叠加层或独立视口。
- `ch01_demo_scene.gd` 中既有 probe-style（探针式）命令行参数属于验证表面；除非任务明确、完整地替换其用途与调用方，否则必须保持兼容。
""",
    "ENG-ARCH-001": """
## 主城吸收运行合同

每条终止于主城的敌人路线必须把 `path_goal`（路径终点）与 `goal_absorption_anchor`（主城吸收锚点）定义为不同运行概念。前者是有序路径的几何终点；后者是位于路径上且进入主城可见接收主体内部的点，漏怪结算、主城伤害、交战清理和敌人移除在此恰好执行一次。敌人不得穿过主城或在其远侧重新可见；不得用屏幕边缘、接近 1.0 的路径比例或资源包围框边缘代替吸收锚点。
""",
    "ENG-COMBAT-001": """
## 可见实体投射物首次命中合同

每个可见实体投射物必须命中显式 target-body hit profile（目标身体命中配置）：依据目标不透明身体 alpha 并通过实际运行视觉变换映射。不得瞄准或结算敌人根点、完整画布、完整视觉包围范围或过大的玩法／交战碰撞形状。使用 swept segment first-contact detection（连续线段首次接触检测），避免高速、大 delta（时间步长）或帧率导致穿透。首次接触时同一更新内结算一次伤害、生成至多一个已配置 impact VFX（命中特效）、触发匹配 hit／death（受击／死亡）反馈，并移除或隐藏弹体。目标失效时不得静默改锁，除非正式设计另有规定。
""",
    "GD-HERO-001": """
## 旧身份防泄漏

第一张英雄卡的正式身份为巨噬细胞射手；旧“巨噬细胞-战士”／macrophage-warrior 仅为历史占位，不得进入玩家可见正式 UI（用户界面）、任务单或设计文档，也不得把英雄卡重新归类为塔。
""",
}


EXTRA_TEXT_REPLACEMENTS = {
    "GD-WORLD-001": {
        "用途：统一世界观、免疫单位身份、章节题材与叙事边界；不替代主 GDD、工程规则或美术规范。": "用途：统一世界观、免疫单位身份、章节题材与叙事边界；不替代当前发布中的其他 GD（游戏设计）、ENG（工程与验证）或 ART（美术与资源）模块。",
    },
    "ENG-ARCH-001": {
        "1. 当前实现基线已进入 main；后续正式节点开工前仍须核对基线、工作树、分支、提交权限和独立验证边界。": "1. 每个正式节点开工前必须核对 Canonical Baseline（正式基线）、Active Task Truth（活动任务事实源）、工作树、分支、提交权限和独立验证边界。",
    },
    "ENG-COMBAT-001": {
        "## 14. A6 完成状态与后续边界": "## Attack／Projectile／Upgrade 合同边界",
        "• 状态：A6-01 至 A6-04B 已完成；本节记录收口事实，不构成 PHASE B 开发授权。\n": "",
        "• 已完成 TowerProfile、HeroCardProfile 与运行脚本的字段所有权盘点；共享 Attack／Projectile／Upgrade 合同与单位专属部署、交战字段保持分离，未引入万能 Profile。": "• TowerProfile、HeroCardProfile 与运行脚本必须明确字段所有权；共享 Attack／Projectile／Upgrade 合同与单位专属部署、交战字段保持分离，不得引入万能 Profile。",
        "• Data Contract 已覆盖 damage、attack interval、range、projectile speed／lifetime／visual identity、命中结算、upgrade cost／effect、单位与 test_value 状态；Runtime Contract 已覆盖实例化、目标失效、身体首次接触、升级应用、失败关闭与兼容清理。": "• Data Contract 必须覆盖 damage、attack interval、range、projectile speed／lifetime／visual identity、命中结算、upgrade cost／effect、单位与 test_value 状态；Runtime Contract 必须覆盖实例化、目标失效、身体首次接触、升级应用、失败关闭与兼容清理。",
    },
    "ENG-ROADMAP-001": {
        "- PHASE A（战斗数据基础）：A1 EnemyProfile、A2 WaveDefinition / WaveRunner、A3 TowerProfile、A4 HeroCardProfile、A5 Core / Run 基础配置与 A6 Attack / Projectile / Upgrade 共享数据收口均已完成当前实现、独立验证与策划语义复审。\n": "",
        "- PHASE D：LevelRunConfig（关卡运行配置）与 Run Lifecycle（单局生命周期）。": "- PHASE D：LevelRunConfig（关卡运行配置）与 Run Lifecycle（单局生命周期）；标题只定义条件路线，不构成激活。",
        "- D｜Level / Run Foundation（关卡／单局基础）：设计已确认 PREPARE（准备阶段）／WAVE_RUNNING（波次进行）／INTER_WAVE（波间）／VICTORY（胜利）／DEFEAT（失败）生命周期；实现未开始。": "- D｜Level / Run Foundation（关卡／单局基础）：运行生命周期必须由对应 GD（游戏设计）模块锁定并经用户激活；路线标题不授权实现。",
        "- G｜Meta Foundation：PlayerProfile、Save、Reward、Progression 等，当前待设计、未激活。": "- G｜Meta Foundation：PlayerProfile、Save、Reward、Progression 等须先完成用户设计确认并独立激活。",
        "- H｜Lobby / Meta Feature：功能型大厅，当前待设计、未激活。": "- H｜Lobby / Meta Feature：功能型大厅须先完成用户设计确认并独立激活。",
        "- I｜完整局外成长：永久升级、消耗、解锁、奖励，当前待设计、未激活。": "- I｜完整局外成长：永久升级、消耗、解锁、奖励须先完成用户设计确认并独立激活。",
        "## 13.1 当前阶段\n": "",
        "- PHASE F：只实现最新 GDD（游戏设计文档）中由用户确认的局内功能。": "- PHASE F：只实现当前发布适用 GD（游戏设计）模块中由用户确认的局内功能。",
        "- F｜局内功能：只依据最新 GDD（游戏设计文档）和用户批准清单逐项实现；外部研究不承担设计选择。": "- F｜局内功能：只依据当前发布适用 GD（游戏设计）模块和用户批准清单逐项实现；外部研究不承担设计选择。",
    },
    "GOV-SOURCE-ROUTING-001": {
        "文档性质：当前唯一主 GDD。统一玩家可见玩法、系统、关卡边界、数值状态与阶段目标；工程实现细节由 Codex 补充版和执行口径承载。": "文档性质：正式事实源路由合同。当前规则由 `releases/CURRENT`（当前发布指针）选择不可变 Release Manifest（发布清单），再按模块编号、中文名称及硬依赖解析。",
        "- 主 GDD 负责玩法、系统、关卡、工程边界与版本验收；美术规范负责视觉与资源交付；背景设定负责世界观与角色身份；当前状态文档只记录实时进度。": "- GD（游戏设计）模块负责玩家可见规则、范围与世界观；ENG（工程与验证）模块负责运行合同与验证门禁；ART（美术与资源）模块负责视觉与资源交付；GOV（治理与协作）模块负责权责与流程；`当前状态.md` 只记录高层动态进度。",
        "- 项目实时协作记忆位于 项目通用资料/项目记忆；它记录状态与流程，不覆盖正式 GDD。": "- 项目实时协作记忆位于 `项目通用资料/项目记忆/`；它记录动态状态、任务与追溯，不覆盖当前发布中的正式模块合同。",
        "- 用户在对话中的明确澄清高于文档中的旧表述；策划中枢负责同步修正文档。": "- 用户在对话中的明确澄清高于已过期表述；策划中枢负责把确认结果写入受影响模块的新 revision（修订号）并生成新的不可变发布清单。",
    },
    "GOV-DOC-SYNC-001": {
        "## 11. 游戏内容文档同步": "## 11. 正式模块与动态状态同步",
        "- 新增、修改或补充玩法、角色、关卡、数值、经济、成长、玩家可见 UI／反馈或正式资源边界后，策划中枢立即判断受影响文档。": "- 新增、修改或补充玩法、角色、关卡、数值、经济、成长、玩家可见 UI／反馈或正式资源边界后，策划中枢立即判断受影响的正式模块与动态状态入口。",
        "- 涉及设计口径时同步更新主 GDD；涉及执行与架构时同步 Codex 补充版／执行口径；涉及视觉交付时同步美术规范；涉及世界观时同步背景设定；所有变化都同步当前状态。": "- 涉及设计口径时更新对应 GD（游戏设计）模块；涉及执行与架构时更新 ENG（工程与验证）模块；涉及视觉交付时更新 ART（美术与资源）模块；涉及治理时更新 GOV（治理与协作）模块。高层动态变化同步 `当前状态.md`，具体资源实例状态同步 `资源包状态索引.md`。",
        "- 修改时更新版本号、日期、任务编号和替代关系；旧版移入历史目录，正式目录只保留六份当前文件。": "- 每个被修改模块递增自身 revision（修订号），生成新的不可变 Release Manifest（发布清单）并更新 CURRENT（当前发布指针）；未受影响模块保持原 revision 与字节。DOCX／PDF（Word 文档／文档）仅在用户需要发布格式时按需生成，不作为日常编辑真源。",
        "- 同步消息至少包含新版本、当前阶段、下一候选节点、未激活阶段、资源状态影响和是否构成派单。": "- 同步消息至少包含 release_id（发布编号）、模块编号＋中文名称、实际 revision、动态状态影响、资源状态影响和是否构成派单。",
    },
    "GOV-WINDOWS-001": {
        "| 策划设计窗口（中枢） | 发现问题、核对 GDD、接收设计、查漏、拆分、排序、派单、复审、更新正式文档。 | 不直接冒充美术出图或程序实现；不越过用户拍板。 |": "| 策划设计窗口（中枢） | 发现问题、核对当前发布模块、接收设计、查漏、拆分、排序、派单、复审、更新正式模块与动态状态。 | 不直接冒充美术出图或程序实现；不越过用户拍板。 |",
        "1. 用户提供新增、修改或补充设计后，策划中枢按正式 GDD（游戏设计文档）、当前范围与阶段、系统依赖、技术与美术可实现性、验收完整性做项目复核。": "1. 用户提供新增、修改或补充设计后，策划中枢按当前发布中的适用 GD（游戏设计）模块、当前范围与阶段、系统依赖、技术与美术可实现性、验收完整性做项目复核。",
        "1. 用户确认后，策划中枢同步正式 GDD（游戏设计文档）、相关规范与当前状态，再派发美术或程序任务；不得让用户自行拼接长任务单。": "1. 用户确认后，策划中枢为受影响模块建立新 revision（修订号）、发布新 manifest（清单）并同步动态状态，再派发美术或程序任务；不得让用户自行拼接长任务单。",
        "1. 执行窗口按统一模板回传事实、证据、风险、阻塞与未验证项；策划中枢主动复审并在已确认边界内决定通过、返修、转交、暂停或更新正式文档。": "1. 执行窗口按统一模板回传事实、证据、风险、阻塞与未验证项；策划中枢主动复审并在已确认边界内决定通过、返修、转交、暂停或更新正式模块／动态状态。",
    },
    "GOV-DESIGN-REVIEW-001": {
        "- 用户提供设计后，策划先按正式 GDD（游戏设计文档）、范围／阶段、依赖、技术与美术可实现性及验收完整性复核，输出符合项、冲突、缺口／风险、修正方案和待用户确认；用户决定意图与采用。设计内容默认不做市场、竞品或社区研究。": "- 用户提供设计后，策划先按当前发布中的适用 GD（游戏设计）模块、动态范围／阶段、依赖、技术与美术可实现性及验收完整性复核，输出符合项、冲突、缺口／风险、修正方案和待用户确认；用户决定意图与采用。设计内容默认不做市场、竞品或社区研究。",
    },
    "GOV-CLOSEOUT-001": {
        "- 新增、修改或补充玩家可见玩法、角色职责、关卡规则、成长结构、经济结构、数值状态或正式资源边界时，策划中枢必须立即判断 GDD 影响并同步版本、状态和窗口基线。": "- 新增、修改或补充玩家可见玩法、角色职责、关卡规则、成长结构、经济结构、数值状态或正式资源边界时，策划中枢必须立即判断受影响模块，并同步模块 revision（修订号）、发布清单、动态状态和窗口基线。",
        "- 发现设计缺口、GDD 冲突或未验证假设时暂停，由用户最终判断；不得猜测后继续。": "- 发现设计缺口、正式模块冲突或未验证假设时暂停，由用户最终判断；不得猜测后继续。",
        "- 所需正式资源、参考资料或 GDD 依据缺失，且无法从当前正式文档验证。": "- 所需正式资源、参考资料或模块依据缺失，且无法从当前发布及其动态状态入口验证。",
        "• 判断 GDD、美术规范、背景设定、当前状态和执行补充是否需要更新。": "• 判断受影响的 GD／ENG／ART／GOV 模块、当前状态和资源包状态索引是否需要更新。",
        "• 同步版本号、任务编号、状态和正式基线。": "• 同步模块 revision（修订号）、release_id（发布编号）、任务编号、动态状态和正式基线。",
        "- 每个正式开发节点结束后，策划中枢必须先核对目标、数据／运行合同、四段任务状态、正负向与回归证据、硬编码和债务、正式文档影响、待设计事项、版本／任务编号与窗口同步。": "- 每个正式开发节点结束后，策划中枢必须先核对目标、数据／运行合同、四段任务状态、正负向与回归证据、硬编码和债务、正式模块影响、待设计事项、模块 revision／任务编号与窗口同步。",
        "- 发现设计缺口、GDD 冲突、未验证假设或停止门禁时，立即暂停并交用户判断。": "- 发现设计缺口、正式模块冲突、未验证假设或停止门禁时，立即暂停并交用户判断。",
        "- 复盘未完成或正式文档尚未同步时，下一节点只能作为候选，不得正式派发。": "- 复盘未完成或正式模块／动态状态尚未同步时，下一节点只能作为候选，不得正式派发。",
    },
}


DEPENDENCY_TARGETS = {
    ("ENG-ARCH-001", 50): "module:GD-SCOPE-001",
    ("ENG-ARCH-001", 58): "module:GD-SCOPE-001",
    ("ENG-RUN-VALIDATION-001", 45): "module:GD-SCOPE-001",
    ("GOV-SOURCE-ROUTING-001", 54): "module:GOV-SOURCE-ROUTING-001",
}


TASK_EVIDENCE_TARGETS = {
    ("ENG-ARCH-001", 96): "file:项目通用资料/项目记忆/执行回传记录.md#2026-08-14 策划中枢 - A6-04B 独立整体验收与节点复盘收口",
    ("ENG-ROADMAP-001", 33): "file:项目通用资料/项目记忆/执行回传记录.md#2026-08-14 策划中枢 - PHASE B B1 正式基线同步",
    ("ENG-ROADMAP-001", 49): "file:项目通用资料/项目记忆/执行回传记录.md#CH01-C2B-ECONOMY-REAL-VIEWPORT-VALIDATION-01｜阻塞待判断",
    ("ENG-ROADMAP-001", 67): "file:项目通用资料/项目记忆/执行回传记录.md#2026-08-14 策划中枢 - A6-04B 独立整体验收与节点复盘收口",
    ("ENG-ROADMAP-001", 71): "file:项目通用资料/项目记忆/执行回传记录.md#CH01-C2B-ECONOMY-REAL-VIEWPORT-VALIDATION-01｜阻塞待判断",
}


ASSET_TARGETS = {
    ("ART-DIRECTION-001", 58): "file:项目通用资料/项目记忆/资源包状态索引.md#CH01-R4-104-SIMPLIFIED-BORDER-PROOF-02",
    ("GD-MAP-001", 50): "file:项目通用资料/项目记忆/资源包状态索引.md#CH01-R4-104-SIMPLIFIED-BORDER-PROOF-02",
    ("ART-TOWER-001", 25): "file:项目通用资料/项目记忆/资源包状态索引.md#Ch01 当前正式基础塔",
}


def default_disposition(row: dict[str, str | int]) -> tuple[str, str, str]:
    key = (str(row["module_id"]), int(row["shadow_line"]))
    text = str(row["text"])
    if key in REPLACEMENTS:
        return REPLACEMENTS[key]
    if key in RETAIN_KEYS:
        return "retain_stable", "人工确认是稳定合同或结构定义，不是动态快照", text
    classification = str(row["classification"])
    if "资源快照" in classification:
        return "move_asset_index", "具体资源实例状态由资源包状态索引承担", ""
    if "验证计数" in classification or "成果状态快照" in classification:
        return "move_task_evidence", "完成度、计数与接受边界由当前状态和任务证据承担", ""
    if "阶段快照" in classification:
        return "move_current_status", "当前阶段与激活状态由当前状态承担", ""
    if "版本日期发布主题" in classification:
        return "move_manifest_history", "版本、日期和发布主题只属于不可变发布／兼容历史", ""
    raise RuntimeError(f"unclassified candidate: {row}")


def disposition_target(row: dict[str, str | int], action: str) -> str:
    module_id = str(row["module_id"])
    key = (module_id, int(row["shadow_line"]))
    if action in {"retain_stable", "split"}:
        domain = module_id.split("-", 1)[0].lower()
        return f"file:项目通用资料/正式文档/domains/{domain}/{module_id}/r0002.md#正式合同"
    if action == "move_current_status":
        return "file:项目通用资料/项目记忆/当前状态.md#当前阶段与有效边界"
    if action == "move_asset_index":
        return ASSET_TARGETS[key]
    if action == "move_task_evidence":
        return TASK_EVIDENCE_TARGETS[key]
    if action == "move_manifest_history":
        return f"manifest:{RELEASE_ID}"
    if action == "replace_with_dependency":
        return DEPENDENCY_TARGETS[key]
    raise RuntimeError(f"missing disposition target: {key}: {action}")


def clean_body(text: str, dispositions: dict[tuple[str, int], tuple[str, str, str]], module_id: str) -> str:
    lines = text.splitlines()
    output: list[str] = []
    in_header = True
    for number, line in enumerate(lines, start=1):
        if in_header:
            if line == "## 机械来源片段":
                in_header = False
            continue
        key = (module_id, number)
        if key in dispositions:
            replacement = dispositions[key][2]
            if replacement:
                output.append(replacement)
            continue
        if line.startswith("下列片段按原 DOCX"):
            continue
        if line.startswith("<!-- source-fragment") or line == "<!-- /source-fragment -->":
            continue
        if line.startswith("### ") and "｜" in line:
            output.append("## " + line.split("｜", 1)[1])
            continue
        output.append(line)
    cleaned = "\n".join(output)
    for old, new in EXTRA_TEXT_REPLACEMENTS.get(module_id, {}).items():
        cleaned = cleaned.replace(old, new)
    cleaned = re.sub(r"\n{3,}", "\n\n", cleaned).strip()
    return cleaned + "\n"


def build() -> None:
    catalog_path = DOC_ROOT / "catalog/module-catalog.json"
    shadow_plan = json.loads((ROOT / "tools/canonical_docs/shadow-plan.json").read_text(encoding="utf-8"))
    candidates = parse_candidates()
    dispositions: dict[tuple[str, int], tuple[str, str, str]] = {}
    report_rows: list[dict] = []
    for row in candidates:
        key = (str(row["module_id"]), int(row["shadow_line"]))
        decision = default_disposition(row)
        dispositions[key] = decision
        report_rows.append({
            **row,
            "action": decision[0],
            "reason": decision[1],
            "target": disposition_target(row, decision[0]),
        })

    canonical_modules: list[dict] = []
    for shadow in shadow_plan["modules"]:
        module = dict(shadow)
        module_id = module["module_id"]
        if module_id == "ENG-ROADMAP-001":
            module["owner"] = "策划设计窗口"
        module["revision"] = 2
        module["status"] = "published"
        module["change_type"] = "editorial"
        relative = f"domains/{module['domain'].lower()}/{module_id}/r0002.md"
        module["path"] = relative
        shadow_path = DOC_ROOT / f"domains/{module['domain'].lower()}/{module_id}.md"
        body = clean_body(shadow_path.read_text(encoding="utf-8"), dispositions, module_id)
        header = (
            f"# {module_id}（{module['title']}）\n\n"
            f"> PUBLISHED（已发布）：本文件是不可变正式修订；默认权威由 `releases/CURRENT`（当前发布指针）解析。\n\n"
            f"- module_id（模块编号）：`{module_id}`\n"
            f"- 中文名称：{module['title']}\n"
            f"- domain（逻辑域）：`{module['domain']}`\n"
            f"- revision（修订号）：`2`\n"
            f"- owner（维护责任）：{module['owner']}\n"
            f"- 适用范围：{module['scope']}\n"
            f"- 永久排除：{module['exclusions']}\n"
            f"- dependencies（硬依赖）：{links(module['dependencies'])}\n"
            f"- related（关联）：{links(module['related'])}\n"
            f"- status（状态）：`published`（已发布）\n"
            f"- change_type（变更类型）：`editorial`（编辑迁移）\n"
            f"- successors（后继模块）：无\n\n"
            "## 正式合同\n\n"
        )
        body += HIGH_RISK_APPEND.get(module_id, "")
        data = (header + body).encode("utf-8")
        path = DOC_ROOT / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        module["sha256"] = sha256(data)
        module["git_blob"] = git_blob(data)
        canonical_modules.append(module)

    catalog = {
        "schema_version": 2,
        "authority_pointer": "项目通用资料/正式文档/releases/CURRENT",
        "modules": canonical_modules,
        "shadow_history": {
            "release_id": "CH01-R26-SHADOW-01",
            "catalog_commit": CUTOVER_PARENT,
            "note": "Phase 1 影子模块保留原路径与原字节，不参与默认解析。",
        },
    }
    catalog_path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    disposal_json = DOC_ROOT / "migration/phase2-dynamic-dispositions.json"
    disposal_json.write_text(json.dumps({"candidate_count": 78, "dispositions": report_rows}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    counts: dict[str, int] = {}
    for row in report_rows:
        counts[row["action"]] = counts.get(row["action"], 0) + 1
    disposal_md = DOC_ROOT / "migration/phase2-dynamic-dispositions.md"
    lines = [
        "# Phase 2 动态污染逐项处置表", "",
        "> 本表逐项关闭 Phase 1 报告中的 78 条候选；原报告保持不变。", "",
        f"- 候选总数：{len(report_rows)}", f"- 分类计数：`{json.dumps(counts, ensure_ascii=False, sort_keys=True)}`", "",
        "| # | 模块 | 影子行 | 动作 | 目标位置 | 理由 |", "| ---: | --- | ---: | --- | --- | --- |",
    ]
    for index, row in enumerate(report_rows, 1):
        lines.append(f"| {index} | `{row['module_id']}` | {row['shadow_line']} | `{row['action']}` | `{row['target']}` | {row['reason']} |")
    disposal_md.write_text("\n".join(lines) + "\n", encoding="utf-8")

    source_map = DOC_ROOT / "migration/source-to-module-map.json"
    roadmap = DOC_ROOT / "migration/implementation-roadmap.md"
    closeout = DOC_ROOT / "migration/phase2-closeout.md"
    schema = DOC_ROOT / "schema/module-schema.md"
    build_plan = ROOT / "tools/canonical_docs/canonical-plan.json"
    build_plan.write_text(json.dumps({
        "schema_version": 2,
        "release_id": RELEASE_ID,
        "cutover_parent_commit": CUTOVER_PARENT,
        "module_count": 31,
        "revision": 2,
        "disposition_count": 78,
        "authority_activation": "atomic_commit_only",
    }, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    status_path = "项目通用资料/项目记忆/当前状态.md"
    status_at_parent = subprocess.run(
        ["git", "show", f"{CUTOVER_PARENT}:{status_path}"],
        cwd=ROOT,
        check=True,
        stdout=subprocess.PIPE,
    ).stdout
    assets_root = DOC_ROOT / f"releases/{RELEASE_ID}-assets"
    assets_root.mkdir(parents=True, exist_ok=True)
    frozen_inputs = {
        "catalog": (catalog_path, assets_root / "module-catalog.json"),
        "legacy_mapping": (source_map, assets_root / "source-to-module-map.json"),
        "dynamic_dispositions": (disposal_json, assets_root / "dynamic-dispositions.json"),
        "implementation_roadmap": (roadmap, assets_root / "implementation-roadmap.md"),
        "phase2_closeout": (closeout, assets_root / "phase2-closeout.md"),
        "module_schema": (schema, assets_root / "module-schema.md"),
        "build_plan": (build_plan, assets_root / "canonical-plan.json"),
    }
    for source, target in frozen_inputs.values():
        shutil.copyfile(source, target)

    manifest = {
        "schema_version": 2,
        "release_id": RELEASE_ID,
        "status": "published",
        "authority": "canonical_markdown_modules",
        "cutover_parent_commit": CUTOVER_PARENT,
        "atomic_cutover_commit": "verified_by_git_parent_and_execution_return_not_self_referenced",
        "modules": [
            {key: module[key] for key in ("module_id", "title", "domain", "revision", "path", "sha256", "git_blob", "dependencies", "related")}
            for module in canonical_modules
        ],
        "fixed_inputs": {
            name: {"path": str(target.relative_to(ROOT)), "sha256": sha256(target.read_bytes())}
            for name, (_, target) in frozen_inputs.items()
        },
        "historical_status_snapshot": {
            "historical_snapshot_only": True,
            "path": status_path,
            "sha256_at_cutover_parent": sha256(status_at_parent),
            "note": "仅记录构建时父基线；实时状态必须读取稳定路径。",
        },
    }
    manifest_path = DOC_ROOT / f"releases/{RELEASE_ID}.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    release_index = {
        "schema_version": 1,
        "releases": [{
            "release_id": RELEASE_ID,
            "path": str(manifest_path.relative_to(ROOT)),
            "sha256": sha256(manifest_path.read_bytes()),
        }],
    }
    (DOC_ROOT / "releases/release-index.json").write_text(
        json.dumps(release_index, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    (DOC_ROOT / "releases/CURRENT").write_bytes((RELEASE_ID + "\n").encode("utf-8"))


if __name__ == "__main__":
    build()

