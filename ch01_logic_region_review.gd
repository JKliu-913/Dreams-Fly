class_name Ch01LogicRegionReview
extends Node2D

const PathGeometry: GDScript = preload("res://ch01_path_geometry_v2.gd")
const CANVAS_SIZE: Vector2 = PathGeometry.CANVAS_SIZE
const CANVAS_CENTER: Vector2 = PathGeometry.CANVAS_CENTER
const CELL_SIZE: Vector2 = PathGeometry.CELL_SIZE
const ROAD_HALF_WIDTH: float = PathGeometry.ROAD_WIDTH_PIXELS * 0.5
const DEFAULT_SAFETY_GAP: float = 6.28
const DEFAULT_ENTRY_RADIUS: float = CELL_SIZE.y * 1.8 * 0.5
const DEFAULT_BASE_RADIUS: float = CELL_SIZE.y * 2.1 * 0.5
const DEFAULT_VISUAL_SAFE_EXTENT: float = 47.52
const BACKGROUND_ARG_PREFIX: String = "--ch01-logic-review-background="
const CAPTURE_ARG_PREFIX: String = "--ch01-logic-review-capture="
const MODE_ARG_PREFIX: String = "--ch01-logic-review-mode="
const LOG_ARG_PREFIX: String = "--ch01-logic-review-log="
const QUIT_AFTER_CAPTURE_ARG: String = "--ch01-quit-after-capture"
const GREEN_SAMPLE_STEP: int = 18

const FOOTPRINT_TYPES: Array[Dictionary] = [
	{"name": "SMALL 0.52", "diameter_cells": 0.52, "color": Color("6ef2bc")},
	{"name": "MEDIUM 0.62", "diameter_cells": 0.62, "color": Color("9bf06d")},
	{"name": "LARGE 0.72", "diameter_cells": 0.72, "color": Color("d4ed68")},
	{"name": "XL 0.95", "diameter_cells": 0.95, "color": Color("f1d36b")},
]

const DEFAULT_CANDIDATE_DECOR_CIRCLES: Array[Vector3] = [
	Vector3(52, 58, 66), Vector3(142, 42, 52), Vector3(245, 62, 52),
	Vector3(1035, 54, 48), Vector3(1110, 54, 58), Vector3(1185, 58, 44),
	Vector3(1300, 54, 64), Vector3(1400, 66, 74), Vector3(1495, 72, 52),
	Vector3(68, 520, 64), Vector3(1472, 535, 62),
	Vector3(62, 810, 70), Vector3(158, 808, 58), Vector3(260, 812, 54),
	Vector3(955, 822, 48), Vector3(1025, 812, 58), Vector3(1097, 822, 46),
	Vector3(1285, 808, 64), Vector3(1380, 802, 70), Vector3(1480, 810, 56),
]
const DEFAULT_CANDIDATE_DECOR_RECTS: Array[Rect2] = [
	Rect2(0, 458, 82, 122),
	Rect2(1450, 474, 86, 126),
	Rect2(1070, 18, 98, 58),
	Rect2(985, 796, 120, 50),
]

@export_group("Logic Regions")
@export var safety_gap: float = DEFAULT_SAFETY_GAP
@export var entry_radius: float = DEFAULT_ENTRY_RADIUS
@export var base_radius: float = DEFAULT_BASE_RADIUS
@export var visual_safe_extent: float = DEFAULT_VISUAL_SAFE_EXTENT
@export var candidate_decor_circles: Array[Vector3] = DEFAULT_CANDIDATE_DECOR_CIRCLES
@export var candidate_decor_rects: Array[Rect2] = DEFAULT_CANDIDATE_DECOR_RECTS

var _main_camera: Camera2D
var _centerline_points: PackedVector2Array
var _path_curve: Curve2D
var _entry_center: Vector2
var _base_center: Vector2
var _existing_towers: Array[Dictionary] = []
var _footprint_samples: Array[Dictionary] = []
var _negative_samples: Array[Dictionary] = []
var _decor_pair_samples: Array[Dictionary] = []
var _visual_boundary_sample: Dictionary = {}
var _current_radius: float = 0.0
var _debug_enabled: bool = true
var _mode: String = "overview"
var _self_test_lines: Array[String] = []
var _self_test_passed: bool = false


