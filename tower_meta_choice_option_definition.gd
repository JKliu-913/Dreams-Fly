class_name TowerMetaChoiceOptionDefinition
extends Resource

@export_enum("workflow_test") var content_status: String = "workflow_test"
@export var option_id: StringName
@export var display_name: String = ""
@export var assigned_route_id: StringName
@export var required_route_id: StringName
@export var choice_effects: Array[TowerMetaEffectDefinition] = []


func is_valid() -> bool:
	if content_status != "workflow_test" or option_id.is_empty() or display_name.is_empty() or (not assigned_route_id.is_empty() and not required_route_id.is_empty()):
		return false
	var effect_ids: Dictionary[StringName, bool] = {}
	for effect: TowerMetaEffectDefinition in choice_effects:
		if effect == null or not effect.is_valid() or effect_ids.has(effect.effect_id):
			return false
		effect_ids[effect.effect_id] = true
	return true


func to_run_dictionary() -> Dictionary:
	var effects: Array[Dictionary] = []
	for effect: TowerMetaEffectDefinition in choice_effects:
		effects.append(effect.to_run_dictionary())
	return {
		"option_id": option_id,
		"display_name": display_name,
		"assigned_route_id": assigned_route_id,
		"required_route_id": required_route_id,
		"choice_effects": effects,
	}

