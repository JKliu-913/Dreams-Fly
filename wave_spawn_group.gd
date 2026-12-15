class_name WaveSpawnGroup
extends Resource

## One ordered enemy group inside a wave. The delay belongs to this group's
## first spawn; the interval exists only between adjacent members of the group.

@export var enemy_profile: EnemyProfile
@export_range(1, 999, 1) var count: int = 1
@export_range(0.0, 60.0, 0.01) var spawn_interval_s: float = 1.0
@export_range(0.0, 60.0, 0.01) var group_delay_s: float = 0.0


func is_valid() -> bool:
	return enemy_profile != null \
		and enemy_profile.is_valid() \
		and count > 0 \
		and spawn_interval_s >= 0.0 \
		and group_delay_s >= 0.0

