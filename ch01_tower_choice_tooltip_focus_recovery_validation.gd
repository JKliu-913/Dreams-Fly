extends Node

const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const RUN_PROFILE: Ch01RunProfile = preload("res://ch01_run_profile.tres")
const OUTPUT_PREFIX: String = "--ch01-tower-choice-tooltip-focus-recovery-output="

var _checks: Array[Dictionary] = []
var _output_dir: String = ""


class HighEnergyDemo extends Ch01DemoScene:
	var injected_profile: Ch01RunProfile

	func _get_run_profile() -> Ch01RunProfile:
		return injected_profile


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_output_dir = _read_output_dir()
	_record("stable recovery output directory is available", not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK, "The recovery uses a new stable evidence directory and leaves the 13/15 output untouched.")
	var service: Node = get_node_or_null("/root/PlayerProfileService")
	if service == null:
		_record("shared profile service is available", false, "The live PlayerProfileService is required to create a real run snapshot.")
		_finish()
		return
	service.call("reset_workflow_test_profile")
	for _target_level: int in range(3, 7):
		service.call("request_meta_upgrade", &"antibody_emission_node", _revision(service))
	var context: Dictionary = await _create_context()
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if demo == null or viewport == null:
		_record("real focus-recovery context initializes", false, "The recovery fails closed when the Demo does not finish the public loading contract.")
		_finish()
		return
	var tower: Node2D = _place_tower(demo)
	demo.call("_select_tower_at", tower.global_position if tower != null else Vector2.ZERO)
	demo.call("_on_tower_upgrade_pressed")
	await get_tree().process_frame
	var row: HBoxContainer = demo.get("_tower_choice_row") as HBoxContainer
	var hovered_button: Button = _choice_button(row, &"route_fast")
	var focused_button: Button = _choice_button(row, &"route_power")
	var before: Dictionary = _read_immutable_choice_state(demo, tower)
	await _move_pointer(viewport, hovered_button.get_global_rect().get_center() if hovered_button != null else Vector2.ZERO)
	await get_tree().process_frame
	var hover_visible: bool = bool(_tooltip_snapshot(demo).get("visible", false))
	await _move_pointer(viewport, Vector2(12.0, 420.0))
	await get_tree().process_frame
	var after_exit: Dictionary = _tooltip_snapshot(demo)
	_record("pointer leaves the hovered choice before focus verification", hovered_button != null and hover_visible and not bool(after_exit.get("visible", true)), "A real SubViewport mouse motion moves from the live button to a neutral HUD region and observes mouse_exited-driven hide.")
	if focused_button != null:
		focused_button.grab_focus()
	await get_tree().process_frame
	var focus_snapshot: Dictionary = _tooltip_snapshot(demo)
	_record("keyboard or gamepad focus projects the other legal choice from configuration", focused_button != null and focused_button.has_focus() and _tooltip_matches_button(focus_snapshot, focused_button), "After the pointer exits, the Control focus path independently selects the other live button's configuration snapshot.")
	_record("focus observation preserves immunity, level, route, effects, and Transaction Log", _read_immutable_choice_state(demo, tower) == before, "The focus-only path is cross-checked with the real tower progression, effect state, EconomyService balance, and transaction count.")
	await _capture(viewport, "focus_recovery_1536x864.png")
	_write_results()
	viewport.queue_free()
	await get_tree().process_frame
	_finish()


func _create_context() -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1536, 864)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	demo.set_script(HighEnergyDemo)
	var run_profile: Ch01RunProfile = RUN_PROFILE.duplicate(true) as Ch01RunProfile
	run_profile.initial_energy = 300
	demo.set("injected_profile", run_profile)
	viewport.add_child(demo)
	for _frame: int in 120:
		await get_tree().process_frame
		var snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
		if not bool(snapshot.get("loading_visible", true)) and float(snapshot.get("loading_progress", -1.0)) == 6.0:
			return {"viewport": viewport, "demo": demo}
	viewport.queue_free()
	await get_tree().process_frame
	return {}


