class_name TowerPlacementValidator
extends RefCounted

const REASON_ALLOWED: StringName = &""
const REASON_ROAD: StringName = &"road"
const REASON_BOUNDARY: StringName = &"boundary"
const REASON_VISUAL_CROP: StringName = &"visual_crop"
const REASON_ENTRY: StringName = &"entry"
const REASON_BASE: StringName = &"base"
const REASON_DECOR: StringName = &"decor"
const REASON_PATH_VISUAL_OCCLUSION: StringName = &"path_visual_occlusion"
const REASON_TOWER_OVERLAP: StringName = &"tower_overlap"
const REASON_BASE_PLACEABLE: StringName = &"base_placeable"
const REASON_INVALID_FOOTPRINT_SHAPE: StringName = &"invalid_footprint_shape"
const FOOTPRINT_SHAPE_CIRCLE: StringName = &"circle"
const FOOTPRINT_SHAPE_HORIZONTAL_CAPSULE: StringName = &"horizontal_capsule"
const FOOTPRINT_SHAPE_INVALID: StringName = &"invalid"
const COORDINATE_SPACE_ASSET_LOCAL_PX: String = "asset_local_px"

var canvas_bounds: Rect2 = Rect2()
var path_centerline: PackedVector2Array = PackedVector2Array()
var road_half_width: float = 0.0
var safety_gap: float = 0.0
var path_readability_margin: float = 0.0
var entry_blockers: Array[Vector3] = []
var base_blockers: Array[Vector3] = []
var decor_circle_blockers: Array[Vector3] = []
var decor_rect_blockers: Array[Rect2] = []
var base_placeable_probe: Callable = Callable()


func configure(
	new_canvas_bounds: Rect2,
	new_path_centerline: PackedVector2Array,
	new_road_half_width: float,
	new_safety_gap: float,
	new_entry_blockers: Array[Vector3],
	new_base_blockers: Array[Vector3],
	new_decor_circle_blockers: Array[Vector3],
	new_decor_rect_blockers: Array[Rect2],
	new_path_readability_margin: float = 0.0
) -> void:
	canvas_bounds = new_canvas_bounds
	path_centerline = new_path_centerline
	road_half_width = new_road_half_width
	safety_gap = new_safety_gap
	path_readability_margin = new_path_readability_margin
	entry_blockers = new_entry_blockers.duplicate()
	base_blockers = new_base_blockers.duplicate()
	decor_circle_blockers = new_decor_circle_blockers.duplicate()
	decor_rect_blockers = new_decor_rect_blockers.duplicate()
	base_placeable_probe = Callable()


func set_base_placeable_probe(new_probe: Callable) -> void:
	base_placeable_probe = new_probe


func is_allowed(
	position: Vector2,
	footprint_radius: float,
	visual_bounds_from_anchor: Rect2,
	occlusion_bounds_from_anchor: Rect2 = Rect2(),
	existing_towers: Array[Dictionary] = []
) -> bool:
	return get_rejection_reason(position, footprint_radius, visual_bounds_from_anchor, occlusion_bounds_from_anchor, existing_towers) == REASON_ALLOWED


func is_shape_allowed(
	position: Vector2,
	footprint_shape: Dictionary,
	visual_bounds_from_anchor: Rect2,
	occlusion_bounds_from_anchor: Rect2 = Rect2(),
	existing_towers: Array[Dictionary] = []
) -> bool:
	return get_shape_rejection_reason(position, footprint_shape, visual_bounds_from_anchor, occlusion_bounds_from_anchor, existing_towers) == REASON_ALLOWED


func get_rejection_reason(
	position: Vector2,
	footprint_radius: float,
	visual_bounds_from_anchor: Rect2,
	occlusion_bounds_from_anchor: Rect2 = Rect2(),
	existing_towers: Array[Dictionary] = []
) -> StringName:
	return get_shape_rejection_reason(
		position,
		make_circle_shape(footprint_radius),
		visual_bounds_from_anchor,
		occlusion_bounds_from_anchor,
		existing_towers
	)


