class_name Ch01RuntimeModuleValidation
extends Node2D

const PathGeometry: GDScript = preload("res://ch01_path_geometry_v2.gd")
const RegionAdapter: GDScript = preload("res://ch01_placement_region_adapter.gd")
const Validator: GDScript = preload("res://tower_placement_validator.gd")
const CANVAS_SIZE: Vector2 = PathGeometry.CANVAS_SIZE
const MEDIUM_VISUAL_SAFE_BOUNDS: Rect2 = Rect2(-47.52, -47.52, 95.04, 95.04)
const QUIT_ARG: String = "--ch01-runtime-validation-quit"

@onready var _runtime_scene: Node2D = %RuntimeScene
@onready var _camera: Camera2D = %MainCamera

var _passed_count: int = 0
var _total_count: int = 0


func _ready() -> void:
	_refresh_camera()
	await get_tree().process_frame
	var visual_passed: bool = _runtime_scene.validate_visual_integrity()
	_record("formal runtime visual integrity", visual_passed)
	_run_coordinate_bridge_tests()
	_run_directional_visual_bounds_tests()
	_run_path_corridor_tests()
	await _run_base_state_texture_tests()
	_run_placement_tests()
	var all_passed: bool = _passed_count == _total_count
	print("Ch01 runtime module validation: %s (%d/%d)" % [
		"PASS" if all_passed else "FAIL",
		_passed_count,
		_total_count,
	])
	if QUIT_ARG in OS.get_cmdline_user_args():
		get_tree().quit(0 if all_passed else 1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		_refresh_camera()


func _refresh_camera() -> void:
	if _camera == null:
		return
	var viewport_size: Vector2 = get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var runtime_canvas: Vector2 = _runtime_scene.get_canvas_size() if _runtime_scene != null else Vector2(1920, 1080)
	var fit: float = minf(viewport_size.x / runtime_canvas.x, viewport_size.y / runtime_canvas.y)
	_camera.position = runtime_canvas * 0.5
	_camera.zoom = Vector2.ONE * fit


func _run_coordinate_bridge_tests() -> void:
	var source_canvas: Vector2 = _runtime_scene.get_source_canvas_size()
	var scaled_bounds: Vector2 = source_canvas * Ch01SceneRuntime.VISUAL_SCALE
	var entry_visual_anchor: Vector2 = _runtime_scene.get_entry_visual_anchor()
	var base_visual_anchor: Vector2 = _runtime_scene.get_base_visual_anchor()
	var path_start_anchor: Vector2 = RegionAdapter.get_path_start_anchor()
	var path_goal_anchor: Vector2 = RegionAdapter.get_path_goal_anchor()
	_record("1920 visual canvas scales to 1536x864 world bounds", scaled_bounds.is_equal_approx(CANVAS_SIZE))
	_record("entry visual anchor y matches path start anchor y", is_equal_approx(entry_visual_anchor.y, path_start_anchor.y))
	_record("base visual anchor is distinct from path goal anchor", base_visual_anchor.distance_to(path_goal_anchor) > 1.0)

	var geometry: Dictionary = PathGeometry.build_geometry()
	var centerline: PackedVector2Array = geometry["centerline_points"] as PackedVector2Array
	var outside_count: int = 0
	var sample_count: int = 0
	for index: int in range(centerline.size() - 1):
		var segment_start: Vector2 = centerline[index]
		var segment_end: Vector2 = centerline[index + 1]
		var steps: int = maxi(1, ceili(segment_start.distance_to(segment_end) / 2.0))
		for step: int in range(steps + 1):
			var point: Vector2 = segment_start.lerp(segment_end, float(step) / float(steps))
			sample_count += 1
			if not _runtime_scene.is_world_point_on_visible_road(point):
				outside_count += 1
	_record("1536 path centerline remains inside visible road alpha (%d samples)" % sample_count, outside_count == 0)


func _run_base_state_texture_tests() -> void:
	var base: BaseCh01LotusCore = _runtime_scene.get_base_instance() as BaseCh01LotusCore
	var state_checks: Array[Dictionary] = [
		{"name": "healthy", "call": Callable(base, "set_healthy"), "suffix": "base_ch01_lotus_core_healthy_01.png"},
		{"name": "hit", "call": Callable(base, "set_hit"), "suffix": "base_ch01_lotus_core_hit_01.png"},
		{"name": "damaged", "call": Callable(base, "set_damaged"), "suffix": "base_ch01_lotus_core_damaged_01.png"},
		{"name": "critical", "call": Callable(base, "set_critical"), "suffix": "base_ch01_lotus_core_critical_01.png"},
		{"name": "healed", "call": Callable(base, "set_healed"), "suffix": "base_ch01_lotus_core_healed_01.png"},
	]
	var all_states_passed: bool = true
	for state_check: Dictionary in state_checks:
		var state_call: Callable = state_check["call"] as Callable
		state_call.call()
		var texture_path: String = base.sprite.texture.resource_path
		var state_passed: bool = texture_path.ends_with(str(state_check["suffix"]))
		print("%s base %s imported texture switch" % ["PASS" if state_passed else "FAIL", state_check["name"]])
		all_states_passed = state_passed and all_states_passed
	await get_tree().create_timer(0.25).timeout
	_record("base healthy/hit/damaged/critical/healed texture regression", all_states_passed)


func _run_directional_visual_bounds_tests() -> void:
	var validator: TowerPlacementValidator = Validator.new() as TowerPlacementValidator
	validator.configure(
		Rect2(0, 0, 100, 100),
		PackedVector2Array(),
		0.0,
		0.0,
		[],
		[],
		[],
		[]
	)
	var bounds: Rect2 = Rect2(-11, -23, 28, 54)
	var epsilon: float = 0.01
	_record("directional visual left crop rejects", validator.get_rejection_reason(Vector2(11.0 - epsilon, 50), 0.0, bounds) == Validator.REASON_VISUAL_CROP)
	_record("directional visual right crop rejects", validator.get_rejection_reason(Vector2(83.0 + epsilon, 50), 0.0, bounds) == Validator.REASON_VISUAL_CROP)
	_record("directional visual top crop rejects", validator.get_rejection_reason(Vector2(50, 23.0 - epsilon), 0.0, bounds) == Validator.REASON_VISUAL_CROP)
	_record("directional visual bottom crop rejects", validator.get_rejection_reason(Vector2(50, 69.0 + epsilon), 0.0, bounds) == Validator.REASON_VISUAL_CROP)
	_record("directional visual left edge allows", validator.is_allowed(Vector2(11, 50), 0.0, bounds))
	_record("directional visual right edge allows", validator.is_allowed(Vector2(83, 50), 0.0, bounds))
	_record("directional visual top edge allows", validator.is_allowed(Vector2(50, 23), 0.0, bounds))
	_record("directional visual bottom edge allows", validator.is_allowed(Vector2(50, 69), 0.0, bounds))


func _run_path_corridor_tests() -> void:
	var horizontal: PackedVector2Array = PackedVector2Array([Vector2(10, 50), Vector2(90, 50)])
	var vertical: PackedVector2Array = PackedVector2Array([Vector2(50, 10), Vector2(50, 90)])
	_record("horizontal road upper tight rect allows", not Validator.rect_intersects_path_corridor(Rect2(40, 29, 20, 10), horizontal, 10.0))
	_record("horizontal road lower occlusion rejects", Validator.rect_intersects_path_corridor(Rect2(40, 55, 20, 10), horizontal, 10.0))
	_record("horizontal road lower distant rect allows", not Validator.rect_intersects_path_corridor(Rect2(40, 61, 20, 10), horizontal, 10.0))
	_record("vertical road left occlusion rejects", Validator.rect_intersects_path_corridor(Rect2(35, 40, 10, 20), vertical, 10.0))
	_record("vertical road right occlusion rejects", Validator.rect_intersects_path_corridor(Rect2(55, 40, 10, 20), vertical, 10.0))
	_record("segment endpoint proximity rejects", Validator.rect_intersects_path_corridor(Rect2(94, 46, 5, 8), horizontal, 10.0))

	var quarter_arc: PackedVector2Array = PackedVector2Array()
	for index: int in 17:
		var angle: float = lerpf(0.0, PI * 0.5, float(index) / 16.0)
		quarter_arc.append(Vector2(cos(angle), sin(angle)) * 50.0)
	var midpoint: Vector2 = Vector2(cos(PI * 0.25), sin(PI * 0.25)) * 50.0
	var radial: Vector2 = midpoint.normalized()
	_record("quarter arc inner occlusion rejects", Validator.rect_intersects_path_corridor(Rect2(midpoint - radial * 8.0 - Vector2(3, 3), Vector2(6, 6)), quarter_arc, 10.0))
	_record("quarter arc outer occlusion rejects", Validator.rect_intersects_path_corridor(Rect2(midpoint + radial * 8.0 - Vector2(3, 3), Vector2(6, 6)), quarter_arc, 10.0))

	var validator: TowerPlacementValidator = Validator.new() as TowerPlacementValidator
	validator.configure(Rect2(0, 0, 100, 100), horizontal, 10.0, 0.0, [], [], [], [], 4.0)
	var reason: StringName = validator.get_rejection_reason(
		Vector2(50, 65),
		1.0,
		Rect2(-5, -20, 10, 20),
		Rect2(-5, -20, 10, 20)
	)
	_record("footprint legal but body occlusion returns path_visual_occlusion", reason == Validator.REASON_PATH_VISUAL_OCCLUSION)


func _run_placement_tests() -> void:
	var validator: TowerPlacementValidator = RegionAdapter.create_validator()
	var medium_radius: float = RegionAdapter.footprint_radius_from_diameter_cells(0.62)
	var top_y: float = PathGeometry.TOP_PATH_Y_CELLS * PathGeometry.CELL_SIZE.y
	var medium_at_70: Vector2 = Vector2(760.0, top_y + 70.0)
	_record("medium tower at 70px is allowed", validator.is_allowed(medium_at_70, medium_radius, MEDIUM_VISUAL_SAFE_BOUNDS))
	_record("road intrusion is rejected", validator.get_rejection_reason(Vector2(760.0, top_y + 60.0), medium_radius, MEDIUM_VISUAL_SAFE_BOUNDS) == Validator.REASON_ROAD)
	_record("entry blocker rejects", validator.get_rejection_reason(validator.path_centerline[0], medium_radius, MEDIUM_VISUAL_SAFE_BOUNDS) == Validator.REASON_ENTRY)
	_record("base blocker rejects", validator.get_rejection_reason(validator.path_centerline[-1], medium_radius, MEDIUM_VISUAL_SAFE_BOUNDS) == Validator.REASON_BASE)
	_record("canvas footprint boundary rejects", validator.get_rejection_reason(Vector2(medium_radius - 2.0, 430.0), medium_radius, MEDIUM_VISUAL_SAFE_BOUNDS) == Validator.REASON_BOUNDARY)
	_record("decor candidate blocker rejects", validator.get_rejection_reason(Vector2(1025, 812), medium_radius, MEDIUM_VISUAL_SAFE_BOUNDS) == Validator.REASON_DECOR)

	var existing_towers: Array[Dictionary] = [{"position": medium_at_70, "radius": medium_radius}]
	_record("existing tower overlap rejects", validator.get_rejection_reason(medium_at_70, medium_radius, MEDIUM_VISUAL_SAFE_BOUNDS, Rect2(), existing_towers) == Validator.REASON_TOWER_OVERLAP)

	var footprint_sizes: Array[float] = [0.52, 0.62, 0.72, 0.95]
	var previous_minimum: float = -INF
	var radii_change_distance: bool = true
	for diameter_cells: float in footprint_sizes:
		var radius: float = RegionAdapter.footprint_radius_from_diameter_cells(diameter_cells)
		var minimum_distance: float = validator.road_half_width + radius + validator.safety_gap
		var sample: Vector2 = Vector2(820.0, top_y + minimum_distance)
		radii_change_distance = radii_change_distance and minimum_distance > previous_minimum
		radii_change_distance = radii_change_distance and validator.is_allowed(sample, radius, MEDIUM_VISUAL_SAFE_BOUNDS)
		previous_minimum = minimum_distance
	_record("tower radii change minimum road distance", radii_change_distance)

	var curve: Curve2D = PathGeometry.make_curve(validator.path_centerline)
	_record("shared graybox v2 path length remains 3792.79px", absf(curve.get_baked_length() - 3792.793) < 0.02)
	_record("near decor candidate remains allowed", validator.is_allowed(Vector2(900, 60), medium_radius, MEDIUM_VISUAL_SAFE_BOUNDS))
	var visual_boundary_point: Vector2 = Vector2(medium_radius + 2.0, 390.0)
	var footprint_inside_canvas: bool = visual_boundary_point.x - medium_radius >= 0.0
	_record(
		"footprint valid but visible model would crop",
		footprint_inside_canvas and validator.get_rejection_reason(visual_boundary_point, medium_radius, MEDIUM_VISUAL_SAFE_BOUNDS) == Validator.REASON_VISUAL_CROP
	)

	var small_radius: float = RegionAdapter.footprint_radius_from_diameter_cells(0.52)
	var extra_large_radius: float = RegionAdapter.footprint_radius_from_diameter_cells(0.95)
	var small_minimum: float = validator.road_half_width + small_radius + validator.safety_gap
	var extra_large_minimum: float = validator.road_half_width + extra_large_radius + validator.safety_gap
	_record("small footprint uses its own road clearance", validator.is_allowed(Vector2(1180, top_y + small_minimum), small_radius, Rect2(-36, -36, 72, 72)))
	_record("extra-large footprint uses its own road clearance", validator.is_allowed(Vector2(1000, top_y + extra_large_minimum), extra_large_radius, Rect2(-58, -58, 116, 116)))
	var mixed_overlap_position: Vector2 = medium_at_70 + Vector2(medium_radius + small_radius - 1.0, 0.0)
	_record("mixed footprint overlap rejects", validator.get_rejection_reason(mixed_overlap_position, small_radius, Rect2(-36, -36, 72, 72), Rect2(), existing_towers) == Validator.REASON_TOWER_OVERLAP)


func _record(label: String, passed: bool) -> void:
	_total_count += 1
	if passed:
		_passed_count += 1
	print("%s %s" % ["PASS" if passed else "FAIL", label])

