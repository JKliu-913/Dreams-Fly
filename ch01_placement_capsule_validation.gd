extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-placement-capsule-output="
const DEFAULT_OUTPUT_DIR: String = "/Users/liu0913/Documents/new game/docs/screenshots/ch01_placement_capsule_implement_01"

const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const ADAPTER: Script = preload("res://ch01_r4_placement_region_adapter.gd")
const PLACEMENT_PROFILE: TowerPlacementProfile = preload("res://antibody_emission_node_placement_profile.tres")
const TOWER_LV1_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv1_profile.tres")
const TOWER_LV2_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv2_profile.tres")

const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const CANVAS_BOUNDS: Rect2 = Rect2(0, 0, 1920, 1080)
const ROAD_CENTER_POINT: Vector2 = Vector2(850, 400)
const ENTRY_POINT: Vector2 = Vector2(747, 251)
const BASE_POINT: Vector2 = Vector2(1306, 926)
const EDGE_POINT: Vector2 = Vector2(103, 600)
const BOUNDARY_POINT: Vector2 = Vector2(10, 650)
const SEARCH_REGION: Rect2 = Rect2(420, 330, 820, 500)

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _notes: Array[String] = []
var _screenshots: Array[String] = []
var _diff_points: Array[Dictionary] = []


class EvidenceBanner:
	extends CanvasLayer

	var label: Label

	func _ready() -> void:
		layer = 100
		label = Label.new()
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_shadow_color", Color.BLACK)
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
		add_child(label)

	func configure(viewport_size: Vector2i, title: String) -> void:
		label.text = "%s\nREAL GODOT VIEWPORT / 真实运行视口\nCapsule footprint debug evidence / 胶囊占位调试证据" % title
		label.position = Vector2(maxi(viewport_size.x - 620, 16), 16)


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_validation()
	_write_outputs()
	_print_summary()
	get_tree().quit(0 if passed and _all_passed() else 1)


func _run_validation() -> bool:
	_configure_output_dir()
	_assert_result("Stable evidence directory is writable", DirAccess.make_dir_recursive_absolute(_output_dir) == OK and DirAccess.dir_exists_absolute(_output_dir), _output_dir)
	_validate_shape_contract()
	_validate_math_geometry()
	await _validate_demo_minimal_integration()
	return _all_passed()


func _configure_output_dir() -> void:
	_output_dir = DEFAULT_OUTPUT_DIR
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()


