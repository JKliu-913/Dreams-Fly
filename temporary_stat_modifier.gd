class_name TemporaryStatModifier
extends RunModifier

## One unit-local temporary stat effect. B2 supports replacement, expiry, and
## explicit run-lifecycle clearing; stacks and cross-unit effects are excluded.

const CLEAR_REASON_HERO_DEATH: StringName = &"hero_death"
const CLEAR_REASON_RUN_RESTART: StringName = &"run_restart"
const CLEAR_REASON_VICTORY: StringName = &"victory"
const CLEAR_REASON_DEFEAT: StringName = &"defeat"
const CLEAR_REASON_SCENE_UNLOAD: StringName = &"scene_unload"
const SUPPORTED_CLEAR_REASONS: Array[StringName] = [
	CLEAR_REASON_HERO_DEATH,
	CLEAR_REASON_RUN_RESTART,
	CLEAR_REASON_VICTORY,
	CLEAR_REASON_DEFEAT,
	CLEAR_REASON_SCENE_UNLOAD,
]

@export_enum("max_health", "attack_damage", "attack_interval_seconds", "attack_range_px", "move_speed_px_per_second", "cooldown_duration_seconds") var target_stat_id: String = String(SharedStatDefinition.STAT_ATTACK_INTERVAL)
@export_range(-100000.0, 100000.0, 0.0001) var additive_value: float = 0.0
@export_range(-0.9999, 100.0, 0.0001) var percentage_delta: float = 0.0
@export_range(0.0, 3600.0, 0.0001) var activation_delay_seconds: float = 0.0
@export_range(0.0001, 3600.0, 0.0001) var active_duration_seconds: float = 1.0
@export var clear_on_reasons: Array[StringName] = [
	CLEAR_REASON_HERO_DEATH,
	CLEAR_REASON_RUN_RESTART,
	CLEAR_REASON_VICTORY,
	CLEAR_REASON_DEFEAT,
	CLEAR_REASON_SCENE_UNLOAD,
]


func is_valid() -> bool:
	if (
		not has_valid_run_contract()
		or not StringName(target_stat_id) in SharedStatDefinition.SUPPORTED_STAT_IDS
		or not is_finite(additive_value)
		or not is_finite(percentage_delta)
		or percentage_delta <= -1.0
		or not is_finite(activation_delay_seconds)
		or activation_delay_seconds < 0.0
		or not is_finite(active_duration_seconds)
		or active_duration_seconds <= 0.0
		or is_zero_approx(additive_value) and is_zero_approx(percentage_delta)
		or clear_on_reasons.size() != SUPPORTED_CLEAR_REASONS.size()
	):
		return false
	var seen_reasons: Dictionary = {}
	for clear_reason: StringName in clear_on_reasons:
		if not clear_reason in SUPPORTED_CLEAR_REASONS or seen_reasons.has(clear_reason):
			return false
		seen_reasons[clear_reason] = true
	return seen_reasons.size() == SUPPORTED_CLEAR_REASONS.size()

