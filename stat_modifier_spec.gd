class_name StatModifierSpec
extends Resource

## One status-effect contribution to a SharedStat. Identity, lifecycle, and
## feedback remain owned by StatusEffectProfile.

@export_enum("max_health", "attack_damage", "attack_interval_seconds", "attack_range_px", "move_speed_px_per_second", "cooldown_duration_seconds") var stat_id: String = String(SharedStatDefinition.STAT_ATTACK_INTERVAL)
@export_range(-100000.0, 100000.0, 0.0001) var additive_value: float = 0.0
@export_range(-0.9999, 100.0, 0.0001) var percentage_delta: float = 0.0


func is_valid() -> bool:
	return (
		StringName(stat_id) in SharedStatDefinition.SUPPORTED_STAT_IDS
		and is_finite(additive_value)
		and is_finite(percentage_delta)
		and percentage_delta > -1.0
		and (not is_zero_approx(additive_value) or not is_zero_approx(percentage_delta))
	)