func _validate_shape_contract() -> void:
	var shape: Dictionary = PLACEMENT_PROFILE.get_footprint_shape(TOWER_LV1_PROFILE.footprint_radius_px)
	var lv1_shape: Dictionary = TOWER_LV1_PROFILE.get_footprint_shape()
	var lv2_shape: Dictionary = TOWER_LV2_PROFILE.get_footprint_shape()
	var bounds: Rect2 = TowerPlacementValidator.get_shape_bounds(Vector2.ZERO, shape)
	_assert_result(
		"Antibody footprint shape is serialized in asset local coordinate space",
		String(shape.get("coordinate_space", "")) == TowerPlacementValidator.COORDINATE_SPACE_ASSET_LOCAL_PX,
		str(shape),
		"Shape data is normalized and explicitly tagged as asset_local_px.",
		"Does not prove whole-map placement semantics."
	)
	_assert_result(
		"Antibody footprint is the locked horizontal capsule",
		StringName(shape.get("type", &"")) == TowerPlacementValidator.FOOTPRINT_SHAPE_HORIZONTAL_CAPSULE
			and (shape.get("segment_start", Vector2.ZERO) as Vector2).is_equal_approx(Vector2(-19, -29))
			and (shape.get("segment_end", Vector2.ZERO) as Vector2).is_equal_approx(Vector2(19, -29))
			and is_equal_approx(float(shape.get("radius", 0.0)), 29.0),
		str(shape),
		"Lv1 placement profile carries the approved capsule segment and radius.",
		"Does not lock future tower footprints."
	)
	_assert_result(
		"Capsule bbox is exactly [-48,-58,96,58]",
		_rect_close(bounds, Rect2(-48, -58, 96, 58)),
		str(bounds),
		"Capsule math matches the measured base horizontal extent.",
		"Does not use visual_bounds as a blocker."
	)
	_assert_result("Lv1 and Lv2 share identical footprint shape", _shape_equal(lv1_shape, lv2_shape), "%s / %s" % [lv1_shape, lv2_shape])
	var validator: TowerPlacementValidator = _make_unit_validator()
	var unknown_shape: Dictionary = {"type": &"diamond", "coordinate_space": "asset_local_px", "radius": 10.0}
	var wrong_space_shape: Dictionary = {"type": &"circle", "coordinate_space": "world_px", "radius": 10.0}
	var invalid_existing_towers: Array[Dictionary] = [{
		"position": Vector2(200, 200),
		"radius": 48.0,
		"footprint_shape": {"type": &"diamond", "coordinate_space": "asset_local_px", "radius": 10.0},
	}]
	_assert_result(
		"Unknown footprint shape is fail-closed, not silently downgraded",
		validator.get_shape_rejection_reason(Vector2(200, 200), unknown_shape, Rect2()) == TowerPlacementValidator.REASON_INVALID_FOOTPRINT_SHAPE,
		str(unknown_shape),
		"Invalid serialized shape type returns invalid_footprint_shape.",
		"Does not prove every future schema migration."
	)
	_assert_result(
		"Unknown coordinate_space is fail-closed, not silently downgraded",
		validator.get_shape_rejection_reason(Vector2(200, 200), wrong_space_shape, Rect2()) == TowerPlacementValidator.REASON_INVALID_FOOTPRINT_SHAPE,
		str(wrong_space_shape),
		"Invalid coordinate space returns invalid_footprint_shape.",
		"Does not introduce world-space footprints."
	)
	_assert_result(
		"Unknown existing-tower shape is fail-closed, not ignored",
		_make_unit_validator(PackedVector2Array()).get_shape_rejection_reason(Vector2(200, 200), TowerPlacementValidator.make_circle_shape(10.0), Rect2(), Rect2(), invalid_existing_towers) == TowerPlacementValidator.REASON_INVALID_FOOTPRINT_SHAPE,
		str(invalid_existing_towers),
		"Corrupted occupied footprint records cannot silently stop blocking overlaps.",
		"Does not prove external save-data migration."
	)


