class_name GlobalStatusRegistry
extends RefCounted

## Run-scoped, explicitly owned registry for B3.2. It is deliberately not an
## Autoload and never discovers Nodes: owners register and unregister targets.

enum EffectState {
	NONE,
	PENDING,
	ACTIVE,
}

var _elapsed_seconds: float = 0.0
var _targets_by_id: Dictionary[StringName, Dictionary] = {}
var _effects_by_id: Dictionary[StringName, Dictionary] = {}
var _unit_local_effects_by_identity: Dictionary[StringName, Dictionary] = {}


func register_target(target_id: StringName, target_category: StringName, stat_block: UnitStatBlock) -> bool:
	if (
		target_id.is_empty()
		or not target_category in StatusEffectProfile.SUPPORTED_TARGET_CATEGORIES
		or stat_block == null
		or not stat_block.is_valid()
		or _targets_by_id.has(target_id)
	):
		return false
	_targets_by_id[target_id] = {
		"category": target_category,
		"stat_block": stat_block,
	}
	return true


func unregister_target(target_id: StringName) -> bool:
	if not _targets_by_id.has(target_id):
		return false
	_targets_by_id.erase(target_id)
	var local_identities_to_remove: Array[StringName] = []
	for identity: StringName in _unit_local_effects_by_identity:
		var record: Dictionary = _unit_local_effects_by_identity[identity]
		if StringName(record.get("target_id", &"")) == target_id:
			local_identities_to_remove.append(identity)
	for identity: StringName in local_identities_to_remove:
		_unit_local_effects_by_identity.erase(identity)
	return true


func replace_target_stat_block(target_id: StringName, stat_block: UnitStatBlock) -> bool:
	if target_id.is_empty() or stat_block == null or not stat_block.is_valid() or not _targets_by_id.has(target_id):
		return false
	var target: Dictionary = _targets_by_id[target_id]
	target["stat_block"] = stat_block
	_targets_by_id[target_id] = target
	return true


func apply_effect(profile: StatusEffectProfile) -> bool:
	if (
		profile == null
		or not profile.is_valid()
		or StringName(profile.target_scope) != StatusEffectProfile.TARGET_SCOPE_RUN_GLOBAL
	):
		return false
	var effect_id: StringName = profile.effect_id
	var existing: Dictionary = _effects_by_id.get(effect_id, {})
	var existing_stacks: int = int(existing.get("stacks", 0))
	var stacks: int = 1
	if StringName(profile.stacking_policy) == StatusEffectProfile.STACKING_POLICY_STACK_LIMITED:
		stacks = mini(existing_stacks + 1, profile.stack_limit)
	_effects_by_id[effect_id] = {
		"profile": profile,
		"started_at_seconds": _elapsed_seconds,
		"stacks": stacks,
	}
	return true


func apply_unit_local_effect(target_id: StringName, profile: StatusEffectProfile) -> bool:
	if (
		target_id.is_empty()
		or not _targets_by_id.has(target_id)
		or profile == null
		or not profile.is_valid()
		or StringName(profile.target_scope) != StatusEffectProfile.TARGET_SCOPE_UNIT_LOCAL
	):
		return false
	var identity: StringName = profile.get_runtime_identity(target_id)
	if identity.is_empty():
		return false
	var existing: Dictionary = _unit_local_effects_by_identity.get(identity, {})
	var stacks: int = 1
	if StringName(profile.stacking_policy) == StatusEffectProfile.STACKING_POLICY_STACK_LIMITED:
		stacks = mini(int(existing.get("stacks", 0)) + 1, profile.stack_limit)
	_unit_local_effects_by_identity[identity] = {
		"profile": profile,
		"target_id": target_id,
		"started_at_seconds": _elapsed_seconds,
		"stacks": stacks,
	}
	return true


func advance(delta_seconds: float) -> bool:
	if not is_finite(delta_seconds) or delta_seconds < 0.0:
		return false
	_elapsed_seconds += delta_seconds
	_prune_expired_effects()
	return true


func clear_all_effects() -> void:
	_effects_by_id.clear()
	_unit_local_effects_by_identity.clear()


