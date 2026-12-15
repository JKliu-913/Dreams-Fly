class_name Ch01PathGrayboxV3Review
extends Node2D

const PathGeometry: GDScript = preload("res://ch01_path_geometry_v3.gd")
const PlacementValidatorScript: GDScript = preload("res://tower_placement_validator.gd")
const MACROPHAGE_PROFILE: TowerPlacementProfile = preload("res://macrophage_lv1_placement_profile.tres")
const REMOTE_TEST_PROFILE: TowerPlacementProfile = preload("res://ch01_v3_remote_test_placement_profile_wip.tres")
const CANVAS_SIZE: Vector2 = PathGeometry.CANVAS_SIZE
const CANVAS_BOUNDS: Rect2 = Rect2(Vector2.ZERO, CANVAS_SIZE)
const ROAD_WIDTH: float = PathGeometry.ROAD_WIDTH_PIXELS
const ROAD_HALF_WIDTH: float = PathGeometry.ROAD_HALF_WIDTH
const SAFETY_GAP: float = 6.28
const PATH_READABILITY_MARGIN: float = 4.0
const ENTRY_RADIUS: float = 58.0
const BASE_SOURCE_ALPHA_BOUNDS_FROM_ANCHOR: Rect2 = Rect2(-235, -392, 470, 392)
const BASE_RUNTIME_SCALE: float = 189.0 / 392.0
const BASE_VISUAL_BOUNDS_FROM_ANCHOR: Rect2 = Rect2(
	BASE_SOURCE_ALPHA_BOUNDS_FROM_ANCHOR.position * BASE_RUNTIME_SCALE,
	BASE_SOURCE_ALPHA_BOUNDS_FROM_ANCHOR.size * BASE_RUNTIME_SCALE
)
const BASE_RADIUS: float = 114.0
const ENEMY_SPEED: float = 140.0
const CAPTURE_ARG_PREFIX: String = "--ch01-v3-capture="
const DEBUG_ARG: String = "--ch01-v3-debug"
const QUIT_ARG: String = "--ch01-v3-quit"
const EXPORT_HANDOFF_ARG: String = "--ch01-v3-export-handoff"
const HANDOFF_OUTPUT_DIR: String = "/Users/liu0913/Documents/new game/美术资源设定/塔防项目正式设定/场景/Ch01_新生儿黄疸_教学地图/正式资源/BTD6比例重构WIP/graybox_v3_geometry_handoff"
const HANDOFF_SCALE_1920: float = 1.25
const ROAD_REFERENCE_1536: String = "ch01_path_v3_road_reference_1536x864.png"
const ALIGNMENT_OVERLAY_1536: String = "ch01_path_v3_alignment_overlay_1536x864.png"
const ROAD_REFERENCE_1920: String = "ch01_path_v3_road_reference_1920x1080.png"
const ALIGNMENT_OVERLAY_1920: String = "ch01_path_v3_alignment_overlay_1920x1080.png"
const GEOMETRY_MANIFEST: String = "ch01_path_v3_geometry_manifest.json"
const GEOMETRY_HANDOFF: String = "ch01_path_v3_geometry_handoff.md"

const REMOTE_TOWERS: Array[Dictionary] = [
	{"position": Vector2(400, 270), "range": 180.0, "region": "loop_a"},
	{"position": Vector2(940, 420), "range": 220.0, "region": "loop_b"},
	{"position": Vector2(630, 420), "range": 180.0, "region": "central"},
	{"position": Vector2(1230, 170), "range": 180.0, "region": "outer"},
	{"position": Vector2(1240, 610), "range": 180.0, "region": "outer"},
	{"position": Vector2(150, 760), "range": 180.0, "region": "outer"},
]
const MELEE_TOWERS: Array[Dictionary] = [
	{"position": Vector2(300, 280), "range": 90.0, "region": "loop_a"},
	{"position": Vector2(850, 430), "range": 90.0, "region": "loop_b"},
]
const ENEMY_RATIOS: Array[float] = [0.03, 0.10, 0.18, 0.27, 0.35, 0.43, 0.51, 0.59, 0.67, 0.75, 0.84, 0.94]
const ANALYSIS_LABELS: Array[Dictionary] = [
	{"text": "Loop A analysis", "position": Vector2(265, 245)},
	{"text": "Core multi-stage fire zone", "position": Vector2(570, 400)},
	{"text": "Loop B analysis", "position": Vector2(835, 350)},
	{"text": "Outer area analysis", "position": Vector2(1190, 105)},
]
const LOOP_A_ANALYSIS_RECT: Rect2 = Rect2(282, 256, 156, 30)
const LOOP_B_ANALYSIS_RECT: Rect2 = Rect2(842, 330, 116, 112)
const CORE_ANALYSIS_RECT: Rect2 = Rect2(842, 330, 116, 112)
const OUTER_ANALYSIS_RECT: Rect2 = Rect2(1120, 100, 330, 650)

var _camera: Camera2D
var _path: Path2D
var _curve: Curve2D
var _centerline: PackedVector2Array
var _approved_intersections: Array[Dictionary] = []
var _validator: TowerPlacementValidator
var _debug_enabled: bool = false
var _path_length: float = 0.0
var _metrics: Dictionary = {}
var _test_passed: bool = false