func _validate_math_geometry() -> void:
	var shape: Dictionary = PLACEMENT_PROFILE.get_footprint_shape(TOWER_LV1_PROFILE.footprint_radius_px)
	var validator: TowerPlacementValidator = _make_unit_validator()
	_assert_result("Capsule boundary accepts exact bbox-inside anchor", validator.get_shape_rejection_reason(Vector2(48, 58), shape, Rect2()) == TowerPlacementValidator.REASON_ALLOWED)
	_assert_result("Capsule boundary rejects 1px outside bbox", validator.get_shape_rejection_reason(Vector2(47, 58), shape, Rect2()) == TowerPlacementValidator.REASON_BOUNDARY)
	_assert_result("Capsule road corridor rejects 1px inside path gap", validator.get_shape_rejection_reason(Vector2(133, 200), shape, Rect2()) == TowerPlacementValidator.REASON_ROAD)
	_assert_result("Capsule road corridor accepts exact 1px-outside path gap", validator.get_shape_rejection_reason(Vector2(132, 200), shape, Rect2()) == TowerPlacementValidator.REASON_ALLOWED)

	var circle_validator: TowerPlacementValidator = _make_unit_validator(PackedVector2Array(), [Vector3(80, 171, 15)], [], [], [])
	_assert_result("Capsule circle blocker rejects 1px-overlap case", circle_validator.get_shape_rejection_reason(Vector2(110, 200), shape, Rect2()) == TowerPlacementValidator.REASON_ENTRY)
	_assert_result("Capsule circle blocker accepts separated case", circle_validator.get_shape_rejection_reason(Vector2(154, 200), shape, Rect2()) == TowerPlacementValidator.REASON_ALLOWED)

	var rect_validator: TowerPlacementValidator = _make_unit_validator(PackedVector2Array(), [], [], [], [Rect2(200, 171, 10, 10)])
	_assert_result("Capsule rect blocker rejects 1px-overlap case", rect_validator.get_shape_rejection_reason(Vector2(180, 200), shape, Rect2()) == TowerPlacementValidator.REASON_DECOR)
	_assert_result("Capsule rect blocker accepts separated case", rect_validator.get_shape_rejection_reason(Vector2(140, 200), shape, Rect2()) == TowerPlacementValidator.REASON_ALLOWED)

	var base_validator: TowerPlacementValidator = _make_unit_validator(PackedVector2Array(), [], [], [], [])
	base_validator.set_base_placeable_probe(func(point: Vector2, _radius: float) -> bool:
		return point.x >= 100.0 and point.x <= 300.0 and point.y >= 100.0 and point.y <= 300.0
	)
	_assert_result("Capsule base-placeable sampling accepts all sampled capsule support points", base_validator.get_shape_rejection_reason(Vector2(200, 200), shape, Rect2()) == TowerPlacementValidator.REASON_ALLOWED)
	_assert_result("Capsule base-placeable sampling rejects when a cap support point leaves ground", base_validator.get_shape_rejection_reason(Vector2(290, 200), shape, Rect2()) == TowerPlacementValidator.REASON_BASE_PLACEABLE)

	_assert_result("Horizontal adjacent capsules reject 1px overlap", TowerPlacementValidator.shapes_overlap(Vector2.ZERO, shape, Vector2(95, 0), shape))
	_assert_result("Horizontal adjacent capsules accept exact tangent boundary", not TowerPlacementValidator.shapes_overlap(Vector2.ZERO, shape, Vector2(96, 0), shape))
	_assert_result("Vertical adjacent capsules reject 1px overlap", TowerPlacementValidator.shapes_overlap(Vector2.ZERO, shape, Vector2(0, 57), shape))
	_assert_result("Vertical adjacent capsules accept exact tangent boundary", not TowerPlacementValidator.shapes_overlap(Vector2.ZERO, shape, Vector2(0, 58), shape))
	_assert_result("Diagonal adjacent capsules reject near diagonal overlap", TowerPlacementValidator.shapes_overlap(Vector2.ZERO, shape, Vector2(72, 45), shape))
	_assert_result("Diagonal adjacent capsules accept separated diagonal boundary", not TowerPlacementValidator.shapes_overlap(Vector2.ZERO, shape, Vector2(78, 58), shape))

	var existing_overlap: Array[Dictionary] = [{"position": Vector2(200, 200), "footprint_shape": shape, "radius": 48.0}]
	_assert_result("Validator rejects existing tower overlap using stored shape", validator.get_shape_rejection_reason(Vector2(295, 200), shape, Rect2(), Rect2(), existing_overlap) == TowerPlacementValidator.REASON_TOWER_OVERLAP)
	var existing_tangent: Array[Dictionary] = [{"position": Vector2(200, 200), "footprint_shape": shape, "radius": 48.0}]
	_assert_result("Validator accepts tangent existing tower capsule boundary", validator.get_shape_rejection_reason(Vector2(296, 200), shape, Rect2(), Rect2(), existing_tangent) == TowerPlacementValidator.REASON_ALLOWED)


