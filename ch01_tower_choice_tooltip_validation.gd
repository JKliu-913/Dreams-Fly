extends Node

const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const RUN_PROFILE: Ch01RunProfile = preload("res://ch01_run_profile.tres")
const OUTPUT_PREFIX: String = "--ch01-tower-choice-tooltip-output="
const REQUIRED_SCREENSHOTS: Array[String] = [
	"lv3_hover_1536x864.png",
	"lv3_focus_1536x864.png",
	"lv5_disabled_hover_960x540.png",
]

var _checks: Array[Dictionary] = []
var _screenshots: Dictionary[String, Dictionary] = {}
var _output_dir: String = ""


class ConfiguredDemo extends Ch01DemoScene:
	var injected_profile: Ch01RunProfile

	func _get_run_profile() -> Ch01RunProfile:
		return injected_profile


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_output_dir = _read_output_dir()
	_record("stable output directory is available", not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK, "The supplied stable evidence directory is created before any viewport capture.")
	if _output_dir.is_empty():
		_finish()
		return
	var service: Node = get_node_or_null("/root/PlayerProfileService")
	_record("shared tower profile service is available", service != null, "The real PlayerProfileService owns the run snapshot.")
	if service == null:
		_finish()
		return
	service.call("reset_workflow_test_profile")
	for _target_level: int in range(3, 7):
		service.call("request_meta_upgrade", &"antibody_emission_node", _revision(service))

	await _validate_lv3_hover_and_focus()
	await _validate_lv5_disabled_hover()
	_record("all required real tooltip viewports are saved and re-read", _screenshots.size() == REQUIRED_SCREENSHOTS.size(), "Every viewport file is read back at its requested size.")
	_write_results()
	_finish()


func _validate_lv3_hover_and_focus() -> void:
	var context: Dictionary = await _create_context(Vector2i(1536, 864), 300)
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		_record("Lv3 context initializes", false, "The real Demo must initialize before UI evidence is read.")
		return
	var tower: Node2D = _place_tower(demo)
	demo.call("_select_tower_at", tower.global_position if tower != null else Vector2.ZERO)
	demo.call("_on_tower_upgrade_pressed")
	await get_tree().process_frame
	var row: HBoxContainer = demo.get("_tower_choice_row") as HBoxContainer
	var route_fast: Button = _choice_button(row, &"route_fast")
	var route_power: Button = _choice_button(row, &"route_power")
	var before: Dictionary = _read_immutable_choice_state(demo, tower)
	_record("Lv3 exposes only configured legal main-route options", route_fast != null and route_power != null and row != null and row.get_child_count() == 2 and _choice_button(row, &"fast_option_a") == null, "TowerInstanceProgression filters the live choice row before the tooltip reads it.")
	if route_fast != null:
		await _move_pointer_to(context.get("viewport") as SubViewport, route_fast)
		await get_tree().process_frame
	var hover_snapshot: Dictionary = _tooltip_snapshot(demo)
	_record("Lv3 mouse hover projects the configured option name, effects, and route lock", _tooltip_matches_button(hover_snapshot, route_fast, true, &""), "The expected text comes from the live button configuration snapshot, not an option identifier branch.")
	_record("Lv3 hover is read-only for immunity, level, route, effects, and transactions", _read_immutable_choice_state(demo, tower) == before, "Tooltip observation is compared with the real tower progression and EconomyService state.")
	await _capture(context, "lv3_hover_1536x864.png")
	if route_power != null:
		route_power.grab_focus()
		await get_tree().process_frame
	var focus_snapshot: Dictionary = _tooltip_snapshot(demo)
	_record("keyboard or gamepad focus exposes the equivalent configured tooltip", route_power != null and route_power.has_focus() and _tooltip_matches_button(focus_snapshot, route_power, true, &""), "The Control focus path is independent from pointer hover and uses the same data projection.")
	_record("Lv3 focus is read-only for immunity, level, route, effects, and transactions", _read_immutable_choice_state(demo, tower) == before, "Focus-only observation is compared with the state captured before hover.")
	await _capture(context, "lv3_focus_1536x864.png")
	demo.call("_select_tower_at", Vector2(-100.0, -100.0))
	await get_tree().process_frame
	_record("closing the choice view hides the tooltip without mutation", not bool(_tooltip_snapshot(demo).get("visible", true)) and _read_immutable_choice_state(demo, tower) == before, "Cancellation hides presentation only and retains the selected tower's unchanged runtime facts.")
	await _destroy_context(context)