func _ready() -> void:
	_setup_camera()
	_setup_background()
	_setup_geometry()
	_setup_review_samples()
	_mode = _get_user_arg_value(MODE_ARG_PREFIX)
	if _mode.is_empty():
		_mode = "overview"
	_refresh_camera_for_viewport()
	_setup_world_labels()
	_run_self_test()
	_write_self_test_log()
	_setup_hud()
	queue_redraw()
	await _maybe_capture_screenshot()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		_refresh_camera_for_viewport()


func _input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == KEY_D:
		_debug_enabled = not _debug_enabled
		queue_redraw()


func _draw() -> void:
	if not _debug_enabled:
		return
	if _mode == "overview":
		_draw_placeable_samples()
	_draw_visual_safe_boundary()
	_draw_path_forbidden_region()
	_draw_candidate_decor_blockers()
	if _mode == "decor":
		_draw_decor_pair_samples()
	_draw_endpoint_blockers()
	_draw_centerline()
	_draw_existing_towers()
	_draw_footprint_samples()
	if _mode == "negative":
		_draw_negative_samples()
	elif _mode == "visual_boundary":
		_draw_visual_boundary_sample()


func _setup_camera() -> void:
	_main_camera = get_node_or_null("MainCamera") as Camera2D
	if _main_camera == null:
		_main_camera = Camera2D.new()
		_main_camera.name = "MainCamera"
		add_child(_main_camera)
	_main_camera.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	_main_camera.position = CANVAS_CENTER
	_main_camera.enabled = true
	_refresh_camera_for_viewport()


func _refresh_camera_for_viewport() -> void:
	if _main_camera == null:
		return
	var viewport_size: Vector2 = get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var zoom_factor: float = minf(viewport_size.x / CANVAS_SIZE.x, viewport_size.y / CANVAS_SIZE.y)
	if _mode == "decor":
		_main_camera.position = Vector2(1050, 230)
		_main_camera.zoom = Vector2(zoom_factor * 1.6, zoom_factor * 1.6)
	else:
		_main_camera.position = CANVAS_CENTER
		_main_camera.zoom = Vector2(zoom_factor, zoom_factor)


func _setup_background() -> void:
	var background_path: String = _get_user_arg_value(BACKGROUND_ARG_PREFIX)
	if background_path.is_empty():
		push_error("Missing Ch01 logic review background argument: %s<path>" % BACKGROUND_ARG_PREFIX)
		return
	var image: Image = Image.load_from_file(background_path)
	if image == null or image.is_empty():
		push_error("Could not read Ch01 v2.1 review background: %s" % background_path)
		return
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = "ReadOnlyV21FullPreview"
	sprite.texture = ImageTexture.create_from_image(image)
	sprite.position = CANVAS_CENTER
	sprite.scale = CANVAS_SIZE / Vector2(image.get_width(), image.get_height())
	sprite.z_index = -20
	add_child(sprite)


func _setup_geometry() -> void:
	var geometry: Dictionary = PathGeometry.build_geometry()
	_centerline_points = geometry["centerline_points"] as PackedVector2Array
	_path_curve = PathGeometry.make_curve(_centerline_points)
	_entry_center = _centerline_points[0]
	_base_center = _centerline_points[_centerline_points.size() - 1]
	_current_radius = _radius_from_cells(0.62)