func _validate_demo_minimal_integration() -> void:
	var adapter: Ch01R4PlacementRegionAdapter = ADAPTER.new() as Ch01R4PlacementRegionAdapter
	_assert_result("R4 placement adapter loads for capsule integration", adapter != null and adapter.is_valid())
	if adapter == null or not adapter.is_valid():
		return
	var validator: TowerPlacementValidator = adapter.create_validator()
	var shape: Dictionary = PLACEMENT_PROFILE.get_footprint_shape(TOWER_LV1_PROFILE.footprint_radius_px)
	var circle_shape: Dictionary = TowerPlacementValidator.make_circle_shape(TOWER_LV1_PROFILE.footprint_radius_px)
	var visual_bounds: Rect2 = PLACEMENT_PROFILE.get_visual_bounds_from_anchor()
	var occlusion_bounds: Rect2 = PLACEMENT_PROFILE.get_occlusion_bounds_from_anchor()
	_diff_points = _scan_capsule_diff_points(validator, circle_shape, shape, visual_bounds, occlusion_bounds)
	_assert_result(
		"First-loop upper scan finds at least three old-circle road / new-capsule allowed points",
		_diff_points.size() >= 3,
		str(_diff_points),
		"Current R4 validator has concrete positions where the new capsule avoids the old downward circle overreach.",
		"Does not prove whole-map visual semantics."
	)

	var context: Dictionary = await _create_demo_context(SIZE_1536, "Capsule placement representative / 胶囊占位代表点")
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	demo.set_process(false)
	if _diff_points.size() >= 1:
		var point: Vector2 = _diff_points[0].get("point", Vector2.ZERO) as Vector2
		var energy_before: int = int(demo.get("_energy"))
		var placed: bool = bool(demo.call("_try_place_antibody_node", point, true))
		var towers: Array = demo.call("_get_managed_towers") as Array
		_assert_result("Representative capsule-only point places a real Antibody node and deducts 40 energy", placed and int(demo.get("_energy")) == energy_before - 40 and towers.size() == 1, "point=%s energy=%d->%d" % [point, energy_before, int(demo.get("_energy"))])
		if towers.size() == 1:
			var tower: Node2D = towers[0] as Node2D
			var stored_shapes: Array = (demo.get("_tower_manager") as Node).call("get_occupied_footprints") as Array
			var stored_shape: Dictionary = (stored_shapes[0] as Dictionary).get("footprint_shape", {}) as Dictionary if not stored_shapes.is_empty() else {}
			_assert_result("TowerManager occupied footprint records the capsule shape", _shape_equal(stored_shape, shape), str(stored_shape))
			var overlap_reason: StringName = demo.call("_get_antibody_node_placement_rejection_reason", point) as StringName
			_assert_result("Same-position capsule tower overlap still rejects", overlap_reason == TowerPlacementValidator.REASON_TOWER_OVERLAP, str(overlap_reason))
			demo.set("_selected_tower", tower)
			demo.call("_on_tower_upgrade_pressed")
			_assert_result("Upgrade keeps the capsule footprint shape unchanged", int(demo.get("_energy")) == 10 and _shape_equal(tower.call("get_footprint_shape") as Dictionary, shape), "energy=%d" % int(demo.get("_energy")))
			demo.set("_selected_tower", tower)
			demo.call("_on_tower_sell_pressed")
			_assert_result("Sell clears occupied capsule footprint and restores preparation refund", int(demo.get("_energy")) == 100 and (demo.call("_get_managed_towers") as Array).is_empty(), "energy=%d" % int(demo.get("_energy")))
	await _capture_context(context, "capsule_demo_1536x864")
	await _destroy_context(context)

	var context_960: Dictionary = await _create_demo_context(SIZE_960, "Capsule placement 960 / 胶囊占位 960")
	var demo_960: Ch01DemoScene = context_960["demo"] as Ch01DemoScene
	demo_960.set_process(false)
	if _diff_points.size() >= 2:
		demo_960.call("_try_place_antibody_node", _diff_points[1].get("point", Vector2.ZERO), true)
	await _capture_context(context_960, "capsule_demo_960x540")
	await _destroy_context(context_960)

	_validate_demo_reason("Road center still rejects as road", validator, ROAD_CENTER_POINT, shape, visual_bounds, occlusion_bounds, TowerPlacementValidator.REASON_ROAD)
	_validate_demo_reason("Entry hard body still rejects as entry", validator, ENTRY_POINT, shape, visual_bounds, occlusion_bounds, TowerPlacementValidator.REASON_ENTRY)
	_validate_demo_reason("Base blocker still rejects as base", validator, BASE_POINT, shape, visual_bounds, occlusion_bounds, TowerPlacementValidator.REASON_BASE)
	_validate_demo_reason("Edge hard decor still rejects as decor", validator, EDGE_POINT, shape, visual_bounds, occlusion_bounds, TowerPlacementValidator.REASON_DECOR)
	_validate_demo_reason("Boundary still rejects as boundary", validator, BOUNDARY_POINT, shape, visual_bounds, occlusion_bounds, TowerPlacementValidator.REASON_BOUNDARY)
	_assert_result("Fixed camera contract remains encoded in Demo", FileAccess.get_file_as_string("res://ch01_demo_scene.gd").contains("_main_camera.position = CANVAS_CENTER") and FileAccess.get_file_as_string("res://ch01_demo_scene.gd").contains("_main_camera.zoom = Vector2(zoom_factor, zoom_factor)"))


