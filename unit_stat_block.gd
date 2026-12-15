class_name UnitStatBlock
extends Resource

## Unit-local shared-stat state. B1 permits one permanent modifier per stat so
## it cannot silently become a multi-source stacking system.

@export var unit_id: StringName = &""
@export var stat_definitions: Array[SharedStatDefinition] = []
@export var permanent_modifiers: Array[PermanentStatModifier] = []


func is_valid() -> bool:
	if unit_id.is_empty() or stat_definitions.is_empty():
		return false
	var seen_stats: Dictionary = {}
	for definition: SharedStatDefinition in stat_definitions:
		if definition == null or not definition.is_valid() or seen_stats.has(definition.stat_id):
			return false
		seen_stats[definition.stat_id] = true
	var seen_sources: Dictionary = {}
	var modified_stats: Dictionary = {}
	for modifier: PermanentStatModifier in permanent_modifiers:
		if modifier == null or not modifier.is_valid() or not seen_stats.has(modifier.stat_id):
			return false
		if seen_sources.has(modifier.source_id) or modified_stats.has(modifier.stat_id):
			return false
		seen_sources[modifier.source_id] = true
		modified_stats[modifier.stat_id] = true
	return true


func resolve_value(stat_id: StringName) -> float:
	return resolve_value_with_stat_modifier_specs(stat_id, [])


func get_definition(stat_id: StringName) -> SharedStatDefinition:
	return _find_definition(stat_id)


func resolve_value_with_stat_modifier_specs(stat_id: StringName, modifier_specs: Array[StatModifierSpec]) -> float:
	if not is_valid():
		return NAN
	var definition: SharedStatDefinition = _find_definition(stat_id)
	if definition == null:
		return NAN
	var additive_value: float = 0.0
	var percentage_delta: float = 0.0
	var modifier: PermanentStatModifier = _find_modifier(stat_id)
	if modifier != null:
		additive_value += modifier.additive_value
		percentage_delta += modifier.percentage_delta
	for modifier_spec: StatModifierSpec in modifier_specs:
		if modifier_spec == null or not modifier_spec.is_valid():
			return NAN
		if StringName(modifier_spec.stat_id) == stat_id:
			additive_value += modifier_spec.additive_value
			percentage_delta += modifier_spec.percentage_delta
	return clampf((definition.base_value + additive_value) * (1.0 + percentage_delta), definition.clamp_minimum, definition.clamp_maximum)


func duplicate_for_unit(new_unit_id: StringName) -> UnitStatBlock:
	var copy: UnitStatBlock = duplicate_deep() as UnitStatBlock
	if copy != null:
		copy.unit_id = new_unit_id
	return copy


func _find_definition(stat_id: StringName) -> SharedStatDefinition:
	for definition: SharedStatDefinition in stat_definitions:
		if definition != null and definition.stat_id == stat_id:
			return definition
	return null


func _find_modifier(stat_id: StringName) -> PermanentStatModifier:
	for modifier: PermanentStatModifier in permanent_modifiers:
		if modifier != null and modifier.stat_id == stat_id:
			return modifier
	return null

