class_name TowerInstanceProgression
extends RefCounted

var tower_family_id: StringName
var tower_form_id: StringName
var battle_level: int = 1
var meta_level_cap: int = 1
var combat_route_id: StringName
var node_choices: Dictionary[int, StringName] = {}
var applied_effect_source_ids: Array[StringName] = []
var _level_definitions: Array[Dictionary] = []


func configure(run_entry: Dictionary) -> bool:
	tower_family_id = run_entry.get("tower_family_id", &"") as StringName
	tower_form_id = run_entry.get("current_form_id", &"") as StringName
	meta_level_cap = int(run_entry.get("meta_level_cap", 1))
	_level_definitions.clear()
	for definition: Dictionary in run_entry.get("level_definitions", []) as Array:
		_level_definitions.append(definition.duplicate(true))
	battle_level = 1
	combat_route_id = &""
	node_choices.clear()
	applied_effect_source_ids.clear()
	return not tower_family_id.is_empty() and not tower_form_id.is_empty() and meta_level_cap >= 1 and _level_definitions.size() >= meta_level_cap


func plan_next_upgrade(option_id: StringName = &"") -> Dictionary:
	if battle_level >= meta_level_cap or battle_level >= _level_definitions.size():
		return _failure(&"meta_cap_reached")
	var definition: Dictionary = _level_definitions[battle_level]
	var options: Array = definition.get("choice_options", []) as Array
	var selected: Dictionary = {}
	if options.is_empty():
		if not option_id.is_empty():
			return _failure(&"unexpected_choice")
	else:
		if option_id.is_empty():
			return _failure(&"choice_required")
		for option: Dictionary in options:
			if option.get("option_id") != option_id:
				continue
			var required_route: StringName = option.get("required_route_id", &"") as StringName
			if not required_route.is_empty() and required_route != combat_route_id:
				continue
			selected = option
			break
		if selected.is_empty():
			return _failure(&"invalid_choice")
		var assigned_route: StringName = selected.get("assigned_route_id", &"") as StringName
		if not assigned_route.is_empty() and not combat_route_id.is_empty():
			return _failure(&"route_already_selected")
	var effects: Array[Dictionary] = []
	_append_effects(effects, definition.get("common_effects", []) as Array)
	if not selected.is_empty():
		_append_effects(effects, selected.get("choice_effects", []) as Array)
	var effective_route: StringName = combat_route_id
	if not selected.is_empty() and effective_route.is_empty():
		effective_route = selected.get("assigned_route_id", &"") as StringName
	for route_effect: Dictionary in definition.get("route_effects", []) as Array:
		var required_route: StringName = route_effect.get("required_route_id", &"") as StringName
		if required_route == effective_route:
			effects.append(route_effect.duplicate(true))
	if not _has_unique_valid_effect_ids(effects):
		return _failure(&"invalid_effect_contract")
	return {
		"success": true,
		"reason": &"ok",
		"target_level": battle_level + 1,
		"battle_immunity_cost": int(definition.get("battle_immunity_cost", 0)),
		"node_kind": definition.get("node_kind", ""),
		"option": selected.duplicate(true),
		"effects": effects,
		"promotion_unlocks": (definition.get("promotion_unlocks", []) as Array).duplicate(),
	}


func apply_upgrade_plan(plan: Dictionary) -> bool:
	if not bool(plan.get("success", false)) or int(plan.get("target_level", -1)) != battle_level + 1 or battle_level >= meta_level_cap:
		return false
	var plan_effects: Array[Dictionary] = plan.get("effects", []) as Array[Dictionary]
	if not _has_unique_valid_effect_ids(plan_effects):
		return false
	for effect: Dictionary in plan_effects:
		if applied_effect_source_ids.has(effect.get("effect_id", &"") as StringName):
			return false
	var selected: Dictionary = plan.get("option", {}) as Dictionary
	if not selected.is_empty():
		var assigned_route: StringName = selected.get("assigned_route_id", &"") as StringName
		if not assigned_route.is_empty():
			combat_route_id = assigned_route
		node_choices[int(plan.get("target_level", -1))] = selected.get("option_id", &"") as StringName
	for effect: Dictionary in plan_effects:
		var source_id: StringName = effect.get("effect_id", &"") as StringName
		if source_id.is_empty() or applied_effect_source_ids.has(source_id):
			return false
		applied_effect_source_ids.append(source_id)
	battle_level = int(plan.get("target_level", battle_level))
	return true


func get_valid_choice_options() -> Array[Dictionary]:
	if battle_level >= meta_level_cap or battle_level >= _level_definitions.size():
		return []
	var valid: Array[Dictionary] = []
	for option: Dictionary in _level_definitions[battle_level].get("choice_options", []) as Array:
		var required_route: StringName = option.get("required_route_id", &"") as StringName
		if required_route.is_empty() or required_route == combat_route_id:
			valid.append(option.duplicate(true))
	return valid


func get_next_level_definition() -> Dictionary:
	if battle_level >= meta_level_cap or battle_level >= _level_definitions.size():
		return {}
	return _level_definitions[battle_level].duplicate(true)


func get_snapshot() -> Dictionary:
	return {
		"tower_family_id": tower_family_id,
		"tower_form_id": tower_form_id,
		"battle_level": battle_level,
		"meta_level_cap": meta_level_cap,
		"combat_route_id": combat_route_id,
		"node_choices": node_choices.duplicate(true),
		"applied_effect_source_ids": applied_effect_source_ids.duplicate(),
	}


func restore_snapshot(snapshot: Dictionary) -> bool:
	if snapshot.get("tower_family_id") != tower_family_id or snapshot.get("tower_form_id") != tower_form_id:
		return false
	var restored_level: int = int(snapshot.get("battle_level", -1))
	if restored_level < 1 or restored_level > meta_level_cap:
		return false
	battle_level = restored_level
	combat_route_id = snapshot.get("combat_route_id", &"") as StringName
	node_choices = (snapshot.get("node_choices", {}) as Dictionary).duplicate(true)
	applied_effect_source_ids.clear()
	for source_id: StringName in snapshot.get("applied_effect_source_ids", []) as Array:
		applied_effect_source_ids.append(source_id)
	return true


func _failure(reason: StringName) -> Dictionary:
	return {"success": false, "reason": reason}


func _append_effects(destination: Array[Dictionary], source: Array) -> void:
	for effect: Dictionary in source:
		destination.append(effect.duplicate(true))


func _has_unique_valid_effect_ids(effects: Array[Dictionary]) -> bool:
	var effect_ids: Dictionary[StringName, bool] = {}
	for effect: Dictionary in effects:
		var effect_id: StringName = effect.get("effect_id", &"") as StringName
		var effect_type: StringName = effect.get("effect_type", &"") as StringName
		if effect_id.is_empty() or effect_ids.has(effect_id) or not effect_type in TowerMetaEffectDefinition.SUPPORTED_TYPES:
			return false
		effect_ids[effect_id] = true
	return true