func _setup_review_samples() -> void:
	var top_y: float = PathGeometry.TOP_PATH_Y_CELLS * CELL_SIZE.y
	var sample_x_values: Array[float] = [430.0, 650.0, 870.0, 1090.0]
	_footprint_samples.clear()
	for index: int in FOOTPRINT_TYPES.size():
		var footprint_type: Dictionary = FOOTPRINT_TYPES[index]
		var radius: float = _radius_from_cells(float(footprint_type["diameter_cells"]))
		var minimum_distance: float = _minimum_road_distance(radius)
		_footprint_samples.append({
			"name": str(footprint_type["name"]),
			"radius": radius,
			"minimum_distance": minimum_distance,
			"position": Vector2(sample_x_values[index], top_y + minimum_distance),
			"color": footprint_type["color"] as Color,
		})

	var existing_position: Vector2 = _footprint_samples[1]["position"] as Vector2
	_existing_towers = [{"position": existing_position, "radius": _current_radius, "name": "EXISTING MEDIUM"}]
	_negative_samples = [
		{"name": "ROAD", "position": Vector2(760.0, top_y + _minimum_road_distance(_current_radius) - 8.0), "label_offset": Vector2(16, 20)},
		{"name": "ENTRY", "position": _entry_center, "label_offset": Vector2(18, 28)},
		{"name": "BASE", "position": _base_center, "label_offset": Vector2(-68, 30)},
		{"name": "BOUNDARY", "position": Vector2(_current_radius - 2.0, 430.0), "label_offset": Vector2(18, 18)},
		{"name": "DECOR CANDIDATE", "position": Vector2(candidate_decor_circles[15].x, candidate_decor_circles[15].y), "label_offset": Vector2(-70, -38)},
		{"name": "TOWER OVERLAP", "position": existing_position, "label_offset": Vector2(-72, 34)},
	]
	_decor_pair_samples = [
		{"name": "INSIDE: BLOCKED", "position": Vector2(1110, 54), "allowed": false},
		{"name": "NEARBY: ALLOWED", "position": Vector2(900, 60), "allowed": true},
	]
	_visual_boundary_sample = {
		"name": "FOOTPRINT OK / MODEL CROPPED",
		"position": Vector2(_current_radius + 2.0, 390.0),
	}


func _setup_world_labels() -> void:
	if _mode == "negative":
		for sample: Dictionary in _negative_samples:
			_add_world_label(
				str(sample["name"]),
				sample["position"] as Vector2,
				Color("ff9c9c"),
				sample["label_offset"] as Vector2
			)
		return
	if _mode == "decor":
		for sample: Dictionary in _decor_pair_samples:
			_add_world_label(
				str(sample["name"]),
				sample["position"] as Vector2,
				Color("73f1a7") if bool(sample["allowed"]) else Color("ff9292"),
				Vector2(-70, 24)
			)
		return
	if _mode == "visual_boundary":
		_add_world_label(
			str(_visual_boundary_sample["name"]),
			_visual_boundary_sample["position"] as Vector2,
			Color("ff9292"),
			Vector2(20, 20)
		)
		return
	for sample: Dictionary in _footprint_samples:
		var position: Vector2 = sample["position"] as Vector2
		var minimum_distance: float = float(sample["minimum_distance"])
		_add_world_label(
			"%s  min %.2fpx" % [str(sample["name"]), minimum_distance],
			position,
			sample["color"] as Color,
			Vector2(-76, 30)
		)


func _add_world_label(text_value: String, world_position: Vector2, color: Color, offset: Vector2) -> void:
	var label: Label = Label.new()
	label.position = world_position + offset
	label.text = text_value
	label.z_index = 30
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(label)


func _setup_hud() -> void:
	var hud: CanvasLayer = CanvasLayer.new()
	hud.name = "LogicRegionReviewHUD"
	hud.layer = 50
	add_child(hud)
	var panel: ColorRect = ColorRect.new()
	panel.position = Vector2(16, 16)
	panel.size = Vector2(790, 112)
	panel.color = Color(0.04, 0.045, 0.055, 0.88)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(panel)
	var title: Label = Label.new()
	title.position = Vector2(14, 8)
	title.text = "CH01 LOGIC REGION v1.1 - %s" % _mode.to_upper()
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color.WHITE)
	panel.add_child(title)
	var metrics: Label = Label.new()
	metrics.position = Vector2(14, 40)
	metrics.text = "Road half %.2fpx + tower radius + %.2fpx safety  |  medium visual extent %.2fpx" % [
		ROAD_HALF_WIDTH,
		safety_gap,
		visual_safe_extent,
	]
	metrics.add_theme_font_size_override("font_size", 16)
	metrics.add_theme_color_override("font_color", Color("d9dce4"))
	panel.add_child(metrics)
	var legend: Label = Label.new()
	legend.position = Vector2(14, 66)
	legend.text = "YELLOW center  RED road forbidden  ORANGE entry/base  PURPLE decor candidates  GREEN placeable"
	legend.add_theme_font_size_override("font_size", 14)
	legend.add_theme_color_override("font_color", Color("a9f5cf"))
	panel.add_child(legend)
	var status: Label = Label.new()
	status.position = Vector2(14, 88)
	status.text = "Self-test: %s  |  D: Debug" % ("PASS" if _self_test_passed else "running")
	status.add_theme_font_size_override("font_size", 14)
	status.add_theme_color_override("font_color", Color("79e59f"))
	panel.add_child(status)


