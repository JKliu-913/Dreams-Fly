class_name TemporaryModifierRuntime
extends RefCounted

## Isolated unit-local runtime state for B2 temporary modifiers. Formal Demo
## lifecycle owners will call this contract in a later integration batch.

enum EffectState {
	NONE,
	PENDING,
	ACTIVE,
}

var _unit_stat_block: UnitStatBlock
var _elapsed_seconds: float = 0.0
var _effects_by_source: Dictionary[StringName, Dictionary] = {}


func configure(unit_stat_block: UnitStatBlock) -> bool:
	if unit_stat_block == null or not unit_stat_block.is_valid():
		_unit_stat_block = null
		_effects_by_source.clear()
		_elapsed_seconds = 0.0
		return false
	_unit_stat_block = unit_stat_block
	_effects_by_source.clear()
	_elapsed_seconds = 0.0
	return true


func trigger(modifier: TemporaryStatModifier) -> bool:
	if _unit_stat_block == null or not _unit_stat_block.is_valid() or modifier == null or not modifier.is_valid():
		return false
	if _find_definition(StringName(modifier.target_stat_id)) == null:
		return false
	for existing_source_id: StringName in _effects_by_source.keys():
		if existing_source_id == modifier.source_id:
			continue
		var existing_modifier: TemporaryStatModifier = _effects_by_source[existing_source_id].get("modifier", null) as TemporaryStatModifier
		if existing_modifier != null and StringName(existing_modifier.target_stat_id) == StringName(modifier.target_stat_id):
			return false
	_effects_by_source[modifier.source_id] = {
		"modifier": modifier,
		"triggered_at_seconds": _elapsed_seconds,
	}
	return true


func advance(delta_seconds: float) -> bool:
	if not is_finite(delta_seconds) or delta_seconds < 0.0:
		return false
	_elapsed_seconds += delta_seconds
	_prune_expired()
	return true


func clear_for_reason(clear_reason: StringName) -> bool:
	if not clear_reason in TemporaryStatModifier.SUPPORTED_CLEAR_REASONS:
		return false
	var sources_to_remove: Array[StringName] = []
	for source_id: StringName in _effects_by_source.keys():
		var modifier: TemporaryStatModifier = _effects_by_source[source_id].get("modifier", null) as TemporaryStatModifier
		if modifier != null and clear_reason in modifier.clear_on_reasons:
			sources_to_remove.append(source_id)
	for source_id: StringName in sources_to_remove:
		_effects_by_source.erase(source_id)
	return true


func resolve_value(stat_id: StringName) -> float:
	return resolve_value_with_stat_modifier_specs(stat_id, [])


func resolve_value_with_stat_modifier_specs(stat_id: StringName, additional_specs: Array[StatModifierSpec]) -> float:
	if _unit_stat_block == null or not _unit_stat_block.is_valid():
		return NAN
	var definition: SharedStatDefinition = _find_definition(stat_id)
	if definition == null:
		return NAN
	var combined_specs: Array[StatModifierSpec] = additional_specs.duplicate()
	for modifier_spec: StatModifierSpec in combined_specs:
		if modifier_spec == null or not modifier_spec.is_valid():
			return NAN
	var modifier: TemporaryStatModifier = _find_active_modifier(stat_id)
	if modifier != null:
		var temporary_spec: StatModifierSpec = StatModifierSpec.new()
		temporary_spec.stat_id = modifier.target_stat_id
		temporary_spec.additive_value = modifier.additive_value
		temporary_spec.percentage_delta = modifier.percentage_delta
		if not temporary_spec.is_valid():
			return NAN
		combined_specs.append(temporary_spec)
	return _unit_stat_block.resolve_value_with_stat_modifier_specs(stat_id, combined_specs)


func get_effect_state(source_id: StringName) -> EffectState:
	_prune_expired()
	if not _effects_by_source.has(source_id):
		return EffectState.NONE
	var record: Dictionary = _effects_by_source[source_id]
	var modifier: TemporaryStatModifier = record.get("modifier", null) as TemporaryStatModifier
	var triggered_at_seconds: float = float(record.get("triggered_at_seconds", 0.0))
	if modifier == null:
		return EffectState.NONE
	var elapsed_since_trigger: float = _elapsed_seconds - triggered_at_seconds
	return EffectState.PENDING if elapsed_since_trigger < modifier.activation_delay_seconds else EffectState.ACTIVE


func get_effect_remaining_seconds(source_id: StringName) -> float:
	_prune_expired()
	if not _effects_by_source.has(source_id):
		return 0.0
	var record: Dictionary = _effects_by_source[source_id]
	var modifier: TemporaryStatModifier = record.get("modifier", null) as TemporaryStatModifier
	if modifier == null:
		return 0.0
	var triggered_at_seconds: float = float(record.get("triggered_at_seconds", 0.0))
	var total_duration: float = modifier.activation_delay_seconds + modifier.active_duration_seconds
	return maxf(total_duration - (_elapsed_seconds - triggered_at_seconds), 0.0)


func get_effect_count() -> int:
	_prune_expired()
	return _effects_by_source.size()


func get_elapsed_seconds() -> float:
	return _elapsed_seconds


func _find_definition(stat_id: StringName) -> SharedStatDefinition:
	if _unit_stat_block == null:
		return null
	for definition: SharedStatDefinition in _unit_stat_block.stat_definitions:
		if definition != null and StringName(definition.stat_id) == stat_id:
			return definition
	return null


func _find_active_modifier(stat_id: StringName) -> TemporaryStatModifier:
	_prune_expired()
	for source_id: StringName in _effects_by_source.keys():
		var record: Dictionary = _effects_by_source[source_id]
		var modifier: TemporaryStatModifier = record.get("modifier", null) as TemporaryStatModifier
		if modifier == null or StringName(modifier.target_stat_id) != stat_id:
			continue
		if get_effect_state(source_id) == EffectState.ACTIVE:
			return modifier
	return null


func _prune_expired() -> void:
	var sources_to_remove: Array[StringName] = []
	for source_id: StringName in _effects_by_source.keys():
		var record: Dictionary = _effects_by_source[source_id]
		var modifier: TemporaryStatModifier = record.get("modifier", null) as TemporaryStatModifier
		var triggered_at_seconds: float = float(record.get("triggered_at_seconds", 0.0))
		if modifier == null or _elapsed_seconds - triggered_at_seconds >= modifier.activation_delay_seconds + modifier.active_duration_seconds:
			sources_to_remove.append(source_id)
	for source_id: StringName in sources_to_remove:
		_effects_by_source.erase(source_id)

