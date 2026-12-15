class_name Ch01PlacementRegionAdapter
extends RefCounted

const PathGeometry: GDScript = preload("res://ch01_path_geometry_v2.gd")
const PlacementValidator: GDScript = preload("res://tower_placement_validator.gd")

const SAFETY_GAP: float = 6.28
const PATH_READABILITY_MARGIN: float = 4.0
const ENTRY_DIAMETER_CELLS: float = 1.8
const BASE_DIAMETER_CELLS: float = 2.1

const DECOR_CIRCLES: Array[Vector3] = [
	Vector3(52, 58, 66), Vector3(142, 42, 52), Vector3(245, 62, 52),
	Vector3(1035, 54, 48), Vector3(1110, 54, 58), Vector3(1185, 58, 44),
	Vector3(1300, 54, 64), Vector3(1400, 66, 74), Vector3(1495, 72, 52),
	Vector3(68, 520, 64), Vector3(1472, 535, 62),
	Vector3(62, 810, 70), Vector3(158, 808, 58), Vector3(260, 812, 54),
	Vector3(955, 822, 48), Vector3(1025, 812, 58), Vector3(1097, 822, 46),
	Vector3(1285, 808, 64), Vector3(1380, 802, 70), Vector3(1480, 810, 56),
]
const DECOR_RECTS: Array[Rect2] = [
	Rect2(0, 458, 82, 122),
	Rect2(1450, 474, 86, 126),
	Rect2(1070, 18, 98, 58),
	Rect2(985, 796, 120, 50),
]


static func create_validator(target_canvas_size: Vector2 = PathGeometry.CANVAS_SIZE) -> TowerPlacementValidator:
	var scale_factor: float = _get_uniform_scale(target_canvas_size)
	var geometry: Dictionary = PathGeometry.build_geometry()
	var source_points: PackedVector2Array = geometry["centerline_points"] as PackedVector2Array
	var scaled_points: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in source_points:
		scaled_points.append(point * scale_factor)
	var entry_center: Vector2 = scaled_points[0]
	var base_center: Vector2 = scaled_points[scaled_points.size() - 1]
	var entry_radius: float = PathGeometry.CELL_SIZE.y * ENTRY_DIAMETER_CELLS * 0.5 * scale_factor
	var base_radius: float = PathGeometry.CELL_SIZE.y * BASE_DIAMETER_CELLS * 0.5 * scale_factor
	var validator: TowerPlacementValidator = PlacementValidator.new() as TowerPlacementValidator
	validator.configure(
		Rect2(Vector2.ZERO, target_canvas_size),
		scaled_points,
		PathGeometry.ROAD_WIDTH_PIXELS * 0.5 * scale_factor,
		SAFETY_GAP * scale_factor,
		[Vector3(entry_center.x, entry_center.y, entry_radius)],
		[Vector3(base_center.x, base_center.y, base_radius)],
		_scale_circles(DECOR_CIRCLES, scale_factor),
		_scale_rects(DECOR_RECTS, scale_factor),
		PATH_READABILITY_MARGIN * scale_factor
	)
	return validator


static func footprint_radius_from_diameter_cells(diameter_cells: float, target_canvas_size: Vector2 = PathGeometry.CANVAS_SIZE) -> float:
	return PathGeometry.CELL_SIZE.y * diameter_cells * 0.5 * _get_uniform_scale(target_canvas_size)


static func get_path_start_anchor(target_canvas_size: Vector2 = PathGeometry.CANVAS_SIZE) -> Vector2:
	var geometry: Dictionary = PathGeometry.build_geometry()
	var points: PackedVector2Array = geometry["centerline_points"] as PackedVector2Array
	return points[0] * _get_uniform_scale(target_canvas_size)


static func get_path_goal_anchor(target_canvas_size: Vector2 = PathGeometry.CANVAS_SIZE) -> Vector2:
	var geometry: Dictionary = PathGeometry.build_geometry()
	var points: PackedVector2Array = geometry["centerline_points"] as PackedVector2Array
	return points[-1] * _get_uniform_scale(target_canvas_size)


static func _get_uniform_scale(target_canvas_size: Vector2) -> float:
	var scale_x: float = target_canvas_size.x / PathGeometry.CANVAS_SIZE.x
	var scale_y: float = target_canvas_size.y / PathGeometry.CANVAS_SIZE.y
	assert(is_equal_approx(scale_x, scale_y), "Ch01 placement geometry requires uniform canvas scaling.")
	return scale_x


static func _scale_circles(source: Array[Vector3], scale_factor: float) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for circle: Vector3 in source:
		result.append(circle * scale_factor)
	return result


static func _scale_rects(source: Array[Rect2], scale_factor: float) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for rect: Rect2 in source:
		result.append(Rect2(rect.position * scale_factor, rect.size * scale_factor))
	return result

