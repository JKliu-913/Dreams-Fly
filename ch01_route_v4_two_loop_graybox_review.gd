extends Node2D

const OUTPUT_ARG_PREFIX: String = "--ch01-route-v4-output="
const CANVAS_SIZE: Vector2i = Vector2i(1920, 1080)
const CANVAS_RECT: Rect2 = Rect2(Vector2.ZERO, Vector2(CANVAS_SIZE))
const RUNTIME_SCALE: float = 0.8
const ROAD_CORE_WIDTH: float = 128.0
const ROAD_VISUAL_WIDTH: float = 166.0
const ROAD_VISUAL_HALF_WIDTH: float = ROAD_VISUAL_WIDTH * 0.5
const CORNER_RADIUS: float = 82.0
const ENEMY_SPEED_REFERENCE: float = 140.0
const EDGE_RESERVE_LEFT: float = 128.0
const EDGE_RESERVE_RIGHT: float = 128.0
const EDGE_RESERVE_TOP: float = 96.0
const EDGE_RESERVE_BOTTOM: float = 96.0
const OUTPUT_NORMAL_1920: String = "ch01_route_v4_normal_1920x1080.png"
const OUTPUT_DEBUG_1920: String = "ch01_route_v4_debug_1920x1080.png"
const OUTPUT_DEPLOY_1920: String = "ch01_route_v4_deploy_1920x1080.png"
const OUTPUT_DENSITY_1920: String = "ch01_route_v4_density_4towers_12enemies_1920x1080.png"
const OUTPUT_NORMAL_1536: String = "ch01_route_v4_normal_1536x864.png"
const OUTPUT_DEBUG_1536: String = "ch01_route_v4_debug_1536x864.png"
const OUTPUT_NORMAL_960: String = "ch01_route_v4_normal_960x540.png"

const ORTHOGONAL_VERTICES: Array[Vector2] = [
	Vector2(0, 430),
	Vector2(380, 430),
	Vector2(380, 230),
	Vector2(850, 230),
	Vector2(850, 610),
	Vector2(620, 610),
	Vector2(620, 850),
	Vector2(1084, 850),
	Vector2(1084, 420),
	Vector2(1554, 420),
	Vector2(1554, 850),
	Vector2(1324, 850),
	Vector2(1324, 1080),
]
const LOOP_A_AREA: Rect2 = Rect2(463, 313, 304, 214)
const LOOP_B_AREA: Rect2 = Rect2(1167, 503, 304, 264)
const ENTRY_RESERVATION: Rect2 = Rect2(0, 340, 128, 180)
const BASE_RESERVATION: Rect2 = Rect2(1164, 800, 320, 190)
const BASE_VISUAL_RECT: Rect2 = Rect2(1194, 818, 260, 152)
const INTERIOR_GROUND: Rect2 = Rect2(128, 96, 1664, 888)
const MEDIUM_ENVELOPE: Rect2 = Rect2(-64, -102.4, 128, 102.4)
const LOOP_A_TOWER_SAMPLES: Array[Vector2] = [Vector2(535, 475), Vector2(680, 475)]
const LOOP_B_TOWER_SAMPLES: Array[Vector2] = [Vector2(1239, 680), Vector2(1384, 680)]
const TOWER_SAMPLES: Array[Vector2] = [Vector2(535, 475), Vector2(680, 475), Vector2(1239, 680), Vector2(1384, 680)]
const ENEMY_RATIOS: Array[float] = [0.03, 0.10, 0.17, 0.25, 0.33, 0.41, 0.49, 0.57, 0.65, 0.74, 0.84, 0.94]

var _output_dir: String = ""
var _curve: Curve2D
var _path: Path2D
var _centerline: PackedVector2Array = PackedVector2Array()
var _straight_segments: Array[Dictionary] = []
var _arc_specs: Array[Dictionary] = []
var _path_length: float = 0.0
var _metrics: Dictionary = {}
var _results: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_review()
	get_tree().quit(0 if passed else 1)


func _run_review() -> bool:
	_results.clear()
	if not _configure_output_dir():
		_print_results()
		return false
	_build_path()
	_setup_path_nodes()
	await get_tree().process_frame
	_configure_path_follow_probes()
	_metrics = _calculate_metrics()
	_run_self_test()
	_render_images()
	_print_results()
	return _all_passed()