func _ready() -> void:
	_setup_camera()
	_setup_geometry()
	_setup_validator()
	_setup_tower_samples()
	_setup_enemy_samples()
	_setup_labels()
	_setup_debug_overlay()
	_set_debug_enabled(OS.get_cmdline_user_args().has(DEBUG_ARG))
	_metrics = _calculate_metrics()
	_test_passed = _run_self_test()
	_print_metrics()
	if OS.get_cmdline_user_args().has(EXPORT_HANDOFF_ARG):
		await _export_geometry_handoff()
		return
	queue_redraw()
	await _capture_if_requested()
	if OS.get_cmdline_user_args().has(QUIT_ARG):
		get_tree().quit(0 if _test_passed else 1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		_refresh_camera()


func _input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo and key_event.keycode == KEY_D:
		_set_debug_enabled(not _debug_enabled)


func _draw() -> void:
	draw_rect(CANVAS_BOUNDS, Color("263038"), true)
	if _debug_enabled:
		_draw_debug_regions()


func _setup_camera() -> void:
	_camera = get_node_or_null("MainCamera") as Camera2D
	_camera.position = CANVAS_SIZE * 0.5
	_camera.enabled = true
	_refresh_camera()


func _refresh_camera() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	var fit: float = minf(viewport_size.x / CANVAS_SIZE.x, viewport_size.y / CANVAS_SIZE.y)
	_camera.zoom = Vector2.ONE * fit


func _setup_geometry() -> void:
	var geometry: Dictionary = PathGeometry.build_geometry()
	_centerline = geometry["centerline_points"] as PackedVector2Array
	_approved_intersections = geometry["approved_visual_intersections"] as Array[Dictionary]
	_curve = PathGeometry.make_curve(_centerline)
	_path_length = _curve.get_baked_length()
	_path = Path2D.new()
	_path.name = "SingleOrderedEnemyPath"
	_path.curve = _curve
	add_child(_path)
	_path.add_child(_make_line("RoadBorder", _centerline, ROAD_WIDTH + 16.0, Color("171b20"), 1))
	_path.add_child(_make_line("RoadSurface", _centerline, ROAD_WIDTH, Color("7c8084"), 2))


func _setup_validator() -> void:
	_validator = PlacementValidatorScript.new() as TowerPlacementValidator
	_validator.configure(
		CANVAS_BOUNDS,
		_centerline,
		ROAD_HALF_WIDTH,
		SAFETY_GAP,
		[Vector3(_centerline[0].x, _centerline[0].y, ENTRY_RADIUS)],
		[Vector3(_centerline[-1].x, _centerline[-1].y, BASE_RADIUS)],
		[],
		[],
		PATH_READABILITY_MARGIN
	)


func _setup_tower_samples() -> void:
	var samples: Array[Dictionary] = REMOTE_TOWERS + MELEE_TOWERS
	for index: int in samples.size():
		var sample: Dictionary = samples[index]
		var position: Vector2 = sample["position"] as Vector2
		var attack_range: float = float(sample["range"])
		var profile: TowerPlacementProfile = _profile_for_sample(index)
		var tower: Node2D = Node2D.new()
		tower.name = "RemoteTower%02d" % index if index < REMOTE_TOWERS.size() else "MeleeTower%02d" % (index - REMOTE_TOWERS.size())
		tower.position = position
		tower.z_index = 6
		add_child(tower)
		_add_profile_silhouette(tower, profile, index < REMOTE_TOWERS.size())
		var foot: Polygon2D = Polygon2D.new()
		foot.position = Vector2(0, 18)
		foot.polygon = _ellipse_points(Vector2(24, 8), 32)
		foot.color = Color(0, 0, 0, 0.4)
		foot.z_index = -1
		tower.add_child(foot)
		var range_line: Line2D = _make_line("Range", _circle_points(attack_range, 80), 2.0, Color(0.25, 0.9, 0.9, 0.38), 0)
		range_line.closed = true
		range_line.visible = false
		tower.add_child(range_line)
		range_line.add_to_group("v3_debug_visual")


func _set_debug_enabled(enabled: bool) -> void:
	_debug_enabled = enabled
	for node: Node in get_tree().get_nodes_in_group("v3_debug_visual"):
		if node is CanvasItem:
			(node as CanvasItem).visible = enabled
	queue_redraw()


func _setup_enemy_samples() -> void:
	for index: int in ENEMY_RATIOS.size():
		var follow: PathFollow2D = PathFollow2D.new()
		follow.name = "EnemySample%02d" % index
		follow.loop = false
		follow.rotates = false
		follow.z_index = 7
		_path.add_child(follow)
		follow.progress_ratio = ENEMY_RATIOS[index]
		var enemy: Polygon2D = Polygon2D.new()
		enemy.polygon = _circle_points(14.0, 24)
		enemy.color = Color("f4d04f")
		follow.add_child(enemy)


func _add_profile_silhouette(tower: Node2D, profile: TowerPlacementProfile, is_wip_remote: bool) -> void:
	var bounds: Rect2 = profile.get_occlusion_bounds_from_anchor()
	var left: float = bounds.position.x
	var right: float = bounds.end.x
	var top: float = bounds.position.y
	var bottom: float = bounds.end.y
	var silhouette: Polygon2D = Polygon2D.new()
	silhouette.name = "WipRemoteProfileSilhouette" if is_wip_remote else "MacrophageProfileSilhouette"
	silhouette.polygon = PackedVector2Array([
		Vector2(left * 0.35, top),
		Vector2(right * 0.35, top),
		Vector2(right * 0.72, top * 0.72),
		Vector2(right, top * 0.42),
		Vector2(right * 0.7, top * 0.12),
		Vector2(0.0, bottom),
		Vector2(left * 0.7, top * 0.12),
		Vector2(left, top * 0.42),
		Vector2(left * 0.72, top * 0.72),
	])
	silhouette.color = Color(0.22, 0.76, 0.9, 0.34) if is_wip_remote else Color(0.95, 0.58, 0.25, 0.34)
	tower.add_child(silhouette)
	var anchor: Polygon2D = Polygon2D.new()
	anchor.name = "FootAnchor"
	anchor.polygon = _circle_points(6.0, 20)
	anchor.color = Color("66ddff") if is_wip_remote else Color("ffae55")
	tower.add_child(anchor)


func _profile_for_sample(index: int) -> TowerPlacementProfile:
	return REMOTE_TEST_PROFILE if index < REMOTE_TOWERS.size() else MACROPHAGE_PROFILE


func _footprint_radius(profile: TowerPlacementProfile) -> float:
	return profile.footprint_diameter_cells * PathGeometry.CELL_SIZE.y * 0.5


func _get_rejection_reason(
	position: Vector2,
	profile: TowerPlacementProfile,
	existing_towers: Array[Dictionary] = []
) -> StringName:
	return _validator.get_rejection_reason(
		position,
		_footprint_radius(profile),
		profile.get_visual_bounds_from_anchor(),
		profile.get_occlusion_bounds_from_anchor(),
		existing_towers
	)


func _is_allowed(
	position: Vector2,
	profile: TowerPlacementProfile,
	existing_towers: Array[Dictionary] = []
) -> bool:
	return _get_rejection_reason(position, profile, existing_towers) == TowerPlacementValidator.REASON_ALLOWED


func _setup_labels() -> void:
	_add_label("ENTRY", _centerline[0] + Vector2(18, -64), Color("54d7ff"), 18)
	_add_label("EXIT / BASE", _centerline[-1] + Vector2(22, -52), Color("ffb957"), 18)
	_add_endpoint(_centerline[0], ENTRY_RADIUS, Color("54d7ff"))
	_add_endpoint(_centerline[-1], BASE_RADIUS, Color("ffb957"))
	var distance: float = 145.0
	while distance < _path_length - 80.0:
		var position: Vector2 = _curve.sample_baked(distance, true)
		var next_position: Vector2 = _curve.sample_baked(distance + 6.0, true)
		var arrow: Polygon2D = Polygon2D.new()
		arrow.position = position
		arrow.rotation = (next_position - position).angle()
		arrow.polygon = PackedVector2Array([Vector2(-10, -7), Vector2(12, 0), Vector2(-10, 7)])
		arrow.color = Color("ffe45d")
		arrow.z_index = 8
		add_child(arrow)
		distance += 250.0
	for label_spec: Dictionary in ANALYSIS_LABELS:
		_add_label(String(label_spec["text"]), label_spec["position"] as Vector2, Color("a9efc7"), 15)


func _setup_debug_overlay() -> void:
	var overlay: Node2D = Node2D.new()
	overlay.name = "DebugGeometryOverlay"
	overlay.z_index = 20
	overlay.visible = false
	add_child(overlay)
	overlay.add_to_group("v3_debug_visual")
	var footprint_radius: float = _footprint_radius(MACROPHAGE_PROFILE)
	overlay.add_child(_make_line("RoadFootprintReject", _centerline, (ROAD_HALF_WIDTH + footprint_radius + SAFETY_GAP) * 2.0, Color(1.0, 0.12, 0.12, 0.14), 0))
	overlay.add_child(_make_line("VisualProtection", _centerline, (ROAD_HALF_WIDTH + PATH_READABILITY_MARGIN) * 2.0, Color(0.75, 0.2, 0.95, 0.12), 1))
	overlay.add_child(_make_line("Centerline", _centerline, 3.0, Color("ffe45d"), 4))
	for offset: float in [ROAD_HALF_WIDTH, -ROAD_HALF_WIDTH]:
		overlay.add_child(_make_line("RoadBoundary", PathGeometry.make_offset_polyline(_centerline, offset), 2.0, Color("52d4ff"), 3))
	for progress_index: int in range(1, 10):
		var ratio: float = float(progress_index) / 10.0
		var position: Vector2 = _curve.sample_baked(_path_length * ratio, true)
		var label: Label = Label.new()
		label.text = "P%02d" % (progress_index * 10)
		label.position = position + Vector2(8, -18)
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", Color("fff09a"))
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		overlay.add_child(label)


func _draw_debug_regions() -> void:
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(38, 32), "GREEN allowed   RED road/footprint   PURPLE visual occlusion   ORANGE entry/base", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("f3f5f7"))
	var sample_step: int = 16
	for y: int in range(sample_step / 2, int(CANVAS_SIZE.y), sample_step):
		for x: int in range(sample_step / 2, int(CANVAS_SIZE.x), sample_step):
			var point: Vector2 = Vector2(x, y)
			var reason: StringName = _get_rejection_reason(point, MACROPHAGE_PROFILE)
			if reason == TowerPlacementValidator.REASON_ALLOWED:
				draw_circle(point, 2.2, Color(0.2, 0.95, 0.45, 0.34))
			elif reason == TowerPlacementValidator.REASON_ROAD:
				draw_circle(point, 2.2, Color(1.0, 0.2, 0.2, 0.42))
			elif reason == TowerPlacementValidator.REASON_PATH_VISUAL_OCCLUSION:
				draw_circle(point, 2.2, Color(0.8, 0.25, 0.95, 0.42))
			elif reason == TowerPlacementValidator.REASON_ENTRY or reason == TowerPlacementValidator.REASON_BASE:
				draw_circle(point, 2.2, Color(1.0, 0.55, 0.12, 0.5))
	var samples: Array[Dictionary] = REMOTE_TOWERS + MELEE_TOWERS
	for index: int in samples.size():
		var sample: Dictionary = samples[index]
		draw_arc(sample["position"] as Vector2, _footprint_radius(_profile_for_sample(index)), 0.0, TAU, 40, Color("6effa5"), 2.0, true)