func _draw_placeable_samples() -> void:
	for y: int in range(GREEN_SAMPLE_STEP / 2, int(CANVAS_SIZE.y), GREEN_SAMPLE_STEP):
		for x: int in range(GREEN_SAMPLE_STEP / 2, int(CANVAS_SIZE.x), GREEN_SAMPLE_STEP):
			var point: Vector2 = Vector2(x, y)
			if _is_placement_allowed(point, _current_radius, visual_safe_extent, true):
				draw_rect(
					Rect2(point - Vector2(5, 5), Vector2(10, 10)),
					Color(0.22, 0.95, 0.48, 0.22),
					true
				)


func _draw_visual_safe_boundary() -> void:
	var safe_rect: Rect2 = Rect2(
		Vector2(visual_safe_extent, visual_safe_extent),
		CANVAS_SIZE - Vector2.ONE * visual_safe_extent * 2.0
	)
	draw_rect(safe_rect, Color("4fdcff"), false, 3.0)


func _draw_path_forbidden_region() -> void:
	var forbidden_distance: float = _minimum_road_distance(_current_radius)
	draw_polyline(_centerline_points, Color(0.92, 0.08, 0.12, 0.30), forbidden_distance * 2.0, true)
	var left_boundary: PackedVector2Array = PathGeometry.make_offset_polyline(_centerline_points, forbidden_distance)
	var right_boundary: PackedVector2Array = PathGeometry.make_offset_polyline(_centerline_points, -forbidden_distance)
	draw_polyline(left_boundary, Color(1.0, 0.18, 0.2, 0.95), 3.0, true)
	draw_polyline(right_boundary, Color(1.0, 0.18, 0.2, 0.95), 3.0, true)


func _draw_centerline() -> void:
	draw_polyline(_centerline_points, Color("ffe05d"), 3.0, true)


func _draw_endpoint_blockers() -> void:
	draw_circle(_entry_center, entry_radius, Color(1.0, 0.53, 0.1, 0.34))
	draw_arc(_entry_center, entry_radius, 0.0, TAU, 64, Color("ff9c2f"), 4.0, true)
	draw_circle(_base_center, base_radius, Color(1.0, 0.53, 0.1, 0.34))
	draw_arc(_base_center, base_radius, 0.0, TAU, 64, Color("ff9c2f"), 4.0, true)


func _draw_candidate_decor_blockers() -> void:
	for circle_data: Vector3 in candidate_decor_circles:
		var center: Vector2 = Vector2(circle_data.x, circle_data.y)
		var radius: float = circle_data.z
		draw_circle(center, radius, Color(0.65, 0.28, 0.94, 0.25))
		draw_arc(center, radius, 0.0, TAU, 48, Color("b36cff"), 2.5, true)
	for rect: Rect2 in candidate_decor_rects:
		draw_rect(rect, Color(0.65, 0.28, 0.94, 0.28), true)
		draw_rect(rect, Color("b36cff"), false, 3.0)


func _draw_decor_pair_samples() -> void:
	for sample: Dictionary in _decor_pair_samples:
		var position: Vector2 = sample["position"] as Vector2
		var allowed: bool = bool(sample["allowed"])
		var color: Color = Color("55f28f") if allowed else Color("ff4f5e")
		draw_circle(position, _current_radius, Color(color.r, color.g, color.b, 0.30))
		draw_arc(position, _current_radius, 0.0, TAU, 48, color, 4.0, true)
		draw_circle(position, 5.0, color)


func _draw_existing_towers() -> void:
	for tower: Dictionary in _existing_towers:
		var position: Vector2 = tower["position"] as Vector2
		var radius: float = float(tower["radius"])
		draw_circle(position, radius, Color(0.12, 0.7, 1.0, 0.34))
		draw_arc(position, radius, 0.0, TAU, 48, Color("4cc8ff"), 4.0, true)


