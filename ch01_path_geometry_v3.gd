class_name Ch01PathGeometryV3
extends RefCounted

const CANVAS_SIZE: Vector2 = Vector2(1536, 864)
const GRID_SIZE: Vector2i = Vector2i(20, 12)
const CELL_SIZE: Vector2 = Vector2(CANVAS_SIZE.x / GRID_SIZE.x, CANVAS_SIZE.y / GRID_SIZE.y)
const ROAD_WIDTH_PIXELS: float = 82.8
const ROAD_HALF_WIDTH: float = ROAD_WIDTH_PIXELS * 0.5
const CORNER_RADIUS_PIXELS: float = 70.0
const ARC_SEGMENTS: int = 14

const APPROVED_VISUAL_INTERSECTIONS: Array[Dictionary] = [
	{"name": "core_crossing", "position": Vector2(749.1924, 500), "tolerance": 0.2},
	{"name": "return_crossing", "position": Vector2(350.8076, 500), "tolerance": 0.2},
]

const ORTHOGONAL_VERTICES: Array[Vector2] = [
	Vector2(36, 230),
	Vector2(200, 230),
	Vector2(200, 100),
	Vector2(520, 100),
	Vector2(520, 350),
	Vector2(350, 350),
	Vector2(350, 560),
	Vector2(750, 560),
	Vector2(750, 230),
	Vector2(1050, 230),
	Vector2(1050, 500),
	Vector2(280, 500),
	Vector2(280, 680),
	Vector2(500, 680),
	Vector2(500, 800),
]


static func build_geometry() -> Dictionary:
	var points: PackedVector2Array = PackedVector2Array([ORTHOGONAL_VERTICES[0]])
	var straight_segments: Array[Dictionary] = []
	var arc_specs: Array[Dictionary] = []
	var previous_point: Vector2 = ORTHOGONAL_VERTICES[0]
	for index: int in range(1, ORTHOGONAL_VERTICES.size() - 1):
		var previous_vertex: Vector2 = ORTHOGONAL_VERTICES[index - 1]
		var corner: Vector2 = ORTHOGONAL_VERTICES[index]
		var next_vertex: Vector2 = ORTHOGONAL_VERTICES[index + 1]
		var incoming: Vector2 = (corner - previous_vertex).normalized()
		var outgoing: Vector2 = (next_vertex - corner).normalized()
		var available_radius: float = minf(corner.distance_to(previous_vertex), corner.distance_to(next_vertex)) * 0.45
		var radius: float = minf(CORNER_RADIUS_PIXELS, available_radius)
		var arc_start: Vector2 = corner - incoming * radius
		var arc_end: Vector2 = corner + outgoing * radius
		var center: Vector2 = arc_start + outgoing * radius
		straight_segments.append({"start": previous_point, "end": arc_start})
		if not points[-1].is_equal_approx(arc_start):
			points.append(arc_start)
		var start_angle: float = (arc_start - center).angle()
		var turn_sign: float = signf(incoming.cross(outgoing))
		var end_angle: float = start_angle + turn_sign * PI * 0.5
		var arc_spec: Dictionary = {
			"name": "corner_%02d" % index,
			"center": center,
			"radius": radius,
			"start_angle": start_angle,
			"end_angle": end_angle,
		}
		arc_specs.append(arc_spec)
		_append_arc(points, arc_spec)
		previous_point = arc_end
	straight_segments.append({"start": previous_point, "end": ORTHOGONAL_VERTICES[-1]})
	points.append(ORTHOGONAL_VERTICES[-1])
	return {
		"centerline_points": points,
		"straight_segments": straight_segments,
		"arc_specs": arc_specs,
		"approved_visual_intersections": APPROVED_VISUAL_INTERSECTIONS,
		"path_start": points[0],
		"path_goal": points[-1],
	}


static func make_curve(points: PackedVector2Array) -> Curve2D:
	var curve: Curve2D = Curve2D.new()
	curve.bake_interval = 2.0
	for point: Vector2 in points:
		curve.add_point(point)
	return curve


static func distance_to_centerline(point: Vector2, points: PackedVector2Array) -> float:
	var minimum_distance: float = INF
	for index: int in range(points.size() - 1):
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, points[index], points[index + 1])
		minimum_distance = minf(minimum_distance, point.distance_to(closest))
	return minimum_distance


static func make_offset_polyline(points: PackedVector2Array, offset: float) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array()
	for index: int in points.size():
		var previous_index: int = maxi(index - 1, 0)
		var next_index: int = mini(index + 1, points.size() - 1)
		var tangent: Vector2 = (points[next_index] - points[previous_index]).normalized()
		result.append(points[index] + Vector2(-tangent.y, tangent.x) * offset)
	return result


static func _append_arc(points: PackedVector2Array, arc_spec: Dictionary) -> void:
	var center: Vector2 = arc_spec["center"] as Vector2
	var radius: float = float(arc_spec["radius"])
	var start_angle: float = float(arc_spec["start_angle"])
	var end_angle: float = float(arc_spec["end_angle"])
	for sample_index: int in range(1, ARC_SEGMENTS + 1):
		var ratio: float = float(sample_index) / ARC_SEGMENTS
		var angle: float = lerpf(start_angle, end_angle, ratio)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)

