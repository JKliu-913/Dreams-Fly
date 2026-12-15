extends Node2D

const OUTPUT_ARG_PREFIX: String = "--ch01-route-v4-r4-output="
const TOWER_PROXY_ARG_PREFIX: String = "--ch01-route-v4-r4-tower-proxy="
const CANVAS_SIZE: Vector2i = Vector2i(1920, 1080)
const CANVAS_RECT: Rect2 = Rect2(Vector2.ZERO, Vector2(CANVAS_SIZE))
const RUNTIME_SCALE: float = 0.8
const ROAD_CORE_WIDTH: float = 104.0
const ROAD_BORDER_WIDTH: float = 16.0
const ROAD_VISUAL_WIDTH: float = 136.0
const ROAD_VISUAL_HALF_WIDTH: float = ROAD_VISUAL_WIDTH * 0.5
const CORNER_RADIUS: float = 104.0
const CORNER_RADIUS_FACTOR: float = 0.42
const ENEMY_SPEED_REFERENCE: float = 140.0
const NORMAL_ENEMY_REVIEW_DIAMETER: float = 104.0
const NORMAL_ENEMY_CAP_RATIO: float = 1.422222
const CURRENT_SLIME_WIDTH: float = 105.0
const CURRENT_SLIME_HEIGHT: float = 85.68
const BASE_WIP_ALPHA_SIZE: Vector2 = Vector2(171.6, 203.84)
const EDGE_RESERVE_LEFT: float = 128.0
const EDGE_RESERVE_RIGHT: float = 128.0
const EDGE_RESERVE_TOP: float = 96.0
const EDGE_RESERVE_BOTTOM: float = 96.0
const OUTPUT_NORMAL_1920: String = "ch01_route_v4_r4_104_normal_1920x1080.png"
const OUTPUT_DEBUG_1920: String = "ch01_route_v4_r4_104_debug_1920x1080.png"
const OUTPUT_DEPLOY_1920: String = "ch01_route_v4_r4_104_deploy_1920x1080.png"
const OUTPUT_DENSITY_1920: String = "ch01_route_v4_r4_104_density_4towers_12enemies_1920x1080.png"
const OUTPUT_NORMAL_1536: String = "ch01_route_v4_r4_104_normal_1536x864.png"
const OUTPUT_DEBUG_1536: String = "ch01_route_v4_r4_104_debug_1536x864.png"
const OUTPUT_NORMAL_960: String = "ch01_route_v4_r4_104_normal_960x540.png"
const OUTPUT_ACTUAL_WIP_1920: String = "ch01_route_v4_r4_104_actual_wip_density_1920x1080.png"
const OUTPUT_ACTUAL_WIP_960: String = "ch01_route_v4_r4_104_actual_wip_density_960x540.png"
const SLIME_MOVE_PATHS: Array[String] = [
	"res://art/enemies/ch01_bilirubin_slime_wip_v1/enemy_ch01_bilirubin_slime_move_01.png",
	"res://art/enemies/ch01_bilirubin_slime_wip_v1/enemy_ch01_bilirubin_slime_move_02.png",
	"res://art/enemies/ch01_bilirubin_slime_wip_v1/enemy_ch01_bilirubin_slime_move_03.png",
	"res://art/enemies/ch01_bilirubin_slime_wip_v1/enemy_ch01_bilirubin_slime_move_04.png",
]
const SLIME_DISPLAY_SCALE: float = 0.42
const SLIME_BASE_VISUAL_POSITION: Vector2 = Vector2(2.039, -52.198)
const BASE_HEALTHY_PATH: String = "res://art/base/ch01_lotus_core_wip_v1/base_ch01_lotus_core_healthy_01.png"
const BASE_DISPLAY_SCALE: float = 0.52
const BASE_FOOT_PIVOT_SOURCE: Vector2 = Vector2(256, 494)
const TOWER_PROXY_RUNTIME_SCALE: float = 0.8

const ORTHOGONAL_VERTICES: Array[Vector2] = [
	Vector2(0, 430),
	Vector2(390, 430),
	Vector2(390, 230),
	Vector2(850, 230),
	Vector2(850, 610),
	Vector2(602, 610),
	Vector2(602, 858),
	Vector2(1084, 858),
	Vector2(1084, 420),
	Vector2(1554, 420),
	Vector2(1554, 832),
	Vector2(1306, 832),
	Vector2(1306, 1080),
]
const ENTRY_RESERVATION: Rect2 = Rect2(0, 340, 128, 180)
const INTERIOR_GROUND: Rect2 = Rect2(128, 96, 1664, 888)
const MEDIUM_ENVELOPE: Rect2 = Rect2(-64, -102.4, 128, 102.4)
const LOOP_A_TOWER_SAMPLES: Array[Vector2] = [Vector2(540, 475), Vector2(700, 475)]
const LOOP_B_TOWER_SAMPLES: Array[Vector2] = [Vector2(1239, 680), Vector2(1399, 680)]
const TOWER_SAMPLES: Array[Vector2] = [Vector2(540, 475), Vector2(700, 475), Vector2(1239, 680), Vector2(1399, 680)]
const ENEMY_RATIOS: Array[float] = [0.03, 0.10, 0.17, 0.25, 0.33, 0.41, 0.49, 0.57, 0.65, 0.74, 0.84, 0.94]

var _output_dir: String = ""
var _tower_proxy_path: String = ""
var _actual_wip_enabled: bool = false
var _curve: Curve2D
var _path: Path2D
var _centerline: PackedVector2Array = PackedVector2Array()
var _straight_segments: Array[Dictionary] = []
var _arc_specs: Array[Dictionary] = []
var _path_length: float = 0.0
var _metrics: Dictionary = {}
var _results: Array[Dictionary] = []
var _loop_a_area: Rect2
var _loop_b_area: Rect2
var _readable_return_loops: Array[Dictionary] = []
var _base_reservation: Rect2
var _base_visual_rect: Rect2
var _slime_move_images: Array[Image] = []
var _tower_proxy_image: Image
var _base_healthy_image: Image


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_review()
	get_tree().quit(0 if passed else 1)


func _run_review() -> bool:
	_results.clear()
	if not _configure_inputs():
		_print_results()
		return false
	if _actual_wip_enabled and not _load_actual_wip_images():
		_print_results()
		return false
	_build_path()
	_derive_review_regions()
	_setup_path_nodes()
	await get_tree().process_frame
	_configure_path_follow_probes()
	_metrics = _calculate_metrics()
	_run_self_test()
	_render_images()
	_print_results()
	return _all_passed()


