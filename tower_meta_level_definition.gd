class_name TowerMetaLevelDefinition
extends Resource

@export_enum("workflow_test") var content_status: String = "workflow_test"
@export_enum("test_value", "balance_candidate", "balanced_baseline") var numeric_value_status: String = "test_value"
@export_range(1, 99, 1) var level: int = 1
@export_range(0, 999999, 1) var star_cost: int = 0
@export_range(0, 999999, 1) var battle_immunity_cost: int = 0
@export_enum("base", "stat", "main_route_choice", "route_effect", "within_route_choice", "final") var node_kind: String = "base"
@export var display_name: String = ""
@export var choice_options: Array[TowerMetaChoiceOptionDefinition] = []
@export var common_effects: Array[TowerMetaEffectDefinition] = []
@export var route_effects: Array[TowerMetaEffectDefinition] = []
@export var promotion_unlocks: Array[StringName] = []


func is_valid(expected_level: int) -> bool:
	if content_status != "workflow_test" or numeric_value_status != "test_value" or level != expected_level or star_cost < 0 or battle_immunity_cost < 0 or display_name.is_empty():
		return false
	var option_ids: Dictionary[StringName, bool] = {}
	for option: TowerMetaChoiceOptionDefinition in choice_options:
		if option == null or not option.is_valid() or option_ids.has(option.option_id):
			return false
		option_ids[option.option_id] = true
	var effect_ids: Dictionary[StringName, bool] = {}
	for effect: TowerMetaEffectDefinition in common_effects + route_effects:
		if effect == null or not effect.is_valid() or effect_ids.has(effect.effect_id):
			return false
		if common_effects.has(effect) and not effect.required_route_id.is_empty():
			return false
		if route_effects.has(effect) and effect.required_route_id.is_empty():
			return false
		effect_ids[effect.effect_id] = true
	var promotion_ids: Dictionary[StringName, bool] = {}
	for promotion_id: StringName in promotion_unlocks:
		if promotion_id.is_empty() or promotion_ids.has(promotion_id):
			return false
		promotion_ids[promotion_id] = true
	if node_kind in ["main_route_choice", "within_route_choice"]:
		return choice_options.size() >= 2
	return choice_options.is_empty()


func to_run_dictionary() -> Dictionary:
	var options: Array[Dictionary] = []
	for option: TowerMetaChoiceOptionDefinition in choice_options:
		options.append(option.to_run_dictionary())
	var common: Array[Dictionary] = []
	for effect: TowerMetaEffectDefinition in common_effects:
		common.append(effect.to_run_dictionary())
	var routes: Array[Dictionary] = []
	for effect: TowerMetaEffectDefinition in route_effects:
		routes.append(effect.to_run_dictionary())
	return {
		"numeric_value_status": numeric_value_status,
		"level": level,
		"battle_immunity_cost": battle_immunity_cost,
		"node_kind": node_kind,
		"display_name": display_name,
		"choice_options": options,
		"common_effects": common,
		"route_effects": routes,
		"promotion_unlocks": promotion_unlocks.duplicate(),
	}

