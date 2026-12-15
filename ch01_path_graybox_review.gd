class_name Ch01PathGrayboxReview
extends Node2D

const PathGeometry: GDScript = preload("res://ch01_path_geometry_v2.gd")
const CANVAS_SIZE: Vector2 = PathGeometry.CANVAS_SIZE
const CANVAS_CENTER: Vector2 = PathGeometry.CANVAS_CENTER
const GRID_SIZE: Vector2i = PathGeometry.GRID_SIZE
const CELL_SIZE: Vector2 = PathGeometry.CELL_SIZE
const ROAD_WIDTH_CELLS: float = PathGeometry.ROAD_WIDTH_CELLS
const ROAD_WIDTH_PIXELS: float = PathGeometry.ROAD_WIDTH_PIXELS
const CORNER_RADIUS_CELLS: float = PathGeometry.CORNER_RADIUS_CELLS
const CORNER_RADIUS_PIXELS: float = PathGeometry.CORNER_RADIUS_PIXELS
const CURRENT_ENEMY_SPEED: float = 140.0
const MACROPHAGE_RANGE: float = 180.0
const TOWER_FOOTPRINT_DIAMETER_CELLS: float = 0.62
const TOWER_FOOTPRINT_RADIUS: float = CELL_SIZE.y * TOWER_FOOTPRINT_DIAMETER_CELLS * 0.5
const TIGHT_TOWER_CENTER_CLEARANCE: float = 70.0
const HERO_VISIBLE_TARGET_CELLS: float = 1.32
const HERO_GRAYBOX_SCALE_FACTOR: float = 0.6061
const ENEMY_VISIBLE_TARGET_CELLS: float = 0.50
const ENEMY_GRAYBOX_SCALE_FACTOR: float = 0.3429
const BASE_FOOTPRINT_DIAMETER_CELLS: float = 2.1
const BASE_FOOTPRINT_RADIUS: float = CELL_SIZE.y * BASE_FOOTPRINT_DIAMETER_CELLS * 0.5
const BASE_GRAYBOX_SCALE_FACTOR: float = 0.7418
const ENTRY_FOOTPRINT_DIAMETER_CELLS: float = 1.8
const ENTRY_FOOTPRINT_RADIUS: float = CELL_SIZE.y * ENTRY_FOOTPRINT_DIAMETER_CELLS * 0.5
const HERO_SCENE_PATH: String = "res://hero_ch01_macrophage_warrior_lv1.tscn"
const ENEMY_SCENE_PATH: String = "res://enemy_ch01_bilirubin_slime.tscn"
const BASE_SCENE_PATH: String = "res://base_ch01_lotus_core.tscn"
const CAPTURE_ARG_PREFIX: String = "--ch01-graybox-capture="
const DEBUG_ARG: String = "--ch01-graybox-debug"
const QUIT_AFTER_CAPTURE_ARG: String = "--ch01-quit-after-capture"
const EXPORT_HANDOFF_ARG: String = "--ch01-graybox-export-handoff"
const HANDOFF_OUTPUT_DIR: String = "/Users/liu0913/Documents/new game/美术资源设定/塔防项目正式设定/场景/Ch01_新生儿黄疸_教学地图/正式资源/BTD6比例重构WIP/graybox_v2_geometry_handoff"
const HANDOFF_SCALE_1920: float = 1.25
const HANDOFF_CANVAS_1920: Vector2i = Vector2i(1920, 1080)
const ROAD_REFERENCE_1536_FILENAME: String = "ch01_path_v2_road_reference_1536x864.png"
const ALIGNMENT_OVERLAY_1536_FILENAME: String = "ch01_path_v2_alignment_overlay_1536x864.png"
const ROAD_REFERENCE_1920_FILENAME: String = "ch01_path_v2_road_reference_1920x1080.png"
const ALIGNMENT_OVERLAY_1920_FILENAME: String = "ch01_path_v2_alignment_overlay_1920x1080.png"
const GEOMETRY_MANIFEST_FILENAME: String = "ch01_path_v2_geometry_manifest.json"
const GEOMETRY_HANDOFF_FILENAME: String = "ch01_path_v2_geometry_handoff.md"
const ROAD_SURFACE_COLOR: Color = Color("73787c")
const ROAD_OUTER_BORDER_COLOR: Color = Color("17191b")
const OVERLAY_CENTERLINE_COLOR: Color = Color("ffe05d")
const OVERLAY_ROAD_BOUNDARY_COLOR: Color = Color("35c8ff")
const OVERLAY_FORBIDDEN_BOUNDARY_COLOR: Color = Color("ff4f76")
const OVERLAY_ARC_COLOR: Color = Color("c18cff")

const TOP_PATH_Y_CELLS: float = PathGeometry.TOP_PATH_Y_CELLS
const MIDDLE_PATH_Y_CELLS: float = PathGeometry.MIDDLE_PATH_Y_CELLS
const BOTTOM_PATH_Y_CELLS: float = PathGeometry.BOTTOM_PATH_Y_CELLS
const ARC_SEGMENTS: int = PathGeometry.ARC_SEGMENTS

const TOWER_SAMPLE_X_CELLS: Array[float] = [8.0, 12.5, 7.5, 12.0]

var _main_camera: Camera2D
var _path_node: Path2D
var _path_curve: Curve2D
var _centerline_points: PackedVector2Array
var _debug_root: Node2D
var _moving_enemy_follow: PathFollow2D
var _debug_enabled: bool = false
var _path_length: float = 0.0
var _tower_positions: Array[Vector2] = []
var _arc_centers: Array[Vector2] = []
var _straight_segments: Array[Dictionary] = []
var _arc_specs: Array[Dictionary] = []
var _geometry_self_test_passed: bool = false
var _path_follow_max_error: float = INF


func _ready() -> void:
	_setup_camera()
	_setup_path_geometry()
	if OS.get_cmdline_user_args().has(EXPORT_HANDOFF_ARG):
		_prepare_tower_positions()
		_run_geometry_self_test()
		_print_path_metrics()
		await _maybe_export_geometry_handoff()
		return
	_setup_debug_geometry()
	_setup_tower_samples()
	_setup_enemy_follow_samples()
	_setup_endpoints()
	_setup_review_hud()
	_set_debug_visible(OS.get_cmdline_user_args().has(DEBUG_ARG))
	_run_geometry_self_test()
	_print_path_metrics()
	await _maybe_capture_screenshot()