func _configure_inputs() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = _resolve_project_relative_path(raw_path)
		elif argument.begins_with(TOWER_PROXY_ARG_PREFIX):
			var raw_proxy_path: String = argument.trim_prefix(TOWER_PROXY_ARG_PREFIX).strip_edges()
			_tower_proxy_path = _resolve_project_relative_path(raw_proxy_path)
	if _output_dir.is_empty():
		push_error("Missing required route output parameter: %s" % OUTPUT_ARG_PREFIX)
		_assert_result("required output directory argument", false, OUTPUT_ARG_PREFIX)
		return false
	_actual_wip_enabled = not _tower_proxy_path.is_empty()
	if _actual_wip_enabled and not FileAccess.file_exists(_tower_proxy_path):
		push_error("Tower proxy parameter was provided but the file does not exist: %s" % _tower_proxy_path)
		_assert_result("provided review-only tower proxy exists", false, _tower_proxy_path, "actual")
		return false
	var create_error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	var valid: bool = create_error == OK and DirAccess.dir_exists_absolute(_output_dir)
	_assert_result("output directory available", valid, "%s (%s)" % [_output_dir, create_error])
	if _actual_wip_enabled:
		_assert_result("review-only tower proxy input exists", true, _tower_proxy_path, "actual")
	return valid


func _load_actual_wip_images() -> bool:
	_slime_move_images.clear()
	for path: String in SLIME_MOVE_PATHS:
		var image: Image = Image.new()
		var error: Error = image.load(ProjectSettings.globalize_path(path))
		if error != OK or image.is_empty():
			_assert_result("load slime WIP move frame", false, "%s (%s)" % [path, error], "actual")
			return false
		_slime_move_images.append(image)
	_tower_proxy_image = Image.new()
	var tower_error: Error = _tower_proxy_image.load(_tower_proxy_path)
	if tower_error != OK or _tower_proxy_image.is_empty():
		push_error("Tower proxy file could not be read: %s (%s)" % [_tower_proxy_path, tower_error])
		_assert_result("load legacy tower visual proxy", false, "%s (%s)" % [_tower_proxy_path, tower_error], "actual")
		return false
	_base_healthy_image = Image.new()
	var base_error: Error = _base_healthy_image.load(ProjectSettings.globalize_path(BASE_HEALTHY_PATH))
	if base_error != OK or _base_healthy_image.is_empty():
		_assert_result("load lotus core healthy WIP", false, "%s (%s)" % [BASE_HEALTHY_PATH, base_error], "actual")
		return false
	return true


func _resolve_project_relative_path(raw_path: String) -> String:
	if raw_path.is_absolute_path():
		return raw_path.simplify_path()
	return ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()


func _build_path() -> void:
	_centerline = PackedVector2Array([ORTHOGONAL_VERTICES[0]])
	_straight_segments.clear()
	_arc_specs.clear()
	var previous_point: Vector2 = ORTHOGONAL_VERTICES[0]
	for index: int in range(1, ORTHOGONAL_VERTICES.size() - 1):
		var previous_vertex: Vector2 = ORTHOGONAL_VERTICES[index - 1]
		var corner: Vector2 = ORTHOGONAL_VERTICES[index]
		var next_vertex: Vector2 = ORTHOGONAL_VERTICES[index + 1]
		var incoming: Vector2 = (corner - previous_vertex).normalized()
		var outgoing: Vector2 = (next_vertex - corner).normalized()
		var available_radius: float = minf(corner.distance_to(previous_vertex), corner.distance_to(next_vertex)) * CORNER_RADIUS_FACTOR
		var radius: float = minf(CORNER_RADIUS, available_radius)
		var arc_start: Vector2 = corner - incoming * radius
		var arc_end: Vector2 = corner + outgoing * radius
		var center: Vector2 = arc_start + outgoing * radius
		_straight_segments.append({"start": previous_point, "end": arc_start})
		if not _centerline[-1].is_equal_approx(arc_start):
			_centerline.append(arc_start)
		var start_angle: float = (arc_start - center).angle()
		var end_angle: float = start_angle + signf(incoming.cross(outgoing)) * PI * 0.5
		var arc_spec: Dictionary = {"name": "corner_%02d" % index, "center": center, "radius": radius, "start_angle": start_angle, "end_angle": end_angle}
		_arc_specs.append(arc_spec)
		_append_arc(_centerline, arc_spec)
		previous_point = arc_end
	_straight_segments.append({"start": previous_point, "end": ORTHOGONAL_VERTICES[-1]})
	_centerline.append(ORTHOGONAL_VERTICES[-1])
	_curve = Curve2D.new()
	_curve.bake_interval = 2.0
	for point: Vector2 in _centerline:
		_curve.add_point(point)
	_path_length = _curve.get_baked_length()


func _derive_review_regions() -> void:
	_readable_return_loops = _find_readable_return_loops()
	_loop_a_area = _readable_return_loops[0]["region"] as Rect2 if _readable_return_loops.size() > 0 else Rect2()
	_loop_b_area = _readable_return_loops[1]["region"] as Rect2 if _readable_return_loops.size() > 1 else Rect2()
	var base_anchor: Vector2 = ORTHOGONAL_VERTICES[-1]
	_base_reservation = Rect2(base_anchor.x - 160.0, 800.0, 320.0, 190.0)
	_base_visual_rect = Rect2(base_anchor - Vector2(BASE_WIP_ALPHA_SIZE.x * 0.5, BASE_WIP_ALPHA_SIZE.y), BASE_WIP_ALPHA_SIZE)


func _find_readable_return_loops() -> Array[Dictionary]:
	var loops: Array[Dictionary] = []
	for start_index: int in range(1, ORTHOGONAL_VERTICES.size() - 4):
		var predecessor: Vector2 = ORTHOGONAL_VERTICES[start_index - 1]
		var top_left: Vector2 = ORTHOGONAL_VERTICES[start_index]
		var top_right: Vector2 = ORTHOGONAL_VERTICES[start_index + 1]
		var bottom_right: Vector2 = ORTHOGONAL_VERTICES[start_index + 2]
		var bottom_left: Vector2 = ORTHOGONAL_VERTICES[start_index + 3]
		var successor: Vector2 = ORTHOGONAL_VERTICES[start_index + 4]
		var forms_return_fold: bool = (
			_is_vertical(predecessor, top_left)
			and predecessor.y > top_left.y
			and _is_horizontal(top_left, top_right)
			and top_right.x > top_left.x
			and _is_vertical(top_right, bottom_right)
			and bottom_right.y > top_right.y
			and _is_horizontal(bottom_right, bottom_left)
			and bottom_left.x < bottom_right.x
			and _is_vertical(bottom_left, successor)
			and successor.y > bottom_left.y
			and top_left.x < bottom_left.x
		)
		if not forms_return_fold:
			continue
		var region: Rect2 = Rect2(
			top_left + Vector2(ROAD_VISUAL_HALF_WIDTH, ROAD_VISUAL_HALF_WIDTH),
			Vector2(
				top_right.x - top_left.x - ROAD_VISUAL_WIDTH,
				bottom_right.y - top_right.y - ROAD_VISUAL_WIDTH
			)
		)
		if region.size.x <= 0.0 or region.size.y <= 0.0:
			continue
		loops.append({
			"start_index": start_index,
			"segment_indices": [start_index, start_index + 1, start_index + 2],
			"region": region,
		})
	return loops


