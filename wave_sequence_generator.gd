class_name WaveSequenceGenerator
extends RefCounted

const WaveDefinitionType = preload("res://wave_definition.gd")
const WaveSpawnGroupType = preload("res://wave_spawn_group.gd")
const RESOLUTION_DEATH: StringName = &"death"
const RESOLUTION_LEAKED: StringName = &"leaked"

## Isolated wave scheduler used before Demo integration. It emits immutable
## schedule records and tracks spawned-instance resolution without owning combat.

var _definition: WaveDefinitionType
var _events: Array[Dictionary] = []
var _next_event_index: int = 0
var _spawned_instances: Dictionary = {}
var _resolved_instances: Dictionary = {}


func configure(definition: WaveDefinitionType) -> bool:
	_reset()
	if definition == null or not definition.is_valid():
		return false
	_definition = definition
	_events = _build_schedule(definition)
	if _events.size() != definition.get_total_enemy_count():
		_reset()
		return false
	return true


func poll(elapsed_s: float) -> Array[Dictionary]:
	var emitted: Array[Dictionary] = []
	while _next_event_index < _events.size():
		var event: Dictionary = _events[_next_event_index]
		if float(event.get("timestamp", INF)) > elapsed_s + 0.000001:
			break
		var instance_key: StringName = StringName("wave_%d_spawn_%d" % [int(event.get("wave_number", 0)), int(event.get("spawn_index", -1))])
		var emitted_event: Dictionary = event.duplicate(true)
		emitted_event["instance_key"] = instance_key
		_spawned_instances[instance_key] = true
		emitted.append(emitted_event)
		_next_event_index += 1
	return emitted


func mark_resolved(instance_key: StringName, resolution_kind: StringName) -> bool:
	if resolution_kind != RESOLUTION_DEATH and resolution_kind != RESOLUTION_LEAKED:
		return false
	if instance_key.is_empty() or not _spawned_instances.has(instance_key) or _resolved_instances.has(instance_key):
		return false
	_resolved_instances[instance_key] = resolution_kind
	return true


func has_emitted_all() -> bool:
	return not _events.is_empty() and _next_event_index == _events.size()


func is_complete() -> bool:
	return has_emitted_all() and _resolved_instances.size() == _events.size()


func get_total_event_count() -> int:
	return _events.size()


func get_emitted_count() -> int:
	return _next_event_index


func get_resolved_count() -> int:
	return _resolved_instances.size()


func get_schedule() -> Array[Dictionary]:
	return _events.duplicate(true)


func _build_schedule(definition: WaveDefinitionType) -> Array[Dictionary]:
	var schedule: Array[Dictionary] = []
	var previous_group_last_time: float = 0.0
	var global_spawn_index: int = 0
	for group_index: int in range(definition.spawn_groups.size()):
		var group: WaveSpawnGroupType = definition.spawn_groups[group_index]
		var first_spawn_time: float = 0.0 if group_index == 0 else previous_group_last_time + group.group_delay_s
		for group_spawn_index: int in range(group.count):
			var timestamp: float = first_spawn_time + float(group_spawn_index) * group.spawn_interval_s
			schedule.append({
				"wave_number": definition.wave_number,
				"group_index": group_index,
				"enemy_id": group.enemy_profile.enemy_id,
				"spawn_index": global_spawn_index,
				"group_spawn_index": group_spawn_index,
				"timestamp": timestamp,
			})
			global_spawn_index += 1
		previous_group_last_time = first_spawn_time + float(group.count - 1) * group.spawn_interval_s
	return schedule


func _reset() -> void:
	_definition = null
	_events.clear()
	_next_event_index = 0
	_spawned_instances.clear()
	_resolved_instances.clear()

