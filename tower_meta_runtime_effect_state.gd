class_name TowerMetaRuntimeEffectState
extends RefCounted

## Instance-local runtime projection of catalog effects.  This is deliberately
## not profile persistence and is discarded with its owning TowerManager.

var base_profile: AntibodyEmissionNodeProfile
var applied_effect_ids: Array[StringName] = []
var unlocked_skill_ids: Array[StringName] = []
var attack_behavior_ids: Array[StringName] = []
var status_effect_ids: Array[StringName] = []
var stat_effects: Array[Dictionary] = []


func configure(profile: AntibodyEmissionNodeProfile) -> bool:
	if profile == null or not profile.is_valid():
		return false
	base_profile = profile
	return true


func clone_state() -> TowerMetaRuntimeEffectState:
	var copy := TowerMetaRuntimeEffectState.new()
	copy.base_profile = base_profile
	copy.applied_effect_ids = applied_effect_ids.duplicate()
	copy.unlocked_skill_ids = unlocked_skill_ids.duplicate()
	copy.attack_behavior_ids = attack_behavior_ids.duplicate()
	copy.status_effect_ids = status_effect_ids.duplicate()
	copy.stat_effects = stat_effects.duplicate(true)
	return copy


func apply_effects(effects: Array[Dictionary], base_profile_override: AntibodyEmissionNodeProfile = null) -> bool:
	if base_profile_override != null:
		if not base_profile_override.is_valid():
			return false
		base_profile = base_profile_override
	if base_profile == null or not base_profile.is_valid():
		return false
	for effect: Dictionary in effects:
		if not _is_valid_effect(effect):
			return false
		var effect_id: StringName = effect.get("effect_id", &"") as StringName
		if applied_effect_ids.has(effect_id):
			return false
		applied_effect_ids.append(effect_id)
		var effect_type: StringName = effect.get("effect_type", &"") as StringName
		match effect_type:
			TowerMetaEffectDefinition.TYPE_STAT_MODIFIER:
				stat_effects.append(effect.duplicate(true))
			TowerMetaEffectDefinition.TYPE_SKILL_UNLOCK:
				unlocked_skill_ids.append(effect.get("unlock_id", &"") as StringName)
			TowerMetaEffectDefinition.TYPE_ATTACK_BEHAVIOR_CHANGE:
				attack_behavior_ids.append(effect.get("unlock_id", &"") as StringName)
			TowerMetaEffectDefinition.TYPE_STATUS_EFFECT_UNLOCK:
				status_effect_ids.append(effect.get("unlock_id", &"") as StringName)
	return true


func build_runtime_profile(tower_instance_id: int) -> AntibodyEmissionNodeProfile:
	if base_profile == null or not base_profile.is_valid() or tower_instance_id <= 0:
		return null
	var candidate: AntibodyEmissionNodeProfile = base_profile.duplicate_deep() as AntibodyEmissionNodeProfile
	if candidate == null or candidate.shared_stat_block == null:
		return null
	candidate.shared_stat_block.unit_id = StringName("tower_meta_%d" % tower_instance_id)
	var modified_stats: Dictionary[StringName, bool] = {}
	for modifier: PermanentStatModifier in candidate.shared_stat_block.permanent_modifiers:
		if modifier == null or not modifier.is_valid():
			return null
		modified_stats[modifier.stat_id] = true
	for effect: Dictionary in stat_effects:
		var stat_id: StringName = effect.get("stat_id", &"") as StringName
		if modified_stats.has(stat_id):
			return null
		var modifier := PermanentStatModifier.new()
		modifier.source_id = effect.get("effect_id", &"") as StringName
		modifier.stat_id = String(stat_id)
		modifier.additive_value = float(effect.get("additive_value", 0.0))
		modifier.percentage_delta = float(effect.get("percentage_delta", 0.0))
		if not modifier.is_valid():
			return null
		candidate.shared_stat_block.permanent_modifiers.append(modifier)
		modified_stats[stat_id] = true
	return candidate if candidate.is_valid() else null


func to_snapshot() -> Dictionary:
	return {
		"base_profile": base_profile,
		"applied_effect_ids": applied_effect_ids.duplicate(),
		"unlocked_skill_ids": unlocked_skill_ids.duplicate(),
		"attack_behavior_ids": attack_behavior_ids.duplicate(),
		"status_effect_ids": status_effect_ids.duplicate(),
		"stat_effects": stat_effects.duplicate(true),
	}


func restore_snapshot(snapshot: Dictionary) -> bool:
	var restored_profile: AntibodyEmissionNodeProfile = snapshot.get("base_profile") as AntibodyEmissionNodeProfile
	if restored_profile == null or not restored_profile.is_valid():
		return false
	base_profile = restored_profile
	applied_effect_ids = (snapshot.get("applied_effect_ids", []) as Array).duplicate() as Array[StringName]
	unlocked_skill_ids = (snapshot.get("unlocked_skill_ids", []) as Array).duplicate() as Array[StringName]
	attack_behavior_ids = (snapshot.get("attack_behavior_ids", []) as Array).duplicate() as Array[StringName]
	status_effect_ids = (snapshot.get("status_effect_ids", []) as Array).duplicate() as Array[StringName]
	stat_effects = (snapshot.get("stat_effects", []) as Array).duplicate(true) as Array[Dictionary]
	return true


func _is_valid_effect(effect: Dictionary) -> bool:
	var effect_id: StringName = effect.get("effect_id", &"") as StringName
	var effect_type: StringName = effect.get("effect_type", &"") as StringName
	if effect_id.is_empty() or not effect_type in TowerMetaEffectDefinition.SUPPORTED_TYPES:
		return false
	if effect_type == TowerMetaEffectDefinition.TYPE_STAT_MODIFIER:
		var stat_id: StringName = effect.get("stat_id", &"") as StringName
		var additive: float = float(effect.get("additive_value", NAN))
		var percentage: float = float(effect.get("percentage_delta", NAN))
		return stat_id in SharedStatDefinition.SUPPORTED_STAT_IDS and is_finite(additive) and is_finite(percentage) and percentage > -1.0 and (not is_zero_approx(additive) or not is_zero_approx(percentage))
	return not (effect.get("unlock_id", &"") as StringName).is_empty()