func _is_horizontal(start: Vector2, end: Vector2) -> bool:
	return is_equal_approx(start.y, end.y) and not is_equal_approx(start.x, end.x)


func _is_vertical(start: Vector2, end: Vector2) -> bool:
	return is_equal_approx(start.x, end.x) and not is_equal_approx(start.y, end.y)


func _append_arc(points: PackedVector2Array, arc_spec: Dictionary) -> void:
	var center: Vector2 = arc_spec["center"] as Vector2
	var radius: float = float(arc_spec["radius"])
	var start_angle: float = float(arc_spec["start_angle"])
	var end_angle: float = float(arc_spec["end_angle"])
	for index: int in range(1, 17):
		var angle: float = lerpf(start_angle, end_angle, float(index) / 16.0)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)


func _setup_path_nodes() -> void:
	_path = Path2D.new()
	_path.name = "Ch01RouteV4R4104SingleOrderedPath"
	_path.curve = _curve
	add_child(_path)
	for index: int in ENEMY_RATIOS.size():
		var follow: PathFollow2D = PathFollow2D.new()
		follow.name = "EnemyPathProbe%02d" % index
		follow.loop = false
		follow.set_meta("route_ratio", ENEMY_RATIOS[index])
		_path.add_child(follow)


func _configure_path_follow_probes() -> void:
	for child: Node in _path.get_children():
		var follow: PathFollow2D = child as PathFollow2D
		if follow != null:
			follow.progress_ratio = float(follow.get_meta("route_ratio", 0.0))


func _calculate_metrics() -> Dictionary:
	var sampled: Dictionary = {"road": 0, "deploy": 0, "edge": 0, "entry": 0, "base": 0}
	var step: int = 6
	for y: int in range(0, CANVAS_SIZE.y, step):
		for x: int in range(0, CANVAS_SIZE.x, step):
			var point: Vector2 = Vector2(x + step * 0.5, y + step * 0.5)
			var category: String = _ground_category(point)
			sampled[category] = int(sampled[category]) + 1
	var unit_area: float = float(step * step)
	var areas: Dictionary = {}
	for key: String in sampled:
		areas[key] = float(sampled[key]) * unit_area
	return {
		"areas": areas,
		"minimum_non_adjacent_centerline_distance": _minimum_non_adjacent_distance(),
		"minimum_non_adjacent_visual_clearance": _minimum_non_adjacent_distance() - ROAD_VISUAL_WIDTH,
		"loop_a_deploy_area": _sample_rect_deploy_area(_loop_a_area),
		"loop_b_deploy_area": _sample_rect_deploy_area(_loop_b_area),
		"loop_balance_ratio": minf(_loop_a_area.get_area(), _loop_b_area.get_area()) / maxf(_loop_a_area.get_area(), _loop_b_area.get_area()),
		"edge_reserve_clearances": _edge_reserve_clearances(),
	}


func _ground_category(point: Vector2) -> String:
	if _distance_to_centerline(point) <= ROAD_VISUAL_HALF_WIDTH:
		return "road"
	if ENTRY_RESERVATION.has_point(point):
		return "entry"
	if _base_reservation.has_point(point):
		return "base"
	if not INTERIOR_GROUND.has_point(point):
		return "edge"
	return "deploy"


func _sample_rect_deploy_area(rect: Rect2) -> float:
	var count: int = 0
	for y: int in range(roundi(rect.position.y), roundi(rect.end.y), 6):
		for x: int in range(roundi(rect.position.x), roundi(rect.end.x), 6):
			if _ground_category(Vector2(x + 3, y + 3)) == "deploy":
				count += 1
	return float(count * 36)


func _edge_reserve_clearances() -> Dictionary:
	var minimum_x: float = INF
	var maximum_x: float = -INF
	var minimum_y: float = INF
	var maximum_y: float = -INF
	for index: int in range(1, ORTHOGONAL_VERTICES.size() - 1):
		var point: Vector2 = ORTHOGONAL_VERTICES[index]
		minimum_x = minf(minimum_x, point.x)
		maximum_x = maxf(maximum_x, point.x)
		minimum_y = minf(minimum_y, point.y)
		maximum_y = maxf(maximum_y, point.y)
	return {
		"left": minimum_x - ROAD_VISUAL_HALF_WIDTH - EDGE_RESERVE_LEFT,
		"right": float(CANVAS_SIZE.x) - EDGE_RESERVE_RIGHT - maximum_x - ROAD_VISUAL_HALF_WIDTH,
		"top": minimum_y - ROAD_VISUAL_HALF_WIDTH - EDGE_RESERVE_TOP,
		"bottom": float(CANVAS_SIZE.y) - EDGE_RESERVE_BOTTOM - maximum_y - ROAD_VISUAL_HALF_WIDTH,
	}


func _minimum_non_adjacent_distance() -> float:
	var minimum: float = INF
	for first_index: int in range(ORTHOGONAL_VERTICES.size() - 1):
		for second_index: int in range(first_index + 2, ORTHOGONAL_VERTICES.size() - 1):
			if second_index == first_index + 2:
				if not _segments_are_parallel(first_index, second_index):
					continue
				if _parallel_projection_overlap(first_index, second_index) <= 0.1:
					continue
			minimum = minf(minimum, _segment_distance(
				ORTHOGONAL_VERTICES[first_index],
				ORTHOGONAL_VERTICES[first_index + 1],
				ORTHOGONAL_VERTICES[second_index],
				ORTHOGONAL_VERTICES[second_index + 1]
			))
	return minimum


func _segments_are_parallel(first_index: int, second_index: int) -> bool:
	var first_direction: Vector2 = (ORTHOGONAL_VERTICES[first_index + 1] - ORTHOGONAL_VERTICES[first_index]).normalized()
	var second_direction: Vector2 = (ORTHOGONAL_VERTICES[second_index + 1] - ORTHOGONAL_VERTICES[second_index]).normalized()
	return absf(first_direction.dot(second_direction)) > 0.999


func _parallel_projection_overlap(first_index: int, second_index: int) -> float:
	var first_start: Vector2 = ORTHOGONAL_VERTICES[first_index]
	var first_end: Vector2 = ORTHOGONAL_VERTICES[first_index + 1]
	var second_start: Vector2 = ORTHOGONAL_VERTICES[second_index]
	var second_end: Vector2 = ORTHOGONAL_VERTICES[second_index + 1]
	if is_equal_approx(first_start.y, first_end.y):
		return maxf(0.0, minf(maxf(first_start.x, first_end.x), maxf(second_start.x, second_end.x)) - maxf(minf(first_start.x, first_end.x), minf(second_start.x, second_end.x)))
	return maxf(0.0, minf(maxf(first_start.y, first_end.y), maxf(second_start.y, second_end.y)) - maxf(minf(first_start.y, first_end.y), minf(second_start.y, second_end.y)))