func _validate_lv5_disabled_hover() -> void:
	var context: Dictionary = await _create_context(Vector2i(960, 540), 92)
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		_record("Lv5 context initializes", false, "The real Demo must initialize before the route-local choice is inspected.")
		return
	var tower: Node2D = _place_tower(demo)
	demo.call("_select_tower_at", tower.global_position if tower != null else Vector2.ZERO)
	demo.call("_on_tower_upgrade_pressed")
	await get_tree().process_frame
	var lv3_fast: Button = _choice_button(demo.get("_tower_choice_row") as HBoxContainer, &"route_fast")
	if lv3_fast != null:
		lv3_fast.pressed.emit()
	await get_tree().process_frame
	demo.call("_on_tower_upgrade_pressed")
	await get_tree().process_frame
	var row: HBoxContainer = demo.get("_tower_choice_row") as HBoxContainer
	var fast_a: Button = _choice_button(row, &"fast_option_a")
	var before: Dictionary = _read_immutable_choice_state(demo, tower)
	if fast_a != null:
		await _move_pointer_to(context.get("viewport") as SubViewport, fast_a)
		await get_tree().process_frame
	var tooltip: Dictionary = _tooltip_snapshot(demo)
	_record("Lv5 leaks no other-route options and disabled legal choice remains explainable", row != null and row.get_child_count() == 2 and fast_a != null and fast_a.disabled and _choice_button(row, &"power_option_a") == null and _tooltip_matches_button(tooltip, fast_a, false, &"insufficient_battle_immunity"), "The row is independently checked for route filtering, then the disabled option tooltip is checked against its configuration snapshot and failure reason.")
	_record("Lv5 disabled hover remains read-only for immunity, level, route, effects, and transactions", _read_immutable_choice_state(demo, tower) == before, "A disabled legal option never executes an upgrade while its description is observed.")
	await _capture(context, "lv5_disabled_hover_960x540.png")
	await _destroy_context(context)


func _create_context(size: Vector2i, initial_energy: int) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	demo.set_script(ConfiguredDemo)
	var run_profile: Ch01RunProfile = RUN_PROFILE.duplicate(true) as Ch01RunProfile
	run_profile.initial_energy = initial_energy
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


func _tooltip_matches_button(snapshot: Dictionary, button: Button, is_route_choice: bool, disabled_reason: StringName) -> bool:
	if button == null or not bool(snapshot.get("visible", false)):
		return false
	var option: Dictionary = button.get_meta("tower_choice_tooltip_option", {}) as Dictionary
	var details: String = str(snapshot.get("details", ""))
	if snapshot.get("option_id", &"") != option.get("option_id", &"") or snapshot.get("title", "") != option.get("display_name", "") or snapshot.get("disabled_reason", &"") != disabled_reason:
		return false
	for effect: Dictionary in option.get("choice_effects", []) as Array:
		if not details.contains(str(effect.get("display_name", ""))):
			return false
	if is_route_choice and not details.contains("锁定本实例主路线"):
		return false
	if not is_route_choice and not details.contains("仅属于当前主路线"):
		return false
	return disabled_reason.is_empty() or details.contains("局内免疫不足")


func _move_pointer_to(viewport: SubViewport, control: Control) -> void:
	if viewport == null or control == null:
		return
	var motion := InputEventMouseMotion.new()
	motion.position = control.get_global_rect().get_center()
	viewport.push_input(motion, true)
	await get_tree().process_frame


func _capture(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport == null:
		_record("real viewport %s exists" % filename, false, "A live SubViewport is required for tooltip evidence.")
		return
	await get_tree().process_frame
	var path: String = _output_dir.path_join(filename)
	var image: Image = viewport.get_texture().get_image()
	var write_error: Error = image.save_png(path) if image != null and not image.is_empty() else ERR_FILE_CANT_WRITE
	var saved: Image = Image.load_from_file(path) if write_error == OK else null
	var valid: bool = saved != null and not saved.is_empty() and saved.get_size() == viewport.size
	if valid:
		_screenshots[filename] = {"path": path, "size": [saved.get_width(), saved.get_height()]}
	_record("real Godot viewport %s is saved and re-read" % filename, valid, "The live image is reopened at the requested size after saving.")


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null:
		viewport.queue_free()
	await get_tree().process_frame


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
		file.store_string(JSON.stringify({"task_id": "CH01-TOWER-CHOICE-TOOLTIP-IMPLEMENTATION-01", "checks": _checks, "screenshots": _screenshots}, "\t") + "\n")


func _finish() -> void:
	var failed: int = _checks.filter(func(check: Dictionary) -> bool: return not bool(check.get("passed", false))).size()
	print("TOWER_CHOICE_TOOLTIP %d/%d" % [_checks.size() - failed, _checks.size()])
	get_tree().quit(0 if failed == 0 else 1)