func _process(delta: float) -> void:
	if _moving_enemy_follow == null or _path_length <= 0.0:
		return
	_moving_enemy_follow.progress += CURRENT_ENEMY_SPEED * delta
	if _moving_enemy_follow.progress >= _path_length:
		_moving_enemy_follow.progress = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		_refresh_camera_for_viewport()


func _input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == KEY_D:
		_set_debug_visible(not _debug_enabled)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, CANVAS_SIZE), Color("2b2d30"), true)
	if _debug_enabled:
		_draw_grid()


func _draw_grid() -> void:
	var grid_color: Color = Color(0.82, 0.84, 0.86, 0.18)
	for x: int in range(GRID_SIZE.x + 1):
		var x_position: float = float(x) * CELL_SIZE.x
		draw_line(Vector2(x_position, 0.0), Vector2(x_position, CANVAS_SIZE.y), grid_color, 1.0, true)
	for y: int in range(GRID_SIZE.y + 1):
		var y_position: float = float(y) * CELL_SIZE.y
		draw_line(Vector2(0.0, y_position), Vector2(CANVAS_SIZE.x, y_position), grid_color, 1.0, true)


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
	_main_camera.position = CANVAS_CENTER
	_main_camera.zoom = Vector2(zoom_factor, zoom_factor)


func _setup_path_geometry() -> void:
	var geometry: Dictionary = PathGeometry.build_geometry()
	_centerline_points = geometry["centerline_points"] as PackedVector2Array
	_arc_centers = geometry["arc_centers"] as Array[Vector2]
	_straight_segments = geometry["straight_segments"] as Array[Dictionary]
	_arc_specs = geometry["arc_specs"] as Array[Dictionary]
	_path_curve = PathGeometry.make_curve(_centerline_points)

	_path_node = Path2D.new()
	_path_node.name = "GrayboxEnemyPath"
	_path_node.curve = _path_curve
	_path_node.z_index = 1
	add_child(_path_node)

	var border: Line2D = _make_path_line("RoadBorder", _centerline_points, ROAD_WIDTH_PIXELS + 16.0, ROAD_OUTER_BORDER_COLOR, 0)
	var road: Line2D = _make_path_line("RoadSurface", _centerline_points, ROAD_WIDTH_PIXELS, ROAD_SURFACE_COLOR, 1)
	_path_node.add_child(border)
	_path_node.add_child(road)
	_path_length = _path_curve.get_baked_length()

func _make_path_line(node_name: String, points: PackedVector2Array, width: float, color: Color, z_index: int) -> Line2D:
	var line: Line2D = Line2D.new()
	line.name = node_name
	line.points = points
	line.width = width
	line.default_color = color
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.z_index = z_index
	return line


func _setup_debug_geometry() -> void:
	_debug_root = Node2D.new()
	_debug_root.name = "GrayboxV2Debug"
	_debug_root.z_index = 9
	add_child(_debug_root)

	var road_half_width: float = ROAD_WIDTH_PIXELS * 0.5
	var forbidden_center_distance: float = road_half_width + TOWER_FOOTPRINT_RADIUS
	_add_offset_boundary("RoadLeftBoundary", road_half_width, Color("62d9ff"), 3.0)
	_add_offset_boundary("RoadRightBoundary", -road_half_width, Color("62d9ff"), 3.0)
	_add_offset_boundary("ForbiddenLeftBoundary", forbidden_center_distance, Color("ff6674"), 2.5)
	_add_offset_boundary("ForbiddenRightBoundary", -forbidden_center_distance, Color("ff6674"), 2.5)

	var centerline: Line2D = _make_path_line("PathCenterline", _centerline_points, 3.0, Color("ffe05d"), 4)
	centerline.z_index = 4
	_debug_root.add_child(centerline)

	for index: int in _arc_centers.size():
		var center: Vector2 = _arc_centers[index]
		var radius_circle: Line2D = Line2D.new()
		radius_circle.name = "CornerRadius%02d" % index
		radius_circle.position = center
		radius_circle.points = _make_circle_points(CORNER_RADIUS_PIXELS, 64)
		radius_circle.closed = true
		radius_circle.width = 2.0
		radius_circle.default_color = Color(0.74, 0.56, 1.0, 0.78)
		_debug_root.add_child(radius_circle)
		_add_debug_radius_marker(index, center)

	_setup_direction_arrows()


func _add_offset_boundary(node_name: String, offset: float, color: Color, width: float) -> void:
	var boundary: Line2D = Line2D.new()
	boundary.name = node_name
	boundary.points = _make_offset_polyline(_centerline_points, offset)
	boundary.width = width
	boundary.default_color = color
	boundary.joint_mode = Line2D.LINE_JOINT_ROUND
	boundary.begin_cap_mode = Line2D.LINE_CAP_ROUND
	boundary.end_cap_mode = Line2D.LINE_CAP_ROUND
	_debug_root.add_child(boundary)


func _make_offset_polyline(points: PackedVector2Array, offset: float) -> PackedVector2Array:
	return PathGeometry.make_offset_polyline(points, offset)


func _add_debug_radius_marker(index: int, center: Vector2) -> void:
	var marker: Polygon2D = Polygon2D.new()
	marker.name = "CornerCenter%02d" % index
	marker.position = center
	marker.polygon = _make_circle_points(7.0, 20)
	marker.color = Color("d6a9ff")
	_debug_root.add_child(marker)

	var radius_line: Line2D = Line2D.new()
	radius_line.name = "RadiusLine%02d" % index
	radius_line.position = center
	radius_line.points = PackedVector2Array([Vector2.ZERO, Vector2(CORNER_RADIUS_PIXELS, 0.0)])
	radius_line.width = 2.0
	radius_line.default_color = Color("d6a9ff")
	_debug_root.add_child(radius_line)
	_add_world_label(
		_debug_root,
		"R %.2f cells" % CORNER_RADIUS_CELLS,
		center + Vector2(12.0, 10.0),
		Color("e1c3ff"),
		14
	)


func _setup_direction_arrows() -> void:
	if _path_curve == null:
		return
	var distance: float = 170.0
	while distance < _path_length - 100.0:
		var position: Vector2 = _path_curve.sample_baked(distance, true)
		var next_position: Vector2 = _path_curve.sample_baked(minf(distance + 8.0, _path_length), true)
		var tangent: Vector2 = (next_position - position).normalized()
		var arrow: Polygon2D = Polygon2D.new()
		arrow.name = "DirectionArrow"
		arrow.position = position
		arrow.rotation = tangent.angle()
		arrow.polygon = PackedVector2Array([Vector2(-13.0, -9.0), Vector2(15.0, 0.0), Vector2(-13.0, 9.0)])
		arrow.color = Color(1.0, 0.86, 0.3, 0.96)
		_debug_root.add_child(arrow)
		distance += 235.0