func _segment_distance(first_start: Vector2, first_end: Vector2, second_start: Vector2, second_end: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(first_start, first_end, second_start, second_end) != null:
		return 0.0
	var first_to_second: float = minf(
		first_start.distance_to(Geometry2D.get_closest_point_to_segment(first_start, second_start, second_end)),
		first_end.distance_to(Geometry2D.get_closest_point_to_segment(first_end, second_start, second_end))
	)
	var second_to_first: float = minf(
		second_start.distance_to(Geometry2D.get_closest_point_to_segment(second_start, first_start, first_end)),
		second_end.distance_to(Geometry2D.get_closest_point_to_segment(second_end, first_start, first_end))
	)
	return minf(first_to_second, second_to_first)


func _distance_to_centerline(point: Vector2) -> float:
	var minimum: float = INF
	for index: int in range(_centerline.size() - 1):
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, _centerline[index], _centerline[index + 1])
		minimum = minf(minimum, point.distance_to(closest))
	return minimum


func _run_self_test() -> void:
	var canvas_area: float = CANVAS_RECT.get_area()
	var areas: Dictionary = _metrics["areas"] as Dictionary
	var road_ratio: float = float(areas["road"]) / canvas_area
	var deploy_ratio: float = float(areas["deploy"]) / canvas_area
	_assert_result("one ordered Path2D exists", _path != null and _path.curve == _curve, str(_path))
	_assert_result("road core is locked to 104px", is_equal_approx(ROAD_CORE_WIDTH, 104.0), "%.2fpx" % ROAD_CORE_WIDTH)
	_assert_result("road visual width is locked to 136px", is_equal_approx(ROAD_VISUAL_WIDTH, 136.0), "%.2fpx" % ROAD_VISUAL_WIDTH)
	_assert_result("road border is 16px per side", is_equal_approx((ROAD_VISUAL_WIDTH - ROAD_CORE_WIDTH) * 0.5, ROAD_BORDER_WIDTH), "%.2fpx" % ROAD_BORDER_WIDTH)
	_assert_result("path starts at left-side entry", _centerline[0].x <= 0.1 and is_equal_approx(_centerline[0].y, 430.0), str(_centerline[0]))
	_assert_result("path ends at lower-middle base approach", _centerline[-1].y >= 1079.0 and _centerline[-1].x >= 760.0 and _centerline[-1].x <= 1344.0, str(_centerline[-1]))
	_assert_result("entry begins with at least 300px true tangent straight", _entry_tangent_length() >= 300.0, "%.2fpx" % _entry_tangent_length())
	_assert_result("compact corners use the derived 84px radius", _compact_corner_radii_match(), str(_arc_radius_values()))
	_assert_result("standard corners use the 104px radius", _standard_corner_radii_match(), str(_arc_radius_values()))
	_assert_result("compact turn pair keeps at least 32px tangent", _segment_tangent_length(1) >= 32.0 - 0.01, "%.2fpx" % _segment_tangent_length(1))
	_assert_result("standard short edges keep at least 40px tangent", _standard_short_tangents_are_valid(), str(_segment_tangent_lengths()))
	_assert_result("route geometry yields exactly two readable return-loops", _readable_return_loops.size() == 2, str(_readable_return_loops))
	_assert_result("readable return-loop road relationships are valid", _readable_return_loop_relationships_are_valid(), str(_readable_return_loops))
	_assert_result("two readable return-loop regions are positive and distinct", _loop_regions_are_positive_and_distinct(), "%s / %s" % [_loop_a_area, _loop_b_area])
	_assert_result("loop visual weights remain balanced", float(_metrics["loop_balance_ratio"]) >= 0.75, "%.3f" % float(_metrics["loop_balance_ratio"]))
	_assert_result("centerline has zero self intersections", _self_intersection_count() == 0, str(_self_intersection_count()))
	_assert_result("ordered Path2D has zero branches", _ordered_path_branch_count() == 0, str(_ordered_path_branch_count()))
	_assert_result("road visual area is at most 32 percent", road_ratio <= 0.32, "%.2f%%" % (road_ratio * 100.0))
	_assert_result("base deploy candidate area is at least 40 percent", deploy_ratio >= 0.40, "%.2f%%" % (deploy_ratio * 100.0))
	_assert_result("non-adjacent visual corridors exceed 64px clearance", float(_metrics["minimum_non_adjacent_visual_clearance"]) > 64.0, "%.2fpx" % float(_metrics["minimum_non_adjacent_visual_clearance"]))
	_assert_edge_reserve_clearances()
	_assert_result("all rounded points remain inside canvas", _points_inside_canvas(), "points=%d" % _centerline.size())
	_assert_result("base WIP visual stays inside canvas", CANVAS_RECT.encloses(_base_visual_rect), str(_base_visual_rect))
	_assert_result("loop A net candidate region matches R4 geometry", _loop_a_area.size.is_equal_approx(Vector2(324.0, 244.0)), str(_loop_a_area))
	_assert_result("loop B net candidate region matches R4 geometry", _loop_b_area.size.is_equal_approx(Vector2(334.0, 276.0)), str(_loop_b_area))
	_assert_result("loop A fits two medium envelopes with visible gap", _loop_fits_two_medium(_loop_a_area, LOOP_A_TOWER_SAMPLES), str(LOOP_A_TOWER_SAMPLES))
	_assert_result("loop B fits two medium envelopes with visible gap", _loop_fits_two_medium(_loop_b_area, LOOP_B_TOWER_SAMPLES), str(LOOP_B_TOWER_SAMPLES))
	_assert_result("loop A has expected free deploy candidate area", float(_metrics["loop_a_deploy_area"]) > 78000.0, "%.0f" % float(_metrics["loop_a_deploy_area"]))
	_assert_result("loop B has expected free deploy candidate area", float(_metrics["loop_b_deploy_area"]) > 91000.0, "%.0f" % float(_metrics["loop_b_deploy_area"]))
	_assert_result("four medium visual-envelope samples avoid visual road", _towers_clear_visual_road(), "medium=128x102.4")
	_assert_result("104px enemy review body fits the visual road", _enemy_review_body_fits_visual_road(), "margin=%.2fpx per side" % ((ROAD_VISUAL_WIDTH - NORMAL_ENEMY_REVIEW_DIAMETER) * 0.5))
	_assert_result("current slime WIP fits the visual road", maxf(CURRENT_SLIME_WIDTH, CURRENT_SLIME_HEIGHT) <= ROAD_VISUAL_WIDTH, "%.2fx%.2fpx" % [CURRENT_SLIME_WIDTH, CURRENT_SLIME_HEIGHT])
	_assert_result("normal cap overhang remains diagnostic only", is_equal_approx(_normal_cap_overhang_per_side(), 5.9555), "%.4fpx per side" % _normal_cap_overhang_per_side())
	_assert_result("PathFollow probes sample the road centerline", _path_follow_probes_on_centerline(), "count=%d" % ENEMY_RATIOS.size())
	_assert_result("single path has positive travel time", _path_length > 0.0 and _path_length / ENEMY_SPEED_REFERENCE > 1.0, "%.2fs" % (_path_length / ENEMY_SPEED_REFERENCE))
	_assert_result("path length stays within 3500px to 4200px guidance", _path_length >= 3500.0 and _path_length <= 4200.0, "%.2fpx" % _path_length)
	_assert_result("R4 path length remains near reviewed target", absf(_path_length - 3749.46) <= 1.0, "%.2fpx" % _path_length)
	if _actual_wip_enabled:
		_run_actual_wip_self_test()


