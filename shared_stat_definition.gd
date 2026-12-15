class_name SharedStatDefinition
extends Resource

## One unit-local base value and clamp contract for a shared stat kind.

const NUMERIC_STATUS_TEST_VALUE: StringName = &"test_value"
const NUMERIC_STATUS_BALANCE_CANDIDATE: StringName = &"balance_candidate"
const NUMERIC_STATUS_BALANCED_BASELINE: StringName = &"balanced_baseline"
const STAT_MAX_HEALTH: StringName = &"max_health"
const STAT_ATTACK_DAMAGE: StringName = &"attack_damage"
const STAT_ATTACK_INTERVAL: StringName = &"attack_interval_seconds"
const STAT_ATTACK_RANGE: StringName = &"attack_range_px"
const STAT_MOVE_SPEED: StringName = &"move_speed_px_per_second"
const STAT_COOLDOWN_DURATION: StringName = &"cooldown_duration_seconds"
const STAT_ARMOR_MAX: StringName = &"armor_max"

const SUPPORTED_STAT_IDS: Array[StringName] = [
	STAT_MAX_HEALTH,
	STAT_ATTACK_DAMAGE,
	STAT_ATTACK_INTERVAL,
	STAT_ATTACK_RANGE,
	STAT_MOVE_SPEED,
	STAT_COOLDOWN_DURATION,
	STAT_ARMOR_MAX,
]

const SUPPORTED_NUMERIC_STATUSES: Array[StringName] = [
	NUMERIC_STATUS_TEST_VALUE,
	NUMERIC_STATUS_BALANCE_CANDIDATE,
	NUMERIC_STATUS_BALANCED_BASELINE,
]

@export_enum("test_value", "balance_candidate", "balanced_baseline") var numeric_status: String = String(NUMERIC_STATUS_TEST_VALUE)
@export_enum("max_health", "attack_damage", "attack_interval_seconds", "attack_range_px", "move_speed_px_per_second", "cooldown_duration_seconds", "armor_max") var stat_id: String = String(STAT_MAX_HEALTH)
@export_range(0.0, 100000.0, 0.0001) var base_value: float = 1.0
@export_range(0.0, 100000.0, 0.0001) var clamp_minimum: float = 0.0
@export_range(0.0001, 100000.0, 0.0001) var clamp_maximum: float = 100000.0


func is_valid() -> bool:
	return (
		StringName(numeric_status) in SUPPORTED_NUMERIC_STATUSES
		and StringName(stat_id) in SUPPORTED_STAT_IDS
		and is_finite(base_value)
		and is_finite(clamp_minimum)
		and is_finite(clamp_maximum)
		and (base_value > 0.0 or StringName(stat_id) == STAT_ARMOR_MAX)
		and clamp_minimum >= 0.0
		and clamp_maximum >= clamp_minimum
		and base_value >= clamp_minimum
		and base_value <= clamp_maximum
	)