func resolve_target_value(target_id: StringName, stat_id: StringName) -> float:
	_prune_expired_effects()
	var target: Dictionary = _targets_by_id.get(target_id, {})
	var stat_block: UnitStatBlock = target.get("stat_block", null) as UnitStatBlock
	if stat_block == null or not stat_block.is_valid():
		return NAN
	return stat_block.resolve_value_with_stat_modifier_specs(stat_id, get_active_modifier_specs(target_id))


func get_active_modifier_specs(target_id: StringName) -> Array[StatModifierSpec]:
	_prune_expired_effects()
	if not _targets_by_id.has(target_id):
		return []
	return _get_active_modifier_specs(target_id)


func get_target_effect_state(target_id: StringName, effect_id: StringName) -> EffectState:
	_prune_expired_effects()
	var record: Dictionary = _get_effect_record(target_id, effect_id)
	if record.is_empty():
		return EffectState.NONE
	var profile: StatusEffectProfile = record.get("profile", null) as StatusEffectProfile
	if profile == null:
		return EffectState.NONE
	var elapsed_since_start: float = _elapsed_seconds - float(record.get("started_at_seconds", 0.0))
	return EffectState.PENDING if elapsed_since_start < profile.activation_delay_seconds else EffectState.ACTIVE


func get_global_effect_state(effect_id: StringName) -> EffectState:
	_prune_expired_effects()
	var record: Dictionary = _effects_by_id.get(effect_id, {})
	var profile: StatusEffectProfile = record.get("profile", null) as StatusEffectProfile
	if profile == null:
		return EffectState.NONE
	return _get_record_state(profile, float(record.get("started_at_seconds", 0.0)))


func get_global_effect_remaining_seconds(effect_id: StringName) -> float:
	_prune_expired_effects()
	var record: Dictionary = _effects_by_id.get(effect_id, {})
	var profile: StatusEffectProfile = record.get("profile", null) as StatusEffectProfile
	if profile == null:
		return 0.0
	var elapsed_since_start: float = _elapsed_seconds - float(record.get("started_at_seconds", 0.0))
	return maxf(profile.activation_delay_seconds + profile.active_duration_seconds - elapsed_since_start, 0.0)


func has_global_effect(effect_id: StringName) -> bool:
	return get_global_effect_state(effect_id) != EffectState.NONE


func get_target_effect_remaining_seconds(target_id: StringName, effect_id: StringName) -> float:
	_prune_expired_effects()
	var record: Dictionary = _get_effect_record(target_id, effect_id)
	if record.is_empty():
		return 0.0
	var profile: StatusEffectProfile = record.get("profile", null) as StatusEffectProfile
	if profile == null:
		return 0.0
	var elapsed_since_start: float = _elapsed_seconds - float(record.get("started_at_seconds", 0.0))
	return maxf(profile.activation_delay_seconds + profile.active_duration_seconds - elapsed_since_start, 0.0)


func get_target_effect_identity(target_id: StringName, effect_id: StringName) -> StringName:
	var record: Dictionary = _get_effect_record(target_id, effect_id)
	var profile: StatusEffectProfile = record.get("profile", null) as StatusEffectProfile
	if profile == null or not _targets_by_id.has(target_id):
		return &""
	return profile.get_runtime_identity(target_id)


func get_target_effect_source_id(target_id: StringName, effect_id: StringName) -> StringName:
	var record: Dictionary = _get_effect_record(target_id, effect_id)
	if record.is_empty():
		return &""
	var profile: StatusEffectProfile = record.get("profile", null) as StatusEffectProfile
	return profile.source_id if profile != null else &""


func get_registered_target_count() -> int:
	return _targets_by_id.size()


func get_registered_effect_count() -> int:
	_prune_expired_effects()
	return _effects_by_id.size() + _unit_local_effects_by_identity.size()


func has_registered_target(target_id: StringName) -> bool:
	return _targets_by_id.has(target_id)


func get_registered_target_category(target_id: StringName) -> StringName:
	var target: Dictionary = _targets_by_id.get(target_id, {})
	return StringName(target.get("category", &""))


