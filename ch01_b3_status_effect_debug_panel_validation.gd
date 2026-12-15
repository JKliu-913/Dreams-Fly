extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-b3-status-effect-panel-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")

var _output_dir: String = ""
var _results: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_dir()
	DirAccess.make_dir_recursive_absolute(_output_dir)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	add_child(demo)
	await get_tree().process_frame
	await get_tree().process_frame
	var overlay: Ch01SubsystemDebugOverlay = demo.get_node_or_null("Ch01SubsystemDebugOverlay") as Ch01SubsystemDebugOverlay
	demo.call("_set_debug_visible", true)
	await get_tree().process_frame
	var panel: Control = overlay.get_node_or_null("StatusEffectDebugPanel") as Control if overlay != null else null
	var buttons: Array[Node] = panel.find_children("StatusEffect_*", "Button", true, false) if panel != null else []
	_assert("D Debug displays collapsible B3 panel with five effects", overlay != null and overlay.visible and panel != null and panel.visible and buttons.size() == 5, "The live Demo creates the panel under its existing D-key Debug overlay.", "overlay=%s panel=%s buttons=%d" % [overlay != null, panel != null, buttons.size()], "This does not assess player-facing HUD because the panel is Debug-only.")
	var global_ids: Array[StringName] = [&"ch01_b3_debug_tower_attack_damage_plus_one", &"ch01_b3_debug_tower_attack_interval_plus_30", &"ch01_b3_debug_enemy_move_speed_minus_25", &"ch01_b3_debug_hero_attack_interval_plus_25"]
	var globals_applied: bool = true
	for effect_id: StringName in global_ids:
		globals_applied = demo.trigger_debug_status_effect(effect_id) and globals_applied
	var rows: Array[Dictionary] = demo.get_debug_status_effect_panel_rows()
	var waiting_rows: int = 0
	for row: Dictionary in rows:
		if String(row.get("state", "")) == "等待目标":
			waiting_rows += 1
	_assert("Global effects wait for future matching targets", globals_applied and waiting_rows == 4, "Rows are derived from the run registry while no tower, hero, or enemy exists.", "applied=%s waiting_rows=%d" % [globals_applied, waiting_rows], "This does not prove a future target visually inherits the effect.")
	var local_rejected: bool = not demo.trigger_debug_status_effect(&"ch01_b3_debug_enemy_self_move_speed_plus_25")
	_assert("Single-enemy acceleration fails closed without a live enemy", local_rejected, "The Demo owner selects from active registered enemy records before applying the unit-local profile.", "rejected=%s" % local_rejected, "This does not prove frontmost ordering with live enemies.")
	demo.clear_debug_status_effects_from_debug_panel()
	var first: Node2D = demo.call("_spawn_enemy", 0.0, SLIME_PROFILE, &"panel_first") as Node2D
	var second: Node2D = demo.call("_spawn_enemy", 0.5, SLIME_PROFILE, &"panel_second") as Node2D
	await get_tree().process_frame
	var registry: GlobalStatusRegistry = demo.get("_run_global_status_registry") as GlobalStatusRegistry
	var local_applied: bool = demo.trigger_debug_status_effect(&"ch01_b3_debug_enemy_self_move_speed_plus_25")
	var first_id: StringName = demo.get_enemy_global_status_target_id(first)
	var second_id: StringName = demo.get_enemy_global_status_target_id(second)
	var first_speed: float = registry.resolve_target_value(first_id, SharedStatDefinition.STAT_MOVE_SPEED) if registry != null else NAN
	var second_speed: float = registry.resolve_target_value(second_id, SharedStatDefinition.STAT_MOVE_SPEED) if registry != null else NAN
	_assert("Frontmost enemy selection uses path progress deterministically", local_applied and is_equal_approx(first_speed, 140.0) and is_equal_approx(second_speed, 175.0), "Two real registered enemies use their resolved movement getter values outside the panel.", "first=%.3f second=%.3f ids=%s/%s" % [first_speed, second_speed, first_id, second_id], "This does not prove a same-progress spawn-order tie in this minimal fixture.")
	demo.trigger_debug_status_effect(&"ch01_b3_debug_enemy_move_speed_minus_25")
	demo.call("_set_game_paused", true)
	await get_tree().process_frame
	var before_pause: float = _remaining(demo.get_debug_status_effect_panel_rows(), &"ch01_b3_debug_enemy_move_speed_minus_25")
	await get_tree().process_frame
	var after_pause: float = _remaining(demo.get_debug_status_effect_panel_rows(), &"ch01_b3_debug_enemy_move_speed_minus_25")
	demo.call("_set_game_paused", false)
	_assert("Pause freezes Debug panel remaining time", is_equal_approx(before_pause, after_pause), "The panel reads the same registry clock that Demo pauses.", "remaining=%.3f->%.3f" % [before_pause, after_pause], "This does not prove a complete player pause UX.")
	_capture("debug_panel_active.png")
	demo.call("_set_debug_visible", false)
	await get_tree().process_frame
	_assert("D close hides panel without clearing effects", overlay != null and not overlay.visible and registry != null and registry.get_registered_effect_count() > 0, "Visibility and registry lifetime are inspected separately.", "overlay_visible=%s effects=%d" % [overlay.visible if overlay != null else false, registry.get_registered_effect_count() if registry != null else -1], "This does not prove terminal lifecycle cleanup.")
	demo.call("_set_debug_visible", true)
	demo.clear_debug_status_effects_from_debug_panel()
	_assert("Debug clear removes all current test effects", registry != null and registry.get_registered_effect_count() == 0, "The Demo Debug clear entry is observed through the registry count.", "effects=%d" % [registry.get_registered_effect_count() if registry != null else -1], "This does not substitute for Victory, Defeat, Restart, or scene-unload cleanup.")
	_capture("debug_panel_cleared.png")
	_write_reports()
	print("CH01_B3_STATUS_EFFECT_DEBUG_PANEL tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _results.size() - _pass_count()])
	get_tree().quit(0 if _pass_count() == _results.size() else 1)


func _remaining(rows: Array[Dictionary], effect_id: StringName) -> float:
	for row: Dictionary in rows:
		if row.get("effect_id", &"") == effect_id:
			return float(row.get("remaining_seconds", 0.0))
	return -1.0


func _assert(name: String, passed: bool, basis: String, evidence: String, not_covered: String) -> void:
	_results.append({"name": name, "passed": passed, "independent_basis": basis, "evidence": evidence, "does_not_prove": not_covered})
	print("[%s] %s :: %s" % ["PASS" if passed else "FAIL", name, evidence])


func _capture(file_name: String) -> void:
	var image: Image = get_viewport().get_texture().get_image()
	if image != null:
		image.save_png(_output_dir.path_join(file_name))


func _write_reports() -> void:
	var payload: Dictionary = {"task_id": "CH01-B3-STATUS-EFFECT-DEBUG-PANEL-01", "tests": _results, "pass_count": _pass_count(), "failure_count": _results.size() - _pass_count()}
	var file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload, "\t"))
	var review: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	if review != null:
		review.store_string("# B3 Debug Panel implementation review\n\nTests: %d/%d PASS.\n" % [_pass_count(), _results.size()])


func _read_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX)
	return "user://ch01_b3_status_effect_debug_panel_validation"


func _pass_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("passed", false)):
			count += 1
	return count