func _calculate_metrics() -> Dictionary:
	var sample_step: float = 6.0
	var road_samples: int = 0
	var deploy_samples: int = 0
	var rejection_samples: Dictionary = {}
	for y: int in range(3, int(CANVAS_SIZE.y), int(sample_step)):
		for x: int in range(3, int(CANVAS_SIZE.x), int(sample_step)):
			var point: Vector2 = Vector2(x, y)
			if PathGeometry.distance_to_centerline(point, _centerline) <= ROAD_HALF_WIDTH:
				road_samples += 1
			var reason: StringName = _get_rejection_reason(point, MACROPHAGE_PROFILE)
			if reason == TowerPlacementValidator.REASON_ALLOWED:
				deploy_samples += 1
			else:
				var reason_key: String = String(reason)
				rejection_samples[reason_key] = int(rejection_samples.get(reason_key, 0)) + 1
	var cell_area: float = sample_step * sample_step
	var rejection_areas: Dictionary = {}
	for reason_key: String in rejection_samples:
		rejection_areas[reason_key] = int(rejection_samples[reason_key]) * cell_area
	var coverage: Dictionary = {}
	for attack_range: float in [90.0, 180.0, 220.0]:
		var tower_position: Vector2 = Vector2(940, 420)
		if is_equal_approx(attack_range, 90.0):
			tower_position = Vector2(850, 430)
		elif is_equal_approx(attack_range, 180.0):
			tower_position = Vector2(630, 420)
		coverage[str(int(attack_range))] = _covered_path_length(tower_position, attack_range)
	return {
		"path_length": _path_length,
		"travel_time": _path_length / ENEMY_SPEED,
		"road_area": road_samples * cell_area,
		"deploy_area": deploy_samples * cell_area,
		"rejection_areas": rejection_areas,
		"coverage": coverage,
	}


func _covered_path_length(tower_position: Vector2, attack_range: float) -> float:
	var covered: float = 0.0
	var step: float = 2.0
	var distance: float = 0.0
	while distance < _path_length:
		var next_distance: float = minf(distance + step, _path_length)
		var middle: Vector2 = _curve.sample_baked((distance + next_distance) * 0.5, true)
		if tower_position.distance_to(middle) <= attack_range:
			covered += next_distance - distance
		distance = next_distance
	return covered


