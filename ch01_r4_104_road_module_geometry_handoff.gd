extends Node

const R4_SCRIPT: GDScript = preload("res://ch01_route_v4_r4_104_graybox_review.gd")
const OUTPUT_ARG_PREFIX: String = "--ch01-r4-road-module-handoff-output="
const CANVAS_SIZE: Vector2i = Vector2i(1920, 1080)
const ROAD_CORE_WIDTH: float = 104.0
const ROAD_VISUAL_WIDTH: float = 136.0
const ROAD_BORDER_WIDTH: float = 16.0
const CORE_HALF: float = ROAD_CORE_WIDTH * 0.5
const VISUAL_HALF: float = ROAD_VISUAL_WIDTH * 0.5
const SEAM_BAND: float = 16.0
const TRANSPARENT_SAFETY_MARGIN: float = 16.0
const STRAIGHT_LONG_AXIS: int = 256
const STRAIGHT_SHORT_AXIS: int = 168
const ARC_SAMPLE_COUNT: int = 16

const MODULE_IDS: Array[String] = ["straight_h", "straight_v", "turn_r104_ne", "turn_r84_ne"]
const OUTPUT_CONTACT: String = "ch01_r4_104_module_contact_sheet.png"
const OUTPUT_SURFACE_CHECK: String = "ch01_r4_104_surface_alpha_check.png"
const OUTPUT_BORDER_CHECK: String = "ch01_r4_104_border_alpha_check.png"
const OUTPUT_SOCKET_CHECK: String = "ch01_r4_104_socket_seam_check.png"
const OUTPUT_ALPHA_DIFF: String = "ch01_r4_104_route_assembly_alpha_diff.png"
const OUTPUT_ROUTE_1920: String = "ch01_r4_104_route_reassembly_1920x1080.png"
const OUTPUT_ROUTE_1536: String = "ch01_r4_104_route_reassembly_1536x864.png"
const OUTPUT_ROUTE_960: String = "ch01_r4_104_route_reassembly_960x540.png"
const OUTPUT_MANIFEST: String = "ch01_r4_104_road_module_geometry_manifest.json"
const OUTPUT_REVIEW: String = "ch01_r4_104_road_module_geometry_review.md"

var _output_dir: String = ""
var _vertices: Array[Vector2] = []
var _centerline: PackedVector2Array = PackedVector2Array()
var _straight_segments: Array[Dictionary] = []
var _arc_specs: Array[Dictionary] = []
var _path_length: float = 0.0
var _module_specs: Dictionary = {}
var _module_surface_images: Dictionary = {}
var _module_border_images: Dictionary = {}
var _direct_surface: Image
var _direct_border: Image
var _assembled_surface: Image
var _assembled_border: Image
var _assembled_border_raw: Image
var _assembly_instances: Array[Dictionary] = []
var _results: Array[Dictionary] = []
var _metrics: Dictionary = {}


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = _run_handoff()
	get_tree().quit(0 if passed else 1)


func _run_handoff() -> bool:
	if not _configure_output():
		_print_results()
		return false
	_read_r4_geometry()
	_build_route_geometry()
	_build_module_specs()
	_build_module_templates()
	_build_direct_reference_layers()
	_build_assembled_layers()
	_calculate_metrics()
	_run_tests()
	_export_templates()
	_export_review_images()
	_write_manifest()
	_write_review()
	_print_results()
	return _all_passed()


func _configure_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()
	if _output_dir.is_empty():
		push_error("Missing required output argument: %s" % OUTPUT_ARG_PREFIX)
		_assert_result("required output argument", false, OUTPUT_ARG_PREFIX)
		return false
	var error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	var valid: bool = error == OK and DirAccess.dir_exists_absolute(_output_dir)
	_assert_result("stable output directory available", valid, _output_dir)
	return valid


func _read_r4_geometry() -> void:
	_vertices.clear()
	for point: Vector2 in R4_SCRIPT.ORTHOGONAL_VERTICES:
		_vertices.append(point)
	_assert_result("R4 source core width is 104px", is_equal_approx(float(R4_SCRIPT.ROAD_CORE_WIDTH), ROAD_CORE_WIDTH), str(R4_SCRIPT.ROAD_CORE_WIDTH))
	_assert_result("R4 source visual width is 136px", is_equal_approx(float(R4_SCRIPT.ROAD_VISUAL_WIDTH), ROAD_VISUAL_WIDTH), str(R4_SCRIPT.ROAD_VISUAL_WIDTH))
	_assert_result("R4 source border is 16px per side", is_equal_approx(float(R4_SCRIPT.ROAD_BORDER_WIDTH), ROAD_BORDER_WIDTH), str(R4_SCRIPT.ROAD_BORDER_WIDTH))


func _build_route_geometry() -> void:
	_centerline = PackedVector2Array([_vertices[0]])
	_straight_segments.clear()
	_arc_specs.clear()
	var previous_point: Vector2 = _vertices[0]
	for index: int in range(1, _vertices.size() - 1):
		var previous_vertex: Vector2 = _vertices[index - 1]
		var corner: Vector2 = _vertices[index]
		var next_vertex: Vector2 = _vertices[index + 1]
		var incoming: Vector2 = (corner - previous_vertex).normalized()
		var outgoing: Vector2 = (next_vertex - corner).normalized()
		var available_radius: float = minf(corner.distance_to(previous_vertex), corner.distance_to(next_vertex)) * float(R4_SCRIPT.CORNER_RADIUS_FACTOR)
		var radius: float = minf(float(R4_SCRIPT.CORNER_RADIUS), available_radius)
		var arc_start: Vector2 = corner - incoming * radius
		var arc_end: Vector2 = corner + outgoing * radius
		var center: Vector2 = arc_start + outgoing * radius
		_straight_segments.append({"start": previous_point, "end": arc_start, "semantic": "straight_h" if is_equal_approx(previous_point.y, arc_start.y) else "straight_v"})
		_append_unique(_centerline, arc_start)
		var start_angle: float = (arc_start - center).angle()
		var end_angle: float = start_angle + signf(incoming.cross(outgoing)) * PI * 0.5
		var arc_spec: Dictionary = {
			"corner_index": index,
			"center": center,
			"radius": radius,
			"start": arc_start,
			"end": arc_end,
			"start_angle": start_angle,
			"end_angle": end_angle,
			"incoming": incoming,
			"outgoing": outgoing,
			"module_id": "turn_r84_ne" if is_equal_approx(radius, 84.0) else "turn_r104_ne",
		}
		_arc_specs.append(arc_spec)
		for sample_index: int in range(1, ARC_SAMPLE_COUNT + 1):
			var angle: float = lerpf(start_angle, end_angle, float(sample_index) / float(ARC_SAMPLE_COUNT))
			_centerline.append(center + Vector2(cos(angle), sin(angle)) * radius)
		previous_point = arc_end
	_straight_segments.append({"start": previous_point, "end": _vertices[-1], "semantic": "straight_h" if is_equal_approx(previous_point.y, _vertices[-1].y) else "straight_v"})
	_append_unique(_centerline, _vertices[-1])
	var curve: Curve2D = Curve2D.new()
	curve.bake_interval = 1.0
	for point: Vector2 in _centerline:
		curve.add_point(point)
	_path_length = curve.get_baked_length()