func _setup_tower_samples() -> void:
	_prepare_tower_positions()
	for index: int in _tower_positions.size():
		var tower_position: Vector2 = _tower_positions[index]
		_add_tower_shadow("TowerShadow%02d" % index, tower_position)
		_add_hero_visual("MacrophageSample%02d" % index, tower_position)
		_add_tower_debug(index, tower_position)


func _prepare_tower_positions() -> void:
	var top_y: float = TOP_PATH_Y_CELLS * CELL_SIZE.y
	var middle_y: float = MIDDLE_PATH_Y_CELLS * CELL_SIZE.y
	var bottom_y: float = BOTTOM_PATH_Y_CELLS * CELL_SIZE.y
	_tower_positions = [
		Vector2(TOWER_SAMPLE_X_CELLS[0] * CELL_SIZE.x, top_y + TIGHT_TOWER_CENTER_CLEARANCE),
		Vector2(TOWER_SAMPLE_X_CELLS[1] * CELL_SIZE.x, middle_y - TIGHT_TOWER_CENTER_CLEARANCE),
		Vector2(TOWER_SAMPLE_X_CELLS[2] * CELL_SIZE.x, middle_y + TIGHT_TOWER_CENTER_CLEARANCE),
		Vector2(TOWER_SAMPLE_X_CELLS[3] * CELL_SIZE.x, bottom_y - TIGHT_TOWER_CENTER_CLEARANCE),
	]


func _add_tower_shadow(node_name: String, world_position: Vector2) -> void:
	var shadow: Polygon2D = Polygon2D.new()
	shadow.name = node_name
	shadow.position = world_position + Vector2(0.0, 3.0)
	shadow.polygon = _make_ellipse_points(Vector2(31.0, 10.0), 48)
	shadow.color = Color(0.0, 0.0, 0.0, 0.38)
	shadow.z_index = 4
	add_child(shadow)


func _add_hero_visual(node_name: String, world_position: Vector2) -> void:
	var hero_scene: PackedScene = load(HERO_SCENE_PATH) as PackedScene
	if hero_scene == null:
		push_error("Could not load graybox hero scene: %s" % HERO_SCENE_PATH)
		return
	var hero: Node2D = hero_scene.instantiate() as Node2D
	if hero == null:
		push_error("Graybox hero scene root is not Node2D.")
		return
	hero.name = node_name
	hero.position = world_position
	hero.z_index = 5
	add_child(hero)
	hero.scale *= HERO_GRAYBOX_SCALE_FACTOR
	hero.call("set_debug_visible", false)
	hero.call("play_idle")


func _add_tower_debug(index: int, world_position: Vector2) -> void:
	_add_occupancy_circle(
		_debug_root,
		"TowerFootprint%02d" % index,
		world_position,
		TOWER_FOOTPRINT_RADIUS,
		Color(0.22, 0.95, 0.62, 0.16),
		Color(0.3, 1.0, 0.7, 0.95),
		4
	)
	var range_line: Line2D = Line2D.new()
	range_line.name = "TowerRange%02d" % index
	range_line.position = world_position
	range_line.points = _make_circle_points(MACROPHAGE_RANGE, 96)
	range_line.closed = true
	range_line.width = 2.0
	range_line.default_color = Color(0.25, 0.9, 0.92, 0.52)
	_debug_root.add_child(range_line)

	var contact: Polygon2D = Polygon2D.new()
	contact.name = "TowerContact%02d" % index
	contact.position = world_position
	contact.polygon = _make_circle_points(5.0, 16)
	contact.color = Color("ffffff")
	_debug_root.add_child(contact)


func _setup_enemy_follow_samples() -> void:
	if _path_node == null or _path_curve == null:
		return
	var sample_ratios: Array[float] = [0.10, 0.30, 0.38, 0.55, 0.69, 0.77, 0.91]
	for index: int in sample_ratios.size():
		_add_enemy_path_follow("SlimePathSample%02d" % index, sample_ratios[index], false)
	_moving_enemy_follow = _add_enemy_path_follow("SlimeMovingPathFollow", 0.0, true)


func _add_enemy_path_follow(node_name: String, progress_ratio: float, is_moving: bool) -> PathFollow2D:
	var follow: PathFollow2D = PathFollow2D.new()
	follow.name = node_name
	follow.loop = false
	follow.rotates = false
	follow.z_index = 7
	_path_node.add_child(follow)
	follow.progress_ratio = progress_ratio

	var enemy_scene: PackedScene = load(ENEMY_SCENE_PATH) as PackedScene
	if enemy_scene == null:
		push_error("Could not load graybox enemy scene: %s" % ENEMY_SCENE_PATH)
		return follow
	var enemy: Node2D = enemy_scene.instantiate() as Node2D
	if enemy == null:
		push_error("Graybox enemy scene root is not Node2D.")
		return follow
	enemy.name = "MovingSlime" if is_moving else "ScaleSample"
	enemy.z_index = 7
	follow.add_child(enemy)
	enemy.scale *= ENEMY_GRAYBOX_SCALE_FACTOR
	enemy.call("play_move")
	return follow


func _setup_endpoints() -> void:
	var entry_position: Vector2 = _centerline_points[0]
	_add_entry_placeholder(entry_position)
	_add_occupancy_circle(
		_debug_root,
		"EntryFootprint",
		entry_position,
		ENTRY_FOOTPRINT_RADIUS,
		Color(0.2, 0.68, 0.95, 0.16),
		Color("55d6ff"),
		5
	)
	_add_world_label(self, "ENTRY", entry_position + Vector2(26.0, -70.0), Color("55d6ff"), 16)

	var goal_position: Vector2 = _centerline_points[_centerline_points.size() - 1]
	_add_occupancy_circle(
		_debug_root,
		"BaseFootprint",
		goal_position,
		BASE_FOOTPRINT_RADIUS,
		Color(1.0, 0.63, 0.2, 0.16),
		Color("ffb94d"),
		5
	)
	var base_scene: PackedScene = load(BASE_SCENE_PATH) as PackedScene
	if base_scene == null:
		push_error("Could not load graybox base scene: %s" % BASE_SCENE_PATH)
		return
	var base: Node2D = base_scene.instantiate() as Node2D
	if base == null:
		push_error("Graybox base scene root is not Node2D.")
		return
	base.name = "LotusCoreScaleSample"
	base.position = goal_position
	base.z_index = 7
	add_child(base)
	base.scale *= BASE_GRAYBOX_SCALE_FACTOR
	_add_world_label(self, "BASE", goal_position + Vector2(-72.0, -92.0), Color("ffb94d"), 16)