func _run_actual_wip_self_test() -> void:
	_assert_result("actual WIP enemy anchors stay on Path2D centerline", _actual_enemy_anchors_on_centerline(), "count=%d" % ENEMY_RATIOS.size(), "actual")
	_assert_result("legacy tower proxy resolves to the medium envelope", _tower_proxy_runtime_size_matches(), "%s @ %.2f" % [_tower_proxy_image.get_size(), TOWER_PROXY_RUNTIME_SCALE], "actual")
	_assert_result("lotus core healthy WIP alpha remains fully in frame", CANVAS_RECT.encloses(_actual_base_alpha_rect()), str(_actual_base_alpha_rect()), "actual")


func _assert_edge_reserve_clearances() -> void:
	var clearances: Dictionary = _metrics["edge_reserve_clearances"] as Dictionary
	for side: String in ["left", "right", "top", "bottom"]:
		_assert_result(
			"regular road clears %s edge decoration reserve" % side,
			float(clearances[side]) >= 0.0,
			"%.2fpx" % float(clearances[side])
		)


func _readable_return_loop_relationships_are_valid() -> bool:
	if _readable_return_loops.size() != 2:
		return false
	for loop: Dictionary in _readable_return_loops:
		var start_index: int = int(loop["start_index"])
		var region: Rect2 = loop["region"] as Rect2
		if start_index <= 0 or start_index + 4 >= ORTHOGONAL_VERTICES.size():
			return false
		var top_left: Vector2 = ORTHOGONAL_VERTICES[start_index]
		var top_right: Vector2 = ORTHOGONAL_VERTICES[start_index + 1]
		var bottom_right: Vector2 = ORTHOGONAL_VERTICES[start_index + 2]
		var bottom_left: Vector2 = ORTHOGONAL_VERTICES[start_index + 3]
		if not (
			_is_horizontal(top_left, top_right)
			and _is_vertical(top_right, bottom_right)
			and _is_horizontal(bottom_right, bottom_left)
			and region.get_area() > 0.0
		):
			return false
	return true


func _loop_regions_are_positive_and_distinct() -> bool:
	return (
		_loop_a_area.get_area() > 0.0
		and _loop_b_area.get_area() > 0.0
		and not _loop_a_area.intersects(_loop_b_area)
	)


func _ordered_path_branch_count() -> int:
	if _path == null or _path.curve != _curve:
		return 1
	for child: Node in _path.get_children():
		if not child is PathFollow2D:
			return 1
	return 0


func _entry_tangent_length() -> float:
	return _segment_tangent_length(0)


func _segment_tangent_length(index: int) -> float:
	if index < 0 or index >= _straight_segments.size():
		return 0.0
	var segment: Dictionary = _straight_segments[index]
	return (segment["end"] as Vector2).distance_to(segment["start"] as Vector2)


func _segment_tangent_lengths() -> Array[float]:
	var lengths: Array[float] = []
	for index: int in _straight_segments.size():
		lengths.append(_segment_tangent_length(index))
	return lengths


func _arc_radius_values() -> Array[float]:
	var values: Array[float] = []
	for arc_spec: Dictionary in _arc_specs:
		values.append(float(arc_spec["radius"]))
	return values


func _compact_corner_radii_match() -> bool:
	return _arc_specs.size() == 11 and is_equal_approx(float(_arc_specs[0]["radius"]), 84.0) and is_equal_approx(float(_arc_specs[1]["radius"]), 84.0)


func _standard_corner_radii_match() -> bool:
	if _arc_specs.size() != 11:
		return false
	for index: int in range(2, _arc_specs.size()):
		if not is_equal_approx(float(_arc_specs[index]["radius"]), CORNER_RADIUS):
			return false
	return true


func _standard_short_tangents_are_valid() -> bool:
	for index: int in [4, 5, 10]:
		if _segment_tangent_length(index) < 40.0 - 0.01:
			return false
	return true


func _enemy_review_body_fits_visual_road() -> bool:
	var half_body: float = NORMAL_ENEMY_REVIEW_DIAMETER * 0.5
	var tightest_radius: float = INF
	for arc_spec: Dictionary in _arc_specs:
		tightest_radius = minf(tightest_radius, float(arc_spec["radius"]))
	var inner_visual_radius: float = tightest_radius - ROAD_VISUAL_HALF_WIDTH
	var inner_enemy_radius: float = tightest_radius - half_body
	return half_body <= ROAD_VISUAL_HALF_WIDTH and inner_visual_radius >= 0.0 and inner_enemy_radius >= inner_visual_radius


func _normal_cap_overhang_per_side() -> float:
	return (NORMAL_ENEMY_CAP_RATIO * ROAD_CORE_WIDTH - ROAD_VISUAL_WIDTH) * 0.5


func _loop_fits_two_medium(region: Rect2, samples: Array[Vector2]) -> bool:
	if samples.size() != 2:
		return false
	var first: Rect2 = Rect2(samples[0] + MEDIUM_ENVELOPE.position, MEDIUM_ENVELOPE.size)
	var second: Rect2 = Rect2(samples[1] + MEDIUM_ENVELOPE.position, MEDIUM_ENVELOPE.size)
	var visible_gap: float = maxf(second.position.x - first.end.x, first.position.x - second.end.x)
	return region.encloses(first) and region.encloses(second) and not first.intersects(second) and visible_gap >= 16.0


func _self_intersection_count() -> int:
	var count: int = 0
	for first_index: int in range(_centerline.size() - 1):
		for second_index: int in range(first_index + 2, _centerline.size() - 1):
			if second_index == first_index + 1:
				continue
			var hit: Variant = Geometry2D.segment_intersects_segment(_centerline[first_index], _centerline[first_index + 1], _centerline[second_index], _centerline[second_index + 1])
			if hit != null:
				count += 1
	return count


func _points_inside_canvas() -> bool:
	for point: Vector2 in _centerline:
		if not CANVAS_RECT.has_point(point) and not point.is_equal_approx(ORTHOGONAL_VERTICES[0]) and not point.is_equal_approx(ORTHOGONAL_VERTICES[-1]):
			return false
	return true


func _towers_clear_visual_road() -> bool:
	for position: Vector2 in TOWER_SAMPLES:
		var bounds: Rect2 = Rect2(position + MEDIUM_ENVELOPE.position, MEDIUM_ENVELOPE.size)
		for probe: Vector2 in [bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y), bounds.get_center()]:
			if _distance_to_centerline(probe) <= ROAD_VISUAL_HALF_WIDTH:
				return false
	return true


