extends Node

const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const RUN_PROFILE: Ch01RunProfile = preload("res://ch01_run_profile.tres")
const OUTPUT_PREFIX: String = "--ch01-tower-meta-ch01-output="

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
	_record("stable output directory is available", not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK)
	var service: Node = get_node_or_null("/root/PlayerProfileService")
	service.call("reset_workflow_test_profile")
	service.call("request_unlock", &"second_tower_test", _revision(service))
	for _level: int in range(3, 7):
		service.call("request_meta_upgrade", &"antibody_emission_node", _revision(service))
	for _level: int in range(2, 7):
		service.call("request_meta_upgrade", &"second_tower_test", _revision(service))
	var profile_before_run: Dictionary = service.call("get_profile_snapshot") as Dictionary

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
	var ready: bool = await _wait_for_runtime(demo)
	_record("Ch01 initializes from the shared profile snapshot", ready and (demo.get("_tower_run_entries") as Array).size() == 2 and (demo.get("_build_buttons") as Dictionary).size() == 2)
	var first_entry: Dictionary = {}
	for entry: Dictionary in demo.get("_tower_run_entries") as Array:
		if entry.get("tower_family_id", &"") == &"antibody_emission_node":
			first_entry = entry
			break

	var first_point := Vector2(602, 480)
	var second_point := _find_second_legal_point(demo, first_point)
	var first: Node2D = _place_family(demo, &"antibody_emission_node", first_point)
	var second: Node2D = _place_family(demo, &"second_tower_test", second_point)
	_record("both unlocked families use separate Ch01 build entries", first != null and second != null and first.get_meta("tower_family_id") == &"antibody_emission_node" and second.get_meta("tower_family_id") == &"second_tower_test")

	var first_route_input: Dictionary = _upgrade_to_route(demo, first, &"route_fast", &"fast_option_a")
	var second_route_input: Dictionary = _upgrade_to_route(demo, second, &"route_power", &"power_option_b")
	var manager: TowerManager = demo.get("_tower_manager") as TowerManager
	var first_progression: TowerInstanceProgression = manager.get_tower_progression(first)
	var second_progression: TowerInstanceProgression = manager.get_tower_progression(second)
	_record("two Ch01 instances reach Lv6 with independent routes", first_progression != null and second_progression != null and first_progression.battle_level == 6 and second_progression.battle_level == 6 and first_progression.combat_route_id == &"route_fast" and second_progression.combat_route_id == &"route_power")
	_record("Lv3 and Lv5 route choices use live button presses without releasing the active signal owner", bool(first_route_input.get("level_three_pressed", false)) and bool(first_route_input.get("level_five_pressed", false)) and bool(second_route_input.get("level_three_pressed", false)) and bool(second_route_input.get("level_five_pressed", false)))
	var lv1_profile: AntibodyEmissionNodeProfile = first_entry.get("battle_profile") as AntibodyEmissionNodeProfile
	var lv2_profile: AntibodyEmissionNodeProfile = lv1_profile.get_upgrade_definition().target_profile as AntibodyEmissionNodeProfile if lv1_profile != null else null
	var base_range: float = lv2_profile.shared_stat_block.resolve_value(SharedStatDefinition.STAT_ATTACK_RANGE) if lv2_profile != null else NAN
	var first_effect_state: Dictionary = manager.get_tower_meta_effect_state(first)
	var second_effect_state: Dictionary = manager.get_tower_meta_effect_state(second)
	_record("Ch01 applies configured stat, skill, behavior, and status effects only to their chosen tower instance", lv2_profile != null and int(first.call("get_effective_attack_damage")) == 2 and int(second.call("get_effective_attack_damage")) == 2 and is_equal_approx(float(first.call("get_effective_attack_range_px")), base_range + 16.0) and is_equal_approx(float(second.call("get_effective_attack_range_px")), base_range + 32.0) and (first_effect_state.get("unlocked_skill_ids", []) as Array).has(&"rapid_skill_test") and (first_effect_state.get("status_effect_ids", []) as Array).has(&"rapid_status_test") and (first_effect_state.get("attack_behavior_ids", []) as Array).has(&"final_behavior_test") and (second_effect_state.get("unlocked_skill_ids", []) as Array).has(&"power_skill_test") and (second_effect_state.get("attack_behavior_ids", []) as Array).has(&"power_branch_behavior_test") and not (second_effect_state.get("status_effect_ids", []) as Array).has(&"rapid_status_test"))
	_record("route identity has selection-panel and world marker feedback", first.get_node_or_null("TowerRouteWorkflowMarker") != null and second.get_node_or_null("TowerRouteWorkflowMarker") != null)
	_record("battle upgrades do not write back to the player profile", service.call("get_profile_snapshot") == profile_before_run)

	demo.call("_select_tower_at", first_point)
	(demo.get("_tower_sell_button") as Button).pressed.emit()
	_record("selling one family preserves the other instance", manager.get_towers().size() == 1 and manager.get_tower_progression(second) == second_progression and second_progression.battle_level == 6)
	var image: Image = viewport.get_texture().get_image()
	_record("real Ch01 viewport image is saved", image != null and image.save_png(_output_dir.path_join("tower_meta_ch01_routes_1536x864.png")) == OK)

	viewport.queue_free()
	await get_tree().process_frame
	var fresh_progression := TowerInstanceProgression.new()
	var fresh_entry: Dictionary = (service.call("create_run_snapshot") as Dictionary).get("families", [])[0] as Dictionary
	_record("a new run instance starts at Battle Lv1 with no route", fresh_progression.configure(fresh_entry) and fresh_progression.battle_level == 1 and fresh_progression.combat_route_id.is_empty() and fresh_progression.node_choices.is_empty())
	_write_results()
	var failed: int = _checks.filter(func(check: Dictionary) -> bool: return not bool(check.get("passed", false))).size()
	print("TOWER_META_CH01 %d/%d" % [_checks.size() - failed, _checks.size()])
	get_tree().quit(0 if failed == 0 else 1)