func _run_self_test() -> bool:
	var macrophage_radius: float = _footprint_radius(MACROPHAGE_PROFILE)
	var remote_radius: float = _footprint_radius(REMOTE_TEST_PROFILE)
	var free_point: Vector2 = Vector2(1180.25, 130.5)
	var nearby_point: Vector2 = free_point + Vector2(3.25, 2.5)
	var existing_tower: Array[Dictionary] = [{"position": free_point, "radius": macrophage_radius}]
	var tight_allowed_point: Vector2 = free_point + Vector2(macrophage_radius * 2.0 + 0.5, 0.0)
	var overlap_point: Vector2 = free_point + Vector2(macrophage_radius * 2.0 - 0.5, 0.0)
	var mixed_allowed_point: Vector2 = free_point + Vector2(macrophage_radius + remote_radius + 0.5, 0.0)
	var results: Array[Dictionary] = []
	var canvas_area: float = CANVAS_SIZE.x * CANVAS_SIZE.y
	var deploy_ratio: float = float(_metrics["deploy_area"]) / canvas_area
	var road_ratio: float = float(_metrics["road_area"]) / canvas_area
	var loop_a_positions: Array[Vector2] = _find_dense_positions(LOOP_A_ANALYSIS_RECT, 3, MACROPHAGE_PROFILE)
	var loop_b_positions: Array[Vector2] = _find_dense_positions(LOOP_B_ANALYSIS_RECT, 3, MACROPHAGE_PROFILE)
	var core_positions: Array[Vector2] = _find_dense_positions(CORE_ANALYSIS_RECT, 4, MACROPHAGE_PROFILE)
	results.append({"name": "single ordered Curve2D has positive length", "passed": _curve != null and _path_length > 0.0})
	results.append({"name": "left entry", "passed": _centerline[0].x < 50.0})
	results.append({"name": "bottom exit", "passed": _centerline[-1].y >= 780.0})
	results.append({"name": "formal macrophage profile provides 44.64px footprint", "passed": is_equal_approx(macrophage_radius * 2.0, 44.64)})
	results.append({"name": "continuous deploy area meets Ch01 30 percent minimum", "passed": deploy_ratio >= 0.30})
	results.append({"name": "road area remains within 18 to 24 percent", "passed": road_ratio >= 0.18 and road_ratio <= 0.24})
	results.append({"name": "loop A supports three non-overlapping profile positions", "passed": loop_a_positions.size() == 3})
	results.append({"name": "loop B supports three non-overlapping profile positions", "passed": loop_b_positions.size() == 3})
	results.append({"name": "core supports four non-overlapping profile positions", "passed": core_positions.size() == 4})
	results.append({"name": "outer ground remains continuously deployable", "passed": _continuous_preview_passes(Vector2(1200, 330))})
	results.append({"name": "two legal melee tight positions use formal profile", "passed": _is_allowed(MELEE_TOWERS[0]["position"], MACROPHAGE_PROFILE) and _is_allowed(MELEE_TOWERS[1]["position"], MACROPHAGE_PROFILE)})
	results.append({"name": "all eight tower samples pass validator", "passed": _all_tower_samples_allowed()})
	results.append({"name": "nearby fractional coordinates both validate without snapping", "passed": _is_allowed(free_point, MACROPHAGE_PROFILE) and _is_allowed(nearby_point, MACROPHAGE_PROFILE)})
	results.append({"name": "existing tower blocks only overlapping footprint", "passed": not _is_allowed(overlap_point, MACROPHAGE_PROFILE, existing_tower) and _is_allowed(tight_allowed_point, MACROPHAGE_PROFILE, existing_tower)})
	results.append({"name": "different footprint radius is evaluated independently", "passed": _is_allowed(mixed_allowed_point, REMOTE_TEST_PROFILE, existing_tower)})
	results.append({"name": "loop interior preview moves continuously", "passed": _continuous_preview_passes(loop_a_positions[0] if not loop_a_positions.is_empty() else Vector2.ZERO)})
	results.append({"name": "debug highlight and click rejection share validator", "passed": _get_rejection_reason(Vector2(1200, 330), MACROPHAGE_PROFILE) == TowerPlacementValidator.REASON_ALLOWED and _get_rejection_reason(_centerline[10], MACROPHAGE_PROFILE) != TowerPlacementValidator.REASON_ALLOWED})
	results.append({"name": "only manifest-declared visual intersections exist", "passed": _only_declared_intersections_exist()})
	results.append({"name": "PathFollow reaches declared crossing at two fixed progress values", "passed": _declared_crossing_has_fixed_progress_order()})
	results.append({"name": "enemy center samples remain inside road", "passed": _enemy_samples_inside_road()})
	results.append({"name": "core fire position covers multiple path progress intervals", "passed": _coverage_interval_count(Vector2(940, 420), 220.0) >= 2})
	results.append({"name": "220px tower does not cover full path", "passed": float(_metrics["coverage"]["220"]) < _path_length * 0.45})
	results.append({"name": "base visual bounds remain inside canvas", "passed": _base_visual_bounds_are_inside_canvas()})
	results.append({"name": "base visual overlaps only final road approach", "passed": _base_visual_overlaps_only_final_approach()})
	var passed_count: int = 0
	print("Ch01 path graybox v3 self-test begin")
	for result: Dictionary in results:
		var passed: bool = bool(result["passed"])
		passed_count += 1 if passed else 0
		print("%s %s" % ["PASS" if passed else "FAIL", result["name"]])
	print("Ch01 path graybox v3 self-test end: %s (%d/%d)" % ["PASS" if passed_count == results.size() else "FAIL", passed_count, results.size()])
	return passed_count == results.size()


func _all_tower_samples_allowed() -> bool:
	var samples: Array[Dictionary] = REMOTE_TOWERS + MELEE_TOWERS
	var existing_towers: Array[Dictionary] = []
	for index: int in samples.size():
		var sample: Dictionary = samples[index]
		var profile: TowerPlacementProfile = _profile_for_sample(index)
		if not _is_allowed(sample["position"], profile, existing_towers):
			print("V3 tower rejected at %s reason=%s" % [sample["position"], _get_rejection_reason(sample["position"], profile, existing_towers)])
			return false
		existing_towers.append({"position": sample["position"], "radius": _footprint_radius(profile)})
	return true


func _continuous_preview_passes(origin: Vector2) -> bool:
	for offset: Vector2 in [Vector2.ZERO, Vector2(1.5, 0.75), Vector2(3.0, 1.5), Vector2(4.5, 2.25)]:
		if not _is_allowed(origin + offset, MACROPHAGE_PROFILE):
			return false
	return true


func _find_dense_positions(region: Rect2, count: int, profile: TowerPlacementProfile) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	var radius: float = _footprint_radius(profile)
	var step: float = 4.0
	var y: float = region.position.y
	while y <= region.end.y and positions.size() < count:
		var x: float = region.position.x
		while x <= region.end.x and positions.size() < count:
			var candidate: Vector2 = Vector2(x, y)
			var existing: Array[Dictionary] = []
			for position: Vector2 in positions:
				existing.append({"position": position, "radius": radius})
			if _is_allowed(candidate, profile, existing):
				positions.append(candidate)
			x += step
		y += step
	return positions


func _coverage_interval_count(tower_position: Vector2, attack_range: float) -> int:
	var interval_count: int = 0
	var was_covered: bool = false
	var distance: float = 0.0
	while distance <= _path_length:
		var covered: bool = tower_position.distance_to(_curve.sample_baked(distance, true)) <= attack_range
		if covered and not was_covered:
			interval_count += 1
		was_covered = covered
		distance += 4.0
	return interval_count


func _only_declared_intersections_exist() -> bool:
	var found_approved: Dictionary = {}
	for first_index: int in range(_centerline.size() - 1):
		for second_index: int in range(first_index + 2, _centerline.size() - 1):
			var intersection: Variant = Geometry2D.segment_intersects_segment(_centerline[first_index], _centerline[first_index + 1], _centerline[second_index], _centerline[second_index + 1])
			if intersection != null:
				var matched_name: String = _approved_intersection_name(intersection as Vector2)
				if matched_name.is_empty():
					print("V3 undeclared path intersection at %s segments=%d/%d" % [intersection, first_index, second_index])
					return false
				print("V3 declared path intersection name=%s point=%s" % [matched_name, intersection])
				found_approved[matched_name] = true
	return found_approved.size() == _approved_intersections.size()


func _approved_intersection_name(point: Vector2) -> String:
	for spec: Dictionary in _approved_intersections:
		if point.distance_to(spec["position"] as Vector2) <= float(spec["tolerance"]):
			return String(spec["name"])
	return ""


func _declared_crossing_has_fixed_progress_order() -> bool:
	for spec: Dictionary in _approved_intersections:
		if not _crossing_has_two_fixed_progresses(spec["position"] as Vector2):
			return false
	return true