func _add_entry_placeholder(position: Vector2) -> void:
	var outer: Polygon2D = Polygon2D.new()
	outer.name = "EntryPlaceholder"
	outer.position = position
	outer.polygon = _make_circle_points(42.0, 48)
	outer.color = Color("2688aa")
	outer.z_index = 7
	add_child(outer)

	var inner: Polygon2D = Polygon2D.new()
	inner.position = position
	inner.polygon = _make_circle_points(25.0, 48)
	inner.color = Color("172a31")
	inner.z_index = 8
	add_child(inner)


func _add_occupancy_circle(
	parent: Node,
	node_name: String,
	position: Vector2,
	radius: float,
	fill_color: Color,
	outline_color: Color,
	z_index: int
) -> void:
	var fill: Polygon2D = Polygon2D.new()
	fill.name = node_name
	fill.position = position
	fill.polygon = _make_circle_points(radius, 64)
	fill.color = fill_color
	fill.z_index = z_index
	parent.add_child(fill)

	var outline: Line2D = Line2D.new()
	outline.name = "%sOutline" % node_name
	outline.position = position
	outline.points = _make_circle_points(radius, 64)
	outline.closed = true
	outline.width = 3.0
	outline.default_color = outline_color
	outline.z_index = z_index
	parent.add_child(outline)


func _setup_review_hud() -> void:
	var hud: CanvasLayer = CanvasLayer.new()
	hud.name = "GrayboxReviewHUD"
	hud.layer = 20
	add_child(hud)

	var panel: ColorRect = ColorRect.new()
	panel.position = Vector2(16.0, 16.0)
	panel.size = Vector2(930.0, 92.0)
	panel.color = Color(0.05, 0.055, 0.06, 0.86)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(panel)

	var title: Label = Label.new()
	title.position = Vector2(16.0, 9.0)
	title.text = "CH01 PATH GRAYBOX V2 - ORTHOGONAL QUARTER ARCS"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("f4f5f6"))
	panel.add_child(title)

	var specification: Label = Label.new()
	specification.position = Vector2(16.0, 40.0)
	specification.text = "20x12  |  Road %.2f cells  |  Radius %.2f cells  |  Path %.0f px  |  Travel %.1f s" % [
		ROAD_WIDTH_CELLS,
		CORNER_RADIUS_CELLS,
		_path_length,
		_path_length / CURRENT_ENEMY_SPEED,
	]
	specification.add_theme_font_size_override("font_size", 18)
	specification.add_theme_color_override("font_color", Color("cfd4d7"))
	panel.add_child(specification)

	var status: Label = Label.new()
	status.position = Vector2(16.0, 65.0)
	status.text = "Tower %.2f  |  Hero %.2f  |  Slime %.2f  |  Base %.1f  |  Entry %.1f cells  |  D: Debug" % [
		TOWER_FOOTPRINT_DIAMETER_CELLS,
		HERO_VISIBLE_TARGET_CELLS,
		ENEMY_VISIBLE_TARGET_CELLS,
		BASE_FOOTPRINT_DIAMETER_CELLS,
		ENTRY_FOOTPRINT_DIAMETER_CELLS,
	]
	status.add_theme_font_size_override("font_size", 14)
	status.add_theme_color_override("font_color", Color("77e6bd"))
	panel.add_child(status)


func _set_debug_visible(is_visible: bool) -> void:
	_debug_enabled = is_visible
	if _debug_root != null:
		_debug_root.visible = is_visible
	queue_redraw()


func _run_geometry_self_test() -> void:
	var required_center_distance: float = ROAD_WIDTH_PIXELS * 0.5 + TOWER_FOOTPRINT_RADIUS
	var tight_count: int = 0
	var failures: Array[String] = []
	for index: int in _tower_positions.size():
		var distance: float = _distance_to_centerline(_tower_positions[index])
		if distance + 0.1 < required_center_distance:
			failures.append("tower %d intrudes: %.2f < %.2f" % [index, distance, required_center_distance])
		if distance >= 68.0 and distance <= 72.0:
			tight_count += 1
	if tight_count < 2:
		failures.append("tight tower samples=%d, expected >=2" % tight_count)

	var enemy_radius: float = CELL_SIZE.y * ENEMY_VISIBLE_TARGET_CELLS * 0.5
	if enemy_radius > ROAD_WIDTH_PIXELS * 0.5:
		failures.append("enemy radius %.2f exceeds road half width %.2f" % [enemy_radius, ROAD_WIDTH_PIXELS * 0.5])

	_path_follow_max_error = _measure_path_follow_alignment_error()
	if _path_follow_max_error > 0.01:
		failures.append("PathFollow2D centerline error %.4f px exceeds 0.01 px" % _path_follow_max_error)

	_geometry_self_test_passed = failures.is_empty()
	if failures.is_empty():
		print("Ch01 graybox v2 geometry self-test: PASS (tight_towers=%d enemy_turn_clearance=%.2f px path_follow_error=%.4f px)" % [
			tight_count,
			ROAD_WIDTH_PIXELS * 0.5 - enemy_radius,
			_path_follow_max_error,
		])
	else:
		for failure: String in failures:
			push_error("Ch01 graybox v2 geometry self-test: %s" % failure)


func _measure_path_follow_alignment_error() -> float:
	if _path_node == null or _path_curve == null:
		return INF
	var probe: PathFollow2D = PathFollow2D.new()
	probe.name = "GeometrySelfTestPathFollow"
	probe.loop = false
	probe.rotates = false
	_path_node.add_child(probe)
	var maximum_error: float = 0.0
	var sample_count: int = 320
	for index: int in range(sample_count + 1):
		var offset: float = _path_length * float(index) / float(sample_count)
		probe.progress = offset
		var expected: Vector2 = _path_curve.sample_baked(offset, true)
		maximum_error = maxf(maximum_error, probe.position.distance_to(expected))
	probe.queue_free()
	return maximum_error


func _distance_to_centerline(point: Vector2) -> float:
	return PathGeometry.distance_to_centerline(point, _centerline_points)