func _revision(service: Node) -> int:
	return int((service.call("get_profile_snapshot") as Dictionary).get("profile_revision", -1))


func _wait_for_runtime(demo: Ch01DemoScene) -> bool:
	for _frame: int in 240:
		await get_tree().process_frame
		var loading_root: Control = demo.get("_test_loading_root") as Control
		if bool(demo.get("_runtime_initialized")) and loading_root != null and not loading_root.visible:
			return true
	return false


func _find_second_legal_point(demo: Ch01DemoScene, first: Vector2) -> Vector2:
	for y: int in range(260, 780, 40):
		for x: int in range(260, 1660, 40):
			var point := Vector2(x, y)
			if point.distance_to(first) > 140.0 and bool(demo.call("_is_antibody_node_placement_allowed", point)):
				return point
	return Vector2(1240, 620)


func _place_family(demo: Ch01DemoScene, family_id: StringName, point: Vector2) -> Node2D:
	var buttons: Dictionary = demo.get("_build_buttons") as Dictionary
	var button: Button = buttons.get(family_id) as Button
	if button == null:
		return null
	button.button_pressed = true
	demo.call("_on_tower_family_build_button_pressed", family_id)
	if not bool(demo.call("_confirm_antibody_node_placement", point)):
		return null
	for tower: Node2D in demo.call("_get_managed_towers") as Array:
		if tower.get_meta("tower_family_id", &"") == family_id:
			return tower
	return null


func _upgrade_to_route(demo: Ch01DemoScene, tower: Node2D, route_id: StringName, level_five_choice: StringName) -> Dictionary:
	demo.call("_select_tower_at", tower.global_position)
	demo.call("_on_tower_upgrade_pressed")
	var level_three_pressed: bool = _press_tower_choice(demo, route_id)
	demo.call("_on_tower_upgrade_pressed")
	var level_five_pressed: bool = _press_tower_choice(demo, level_five_choice)
	demo.call("_on_tower_upgrade_pressed")
	return {
		"level_three_pressed": level_three_pressed,
		"level_five_pressed": level_five_pressed,
	}


func _press_tower_choice(demo: Ch01DemoScene, option_id: StringName) -> bool:
	var choice_row: HBoxContainer = demo.get("_tower_choice_row") as HBoxContainer
	if choice_row == null:
		return false
	for child: Node in choice_row.get_children():
		var button: Button = child as Button
		if button != null and button.get_meta("tower_choice_option_id", &"") == option_id:
			button.pressed.emit()
			return is_instance_valid(button)
	return false


func _read_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_PREFIX):
			var path: String = argument.trim_prefix(OUTPUT_PREFIX)
			return path if path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(path)
	return ""


func _record(label: String, passed: bool) -> void:
	_checks.append({"label": label, "passed": passed})
	print("PASS " if passed else "FAIL ", label)


func _write_results() -> void:
	var file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"task_id": "CH01-TOWER-META-PROGRESSION-IMPLEMENTATION-01", "checks": _checks}, "\t") + "\n")