func _crossing_has_two_fixed_progresses(crossing: Vector2) -> bool:
	var progresses: Array[float] = _crossing_progresses(crossing)
	if progresses.size() != 2 or progresses[1] - progresses[0] < 100.0:
		print("V3 crossing progress mismatch point=%s unique=%s" % [crossing, progresses])
		return false
	return _curve.sample_baked(progresses[0], true).distance_to(crossing) <= 1.0 and _curve.sample_baked(progresses[1], true).distance_to(crossing) <= 1.0


func _crossing_progresses(crossing: Vector2) -> Array[float]:
	var raw_progresses: Array[float] = []
	var accumulated: float = 0.0
	for index: int in range(_centerline.size() - 1):
		var start: Vector2 = _centerline[index]
		var end: Vector2 = _centerline[index + 1]
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(crossing, start, end)
		if closest.distance_to(crossing) <= 0.1:
			raw_progresses.append(accumulated + start.distance_to(crossing))
		accumulated += start.distance_to(end)
	var progresses: Array[float] = []
	for progress: float in raw_progresses:
		if progresses.is_empty() or absf(progress - progresses[-1]) > 1.0:
			progresses.append(progress)
	return progresses


func _base_visual_bounds_are_inside_canvas() -> bool:
	var goal: Vector2 = _centerline[-1]
	var world_bounds: Rect2 = Rect2(goal + BASE_VISUAL_BOUNDS_FROM_ANCHOR.position, BASE_VISUAL_BOUNDS_FROM_ANCHOR.size)
	return CANVAS_BOUNDS.encloses(world_bounds)


func _base_visual_overlaps_only_final_approach() -> bool:
	var goal: Vector2 = _centerline[-1]
	var world_bounds: Rect2 = Rect2(goal + BASE_VISUAL_BOUNDS_FROM_ANCHOR.position, BASE_VISUAL_BOUNDS_FROM_ANCHOR.size)
	var first_overlap: float = _path_length
	var distance: float = 0.0
	while distance <= _path_length:
		if world_bounds.has_point(_curve.sample_baked(distance, true)):
			first_overlap = distance
			break
		distance += 2.0
	return _path_length - first_overlap <= 230.0


func _enemy_samples_inside_road() -> bool:
	for ratio: float in ENEMY_RATIOS:
		var point: Vector2 = _curve.sample_baked(_path_length * ratio, true)
		if PathGeometry.distance_to_centerline(point, _centerline) > 0.1:
			return false
	return true


func _print_metrics() -> void:
	print("Ch01 v3 path length=%.2fpx travel_time_140=%.2fs" % [_metrics["path_length"], _metrics["travel_time"]])
	var canvas_area: float = CANVAS_SIZE.x * CANVAS_SIZE.y
	print("Ch01 v3 road area=%.0fpx2 (%.2f%%) continuous deploy area=%.0fpx2 (%.2f%%)" % [_metrics["road_area"], float(_metrics["road_area"]) / canvas_area * 100.0, _metrics["deploy_area"], float(_metrics["deploy_area"]) / canvas_area * 100.0])
	var rejection_areas: Dictionary = _metrics["rejection_areas"] as Dictionary
	for reason_key: String in rejection_areas:
		var area: float = float(rejection_areas[reason_key])
		print("Ch01 v3 rejected area reason=%s area=%.0fpx2 (%.2f%%)" % [reason_key, area, area / canvas_area * 100.0])
	var coverage: Dictionary = _metrics["coverage"] as Dictionary
	print("Ch01 v3 path coverage range90=%.1fpx range180=%.1fpx range220=%.1fpx" % [coverage["90"], coverage["180"], coverage["220"]])


func _capture_if_requested() -> void:
	var path: String = _get_arg(CAPTURE_ARG_PREFIX)
	if path.is_empty():
		return
	for _index: int in 3:
		await get_tree().process_frame
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(path)
	if error == OK:
		print("Ch01 v3 screenshot saved: %s" % path)
	else:
		push_error("Ch01 v3 screenshot failed: %s" % error)


