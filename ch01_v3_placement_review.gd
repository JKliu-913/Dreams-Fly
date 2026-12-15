class_name Ch01V3PlacementReview
extends Node2D

const PathGeometry: GDScript = preload("res://ch01_path_geometry_v3.gd")
const RegionAdapter: GDScript = preload("res://ch01_placement_region_adapter_v3.gd")
const ValidatorScript: GDScript = preload("res://tower_placement_validator.gd")
const MACROPHAGE_PROFILE: TowerPlacementProfile = preload("res://macrophage_lv1_placement_profile.tres")

const CANVAS_SIZE: Vector2 = PathGeometry.CANVAS_SIZE
const CANVAS_CENTER: Vector2 = CANVAS_SIZE * 0.5
const CAPTURE_ARG_PREFIX: String = "--ch01-v3-placement-capture="
const QUIT_ARG: String = "--ch01-v3-placement-quit"
const DEBUG_ARG: String = "--ch01-v3-placement-debug"
const SAMPLE_STEP: int = 18

@onready var _camera: Camera2D = %MainCamera

var _validator: TowerPlacementValidator
var _centerline: PackedVector2Array = PackedVector2Array()
var _debug_enabled: bool = true
var _self_test_passed: bool = false
var _existing_towers: Array[Dictionary] = []
var _valid_samples: Array[Vector2] = []
var _negative_samples: Array[Dictionary] = []


func _ready() -> void:
	_debug_enabled = DEBUG_ARG in OS.get_cmdline_user_args() or not OS.get_cmdline_user_args().has(DEBUG_ARG)
	_setup_camera()
	_setup_geometry_and_validator()
	_setup_samples()
	_self_test_passed = _run_self_test()
	queue_redraw()
	await _capture_if_requested()
	if QUIT_ARG in OS.get_cmdline_user_args():
		get_tree().quit(0 if _self_test_passed else 1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		_refresh_camera()


func _unhandled_input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo and key_event.keycode == KEY_D:
		_debug_enabled = not _debug_enabled
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, CANVAS_SIZE), Color("263039"), true)
	_draw_road()
	if not _debug_enabled:
		return
	_draw_placeable_overlay()
	_draw_blocker_debug()
	_draw_sample_points()


func _setup_camera() -> void:
	_camera.position = CANVAS_CENTER
	_camera.enabled = true
	_refresh_camera()


func _refresh_camera() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var fit: float = minf(viewport_size.x / CANVAS_SIZE.x, viewport_size.y / CANVAS_SIZE.y)
	_camera.zoom = Vector2.ONE * fit


func _setup_geometry_and_validator() -> void:
	_centerline = RegionAdapter.get_centerline()
	_validator = RegionAdapter.create_validator()


func _setup_samples() -> void:
	var radius: float = _footprint_radius()
	_valid_samples = _find_allowed_samples(3)
	var first_valid: Vector2 = _valid_samples[0] if not _valid_samples.is_empty() else Vector2(400, 270)
	_existing_towers = [{"position": first_valid, "radius": radius}]
	var base_placeable_reject: Vector2 = _find_rejection_sample(ValidatorScript.REASON_BASE_PLACEABLE, Vector2(1500, 120))
	_negative_samples = [
		{"name": "road", "position": _centerline[6], "reason": ValidatorScript.REASON_ROAD},
		{"name": "entry", "position": _centerline[0], "reason": ValidatorScript.REASON_ENTRY},
		{"name": "base", "position": _centerline[-1], "reason": ValidatorScript.REASON_BASE},
		{"name": "decor", "position": Vector2(1240, 760), "reason": ValidatorScript.REASON_DECOR},
		{"name": "boundary", "position": Vector2(radius - 2.0, 430), "reason": ValidatorScript.REASON_BOUNDARY},
		{"name": "base_placeable", "position": base_placeable_reject, "reason": ValidatorScript.REASON_BASE_PLACEABLE},
		{"name": "tower_overlap", "position": first_valid, "reason": ValidatorScript.REASON_TOWER_OVERLAP},
	]


func _run_self_test() -> bool:
	var passed_count: int = 0
	var total_count: int = 0
	total_count += 1
	passed_count += _record("v3 centerline is available", _centerline.size() > 2)
	total_count += 1
	passed_count += _record("at least three legal base-placeable samples exist", _valid_samples.size() >= 3)
	for sample: Vector2 in _valid_samples:
		total_count += 1
		passed_count += _record("legal sample %s allowed" % sample, _is_allowed(sample, []))
	for sample: Dictionary in _negative_samples:
		total_count += 1
		var existing: Array[Dictionary] = _existing_towers if sample["reason"] == ValidatorScript.REASON_TOWER_OVERLAP else _empty_existing_towers()
		passed_count += _record(
			"%s rejects as %s" % [sample["name"], sample["reason"]],
			_get_reason(sample["position"] as Vector2, existing) == sample["reason"]
		)
	total_count += 1
	var base_placeable_sample: Vector2 = _find_rejection_sample(ValidatorScript.REASON_BASE_PLACEABLE, Vector2(1500, 120))
	passed_count += _record("base placeable inclusion is active", _get_reason(base_placeable_sample, []) == ValidatorScript.REASON_BASE_PLACEABLE)
	total_count += 1
	var tight_point: Vector2 = _valid_samples[1] if _valid_samples.size() > 1 else Vector2(410, 270)
	var near_existing: Array[Dictionary] = [{"position": tight_point, "radius": _footprint_radius()}]
	var adjacent: Vector2 = tight_point + Vector2(_footprint_radius() * 2.0 + 0.5, 0)
	passed_count += _record("nearby non-overlapping tower remains allowed", _is_allowed(adjacent, near_existing))
	print("Ch01 v3 placement review validation: %s (%d/%d)" % ["PASS" if passed_count == total_count else "FAIL", passed_count, total_count])
	return passed_count == total_count