func _path_follow_probes_on_centerline() -> bool:
	for child: Node in _path.get_children():
		var follow: PathFollow2D = child as PathFollow2D
		if follow == null:
			continue
		if _distance_to_centerline(follow.position) > 0.1:
			return false
	return true


func _actual_enemy_anchors_on_centerline() -> bool:
	for ratio: float in ENEMY_RATIOS:
		var anchor: Vector2 = _curve.sample_baked(_path_length * ratio, true)
		if _distance_to_centerline(anchor) > 0.1:
			return false
	return true


func _tower_proxy_runtime_size_matches() -> bool:
	var scaled_size: Vector2 = Vector2(_tower_proxy_image.get_size()) * TOWER_PROXY_RUNTIME_SCALE
	return scaled_size.is_equal_approx(MEDIUM_ENVELOPE.size)


func _actual_base_alpha_rect() -> Rect2:
	var used_rect: Rect2i = _base_healthy_image.get_used_rect()
	var full_top_left: Vector2 = ORTHOGONAL_VERTICES[-1] - BASE_FOOT_PIVOT_SOURCE * BASE_DISPLAY_SCALE
	return Rect2(
		full_top_left + Vector2(used_rect.position) * BASE_DISPLAY_SCALE,
		Vector2(used_rect.size) * BASE_DISPLAY_SCALE
	)


func _render_images() -> void:
	_save_image(_render_variant("normal"), _output_path(OUTPUT_NORMAL_1920), "save normal 1920")
	_save_image(_render_variant("debug"), _output_path(OUTPUT_DEBUG_1920), "save debug 1920")
	_save_image(_render_variant("deploy"), _output_path(OUTPUT_DEPLOY_1920), "save deploy 1920")
	_save_image(_render_variant("density"), _output_path(OUTPUT_DENSITY_1920), "save density 1920")
	if _actual_wip_enabled:
		_save_image(_render_variant("actual_density"), _output_path(OUTPUT_ACTUAL_WIP_1920), "save actual WIP density 1920", "actual")
	var normal_1536: Image = _render_variant("normal")
	normal_1536.resize(1536, 864, Image.INTERPOLATE_LANCZOS)
	_save_image(normal_1536, _output_path(OUTPUT_NORMAL_1536), "save normal 1536")
	var debug_1536: Image = _render_variant("debug")
	debug_1536.resize(1536, 864, Image.INTERPOLATE_LANCZOS)
	_save_image(debug_1536, _output_path(OUTPUT_DEBUG_1536), "save debug 1536")
	var normal_960: Image = _render_variant("normal")
	normal_960.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	_save_image(normal_960, _output_path(OUTPUT_NORMAL_960), "save normal 960")
	if _actual_wip_enabled:
		var actual_wip_960: Image = _render_variant("actual_density")
		actual_wip_960.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		_save_image(actual_wip_960, _output_path(OUTPUT_ACTUAL_WIP_960), "save actual WIP density 960", "actual")


func _render_variant(mode: String) -> Image:
	var image: Image = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(Color("2b423a"))
	if mode == "deploy":
		_draw_rect_filled(image, INTERIOR_GROUND, Color(0.22, 0.66, 0.42, 0.34))
		_draw_rect_filled(image, ENTRY_RESERVATION, Color(1.0, 0.35, 0.18, 0.54))
		_draw_rect_filled(image, _base_reservation, Color(1.0, 0.35, 0.18, 0.54))
		_draw_rect_outline(image, _loop_a_area, Color("7af1a5"), 3)
		_draw_rect_outline(image, _loop_b_area, Color("7af1a5"), 3)
	_draw_road(image, ROAD_VISUAL_WIDTH, Color("19242b"))
	_draw_road(image, ROAD_CORE_WIDTH, Color("d89e35"))
	_draw_entry_and_base(image, mode != "actual_density")
	if mode == "debug":
		_draw_debug(image)
	elif mode == "deploy":
		_draw_deploy_overlay(image)
	elif mode == "density":
		_draw_towers(image)
		_draw_enemies(image)
	elif mode == "actual_density":
		_draw_actual_wip_density(image)
	return image


func _draw_road(image: Image, width: float, color: Color) -> void:
	for segment: Dictionary in _straight_segments:
		_draw_thick_segment(image, segment["start"] as Vector2, segment["end"] as Vector2, width, color)
	for arc_spec: Dictionary in _arc_specs:
		_draw_arc_band(image, arc_spec, width, color)


func _draw_thick_segment(image: Image, start: Vector2, end: Vector2, width: float, color: Color) -> void:
	var half: float = width * 0.5
	if is_equal_approx(start.x, end.x):
		_draw_rect_filled(image, Rect2(start.x - half, minf(start.y, end.y), width, absf(end.y - start.y)), color)
	else:
		_draw_rect_filled(image, Rect2(minf(start.x, end.x), start.y - half, absf(end.x - start.x), width), color)


func _draw_arc_band(image: Image, arc_spec: Dictionary, width: float, color: Color) -> void:
	var center: Vector2 = arc_spec["center"] as Vector2
	var radius: float = float(arc_spec["radius"])
	var half: float = width * 0.5
	var start_angle: float = float(arc_spec["start_angle"])
	var end_angle: float = float(arc_spec["end_angle"])
	var outer: float = radius + half
	var inner: float = maxf(0.0, radius - half)
	for y: int in range(maxi(0, floori(center.y - outer)), mini(image.get_height(), ceili(center.y + outer + 1.0))):
		for x: int in range(maxi(0, floori(center.x - outer)), mini(image.get_width(), ceili(center.x + outer + 1.0))):
			var offset: Vector2 = Vector2(x, y) - center
			var distance: float = offset.length()
			if distance >= inner and distance <= outer and _angle_within_arc(offset.angle(), start_angle, end_angle):
				image.set_pixel(x, y, color)


func _angle_within_arc(angle: float, start_angle: float, end_angle: float) -> bool:
	var signed_span: float = wrapf(end_angle - start_angle, -TAU, TAU)
	if signed_span >= 0.0:
		return wrapf(angle - start_angle, 0.0, TAU) <= signed_span + 0.01
	return wrapf(start_angle - angle, 0.0, TAU) <= -signed_span + 0.01


func _draw_entry_and_base(image: Image, draw_base_placeholder: bool = true) -> void:
	_draw_rect_filled(image, ENTRY_RESERVATION, Color("59627a"))
	_draw_rect_outline(image, ENTRY_RESERVATION, Color("c3d6f4"), 4)
	if draw_base_placeholder:
		_draw_rect_filled(image, _base_visual_rect, Color("d8749f"))
		_draw_rect_outline(image, _base_visual_rect, Color("f7b9d0"), 4)


