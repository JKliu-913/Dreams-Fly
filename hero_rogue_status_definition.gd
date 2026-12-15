class_name HeroRogueStatusDefinition
extends RogueStatusDefinition

@export var hero_stat_id: StringName = &""
@export var attack_damage_multiplier_by_rank: Array[float] = [1.10, 1.20, 1.30]


func is_valid() -> bool:
	if not super.is_valid() or target_system != &"hero" or hero_stat_id.is_empty() or attack_damage_multiplier_by_rank.size() != max_rank:
		return false
	for multiplier: float in attack_damage_multiplier_by_rank:
		if multiplier <= 0.0:
			return false
	return true


func get_effect_parameters(rank: int) -> Dictionary:
	if not is_valid() or rank < 1 or rank > max_rank:
		return {}
	return {"attack_damage_multiplier": attack_damage_multiplier_by_rank[rank - 1]}


func build_run_global_effect_profile(rank: int) -> StatusEffectProfile:
	if not is_valid() or hero_stat_id != &"attack_damage" or rank < 1 or rank > max_rank:
		return null
	var multiplier: float = attack_damage_multiplier_by_rank[rank - 1]
	var modifier: StatModifierSpec = StatModifierSpec.new()
	modifier.stat_id = String(SharedStatDefinition.STAT_ATTACK_DAMAGE)
	modifier.percentage_delta = multiplier - 1.0
	var profile: StatusEffectProfile = StatusEffectProfile.new()
	profile.numeric_status = numeric_status
	profile.effect_id = status_id
	profile.target_scope = String(StatusEffectProfile.TARGET_SCOPE_RUN_GLOBAL)
	profile.target_categories = [StatusEffectProfile.TARGET_CATEGORY_HERO]
	profile.source_id = status_id
	profile.active_duration_seconds = get_duration_seconds(rank)
	profile.stacking_policy = String(StatusEffectProfile.STACKING_POLICY_REFRESH)
	profile.stack_limit = 1
	profile.modifier_specs = [modifier]
	profile.feedback_id = status_id
	profile.feedback_visible_while_active = false
	return profile if profile.is_valid() else null