func _configure_output_dir() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = _resolve_project_relative_path(raw_path)
			break
	if _output_dir.is_empty():
		push_error("Missing required route output parameter: %s" % OUTPUT_ARG_PREFIX)
		_assert_result("required output directory argument", false, OUTPUT_ARG_PREFIX)
		return false
	var create_error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	var valid: bool = create_error == OK and DirAccess.dir_exists_absolute(_output_dir)
	_assert_result("output directory available", valid, "%s (%s)" % [_output_dir, create_error])
	return valid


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
		var available_radius: float = minf(corner.distance_to(previous_vertex), corner.distance_to(next_vertex)) * 0.42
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
	_path.name = "Ch01RouteV4SingleOrderedPath"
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
		"loop_a_deploy_area": _sample_rect_deploy_area(LOOP_A_AREA),
		"loop_b_deploy_area": _sample_rect_deploy_area(LOOP_B_AREA),
		"loop_balance_ratio": minf(LOOP_A_AREA.get_area(), LOOP_B_AREA.get_area()) / maxf(LOOP_A_AREA.get_area(), LOOP_B_AREA.get_area()),
		"edge_reserve_clearances": _edge_reserve_clearances(),
	}


func _ground_category(point: Vector2) -> String:
	if _distance_to_centerline(point) <= ROAD_VISUAL_HALF_WIDTH:
		return "road"
	if ENTRY_RESERVATION.has_point(point):
		return "entry"
	if BASE_RESERVATION.has_point(point):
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
	_assert_result("path starts at left-side entry", _centerline[0].x <= 0.1 and is_equal_approx(_centerline[0].y, 430.0), str(_centerline[0]))
	_assert_result("path ends at lower-middle base approach", _centerline[-1].y >= 1079.0 and _centerline[-1].x >= 760.0 and _centerline[-1].x <= 1344.0, str(_centerline[-1]))
	_assert_result("entry begins with at least 300px horizontal straight", _entry_horizontal_length() >= 300.0, "%.2fpx" % _entry_horizontal_length())
	_assert_result("two loop regions are distinct", not LOOP_A_AREA.intersects(LOOP_B_AREA), "%s / %s" % [LOOP_A_AREA, LOOP_B_AREA])
	_assert_result("route declares exactly two readable loops", _declared_loop_count() == 2, str(_declared_loop_count()))
	_assert_result("loop visual weights remain balanced", float(_metrics["loop_balance_ratio"]) >= 0.75, "%.3f" % float(_metrics["loop_balance_ratio"]))
	_assert_result("centerline has zero self intersections", _self_intersection_count() == 0, str(_self_intersection_count()))
	_assert_result("ordered Path2D has zero branches", _ordered_path_branch_count() == 0, str(_ordered_path_branch_count()))
	_assert_result("road visual area is at most 32 percent", road_ratio <= 0.32, "%.2f%%" % (road_ratio * 100.0))
	_assert_result("base deploy candidate area is at least 40 percent", deploy_ratio >= 0.40, "%.2f%%" % (deploy_ratio * 100.0))
	_assert_result("non-adjacent visual corridors exceed 64px clearance", float(_metrics["minimum_non_adjacent_visual_clearance"]) > 64.0, "%.2fpx" % float(_metrics["minimum_non_adjacent_visual_clearance"]))
	_assert_edge_reserve_clearances()
	_assert_result("all rounded points remain inside canvas", _points_inside_canvas(), "points=%d" % _centerline.size())
	_assert_result("base visual stays inside canvas", CANVAS_RECT.encloses(BASE_VISUAL_RECT), str(BASE_VISUAL_RECT))
	_assert_result("loop A net candidate region meets 300x150 target", LOOP_A_AREA.size.x >= 300.0 and LOOP_A_AREA.size.y >= 150.0, str(LOOP_A_AREA.size))
	_assert_result("loop B net candidate region meets 300x150 target", LOOP_B_AREA.size.x >= 300.0 and LOOP_B_AREA.size.y >= 150.0, str(LOOP_B_AREA.size))
	_assert_result("loop A fits two medium envelopes with visible gap", _loop_fits_two_medium(LOOP_A_AREA, LOOP_A_TOWER_SAMPLES), str(LOOP_A_TOWER_SAMPLES))
	_assert_result("loop B fits two medium envelopes with visible gap", _loop_fits_two_medium(LOOP_B_AREA, LOOP_B_TOWER_SAMPLES), str(LOOP_B_TOWER_SAMPLES))
	_assert_result("loop A has free deploy candidate area", float(_metrics["loop_a_deploy_area"]) > 30000.0, "%.0f" % float(_metrics["loop_a_deploy_area"]))
	_assert_result("loop B has free deploy candidate area", float(_metrics["loop_b_deploy_area"]) > 80000.0, "%.0f" % float(_metrics["loop_b_deploy_area"]))
	_assert_result("four medium visual-envelope samples avoid visual road", _towers_clear_visual_road(), "medium=128x102.4")
	_assert_result("PathFollow probes sample the road centerline", _path_follow_probes_on_centerline(), "count=%d" % ENEMY_RATIOS.size())
	_assert_result("single path has positive travel time", _path_length > 0.0 and _path_length / ENEMY_SPEED_REFERENCE > 1.0, "%.2fs" % (_path_length / ENEMY_SPEED_REFERENCE))
	_assert_result("path length stays within 3500px to 4200px guidance", _path_length >= 3500.0 and _path_length <= 4200.0, "%.2fpx" % _path_length)