func _draw_footprint_samples() -> void:
	for sample: Dictionary in _footprint_samples:
		var position: Vector2 = sample["position"] as Vector2
		var radius: float = float(sample["radius"])
		var color: Color = sample["color"] as Color
		draw_circle(position, radius, Color(color.r, color.g, color.b, 0.30))
		draw_arc(position, radius, 0.0, TAU, 48, color, 4.0, true)
		draw_circle(position, 4.0, Color.WHITE)


func _draw_negative_samples() -> void:
	for sample: Dictionary in _negative_samples:
		var position: Vector2 = sample["position"] as Vector2
		draw_circle(position, 12.0, Color(0.9, 0.05, 0.08, 0.75))
		draw_line(position + Vector2(-8, -8), position + Vector2(8, 8), Color.WHITE, 3.0, true)
		draw_line(position + Vector2(-8, 8), position + Vector2(8, -8), Color.WHITE, 3.0, true)


func _draw_visual_boundary_sample() -> void:
	var position: Vector2 = _visual_boundary_sample["position"] as Vector2
	draw_circle(position, _current_radius, Color(0.25, 0.95, 0.55, 0.25))
	draw_arc(position, _current_radius, 0.0, TAU, 48, Color("62ef9d"), 4.0, true)
	draw_arc(position, visual_safe_extent, 0.0, TAU, 64, Color("ff5368"), 4.0, true)
	draw_line(position + Vector2(-10, -10), position + Vector2(10, 10), Color.WHITE, 4.0, true)
	draw_line(position + Vector2(-10, 10), position + Vector2(10, -10), Color.WHITE, 4.0, true)


func _radius_from_cells(diameter_cells: float) -> float:
	return CELL_SIZE.y * diameter_cells * 0.5


func _minimum_road_distance(radius: float) -> float:
	return ROAD_HALF_WIDTH + radius + safety_gap


func _is_placement_allowed(point: Vector2, radius: float, model_extent: float, include_existing: bool) -> bool:
	return _get_rejection_reason(point, radius, model_extent, include_existing) == &""


func _get_rejection_reason(point: Vector2, radius: float, model_extent: float, include_existing: bool) -> StringName:
	if point.x - radius < 0.0 or point.y - radius < 0.0 or point.x + radius > CANVAS_SIZE.x or point.y + radius > CANVAS_SIZE.y:
		return &"footprint_boundary"
	if point.distance_to(_entry_center) < entry_radius + radius:
		return &"entry"
	if point.distance_to(_base_center) < base_radius + radius:
		return &"base"
	if point.x - model_extent < 0.0 or point.y - model_extent < 0.0 or point.x + model_extent > CANVAS_SIZE.x or point.y + model_extent > CANVAS_SIZE.y:
		return &"visual_boundary"
	for circle_data: Vector3 in candidate_decor_circles:
		var candidate_center: Vector2 = Vector2(circle_data.x, circle_data.y)
		if point.distance_to(candidate_center) < radius + circle_data.z:
			return &"decor_candidate"
	for rect: Rect2 in candidate_decor_rects:
		if PathGeometry.circle_intersects_rect(point, radius, rect):
			return &"decor_candidate"
	var path_distance: float = PathGeometry.distance_to_centerline(point, _centerline_points)
	if path_distance + 0.01 < _minimum_road_distance(radius):
		return &"road"
	if include_existing:
		for tower: Dictionary in _existing_towers:
			var tower_position: Vector2 = tower["position"] as Vector2
			var tower_radius: float = float(tower["radius"])
			if point.distance_to(tower_position) < radius + tower_radius:
				return &"tower_overlap"
	return &""


