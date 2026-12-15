class_name TowerMetaEffectDefinition
extends Resource

## A catalog-owned, workflow-test effect definition.  It deliberately exposes
## only closed effect kinds; tower UI and battle code never receive arbitrary
## property paths or script fragments from catalog data.

const TYPE_STAT_MODIFIER: StringName = &"stat_modifier"
const TYPE_SKILL_UNLOCK: StringName = &"skill_unlock"
const TYPE_ATTACK_BEHAVIOR_CHANGE: StringName = &"attack_behavior_change"
const TYPE_STATUS_EFFECT_UNLOCK: StringName = &"status_effect_unlock"

const SUPPORTED_TYPES: Array[StringName] = [
	TYPE_STAT_MODIFIER,
	TYPE_SKILL_UNLOCK,
	TYPE_ATTACK_BEHAVIOR_CHANGE,
	TYPE_STATUS_EFFECT_UNLOCK,
]

@export_enum("workflow_test") var content_status: String = "workflow_test"
@export var effect_id: StringName
@export_enum("stat_modifier", "skill_unlock", "attack_behavior_change", "status_effect_unlock") var effect_type: String = "stat_modifier"
@export var display_name: String = ""
@export var required_route_id: StringName
@export_enum("max_health", "attack_damage", "attack_interval_seconds", "attack_range_px", "move_speed_px_per_second", "cooldown_duration_seconds", "armor_max") var stat_id: String = "attack_damage"
@export_range(-100000.0, 100000.0, 0.0001) var additive_value: float = 0.0
@export_range(-0.9999, 100.0, 0.0001) var percentage_delta: float = 0.0
@export var unlock_id: StringName


func is_valid() -> bool:
	var normalized_type: StringName = StringName(effect_type)
	if content_status != "workflow_test" or effect_id.is_empty() or display_name.is_empty() or not normalized_type in SUPPORTED_TYPES:
		return false
	if normalized_type == TYPE_STAT_MODIFIER:
		return (
			unlock_id.is_empty()
			and StringName(stat_id) in SharedStatDefinition.SUPPORTED_STAT_IDS
			and is_finite(additive_value)
			and is_finite(percentage_delta)
			and percentage_delta > -1.0
			and (not is_zero_approx(additive_value) or not is_zero_approx(percentage_delta))
		)
	return not unlock_id.is_empty() and is_zero_approx(additive_value) and is_zero_approx(percentage_delta)


func to_run_dictionary() -> Dictionary:
	return {
		"effect_id": effect_id,
		"effect_type": StringName(effect_type),
		"display_name": display_name,
		"required_route_id": required_route_id,
		"stat_id": StringName(stat_id),
		"additive_value": additive_value,
		"percentage_delta": percentage_delta,
		"unlock_id": unlock_id,
	}