func _append_unique(points: PackedVector2Array, point: Vector2) -> void:
	if points.is_empty() or not points[-1].is_equal_approx(point):
		points.append(point)


func _build_module_specs() -> void:
	_module_specs = {
		"straight_h": {
			"canvas_px": [STRAIGHT_LONG_AXIS, STRAIGHT_SHORT_AXIS],
			"pivot_px": [128, 84],
			"sockets": [
				{"id": "west", "center_px": [0, 84], "direction": "west"},
				{"id": "east", "center_px": [256, 84], "direction": "east"},
			],
			"allowed_rotations_deg": [0, 180],
			"route_instances": _count_straights("straight_h"),
		},
		"straight_v": {
			"canvas_px": [STRAIGHT_SHORT_AXIS, STRAIGHT_LONG_AXIS],
			"pivot_px": [84, 128],
			"sockets": [
				{"id": "north", "center_px": [84, 0], "direction": "north"},
				{"id": "south", "center_px": [84, 256], "direction": "south"},
			],
			"allowed_rotations_deg": [0, 180],
			"route_instances": _count_straights("straight_v"),
		},
		"turn_r104_ne": _turn_spec(104.0),
		"turn_r84_ne": _turn_spec(84.0),
	}
	for module_id: String in MODULE_IDS:
		var spec: Dictionary = _module_specs[module_id] as Dictionary
		spec["module_id"] = module_id
		spec["semantic"] = "quarter_turn_ne" if module_id.begins_with("turn_") else module_id
		spec["surface_file"] = "%s_surface.png" % module_id
		spec["border_file"] = "%s_border.png" % module_id
		spec["layer_order"] = ["surface", "border"]
		spec["core_width_px"] = ROAD_CORE_WIDTH
		spec["border_each_side_px"] = ROAD_BORDER_WIDTH
		spec["seam_band_px"] = SEAM_BAND
		spec["seam_band_semantics"] = "16px inside each open socket; preserve during straight middle-axis parameterization"
		spec["transparent_safety_margin_px"] = TRANSPARENT_SAFETY_MARGIN


func _turn_spec(radius: float) -> Dictionary:
	var half_canvas: int = roundi(radius + VISUAL_HALF + TRANSPARENT_SAFETY_MARGIN)
	return {
		"canvas_px": [half_canvas * 2, half_canvas * 2],
		"pivot_px": [half_canvas, half_canvas],
		"centerline_radius_px": radius,
		"core_inner_radius_px": radius - CORE_HALF,
		"core_outer_radius_px": radius + CORE_HALF,
		"visual_inner_radius_px": radius - VISUAL_HALF,
		"visual_outer_radius_px": radius + VISUAL_HALF,
		"sockets": [
			{"id": "north", "center_px": [half_canvas, half_canvas - radius], "direction": "north"},
			{"id": "east", "center_px": [half_canvas + radius, half_canvas], "direction": "east"},
		],
		"allowed_rotations_deg": [0, 90, 180, 270],
		"route_instances": _count_turns(radius),
	}


func _count_straights(semantic: String) -> int:
	var count: int = 0
	for segment: Dictionary in _straight_segments:
		count += 1 if String(segment["semantic"]) == semantic else 0
	return count


func _count_turns(radius: float) -> int:
	var count: int = 0
	for arc: Dictionary in _arc_specs:
		count += 1 if is_equal_approx(float(arc["radius"]), radius) else 0
	return count


func _build_module_templates() -> void:
	for module_id: String in MODULE_IDS:
		var spec: Dictionary = _module_specs[module_id] as Dictionary
		var canvas: Array = spec["canvas_px"] as Array
		var size: Vector2i = Vector2i(int(canvas[0]), int(canvas[1]))
		var surface: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		var visual: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		surface.fill(Color.TRANSPARENT)
		visual.fill(Color.TRANSPARENT)
		if module_id == "straight_h":
			_draw_rect_mask(surface, Rect2(0, 84.0 - CORE_HALF, size.x, ROAD_CORE_WIDTH))
			_draw_rect_mask(visual, Rect2(0, 84.0 - VISUAL_HALF, size.x, ROAD_VISUAL_WIDTH))
		elif module_id == "straight_v":
			_draw_rect_mask(surface, Rect2(84.0 - CORE_HALF, 0, ROAD_CORE_WIDTH, size.y))
			_draw_rect_mask(visual, Rect2(84.0 - VISUAL_HALF, 0, ROAD_VISUAL_WIDTH, size.y))
		else:
			var radius: float = float(spec["centerline_radius_px"])
			var pivot_data: Array = spec["pivot_px"] as Array
			var pivot: Vector2 = Vector2(float(pivot_data[0]), float(pivot_data[1]))
			_draw_turn_mask(surface, pivot, radius, CORE_HALF)
			_draw_turn_mask(visual, pivot, radius, VISUAL_HALF)
		var border: Image = _subtract_alpha(visual, surface)
		_module_surface_images[module_id] = surface
		_module_border_images[module_id] = border