func _run_self_test() -> void:
	_self_test_lines = ["Ch01 logic region self-test begin"]
	var passed_count: int = 0
	var total_count: int = 0
	var top_y: float = PathGeometry.TOP_PATH_Y_CELLS * CELL_SIZE.y
	var medium_at_70: Vector2 = Vector2(760.0, top_y + 70.0)
	passed_count += _record_test("medium tower at 70px is allowed", _is_placement_allowed(medium_at_70, _current_radius, visual_safe_extent, false))
	total_count += 1
	passed_count += _record_test("road intrusion is rejected", _get_rejection_reason(Vector2(760.0, top_y + 60.0), _current_radius, visual_safe_extent, false) == &"road")
	total_count += 1
	passed_count += _record_test("entry blocker rejects", _get_rejection_reason(_entry_center, _current_radius, visual_safe_extent, false) == &"entry")
	total_count += 1
	passed_count += _record_test("base blocker rejects", _get_rejection_reason(_base_center, _current_radius, visual_safe_extent, false) == &"base")
	total_count += 1
	passed_count += _record_test("canvas footprint boundary rejects", _get_rejection_reason(Vector2(_current_radius - 2.0, 430.0), _current_radius, visual_safe_extent, false) == &"footprint_boundary")
	total_count += 1
	var decor_inside: Vector2 = _decor_pair_samples[0]["position"] as Vector2
	var decor_nearby: Vector2 = _decor_pair_samples[1]["position"] as Vector2
	passed_count += _record_test("decor candidate blocker rejects", _get_rejection_reason(decor_inside, _current_radius, visual_safe_extent, false) == &"decor_candidate")
	total_count += 1
	var existing_position: Vector2 = _existing_towers[0]["position"] as Vector2
	passed_count += _record_test("existing tower overlap rejects", _get_rejection_reason(existing_position, _current_radius, visual_safe_extent, true) == &"tower_overlap")
	total_count += 1

	var previous_minimum: float = -INF
	var radii_change_distance: bool = true
	for footprint_type: Dictionary in FOOTPRINT_TYPES:
		var radius: float = _radius_from_cells(float(footprint_type["diameter_cells"]))
		var minimum_distance: float = _minimum_road_distance(radius)
		var sample_point: Vector2 = Vector2(1020.0, top_y + minimum_distance)
		radii_change_distance = radii_change_distance and minimum_distance > previous_minimum
		radii_change_distance = radii_change_distance and _is_placement_allowed(sample_point, radius, visual_safe_extent, false)
		previous_minimum = minimum_distance
	passed_count += _record_test("tower radii change minimum road distance", radii_change_distance)
	total_count += 1

	var length_matches: bool = absf(_path_curve.get_baked_length() - 3792.793) < 0.02
	passed_count += _record_test("shared graybox v2 path length remains 3792.79px", length_matches)
	total_count += 1
	passed_count += _record_test("near decor candidate remains allowed", _is_placement_allowed(decor_nearby, _current_radius, visual_safe_extent, false))
	total_count += 1
	var visual_boundary_point: Vector2 = _visual_boundary_sample["position"] as Vector2
	var footprint_inside_canvas: bool = visual_boundary_point.x - _current_radius >= 0.0
	var visual_boundary_rejected: bool = _get_rejection_reason(
		visual_boundary_point,
		_current_radius,
		visual_safe_extent,
		false
	) == &"visual_boundary"
	passed_count += _record_test("footprint valid but visible model would crop", footprint_inside_canvas and visual_boundary_rejected)
	total_count += 1
	_self_test_passed = passed_count == total_count
	_self_test_lines.append("Ch01 logic region self-test end: %s (%d/%d)" % [
		"PASS" if _self_test_passed else "FAIL",
		passed_count,
		total_count,
	])
	for line: String in _self_test_lines:
		print(line)


func _record_test(test_name: String, passed: bool) -> int:
	_self_test_lines.append("%s %s" % ["PASS" if passed else "FAIL", test_name])
	return 1 if passed else 0


func _write_self_test_log() -> void:
	var path: String = _get_user_arg_value(LOG_ARG_PREFIX)
	if path.is_empty():
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write Ch01 logic self-test log: %s" % path)
		return
	file.store_string("\n".join(_self_test_lines) + "\n")


func _maybe_capture_screenshot() -> void:
	var capture_path: String = _get_user_arg_value(CAPTURE_ARG_PREFIX)
	if capture_path.is_empty():
		return
	for _frame_index: int in 10:
		await get_tree().process_frame
	var image: Image = get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Ch01 logic review screenshot failed: empty viewport image.")
		return
	var error: Error = image.save_png(capture_path)
	if error == OK:
		print("Ch01 logic review screenshot saved: %s" % capture_path)
	else:
		push_error("Ch01 logic review screenshot failed: %s error=%s" % [capture_path, error])
	if OS.get_cmdline_user_args().has(QUIT_AFTER_CAPTURE_ARG):
		get_tree().quit()


func _get_user_arg_value(prefix: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""

