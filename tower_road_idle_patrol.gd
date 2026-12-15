class_name TowerRoadIdlePatrol
extends RefCounted

## Per-tower idle look points sampled from the formal ordered Path2D.
## This owns no gameplay state and never creates or mutates a path.

const DEFAULT_DWELL_SECONDS: float = 1.0
const SAMPLE_DISTANCES_PX: Array = [104.0, 156.0, 208.0]

var _path: Path2D
var _direction_resolver: Callable
var _dwell_seconds: float = DEFAULT_DWELL_SECONDS
var _dwell_elapsed_seconds: float = 0.0
var _observation_index: int = 0
var _started: bool = false
var _last_sample_distance_px: float = 0.0


func configure(path: Path2D, direction_resolver: Callable, dwell_seconds: float = DEFAULT_DWELL_SECONDS) -> bool:
	_path = path
	_direction_resolver = direction_resolver
	_dwell_seconds = maxf(dwell_seconds, 0.01)
	reset()
	return is_configured()


func is_configured() -> bool:
	return _path != null and is_instance_valid(_path) and _path.curve != null and _path.curve.get_baked_length() > 0.0 and _direction_resolver.is_valid()


func reset() -> void:
	_dwell_elapsed_seconds = 0.0
	_observation_index = 0
	_started = false
	_last_sample_distance_px = 0.0


func begin(origin_world: Vector2) -> Vector2:
	reset()
	if not is_configured():
		return Vector2.INF
	_started = true
	return _observation_world_position(origin_world, _observation_index)


func target_lost(origin_world: Vector2) -> Vector2:
	reset()
	return _nearest_curve_world_position(origin_world)


func tick_idle(delta: float, origin_world: Vector2) -> Vector2:
	if not is_configured():
		return Vector2.INF
	_dwell_elapsed_seconds += maxf(delta, 0.0)
	if not _started:
		if _dwell_elapsed_seconds + 0.0001 < _dwell_seconds:
			return Vector2.INF
		_started = true
		_dwell_elapsed_seconds = 0.0
		return _observation_world_position(origin_world, _observation_index)
	if _dwell_elapsed_seconds + 0.0001 < _dwell_seconds:
		return Vector2.INF
	_dwell_elapsed_seconds = 0.0
	_observation_index = 1 - _observation_index
	return _observation_world_position(origin_world, _observation_index)


func get_dwell_seconds() -> float:
	return _dwell_seconds


func get_last_sample_distance_px() -> float:
	return _last_sample_distance_px


func get_observation_index() -> int:
	return _observation_index


func get_dwell_elapsed_seconds() -> float:
	return _dwell_elapsed_seconds


func get_current_observation_world_position(origin_world: Vector2) -> Vector2:
	if not is_configured() or not _started:
		return Vector2.INF
	return _observation_world_position(origin_world, _observation_index)


func _observation_world_position(origin_world: Vector2, observation_index: int) -> Vector2:
	var pair: Dictionary = _select_observation_pair(origin_world)
	if pair.is_empty():
		return Vector2.INF
	return pair[&"forward"] as Vector2 if observation_index == 0 else pair[&"backward"] as Vector2


func _select_observation_pair(origin_world: Vector2) -> Dictionary:
	if not is_configured() or not origin_world.is_finite():
		return {}
	var closest_offset: float = _closest_curve_offset(origin_world)
	var curve_length: float = _path.curve.get_baked_length()
	var fallback_pair: Dictionary = {}
	for raw_distance: Variant in SAMPLE_DISTANCES_PX:
		var distance_px: float = float(raw_distance)
		var backward: Vector2 = _sample_world(clampf(closest_offset - distance_px, 0.0, curve_length))
		var forward: Vector2 = _sample_world(clampf(closest_offset + distance_px, 0.0, curve_length))
		if backward == Vector2.INF or forward == Vector2.INF:
			continue
		var pair: Dictionary = {&"backward": backward, &"forward": forward, &"distance": distance_px}
		if fallback_pair.is_empty():
			fallback_pair = pair
		var backward_direction: StringName = StringName(_direction_resolver.call(backward))
		var forward_direction: StringName = StringName(_direction_resolver.call(forward))
		if not backward_direction.is_empty() and not forward_direction.is_empty() and backward_direction != forward_direction:
			_last_sample_distance_px = distance_px
			return pair
	if not fallback_pair.is_empty():
		_last_sample_distance_px = float(fallback_pair[&"distance"])
	return fallback_pair


func _closest_curve_offset(origin_world: Vector2) -> float:
	return _path.curve.get_closest_offset(_path.to_local(origin_world))


func _nearest_curve_world_position(origin_world: Vector2) -> Vector2:
	if not is_configured() or not origin_world.is_finite():
		return Vector2.INF
	return _sample_world(_closest_curve_offset(origin_world))


func _sample_world(offset: float) -> Vector2:
	return _path.to_global(_path.curve.sample_baked(offset))