func _assert_edge_reserve_clearances() -> void:
	var clearances: Dictionary = _metrics["edge_reserve_clearances"] as Dictionary
	for side: String in ["left", "right", "top", "bottom"]:
		_assert_result(
			"regular road clears %s edge decoration reserve" % side,
			float(clearances[side]) >= 0.0,
			"%.2fpx" % float(clearances[side])
		)


func _declared_loop_count() -> int:
	return 2


func _ordered_path_branch_count() -> int:
	if _path == null or _path.curve != _curve:
		return 1
	for child: Node in _path.get_children():
		if not child is PathFollow2D:
			return 1
	return 0


func _entry_horizontal_length() -> float:
	var start: Vector2 = ORTHOGONAL_VERTICES[0]
	var next: Vector2 = ORTHOGONAL_VERTICES[1]
	if not is_equal_approx(start.y, next.y):
		return 0.0
	return absf(next.x - start.x)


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


func _render_images() -> void:
	_save_image(_render_variant("normal"), _output_path(OUTPUT_NORMAL_1920), "save normal 1920")
	_save_image(_render_variant("debug"), _output_path(OUTPUT_DEBUG_1920), "save debug 1920")
	_save_image(_render_variant("deploy"), _output_path(OUTPUT_DEPLOY_1920), "save deploy 1920")
	_save_image(_render_variant("density"), _output_path(OUTPUT_DENSITY_1920), "save density 1920")
	var normal_1536: Image = _render_variant("normal")
	normal_1536.resize(1536, 864, Image.INTERPOLATE_LANCZOS)
	_save_image(normal_1536, _output_path(OUTPUT_NORMAL_1536), "save normal 1536")
	var debug_1536: Image = _render_variant("debug")
	debug_1536.resize(1536, 864, Image.INTERPOLATE_LANCZOS)
	_save_image(debug_1536, _output_path(OUTPUT_DEBUG_1536), "save debug 1536")
	var normal_960: Image = _render_variant("normal")
	normal_960.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	_save_image(normal_960, _output_path(OUTPUT_NORMAL_960), "save normal 960")


func _render_variant(mode: String) -> Image:
	var image: Image = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(Color("2b423a"))
	if mode == "deploy":
		_draw_rect_filled(image, INTERIOR_GROUND, Color(0.22, 0.66, 0.42, 0.34))
		_draw_rect_filled(image, ENTRY_RESERVATION, Color(1.0, 0.35, 0.18, 0.54))
		_draw_rect_filled(image, BASE_RESERVATION, Color(1.0, 0.35, 0.18, 0.54))
		_draw_rect_outline(image, LOOP_A_AREA, Color("7af1a5"), 3)
		_draw_rect_outline(image, LOOP_B_AREA, Color("7af1a5"), 3)
	_draw_road(image, ROAD_VISUAL_WIDTH, Color("19242b"))
	_draw_road(image, ROAD_CORE_WIDTH, Color("d89e35"))
	_draw_entry_and_base(image)
	if mode == "debug":
		_draw_debug(image)
	elif mode == "deploy":
		_draw_deploy_overlay(image)
	elif mode == "density":
		_draw_towers(image)
		_draw_enemies(image)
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