func _draw_debug(image: Image) -> void:
	_draw_edge_reserve_overlay(image)
	for point: Vector2 in _centerline:
		_draw_circle(image, point, 4.0, Color("58e4ff"), true, 1)
	for segment: Dictionary in _straight_segments:
		_draw_line(image, segment["start"] as Vector2, segment["end"] as Vector2, Color("5cecff"), 3)
	for arc_spec: Dictionary in _arc_specs:
		var center: Vector2 = arc_spec["center"] as Vector2
		_draw_circle(image, center, 5.0, Color("ff7d4d"), true, 1)
	_draw_rect_outline(image, _loop_a_area, Color("89f5a8"), 4)
	_draw_rect_outline(image, _loop_b_area, Color("89f5a8"), 4)
	_draw_rect_outline(image, _base_reservation, Color("ff7056"), 3)


func _draw_deploy_overlay(image: Image) -> void:
	_draw_edge_reserve_overlay(image)
	_draw_rect_outline(image, INTERIOR_GROUND, Color("9af2b9"), 3)
	_draw_rect_outline(image, ENTRY_RESERVATION, Color("ff6f5c"), 3)
	_draw_rect_outline(image, _base_reservation, Color("ff6f5c"), 3)


func _draw_edge_reserve_overlay(image: Image) -> void:
	var color: Color = Color(0.72, 0.34, 0.82, 0.24)
	_draw_rect_filled(image, Rect2(0, 0, CANVAS_SIZE.x, EDGE_RESERVE_TOP), color)
	_draw_rect_filled(image, Rect2(0, CANVAS_SIZE.y - EDGE_RESERVE_BOTTOM, CANVAS_SIZE.x, EDGE_RESERVE_BOTTOM), color)
	_draw_rect_filled(image, Rect2(0, 0, EDGE_RESERVE_LEFT, CANVAS_SIZE.y), color)
	_draw_rect_filled(image, Rect2(CANVAS_SIZE.x - EDGE_RESERVE_RIGHT, 0, EDGE_RESERVE_RIGHT, CANVAS_SIZE.y), color)


func _draw_towers(image: Image) -> void:
	for index: int in TOWER_SAMPLES.size():
		var position: Vector2 = TOWER_SAMPLES[index]
		var bounds: Rect2 = Rect2(position + MEDIUM_ENVELOPE.position, MEDIUM_ENVELOPE.size)
		_draw_rect_filled(image, bounds, Color(0.30, 0.82, 0.90, 0.68))
		_draw_rect_outline(image, bounds, Color("93f4ff"), 3)
		_draw_circle(image, position, 22.32, Color("2b88aa"), true, 1)
		_draw_circle(image, position, 180.0, Color(0.45, 0.9, 0.9, 0.22), false, 2)


func _draw_enemies(image: Image) -> void:
	for ratio: float in ENEMY_RATIOS:
		var center: Vector2 = _curve.sample_baked(_path_length * ratio, true)
		_draw_ellipse(image, center, Vector2(CURRENT_SLIME_WIDTH, CURRENT_SLIME_HEIGHT) * 0.5, Color(0.96, 0.78, 0.26, 0.84), true, 1)
		_draw_ellipse(image, center, Vector2(NORMAL_ENEMY_REVIEW_DIAMETER, NORMAL_ENEMY_REVIEW_DIAMETER) * 0.5, Color("ffe6a1"), false, 2)


func _draw_actual_wip_density(image: Image) -> void:
	_draw_actual_tower_proxies(image)
	_draw_actual_slime_wip(image)
	_draw_actual_base_wip(image)


func _draw_actual_tower_proxies(image: Image) -> void:
	var scaled_proxy: Image = _scaled_image(_tower_proxy_image, TOWER_PROXY_RUNTIME_SCALE)
	for foot_anchor: Vector2 in TOWER_SAMPLES:
		var envelope: Rect2 = Rect2(foot_anchor + MEDIUM_ENVELOPE.position, MEDIUM_ENVELOPE.size)
		_blend_image(image, scaled_proxy, envelope.position)
		_draw_rect_outline(image, envelope, Color(0.58, 0.96, 1.0, 0.72), 3)
		_draw_circle(image, foot_anchor, 5.0, Color("d8fbff"), true, 1)


func _draw_actual_slime_wip(image: Image) -> void:
	for index: int in ENEMY_RATIOS.size():
		var anchor: Vector2 = _curve.sample_baked(_path_length * ENEMY_RATIOS[index], true)
		var source: Image = _slime_move_images[index % _slime_move_images.size()]
		var scaled_frame: Image = _scaled_image(source, SLIME_DISPLAY_SCALE)
		var full_top_left: Vector2 = anchor + SLIME_BASE_VISUAL_POSITION - Vector2(scaled_frame.get_size()) * 0.5
		_blend_image(image, scaled_frame, full_top_left)
		var used_rect: Rect2i = source.get_used_rect()
		var alpha_bounds: Rect2 = Rect2(
			full_top_left + Vector2(used_rect.position) * SLIME_DISPLAY_SCALE,
			Vector2(used_rect.size) * SLIME_DISPLAY_SCALE
		)
		_draw_rect_outline(image, alpha_bounds, Color(1.0, 0.83, 0.35, 0.72), 2)
		_draw_circle(image, anchor, 3.0, Color("5cecff"), true, 1)


func _draw_actual_base_wip(image: Image) -> void:
	var scaled_base: Image = _scaled_image(_base_healthy_image, BASE_DISPLAY_SCALE)
	var foot_anchor: Vector2 = ORTHOGONAL_VERTICES[-1]
	var full_top_left: Vector2 = foot_anchor - BASE_FOOT_PIVOT_SOURCE * BASE_DISPLAY_SCALE
	_blend_image(image, scaled_base, full_top_left)
	_draw_rect_outline(image, _actual_base_alpha_rect(), Color(1.0, 0.56, 0.78, 0.78), 3)
	_draw_circle(image, foot_anchor, 5.0, Color("ffd4e7"), true, 1)


func _scaled_image(source: Image, scale_factor: float) -> Image:
	var scaled: Image = source.duplicate() as Image
	var target_size: Vector2i = Vector2i(
		maxi(1, roundi(float(source.get_width()) * scale_factor)),
		maxi(1, roundi(float(source.get_height()) * scale_factor))
	)
	scaled.resize(target_size.x, target_size.y, Image.INTERPOLATE_LANCZOS)
	return scaled


func _blend_image(destination: Image, source: Image, top_left: Vector2) -> void:
	destination.blend_rect(
		source,
		Rect2i(Vector2i.ZERO, source.get_size()),
		Vector2i(roundi(top_left.x), roundi(top_left.y))
	)


func _save_image(image: Image, path: String, label: String, scope: String = "core") -> void:
	_assert_result(label, image.save_png(path) == OK, path, scope)


func _output_path(filename: String) -> String:
	return _output_dir.path_join(filename)


func _draw_rect_filled(image: Image, rect: Rect2, color: Color) -> void:
	var x0: int = clampi(floori(rect.position.x), 0, image.get_width())
	var y0: int = clampi(floori(rect.position.y), 0, image.get_height())
	var x1: int = clampi(ceili(rect.end.x), 0, image.get_width())
	var y1: int = clampi(ceili(rect.end.y), 0, image.get_height())
	for y: int in range(y0, y1):
		for x: int in range(x0, x1):
			image.set_pixel(x, y, color)


