#!/usr/bin/env python3
"""Build immutable R43 result-page Return/Exit contract release."""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

from validate_canonical_release import blob, digest
from validate_design_source_coverage import canonical_json


RELEASE = "CH01-R43-RETURN-EXIT-RESULT-PAGE-RETURN-01"
PARENT = "CH01-R42-RETURN-EXIT-FIRST-VERSION-01"
CUTOVER_PARENT = "b922bea20cbffbd848649a201f7aa65575455b0e"


def write_json(path: Path, value: object) -> None:
	path.parent.mkdir(parents=True, exist_ok=True)
	path.write_bytes(canonical_json(value))


def replace_once(text: str, old: str, new: str, label: str) -> str:
	if old not in text:
		raise RuntimeError(f"required {label} fragment missing")
	return text.replace(old, new, 1)


def build_module(doc_root: Path, module_id: str) -> dict:
	if module_id == "GD-LOBBY-001":
		source_rel = "domains/gd/GD-LOBBY-001/r0005.md"
		target_rel = "domains/gd/GD-LOBBY-001/r0006.md"
		text = (doc_root / source_rel).read_text(encoding="utf-8")
		text = replace_once(text, "本修订继承已实现的关卡、塔与英雄入口，并以用户批准的第一版规则加入大厅退出程序与战斗返回大厅的目标边界。", "本修订继承 Return/Exit（返回／退出）第一版，并以用户确认规则加入 Victory（胜利）／Defeat（失败）结算后的直返大厅边界。", "lobby published")
		text = replace_once(text, "- revision（修订号）：`5`", "- revision（修订号）：`6`", "lobby revision")
		text = replace_once(text, "战斗返回大厅与大厅退出程序边界", "战斗暂停／结算返回大厅与大厅退出程序边界", "lobby scope")
		anchor = "- 同一进程内从战斗返回大厅时，合法 `PlayerProfile`（玩家档案）、英雄编组、塔成长测试数据和星星投影继续保留；该事实不等于 Save（存档）或跨进程恢复。"
		addition = anchor + "\n- Victory（胜利）与 Defeat（失败）结算页各提供【返回大厅】；它们是已结算后的直接动作，不显示第二次确认，仍复用单局清理后切换大厅的唯一入口。"
		text = replace_once(text, anchor, addition, "lobby result return")
		return {"module_id": module_id, "title": "大厅基础框架设计", "domain": "GD", "revision": 6, "path": target_rel, "sha256": "", "git_blob": "", "dependencies": ["GD-SCOPE-001"], "related": ["GD-FUTURE-001", "GD-TOWER-META-001", "GD-HERO-001", "ENG-ROADMAP-001", "ENG-ARCH-001"]}, text
	if module_id == "GD-RUN-FLOW-001":
		source_rel = "domains/gd/GD-RUN-FLOW-001/r0003.md"
		target_rel = "domains/gd/GD-RUN-FLOW-001/r0004.md"
		text = (doc_root / source_rel).read_text(encoding="utf-8")
		text = replace_once(text, "并加入用户批准的第一版战斗返回大厅、确认与单局清理边界。", "并以用户确认规则补充 Victory（胜利）／Defeat（失败）结算后的直返大厅、确认与单局清理边界。", "run-flow published")
		text = replace_once(text, "- revision（修订号）：`3`", "- revision（修订号）：`4`", "run-flow revision")
		text = replace_once(text, "暂停、重开、返回大厅与单局生命周期", "暂停、重开、结算直返大厅与单局生命周期", "run-flow scope")
		old = "- Pause/Resume（暂停/继续）沿用已确认冻结合同。Restart（重新开始）必须二次确认；结算页重来必须完整清理并重新开启本关。"
		new = old + "\n\n- Victory（胜利）与 Defeat（失败）结算页各提供【返回大厅】。该已结算动作不再二次确认，直接复用唯一的终止态清理→大厅路由；暂停菜单【返回大厅】的二次确认、取消零副作用与战斗内无 Exit（退出程序）保持不变。"
		text = replace_once(text, old, new, "run-flow result return")
		old = "- Return（返回大厅）不等于胜利、失败或结算，不发放奖励、不进入下一关、不自动保存。第一版仍不加入战斗加速或战斗中直接退出程序。"
		new = "- 暂停 Return（返回大厅）与结算页【返回大厅】都不发放奖励、不进入下一关、不自动保存。结算页直返仅改变确认语义，不改变单局清理、进程内档案保留或战斗中无直接 Exit（退出程序）边界。第一版仍不加入战斗加速。"
		text = replace_once(text, old, new, "run-flow exclusions")
		return {"module_id": module_id, "title": "加载与单局流程设计", "domain": "GD", "revision": 4, "path": target_rel, "sha256": "", "git_blob": "", "dependencies": ["GD-SCOPE-001", "GD-MAP-001"], "related": ["GD-RESULTS-001", "ENG-RUN-VALIDATION-001"]}, text
	if module_id == "ENG-RUN-VALIDATION-001":
		source_rel = "domains/eng/ENG-RUN-VALIDATION-001/r0004.md"
		target_rel = "domains/eng/ENG-RUN-VALIDATION-001/r0005.md"
		text = (doc_root / source_rel).read_text(encoding="utf-8")
		text = replace_once(text, "- revision（修订号）：`4`", "- revision（修订号）：`5`", "validation revision")
		text = replace_once(text, "完整单局实现顺序、证据门禁、复杂运行／GUI 验证可信性与负向验证", "完整单局实现顺序、Return/Exit（返回／退出）结果页验收、证据门禁、复杂运行／GUI 验证可信性与负向验证", "validation scope")
		text = replace_once(text, "暂停、继续、重新开始、Loading（加载）、结算、塔升级、出售和退款均须有独立判定依据与负向测试；当前不得把 Return（返回）或 Exit（退出）写成玩家可用入口。", "暂停、继续、重新开始、Loading（加载）、结算、塔升级、出售和退款均须有独立判定依据与负向测试；暂停 Return（返回大厅）保留二次确认，Victory（胜利）／Defeat（失败）结算页 Return（返回大厅）为无二次确认的直接动作，战斗内仍不得提供 Exit（退出程序）。", "validation acceptance")
		text = replace_once(text, "Victory（胜利）显示 1–3 星与重来；Defeat（失败）显示固定鼓励文案与“重来一次”；Return（返回）入口须另行激活。", "Victory（胜利）显示 1–3 星、重来与【返回大厅】；Defeat（失败）显示固定鼓励文案、“重来一次”与【返回大厅】。结算页返回不发奖励、不进下一关、不自动保存，并复用终止态清理后切换大厅。", "validation result")
		text = replace_once(text, "暂停需验证战斗与英雄冷却均冻结；重新开始需二次确认并完整清理；当前暂停菜单不提供 Exit（退出），结算不提供 Return（返回）。", "暂停需验证战斗与英雄冷却均冻结；重新开始与暂停返回大厅需二次确认并完整清理；Victory（胜利）／Defeat（失败）结算页返回大厅无需二次确认但必须复用同一清理入口；当前暂停菜单不提供 Exit（退出）。", "validation result acceptance")
		return {"module_id": module_id, "title": "单局实现与验证合同", "domain": "ENG", "revision": 5, "path": target_rel, "sha256": "", "git_blob": "", "dependencies": ["GD-RUN-FLOW-001", "GD-RESULTS-001", "ENG-ARCH-001"], "related": ["GD-FEEDBACK-001"]}, text
	raise RuntimeError(f"unsupported module: {module_id}")