func _record(label: String, passed: bool) -> int:
	print("%s %s" % ["PASS" if passed else "FAIL", label])
	return 1 if passed else 0


func _is_allowed(position: Vector2, existing_towers: Array[Dictionary]) -> bool:
	return _get_reason(position, existing_towers) == ValidatorScript.REASON_ALLOWED


func _get_reason(position: Vector2, existing_towers: Array[Dictionary]) -> StringName:
	return _validator.get_rejection_reason(
		position,
		_footprint_radius(),
		MACROPHAGE_PROFILE.get_visual_bounds_from_anchor(),
		MACROPHAGE_PROFILE.get_occlusion_bounds_from_anchor(),
		existing_towers
	)


func _footprint_radius() -> float:
	return RegionAdapter.footprint_radius_from_diameter_cells(MACROPHAGE_PROFILE.footprint_diameter_cells)


func _find_allowed_samples(count: int) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for y: int in range(80, int(CANVAS_SIZE.y) - 80, 24):
		for x: int in range(80, int(CANVAS_SIZE.x) - 80, 24):
			var candidate: Vector2 = Vector2(x, y)
			if _is_allowed(candidate, _tower_records_from_points(result)):
				result.append(candidate)
				if result.size() >= count:
					return result
	return result


func _find_rejection_sample(reason: StringName, fallback: Vector2) -> Vector2:
	for y: int in range(60, int(CANVAS_SIZE.y) - 60, 24):
		for x: int in range(60, int(CANVAS_SIZE.x) - 60, 24):
			var candidate: Vector2 = Vector2(x, y)
			if _get_reason(candidate, []) == reason:
				return candidate
	return fallback


func _empty_existing_towers() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	return result


func _tower_records_from_points(points: Array[Vector2]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for point: Vector2 in points:
		result.append({"position": point, "radius": _footprint_radius()})
	return result


func _draw_road() -> void:
	var line_points: PackedVector2Array = _centerline
	if line_points.size() < 2:
		return
	draw_polyline(line_points, Color("ffe48a"), PathGeometry.ROAD_WIDTH_PIXELS, true)
	draw_polyline(line_points, Color("4e3930"), 2.0, true)


func _draw_placeable_overlay() -> void:
	for y: int in range(0, int(CANVAS_SIZE.y), SAMPLE_STEP):
		for x: int in range(0, int(CANVAS_SIZE.x), SAMPLE_STEP):
			var point: Vector2 = Vector2(x, y)
			var reason: StringName = _get_reason(point, [])
			if reason == ValidatorScript.REASON_ALLOWED:
				draw_rect(Rect2(point - Vector2.ONE * 3.0, Vector2.ONE * 6.0), Color(0.1, 0.9, 0.35, 0.28), true)
			elif reason == ValidatorScript.REASON_BASE_PLACEABLE:
				draw_rect(Rect2(point - Vector2.ONE * 3.0, Vector2.ONE * 6.0), Color(0.05, 0.05, 0.05, 0.22), true)


func _draw_blocker_debug() -> void:
	for point: Vector2 in _centerline:
		draw_circle(point, 2.0, Color("fff6a0"))
	for blocker: Rect2 in _validator.decor_rect_blockers:
		draw_rect(blocker, Color(0.72, 0.25, 1.0, 0.35), true)
		draw_rect(blocker, Color("d890ff"), false, 2.0)


func _draw_sample_points() -> void:
	var radius: float = _footprint_radius()
	for sample: Vector2 in _valid_samples:
		draw_arc(sample, radius, 0.0, TAU, 48, Color("6eff9a"), 2.0, true)
	for sample: Dictionary in _negative_samples:
		var position: Vector2 = sample["position"] as Vector2
		draw_arc(position, radius, 0.0, TAU, 48, Color("ff5b5b"), 2.0, true)
		draw_string(ThemeDB.fallback_font, position + Vector2(10, -10), str(sample["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("ffd4d4"))


func _capture_if_requested() -> void:
	var capture_path: String = _get_arg_value(CAPTURE_ARG_PREFIX)
	if capture_path.is_empty():
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var result: Error = image.save_png(capture_path)
	if result == OK:
		print("Ch01 v3 placement review screenshot saved: %s" % capture_path)
	else:
		push_error("Could not save Ch01 v3 placement review screenshot: %s" % capture_path)


func _get_arg_value(prefix: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""

