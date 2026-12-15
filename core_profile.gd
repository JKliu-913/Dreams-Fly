class_name CoreProfile
extends Resource

## Ch01 core-only shared-stat owner. Runtime current armor belongs to the run,
## never to this static Resource.

@export_enum("test_value", "balance_candidate", "balanced_baseline") var numeric_status: String = String(SharedStatDefinition.NUMERIC_STATUS_TEST_VALUE)
@export var core_id: StringName = &"ch01_lotus_core"
@export var shared_stat_block: UnitStatBlock


func is_valid() -> bool:
	return (
		StringName(numeric_status) in SharedStatDefinition.SUPPORTED_NUMERIC_STATUSES
		and not core_id.is_empty()
		and shared_stat_block != null
		and shared_stat_block.is_valid()
		and get_effective_max_health() > 0
		and get_effective_armor_max() >= 0
	)


func get_effective_max_health() -> int:
	return _resolved_positive_integer(SharedStatDefinition.STAT_MAX_HEALTH)


func get_effective_armor_max() -> int:
	var value: float = _resolve_shared_stat(SharedStatDefinition.STAT_ARMOR_MAX)
	if not is_finite(value) or value < 0.0 or not is_equal_approx(value, roundf(value)):
		return -1
	return roundi(value)


func _resolved_positive_integer(stat_id: StringName) -> int:
	var value: float = _resolve_shared_stat(stat_id)
	if not is_finite(value) or value <= 0.0 or not is_equal_approx(value, roundf(value)):
		return 0
	return roundi(value)


func _resolve_shared_stat(stat_id: StringName) -> float:
	if shared_stat_block == null or not shared_stat_block.is_valid():
		return NAN
	return shared_stat_block.resolve_value(stat_id)

