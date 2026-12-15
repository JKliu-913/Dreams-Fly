class_name EnemyProfile
extends Resource

## Data contract for ordinary Ch01 enemies. These values are injected into an
## enemy runtime instance; wave composition remains outside this Resource.

@export var enemy_id: StringName = &""
@export var display_name: String = ""
@export var scene: PackedScene
@export_range(0, 999, 1) var kill_reward: int = 0
## D2 run-scoped test_value. This is not EconomyService currency and is only
## read after the unique kill-reward settlement has completed.
@export_range(0, 999, 1) var willpower_reward: int = 1
@export_range(1, 99, 1) var base_damage: int = 1
@export var shared_stat_block: UnitStatBlock
@export var projectile_body_hit_profile: ProjectileBodyHitProfile

## These fields describe only the temporary validation visual source. They do
## not declare asset status, promote art, or alter placement/gameplay rules.
@export_enum("existing_visual_proxy", "non_final_graybox") var visual_state: String = "existing_visual_proxy"
@export var visual_label: String = ""
@export var visual_tint: Color = Color.WHITE
@export_range(0.1, 1.0, 0.01) var visual_scale_multiplier: float = 1.0


func is_valid() -> bool:
	return not enemy_id.is_empty() \
		and not display_name.is_empty() \
		and scene != null \
		and kill_reward >= 0 \
		and willpower_reward >= 0 \
		and base_damage > 0 \
		and shared_stat_block != null \
		and shared_stat_block.is_valid() \
		and get_effective_max_health() > 0 \
		and get_effective_armor_max() >= 0 \
		and get_effective_move_speed_px_s() > 0.0 \
		and get_effective_engaged_attack_damage() > 0 \
		and get_effective_engaged_attack_interval_s() > 0.0 \
		and projectile_body_hit_profile != null \
		and projectile_body_hit_profile.is_valid() \
		and visual_scale_multiplier <= 1.0


func get_effective_max_health() -> int:
	return _resolved_positive_integer(SharedStatDefinition.STAT_MAX_HEALTH)


func get_effective_armor_max() -> int:
	return _resolved_nonnegative_integer(SharedStatDefinition.STAT_ARMOR_MAX)


func get_effective_move_speed_px_s() -> float:
	return _resolved_positive_float(SharedStatDefinition.STAT_MOVE_SPEED)


func get_effective_engaged_attack_damage() -> int:
	return _resolved_positive_integer(SharedStatDefinition.STAT_ATTACK_DAMAGE)


func get_effective_engaged_attack_interval_s() -> float:
	return _resolved_positive_float(SharedStatDefinition.STAT_ATTACK_INTERVAL)


func _resolved_positive_integer(stat_id: StringName) -> int:
	var value: float = _resolve_shared_stat(stat_id)
	if not is_finite(value) or value <= 0.0 or not is_equal_approx(value, roundf(value)):
		return 0
	return roundi(value)


func _resolved_nonnegative_integer(stat_id: StringName) -> int:
	var value: float = _resolve_shared_stat(stat_id)
	if not is_finite(value) or value < 0.0 or not is_equal_approx(value, roundf(value)):
		return -1
	return roundi(value)


func _resolved_positive_float(stat_id: StringName) -> float:
	var value: float = _resolve_shared_stat(stat_id)
	return value if is_finite(value) and value > 0.0 else NAN


func _resolve_shared_stat(stat_id: StringName) -> float:
	if shared_stat_block == null or not shared_stat_block.is_valid():
		return NAN
	return shared_stat_block.resolve_value(stat_id)

