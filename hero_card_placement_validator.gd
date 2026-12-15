class_name HeroCardPlacementValidator
extends RefCounted

## Hero-card road-anchor validation only. This class deliberately has no
## dependency on TowerPlacementValidator or tower blocker rules.

const REASON_ALLOWED: StringName = &"allowed"
const REASON_OUTSIDE_ROAD_CORE: StringName = &"outside_road_core"
const REASON_PATH_UNAVAILABLE: StringName = &"path_unavailable"

var _path: Path2D
var _road_core_width_px: float = 104.0


func _init(path: Path2D = null, road_core_width_px: float = 104.0) -> void:
	configure(path, road_core_width_px)


func configure(path: Path2D, road_core_width_px: float = 104.0) -> void:
	_path = path
	_road_core_width_px = maxf(road_core_width_px, 0.0)


func validate_world_position(world_position: Vector2) -> HeroCardPlacementResult:
	if not is_configured():
		return HeroCardPlacementResult.new(false, REASON_PATH_UNAVAILABLE, world_position)
	var local_request: Vector2 = _path.to_local(world_position)
	var local_anchor: Vector2 = _path.curve.get_closest_point(local_request)
	var path_progress: float = _path.curve.get_closest_offset(local_anchor)
	var anchor_world: Vector2 = _path.to_global(_path.curve.sample_baked(path_progress))
	var distance_px: float = world_position.distance_to(anchor_world)
	var allowed: bool = distance_px <= get_road_core_half_width_px() + 0.001
	return HeroCardPlacementResult.new(
		allowed,
		REASON_ALLOWED if allowed else REASON_OUTSIDE_ROAD_CORE,
		world_position,
		anchor_world,
		path_progress,
		distance_px
	)


func is_configured() -> bool:
	return _path != null and is_instance_valid(_path) and _path.curve != null and _path.curve.get_baked_length() > 0.0 and _road_core_width_px > 0.0


func get_path() -> Path2D:
	return _path


func get_road_core_width_px() -> float:
	return _road_core_width_px


func get_road_core_half_width_px() -> float:
	return _road_core_width_px * 0.5