func get_elapsed_seconds() -> float:
	return _elapsed_seconds


func _get_active_modifier_specs(target_id: StringName) -> Array[StatModifierSpec]:
	var target: Dictionary = _targets_by_id.get(target_id, {})
	var target_category: StringName = StringName(target.get("category", &""))
	var active_specs: Array[StatModifierSpec] = []
	for effect_id: StringName in _effects_by_id:
		if get_target_effect_state(target_id, effect_id) != EffectState.ACTIVE:
			continue
		var record: Dictionary = _effects_by_id[effect_id]
		var profile: StatusEffectProfile = record.get("profile", null) as StatusEffectProfile
		if profile == null or not profile.targets_category(target_category):
			continue
		var stacks: int = int(record.get("stacks", 0))
		for _stack_index: int in range(stacks):
			active_specs.append_array(profile.modifier_specs)
	for identity: StringName in _unit_local_effects_by_identity:
		var local_record: Dictionary = _unit_local_effects_by_identity[identity]
		if StringName(local_record.get("target_id", &"")) != target_id:
			continue
		var local_profile: StatusEffectProfile = local_record.get("profile", null) as StatusEffectProfile
		var local_started_at_seconds: float = float(local_record.get("started_at_seconds", 0.0))
		if local_profile == null or _get_record_state(local_profile, local_started_at_seconds) != EffectState.ACTIVE:
			continue
		for _stack_index: int in range(int(local_record.get("stacks", 0))):
			active_specs.append_array(local_profile.modifier_specs)
	return active_specs


func _target_matches_effect(target_id: StringName, effect_id: StringName) -> bool:
	var target: Dictionary = _targets_by_id.get(target_id, {})
	var record: Dictionary = _effects_by_id.get(effect_id, {})
	var profile: StatusEffectProfile = record.get("profile", null) as StatusEffectProfile
	if target.is_empty() or profile == null:
		return false
	var target_category: StringName = StringName(target.get("category", &""))
	return profile.targets_category(target_category)


func _get_effect_record(target_id: StringName, effect_id: StringName) -> Dictionary:
	if _target_matches_effect(target_id, effect_id):
		return _effects_by_id.get(effect_id, {})
	var identity: StringName = StringName("%s::%s" % [target_id, effect_id])
	var local_record: Dictionary = _unit_local_effects_by_identity.get(identity, {})
	return local_record if StringName(local_record.get("target_id", &"")) == target_id else {}


func _get_record_state(profile: StatusEffectProfile, started_at_seconds: float) -> EffectState:
	if profile == null:
		return EffectState.NONE
	return EffectState.PENDING if _elapsed_seconds - started_at_seconds < profile.activation_delay_seconds else EffectState.ACTIVE


func _prune_expired_effects() -> void:
	var effect_ids_to_remove: Array[StringName] = []
	for effect_id: StringName in _effects_by_id:
		var record: Dictionary = _effects_by_id[effect_id]
		var profile: StatusEffectProfile = record.get("profile", null) as StatusEffectProfile
		var started_at_seconds: float = float(record.get("started_at_seconds", 0.0))
		if profile == null or _elapsed_seconds - started_at_seconds >= profile.activation_delay_seconds + profile.active_duration_seconds:
			effect_ids_to_remove.append(effect_id)
	for effect_id: StringName in effect_ids_to_remove:
		_effects_by_id.erase(effect_id)
	var local_identities_to_remove: Array[StringName] = []
	for identity: StringName in _unit_local_effects_by_identity:
		var local_record: Dictionary = _unit_local_effects_by_identity[identity]
		var local_profile: StatusEffectProfile = local_record.get("profile", null) as StatusEffectProfile
		var local_started_at_seconds: float = float(local_record.get("started_at_seconds", 0.0))
		if local_profile == null or _elapsed_seconds - local_started_at_seconds >= local_profile.activation_delay_seconds + local_profile.active_duration_seconds:
			local_identities_to_remove.append(identity)
	for identity: StringName in local_identities_to_remove:
		_unit_local_effects_by_identity.erase(identity)

