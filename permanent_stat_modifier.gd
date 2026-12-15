class_name PermanentStatModifier
extends Resource

## One permanent, unit-local stat effect. Duration, stacks, and multi-source
## composition intentionally remain outside the B1 contract.

@export_enum("test_value", "balance_candidate", "balanced_baseline") var numeric_status: String = String(SharedStatDefinition.NUMERIC_STATUS_TEST_VALUE)
@export var source_id: StringName = &""
@export_enum("max_health", "attack_damage", "attack_interval_seconds", "attack_range_px", "move_speed_px_per_second", "cooldown_duration_seconds") var stat_id: String = String(SharedStatDefinition.STAT_MAX_HEALTH)
@export_range(-100000.0, 100000.0, 0.0001) var additive_value: float = 0.0
@export_range(-0.9999, 100.0, 0.0001) var percentage_delta: float = 0.0


func is_valid() -> bool:
	if (
		not StringName(numeric_status) in SharedStatDefinition.SUPPORTED_NUMERIC_STATUSES
		or source_id.is_empty()
		or not StringName(stat_id) in SharedStatDefinition.SUPPORTED_STAT_IDS
		or not is_finite(additive_value)
		or not is_finite(percentage_delta)
		or percentage_delta <= -1.0
	):
		return false
	return not is_zero_approx(additive_value) or not is_zero_approx(percentage_delta)

