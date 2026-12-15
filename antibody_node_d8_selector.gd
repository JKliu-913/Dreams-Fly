class_name AntibodyNodeD8Selector
extends RefCounted

const DEFAULT_HYSTERESIS_DEGREES: float = 3.0

var _directions: Array[StringName] = []
var _hysteresis_radians: float = deg_to_rad(DEFAULT_HYSTERESIS_DEGREES)
var _current_direction: StringName = &""
var _switch_count: int = 0


func configure(direction_names: Array[StringName], hysteresis_degrees: float = DEFAULT_HYSTERESIS_DEGREES) -> bool:
	if direction_names.size() != 8:
		return false
	var unique_names: Dictionary = {}
	for direction_name: StringName in direction_names:
		if direction_name.is_empty() or unique_names.has(direction_name):
			return false
		unique_names[direction_name] = true
	_directions = direction_names.duplicate()
	_hysteresis_radians = deg_to_rad(maxf(hysteresis_degrees, 0.0))
	reset()
	return true


func reset(initial_direction: StringName = &"") -> void:
	_current_direction = initial_direction if _directions.has(initial_direction) else &""
	_switch_count = 0


func select_direction(target_vector: Vector2, bypass_hysteresis: bool = false) -> StringName:
	if _directions.size() != 8 or target_vector.is_zero_approx():
		return _current_direction
	var target_angle: float = atan2(target_vector.y, target_vector.x)
	var candidate_index: int = _nearest_index(target_angle)
	var candidate: StringName = _directions[candidate_index]
	if _current_direction.is_empty() or bypass_hysteresis:
		_set_current(candidate)
		return _current_direction
	if candidate == _current_direction:
		return _current_direction
	var current_index: int = _directions.find(_current_direction)
	if current_index < 0:
		_set_current(candidate)
		return _current_direction
	var sector_radians: float = TAU / float(_directions.size())
	var current_center_angle: float = -PI * 0.5 + float(current_index) * sector_radians
	var distance_from_current_center: float = absf(wrapf(target_angle - current_center_angle, -PI, PI))
	if distance_from_current_center >= sector_radians * 0.5 + _hysteresis_radians:
		_set_current(candidate)
	return _current_direction


func nearest_direction_without_hysteresis(target_vector: Vector2) -> StringName:
	if _directions.size() != 8 or target_vector.is_zero_approx():
		return &""
	return _directions[_nearest_index(atan2(target_vector.y, target_vector.x))]


func get_current_direction() -> StringName:
	return _current_direction


func get_switch_count() -> int:
	return _switch_count


func get_hysteresis_degrees() -> float:
	return rad_to_deg(_hysteresis_radians)


func get_directions() -> Array[StringName]:
	return _directions.duplicate()


func _nearest_index(target_angle: float) -> int:
	var sector_radians: float = TAU / float(_directions.size())
	return posmod(roundi((target_angle + PI * 0.5) / sector_radians), _directions.size())


func _set_current(direction_name: StringName) -> void:
	if not _current_direction.is_empty() and direction_name != _current_direction:
		_switch_count += 1
	_current_direction = direction_name