def main() -> None:
	repo = Path(__file__).resolve().parents[2]
	doc_root = repo / "项目通用资料/正式文档"
	releases = doc_root / "releases"
	parent = json.loads((releases / f"{PARENT}.json").read_text(encoding="utf-8"))
	replacements: dict[str, dict] = {}
	for module_id in ("GD-LOBBY-001", "GD-RUN-FLOW-001", "ENG-RUN-VALIDATION-001"):
		module, text = build_module(doc_root, module_id)
		target = doc_root / module["path"]
		target.parent.mkdir(parents=True, exist_ok=True)
		target.write_text(text, encoding="utf-8")
		module["sha256"] = digest(target)
		module["git_blob"] = blob(target)
		replacements[module_id] = module
	modules = [replacements.get(item["module_id"], dict(item)) for item in parent["modules"]]

	assets = releases / f"{RELEASE}-assets"
	if assets.exists():
		shutil.rmtree(assets)
	shutil.copytree(releases / f"{PARENT}-assets", assets)
	catalog_path = assets / "module-catalog.json"
	catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
	catalog["authority_pointer"] = f"releases/{RELEASE}.json"
	for index, item in enumerate(catalog["modules"]):
		if item["module_id"] in replacements:
			catalog["modules"][index] = {**item, **replacements[item["module_id"]]}
	write_json(catalog_path, catalog)
	write_json(doc_root / "catalog/module-catalog.json", catalog)

	boundary = {
		"battle_return_location": "pause_menu",
		"battle_return_requires_confirmation": True,
		"battle_return_warning": "current_run_not_preserved",
		"result_return_locations": ["victory", "defeat"],
		"result_return_requires_confirmation": False,
		"result_return_reuses_run_cleanup": True,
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
	plan.update({"release_id": RELEASE, "parent_release_id": PARENT, "cutover_parent_commit": CUTOVER_PARENT, "module_count": 33, "changed_modules": sorted(replacements), "unchanged_module_count": 30, "return_exit_first_version_boundary": boundary})
	write_json(plan_path, plan)
	evidence = {"schema_version": 2, "task_id": "CH01-RETURN-EXIT-FIRST-VERSION-CANDIDATE-REBUILD-01", "evidence_kind": "user_confirmed_return_exit_result_page_return", "user_confirmation": "victory_and_defeat_direct_return_to_lobby", **boundary}
	write_json(assets / "return-exit-first-version-evidence.json", evidence)

	fixed_names = {key: Path(value["path"]).name for key, value in parent["fixed_inputs"].items()}
	fixed_inputs = {key: {"path": f"项目通用资料/正式文档/releases/{RELEASE}-assets/{name}", "sha256": digest(assets / name)} for key, name in fixed_names.items()}
	status_bytes = subprocess.run(["git", "show", f"{CUTOVER_PARENT}:项目通用资料/项目记忆/当前状态.md"], cwd=repo, check=True, stdout=subprocess.PIPE).stdout
	manifest = {"schema_version": 3, "release_id": RELEASE, "status": "published", "authority": "canonical_markdown_modules", "cutover_parent_commit": CUTOVER_PARENT, "atomic_cutover_commit": "verified_by_git_parent_and_execution_return_not_self_referenced", "parent_release_id": PARENT, "modules": modules, "fixed_inputs": fixed_inputs, "historical_status_snapshot": {"historical_snapshot_only": True, "path": "项目通用资料/项目记忆/当前状态.md", "sha256_at_cutover_parent": hashlib.sha256(status_bytes).hexdigest(), "note": "仅记录构建时父基线；实时状态必须读取稳定路径。"}}
	manifest_path = releases / f"{RELEASE}.json"
	write_json(manifest_path, manifest)
	manifest_paths = sorted(path for path in releases.glob("CH01-R*.json") if json.loads(path.read_text(encoding="utf-8")).get("status") == "published")
	write_json(releases / "release-index.json", {"schema_version": 1, "releases": [{"release_id": json.loads(path.read_text(encoding="utf-8"))["release_id"], "path": f"项目通用资料/正式文档/releases/{path.name}", "sha256": digest(path)} for path in manifest_paths]})
	(releases / "CURRENT").write_text(RELEASE + "\n", encoding="ascii")


if __name__ == "__main__":
	main()