func get_shape_rejection_reason(
	position: Vector2,
	footprint_shape: Dictionary,
	visual_bounds_from_anchor: Rect2,
	occlusion_bounds_from_anchor: Rect2 = Rect2(),
	existing_towers: Array[Dictionary] = []
) -> StringName:
	var shape: Dictionary = normalize_footprint_shape(footprint_shape)
	if not is_footprint_shape_valid(shape):
		return REASON_INVALID_FOOTPRINT_SHAPE
	var footprint_bounds: Rect2 = get_shape_bounds(position, shape)
	if not canvas_bounds.encloses(footprint_bounds):
		return REASON_BOUNDARY
	if _shape_intersects_circle_blockers(position, shape, entry_blockers):
		return REASON_ENTRY
	if _shape_intersects_circle_blockers(position, shape, base_blockers):
		return REASON_BASE
	var visual_bounds: Rect2 = Rect2(position + visual_bounds_from_anchor.position, visual_bounds_from_anchor.size)
	if not canvas_bounds.encloses(visual_bounds):
		return REASON_VISUAL_CROP
	if _shape_intersects_circle_blockers(position, shape, decor_circle_blockers):
		return REASON_DECOR
	for blocker: Rect2 in decor_rect_blockers:
		if _shape_intersects_rect(position, shape, blocker):
			return REASON_DECOR
	if _shape_intersects_path_corridor(position, shape, road_half_width + safety_gap):
		return REASON_ROAD
	if not _shape_is_base_placeable(position, shape):
		return REASON_BASE_PLACEABLE
	if occlusion_bounds_from_anchor.has_area():
		var occlusion_bounds: Rect2 = Rect2(position + occlusion_bounds_from_anchor.position, occlusion_bounds_from_anchor.size)
		if rect_intersects_path_corridor(occlusion_bounds, path_centerline, road_half_width + path_readability_margin):
			return REASON_PATH_VISUAL_OCCLUSION
	for tower: Dictionary in existing_towers:
		var tower_position: Vector2 = tower.get("position", Vector2.ZERO) as Vector2
		var tower_shape: Dictionary = _tower_shape_from_record(tower)
		if not is_footprint_shape_valid(tower_shape):
			return REASON_INVALID_FOOTPRINT_SHAPE
		if shapes_overlap(position, shape, tower_position, tower_shape):
			return REASON_TOWER_OVERLAP
	return REASON_ALLOWED


static func make_circle_shape(radius: float) -> Dictionary:
	return {
		"type": FOOTPRINT_SHAPE_CIRCLE,
		"coordinate_space": COORDINATE_SPACE_ASSET_LOCAL_PX,
		"radius": radius,
	}


static func make_horizontal_capsule_shape(segment_start: Vector2, segment_end: Vector2, radius: float) -> Dictionary:
	return {
		"type": FOOTPRINT_SHAPE_HORIZONTAL_CAPSULE,
		"coordinate_space": COORDINATE_SPACE_ASSET_LOCAL_PX,
		"segment_start": segment_start,
		"segment_end": segment_end,
		"radius": radius,
	}


static func normalize_footprint_shape(shape: Dictionary, fallback_radius: float = 0.0) -> Dictionary:
	if shape.has("coordinate_space") and String(shape.get("coordinate_space", "")) != COORDINATE_SPACE_ASSET_LOCAL_PX:
		return _invalid_shape()
	var shape_type: StringName = StringName(shape.get("type", FOOTPRINT_SHAPE_CIRCLE))
	if shape_type == FOOTPRINT_SHAPE_HORIZONTAL_CAPSULE:
		return make_horizontal_capsule_shape(
			shape.get("segment_start", Vector2.ZERO) as Vector2,
			shape.get("segment_end", Vector2.ZERO) as Vector2,
			float(shape.get("radius", fallback_radius))
		)
	if shape_type != FOOTPRINT_SHAPE_CIRCLE:
		return _invalid_shape()
	return make_circle_shape(float(shape.get("radius", fallback_radius)))


static func is_footprint_shape_valid(shape: Dictionary) -> bool:
	if String(shape.get("coordinate_space", "")) != COORDINATE_SPACE_ASSET_LOCAL_PX:
		return false
	var radius: float = float(shape.get("radius", -1.0))
	if radius < 0.0:
		return false
	var shape_type: StringName = StringName(shape.get("type", FOOTPRINT_SHAPE_INVALID))
	if shape_type == FOOTPRINT_SHAPE_CIRCLE:
		return true
	if shape_type == FOOTPRINT_SHAPE_HORIZONTAL_CAPSULE:
		return shape.has("segment_start") and shape.has("segment_end")
	return false


