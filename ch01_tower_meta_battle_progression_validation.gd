extends Node

const OUTPUT_PREFIX: String = "--ch01-tower-meta-battle-output="

var _checks: Array[Dictionary] = []
var _output_dir: String = ""


func _ready() -> void:
	_output_dir = _read_output_dir()
	_record("stable output directory is available", not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK)
	var service: Node = get_node_or_null("/root/PlayerProfileService")
	_record("profile service is available", service != null)
	if service == null:
		_finish()
		return
	service.call("reset_workflow_test_profile")
	service.call("request_unlock", &"second_tower_test", _revision(service))
	for _target_level: int in range(3, 7):
		service.call("request_meta_upgrade", &"antibody_emission_node", _revision(service))
	for _target_level: int in range(2, 7):
		service.call("request_meta_upgrade", &"second_tower_test", _revision(service))
	var snapshot: Dictionary = service.call("create_run_snapshot") as Dictionary
	var entries: Array = snapshot.get("families", []) as Array
	_record("run snapshot contains two independently capped tower families", entries.size() == 2 and _entry_cap(entries, &"antibody_emission_node") == 6 and _entry_cap(entries, &"second_tower_test") == 6)

	var manager := TowerManager.new()
	add_child(manager)
	var first_entry: Dictionary = _entry(entries, &"antibody_emission_node")
	var second_entry: Dictionary = _entry(entries, &"second_tower_test")
	var registry := GlobalStatusRegistry.new()
	_record("tower manager accepts catalog default without duplicating combat ownership", manager.configure(first_entry.get("battle_scene"), first_entry.get("battle_profile"), null, null, null, registry))
	var first: Node2D = manager.create_tower_from_run_entry(Vector2(100, 100), first_entry)
	var second: Node2D = manager.create_tower_from_run_entry(Vector2(300, 100), second_entry)
	var first_progression: TowerInstanceProgression = manager.get_tower_progression(first)
	var second_progression: TowerInstanceProgression = manager.get_tower_progression(second)
	_record("two tower families create separate runtime instances", first != null and second != null and first != second and first_progression != null and second_progression != null and first_progression.tower_family_id != second_progression.tower_family_id)

	_record("both runtime instances start at Battle Lv1", first_progression.battle_level == 1 and second_progression.battle_level == 1)
	var effect_probe: Node2D = manager.create_tower_from_run_entry(Vector2(500, 100), first_entry)
	var effect_progression: TowerInstanceProgression = manager.get_tower_progression(effect_probe)
	var baseline_damage: int = int(effect_probe.call("get_effective_attack_damage")) if effect_probe != null else 0
	var baseline_range: float = float(effect_probe.call("get_effective_attack_range_px")) if effect_probe != null else NAN
	var effect_lv2: Dictionary = effect_progression.plan_next_upgrade() if effect_progression != null else {}
	var lv2_profile: AntibodyEmissionNodeProfile = (first_entry.get("battle_profile") as AntibodyEmissionNodeProfile).get_upgrade_definition().target_profile as AntibodyEmissionNodeProfile
	var lv2_applied: bool = effect_probe != null and bool(manager.apply_tower_meta_effects(effect_probe, effect_lv2.get("effects", []) as Array[Dictionary], lv2_profile)) and effect_progression.apply_upgrade_plan(effect_lv2)
	_record("Lv2 catalog effect changes only its runtime tower damage", lv2_applied and int(effect_probe.call("get_effective_attack_damage")) == baseline_damage + 1 and int(first.call("get_effective_attack_damage")) == baseline_damage)
	var effect_lv3: Dictionary = effect_progression.plan_next_upgrade(&"route_fast")
	var lv3_applied: bool = bool(manager.apply_tower_meta_effects(effect_probe, effect_lv3.get("effects", []) as Array[Dictionary])) and effect_progression.apply_upgrade_plan(effect_lv3)
	var after_lv3_state: Dictionary = manager.get_tower_meta_effect_state(effect_probe)
	_record("route choice exposes configured skill and attack-behavior unlocks", lv3_applied and (after_lv3_state.get("unlocked_skill_ids", []) as Array).has(&"rapid_skill_test") and (after_lv3_state.get("attack_behavior_ids", []) as Array).has(&"rapid_behavior_test"))
	var effect_lv4: Dictionary = effect_progression.plan_next_upgrade()
	var lv4_applied: bool = bool(manager.apply_tower_meta_effects(effect_probe, effect_lv4.get("effects", []) as Array[Dictionary])) and effect_progression.apply_upgrade_plan(effect_lv4)
	_record("route effect applies the configured range modifier through the tower runtime owner", lv4_applied and is_equal_approx(float(effect_probe.call("get_effective_attack_range_px")), baseline_range + 16.0))
	var before_rejected_effect: Dictionary = manager.get_tower_meta_effect_state(effect_probe)
	var before_rejected_damage: int = int(effect_probe.call("get_effective_attack_damage"))
	var unknown_effect: Array[Dictionary] = [{"effect_id": &"unknown_test_effect", "effect_type": &"unknown", "display_name": "invalid"}]
	var unknown_rejected: bool = not manager.apply_tower_meta_effects(effect_probe, unknown_effect)
	var duplicate_rejected: bool = not manager.apply_tower_meta_effects(effect_probe, effect_lv4.get("effects", []) as Array[Dictionary])
	_record("unknown or duplicate effects fail atomically without changing runtime state", unknown_rejected and duplicate_rejected and manager.get_tower_meta_effect_state(effect_probe) == before_rejected_effect and int(effect_probe.call("get_effective_attack_damage")) == before_rejected_damage)
	var first_lv2: Dictionary = first_progression.plan_next_upgrade()
	var second_lv2: Dictionary = second_progression.plan_next_upgrade()
	_record("Lv2 cost comes from ordered run data", int(first_lv2.get("battle_immunity_cost", -1)) == 50 and int(second_lv2.get("battle_immunity_cost", -1)) == 50)
	first_progression.apply_upgrade_plan(first_lv2)
	second_progression.apply_upgrade_plan(second_lv2)
	var before_cancel: Dictionary = first_progression.get_snapshot()
	var choice_required: Dictionary = first_progression.plan_next_upgrade()
	_record("Lv3 stops for an explicit route choice", not bool(choice_required.get("success", false)) and choice_required.get("reason") == &"choice_required" and first_progression.get_snapshot() == before_cancel)
	var first_route: Dictionary = first_progression.plan_next_upgrade(&"route_fast")
	var second_route: Dictionary = second_progression.plan_next_upgrade(&"route_power")
	first_progression.apply_upgrade_plan(first_route)
	second_progression.apply_upgrade_plan(second_route)
	_record("same-family-capable instances keep different main routes", first_progression.combat_route_id == &"route_fast" and second_progression.combat_route_id == &"route_power")

	first_progression.apply_upgrade_plan(first_progression.plan_next_upgrade())
	second_progression.apply_upgrade_plan(second_progression.plan_next_upgrade())
	var wrong_route: Dictionary = first_progression.plan_next_upgrade(&"power_option_a")
	_record("Lv5 rejects an option from the other route", not bool(wrong_route.get("success", false)) and wrong_route.get("reason") == &"invalid_choice")
	first_progression.apply_upgrade_plan(first_progression.plan_next_upgrade(&"fast_option_a"))
	second_progression.apply_upgrade_plan(second_progression.plan_next_upgrade(&"power_option_b"))
	first_progression.apply_upgrade_plan(first_progression.plan_next_upgrade())
	second_progression.apply_upgrade_plan(second_progression.plan_next_upgrade())
	_record("Lv5 choice does not rewrite the main route", first_progression.combat_route_id == &"route_fast" and first_progression.node_choices.get(5) == &"fast_option_a" and second_progression.combat_route_id == &"route_power" and second_progression.node_choices.get(5) == &"power_option_b")
	_record("both instances reach their cap independently", first_progression.battle_level == 6 and second_progression.battle_level == 6 and not bool(first_progression.plan_next_upgrade().get("success", false)))

	var first_state: Dictionary = first_progression.get_snapshot()
	manager.remove_tower(first)
	_record("selling removes only the selected instance progression", manager.get_tower_progression(first) == null and manager.get_tower_progression(second) == second_progression and second_progression.battle_level == 6 and int(first_state.get("battle_level", -1)) == 6)
	_finish()


func _revision(service: Node) -> int:
	return int((service.call("get_profile_snapshot") as Dictionary).get("profile_revision", -1))


func _entry(entries: Array, family_id: StringName) -> Dictionary:
	for item: Dictionary in entries:
		if item.get("tower_family_id") == family_id:
			return item
	return {}


func _entry_cap(entries: Array, family_id: StringName) -> int:
	return int(_entry(entries, family_id).get("meta_level_cap", -1))


func _record(label: String, passed: bool) -> void:
	_checks.append({"label": label, "passed": passed})
	print("PASS " if passed else "FAIL ", label)


func _finish() -> void:
	var failed: int = _checks.filter(func(check: Dictionary) -> bool: return not bool(check.get("passed", false))).size()
	var payload: Dictionary = {"total": _checks.size(), "passed": _checks.size() - failed, "failed": failed, "checks": _checks}
	if not _output_dir.is_empty():
		var file := FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(payload, "  "))
	print(JSON.stringify(payload))
	get_tree().quit(0 if failed == 0 else 1)


func _read_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_PREFIX):
			var path: String = argument.trim_prefix(OUTPUT_PREFIX).strip_edges()
			return path.simplify_path() if path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(path).simplify_path()
	return ""

