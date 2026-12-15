class_name WaveDefinition
extends Resource

const WaveSpawnGroupType = preload("res://wave_spawn_group.gd")

## Ordered, data-driven Ch01 wave definition. Enemy totals and theoretical
## rewards are always derived from the groups and their EnemyProfile resources.

@export_range(1, 5, 1) var wave_number: int = 1
@export var spawn_groups: Array[WaveSpawnGroupType] = []


func get_total_enemy_count() -> int:
	var total: int = 0
	for group: WaveSpawnGroupType in spawn_groups:
		if group != null:
			total += group.count
	return total


func get_total_kill_reward() -> int:
	var total: int = 0
	for group: WaveSpawnGroupType in spawn_groups:
		if group != null and group.enemy_profile != null:
			total += group.count * group.enemy_profile.kill_reward
	return total


func is_valid() -> bool:
	if wave_number < 1 or wave_number > 5 or spawn_groups.is_empty():
		return false
	for group_index: int in range(spawn_groups.size()):
		var group: WaveSpawnGroupType = spawn_groups[group_index]
		if group == null or not group.is_valid():
			return false
		if group_index == 0 and not is_zero_approx(group.group_delay_s):
			return false
	return true

