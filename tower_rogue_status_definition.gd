class_name TowerRogueStatusDefinition
extends RogueStatusDefinition

@export var tower_stat_id: StringName = &""
@export var attack_interval_multiplier_by_rank: Array[float] = [0.95, 0.90, 0.85]


func is_valid() -> bool:
	if not super.is_valid() or target_system != &"tower" or tower_stat_id.is_empty() or attack_interval_multiplier_by_rank.size() != max_rank:
		return false
	for multiplier: float in attack_interval_multiplier_by_rank:
		if multiplier <= 0.0:
			return false
	return true


func get_effect_parameters(rank: int) -> Dictionary:
	if not is_valid() or rank < 1 or rank > max_rank:
		return {}
	return {"attack_interval_multiplier": attack_interval_multiplier_by_rank[rank - 1]}


func build_run_global_effect_profile(rank: int) -> StatusEffectProfile:
	if not is_valid() or tower_stat_id != &"attack_interval" or rank < 1 or rank > max_rank:
		return null
	var multiplier: float = attack_interval_multiplier_by_rank[rank - 1]
	var modifier: StatModifierSpec = StatModifierSpec.new()
	modifier.stat_id = String(SharedStatDefinition.STAT_ATTACK_INTERVAL)
	modifier.percentage_delta = multiplier - 1.0
	var profile: StatusEffectProfile = StatusEffectProfile.new()
	profile.numeric_status = numeric_status
	profile.effect_id = status_id
	profile.target_scope = String(StatusEffectProfile.TARGET_SCOPE_RUN_GLOBAL)
	profile.target_categories = [StatusEffectProfile.TARGET_CATEGORY_TOWER]
	profile.source_id = status_id
	profile.active_duration_seconds = get_duration_seconds(rank)
	profile.stacking_policy = String(StatusEffectProfile.STACKING_POLICY_REFRESH)
	profile.stack_limit = 1
	profile.modifier_specs = [modifier]
	profile.feedback_id = status_id
	profile.feedback_visible_while_active = false
	return profile if profile.is_valid() else null