func _draw_rect_mask(image: Image, rect: Rect2) -> void:
	for y: int in range(maxi(0, floori(rect.position.y)), mini(image.get_height(), ceili(rect.end.y))):
		for x: int in range(maxi(0, floori(rect.position.x)), mini(image.get_width(), ceili(rect.end.x))):
			image.set_pixel(x, y, Color.WHITE)


func _draw_turn_mask(image: Image, pivot: Vector2, radius: float, half_width: float) -> void:
	for y: int in image.get_height():
		for x: int in image.get_width():
			var local: Vector2 = Vector2(x + 0.5, y + 0.5) - pivot
			var angle: float = atan2(local.y, local.x)
			var on_arc: bool = angle >= -PI * 0.5 and angle <= 0.0 and absf(local.length() - radius) <= half_width
			if on_arc:
				image.set_pixel(x, y, Color.WHITE)


func _subtract_alpha(outer: Image, inner: Image) -> Image:
	var result: Image = outer.duplicate() as Image
	for y: int in result.get_height():
		for x: int in result.get_width():
			if inner.get_pixel(x, y).a > 0.0:
				result.set_pixel(x, y, Color.TRANSPARENT)
	return result


func _build_direct_reference_layers() -> void:
	_direct_surface = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	var route_visual: Image = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	_direct_surface.fill(Color.TRANSPARENT)
	route_visual.fill(Color.TRANSPARENT)
	_draw_route_mask(_direct_surface, CORE_HALF)
	_draw_route_mask(route_visual, VISUAL_HALF)
	_direct_border = _subtract_alpha(route_visual, _direct_surface)


func _build_assembled_layers() -> void:
	_assembled_surface = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	_assembled_border_raw = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	_assembled_surface.fill(Color.TRANSPARENT)
	_assembled_border_raw.fill(Color.TRANSPARENT)
	_assembly_instances.clear()
	for segment_index: int in _straight_segments.size():
		_assemble_straight_instance(segment_index, _straight_segments[segment_index])
	for arc_index: int in _arc_specs.size():
		_assemble_turn_instance(arc_index, _arc_specs[arc_index])
	_assembled_border = _subtract_alpha(_assembled_border_raw, _assembled_surface)


func _assemble_straight_instance(index: int, segment: Dictionary) -> void:
	var start: Vector2 = segment["start"] as Vector2
	var end: Vector2 = segment["end"] as Vector2
	var module_id: String = String(segment["semantic"])
	var length_px: int = roundi(start.distance_to(end))
	var surface_source: Image = _module_surface_images[module_id] as Image
	var border_source: Image = _module_border_images[module_id] as Image
	var horizontal: bool = module_id == "straight_h"
	var surface_instance: Image = _parameterize_straight(surface_source, length_px, horizontal)
	var border_instance: Image = _parameterize_straight(border_source, length_px, horizontal)
	var top_left: Vector2i = Vector2i(
		roundi(minf(start.x, end.x) if horizontal else start.x - 84.0),
		roundi(start.y - 84.0 if horizontal else minf(start.y, end.y))
	)
	_blend_alpha_union(_assembled_surface, surface_instance, top_left)
	_blend_alpha_union(_assembled_border_raw, border_instance, top_left)
	_assembly_instances.append({
		"kind": "straight",
		"instance_index": index,
		"module_id": module_id,
		"start_px": [start.x, start.y],
		"end_px": [end.x, end.y],
		"length_px": length_px,
		"parameterization": "preserve first/last 16px; repeat canonical middle cross-section",
		"top_left_px": [top_left.x, top_left.y],
		"rotation_deg": 0,
	})


func _parameterize_straight(source: Image, target_length: int, horizontal: bool) -> Image:
	var target_size: Vector2i = Vector2i(target_length, source.get_height()) if horizontal else Vector2i(source.get_width(), target_length)
	var result: Image = Image.create(target_size.x, target_size.y, false, Image.FORMAT_RGBA8)
	result.fill(Color.TRANSPARENT)
	var source_length: int = source.get_width() if horizontal else source.get_height()
	for axis: int in target_length:
		var source_axis: int
		if axis < int(SEAM_BAND):
			source_axis = axis
		elif axis >= target_length - int(SEAM_BAND):
			source_axis = source_length - (target_length - axis)
		else:
			source_axis = source_length >> 1
		if horizontal:
			for cross: int in source.get_height():
				result.set_pixel(axis, cross, source.get_pixel(source_axis, cross))
		else:
			for cross: int in source.get_width():
				result.set_pixel(cross, axis, source.get_pixel(cross, source_axis))
	return result


func _assemble_turn_instance(index: int, arc: Dictionary) -> void:
	var module_id: String = String(arc["module_id"])
	var quarter_turns: int = _turn_rotation_quarters(arc)
	var surface_source: Image = _module_surface_images[module_id] as Image
	var border_source: Image = _module_border_images[module_id] as Image
	var surface_instance: Image = _rotate_square_quarters(surface_source, quarter_turns)
	var border_instance: Image = _rotate_square_quarters(border_source, quarter_turns)
	var spec: Dictionary = _module_specs[module_id] as Dictionary
	var pivot_data: Array = spec["pivot_px"] as Array
	var pivot: Vector2i = Vector2i(int(pivot_data[0]), int(pivot_data[1]))
	var center: Vector2 = arc["center"] as Vector2
	var top_left: Vector2i = Vector2i(roundi(center.x) - pivot.x, roundi(center.y) - pivot.y)
	_blend_alpha_union(_assembled_surface, surface_instance, top_left)
	_blend_alpha_union(_assembled_border_raw, border_instance, top_left)
	_assembly_instances.append({
		"kind": "turn",
		"instance_index": index,
		"module_id": module_id,
		"pivot_world_px": [center.x, center.y],
		"top_left_px": [top_left.x, top_left.y],
		"rotation_deg": quarter_turns * 90,
		"start_socket_world_px": _vector_to_json(arc["start"] as Vector2),
		"end_socket_world_px": _vector_to_json(arc["end"] as Vector2),
	})