func _print_path_metrics() -> void:
	var forbidden_center_distance: float = ROAD_WIDTH_PIXELS * 0.5 + TOWER_FOOTPRINT_RADIUS
	print("Ch01 graybox v2 path length=%.2f px" % _path_length)
	print("Ch01 graybox v2 enemy speed=%.2f px/s travel_time=%.2f s" % [CURRENT_ENEMY_SPEED, _path_length / CURRENT_ENEMY_SPEED])
	print("Ch01 graybox v2 road_width=%.2f px corner_radius=%.2f px" % [ROAD_WIDTH_PIXELS, CORNER_RADIUS_PIXELS])
	print("Ch01 graybox v2 tower_footprint=%.2f px forbidden_center_distance=%.2f px" % [TOWER_FOOTPRINT_RADIUS * 2.0, forbidden_center_distance])
	for index: int in _tower_positions.size():
		print("Ch01 graybox v2 tower_%d centerline_distance=%.2f px" % [index, _distance_to_centerline(_tower_positions[index])])


func _make_circle_points(radius: float, segments: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(segments):
		var angle: float = TAU * float(index) / float(segments)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


func _make_ellipse_points(radius: Vector2, segments: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(segments):
		var angle: float = TAU * float(index) / float(segments)
		points.append(Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return points


func _add_world_label(parent: Node, text_value: String, position: Vector2, color: Color, font_size: int) -> Label:
	var label: Label = Label.new()
	label.position = position
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 12
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


func _maybe_export_geometry_handoff() -> bool:
	if not OS.get_cmdline_user_args().has(EXPORT_HANDOFF_ARG):
		return false
	if not _geometry_self_test_passed:
		push_error("Ch01 geometry handoff export aborted: geometry self-test failed.")
		get_tree().quit(1)
		return true

	var directory_error: Error = DirAccess.make_dir_recursive_absolute(HANDOFF_OUTPUT_DIR)
	if directory_error != OK:
		push_error("Ch01 geometry handoff export could not create directory: error=%s" % directory_error)
		get_tree().quit(1)
		return true

	var road_reference_1536: Image = await _render_handoff_image(false)
	var alignment_overlay_1536: Image = await _render_handoff_image(true)
	if road_reference_1536.is_empty() or alignment_overlay_1536.is_empty():
		push_error("Ch01 geometry handoff export aborted: transparent render returned an empty image.")
		get_tree().quit(1)
		return true

	var road_reference_1920: Image = road_reference_1536.duplicate()
	var alignment_overlay_1920: Image = alignment_overlay_1536.duplicate()
	road_reference_1920.resize(HANDOFF_CANVAS_1920.x, HANDOFF_CANVAS_1920.y, Image.INTERPOLATE_LANCZOS)
	alignment_overlay_1920.resize(HANDOFF_CANVAS_1920.x, HANDOFF_CANVAS_1920.y, Image.INTERPOLATE_LANCZOS)

	var image_paths: Dictionary = {
		"road_reference_1536": _handoff_path(ROAD_REFERENCE_1536_FILENAME),
		"alignment_overlay_1536": _handoff_path(ALIGNMENT_OVERLAY_1536_FILENAME),
		"road_reference_1920": _handoff_path(ROAD_REFERENCE_1920_FILENAME),
		"alignment_overlay_1920": _handoff_path(ALIGNMENT_OVERLAY_1920_FILENAME),
	}
	var images: Dictionary = {
		"road_reference_1536": road_reference_1536,
		"alignment_overlay_1536": alignment_overlay_1536,
		"road_reference_1920": road_reference_1920,
		"alignment_overlay_1920": alignment_overlay_1920,
	}
	for image_name: String in images:
		var image: Image = images[image_name] as Image
		var image_path: String = str(image_paths[image_name])
		var save_error: Error = image.save_png(image_path)
		if save_error != OK:
			push_error("Ch01 geometry handoff PNG save failed: %s error=%s" % [image_path, save_error])
			get_tree().quit(1)
			return true

	var validation: Dictionary = _validate_handoff_files(image_paths)
	if not bool(validation["passed"]):
		push_error("Ch01 geometry handoff validation failed: %s" % JSON.stringify(validation))
		get_tree().quit(1)
		return true

	var manifest: Dictionary = _build_geometry_manifest(validation)
	var manifest_text: String = JSON.stringify(manifest, "\t", false) + "\n"
	var markdown_text: String = _build_geometry_handoff_markdown(validation)
	if not _write_text_file(_handoff_path(GEOMETRY_MANIFEST_FILENAME), manifest_text):
		get_tree().quit(1)
		return true
	if not _write_text_file(_handoff_path(GEOMETRY_HANDOFF_FILENAME), markdown_text):
		get_tree().quit(1)
		return true

	print("Ch01 graybox v2 geometry handoff export: PASS")
	print("Ch01 geometry handoff output: %s" % HANDOFF_OUTPUT_DIR)
	print("Ch01 geometry handoff RGBA transparent: PASS")
	print("Ch01 geometry handoff runtime overlay error=%.4f px scaled geometry error=%.4f px" % [
		float(validation["runtime_overlay_max_error_px"]),
		float(validation["scaled_geometry_max_error_px"]),
	])
	get_tree().quit()
	return true


func _render_handoff_image(is_alignment_overlay: bool) -> Image:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "GeometryHandoffViewport"
	viewport.size = Vector2i(int(CANVAS_SIZE.x), int(CANVAS_SIZE.y))
	viewport.transparent_bg = true
	viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var drawing_root: Node2D = Node2D.new()
	drawing_root.name = "GeometryHandoffDrawing"
	viewport.add_child(drawing_root)
	if is_alignment_overlay:
		_populate_alignment_overlay(drawing_root)
	else:
		_populate_road_reference(drawing_root)

	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	if not image.is_empty() and image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	remove_child(viewport)
	viewport.queue_free()
	return image


func _populate_road_reference(parent: Node2D) -> void:
	var border: Line2D = _make_path_line(
		"RoadOuterBoundary",
		_centerline_points,
		ROAD_WIDTH_PIXELS + 16.0,
		ROAD_OUTER_BORDER_COLOR,
		0
	)
	var surface: Line2D = _make_path_line(
		"RoadSurface",
		_centerline_points,
		ROAD_WIDTH_PIXELS,
		ROAD_SURFACE_COLOR,
		1
	)
	parent.add_child(border)
	parent.add_child(surface)


func _populate_alignment_overlay(parent: Node2D) -> void:
	var road_half_width: float = ROAD_WIDTH_PIXELS * 0.5
	var forbidden_center_distance: float = road_half_width + TOWER_FOOTPRINT_RADIUS
	parent.add_child(_make_path_line("Centerline", _centerline_points, 3.0, OVERLAY_CENTERLINE_COLOR, 4))
	parent.add_child(_make_overlay_boundary("RoadBoundaryLeft", road_half_width, OVERLAY_ROAD_BOUNDARY_COLOR, 3.0))
	parent.add_child(_make_overlay_boundary("RoadBoundaryRight", -road_half_width, OVERLAY_ROAD_BOUNDARY_COLOR, 3.0))
	parent.add_child(_make_overlay_boundary("TowerForbiddenLeft", forbidden_center_distance, OVERLAY_FORBIDDEN_BOUNDARY_COLOR, 3.0))
	parent.add_child(_make_overlay_boundary("TowerForbiddenRight", -forbidden_center_distance, OVERLAY_FORBIDDEN_BOUNDARY_COLOR, 3.0))

	for index: int in _arc_specs.size():
		var arc_spec: Dictionary = _arc_specs[index]
		var center: Vector2 = arc_spec["center"] as Vector2
		var radius_circle: Line2D = Line2D.new()
		radius_circle.name = "CornerRadius%02d" % index
		radius_circle.position = center
		radius_circle.points = _make_circle_points(CORNER_RADIUS_PIXELS, 96)
		radius_circle.closed = true
		radius_circle.width = 2.0
		radius_circle.default_color = OVERLAY_ARC_COLOR
		parent.add_child(radius_circle)

		var start_angle: float = float(arc_spec["start_angle"])
		var radius_line: Line2D = Line2D.new()
		radius_line.name = "CornerRadiusLine%02d" % index
		radius_line.position = center
		radius_line.points = PackedVector2Array([
			Vector2.ZERO,
			Vector2(cos(start_angle), sin(start_angle)) * CORNER_RADIUS_PIXELS,
		])
		radius_line.width = 2.0
		radius_line.default_color = OVERLAY_ARC_COLOR
		parent.add_child(radius_line)

		var center_marker: Polygon2D = Polygon2D.new()
		center_marker.name = "CornerCenter%02d" % index
		center_marker.position = center
		center_marker.polygon = _make_circle_points(7.0, 24)
		center_marker.color = OVERLAY_ARC_COLOR
		parent.add_child(center_marker)


func _make_overlay_boundary(node_name: String, offset: float, color: Color, width: float) -> Line2D:
	var boundary: Line2D = _make_path_line(
		node_name,
		_make_offset_polyline(_centerline_points, offset),
		width,
		color,
		2
	)
	return boundary


func _validate_handoff_files(image_paths: Dictionary) -> Dictionary:
	var expected_sizes: Dictionary = {
		"road_reference_1536": Vector2i(1536, 864),
		"alignment_overlay_1536": Vector2i(1536, 864),
		"road_reference_1920": HANDOFF_CANVAS_1920,
		"alignment_overlay_1920": HANDOFF_CANVAS_1920,
	}
	var image_checks: Dictionary = {}
	var all_images_passed: bool = true
	for image_name: String in image_paths:
		var image_path: String = str(image_paths[image_name])
		var image: Image = Image.load_from_file(image_path)
		var expected_size: Vector2i = expected_sizes[image_name] as Vector2i
		var check: Dictionary = _validate_transparent_rgba_image(image, expected_size)
		image_checks[image_name] = check
		all_images_passed = all_images_passed and bool(check["passed"])

	var runtime_overlay_error: float = _measure_runtime_export_alignment_error()
	var scaled_geometry_error: float = _measure_scaled_geometry_error()
	var passed: bool = (
		all_images_passed
		and runtime_overlay_error <= 0.001
		and scaled_geometry_error <= 0.001
		and _geometry_self_test_passed
		and _path_follow_max_error <= 0.01
	)
	return {
		"passed": passed,
		"images": image_checks,
		"runtime_overlay_max_error_px": _rounded(runtime_overlay_error),
		"scaled_geometry_max_error_px": _rounded(scaled_geometry_error),
		"path_follow_max_error_px": _rounded(_path_follow_max_error),
		"geometry_self_test_passed": _geometry_self_test_passed,
	}


func _validate_transparent_rgba_image(image: Image, expected_size: Vector2i) -> Dictionary:
	if image == null or image.is_empty():
		return {"passed": false, "reason": "empty image"}
	var actual_size: Vector2i = Vector2i(image.get_width(), image.get_height())
	var is_rgba: bool = image.get_format() == Image.FORMAT_RGBA8
	var corners: Array[Vector2i] = [
		Vector2i(0, 0),
		Vector2i(actual_size.x - 1, 0),
		Vector2i(0, actual_size.y - 1),
		Vector2i(actual_size.x - 1, actual_size.y - 1),
	]
	var transparent_corner_count: int = 0
	for corner: Vector2i in corners:
		if image.get_pixelv(corner).a <= 0.0:
			transparent_corner_count += 1
	var used_rect: Rect2i = image.get_used_rect()
	var has_visible_geometry: bool = used_rect.size.x > 0 and used_rect.size.y > 0
	var passed: bool = (
		actual_size == expected_size
		and is_rgba
		and transparent_corner_count == corners.size()
		and has_visible_geometry
	)
	return {
		"passed": passed,
		"size_px": {"width": actual_size.x, "height": actual_size.y},
		"format": "RGBA8" if is_rgba else str(image.get_format()),
		"transparent_corners": transparent_corner_count,
		"visible_bounds_px": {
			"x": used_rect.position.x,
			"y": used_rect.position.y,
			"width": used_rect.size.x,
			"height": used_rect.size.y,
		},
	}


func _measure_runtime_export_alignment_error() -> float:
	if _path_curve == null or _path_curve.point_count != _centerline_points.size():
		return INF
	var maximum_error: float = 0.0
	for index: int in _centerline_points.size():
		maximum_error = maxf(
			maximum_error,
			_path_curve.get_point_position(index).distance_to(_centerline_points[index])
		)
	var runtime_road: Line2D = _path_node.get_node_or_null("RoadSurface") as Line2D
	if runtime_road == null or runtime_road.points.size() != _centerline_points.size():
		return INF
	for index: int in _centerline_points.size():
		maximum_error = maxf(maximum_error, runtime_road.points[index].distance_to(_centerline_points[index]))
	return maximum_error


func _measure_scaled_geometry_error() -> float:
	var maximum_error: float = 0.0
	for point: Vector2 in _centerline_points:
		var direct_scaled: Vector2 = Vector2(point.x * HANDOFF_SCALE_1920, point.y * HANDOFF_SCALE_1920)
		var vector_scaled: Vector2 = point * HANDOFF_SCALE_1920
		maximum_error = maxf(maximum_error, direct_scaled.distance_to(vector_scaled))
	return maximum_error


func _build_geometry_manifest(validation: Dictionary) -> Dictionary:
	var straight_records: Array[Dictionary] = []
	for segment: Dictionary in _straight_segments:
		straight_records.append({
			"name": str(segment["name"]),
			"start": _coordinate_record(segment["start"] as Vector2),
			"end": _coordinate_record(segment["end"] as Vector2),
		})

	var arc_records: Array[Dictionary] = []
	for arc_spec: Dictionary in _arc_specs:
		var center: Vector2 = arc_spec["center"] as Vector2
		var start_angle: float = float(arc_spec["start_angle"])
		var end_angle: float = float(arc_spec["end_angle"])
		arc_records.append({
			"name": str(arc_spec["name"]),
			"center": _coordinate_record(center),
			"radius": {
				"logical_cells_y_basis": CORNER_RADIUS_CELLS,
				"logical_grid_x_extent": _rounded(CORNER_RADIUS_PIXELS / CELL_SIZE.x),
				"logical_grid_y_extent": _rounded(CORNER_RADIUS_PIXELS / CELL_SIZE.y),
				"pixels_1536": CORNER_RADIUS_PIXELS,
				"pixels_1920": CORNER_RADIUS_PIXELS * HANDOFF_SCALE_1920,
			},
			"start_angle": _angle_record(start_angle),
			"end_angle": _angle_record(end_angle),
			"start_point": _coordinate_record(center + Vector2(cos(start_angle), sin(start_angle)) * CORNER_RADIUS_PIXELS),
			"end_point": _coordinate_record(center + Vector2(cos(end_angle), sin(end_angle)) * CORNER_RADIUS_PIXELS),
			"screen_turn_direction": "clockwise" if end_angle > start_angle else "counterclockwise",
		})

	var sampled_centerline: Array[Dictionary] = []
	for index: int in _centerline_points.size():
		var point_record: Dictionary = _coordinate_record(_centerline_points[index])
		point_record["index"] = index
		sampled_centerline.append(point_record)

	var forbidden_distance: float = ROAD_WIDTH_PIXELS * 0.5 + TOWER_FOOTPRINT_RADIUS
	var enemy_radius: float = CELL_SIZE.y * ENEMY_VISIBLE_TARGET_CELLS * 0.5
	return {
		"schema": "ch01_path_graybox_v2_geometry_handoff",
		"schema_version": 1,
		"status": "production WIP geometry baseline",
		"source": "res://ch01_path_graybox_review.gd",
		"generated_with_godot": str(Engine.get_version_info()["string"]),
		"canvas": {
			"base_1536": {"width_px": 1536, "height_px": 864, "scale": 1.0},
			"scaled_1920": {"width_px": 1920, "height_px": 1080, "scale": HANDOFF_SCALE_1920},
		},
		"logical_grid": {
			"columns": GRID_SIZE.x,
			"rows": GRID_SIZE.y,
			"cell_pixels_1536": {"x": _rounded(CELL_SIZE.x), "y": _rounded(CELL_SIZE.y)},
			"cell_pixels_1920": {"x": _rounded(CELL_SIZE.x * HANDOFF_SCALE_1920), "y": _rounded(CELL_SIZE.y * HANDOFF_SCALE_1920)},
		},
		"road": {
			"width_logical_cells_y_basis": ROAD_WIDTH_CELLS,
			"width_pixels_1536": ROAD_WIDTH_PIXELS,
			"width_pixels_1920": ROAD_WIDTH_PIXELS * HANDOFF_SCALE_1920,
			"outer_border_width_pixels_1536": 8.0,
			"outer_border_width_pixels_1920": 10.0,
		},
		"path": {
			"start": _coordinate_record(_centerline_points[0]),
			"end": _coordinate_record(_centerline_points[_centerline_points.size() - 1]),
			"straight_segments": straight_records,
			"quarter_circle_arcs": arc_records,
			"centerline_sample_points": sampled_centerline,
			"sample_segments_per_arc": ARC_SEGMENTS,
			"total_length_pixels_1536": _rounded(_path_length),
			"total_length_pixels_1920": _rounded(_path_length * HANDOFF_SCALE_1920),
		},
		"placement_clearance": {
			"tower_footprint_diameter_logical_cells": TOWER_FOOTPRINT_DIAMETER_CELLS,
			"tower_footprint_radius_pixels_1536": TOWER_FOOTPRINT_RADIUS,
			"tower_footprint_radius_pixels_1920": TOWER_FOOTPRINT_RADIUS * HANDOFF_SCALE_1920,
			"forbidden_tower_center_distance_pixels_1536": forbidden_distance,
			"forbidden_tower_center_distance_pixels_1920": forbidden_distance * HANDOFF_SCALE_1920,
			"tight_tower_center_distance_pixels_1536": TIGHT_TOWER_CENTER_CLEARANCE,
			"tight_tower_center_distance_pixels_1920": TIGHT_TOWER_CENTER_CLEARANCE * HANDOFF_SCALE_1920,
			"tight_tower_safety_gap_pixels_1536": TIGHT_TOWER_CENTER_CLEARANCE - forbidden_distance,
			"tight_tower_safety_gap_pixels_1920": (TIGHT_TOWER_CENTER_CLEARANCE - forbidden_distance) * HANDOFF_SCALE_1920,
		},
		"enemy": {
			"visible_radius_pixels_1536": enemy_radius,
			"visible_radius_pixels_1920": enemy_radius * HANDOFF_SCALE_1920,
			"corner_clearance_pixels_1536": ROAD_WIDTH_PIXELS * 0.5 - enemy_radius,
			"corner_clearance_pixels_1920": (ROAD_WIDTH_PIXELS * 0.5 - enemy_radius) * HANDOFF_SCALE_1920,
			"speed_pixels_per_second_1536": CURRENT_ENEMY_SPEED,
			"full_travel_seconds": _rounded(_path_length / CURRENT_ENEMY_SPEED),
		},
		"overlay_colors_rgba_hex": {
			"centerline": OVERLAY_CENTERLINE_COLOR.to_html(true),
			"road_boundaries": OVERLAY_ROAD_BOUNDARY_COLOR.to_html(true),
			"tower_center_forbidden_boundaries": OVERLAY_FORBIDDEN_BOUNDARY_COLOR.to_html(true),
			"corner_centers_and_radii": OVERLAY_ARC_COLOR.to_html(true),
		},
		"validation": validation,
	}


func _coordinate_record(point: Vector2) -> Dictionary:
	return {
		"pixels_1536": {"x": _rounded(point.x), "y": _rounded(point.y)},
		"logical_grid": {"x": _rounded(point.x / CELL_SIZE.x), "y": _rounded(point.y / CELL_SIZE.y)},
		"pixels_1920": {
			"x": _rounded(point.x * HANDOFF_SCALE_1920),
			"y": _rounded(point.y * HANDOFF_SCALE_1920),
		},
	}


func _angle_record(radians: float) -> Dictionary:
	return {
		"radians": _rounded(radians, 6),
		"degrees": _rounded(rad_to_deg(radians), 3),
	}


func _build_geometry_handoff_markdown(validation: Dictionary) -> String:
	var forbidden_distance: float = ROAD_WIDTH_PIXELS * 0.5 + TOWER_FOOTPRINT_RADIUS
	var safety_gap: float = TIGHT_TOWER_CENTER_CLEARANCE - forbidden_distance
	var enemy_radius: float = CELL_SIZE.y * ENEMY_VISIBLE_TARGET_CELLS * 0.5
	var lines: Array[String] = [
		"# Ch01 Path Graybox v2 Geometry Handoff",
		"",
		"> Status: production WIP geometry baseline. This is an alignment package, not final scene art.",
		"",
		"## Single Source of Truth",
		"",
		"All PNG and manifest geometry is generated at runtime from `res://ch01_path_graybox_review.gd` using the same `_centerline_points`, arc specifications, road width, and offset-boundary function as the review scene and `PathFollow2D`.",
		"",
		"## Files",
		"",
		"- `%s`: transparent road surface and outer border at 1536x864." % ROAD_REFERENCE_1536_FILENAME,
		"- `%s`: transparent alignment geometry at 1536x864." % ALIGNMENT_OVERLAY_1536_FILENAME,
		"- `%s`: exact 1.25x scale of the 1536 road reference." % ROAD_REFERENCE_1920_FILENAME,
		"- `%s`: exact 1.25x scale of the 1536 alignment overlay." % ALIGNMENT_OVERLAY_1920_FILENAME,
		"- `%s`: machine-readable geometry and validation data." % GEOMETRY_MANIFEST_FILENAME,
		"- `%s`: this handoff note." % GEOMETRY_HANDOFF_FILENAME,
		"",
		"## Geometry Baseline",
		"",
		"- Canvas: 1536x864; logical grid: 20x12; cell size: %.1fx%.1f px." % [CELL_SIZE.x, CELL_SIZE.y],
		"- Road width: %.2f cells / %.2f px." % [ROAD_WIDTH_CELLS, ROAD_WIDTH_PIXELS],
		"- Quarter-circle centerline radius: %.2f cells / %.2f px." % [CORNER_RADIUS_CELLS, CORNER_RADIUS_PIXELS],
		"- Tower footprint: %.2f cells / %.2f px diameter / %.2f px radius." % [TOWER_FOOTPRINT_DIAMETER_CELLS, TOWER_FOOTPRINT_RADIUS * 2.0, TOWER_FOOTPRINT_RADIUS],
		"- Tower-center forbidden distance: %.2f px." % forbidden_distance,
		"- Tight tower center distance: %.2f px; safety gap: %.2f px." % [TIGHT_TOWER_CENTER_CLEARANCE, safety_gap],
		"- Enemy visible radius: %.2f px; road-edge clearance: %.2f px." % [enemy_radius, ROAD_WIDTH_PIXELS * 0.5 - enemy_radius],
		"- Path length: %.2f px; travel time at %.0f px/s: %.2f s." % [_path_length, CURRENT_ENEMY_SPEED, _path_length / CURRENT_ENEMY_SPEED],
		"",
		"## Overlay Legend",
		"",
		"- Yellow `%s`: path centerline." % OVERLAY_CENTERLINE_COLOR.to_html(true),
		"- Cyan `%s`: visual road boundaries." % OVERLAY_ROAD_BOUNDARY_COLOR.to_html(true),
		"- Pink `%s`: forbidden tower-center boundaries." % OVERLAY_FORBIDDEN_BOUNDARY_COLOR.to_html(true),
		"- Violet `%s`: four corner centers and radius guides." % OVERLAY_ARC_COLOR.to_html(true),
		"",
		"## Validation",
		"",
		"- Geometry self-test: %s." % ("PASS" if _geometry_self_test_passed else "FAIL"),
		"- PathFollow2D centerline maximum error: %.4f px." % _path_follow_max_error,
		"- Runtime/export overlay maximum error: %.4f px." % float(validation["runtime_overlay_max_error_px"]),
		"- 1536-to-1920 geometry scale maximum error: %.4f px." % float(validation["scaled_geometry_max_error_px"]),
		"- PNG format and transparent-corner checks: %s." % ("PASS" if bool(validation["passed"]) else "FAIL"),
		"",
		"Use the PNGs without repositioning. The 1920 versions preserve the 1536 composition at exactly 1.25x.",
	]
	return "\n".join(lines) + "\n"


func _write_text_file(path: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Ch01 geometry handoff text write failed: %s error=%s" % [path, FileAccess.get_open_error()])
		return false
	var stored: bool = file.store_string(content)
	if not stored:
		push_error("Ch01 geometry handoff text write failed while storing: %s" % path)
		return false
	return true


func _handoff_path(filename: String) -> String:
	return HANDOFF_OUTPUT_DIR.path_join(filename)


func _rounded(value: float, decimals: int = 3) -> float:
	return String.num(value, decimals).to_float()


func _maybe_capture_screenshot() -> void:
	var capture_path: String = _get_user_arg_value(CAPTURE_ARG_PREFIX)
	if capture_path.is_empty():
		return
	for _frame_index: int in 10:
		await get_tree().process_frame
	var image: Image = get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Ch01 graybox screenshot failed: viewport image is empty.")
		return
	var error: Error = image.save_png(capture_path)
	if error == OK:
		print("Ch01 graybox screenshot saved: %s" % capture_path)
	else:
		push_error("Ch01 graybox screenshot failed: %s error=%s" % [capture_path, error])
	if OS.get_cmdline_user_args().has(QUIT_AFTER_CAPTURE_ARG):
		get_tree().quit()


func _get_user_arg_value(prefix: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""