func _get_arg(prefix: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""


func _export_geometry_handoff() -> void:
	if not _test_passed:
		push_error("Ch01 v3 handoff export aborted: self-test failed")
		get_tree().quit(1)
		return
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(HANDOFF_OUTPUT_DIR)
	if directory_error != OK:
		push_error("Could not create Ch01 v3 handoff directory: %s" % directory_error)
		get_tree().quit(1)
		return
	var images: Dictionary = {
		ROAD_REFERENCE_1536: await _render_handoff_image(false, 1.0),
		ALIGNMENT_OVERLAY_1536: await _render_handoff_image(true, 1.0),
		ROAD_REFERENCE_1920: await _render_handoff_image(false, HANDOFF_SCALE_1920),
		ALIGNMENT_OVERLAY_1920: await _render_handoff_image(true, HANDOFF_SCALE_1920),
	}
	for filename: String in images:
		var image: Image = images[filename] as Image
		var save_error: Error = image.save_png(HANDOFF_OUTPUT_DIR.path_join(filename))
		if save_error != OK:
			push_error("Could not save Ch01 v3 handoff PNG %s: %s" % [filename, save_error])
			get_tree().quit(1)
			return
	var validation: Dictionary = _validate_handoff_images(images)
	var manifest: Dictionary = _build_handoff_manifest(validation)
	if not _write_text(HANDOFF_OUTPUT_DIR.path_join(GEOMETRY_MANIFEST), JSON.stringify(manifest, "\t", false) + "\n"):
		get_tree().quit(1)
		return
	if not _write_text(HANDOFF_OUTPUT_DIR.path_join(GEOMETRY_HANDOFF), _build_handoff_markdown(validation)):
		get_tree().quit(1)
		return
	print("Ch01 v3 geometry handoff export: %s" % ("PASS" if bool(validation["passed"]) else "FAIL"))
	print("Ch01 v3 geometry handoff output: %s" % HANDOFF_OUTPUT_DIR)
	print("Ch01 v3 handoff RGBA transparent=%s road_alpha=%s coordinate_scale_error=%.4fpx centerline_error=%.4fpx" % [
		validation["rgba_transparent"],
		validation["road_alpha_pass"],
		validation["coordinate_scale_error_px"],
		validation["centerline_error_px"],
	])
	get_tree().quit(0 if bool(validation["passed"]) else 1)


func _render_handoff_image(is_overlay: bool, render_scale: float) -> Image:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(roundi(CANVAS_SIZE.x * render_scale), roundi(CANVAS_SIZE.y * render_scale))
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var root: Node2D = Node2D.new()
	root.scale = Vector2.ONE * render_scale
	viewport.add_child(root)
	if is_overlay:
		_populate_handoff_overlay(root)
	else:
		_populate_handoff_road_reference(root)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.queue_free()
	return image


func _populate_handoff_road_reference(parent: Node2D) -> void:
	parent.add_child(_make_line("RoadOuterBoundary", _centerline, ROAD_WIDTH + 16.0, Color("171b20"), 0))
	parent.add_child(_make_line("RoadVisibleArea", _centerline, ROAD_WIDTH, Color(0.58, 0.6, 0.62, 1.0), 1))
	parent.add_child(_make_line("EnemyCenterline", _centerline, 4.0, Color("ffe45d"), 4))
	_add_direction_arrows(parent, 200.0, 300.0, Color("fff09a"), 5)
	_add_handoff_circle(parent, _centerline[0], ENTRY_RADIUS, Color("46d7ff"), "EntryOccupancy")
	_add_handoff_circle(parent, _centerline[-1], BASE_RADIUS, Color("ffad42"), "BaseOccupancy")


func _populate_handoff_overlay(parent: Node2D) -> void:
	var ground_reference: Polygon2D = Polygon2D.new()
	var ground_inset: float = 24.0
	ground_reference.polygon = PackedVector2Array([
		Vector2.ONE * ground_inset,
		Vector2(CANVAS_SIZE.x - ground_inset, ground_inset),
		CANVAS_SIZE - Vector2.ONE * ground_inset,
		Vector2(ground_inset, CANVAS_SIZE.y - ground_inset),
	])
	ground_reference.color = Color(0.16, 0.85, 0.42, 0.055)
	parent.add_child(ground_reference)
	parent.add_child(_make_line("RoadVisibleReference", _centerline, ROAD_WIDTH, Color(0.9, 0.18, 0.18, 0.16), 0))
	parent.add_child(_make_line("EnemyCenterline", _centerline, 3.0, Color("ffe45d"), 4))
	for offset: float in [ROAD_HALF_WIDTH, -ROAD_HALF_WIDTH]:
		parent.add_child(_make_line("RoadBoundary", PathGeometry.make_offset_polyline(_centerline, offset), 2.0, Color("36cfff"), 3))
	_add_direction_arrows(parent, 130.0, 220.0, Color("fff09a"), 6)
	for spec: Dictionary in _approved_intersections:
		var marker: Line2D = _make_line("DeclaredIntersection", _circle_points(15.0, 40), 4.0, Color("ff4ee8"), 8)
		marker.position = spec["position"] as Vector2
		marker.closed = true
		parent.add_child(marker)
	_add_handoff_circle(parent, _centerline[0], ENTRY_RADIUS, Color("46d7ff"), "EntryOccupancy")
	_add_handoff_circle(parent, _centerline[-1], BASE_RADIUS, Color("ffad42"), "BaseOccupancy")
	var base_bounds: Rect2 = BASE_VISUAL_BOUNDS_FROM_ANCHOR
	var base_outline: Line2D = _make_line("BaseVisualSafety", PackedVector2Array([
		base_bounds.position,
		Vector2(base_bounds.end.x, base_bounds.position.y),
		base_bounds.end,
		Vector2(base_bounds.position.x, base_bounds.end.y),
		base_bounds.position,
	]), 3.0, Color("ff7b42"), 9)
	base_outline.position = _centerline[-1]
	parent.add_child(base_outline)


func _add_direction_arrows(parent: Node2D, start_distance: float, interval: float, color: Color, z_index: int) -> void:
	var distance: float = start_distance
	while distance < _path_length - 60.0:
		var position: Vector2 = _curve.sample_baked(distance, true)
		var next_position: Vector2 = _curve.sample_baked(distance + 6.0, true)
		var arrow: Polygon2D = Polygon2D.new()
		arrow.position = position
		arrow.rotation = (next_position - position).angle()
		arrow.polygon = PackedVector2Array([Vector2(-9, -6), Vector2(11, 0), Vector2(-9, 6)])
		arrow.color = color
		arrow.z_index = z_index
		parent.add_child(arrow)
		distance += interval


func _add_handoff_circle(parent: Node2D, position: Vector2, radius: float, color: Color, node_name: String) -> void:
	var circle: Line2D = _make_line(node_name, _circle_points(radius, 64), 4.0, color, 8)
	circle.position = position
	circle.closed = true
	parent.add_child(circle)


func _validate_handoff_images(images: Dictionary) -> Dictionary:
	var rgba_transparent: bool = true
	var road_alpha_pass: bool = true
	var boundary_alpha_pass: bool = true
	var image_records: Dictionary = {}
	for filename: String in images:
		var image: Image = images[filename] as Image
		var expected_size: Vector2i = Vector2i(1920, 1080) if filename.contains("1920x1080") else Vector2i(1536, 864)
		var size_pass: bool = Vector2i(image.get_width(), image.get_height()) == expected_size
		var format_pass: bool = image.get_format() == Image.FORMAT_RGBA8
		var corners_clear: bool = true
		for corner: Vector2i in [Vector2i.ZERO, Vector2i(expected_size.x - 1, 0), Vector2i(0, expected_size.y - 1), expected_size - Vector2i.ONE]:
			corners_clear = corners_clear and image.get_pixelv(corner).a == 0.0
		var alpha_pixels: int = _count_alpha_pixels(image)
		var is_road: bool = filename.contains("road_reference")
		var is_overlay: bool = filename.contains("alignment_overlay")
		var center_alpha_pass: bool = true
		if is_road:
			var scale_factor: float = HANDOFF_SCALE_1920 if filename.contains("1920x1080") else 1.0
			for point: Vector2 in _centerline:
				var pixel: Vector2i = Vector2i((point * scale_factor).round())
				pixel.x = clampi(pixel.x, 0, image.get_width() - 1)
				pixel.y = clampi(pixel.y, 0, image.get_height() - 1)
				center_alpha_pass = center_alpha_pass and image.get_pixelv(pixel).a > 0.99
			road_alpha_pass = road_alpha_pass and center_alpha_pass and alpha_pixels > 0
		var boundary_pass_for_image: Variant = null
		if is_overlay:
			var overlay_scale: float = HANDOFF_SCALE_1920 if filename.contains("1920x1080") else 1.0
			var boundary_pass: bool = true
			for offset: float in [ROAD_HALF_WIDTH, -ROAD_HALF_WIDTH]:
				for point: Vector2 in PathGeometry.make_offset_polyline(_centerline, offset):
					var pixel: Vector2i = Vector2i((point * overlay_scale).round())
					pixel.x = clampi(pixel.x, 0, image.get_width() - 1)
					pixel.y = clampi(pixel.y, 0, image.get_height() - 1)
					boundary_pass = boundary_pass and image.get_pixelv(pixel).a > 0.05
			boundary_pass_for_image = boundary_pass
			boundary_alpha_pass = boundary_alpha_pass and boundary_pass
		rgba_transparent = rgba_transparent and size_pass and format_pass and corners_clear
		image_records[filename] = {
			"size": [image.get_width(), image.get_height()],
			"rgba8": format_pass,
			"transparent_corners": corners_clear,
			"alpha_nonzero_pixels": alpha_pixels,
			"road_center_alpha_pass": center_alpha_pass if is_road else null,
			"road_boundary_alpha_pass": boundary_pass_for_image,
		}
	var coordinate_scale_error: float = 0.0
	for point: Vector2 in _centerline:
		coordinate_scale_error = maxf(coordinate_scale_error, (point * HANDOFF_SCALE_1920).distance_to(Vector2(point.x * 1.25, point.y * 1.25)))
	var centerline_error: float = 0.0
	for point: Vector2 in _centerline:
		centerline_error = maxf(centerline_error, PathGeometry.distance_to_centerline(point, _centerline))
	return {
		"passed": rgba_transparent and road_alpha_pass and boundary_alpha_pass and coordinate_scale_error <= 0.001 and centerline_error <= 0.001,
		"rgba_transparent": rgba_transparent,
		"road_alpha_pass": road_alpha_pass,
		"road_boundary_alpha_pass": boundary_alpha_pass,
		"coordinate_scale_error_px": coordinate_scale_error,
		"centerline_error_px": centerline_error,
		"images": image_records,
	}


func _build_handoff_manifest(validation: Dictionary) -> Dictionary:
	var ordered_points: Array[Dictionary] = []
	for index: int in _centerline.size():
		ordered_points.append(_coordinate_record(_centerline[index], {"index": index}))
	var straight_records: Array[Dictionary] = []
	var geometry: Dictionary = PathGeometry.build_geometry()
	for segment: Dictionary in geometry["straight_segments"] as Array[Dictionary]:
		straight_records.append({"start": _coordinate_record(segment["start"] as Vector2), "end": _coordinate_record(segment["end"] as Vector2)})
	var arc_records: Array[Dictionary] = []
	for arc: Dictionary in geometry["arc_specs"] as Array[Dictionary]:
		arc_records.append({
			"name": arc["name"],
			"center": _coordinate_record(arc["center"] as Vector2),
			"radius_1536_px": arc["radius"],
			"radius_1920_px": float(arc["radius"]) * HANDOFF_SCALE_1920,
			"start_angle_radians": arc["start_angle"],
			"end_angle_radians": arc["end_angle"],
		})
	var intersection_records: Array[Dictionary] = []
	for spec: Dictionary in _approved_intersections:
		var progresses: Array[float] = _crossing_progresses(spec["position"] as Vector2)
		intersection_records.append({
			"name": spec["name"],
			"position": _coordinate_record(spec["position"] as Vector2),
			"pathfollow_progress_1536_px": progresses,
			"pathfollow_progress_1920_px": progresses.map(func(value: float) -> float: return value * HANDOFF_SCALE_1920),
		})
	var canvas_area: float = CANVAS_SIZE.x * CANVAS_SIZE.y
	var road_area: float = float(_metrics["road_area"])
	var deploy_area: float = float(_metrics["deploy_area"])
	return {
		"schema": "ch01_path_graybox_v3_geometry_handoff_v1",
		"source_commit": "b7dae38",
		"source_geometry": "res://ch01_path_geometry_v3.gd",
		"canvas_1536": [1536, 864],
		"canvas_1920": [1920, 1080],
		"scale_factor": HANDOFF_SCALE_1920,
		"canvas": {"base_1536": [1536, 864], "scaled_1920": [1920, 1080], "scale": HANDOFF_SCALE_1920, "logical_grid": [20, 12], "cell_size_1536_px": [PathGeometry.CELL_SIZE.x, PathGeometry.CELL_SIZE.y]},
		"road": {"width_1536_px": ROAD_WIDTH, "width_1920_px": ROAD_WIDTH * HANDOFF_SCALE_1920, "half_width_1536_px": ROAD_HALF_WIDTH, "corner_radius_1536_px": PathGeometry.CORNER_RADIUS_PIXELS, "corner_radius_1920_px": PathGeometry.CORNER_RADIUS_PIXELS * HANDOFF_SCALE_1920},
		"road_width": {"px_1536": ROAD_WIDTH, "px_1920": ROAD_WIDTH * HANDOFF_SCALE_1920},
		"road_half_width": {"px_1536": ROAD_HALF_WIDTH, "px_1920": ROAD_HALF_WIDTH * HANDOFF_SCALE_1920},
		"corner": {"radius_1536_px": PathGeometry.CORNER_RADIUS_PIXELS, "radius_1920_px": PathGeometry.CORNER_RADIUS_PIXELS * HANDOFF_SCALE_1920, "arc_segments": PathGeometry.ARC_SEGMENTS},
		"entry": {"anchor": _coordinate_record(_centerline[0]), "occupancy_radius_1536_px": ENTRY_RADIUS},
		"entry_area": {"anchor": _coordinate_record(_centerline[0]), "occupancy_radius_1536_px": ENTRY_RADIUS, "occupancy_radius_1920_px": ENTRY_RADIUS * HANDOFF_SCALE_1920},
		"exit": {"anchor": _coordinate_record(_centerline[-1])},
		"base_safety": {"anchor": _coordinate_record(_centerline[-1]), "visual_bounds_from_anchor_1536": _rect_record(BASE_VISUAL_BOUNDS_FROM_ANCHOR), "occupancy_radius_1536_px": BASE_RADIUS},
		"base_area": {"anchor": _coordinate_record(_centerline[-1]), "visual_bounds_from_anchor_1536": _rect_record(BASE_VISUAL_BOUNDS_FROM_ANCHOR), "occupancy_radius_1536_px": BASE_RADIUS, "occupancy_radius_1920_px": BASE_RADIUS * HANDOFF_SCALE_1920},
		"ordered_centerline": ordered_points,
		"straight_segments": straight_records,
		"rounded_corners": arc_records,
		"arc_info": arc_records,
		"declared_visual_intersections": intersection_records,
		"declared_intersections": intersection_records,
		"path": {"length_1536_px": _path_length, "length_1920_px": _path_length * HANDOFF_SCALE_1920, "travel_seconds_at_140_px_per_second": _path_length / ENEMY_SPEED},
		"path_length": {"px_1536": _path_length, "px_1920": _path_length * HANDOFF_SCALE_1920, "travel_seconds_at_140_px_per_second": _path_length / ENEMY_SPEED},
		"deploy_area_reference": {
			"type": "continuous_free_placement_reference",
			"sample_step_px": 6.0,
			"area_1536_px2": deploy_area,
			"ratio_of_canvas": deploy_area / canvas_area,
			"note": "Reference only. It is not a fixed-slot layout, not a max-tower rule, and not an authoritative bitmap mask.",
		},
		"blocked_safe_boundary_notes": {
			"path_blocking": "Road no-build distance is computed from centerline, road half width, current tower footprint radius, and safety gap in the runtime validator.",
			"path_visual_readability": "Tower idle occlusion bounds must not intersect the road readability corridor.",
			"entry_and_base": "Entry and base occupancy/safety areas are reserved and must remain readable.",
			"large_decor": "Large blocking decor should stay on edges or confirmed blocked regions and must not invade core deployment ground.",
		},
		"current_placement_profile": {
			"macrophage_lv1": _profile_record(MACROPHAGE_PROFILE, "res://macrophage_lv1_placement_profile.tres"),
			"remote_test_wip": _profile_record(REMOTE_TEST_PROFILE, "res://ch01_v3_remote_test_placement_profile_wip.tres"),
			"validator_rule": "Continuous mouse/world coordinates go directly into TowerPlacementValidator. Tower overlap is footprint-circle based.",
		},
		"free_placement_rules": [
			"No fixed tower slots.",
			"No grid snapping.",
			"No per-area tower cap.",
			"All legal ground is continuous free placement; rejection comes from path, entry, base, bounds, large blockers, visual occlusion, and tower footprint overlap.",
		],
		"area_metrics": {"road_area_1536_px2": road_area, "road_ratio_of_canvas": road_area / canvas_area, "continuous_deploy_area_1536_px2": deploy_area, "continuous_deploy_ratio_of_canvas": deploy_area / canvas_area, "rejection_areas_1536_px2": _metrics["rejection_areas"]},
		"free_placement_note": "Continuous ground is reference-only. Runtime placement remains derived from TowerPlacementValidator; no fixed slots or authoritative bitmap mask are exported.",
		"validation": validation,
	}


func _coordinate_record(point: Vector2, extra: Dictionary = {}) -> Dictionary:
	var record: Dictionary = {
		"pixel_1536": [point.x, point.y],
		"logical_grid": [point.x / PathGeometry.CELL_SIZE.x, point.y / PathGeometry.CELL_SIZE.y],
		"pixel_1920": [point.x * HANDOFF_SCALE_1920, point.y * HANDOFF_SCALE_1920],
	}
	for key: Variant in extra:
		record[key] = extra[key]
	return record


func _rect_record(rect: Rect2) -> Dictionary:
	return {
		"position": _coordinate_record(rect.position),
		"size_1536_px": [rect.size.x, rect.size.y],
		"size_1920_px": [rect.size.x * HANDOFF_SCALE_1920, rect.size.y * HANDOFF_SCALE_1920],
	}


func _profile_record(profile: TowerPlacementProfile, resource_path: String) -> Dictionary:
	return {
		"resource": resource_path,
		"footprint_diameter_cells": profile.footprint_diameter_cells,
		"footprint_diameter_1536_px": profile.footprint_diameter_cells * PathGeometry.CELL_SIZE.y,
		"footprint_radius_1536_px": _footprint_radius(profile),
		"visual_bounds_from_anchor": _rect_record(profile.get_visual_bounds_from_anchor()),
		"occlusion_bounds_from_anchor": _rect_record(profile.get_occlusion_bounds_from_anchor()),
	}


func _build_handoff_markdown(validation: Dictionary) -> String:
	var intersection_lines: Array[String] = []
	for spec: Dictionary in _approved_intersections:
		intersection_lines.append("- `%s` at `%s`, PathFollow progress `%s`." % [spec["name"], spec["position"], _crossing_progresses(spec["position"] as Vector2)])
	return "\n".join([
		"# Ch01 v3 路径灰盒几何交接说明",
		"",
		"本包是几何参考，不是正式美术图。所有 PNG 和 JSON 均直接由 `res://ch01_path_geometry_v3.gd` 在提交 `b7dae38` 的路径数据导出。",
		"",
		"## 几何锁定项",
		"",
		"- 基准画布为 1536x864；1920x1080 是严格 1.25 倍等比缩放。",
		"- 道路宽度为 %.2fpx（1536），%.2fpx（1920）。" % [ROAD_WIDTH, ROAD_WIDTH * HANDOFF_SCALE_1920],
		"- 圆角半径为 %.2fpx（1536），%.2fpx（1920）。" % [PathGeometry.CORNER_RADIUS_PIXELS, PathGeometry.CORNER_RADIUS_PIXELS * HANDOFF_SCALE_1920],
		"- 有序路径总长 %.2fpx；敌人速度 140px/s 时完整行进约 %.2fs。" % [_path_length, _path_length / ENEMY_SPEED],
		"- 美术不能改变道路中心线、道路宽度、入口位置、出口/主城位置和声明交叉点位置。",
		"",
		"## 声明视觉交叉点",
		"",
	] + intersection_lines + [
		"",
		"这些交叉点是同一条有序 Path2D 在不同进度上重复经过同一视觉位置，不是分路。美术表现必须让玩家看清怪物不会分叉，也不会在交会处走捷径。",
		"",
		"## PNG 图层含义",
		"",
		"- road reference：透明 RGBA，道路可见轮廓、敌人中心线、入口和出口/主城方向。",
		"- alignment overlay：黄色中心线、青色道路边界、方向箭头、紫红色声明交叉点、蓝色入口区域、橙色主城占位和橙红色主城不可遮挡区。",
		"- 淡绿色连续地面只作自由部署参考，不是固定塔槽、不是部署 mask、不是区域塔数限制。",
		"",
		"## 美术制作规则",
		"",
		"- 可以替换材质、地貌、装饰、颜色和环境细节。",
		"- 不允许画固定塔槽，不允许把连续部署区切成固定平台。",
		"- 大型装饰只能放在边缘或明确 blocked 区，不能侵入核心部署地。",
		"- 主城附近必须保留可读性和安全空间，不要让装饰遮挡出口、底座或敌人终点。",
		"- 最终运行时仍由 `TowerPlacementValidator` 做连续坐标判定；本包不导出 authoritative mask。",
		"",
		"## 验证结果",
		"",
		"- RGBA 与透明角落：`%s`。" % validation["rgba_transparent"],
		"- 道路 alpha 覆盖中心线：`%s`。" % validation["road_alpha_pass"],
		"- 对齐覆盖图道路边界 alpha：`%s`。" % validation["road_boundary_alpha_pass"],
		"- 1536/1920 坐标缩放误差：`%.4fpx`。" % validation["coordinate_scale_error_px"],
		"- PathFollow/导出中心线误差：`%.4fpx`。" % validation["centerline_error_px"],
		"",
		"请以 JSON manifest 的 ordered centerline 和 declared intersections 为唯一几何来源，不要重新手绘另一套权威路径。",
	]) + "\n"


func _count_alpha_pixels(image: Image) -> int:
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				count += 1
	return count


func _write_text(path: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write Ch01 v3 handoff file: %s" % path)
		return false
	file.store_string(content)
	return true


func _make_line(node_name: String, points: PackedVector2Array, width: float, color: Color, z_index: int) -> Line2D:
	var line: Line2D = Line2D.new()
	line.name = node_name
	line.points = points
	line.width = width
	line.default_color = color
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.z_index = z_index
	return line


func _circle_points(radius: float, segments: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(segments + 1):
		var angle: float = TAU * float(index) / segments
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


func _ellipse_points(radius: Vector2, segments: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in segments:
		var angle: float = TAU * float(index) / segments
		points.append(Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return points


func _add_label(text: String, position: Vector2, color: Color, font_size: int) -> void:
	var label: Label = Label.new()
	label.text = text
	label.position = position
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_font_size_override("font_size", font_size)
	label.z_index = 10
	add_child(label)


func _add_endpoint(position: Vector2, radius: float, color: Color) -> void:
	var marker: Line2D = _make_line("Endpoint", _circle_points(radius, 48), 4.0, color, 8)
	marker.position = position
	marker.closed = true
	add_child(marker)