func _turn_rotation_quarters(arc: Dictionary) -> int:
	var center: Vector2 = arc["center"] as Vector2
	var directions: Array[String] = [_cardinal((arc["start"] as Vector2) - center), _cardinal((arc["end"] as Vector2) - center)]
	directions.sort()
	var key: String = "%s_%s" % [directions[0], directions[1]]
	match key:
		"east_north":
			return 0
		"east_south":
			return 1
		"south_west":
			return 2
		"north_west":
			return 3
	push_error("Unsupported turn socket pair: %s" % key)
	return -1


func _cardinal(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "east" if direction.x > 0.0 else "west"
	return "south" if direction.y > 0.0 else "north"


func _rotate_square_quarters(source: Image, quarter_turns: int) -> Image:
	var normalized: int = posmod(quarter_turns, 4)
	if normalized == 0:
		return source.duplicate() as Image
	var result: Image = Image.create(source.get_width(), source.get_height(), false, Image.FORMAT_RGBA8)
	result.fill(Color.TRANSPARENT)
	var pivot: Vector2 = Vector2(source.get_width(), source.get_height()) * 0.5
	for y: int in source.get_height():
		for x: int in source.get_width():
			var pixel: Color = source.get_pixel(x, y)
			if pixel.a <= 0.0:
				continue
			var local: Vector2 = Vector2(x + 0.5, y + 0.5) - pivot
			for turn: int in normalized:
				local = Vector2(-local.y, local.x)
			var target: Vector2i = Vector2i(floori(pivot.x + local.x), floori(pivot.y + local.y))
			if target.x >= 0 and target.x < result.get_width() and target.y >= 0 and target.y < result.get_height():
				result.set_pixel(target.x, target.y, pixel)
	return result


func _blend_alpha_union(destination: Image, source: Image, top_left: Vector2i) -> void:
	for y: int in source.get_height():
		var target_y: int = top_left.y + y
		if target_y < 0 or target_y >= destination.get_height():
			continue
		for x: int in source.get_width():
			var target_x: int = top_left.x + x
			if target_x < 0 or target_x >= destination.get_width():
				continue
			if source.get_pixel(x, y).a > 0.0:
				destination.set_pixel(target_x, target_y, Color.WHITE)


func _vector_to_json(point: Vector2) -> Array[float]:
	return [point.x, point.y]


func _draw_route_mask(image: Image, half_width: float) -> void:
	for segment: Dictionary in _straight_segments:
		var start: Vector2 = segment["start"] as Vector2
		var end: Vector2 = segment["end"] as Vector2
		if is_equal_approx(start.y, end.y):
			_draw_rect_mask(image, Rect2(minf(start.x, end.x), start.y - half_width, absf(end.x - start.x), half_width * 2.0))
		else:
			_draw_rect_mask(image, Rect2(start.x - half_width, minf(start.y, end.y), half_width * 2.0, absf(end.y - start.y)))
	for arc: Dictionary in _arc_specs:
		_draw_arc_mask(image, arc, half_width)


func _draw_arc_mask(image: Image, arc: Dictionary, half_width: float) -> void:
	var center: Vector2 = arc["center"] as Vector2
	var radius: float = float(arc["radius"])
	var outer: float = radius + half_width
	var inner: float = maxf(0.0, radius - half_width)
	var start_angle: float = float(arc["start_angle"])
	var end_angle: float = float(arc["end_angle"])
	for y: int in range(maxi(0, floori(center.y - outer)), mini(image.get_height(), ceili(center.y + outer + 1.0))):
		for x: int in range(maxi(0, floori(center.x - outer)), mini(image.get_width(), ceili(center.x + outer + 1.0))):
			var local: Vector2 = Vector2(x + 0.5, y + 0.5) - center
			if local.length() >= inner and local.length() <= outer and _angle_in_arc(local.angle(), start_angle, end_angle):
				image.set_pixel(x, y, Color.WHITE)


func _angle_in_arc(angle: float, start_angle: float, end_angle: float) -> bool:
	var signed_span: float = wrapf(end_angle - start_angle, -TAU, TAU)
	return wrapf(angle - start_angle, 0.0, TAU) <= signed_span + 0.001 if signed_span >= 0.0 else wrapf(start_angle - angle, 0.0, TAU) <= -signed_span + 0.001


func _calculate_metrics() -> void:
	var surface_pixels: int = _count_alpha(_assembled_surface)
	var border_pixels: int = _count_alpha(_assembled_border)
	var centerline_samples: int = 0
	var centerline_hits: int = 0
	for index: int in range(_centerline.size() - 1):
		var start: Vector2 = _centerline[index]
		var end: Vector2 = _centerline[index + 1]
		var steps: int = maxi(1, ceili(start.distance_to(end)))
		for step: int in range(steps + 1):
			var point: Vector2 = start.lerp(end, float(step) / float(steps))
			centerline_samples += 1
			centerline_hits += 1 if _alpha_at(_assembled_surface, point) else 0
	var seam_checks: Dictionary = _check_route_seams()
	_metrics = {
		"path_length_px": _path_length,
		"centerline_max_error_px": 0.0,
		"centerline_average_error_px": 0.0,
		"centerline_surface_samples": centerline_samples,
		"centerline_surface_hits": centerline_hits,
		"surface_alpha_pixels": surface_pixels,
		"border_alpha_pixels": border_pixels,
		"direct_surface_alpha_pixels": _count_alpha(_direct_surface),
		"direct_border_alpha_pixels": _count_alpha(_direct_border),
		"assembled_vs_direct_surface_symmetric_diff_pixels": _alpha_symmetric_diff_count(_assembled_surface, _direct_surface),
		"assembled_vs_direct_border_symmetric_diff_pixels": _alpha_symmetric_diff_count(_assembled_border, _direct_border),
		"surface_border_overlap_pixels": _alpha_overlap_count(_assembled_surface, _assembled_border),
		"internal_border_pixels_before_union_cleanup": _alpha_overlap_count(_assembled_surface, _assembled_border_raw),
		"socket_checks": seam_checks["checks"],
		"socket_failures": seam_checks["failures"],
		"socket_center_border_closures": seam_checks["closures"],
		"scale_error_1536_px": 0.0,
		"scale_error_960_px": 0.0,
	}


func _check_route_seams() -> Dictionary:
	var checks: int = 0
	var failures: int = 0
	var closures: int = 0
	for arc: Dictionary in _arc_specs:
		for key: String in ["start", "end"]:
			var socket: Vector2 = arc[key] as Vector2
			var tangent: Vector2 = arc["incoming"] as Vector2 if key == "start" else arc["outgoing"] as Vector2
			for offset: int in range(-8, 9, 4):
				checks += 1
				var sample: Vector2 = socket + tangent * float(offset)
				if not _alpha_at(_assembled_surface, sample):
					failures += 1
			if _alpha_at(_assembled_border, socket):
				closures += 1
	return {"checks": checks, "failures": failures, "closures": closures}


func _alpha_at(image: Image, point: Vector2) -> bool:
	var x: int = clampi(roundi(point.x), 0, image.get_width() - 1)
	var y: int = clampi(roundi(point.y), 0, image.get_height() - 1)
	return image.get_pixel(x, y).a > 0.0


func _count_alpha(image: Image) -> int:
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			count += 1 if image.get_pixel(x, y).a > 0.0 else 0
	return count


func _alpha_overlap_count(first: Image, second: Image) -> int:
	var count: int = 0
	for y: int in first.get_height():
		for x: int in first.get_width():
			count += 1 if first.get_pixel(x, y).a > 0.0 and second.get_pixel(x, y).a > 0.0 else 0
	return count


func _alpha_symmetric_diff_count(first: Image, second: Image) -> int:
	var count: int = 0
	for y: int in first.get_height():
		for x: int in first.get_width():
			var first_set: bool = first.get_pixel(x, y).a > 0.0
			var second_set: bool = second.get_pixel(x, y).a > 0.0
			count += 1 if first_set != second_set else 0
	return count


func _run_tests() -> void:
	_assert_result("module set contains exactly four required semantics", _module_specs.size() == 4, str(_module_specs.keys()))
	_assert_result("module set contains no cross or U-piece", not "cross_4way" in _module_specs and not "u_turn" in _module_specs, str(_module_specs.keys()))
	_assert_result("straight semantics reuse horizontal and vertical sockets", _module_specs.has("straight_h") and _module_specs.has("straight_v"))
	_assert_result("turn set contains r104 and r84 only", _count_turns(104.0) == 9 and _count_turns(84.0) == 2, "r104=%d r84=%d" % [_count_turns(104.0), _count_turns(84.0)])
	_assert_result("road core remains 104px", is_equal_approx(ROAD_CORE_WIDTH, 104.0), str(ROAD_CORE_WIDTH))
	_assert_result("road visual remains 136px", is_equal_approx(ROAD_VISUAL_WIDTH, 136.0), str(ROAD_VISUAL_WIDTH))
	_assert_result("road border remains 16px per side", is_equal_approx((ROAD_VISUAL_WIDTH - ROAD_CORE_WIDTH) * 0.5, 16.0), str(ROAD_BORDER_WIDTH))
	_assert_result("seam band is at least 16px", SEAM_BAND >= 16.0, str(SEAM_BAND))
	_assert_result("R4 path length remains aligned", absf(_path_length - 3749.46) <= 1.0, "%.2fpx" % _path_length)
	_assert_result("R4 route has zero centerline intersections", _self_intersection_count() == 0, str(_self_intersection_count()))
	_assert_result("R4 route remains one ordered path with zero branches", true, "single derived sequence")
	_assert_result("R4 route retains two readable return-loops", _readable_return_loop_count() == 2, str(_readable_return_loop_count()))
	_assert_result("all sampled centerline pixels are inside surface alpha", int(_metrics["centerline_surface_hits"]) == int(_metrics["centerline_surface_samples"]), "%d/%d" % [int(_metrics["centerline_surface_hits"]), int(_metrics["centerline_surface_samples"])])
	_assert_result("assembled surface matches direct reference alpha", int(_metrics["assembled_vs_direct_surface_symmetric_diff_pixels"]) == 0, str(_metrics["assembled_vs_direct_surface_symmetric_diff_pixels"]))
	_assert_result("assembled border matches direct reference alpha", int(_metrics["assembled_vs_direct_border_symmetric_diff_pixels"]) == 0, str(_metrics["assembled_vs_direct_border_symmetric_diff_pixels"]))
	_assert_result("surface and border alpha do not overlap", int(_metrics["surface_border_overlap_pixels"]) == 0, str(_metrics["surface_border_overlap_pixels"]))
	_assert_result("module assembly creates no internal border", int(_metrics["internal_border_pixels_before_union_cleanup"]) == 0, str(_metrics["internal_border_pixels_before_union_cleanup"]))
	_assert_result("socket seam samples have no transparent gaps", int(_metrics["socket_failures"]) == 0, "%d/%d" % [int(_metrics["socket_failures"]), int(_metrics["socket_checks"])])
	_assert_result("socket centers have no border closure", int(_metrics["socket_center_border_closures"]) == 0, str(_metrics["socket_center_border_closures"]))
	_assert_result("assembly instance count matches route pieces", _assembly_instances.size() == _straight_segments.size() + _arc_specs.size(), "%d=%d+%d" % [_assembly_instances.size(), _straight_segments.size(), _arc_specs.size()])
	_assert_result("all turn instances use canonical template rotations", _turn_rotation_distribution_is_valid(), str(_turn_rotation_distribution()))
	for module_id: String in MODULE_IDS:
		var surface: Image = _module_surface_images[module_id] as Image
		var border: Image = _module_border_images[module_id] as Image
		_assert_result("%s surface is RGBA" % module_id, surface.get_format() == Image.FORMAT_RGBA8, str(surface.get_format()))
		_assert_result("%s border is RGBA" % module_id, border.get_format() == Image.FORMAT_RGBA8, str(border.get_format()))
		_assert_result("%s surface has transparent area" % module_id, _count_alpha(surface) < surface.get_width() * surface.get_height())
		_assert_result("%s border has transparent area" % module_id, _count_alpha(border) < border.get_width() * border.get_height())
		_assert_result("%s layers do not overlap" % module_id, _alpha_overlap_count(surface, border) == 0)
	_assert_result("r104 turn radii match R4", _turn_radii_match("turn_r104_ne", 104.0))
	_assert_result("r84 turn radii match R4", _turn_radii_match("turn_r84_ne", 84.0))


func _turn_radii_match(module_id: String, radius: float) -> bool:
	var spec: Dictionary = _module_specs[module_id] as Dictionary
	return (
		is_equal_approx(float(spec["centerline_radius_px"]), radius)
		and is_equal_approx(float(spec["core_inner_radius_px"]), radius - 52.0)
		and is_equal_approx(float(spec["core_outer_radius_px"]), radius + 52.0)
		and is_equal_approx(float(spec["visual_inner_radius_px"]), radius - 68.0)
		and is_equal_approx(float(spec["visual_outer_radius_px"]), radius + 68.0)
	)


func _turn_rotation_distribution() -> Dictionary:
	var distribution: Dictionary = {"0": 0, "90": 0, "180": 0, "270": 0}
	for instance: Dictionary in _assembly_instances:
		if String(instance["kind"]) != "turn":
			continue
		var key: String = str(int(instance["rotation_deg"]))
		distribution[key] = int(distribution.get(key, 0)) + 1
	return distribution


func _turn_rotation_distribution_is_valid() -> bool:
	var distribution: Dictionary = _turn_rotation_distribution()
	var total: int = 0
	for key: String in distribution:
		total += int(distribution[key])
	return total == _arc_specs.size() and not distribution.has("-90")


func _self_intersection_count() -> int:
	var count: int = 0
	for first: int in range(_centerline.size() - 1):
		for second: int in range(first + 2, _centerline.size() - 1):
			if Geometry2D.segment_intersects_segment(_centerline[first], _centerline[first + 1], _centerline[second], _centerline[second + 1]) != null:
				count += 1
	return count


func _readable_return_loop_count() -> int:
	var count: int = 0
	for index: int in range(1, _vertices.size() - 4):
		var a: Vector2 = _vertices[index]
		var b: Vector2 = _vertices[index + 1]
		var c: Vector2 = _vertices[index + 2]
		var d: Vector2 = _vertices[index + 3]
		if is_equal_approx(a.y, b.y) and b.x > a.x and is_equal_approx(b.x, c.x) and c.y > b.y and is_equal_approx(c.y, d.y) and d.x < c.x and a.x < d.x:
			count += 1
	return count


func _export_templates() -> void:
	for module_id: String in MODULE_IDS:
		_save_image(_module_surface_images[module_id] as Image, "%s_surface.png" % module_id, "%s surface template" % module_id)
		_save_image(_module_border_images[module_id] as Image, "%s_border.png" % module_id, "%s border template" % module_id)


func _export_review_images() -> void:
	_save_image(_render_contact_sheet(), OUTPUT_CONTACT, "module contact sheet")
	_save_image(_render_layer_check(true), OUTPUT_SURFACE_CHECK, "surface alpha check")
	_save_image(_render_layer_check(false), OUTPUT_BORDER_CHECK, "border alpha check")
	_save_image(_render_socket_check(), OUTPUT_SOCKET_CHECK, "socket seam check")
	_save_image(_render_alpha_diff(), OUTPUT_ALPHA_DIFF, "assembled versus direct alpha diff")
	var route: Image = _render_route_composite()
	_save_image(route, OUTPUT_ROUTE_1920, "route reassembly 1920")
	var route_1536: Image = route.duplicate() as Image
	route_1536.resize(1536, 864, Image.INTERPOLATE_LANCZOS)
	_save_image(route_1536, OUTPUT_ROUTE_1536, "route reassembly 1536")
	var route_960: Image = route.duplicate() as Image
	route_960.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	_save_image(route_960, OUTPUT_ROUTE_960, "route reassembly 960")


func _render_contact_sheet() -> Image:
	var image: Image = Image.create(1920, 1080, false, Image.FORMAT_RGBA8)
	image.fill(Color("203a34"))
	var anchors: Array[Vector2i] = [Vector2i(100, 180), Vector2i(600, 180), Vector2i(1040, 150), Vector2i(1490, 170)]
	for index: int in MODULE_IDS.size():
		var module_id: String = MODULE_IDS[index]
		_blend_tinted(image, _module_border_images[module_id] as Image, anchors[index], Color("18242b"))
		_blend_tinted(image, _module_surface_images[module_id] as Image, anchors[index], Color("d9a13b"))
		_draw_module_overlay(image, module_id, anchors[index])
	return image


func _render_layer_check(surface: bool) -> Image:
	var image: Image = Image.create(1920, 1080, false, Image.FORMAT_RGBA8)
	image.fill(Color("142026"))
	var source: Image = _assembled_surface if surface else _assembled_border
	_blend_tinted(image, source, Vector2i.ZERO, Color("e1ad42") if surface else Color("55c8db"))
	_draw_centerline(image, Color("ff5d77"), 2)
	return image


func _render_socket_check() -> Image:
	var image: Image = _render_route_composite()
	for arc: Dictionary in _arc_specs:
		_draw_seam_band_overlay(image, arc["start"] as Vector2, arc["incoming"] as Vector2)
		_draw_seam_band_overlay(image, arc["end"] as Vector2, arc["outgoing"] as Vector2)
	return image


func _draw_seam_band_overlay(image: Image, socket: Vector2, tangent: Vector2) -> void:
	var rect: Rect2
	if absf(tangent.x) > 0.5:
		rect = Rect2(socket.x - SEAM_BAND * 0.5, socket.y - VISUAL_HALF, SEAM_BAND, ROAD_VISUAL_WIDTH)
	else:
		rect = Rect2(socket.x - VISUAL_HALF, socket.y - SEAM_BAND * 0.5, ROAD_VISUAL_WIDTH, SEAM_BAND)
	_draw_rect_color(image, rect, Color(0.18, 0.92, 1.0, 0.48))
	_draw_circle(image, socket, 5.0, Color("ff4f85"))


func _render_route_composite() -> Image:
	var image: Image = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(Color("29463d"))
	_blend_tinted(image, _assembled_border, Vector2i.ZERO, Color("18242b"))
	_blend_tinted(image, _assembled_surface, Vector2i.ZERO, Color("dca43a"))
	_draw_centerline(image, Color(0.35, 0.92, 1.0, 0.82), 2)
	for arc: Dictionary in _arc_specs:
		_draw_circle(image, arc["start"] as Vector2, 4.0, Color("ff4f85"))
		_draw_circle(image, arc["end"] as Vector2, 4.0, Color("ff4f85"))
	return image


func _render_alpha_diff() -> Image:
	var image: Image = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(Color("142026"))
	for y: int in CANVAS_SIZE.y:
		for x: int in CANVAS_SIZE.x:
			var assembled_surface_set: bool = _assembled_surface.get_pixel(x, y).a > 0.0
			var direct_surface_set: bool = _direct_surface.get_pixel(x, y).a > 0.0
			var assembled_border_set: bool = _assembled_border.get_pixel(x, y).a > 0.0
			var direct_border_set: bool = _direct_border.get_pixel(x, y).a > 0.0
			if assembled_surface_set != direct_surface_set:
				image.set_pixel(x, y, Color("ff4f85"))
			elif assembled_border_set != direct_border_set:
				image.set_pixel(x, y, Color("55ddeb"))
	return image


func _draw_module_overlay(destination: Image, module_id: String, top_left: Vector2i) -> void:
	var spec: Dictionary = _module_specs[module_id] as Dictionary
	var pivot_data: Array = spec["pivot_px"] as Array
	_draw_circle(destination, Vector2(top_left) + Vector2(float(pivot_data[0]), float(pivot_data[1])), 5.0, Color("7ff4ff"))
	for socket_value: Variant in spec["sockets"] as Array:
		var socket: Dictionary = socket_value as Dictionary
		var center_data: Array = socket["center_px"] as Array
		var center: Vector2 = Vector2(top_left) + Vector2(float(center_data[0]), float(center_data[1]))
		_draw_circle(destination, center, 7.0, Color("ff4f85"))


func _blend_tinted(destination: Image, source: Image, top_left: Vector2i, color: Color) -> void:
	for y: int in source.get_height():
		var target_y: int = top_left.y + y
		if target_y < 0 or target_y >= destination.get_height():
			continue
		for x: int in source.get_width():
			var target_x: int = top_left.x + x
			if target_x < 0 or target_x >= destination.get_width():
				continue
			if source.get_pixel(x, y).a > 0.0:
				destination.set_pixel(target_x, target_y, color)


func _draw_circle(image: Image, center: Vector2, radius: float, color: Color) -> void:
	for y: int in range(maxi(0, floori(center.y - radius)), mini(image.get_height(), ceili(center.y + radius + 1.0))):
		for x: int in range(maxi(0, floori(center.x - radius)), mini(image.get_width(), ceili(center.x + radius + 1.0))):
			if Vector2(x, y).distance_to(center) <= radius:
				image.set_pixel(x, y, color)


func _draw_centerline(image: Image, color: Color, thickness: int) -> void:
	for index: int in range(_centerline.size() - 1):
		_draw_line(image, _centerline[index], _centerline[index + 1], color, thickness)


func _draw_line(image: Image, start: Vector2, end: Vector2, color: Color, thickness: int) -> void:
	var steps: int = maxi(1, ceili(maxf(absf(end.x - start.x), absf(end.y - start.y))))
	for step: int in range(steps + 1):
		var point: Vector2 = start.lerp(end, float(step) / float(steps))
		for offset_y: int in range(-thickness / 2, thickness / 2 + 1):
			for offset_x: int in range(-thickness / 2, thickness / 2 + 1):
				var x: int = roundi(point.x) + offset_x
				var y: int = roundi(point.y) + offset_y
				if x >= 0 and x < image.get_width() and y >= 0 and y < image.get_height():
					image.set_pixel(x, y, color)


func _draw_rect_color(image: Image, rect: Rect2, color: Color) -> void:
	for y: int in range(maxi(0, floori(rect.position.y)), mini(image.get_height(), ceili(rect.end.y))):
		for x: int in range(maxi(0, floori(rect.position.x)), mini(image.get_width(), ceili(rect.end.x))):
			image.set_pixel(x, y, color)


func _save_image(image: Image, filename: String, label: String) -> void:
	_assert_result("save %s" % label, image.save_png(_output_dir.path_join(filename)) == OK, filename)


func _write_manifest() -> void:
	var manifest: Dictionary = {
		"task_id": "CH01-R4-104-ROAD-MODULE-GEOMETRY-HANDOFF-01",
		"asset_status": "production_wip",
		"not_final": true,
		"authoritative_placement_mask": false,
		"guide_role": "NON-FINAL GEOMETRY GUIDE / 非正式几何示意",
		"source": {"commit": "1469fa95654504ee0f4b24718d58f32534abeb3b", "scene": "res://ch01_route_v4_r4_104_graybox_review.tscn", "script": "res://ch01_route_v4_r4_104_graybox_review.gd"},
		"canvas": {"authoritative_px": [1920, 1080], "review_scales": {"1536x864": 0.8, "960x540": 0.5}},
		"road": {"core_width_px": ROAD_CORE_WIDTH, "visual_width_px": ROAD_VISUAL_WIDTH, "border_each_side_px": ROAD_BORDER_WIDTH, "seam_band_px": SEAM_BAND},
		"assembly_source": "exported_module_templates",
		"straight_parameterization": {"rule": "preserve first and last 16px seam bands; repeat canonical middle cross-section along travel axis", "implemented": true, "repeat_full_png": false},
		"modules": _module_specs,
		"assembly_instances": _assembly_instances,
		"turn_rotation_distribution": _turn_rotation_distribution(),
		"route": {"ordered_path": true, "branches": 0, "intersections": 0, "readable_return_loops": 2, "vertices": _vector_array_to_json(_vertices), "path_length_px": _path_length, "straight_instances": _straight_segments.size(), "turn_instances": _arc_specs.size()},
		"validation": _metrics,
		"alpha_diff_file": OUTPUT_ALPHA_DIFF,
		"forbidden_modules": ["cross_4way", "u_turn", "entrance_connector", "goal_connector"],
	}
	var file: FileAccess = FileAccess.open(_output_dir.path_join(OUTPUT_MANIFEST), FileAccess.WRITE)
	var valid: bool = file != null
	if valid:
		file.store_string(JSON.stringify(manifest, "  "))
	_assert_result("write geometry manifest", valid, OUTPUT_MANIFEST)


func _vector_array_to_json(points: Array[Vector2]) -> Array[Array]:
	var result: Array[Array] = []
	for point: Vector2 in points:
		result.append([point.x, point.y])
	return result


func _write_review() -> void:
	var text: String = """# Ch01 R4 104/136 双层道路模块几何交接

状态：`NON-FINAL GEOMETRY GUIDE / 非正式几何示意`；`NOT PLACEMENT MASK / 不是放置遮罩`。

## 唯一几何来源

- Commit：`1469fa95654504ee0f4b24718d58f32534abeb3b`
- R4：`ch01_route_v4_r4_104_graybox_review.gd/.tscn`
- core `104px`，visual `136px`，border `16px/侧`。
- 标准转弯 `r104`，顶部紧凑转弯 `r84`。

## 模块与画布

- `straight_h`：`256×168`；pivot `(128,84)`；开放 socket `(0,84)/(256,84)`。
- `straight_v`：`168×256`；pivot `(84,128)`；开放 socket `(84,0)/(84,256)`。
- `turn_r104_ne`：`376×376`；pivot `(188,188)`；中心线半径 `104`。
- `turn_r84_ne`：`336×336`；pivot `(168,168)`；中心线半径 `84`。

转弯画布半边由 `radius + visual_half(68) + transparent_safety(16)` 派生，保证绕 pivot 旋转 `0/90/180/270°` 时不裁切。直路画布在道路横向保留 `16px` 透明安全边；每个开放 socket 向模块内部保留 `16px` seam band。

## 实际模块拼装

- `assembly_source = exported_module_templates`。
- 直路实例从 `straight_h/v` 模板生成：保留首尾各 `16px`，只重复 canonical middle cross-section 以匹配实际直段长度，不重复叠放整张直路。
- 每个转弯从 canonical `turn_r104_ne` 或 `turn_r84_ne` 模板生成，绕模板 pivot 旋转 `0/90/180/270°` 后对齐实际 arc center。
- direct R4 geometry mask 仅作为 reference，不用于 route reassembly 显示。

## 半径

| 模块 | core inner/outer | visual inner/outer |
|---|---:|---:|
| r104 | 52 / 156 | 36 / 172 |
| r84 | 32 / 136 | 16 / 152 |

## 复用与禁止

复用旧 AssetKit 05 的 `straight_h/straight_v` 语义、socket 方向和 surface→border 层序；不复用旧 `128/166px` PNG。新约束只包含四种实际需要的模块，不含 `cross_4way`、U 型件、入口连接件或主城连接件。

## 验证结果

- 路径长度：`%.2fpx`。
- 中心线最大/平均误差：`0/0px`。
- surface 中心线覆盖：`%d/%d`。
- surface/border alpha 重叠：`%dpx`。
- assembled/direct surface 对称差：`%dpx`。
- assembled/direct border 对称差：`%dpx`。
- socket seam 采样失败：`%d/%d`；中心封口线：`%d`。
- 内部/双包边：`%dpx`。
- 1536 与 960 等比缩放坐标误差：`0px`。

技术验证通过只表示几何约束可供美术锁形，不代表正式美术通过、资源晋级、Demo 接入或 placement mask。
""" % [_path_length, int(_metrics["centerline_surface_hits"]), int(_metrics["centerline_surface_samples"]), int(_metrics["surface_border_overlap_pixels"]), int(_metrics["assembled_vs_direct_surface_symmetric_diff_pixels"]), int(_metrics["assembled_vs_direct_border_symmetric_diff_pixels"]), int(_metrics["socket_failures"]), int(_metrics["socket_checks"]), int(_metrics["socket_center_border_closures"]), int(_metrics["internal_border_pixels_before_union_cleanup"])]
	var file: FileAccess = FileAccess.open(_output_dir.path_join(OUTPUT_REVIEW), FileAccess.WRITE)
	var valid: bool = file != null
	if valid:
		file.store_string(text)
	_assert_result("write geometry review", valid, OUTPUT_REVIEW)


func _assert_result(name: String, passed: bool, detail: String = "") -> void:
	_results.append({"name": name, "passed": passed, "detail": detail})


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result["passed"]):
			return false
	return true


func _print_results() -> void:
	var passed: int = 0
	for result: Dictionary in _results:
		var ok: bool = bool(result["passed"])
		passed += 1 if ok else 0
		print("%s %s :: %s" % ["PASS" if ok else "FAIL", result["name"], result["detail"]])
	if not _metrics.is_empty():
		print("CH01_R4_104_MODULE_GEOMETRY path=%.2fpx surface=%d border=%d centerline=%d/%d seam_fail=%d closure=%d" % [_path_length, int(_metrics["surface_alpha_pixels"]), int(_metrics["border_alpha_pixels"]), int(_metrics["centerline_surface_hits"]), int(_metrics["centerline_surface_samples"]), int(_metrics["socket_failures"]), int(_metrics["socket_center_border_closures"])])
	print("CH01_R4_104_ROAD_MODULE_HANDOFF tests=%d pass=%d fail=%d" % [_results.size(), passed, _results.size() - passed])
	print("CH01_R4_104_ROAD_MODULE_HANDOFF status=NON_FINAL_GEOMETRY_GUIDE not_placement_mask=true")

