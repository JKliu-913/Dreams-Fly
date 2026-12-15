extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-run-profile-data-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const RUN_PROFILE: Ch01RunProfile = preload("res://ch01_run_profile.tres")
const BUILD_POINT: Vector2 = Vector2(602.0, 480.0)
const HERO_POINT: Vector2 = Vector2(850.0, 610.0)

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _log_lines: PackedStringArray = PackedStringArray()


class InjectedRunProfileDemo extends Ch01DemoScene:
	var run_profile_override: Ch01RunProfile

	func _get_run_profile() -> Ch01RunProfile:
		return run_profile_override


class MissingRunProfileDemo extends Ch01DemoScene:
	func _get_run_profile() -> Ch01RunProfile:
		return null


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var directory_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable output directory is writable / 稳定输出目录可写", directory_ready, "Command-line output path is available for this validation.", "output=%s" % _output_dir, "Directory access does not prove runtime data ownership.")
	if directory_ready:
		await _validate_default_profile_runtime()
		await _validate_duplicate_profile_runtime()
		await _validate_invalid_profile_fail_closed()
		await _validate_missing_profile_fail_closed()
	var reports_written: bool = _write_reports()
	var passed: bool = directory_ready and reports_written and _failure_count() == 0
	print("CH01_RUN_PROFILE_DATA tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_default_profile_runtime() -> void:
	var context: Dictionary = await _create_demo_context()
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		return
	var energy_label: Label = demo.get("_energy_label") as Label
	var hp_label: Label = demo.get("_base_hp_label") as Label
	_assert_result("Default Ch01RunProfile owns locked 100 energy while CoreProfile owns 10 Base HP / 默认运行配置拥有锁定100能源且主城配置拥有10生命", RUN_PROFILE.is_valid() and RUN_PROFILE.numeric_status == "test_value" and RUN_PROFILE.initial_energy == 100 and RUN_PROFILE.core_profile != null and RUN_PROFILE.core_profile.get_effective_max_health() == 10 and int(demo.get("_energy")) == RUN_PROFILE.initial_energy and int(demo.get("_base_hp")) == RUN_PROFILE.core_profile.get_effective_max_health() and int(demo.get("_base_max_hp")) == RUN_PROFILE.core_profile.get_effective_max_health() and energy_label != null and energy_label.text.contains("100") and hp_label != null and hp_label.text.contains("10/10"), "The loaded Resource and live Demo HUD/state are sampled separately.", "energy=%d hp=%d/%d energy_label=%s hp_label=%s" % [int(demo.get("_energy")), int(demo.get("_base_hp")), int(demo.get("_base_max_hp")), energy_label.text if energy_label != null else "missing", hp_label.text if hp_label != null else "missing"], "This does not prove balance or future chapter configuration.")
	await _destroy_context(context)


func _validate_duplicate_profile_runtime() -> void:
	var clone: Ch01RunProfile = RUN_PROFILE.duplicate(true) as Ch01RunProfile
	clone.initial_energy = 137
	clone.core_profile.shared_stat_block.get_definition(SharedStatDefinition.STAT_MAX_HEALTH).base_value = 13.0
	var context: Dictionary = await _create_demo_context(InjectedRunProfileDemo, clone)
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		return
	var energy_label: Label = demo.get("_energy_label") as Label
	var hp_label: Label = demo.get("_base_hp_label") as Label
	var initial_clone_values: bool = int(demo.get("_energy")) == 137 and int(demo.get("_base_hp")) == 13 and int(demo.get("_base_max_hp")) == 13 and energy_label != null and energy_label.text.contains("137") and hp_label != null and hp_label.text.contains("13/13")
	clone.initial_energy = 7
	clone.core_profile.shared_stat_block.get_definition(SharedStatDefinition.STAT_MAX_HEALTH).base_value = 2.0
	demo.call("_refresh_gameplay_hud")
	var runtime_snapshot_stable: bool = int(demo.get("_energy")) == 137 and int(demo.get("_base_hp")) == 13 and int(demo.get("_base_max_hp")) == 13 and energy_label != null and energy_label.text.contains("137") and hp_label != null and hp_label.text.contains("13/13")
	demo.call("_set_build_mode", true)
	var tower_placed: bool = bool(demo.call("_confirm_antibody_node_placement", BUILD_POINT))
	var energy_after_tower: int = int(demo.get("_energy"))
	var hero_controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	var hero_deploy_started: bool = hero_controller.begin_deploy() if hero_controller != null else false
	var hero_preview = hero_controller.preview_deploy(HERO_POINT) if hero_controller != null else null
	var hero_deployed: bool = hero_controller.confirm_deploy(hero_preview) if hero_controller != null and hero_preview != null and hero_deploy_started else false
	var energy_after_hero: int = int(demo.get("_energy"))
	demo.call("_apply_base_damage", 6)
	var hp_after_damage: int = int(demo.get("_base_hp"))
	demo.call("_maybe_apply_base_hp_probe")
	_assert_result("Duplicate Ch01RunProfile drives real Demo state, HUD, tower cost, free Hero deploy, and Base HP / 副本运行配置驱动真实Demo状态、HUD、塔费用、免费英雄部署与主城生命", initial_clone_values and runtime_snapshot_stable and tower_placed and energy_after_tower == 97 and hero_deployed and energy_after_hero == 97 and hp_after_damage == 10 and hp_label != null and hp_label.text.contains("10/13"), "A duplicate Resource is injected before _ready; runtime state, controls, and HUD are observed after real Demo calls. Mutating that duplicate afterwards proves the initialized runtime snapshot is not overwritten.", "initial=137/13 stable=%s tower=%s energy=%d hero_started=%s hero=%s energy=%d hp=%d hud=%s" % [str(runtime_snapshot_stable), str(tower_placed), energy_after_tower, str(hero_deploy_started), str(hero_deployed), energy_after_hero, hp_after_damage, hp_label.text if hp_label != null else "missing"], "This does not alter tower costs, Hero costs, or Base damage data ownership.")
	await _destroy_context(context)


func _validate_invalid_profile_fail_closed() -> void:
	var invalid: Ch01RunProfile = RUN_PROFILE.duplicate(true) as Ch01RunProfile
	invalid.core_profile.shared_stat_block.get_definition(SharedStatDefinition.STAT_MAX_HEALTH).base_value = 0.0
	var context: Dictionary = await _create_demo_context(InjectedRunProfileDemo, invalid)
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var stopped: bool = demo != null and not bool(demo.get("_runtime_initialized")) and demo.get("_tower_manager") == null and demo.get("_hero_card_controller") == null and not demo.has_node("LogicRoot")
	_assert_result("Invalid Ch01RunProfile fails closed before battle runtime setup / 非法运行配置在战斗运行初始化前失败关闭", not invalid.is_valid() and stopped, "A real Demo instance receives an invalid duplicate before entering the SceneTree; battle setup nodes are checked externally.", "initialized=%s logic_root=%s" % [str(bool(demo.get("_runtime_initialized")) if demo != null else false), str(demo.has_node("LogicRoot") if demo != null else false)], "This does not test a missing project file on disk.")
	await _destroy_context(context)


func _validate_missing_profile_fail_closed() -> void:
	var context: Dictionary = await _create_demo_context(MissingRunProfileDemo)
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var stopped: bool = demo != null and not bool(demo.get("_runtime_initialized")) and demo.get("_tower_manager") == null and demo.get("_hero_card_controller") == null and not demo.has_node("LogicRoot")
	_assert_result("Missing Ch01RunProfile fails closed before battle runtime setup / 缺失运行配置在战斗运行初始化前失败关闭", stopped, "A Demo subclass returns no run Profile before _ready; battle setup nodes are checked externally.", "initialized=%s logic_root=%s" % [str(bool(demo.get("_runtime_initialized")) if demo != null else false), str(demo.has_node("LogicRoot") if demo != null else false)], "This does not replace file-load error handling outside the Demo scene.")
	await _destroy_context(context)


func _create_demo_context(script_override: Script = null, run_profile_override: Ch01RunProfile = null) -> Dictionary:
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if demo == null:
		_assert_result("Validation can instantiate its requested Demo / 验证可实例化所需Demo", false, "The requested Demo instance is created before entering the SceneTree.", "demo=null", "No runtime result is available.")
		return {}
	if script_override != null:
		demo.set_script(script_override)
		if run_profile_override != null:
			demo.set("run_profile_override", run_profile_override)
	add_child(demo)
	await get_tree().process_frame
	await get_tree().process_frame
	return {"demo": demo}


func _destroy_context(context: Dictionary) -> void:
	var demo: Node = context.get("demo") as Node
	if demo != null and is_instance_valid(demo):
		demo.queue_free()
	await get_tree().process_frame


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			return raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()
	return ""


func _assert_result(target: String, passed: bool, basis: String, evidence: String, does_not_prove: String) -> void:
	_results.append({"target": target, "passed": passed, "independent_basis": basis, "evidence": evidence, "does_not_prove": does_not_prove})
	_log_lines.append("[%s] %s :: %s" % ["PASS" if passed else "FAIL", target, evidence])
	print("%s: %s :: %s" % ["PASS" if passed else "FAIL", target, evidence])


func _pass_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		count += 1 if bool(result.get("passed", false)) else 0
	return count


func _failure_count() -> int:
	return _results.size() - _pass_count()


func _write_reports() -> bool:
	if _output_dir.is_empty():
		return false
	var summary: Dictionary = {"tests": _results.size(), "pass": _pass_count(), "fail": _failure_count(), "results": _results}
	var json_file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	var log_file: FileAccess = FileAccess.open(_output_dir.path_join("command_log.txt"), FileAccess.WRITE)
	var review_file: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	if json_file == null or log_file == null or review_file == null:
		return false
	json_file.store_string(JSON.stringify(summary, "\t"))
	json_file.close()
	log_file.store_string("\n".join(_log_lines) + "\n")
	log_file.close()
	var review: String = "# CH01 Run Profile Data Validation\n\n"
	review += "- Runtime: real Godot scene-tree execution.\n"
	review += "- Scope: Ch01 opening energy and Base HP only.\n"
	review += "- Result: %d/%d PASS.\n\n" % [_pass_count(), _results.size()]
	for result: Dictionary in _results:
		review += "## %s\n\n" % String(result.get("target", ""))
		review += "- Independent basis: %s\n" % String(result.get("independent_basis", ""))
		review += "- Evidence: %s\n" % String(result.get("evidence", ""))
		review += "- Does not prove: %s\n\n" % String(result.get("does_not_prove", ""))
	review_file.store_string(review)
	review_file.close()
	return FileAccess.file_exists(_output_dir.path_join("results.json")) and FileAccess.file_exists(_output_dir.path_join("review.md")) and FileAccess.file_exists(_output_dir.path_join("command_log.txt"))