func _place_tower(demo: Ch01DemoScene) -> Node2D:
	var point := Vector2(602.0, 480.0)
	if not bool(demo.call("_try_place_antibody_node", point, false)):
		return null
	var towers: Array = demo.call("_get_managed_towers") as Array
	return towers[0] as Node2D if not towers.is_empty() else null


func _choice_button(row: HBoxContainer, option_id: StringName) -> Button:
	if row == null:
		return null
	for child: Node in row.get_children():
		var button: Button = child as Button
		if button != null and button.get_meta("tower_choice_option_id", &"") == option_id:
			return button
	return null


func _read_immutable_choice_state(demo: Ch01DemoScene, tower: Node2D) -> Dictionary:
	var manager: TowerManager = demo.get("_tower_manager") as TowerManager
	var progression: TowerInstanceProgression = manager.get_tower_progression(tower) if manager != null and tower != null else null
	return {
		"balance": int(demo.call("get_economy_balance")),
		"transactions": int(demo.call("get_economy_transaction_count")),
		"progression": progression.get_snapshot() if progression != null else {},
		"effects": manager.get_tower_meta_effect_state(tower) if manager != null and tower != null else {},
	}


func _tooltip_snapshot(demo: Ch01DemoScene) -> Dictionary:
	return (demo.call("get_test_presentation_snapshot") as Dictionary).get("tower_choice_tooltip", {}) as Dictionary


func _tooltip_matches_button(snapshot: Dictionary, button: Button) -> bool:
	if button == null or not bool(snapshot.get("visible", false)):
		return false
	var option: Dictionary = button.get_meta("tower_choice_tooltip_option", {}) as Dictionary
	if snapshot.get("option_id", &"") != option.get("option_id", &"") or snapshot.get("title", "") != option.get("display_name", ""):
		return false
	var details: String = str(snapshot.get("details", ""))
	for effect: Dictionary in option.get("choice_effects", []) as Array:
		if not details.contains(str(effect.get("display_name", ""))):
			return false
	return details.contains("锁定本实例主路线")


func _move_pointer(viewport: SubViewport, position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	viewport.push_input(motion, true)
	await get_tree().process_frame


func _capture(viewport: SubViewport, filename: String) -> void:
	var path: String = _output_dir.path_join(filename)
	var image: Image = viewport.get_texture().get_image()
	var write_error: Error = image.save_png(path) if image != null and not image.is_empty() else ERR_FILE_CANT_WRITE
	var saved: Image = Image.load_from_file(path) if write_error == OK else null
	_record("real focus viewport is saved and re-read at 1536x864", saved != null and not saved.is_empty() and saved.get_size() == Vector2i(1536, 864), "The live SubViewport image is reopened after saving.")


func _revision(service: Node) -> int:
	return int((service.call("get_profile_snapshot") as Dictionary).get("profile_revision", -1))


func _read_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_PREFIX):
			var path: String = argument.trim_prefix(OUTPUT_PREFIX)
			return path if path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(path)
	return ""


func _record(label: String, passed: bool, basis: String) -> void:
	_checks.append({"label": label, "passed": passed, "basis": basis})
	print("PASS " if passed else "FAIL ", label)


func _write_results() -> void:
	var file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"task_id": "CH01-TOWER-CHOICE-TOOLTIP-IMPLEMENTATION-01", "kind": "focus_recovery", "checks": _checks}, "\t") + "\n")


func _finish() -> void:
	var failed: int = _checks.filter(func(check: Dictionary) -> bool: return not bool(check.get("passed", false))).size()
	print("TOWER_CHOICE_TOOLTIP_FOCUS_RECOVERY %d/%d" % [_checks.size() - failed, _checks.size()])
	get_tree().quit(0 if failed == 0 else 1)