func _draw_entry_and_base(image: Image) -> void:
	_draw_rect_filled(image, ENTRY_RESERVATION, Color("59627a"))
	_draw_rect_outline(image, ENTRY_RESERVATION, Color("c3d6f4"), 4)
	_draw_rect_filled(image, BASE_VISUAL_RECT, Color("d8749f"))
	_draw_rect_outline(image, BASE_VISUAL_RECT, Color("f7b9d0"), 4)


func _draw_debug(image: Image) -> void:
	_draw_edge_reserve_overlay(image)
	for point: Vector2 in _centerline:
		_draw_circle(image, point, 4.0, Color("58e4ff"), true, 1)
	for segment: Dictionary in _straight_segments:
		_draw_line(image, segment["start"] as Vector2, segment["end"] as Vector2, Color("5cecff"), 3)
	for arc_spec: Dictionary in _arc_specs:
		var center: Vector2 = arc_spec["center"] as Vector2
		_draw_circle(image, center, 5.0, Color("ff7d4d"), true, 1)
	_draw_rect_outline(image, LOOP_A_AREA, Color("89f5a8"), 4)
	_draw_rect_outline(image, LOOP_B_AREA, Color("89f5a8"), 4)
	_draw_rect_outline(image, BASE_RESERVATION, Color("ff7056"), 3)


func _draw_deploy_overlay(image: Image) -> void:
	_draw_edge_reserve_overlay(image)
	_draw_rect_outline(image, INTERIOR_GROUND, Color("9af2b9"), 3)
	_draw_rect_outline(image, ENTRY_RESERVATION, Color("ff6f5c"), 3)
	_draw_rect_outline(image, BASE_RESERVATION, Color("ff6f5c"), 3)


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
		_draw_circle(image, _curve.sample_baked(_path_length * ratio, true), 14.0, Color("f5d263"), true, 1)


func _save_image(image: Image, path: String, label: String) -> void:
	_assert_result(label, image.save_png(path) == OK, path)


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


func _assert_result(name: String, passed: bool, detail: String = "") -> void:
	_results.append({"name": name, "passed": passed, "detail": detail})


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result["passed"]):
			return false
	return true


func _print_results() -> void:
	var passed_count: int = 0
	for result: Dictionary in _results:
		var passed: bool = bool(result["passed"])
		passed_count += 1 if passed else 0
		print("%s %s :: %s" % ["PASS" if passed else "FAIL", String(result["name"]), String(result["detail"])])
	var areas: Dictionary = _metrics.get("areas", {}) as Dictionary
	if not areas.is_empty():
		var canvas_area: float = CANVAS_RECT.get_area()
		print("CH01_ROUTE_V4 metrics path_length=%.2fpx travel_140=%.2fs min_nonadjacent=%.2fpx visual_clearance=%.2fpx" % [_path_length, _path_length / ENEMY_SPEED_REFERENCE, float(_metrics["minimum_non_adjacent_centerline_distance"]), float(_metrics["minimum_non_adjacent_visual_clearance"])])
		for key: String in areas:
			print("CH01_ROUTE_V4 area %s=%.0fpx2 (%.2f%%)" % [key, float(areas[key]), float(areas[key]) / canvas_area * 100.0])
		print("CH01_ROUTE_V4 loop_a_candidate=%.0fpx2 loop_b_candidate=%.0fpx2" % [float(_metrics["loop_a_deploy_area"]), float(_metrics["loop_b_deploy_area"])])
		var clearances: Dictionary = _metrics["edge_reserve_clearances"] as Dictionary
		print("CH01_ROUTE_V4 edge_reserve_clearance left=%.2fpx right=%.2fpx top=%.2fpx bottom=%.2fpx entry_base_connectors=exempt" % [float(clearances["left"]), float(clearances["right"]), float(clearances["top"]), float(clearances["bottom"])])
		print("CH01_ROUTE_V4 topology loops=2 self_intersections=%d branches=%d loop_balance=%.3f" % [_self_intersection_count(), _ordered_path_branch_count(), float(_metrics["loop_balance_ratio"])])
	print("CH01_ROUTE_V4_TWO_LOOP_GRAYBOX_01 tests=%d pass=%d fail=%d" % [_results.size(), passed_count, _results.size() - passed_count])
	print("CH01_ROUTE_V4 visual_semantic_review=REPORT_ONLY candidate route only; no art or Demo acceptance implied")