func _scan_capsule_diff_points(
	validator: TowerPlacementValidator,
	circle_shape: Dictionary,
	capsule_shape: Dictionary,
	visual_bounds: Rect2,
	occlusion_bounds: Rect2
) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for y: int in range(int(SEARCH_REGION.position.y), int(SEARCH_REGION.end.y), 4):
		for x: int in range(int(SEARCH_REGION.position.x), int(SEARCH_REGION.end.x), 4):
			var point: Vector2 = Vector2(x, y)
			var old_reason: StringName = validator.get_shape_rejection_reason(point, circle_shape, visual_bounds, occlusion_bounds)
			var new_reason: StringName = validator.get_shape_rejection_reason(point, capsule_shape, visual_bounds, occlusion_bounds)
			if old_reason == TowerPlacementValidator.REASON_ROAD and new_reason == TowerPlacementValidator.REASON_ALLOWED:
				found.append({
					"point": point,
					"old_circle_reason": String(old_reason),
					"new_capsule_reason": String(new_reason),
				})
				if found.size() >= 3:
					return found
	return found


func _validate_demo_reason(
	title: String,
	validator: TowerPlacementValidator,
	point: Vector2,
	shape: Dictionary,
	visual_bounds: Rect2,
	occlusion_bounds: Rect2,
	expected: StringName
) -> void:
	var reason: StringName = validator.get_shape_rejection_reason(point, shape, visual_bounds, occlusion_bounds)
	_assert_result(title, reason == expected, "point=%s reason=%s expected=%s" % [point, reason, expected])


func _make_unit_validator(
	centerline: PackedVector2Array = PackedVector2Array([Vector2(200, 0), Vector2(200, 400)]),
	entry: Array[Vector3] = [],
	base: Array[Vector3] = [],
	decor_circles: Array[Vector3] = [],
	decor_rects: Array[Rect2] = []
) -> TowerPlacementValidator:
	var validator: TowerPlacementValidator = TowerPlacementValidator.new()
	validator.configure(Rect2(0, 0, 400, 400), centerline, 20.0, 0.0, entry, base, decor_circles, decor_rects)
	return validator


func _create_demo_context(viewport_size: Vector2i, title: String) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	var banner := EvidenceBanner.new()
	viewport.add_child(banner)
	banner.configure(viewport_size, title)
	await _wait_frames(6)
	return {"viewport": viewport, "demo": demo, "banner": banner}


