class_name Ch01PathGeometryV2
extends RefCounted

const CANVAS_SIZE: Vector2 = Vector2(1536, 864)
const CANVAS_CENTER: Vector2 = CANVAS_SIZE * 0.5
const GRID_SIZE: Vector2i = Vector2i(20, 12)
const CELL_SIZE: Vector2 = Vector2(CANVAS_SIZE.x / float(GRID_SIZE.x), CANVAS_SIZE.y / float(GRID_SIZE.y))
const ROAD_WIDTH_CELLS: float = 1.15
const ROAD_WIDTH_PIXELS: float = CELL_SIZE.y * ROAD_WIDTH_CELLS
const CORNER_RADIUS_CELLS: float = 1.25
const CORNER_RADIUS_PIXELS: float = CELL_SIZE.y * CORNER_RADIUS_CELLS
const PATH_START_X_CELLS: float = 0.55
const PATH_END_X_CELLS: float = 17.2
const RIGHT_VERTICAL_X_CELLS: float = 17.0
const LEFT_VERTICAL_X_CELLS: float = 3.0
const TOP_PATH_Y_CELLS: float = 2.4
const MIDDLE_PATH_Y_CELLS: float = 6.0
const BOTTOM_PATH_Y_CELLS: float = 9.6
const ARC_SEGMENTS: int = 16


static func build_geometry() -> Dictionary:
	var radius: float = CORNER_RADIUS_PIXELS
	var start_x: float = PATH_START_X_CELLS * CELL_SIZE.x
	var end_x: float = PATH_END_X_CELLS * CELL_SIZE.x
	var right_x: float = RIGHT_VERTICAL_X_CELLS * CELL_SIZE.x
	var left_x: float = LEFT_VERTICAL_X_CELLS * CELL_SIZE.x
	var top_y: float = TOP_PATH_Y_CELLS * CELL_SIZE.y
	var middle_y: float = MIDDLE_PATH_Y_CELLS * CELL_SIZE.y
	var bottom_y: float = BOTTOM_PATH_Y_CELLS * CELL_SIZE.y
	var arc_centers: Array[Vector2] = [
		Vector2(right_x - radius, top_y + radius),
		Vector2(right_x - radius, middle_y - radius),
		Vector2(left_x + radius, middle_y + radius),
		Vector2(left_x + radius, bottom_y - radius),
	]
	var straight_segments: Array[Dictionary] = [
		{"name": "top_horizontal", "start": Vector2(start_x, top_y), "end": Vector2(right_x - radius, top_y)},
		{"name": "right_vertical", "start": Vector2(right_x, top_y + radius), "end": Vector2(right_x, middle_y - radius)},
		{"name": "middle_horizontal", "start": Vector2(right_x - radius, middle_y), "end": Vector2(left_x + radius, middle_y)},
		{"name": "left_vertical", "start": Vector2(left_x, middle_y + radius), "end": Vector2(left_x, bottom_y - radius)},
		{"name": "bottom_horizontal", "start": Vector2(left_x + radius, bottom_y), "end": Vector2(end_x, bottom_y)},
	]
	var arc_specs: Array[Dictionary] = [
		{"name": "right_upper", "center": arc_centers[0], "start_angle": -PI * 0.5, "end_angle": 0.0},
		{"name": "right_lower", "center": arc_centers[1], "start_angle": 0.0, "end_angle": PI * 0.5},
		{"name": "left_upper", "center": arc_centers[2], "start_angle": -PI * 0.5, "end_angle": -PI},
		{"name": "left_lower", "center": arc_centers[3], "start_angle": PI, "end_angle": PI * 0.5},
	]
	var points: PackedVector2Array = PackedVector2Array()
	points.append(straight_segments[0]["start"] as Vector2)
	points.append(straight_segments[0]["end"] as Vector2)
	_append_arc_from_spec(points, arc_specs[0])
	points.append(straight_segments[1]["end"] as Vector2)
	_append_arc_from_spec(points, arc_specs[1])
	points.append(straight_segments[2]["end"] as Vector2)
	_append_arc_from_spec(points, arc_specs[2])
	points.append(straight_segments[3]["end"] as Vector2)
	_append_arc_from_spec(points, arc_specs[3])
	points.append(straight_segments[4]["end"] as Vector2)
	return {
		"centerline_points": points,
		"arc_centers": arc_centers,
		"straight_segments": straight_segments,
		"arc_specs": arc_specs,
	}


static func make_curve(points: PackedVector2Array) -> Curve2D:
	var curve: Curve2D = Curve2D.new()
	curve.bake_interval = 2.0
	for point: Vector2 in points:
		curve.add_point(point)
	return curve


static func make_offset_polyline(points: PackedVector2Array, offset: float) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array()
	for index: int in points.size():
		var previous_index: int = maxi(index - 1, 0)
		var next_index: int = mini(index + 1, points.size() - 1)
		var tangent: Vector2 = (points[next_index] - points[previous_index]).normalized()
		var normal: Vector2 = Vector2(-tangent.y, tangent.x)
		result.append(points[index] + normal * offset)
	return result


static func distance_to_centerline(point: Vector2, points: PackedVector2Array) -> float:
	var minimum_distance: float = INF
	for index: int in range(points.size() - 1):
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, points[index], points[index + 1])
		minimum_distance = minf(minimum_distance, point.distance_to(closest))
	return minimum_distance


static func circle_intersects_rect(center: Vector2, radius: float, rect: Rect2) -> bool:
	var closest: Vector2 = Vector2(
		clampf(center.x, rect.position.x, rect.end.x),
		clampf(center.y, rect.position.y, rect.end.y)
	)
	return center.distance_squared_to(closest) < radius * radius


static func _append_arc_from_spec(points: PackedVector2Array, arc_spec: Dictionary) -> void:
	var center: Vector2 = arc_spec["center"] as Vector2
	var start_angle: float = float(arc_spec["start_angle"])
	var end_angle: float = float(arc_spec["end_angle"])
	for index: int in range(1, ARC_SEGMENTS + 1):
		var ratio: float = float(index) / float(ARC_SEGMENTS)
		var angle: float = lerpf(start_angle, end_angle, ratio)
		points.append(center + Vector2(cos(angle), sin(angle)) * CORNER_RADIUS_PIXELS)