func _draw_rect_outline(image: Image, rect: Rect2, color: Color, thickness: int) -> void:
	_draw_rect_filled(image, Rect2(rect.position, Vector2(rect.size.x, thickness)), color)
	_draw_rect_filled(image, Rect2(Vector2(rect.position.x, rect.end.y - thickness), Vector2(rect.size.x, thickness)), color)
	_draw_rect_filled(image, Rect2(rect.position, Vector2(thickness, rect.size.y)), color)
	_draw_rect_filled(image, Rect2(Vector2(rect.end.x - thickness, rect.position.y), Vector2(thickness, rect.size.y)), color)


func _draw_circle(image: Image, center: Vector2, radius: float, color: Color, filled: bool, thickness: int) -> void:
	var outer_squared: float = radius * radius
	var inner: float = maxf(0.0, radius - thickness)
	var inner_squared: float = inner * inner
	for y: int in range(maxi(0, floori(center.y - radius)), mini(image.get_height(), ceili(center.y + radius + 1.0))):
		for x: int in range(maxi(0, floori(center.x - radius)), mini(image.get_width(), ceili(center.x + radius + 1.0))):
			var squared_distance: float = Vector2(x, y).distance_squared_to(center)
			if squared_distance <= outer_squared and (filled or squared_distance >= inner_squared):
				image.set_pixel(x, y, color)


func _draw_ellipse(image: Image, center: Vector2, radii: Vector2, color: Color, filled: bool, thickness: int) -> void:
	var inner_radii: Vector2 = Vector2(maxf(1.0, radii.x - thickness), maxf(1.0, radii.y - thickness))
	for y: int in range(maxi(0, floori(center.y - radii.y)), mini(image.get_height(), ceili(center.y + radii.y + 1.0))):
		for x: int in range(maxi(0, floori(center.x - radii.x)), mini(image.get_width(), ceili(center.x + radii.x + 1.0))):
			var offset: Vector2 = Vector2(x, y) - center
			var outer_distance: float = (offset.x * offset.x) / (radii.x * radii.x) + (offset.y * offset.y) / (radii.y * radii.y)
			var inner_distance: float = (offset.x * offset.x) / (inner_radii.x * inner_radii.x) + (offset.y * offset.y) / (inner_radii.y * inner_radii.y)
			if outer_distance <= 1.0 and (filled or inner_distance >= 1.0):
				image.set_pixel(x, y, color)


func _draw_line(image: Image, start: Vector2, end: Vector2, color: Color, thickness: int) -> void:
	var delta: Vector2 = end - start
	var steps: int = maxi(1, ceili(maxf(absf(delta.x), absf(delta.y))))
	for step: int in range(steps + 1):
		var point: Vector2 = start.lerp(end, float(step) / float(steps))
		for offset_y: int in range(-thickness / 2, thickness / 2 + 1):
			for offset_x: int in range(-thickness / 2, thickness / 2 + 1):
				var x: int = roundi(point.x) + offset_x
				var y: int = roundi(point.y) + offset_y
				if x >= 0 and x < image.get_width() and y >= 0 and y < image.get_height():
					image.set_pixel(x, y, color)


func _assert_result(name: String, passed: bool, detail: String = "", scope: String = "core") -> void:
	_results.append({"name": name, "passed": passed, "detail": detail, "scope": scope})


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result["passed"]):
			return false
	return true


func _print_results() -> void:
	var passed_count: int = 0
	var core_count: int = 0
	var core_passed: int = 0
	var actual_count: int = 0
	var actual_passed: int = 0
	for result: Dictionary in _results:
		var passed: bool = bool(result["passed"])
		var scope: String = String(result.get("scope", "core"))
		passed_count += 1 if passed else 0
		if scope == "actual":
			actual_count += 1
			actual_passed += 1 if passed else 0
		else:
			core_count += 1
			core_passed += 1 if passed else 0
		print("%s %s :: %s" % ["PASS" if passed else "FAIL", String(result["name"]), String(result["detail"])])
	var areas: Dictionary = _metrics.get("areas", {}) as Dictionary
	if not areas.is_empty():
		var canvas_area: float = CANVAS_RECT.get_area()
		print("CH01_ROUTE_V4_R4_104 metrics path_length=%.2fpx travel_140=%.2fs min_nonadjacent=%.2fpx visual_clearance=%.2fpx" % [_path_length, _path_length / ENEMY_SPEED_REFERENCE, float(_metrics["minimum_non_adjacent_centerline_distance"]), float(_metrics["minimum_non_adjacent_visual_clearance"])])
		for key: String in areas:
			print("CH01_ROUTE_V4_R4_104 area %s=%.0fpx2 (%.2f%%)" % [key, float(areas[key]), float(areas[key]) / canvas_area * 100.0])
		print("CH01_ROUTE_V4_R4_104 loop_a_candidate=%.0fpx2 loop_b_candidate=%.0fpx2" % [float(_metrics["loop_a_deploy_area"]), float(_metrics["loop_b_deploy_area"])])
		var clearances: Dictionary = _metrics["edge_reserve_clearances"] as Dictionary
		print("CH01_ROUTE_V4_R4_104 edge_reserve_clearance left=%.2fpx right=%.2fpx top=%.2fpx bottom=%.2fpx entry_base_connectors=exempt" % [float(clearances["left"]), float(clearances["right"]), float(clearances["top"]), float(clearances["bottom"])])
		print("CH01_ROUTE_V4_R4_104 topology readable_return_loops=%d self_intersections=%d branches=%d loop_balance=%.3f" % [_readable_return_loops.size(), _self_intersection_count(), _ordered_path_branch_count(), float(_metrics["loop_balance_ratio"])])
		print("CH01_ROUTE_V4_R4_104 radii=%s tangents=%s normal_cap_overhang_per_side=%.4fpx" % [str(_arc_radius_values()), str(_segment_tangent_lengths()), _normal_cap_overhang_per_side()])
	print("CH01_ROUTE_V4_R4_104 core_tests=%d pass=%d fail=%d" % [core_count, core_passed, core_count - core_passed])
	if _actual_wip_enabled:
		var actual_status: String = "PASS" if actual_count > 0 and actual_passed == actual_count else "FAIL"
		print("CH01_ROUTE_V4_R4_104 actual_wip_composite=%s tests=%d pass=%d fail=%d" % [actual_status, actual_count, actual_passed, actual_count - actual_passed])
	else:
		print("CH01_ROUTE_V4_R4_104 actual_wip_composite=SKIPPED (optional tower proxy was not provided / 未提供可选代理)")
	print("CH01_ROUTE_V4_R4_104_GRAYBOX tests=%d pass=%d fail=%d" % [_results.size(), passed_count, _results.size() - passed_count])
	print("CH01_ROUTE_V4_R4_104 visual_semantic_review=REPORT_ONLY candidate route only; no art or Demo acceptance implied")