func _capture_context(context: Dictionary, stem: String) -> void:
	await _wait_frames(6)
	var viewport: SubViewport = context["viewport"] as SubViewport
	var image: Image = viewport.get_texture().get_image()
	var path: String = _output_dir.path_join("%s.png" % stem)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size and image.save_png(path) == OK
	_assert_result("Real Godot viewport screenshot saves %s" % stem, saved, path)
	if saved:
		_screenshots.append(path)


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(2)


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _assert_result(title: String, passed: bool, detail: String = "", proves: String = "", does_not_prove: String = "") -> void:
	_results.append({
		"title": title,
		"pass": passed,
		"detail": detail,
		"proves": proves,
		"does_not_prove": does_not_prove,
	})
	print("%s: %s%s" % ["PASS" if passed else "FAIL", title, " -- %s" % detail if not detail.is_empty() else ""])


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("pass", false)):
			return false
	return true


func _write_outputs() -> void:
	var pass_count: int = 0
	var failures: Array[Dictionary] = []
	for result: Dictionary in _results:
		if bool(result.get("pass", false)):
			pass_count += 1
		else:
			failures.append(result)
	var payload: Dictionary = {
		"task": "CH01-PLACEMENT-CAPSULE-IMPLEMENT-01",
		"tests": _results.size(),
		"pass": pass_count,
		"fail": failures.size(),
		"results": _results,
		"diff_points": _diff_points,
		"screenshots": _screenshots,
		"notes": _notes,
	}
	var json_file: FileAccess = FileAccess.open(_output_dir.path_join("ch01_placement_capsule_results.json"), FileAccess.WRITE)
	if json_file != null:
		json_file.store_string(JSON.stringify(payload, "\t"))
	var review: String = "# CH01-PLACEMENT-CAPSULE-IMPLEMENT-01\n\n"
	review += "Status: %s\n\n" % ("PASS" if failures.is_empty() else "FAIL")
	review += "Tests: %d / Pass: %d / Fail: %d\n\n" % [_results.size(), pass_count, failures.size()]
	review += "Footprint: horizontal capsule, coordinate_space=asset_local_px, segment=(-19,-29)..(19,-29), radius=29, bbox=[-48,-58,96,58].\n\n"
	review += "Representative old-circle/new-capsule points:\n"
	for point_record: Dictionary in _diff_points:
		review += "- %s old=%s new=%s\n" % [point_record.get("point"), point_record.get("old_circle_reason"), point_record.get("new_capsule_reason")]
	review += "\nScreenshots:\n"
	for screenshot: String in _screenshots:
		review += "- %s\n" % screenshot
	review += "\nKey scope: proves shape-aware placement mechanics and a minimal Demo placement path; does not prove full-map visual semantic acceptance.\n"
	var review_file: FileAccess = FileAccess.open(_output_dir.path_join("ch01_placement_capsule_review.md"), FileAccess.WRITE)
	if review_file != null:
		review_file.store_string(review)


func _print_summary() -> void:
	var pass_count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("pass", false)):
			pass_count += 1
	print("CH01 placement capsule validation: tests=%d pass=%d fail=%d" % [_results.size(), pass_count, _results.size() - pass_count])


func _shape_equal(left: Dictionary, right: Dictionary) -> bool:
	var left_normal: Dictionary = TowerPlacementValidator.normalize_footprint_shape(left)
	var right_normal: Dictionary = TowerPlacementValidator.normalize_footprint_shape(right)
	return StringName(left_normal.get("type", &"")) == StringName(right_normal.get("type", &"")) \
		and String(left_normal.get("coordinate_space", "")) == String(right_normal.get("coordinate_space", "")) \
		and (left_normal.get("segment_start", Vector2.ZERO) as Vector2).is_equal_approx(right_normal.get("segment_start", Vector2.ZERO) as Vector2) \
		and (left_normal.get("segment_end", Vector2.ZERO) as Vector2).is_equal_approx(right_normal.get("segment_end", Vector2.ZERO) as Vector2) \
		and is_equal_approx(float(left_normal.get("radius", -1.0)), float(right_normal.get("radius", -2.0)))


func _rect_close(left: Rect2, right: Rect2) -> bool:
	return left.position.distance_to(right.position) <= 0.001 and left.size.distance_to(right.size) <= 0.001