static func get_shape_bounds(position: Vector2, shape: Dictionary) -> Rect2:
	var normalized: Dictionary = normalize_footprint_shape(shape)
	if not is_footprint_shape_valid(normalized):
		return Rect2()
	var radius: float = float(normalized.get("radius", 0.0))
	var shape_type: StringName = StringName(normalized.get("type", FOOTPRINT_SHAPE_CIRCLE))
	if shape_type == FOOTPRINT_SHAPE_HORIZONTAL_CAPSULE:
		var segment_start: Vector2 = normalized.get("segment_start", Vector2.ZERO) as Vector2
		var segment_end: Vector2 = normalized.get("segment_end", Vector2.ZERO) as Vector2
		var min_point: Vector2 = Vector2(minf(segment_start.x, segment_end.x), minf(segment_start.y, segment_end.y)) - Vector2.ONE * radius
		var max_point: Vector2 = Vector2(maxf(segment_start.x, segment_end.x), maxf(segment_start.y, segment_end.y)) + Vector2.ONE * radius
		return Rect2(position + min_point, max_point - min_point)
	return Rect2(position - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)


static func _invalid_shape() -> Dictionary:
	return {
		"type": FOOTPRINT_SHAPE_INVALID,
		"coordinate_space": COORDINATE_SPACE_ASSET_LOCAL_PX,
		"radius": -1.0,
	}


static func shapes_overlap(position_a: Vector2, shape_a: Dictionary, position_b: Vector2, shape_b: Dictionary) -> bool:
	var normalized_a: Dictionary = normalize_footprint_shape(shape_a)
	var normalized_b: Dictionary = normalize_footprint_shape(shape_b)
	var radius_a: float = float(normalized_a.get("radius", 0.0))
	var radius_b: float = float(normalized_b.get("radius", 0.0))
	var segment_a: PackedVector2Array = _shape_center_segment(position_a, normalized_a)
	var segment_b: PackedVector2Array = _shape_center_segment(position_b, normalized_b)
	return _segment_distance_to_segment(segment_a[0], segment_a[1], segment_b[0], segment_b[1]) < radius_a + radius_b


static func shape_contains_point(position: Vector2, shape: Dictionary, point: Vector2) -> bool:
	var normalized: Dictionary = normalize_footprint_shape(shape)
	if not is_footprint_shape_valid(normalized):
		return false
	var segment: PackedVector2Array = _shape_center_segment(position, normalized)
	var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])
	return point.distance_to(closest) <= float(normalized.get("radius", 0.0)) + 0.001


static func rect_intersects_path_corridor(rect: Rect2, points: PackedVector2Array, corridor_radius: float) -> bool:
	for index: int in range(points.size() - 1):
		if _segment_distance_to_rect(points[index], points[index + 1], rect) < corridor_radius + 0.001:
			return true
	return false


static func _segment_distance_to_rect(segment_start: Vector2, segment_end: Vector2, rect: Rect2) -> float:
	if rect.has_point(segment_start) or rect.has_point(segment_end):
		return 0.0
	var corners: PackedVector2Array = PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])
	var minimum_distance: float = INF
	for index: int in 4:
		var edge_start: Vector2 = corners[index]
		var edge_end: Vector2 = corners[(index + 1) % 4]
		if Geometry2D.segment_intersects_segment(segment_start, segment_end, edge_start, edge_end) != null:
			return 0.0
		minimum_distance = minf(minimum_distance, segment_start.distance_to(Geometry2D.get_closest_point_to_segment(segment_start, edge_start, edge_end)))
		minimum_distance = minf(minimum_distance, segment_end.distance_to(Geometry2D.get_closest_point_to_segment(segment_end, edge_start, edge_end)))
		minimum_distance = minf(minimum_distance, edge_start.distance_to(Geometry2D.get_closest_point_to_segment(edge_start, segment_start, segment_end)))
		minimum_distance = minf(minimum_distance, edge_end.distance_to(Geometry2D.get_closest_point_to_segment(edge_end, segment_start, segment_end)))
	return minimum_distance


static func _segment_distance_to_segment(a_start: Vector2, a_end: Vector2, b_start: Vector2, b_end: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(a_start, a_end, b_start, b_end) != null:
		return 0.0
	return minf(
		minf(
			a_start.distance_to(Geometry2D.get_closest_point_to_segment(a_start, b_start, b_end)),
			a_end.distance_to(Geometry2D.get_closest_point_to_segment(a_end, b_start, b_end))
		),
		minf(
			b_start.distance_to(Geometry2D.get_closest_point_to_segment(b_start, a_start, a_end)),
			b_end.distance_to(Geometry2D.get_closest_point_to_segment(b_end, a_start, a_end))
		)
	)


static func _shape_center_segment(position: Vector2, shape: Dictionary) -> PackedVector2Array:
	var normalized: Dictionary = normalize_footprint_shape(shape)
	if StringName(normalized.get("type", FOOTPRINT_SHAPE_CIRCLE)) == FOOTPRINT_SHAPE_HORIZONTAL_CAPSULE:
		return PackedVector2Array([
			position + (normalized.get("segment_start", Vector2.ZERO) as Vector2),
			position + (normalized.get("segment_end", Vector2.ZERO) as Vector2),
		])
	return PackedVector2Array([position, position])


func _distance_to_path(position: Vector2) -> float:
	var minimum_distance: float = INF
	for index: int in range(path_centerline.size() - 1):
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(
			position,
			path_centerline[index],
			path_centerline[index + 1]
		)
		minimum_distance = minf(minimum_distance, position.distance_to(closest))
	return minimum_distance


func _shape_intersects_circle_blockers(position: Vector2, shape: Dictionary, blockers: Array[Vector3]) -> bool:
	var segment: PackedVector2Array = _shape_center_segment(position, shape)
	var shape_radius: float = float(shape.get("radius", 0.0))
	for blocker: Vector3 in blockers:
		var blocker_center: Vector2 = Vector2(blocker.x, blocker.y)
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(blocker_center, segment[0], segment[1])
		if blocker_center.distance_to(closest) < shape_radius + blocker.z:
			return true
	return false


func _shape_intersects_rect(position: Vector2, shape: Dictionary, rect: Rect2) -> bool:
	var shape_type: StringName = StringName(shape.get("type", FOOTPRINT_SHAPE_CIRCLE))
	var radius: float = float(shape.get("radius", 0.0))
	if shape_type == FOOTPRINT_SHAPE_HORIZONTAL_CAPSULE:
		var segment: PackedVector2Array = _shape_center_segment(position, shape)
		return _segment_distance_to_rect(segment[0], segment[1], rect) < radius
	return _circle_intersects_rect(position, radius, rect)


func _shape_intersects_path_corridor(position: Vector2, shape: Dictionary, corridor_radius: float) -> bool:
	var shape_segment: PackedVector2Array = _shape_center_segment(position, shape)
	var shape_radius: float = float(shape.get("radius", 0.0))
	for index: int in range(path_centerline.size() - 1):
		if _segment_distance_to_segment(shape_segment[0], shape_segment[1], path_centerline[index], path_centerline[index + 1]) + 0.01 < corridor_radius + shape_radius:
			return true
	return false


func _shape_is_base_placeable(position: Vector2, shape: Dictionary) -> bool:
	if not base_placeable_probe.is_valid():
		return true
	if StringName(shape.get("type", FOOTPRINT_SHAPE_CIRCLE)) == FOOTPRINT_SHAPE_CIRCLE:
		return bool(base_placeable_probe.call(position, float(shape.get("radius", 0.0))))
	for offset: Vector2 in _shape_sample_offsets(shape):
		if not bool(base_placeable_probe.call(position + offset, 0.0)):
			return false
	return true


func _shape_sample_offsets(shape: Dictionary) -> Array[Vector2]:
	var radius: float = float(shape.get("radius", 0.0))
	var segment_start: Vector2 = shape.get("segment_start", Vector2.ZERO) as Vector2
	var segment_end: Vector2 = shape.get("segment_end", Vector2.ZERO) as Vector2
	var center: Vector2 = (segment_start + segment_end) * 0.5
	return [
		center,
		segment_start,
		segment_end,
		segment_start + Vector2(0.0, radius),
		segment_start - Vector2(0.0, radius),
		segment_end + Vector2(0.0, radius),
		segment_end - Vector2(0.0, radius),
		center + Vector2(0.0, radius),
		center - Vector2(0.0, radius),
	]


func _tower_shape_from_record(tower: Dictionary) -> Dictionary:
	if tower.has("footprint_shape"):
		return normalize_footprint_shape(tower.get("footprint_shape", {}) as Dictionary, float(tower.get("radius", 0.0)))
	return make_circle_shape(float(tower.get("radius", 0.0)))


func _circle_intersects_rect(center: Vector2, radius: float, rect: Rect2) -> bool:
	var closest: Vector2 = Vector2(
		clampf(center.x, rect.position.x, rect.end.x),
		clampf(center.y, rect.position.y, rect.end.y)
	)
	return center.distance_squared_to(closest) < radius * radius

