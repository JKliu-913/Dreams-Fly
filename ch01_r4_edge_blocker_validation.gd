extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-r4-edge-blocker-output="
const DRAFT_ARG_PREFIX: String = "--ch01-r4-edge-blocker-draft="
const OUTPUT_1536: String = "ch01_r4_edge_blocker_verify_1536x864.png"
const OUTPUT_960: String = "ch01_r4_edge_blocker_verify_960x540.png"
const OUTPUT_JSON: String = "ch01_r4_edge_blocker_verify_results.json"
const OUTPUT_REVIEW: String = "ch01_r4_edge_blocker_verify_review.md"
const OUTPUT_LOG: String = "ch01_r4_edge_blocker_verify.log"
const OUTPUT_DEMO_1536: String = "ch01_r4_edge_blocker_demo_placement_1536x864.png"
const OUTPUT_DEMO_960: String = "ch01_r4_edge_blocker_demo_placement_960x540.png"

const RUNTIME_SCENE: PackedScene = preload("res://ch01_scene_runtime_r4.tscn")
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const Adapter: Script = preload("res://ch01_r4_placement_region_adapter.gd")
const Geometry: Script = preload("res://ch01_r4_path_geometry.gd")
const TOWER_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv1_profile.tres")
const PLACEMENT_PROFILE: TowerPlacementProfile = preload("res://antibody_emission_node_placement_profile.tres")

const COLOR_ALLOWED: Color = Color("#38e27a")
const COLOR_REJECTED: Color = Color("#ff465d")
const COLOR_HARD_BODY: Color = Color(1.0, 0.55, 0.10, 0.31)
const COLOR_HARD_BODY_LINE: Color = Color("#ff9d2e")
const COLOR_VISUAL_CROP: Color = Color("#27e5ed")
const COLOR_OLD_CANVAS: Color = Color(0.75, 0.35, 0.92, 0.32)

var _output_dir: String = ""
var _draft_path: String = ""
var _draft: Dictionary = {}
var _adapter: Ch01R4PlacementRegionAdapter
var _draft_validator: TowerPlacementValidator
var _formal_validator: TowerPlacementValidator
var _old_validator: TowerPlacementValidator
var _draft_rects: Array[Rect2] = []
var _old_rects: Array[Rect2] = []
var _draft_circles: Array[Vector3] = []
var _shape_records: Array[Dictionary] = []
var _probe_records: Array[Dictionary] = []
var _results: Array[Dictionary] = []
var _radius: float = 0.0
var _visual_bounds: Rect2 = Rect2()
var _occlusion_bounds: Rect2 = Rect2()


class EdgeBlockerDebugOverlay:
	extends Node2D

	var draft_rects: Array[Rect2] = []
	var old_rects: Array[Rect2] = []
	var crop_anchor_bounds: Rect2 = Rect2()
	var footprint_radius: float = 0.0
	var probes: Array[Dictionary] = []

	func _draw() -> void:
		for old_rect: Rect2 in old_rects:
			draw_rect(old_rect, COLOR_OLD_CANVAS, false, 2.0)
		for blocker: Rect2 in draft_rects:
			draw_rect(blocker, COLOR_HARD_BODY, true)
			draw_rect(blocker, COLOR_HARD_BODY_LINE, false, 2.0)
		draw_rect(crop_anchor_bounds, COLOR_VISUAL_CROP, false, 3.0)
		for record: Dictionary in probes:
			var point: Vector2 = record.get("point", Vector2.ZERO) as Vector2
			var allowed: bool = StringName(record.get("formal_reason", &"")) == TowerPlacementValidator.REASON_ALLOWED
			var color: Color = COLOR_ALLOWED if allowed else COLOR_REJECTED
			draw_circle(point, footprint_radius, color, false, 3.0, true)
			draw_circle(point, 5.0, color, true)
			var short_label: String = String(record.get("short_label", record.get("id", "")))
			draw_string(ThemeDB.fallback_font, point + Vector2(9.0, -8.0), short_label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, color)


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_validation()
	_print_summary()
	get_tree().quit(0 if passed else 1)


func _run_validation() -> bool:
	if not _configure_paths():
		return false
	_adapter = Adapter.new() as Ch01R4PlacementRegionAdapter
	_assert_result("formal R4 placement adapter remains valid", _adapter != null and _adapter.is_valid())
	if _adapter == null or not _adapter.is_valid():
		return false
	_radius = TOWER_PROFILE.footprint_radius_px
	_visual_bounds = PLACEMENT_PROFILE.get_visual_bounds_from_anchor()
	_occlusion_bounds = PLACEMENT_PROFILE.get_occlusion_bounds_from_anchor()
	if not _load_and_validate_draft():
		_write_evidence()
		return false
	_configure_validators()
	_validate_locked_inputs()
	_validate_blank_ground_categories()
	_validate_hard_subject_adjacency()
	_validate_regressions()
	await _validate_formal_demo_placements()
	await _capture_evidence()
	var evidence_written: bool = _write_evidence()
	_assert_result("JSON, review and log evidence write succeeds", evidence_written)
	_write_evidence()
	return _all_passed()


func _configure_paths() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			_output_dir = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges().simplify_path()
		elif argument.begins_with(DRAFT_ARG_PREFIX):
			_draft_path = argument.trim_prefix(DRAFT_ARG_PREFIX).strip_edges().simplify_path()
	if _output_dir.is_empty() or _draft_path.is_empty():
		_assert_result("output and art-draft arguments are supplied", false)
		return false
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	var ready: bool = directory_error == OK and DirAccess.dir_exists_absolute(_output_dir) and FileAccess.file_exists(_draft_path)
	_assert_result("stable output directory and read-only art draft are available", ready, "output=%s draft=%s" % [_output_dir, _draft_path])
	return ready


func _load_and_validate_draft() -> bool:
	var file: FileAccess = FileAccess.open(_draft_path, FileAccess.READ)
	if file == null:
		_assert_result("art blocker draft JSON opens", false, _draft_path)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	var parsed_ok: bool = parsed is Dictionary
	_assert_result("art blocker draft JSON parses", parsed_ok)
	if not parsed_ok:
		return false
	_draft = parsed as Dictionary
	_assert_result("draft stays production_wip and non-final", String(_draft.get("asset_status", "")) == "production_wip" and bool(_draft.get("not_final", false)))
	_assert_result("draft is explicitly not an authoritative placement mask", not bool(_draft.get("authoritative_placement_mask", true)))
	var formal_edge_contract: Dictionary = _adapter.get_edge_corner_blocker_contract()
	var source_review: Dictionary = formal_edge_contract.get("source_review", {}) as Dictionary
	_assert_result("formal manifest traces the reviewed blocker draft SHA", String(source_review.get("draft_sha256", "")) == FileAccess.get_sha256(_draft_path))
	_assert_result("formal runtime has no dependency on the external review JSON", not bool(formal_edge_contract.get("runtime_dependency_on_review_json", true)))
	var formal_semantics_valid: bool = true
	for raw_resource: Variant in formal_edge_contract.get("resources", []) as Array:
		formal_semantics_valid = formal_semantics_valid and String((raw_resource as Dictionary).get("blocker_type", "")) == "decor_blocker"
	var rules: Dictionary = _draft.get("rules", {}) as Dictionary
	_assert_result("draft rule is blank-ground intent plus hard decor only", String(rules.get("base_ground_default", "")) == "placeable_intent" and bool(rules.get("hard_decor_only", false)))
	_draft_rects.clear()
	_old_rects.clear()
	_draft_circles.clear()
	_shape_records.clear()
	var resources: Array = _draft.get("resources", []) as Array
	_assert_result("draft contains the eight R4 edge/corner resources", resources.size() == 8)
	for raw_resource: Variant in resources:
		var resource: Dictionary = raw_resource as Dictionary
		var resource_id: String = String(resource.get("id", ""))
		var instance_position: Vector2 = _vector_from_array(resource.get("instance_position_px", []) as Array)
		var coordinate_ok: bool = String(resource.get("coordinate_space", "")) == "asset_local_px" and _vector_from_array(resource.get("pivot_px", []) as Array) == Vector2.ZERO and String(resource.get("anchor", "")) == "top_left"
		_assert_result("%s uses asset_local_px with top-left pivot" % resource_id, coordinate_ok)
		for raw_shape: Variant in resource.get("blocker_shapes", []) as Array:
			var shape: Dictionary = raw_shape as Dictionary
			var shape_type: String = String(shape.get("type", ""))
			var params: Dictionary = shape.get("params", {}) as Dictionary
			var shape_id: String = "%s.%s" % [resource_id, String(shape.get("id", ""))]
			if shape_type == "rect":
				var local_rect: Rect2 = Rect2(float(params.get("x", 0.0)), float(params.get("y", 0.0)), float(params.get("w", 0.0)), float(params.get("h", 0.0)))
				var world_rect: Rect2 = Rect2(instance_position + local_rect.position, local_rect.size)
				_draft_rects.append(world_rect)
				_shape_records.append({"id": shape_id, "resource_id": resource_id, "type": shape_type, "world_rect": world_rect, "reason_zh": String(shape.get("reason_zh", ""))})
				_assert_result("%s converts to a positive in-canvas world rect" % shape_id, local_rect.has_area() and _adapter.get_canvas_bounds().encloses(world_rect), str(world_rect))
			elif shape_type == "circle":
				var center: Vector2 = instance_position + Vector2(float(params.get("x", 0.0)), float(params.get("y", 0.0)))
				var radius: float = float(params.get("radius", 0.0))
				_draft_circles.append(Vector3(center.x, center.y, radius))
				_shape_records.append({"id": shape_id, "resource_id": resource_id, "type": shape_type, "center": center, "radius": radius, "reason_zh": String(shape.get("reason_zh", ""))})
				_assert_result("%s converts to a positive world circle" % shape_id, radius > 0.0)
			else:
				_assert_result("%s uses a Validator-supported blocker shape" % shape_id, false, shape_type)
	_assert_result("draft converts to the expected 19 hard-subject rectangles", _draft_rects.size() == 19 and _draft_circles.is_empty())
	for raw_old_rect: Variant in _draft.get("current_full_canvas_rects_rejected_as_art_semantics", []) as Array:
		_old_rects.append(_rect_from_array((raw_old_rect as Dictionary).get("rect_px", []) as Array))
	_assert_result("review source retains exactly eight old full-canvas rectangles for comparison only", _old_rects.size() == 8)
	var no_full_canvas_rects: bool = true
	for draft_rect: Rect2 in _draft_rects:
		for old_rect: Rect2 in _old_rects:
			no_full_canvas_rects = no_full_canvas_rects and draft_rect != old_rect
	_assert_result("formal hard-subject inputs contain no residual full-canvas rectangles", no_full_canvas_rects)
	var formal_rects: Array[Rect2] = _adapter.get_edge_corner_blockers()
	var formal_matches_review: bool = formal_rects.size() == _draft_rects.size()
	for index: int in range(mini(formal_rects.size(), _draft_rects.size())):
		formal_matches_review = formal_matches_review and formal_rects[index] == _draft_rects[index]
	_assert_result("formal manifest uses decor_blocker and exactly matches all 19 reviewed shapes", formal_semantics_valid and formal_matches_review)
	return _all_passed()


func _configure_validators() -> void:
	var contract: Dictionary = _adapter.get_placement_contract()
	var road: Dictionary = contract.get("road", {}) as Dictionary
	_draft_validator = TowerPlacementValidator.new()
	_draft_validator.configure(
		_adapter.get_canvas_bounds(),
		_adapter.get_centerline(),
		_adapter.get_road_placement_half_width_px(),
		0.0 if _adapter.has_explicit_road_placement_half_width() else float(road.get("safety_gap_px", 0.0)),
		_adapter.get_entry_blockers(),
		_adapter.get_base_blockers(),
		_draft_circles,
		_draft_rects,
		float(road.get("path_readability_margin_px", 0.0))
	)
	_draft_validator.set_base_placeable_probe(_adapter.get_base_placeable_probe())
	_formal_validator = _adapter.create_validator()
	_old_validator = TowerPlacementValidator.new()
	_old_validator.configure(
		_adapter.get_canvas_bounds(),
		_adapter.get_centerline(),
		_adapter.get_road_placement_half_width_px(),
		0.0 if _adapter.has_explicit_road_placement_half_width() else float(road.get("safety_gap_px", 0.0)),
		_adapter.get_entry_blockers(),
		_adapter.get_base_blockers(),
		[],
		_old_rects,
		float(road.get("path_readability_margin_px", 0.0))
	)
	_old_validator.set_base_placeable_probe(_adapter.get_base_placeable_probe())


func _validate_locked_inputs() -> void:
	_assert_result("formal, independent-review and legacy comparison all use TowerPlacementValidator", _formal_validator.get_script() == TowerPlacementValidator and _draft_validator.get_script() == TowerPlacementValidator and _old_validator.get_script() == TowerPlacementValidator)
	_assert_result("current Antibody tower footprint remains 48px", is_equal_approx(_radius, 48.0))
	_assert_result("visual envelope remains report/crop-only 48L 47R 102U 0D", _visual_bounds == Rect2(-48.0, -102.0, 95.0, 102.0))
	_assert_result("visual occlusion does not silently expand decor blockers", not _occlusion_bounds.has_area())
	var contract: Dictionary = _adapter.get_placement_contract()
	var road: Dictionary = contract.get("road", {}) as Dictionary
	_assert_result("R4 road remains 52px half-core plus 6.28px gap", is_equal_approx(float(road.get("core_half_width_px", 0.0)), 52.0) and is_equal_approx(float(road.get("safety_gap_px", 0.0)), 6.28))
	_assert_result("R4 placement corridor uses full visible 68px half-width", is_equal_approx(_adapter.get_road_placement_half_width_px(), 68.0) and _adapter.has_explicit_road_placement_half_width())
	var expected_entry_blockers: Array[Vector3] = [
		Vector3(747.0, 251.0, 76.0),
		Vector3(831.0, 186.0, 82.0),
		Vector3(897.0, 241.0, 40.0),
	]
	_assert_result("entry hard-body blockers and base blocker match the approved threshold contract", _adapter.get_entry_blockers() == expected_entry_blockers and _adapter.get_base_blockers() == [Vector3(1306.0, 926.5, 160.0)])
	_assert_result("base-placeable alpha probe remains active and is not a mask", _draft_validator.base_placeable_probe.is_valid() and not bool(contract.get("authoritative_placement_mask", true)) and not bool((contract.get("base_placeable_intent", {}) as Dictionary).get("is_deploy_mask", true)))


func _validate_blank_ground_categories() -> void:
	_validate_old_rejected_new_allowed(
		"top_blank",
		Vector2(960.0, 120.0),
		"TOP BLANK / 顶部空白",
		"Old top canvas intersects the 48px footprint; draft hard bodies do not, visual crop and R4 path clearance pass."
	)
	_validate_old_rejected_new_allowed(
		"top_right_transparent",
		Vector2(1700.0, 144.0),
		"TR CLEAR / 右上透明区",
		"Point is inside the old corner canvas but outside the draft top/right/corner hard bodies and outside the road corridor."
	)
	_validate_old_rejected_new_allowed(
		"right_blank",
		Vector2(1750.0, 600.0),
		"RIGHT CLEAR / 右侧空白",
		"Old right-edge canvas intersects the footprint; actual right wall is farther than 48px and other locked rules pass."
	)
	var top_crop_point: Vector2 = Vector2(960.0, 90.0)
	var top_crop_independent: bool = _adapter.get_canvas_bounds().encloses(_footprint_rect(top_crop_point)) and not _adapter.get_canvas_bounds().encloses(_visual_rect(top_crop_point))
	_assert_result("top visual-crop rejection has independent envelope basis", top_crop_independent)
	_validate_probe("top_visual_crop", top_crop_point, TowerPlacementValidator.REASON_VISUAL_CROP, "CROP / 视觉裁切", "48px footprint fits but the 102px-up visual envelope leaves the canvas")
	var top_wall_shadow_point: Vector2 = Vector2(960.0, 87.0)
	_assert_result("top wall core adjacency is independently shadowed by visual crop", _circle_hits_resource(top_wall_shadow_point, _radius, "edge_top") and _adapter.get_canvas_bounds().encloses(_footprint_rect(top_wall_shadow_point)) and not _adapter.get_canvas_bounds().encloses(_visual_rect(top_wall_shadow_point)))
	_assert_result("top wall core reports visual_crop before decor", _formal_validator.get_rejection_reason(top_wall_shadow_point, _radius, _visual_bounds, _occlusion_bounds) == TowerPlacementValidator.REASON_VISUAL_CROP and _draft_validator.get_rejection_reason(top_wall_shadow_point, _radius, _visual_bounds, _occlusion_bounds) == TowerPlacementValidator.REASON_VISUAL_CROP)
	_validate_probe("top_hard_reject", Vector2(300.0, 110.0), TowerPlacementValidator.REASON_DECOR, "TOP HARD / 顶部硬主体", "independent circle-vs-top hard-subject rectangle intersection")
	_validate_probe("top_right_hard_reject", Vector2(1770.0, 120.0), TowerPlacementValidator.REASON_DECOR, "TR HARD / 右上硬主体", "independent circle-vs-corner hard-subject rectangle intersection")
	_validate_probe("right_hard_reject", Vector2(1810.0, 410.0), TowerPlacementValidator.REASON_DECOR, "RIGHT HARD / 右侧硬主体", "independent circle-vs-right crystal mass intersection")


func _validate_old_rejected_new_allowed(id: String, point: Vector2, short_label: String, evidence: String) -> void:
	var old_geometry_hit: bool = _circle_hits_any_rect(point, _radius, _old_rects)
	var draft_geometry_hit: bool = _circle_hits_any_rect(point, _radius, _draft_rects)
	var crop_ok: bool = _adapter.get_canvas_bounds().encloses(_footprint_rect(point)) and _adapter.get_canvas_bounds().encloses(_visual_rect(point))
	var circles_clear: bool = not _circle_hits_any_circle(point, _radius, _adapter.get_entry_blockers() + _adapter.get_base_blockers())
	var road_clear: bool = _distance_to_path(point) + 0.01 >= _adapter.get_road_placement_half_width_px() + _radius
	var base_clear: bool = bool(_adapter.get_base_placeable_probe().call(point, _radius))
	_assert_result("%s independent old-vs-draft geometry basis" % id, old_geometry_hit and not draft_geometry_hit and crop_ok and circles_clear and road_clear and base_clear, "old_hit=%s draft_hit=%s crop=%s circles=%s road_distance=%.2f base=%s" % [old_geometry_hit, draft_geometry_hit, crop_ok, circles_clear, _distance_to_path(point), base_clear])
	var old_reason: StringName = _old_validator.get_rejection_reason(point, _radius, _visual_bounds, _occlusion_bounds)
	var draft_reason: StringName = _draft_validator.get_rejection_reason(point, _radius, _visual_bounds, _occlusion_bounds)
	var formal_reason: StringName = _formal_validator.get_rejection_reason(point, _radius, _visual_bounds, _occlusion_bounds)
	_assert_result("%s old full-canvas rejects as decor" % id, old_reason == TowerPlacementValidator.REASON_DECOR, str(old_reason))
	_assert_result("%s independent reviewed geometry allows blank ground" % id, draft_reason == TowerPlacementValidator.REASON_ALLOWED, str(draft_reason))
	_assert_result("%s formal manifest allows blank ground" % id, formal_reason == TowerPlacementValidator.REASON_ALLOWED and formal_reason == draft_reason, str(formal_reason))
	_probe_records.append({"id": id, "point": point, "short_label": short_label, "expected_reason": TowerPlacementValidator.REASON_ALLOWED, "formal_reason": formal_reason, "draft_reason": draft_reason, "old_reason": old_reason, "independent_basis": evidence})


func _validate_hard_subject_adjacency() -> void:
	var probes: Array[Dictionary] = [
		{"resource_id": "edge_top", "point": Vector2(300.0, 110.0)},
		{"resource_id": "edge_bottom", "point": Vector2(1050.0, 1000.0)},
		{"resource_id": "edge_left", "point": Vector2(103.0, 600.0)},
		{"resource_id": "edge_right", "point": Vector2(1810.0, 410.0)},
		{"resource_id": "corner_top_left", "point": Vector2(150.0, 120.0)},
		{"resource_id": "corner_top_right", "point": Vector2(1770.0, 120.0)},
		{"resource_id": "corner_bottom_left", "point": Vector2(150.0, 960.0)},
		{"resource_id": "corner_bottom_right", "point": Vector2(1770.0, 960.0)},
	]
	for probe: Dictionary in probes:
		var resource_id: String = String(probe.get("resource_id", ""))
		var point: Vector2 = probe.get("point", Vector2.ZERO) as Vector2
		var target_hit: bool = _circle_hits_resource(point, _radius, resource_id)
		_assert_result("%s adjacent probe independently intersects its hard subject" % resource_id, target_hit, str(point))
		var independent_reason: StringName = _draft_validator.get_rejection_reason(point, _radius, _visual_bounds, _occlusion_bounds)
		var reason: StringName = _formal_validator.get_rejection_reason(point, _radius, _visual_bounds, _occlusion_bounds)
		_assert_result("%s formal adjacent probe rejects specifically as decor" % resource_id, reason == TowerPlacementValidator.REASON_DECOR and reason == independent_reason, str(reason))
		if not _probe_has_point(point):
			_probe_records.append({"id": "%s_hard" % resource_id, "point": point, "short_label": "HARD / 硬主体", "expected_reason": TowerPlacementValidator.REASON_DECOR, "formal_reason": reason, "draft_reason": independent_reason, "old_reason": _old_validator.get_rejection_reason(point, _radius, _visual_bounds, _occlusion_bounds), "independent_basis": "Target resource reviewed rectangle intersects 48px footprint."})


func _validate_regressions() -> void:
	var road_point: Vector2 = Vector2(850.0, 400.0)
	_assert_result("road rejection has independent ordered-path basis", _distance_to_path(road_point) <= 0.01)
	_validate_probe("road", road_point, TowerPlacementValidator.REASON_ROAD, "ROAD / 道路", "point lies on the independent R4 ordered centerline")
	var entry_point: Vector2 = Vector2(747.0, 251.0)
	_assert_result("entry rejection has independent circle basis", _circle_hits_any_circle(entry_point, _radius, _adapter.get_entry_blockers()))
	_validate_probe("entry", entry_point, TowerPlacementValidator.REASON_ENTRY, "ENTRY / 入口", "48px footprint intersects the approved entry hard body")
	var base_point: Vector2 = Vector2(1306.0, 926.5)
	_assert_result("base rejection has independent circle basis", _circle_hits_any_circle(base_point, _radius, _adapter.get_base_blockers()))
	_validate_probe("base", base_point, TowerPlacementValidator.REASON_BASE, "BASE / 主城", "48px footprint intersects locked base circle")
	var boundary_point: Vector2 = Vector2(20.0, 650.0)
	_assert_result("boundary rejection has independent footprint basis", not _adapter.get_canvas_bounds().encloses(_footprint_rect(boundary_point)))
	_validate_probe("boundary", boundary_point, TowerPlacementValidator.REASON_BOUNDARY, "BOUNDARY / 画布边界", "48px footprint leaves the 1920x1080 canvas")
	var overlap_point: Vector2 = Vector2(1200.0, 180.0)
	var occupied: Array[Dictionary] = [{"position": overlap_point, "radius": _radius}]
	var pre_overlap_reason: StringName = _formal_validator.get_rejection_reason(overlap_point, _radius, _visual_bounds, _occlusion_bounds)
	var overlap_reason: StringName = _formal_validator.get_rejection_reason(overlap_point, _radius, _visual_bounds, _occlusion_bounds, occupied)
	_assert_result("tower-overlap probe is otherwise legal", pre_overlap_reason == TowerPlacementValidator.REASON_ALLOWED, str(pre_overlap_reason))
	_assert_result("tower overlap rejects through independent footprint distance", overlap_point.distance_to(overlap_point) < _radius * 2.0 and overlap_reason == TowerPlacementValidator.REASON_TOWER_OVERLAP, str(overlap_reason))
	_probe_records.append({"id": "tower_overlap", "point": overlap_point, "short_label": "OVERLAP / 塔重叠", "expected_reason": TowerPlacementValidator.REASON_TOWER_OVERLAP, "formal_reason": overlap_reason, "draft_reason": _draft_validator.get_rejection_reason(overlap_point, _radius, _visual_bounds, _occlusion_bounds, occupied), "old_reason": _old_validator.get_rejection_reason(overlap_point, _radius, _visual_bounds, _occlusion_bounds, occupied), "independent_basis": "Two 48px footprint circles share the same center."})
	var expanded_validator: TowerPlacementValidator = TowerPlacementValidator.new()
	expanded_validator.configure(Rect2(-500.0, -500.0, 3000.0, 2000.0), _adapter.get_centerline(), 52.0, 6.28, [], [], [], [], 4.0)
	expanded_validator.set_base_placeable_probe(_adapter.get_base_placeable_probe())
	var outside_ground: Vector2 = Vector2(2100.0, 500.0)
	var alpha_probe_result: bool = bool(_adapter.get_base_placeable_probe().call(outside_ground, _radius))
	var base_placeable_reason: StringName = expanded_validator.get_rejection_reason(outside_ground, _radius, Rect2())
	_assert_result("base-placeable rejection independently samples outside source alpha image", not alpha_probe_result and base_placeable_reason == TowerPlacementValidator.REASON_BASE_PLACEABLE, str(base_placeable_reason))
	_assert_result("formal runtime manifest records the reviewed shape migration", FileAccess.get_sha256(Ch01R4PlacementRegionAdapter.RUNTIME_MANIFEST_PATH) != String(_draft.get("source_runtime_manifest_sha256", "")) and _adapter.get_edge_corner_blockers().size() == 19)


func _validate_probe(id: String, point: Vector2, expected_reason: StringName, short_label: String, independent_basis: String) -> void:
	var independent_reason: StringName = _draft_validator.get_rejection_reason(point, _radius, _visual_bounds, _occlusion_bounds)
	var reason: StringName = _formal_validator.get_rejection_reason(point, _radius, _visual_bounds, _occlusion_bounds)
	_assert_result("%s returns %s" % [id, "allowed" if expected_reason == TowerPlacementValidator.REASON_ALLOWED else String(expected_reason)], reason == expected_reason and reason == independent_reason, "formal=%s independent=%s" % [reason, independent_reason])
	_probe_records.append({"id": id, "point": point, "short_label": short_label, "expected_reason": expected_reason, "formal_reason": reason, "draft_reason": independent_reason, "old_reason": _old_validator.get_rejection_reason(point, _radius, _visual_bounds, _occlusion_bounds), "independent_basis": independent_basis})


func _validate_formal_demo_placements() -> void:
	var context_1536: Dictionary = await _create_demo_context(Vector2i(1536, 864))
	var demo_1536: Node = context_1536.get("demo") as Node
	if demo_1536 == null:
		_assert_result("formal Demo instantiates for 1536 placement evidence", false)
		return
	var camera_1536: Camera2D = demo_1536.get_node_or_null("MainCamera") as Camera2D
	var camera_position_before: Vector2 = camera_1536.position
	var camera_zoom_before: Vector2 = camera_1536.zoom
	var formal_demo_validator: TowerPlacementValidator = demo_1536.get("_placement_validator") as TowerPlacementValidator
	_assert_result("formal Demo uses the manifest-backed TowerPlacementValidator", formal_demo_validator != null and formal_demo_validator.decor_rect_blockers == _adapter.get_edge_corner_blockers())
	_assert_result("formal Demo has no runtime dependency on the review draft", not FileAccess.get_file_as_string("res://ch01_demo_scene.gd").contains("edge_blocker_draft_review_only"))
	var top_point: Vector2 = Vector2(960.0, 120.0)
	var top_right_point: Vector2 = Vector2(1700.0, 144.0)
	_assert_result("formal Demo top blank placement reason is allowed", StringName(demo_1536.call("_get_antibody_node_placement_rejection_reason", top_point)) == TowerPlacementValidator.REASON_ALLOWED)
	_assert_result("formal Demo upper-right transparent placement reason is allowed", StringName(demo_1536.call("_get_antibody_node_placement_rejection_reason", top_right_point)) == TowerPlacementValidator.REASON_ALLOWED)
	var top_placed: bool = bool(demo_1536.call("_try_place_antibody_node", top_point, false))
	var top_right_placed: bool = bool(demo_1536.call("_try_place_antibody_node", top_right_point, false))
	var tower_manager_1536: Node = demo_1536.get("_tower_manager") as Node
	var towers_1536: Array = tower_manager_1536.call("get_towers") as Array
	_assert_result("formal Demo places Antibody nodes at top blank and upper-right transparent points", top_placed and top_right_placed and towers_1536.size() == 2 and int(demo_1536.get("_energy")) == 20)
	_assert_result("formal Demo hard decor, road, entry, base and boundary keep distinct rejection reasons", StringName(demo_1536.call("_get_antibody_node_placement_rejection_reason", Vector2(300.0, 110.0))) == TowerPlacementValidator.REASON_DECOR and StringName(demo_1536.call("_get_antibody_node_placement_rejection_reason", Vector2(850.0, 400.0))) == TowerPlacementValidator.REASON_ROAD and StringName(demo_1536.call("_get_antibody_node_placement_rejection_reason", Vector2(747.0, 251.0))) == TowerPlacementValidator.REASON_ENTRY and StringName(demo_1536.call("_get_antibody_node_placement_rejection_reason", Vector2(1306.0, 926.5))) == TowerPlacementValidator.REASON_BASE and StringName(demo_1536.call("_get_antibody_node_placement_rejection_reason", Vector2(20.0, 650.0))) == TowerPlacementValidator.REASON_BOUNDARY)
	_assert_result("formal Demo placed tower participates in overlap rejection", StringName(demo_1536.call("_get_antibody_node_placement_rejection_reason", top_point)) == TowerPlacementValidator.REASON_TOWER_OVERLAP)
	_assert_result("formal Demo fixed camera remains unchanged after two placements", camera_1536.position == camera_position_before and camera_1536.zoom == camera_zoom_before)
	_assert_result("formal Demo ordinary screenshot keeps subsystem Debug overlay hidden", not bool(demo_1536.get("_debug_enabled")))
	await _save_demo_context(context_1536, OUTPUT_DEMO_1536)
	await _destroy_demo_context(context_1536)

	var context_960: Dictionary = await _create_demo_context(Vector2i(960, 540))
	var demo_960: Node = context_960.get("demo") as Node
	if demo_960 == null:
		_assert_result("formal Demo instantiates for 960 placement evidence", false)
		return
	var camera_960: Camera2D = demo_960.get_node_or_null("MainCamera") as Camera2D
	var position_960_before: Vector2 = camera_960.position
	var zoom_960_before: Vector2 = camera_960.zoom
	var right_point: Vector2 = Vector2(1750.0, 600.0)
	_assert_result("formal Demo right blank placement reason is allowed", StringName(demo_960.call("_get_antibody_node_placement_rejection_reason", right_point)) == TowerPlacementValidator.REASON_ALLOWED)
	var right_placed: bool = bool(demo_960.call("_try_place_antibody_node", right_point, false))
	var tower_manager_960: Node = demo_960.get("_tower_manager") as Node
	_assert_result("formal Demo places one Antibody node at right blank point with normal cost", right_placed and (tower_manager_960.call("get_towers") as Array).size() == 1 and int(demo_960.get("_energy")) == 60)
	_assert_result("formal Demo 960 fixed camera remains unchanged after placement", camera_960.position == position_960_before and camera_960.zoom == zoom_960_before)
	_assert_result("formal Demo 960 ordinary screenshot keeps subsystem Debug overlay hidden", not bool(demo_960.get("_debug_enabled")))
	await _save_demo_context(context_960, OUTPUT_DEMO_960)
	await _destroy_demo_context(context_960)


func _create_demo_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Node = DEMO_SCENE.instantiate()
	viewport.add_child(demo)
	await _wait_frames(5)
	demo.call("_refresh_camera_for_viewport")
	demo.set_process(false)
	return {"viewport": viewport, "demo": demo}


func _save_demo_context(context: Dictionary, filename: String) -> void:
	await _wait_frames(4)
	var viewport: SubViewport = context.get("viewport") as SubViewport
	var texture: Texture2D = viewport.get_texture() if viewport != null else null
	var image: Image = texture.get_image() if texture != null else Image.new()
	var expected_size: Vector2i = viewport.size if viewport != null else Vector2i.ZERO
	_assert_result("real formal Demo viewport saves %s" % filename, not image.is_empty() and image.get_size() == expected_size and image.save_png(_output_dir.path_join(filename)) == OK, str(expected_size))


func _destroy_demo_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(2)


func _capture_evidence() -> void:
	var image_1536: Image = await _capture_viewport(Vector2i(1536, 864), 0.8)
	_assert_result("1536x864 real Godot viewport captures", image_1536 != null and not image_1536.is_empty() and image_1536.get_size() == Vector2i(1536, 864))
	if image_1536 != null and not image_1536.is_empty():
		_assert_result("1536x864 stable screenshot saves", image_1536.save_png(_output_dir.path_join(OUTPUT_1536)) == OK)
	var image_960: Image = await _capture_viewport(Vector2i(960, 540), 0.5)
	_assert_result("960x540 real Godot viewport captures", image_960 != null and not image_960.is_empty() and image_960.get_size() == Vector2i(960, 540))
	if image_960 != null and not image_960.is_empty():
		_assert_result("960x540 stable screenshot saves", image_960.save_png(_output_dir.path_join(OUTPUT_960)) == OK)


func _capture_viewport(viewport_size: Vector2i, runtime_scale: float) -> Image:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var runtime: Ch01SceneRuntimeR4 = RUNTIME_SCENE.instantiate() as Ch01SceneRuntimeR4
	viewport.add_child(runtime)
	runtime.set_runtime_scale(runtime_scale)
	await get_tree().process_frame
	await get_tree().process_frame
	var overlay: EdgeBlockerDebugOverlay = EdgeBlockerDebugOverlay.new()
	overlay.z_index = 100
	overlay.draft_rects = _adapter.get_edge_corner_blockers()
	overlay.old_rects = _old_rects
	overlay.crop_anchor_bounds = _get_visual_crop_anchor_bounds()
	overlay.footprint_radius = _radius
	overlay.probes = _probe_records
	runtime.add_child(overlay)
	_add_legend(viewport, viewport_size)
	await get_tree().process_frame
	await get_tree().process_frame
	var texture: Texture2D = viewport.get_texture()
	var image: Image = texture.get_image() if texture != null else Image.new()
	viewport.queue_free()
	return image


func _add_legend(viewport: SubViewport, viewport_size: Vector2i) -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	viewport.add_child(layer)
	var panel: ColorRect = ColorRect.new()
	panel.position = Vector2(12.0, float(viewport_size.y) - 144.0)
	panel.size = Vector2(minf(780.0, float(viewport_size.x) - 24.0), 132.0)
	panel.color = Color(0.035, 0.045, 0.065, 0.88)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	var label: Label = Label.new()
	label.position = Vector2(14.0, 8.0)
	label.size = panel.size - Vector2(28.0, 16.0)
	label.text = "R4 EDGE/CORNER FORMAL BLOCKERS / R4边角正式阻挡\n绿色=允许  红色=拒绝  橙色=硬主体  青色=视觉裁切边界\n紫线=旧整画布对照（不进入正式判定） / Old full-canvas comparison only\nDEMO INTEGRATION REVIEW / 演示接入验证 · PRODUCTION WIP / 制作中"
	label.add_theme_font_size_override("font_size", 16 if viewport_size.x <= 960 else 18)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = false
	panel.add_child(label)


func _write_evidence() -> bool:
	if _output_dir.is_empty():
		return false
	var json_payload: Dictionary = {
		"task_id": "CH01-R4-EDGE-BLOCKER-INTEGRATION-01",
		"status": "independently_verified" if _all_passed() else "validation_failed",
		"stage_status": {
			"implemented": true,
			"independently_verified": _all_passed(),
			"semantic_reviewed": false,
			"accepted": false
		},
		"source_hard_subject_semantics_reviewed": true,
		"asset_status": "production_wip",
		"demo_integration": true,
		"authoritative_placement_mask": false,
		"draft_path": _draft_path,
		"draft_sha256": FileAccess.get_sha256(_draft_path),
		"runtime_manifest_sha256": FileAccess.get_sha256(Ch01R4PlacementRegionAdapter.RUNTIME_MANIFEST_PATH),
		"footprint_radius_px": _radius,
		"visual_bounds_from_anchor": [_visual_bounds.position.x, _visual_bounds.position.y, _visual_bounds.size.x, _visual_bounds.size.y],
		"formal_hard_subject_shape_count": _adapter.get_edge_corner_blockers().size() if _adapter != null else 0,
		"independent_review_shape_count": _shape_records.size(),
		"old_full_canvas_rect_count": _old_rects.size(),
		"tests": _json_results(),
		"probes": _json_probes(),
		"screenshots": [OUTPUT_1536, OUTPUT_960, OUTPUT_DEMO_1536, OUTPUT_DEMO_960],
		"proves": [
			"Blank ground formerly covered only by full-canvas edge/corner rectangles can pass the locked placement stack.",
			"Formal hard-subject rectangles reject adjacent 48px tower footprints as decor.",
			"The formal Demo places Antibody Emission Nodes on top, upper-right and right blank-ground categories.",
			"Road, entry, base, canvas boundary, visual crop, base-placeable alpha and tower overlap remain separate rules."
		],
		"does_not_prove": [
			"All future tower profiles are visually safe near edge decor.",
			"The production_wip art is final or the complete game is accepted."
		]
	}
	var json_ok: bool = _write_text(_output_dir.path_join(OUTPUT_JSON), JSON.stringify(json_payload, "  "))
	var review_ok: bool = _write_text(_output_dir.path_join(OUTPUT_REVIEW), _build_review())
	var log_ok: bool = _write_text(_output_dir.path_join(OUTPUT_LOG), _build_log())
	return json_ok and review_ok and log_ok


func _build_review() -> String:
	var text: String = "# CH01 R4 Edge/Corner Blocker Formal Integration Validation\n\n"
	text += "- Task status: `%s`\n" % ("independently_verified" if _all_passed() else "validation_failed")
	text += "- Stage status: implemented=yes; independently_verified=%s; semantic_reviewed=pending; accepted=pending.\n" % ("yes" if _all_passed() else "no")
	text += "- Source 19-shape hard-subject semantics: previously reviewed and accepted as integration input.\n"
	text += "- Asset status: `production_wip`; no promotion.\n"
	text += "- Formal Demo integration: yes; runtime manifest and adapter use 19 reviewed hard-subject rectangles.\n"
	text += "- Authoritative placement mask: none.\n"
	text += "- Tower gate: Antibody Emission Node 48px ground-contact footprint; visual crop remains independent.\n\n"
	text += "## Acceptance Evidence Gate\n\n"
	text += "| 验收目标 | 独立判定依据 | 输出证据 | 未覆盖项 |\n|---|---|---|---|\n"
	text += "| 旧整画布误拒与空白恢复 | review 中的旧 8 个 Rect2、独立转换的 19 个 world Rect2 与正式 manifest 逐项对照 | top、右上透明象限、右侧空白三组探针；JSON/log；正式 Demo 两张真实 viewport | 不证明所有未来塔体量安全 |\n"
	text += "| 硬主体继续阻挡 | 每个 edge/corner 资源各取一个邻接点，独立确认 48px footprint 命中该资源草案形状 | 8 组 `decor` 结果、橙色草案叠加 | 不证明所有未来塔体量安全 |\n"
	text += "| visual crop 独立 | footprint 仍在画布内，但 102px 向上视觉 envelope 越界 | `top_visual_crop=visual_crop`、青色边界 | 不把 visual envelope 写成 decor/blocker |\n"
	text += "| 道路/入口/主城/边界/重叠回归 | ordered path 距离、锁定圆、画布包围和 footprint 圆距独立计算 | 对应探针日志与红色标记 | 不验证完整 Demo 玩家输入 |\n"
	text += "| base placeable intent | 项目内 base-ground alpha 中心+四向采样，图外点独立拒绝 | `base_placeable` 回归日志 | base alpha 不是 deploy mask |\n"
	text += "| 正式 Demo 实机放置 | 实例化 `ch01_demo_scene.tscn`，通过其实际 placement validator 与 tower manager 放置并扣费 | `%s`、`%s` | 不等于完整玩家输入 E2E |\n" % [OUTPUT_DEMO_1536, OUTPUT_DEMO_960]
	text += "| 真实 Godot viewport | 实例化 R4 runtime 与正式 Demo 到 SubViewport，保持固定相机构图 | `%s`、`%s` 及两张 Demo 图 | 结构 Debug overlay 不是正式 UI |\n\n" % [OUTPUT_1536, OUTPUT_960]
	text += "## Category Results\n\n| Probe | Formal result | Independent review result | Old result | Independent basis |\n|---|---|---|---|---|\n"
	for probe: Dictionary in _probe_records:
		text += "| %s | %s | %s | %s | %s |\n" % [String(probe.get("id", "")), _reason_text(StringName(probe.get("formal_reason", &""))), _reason_text(StringName(probe.get("draft_reason", &""))), _reason_text(StringName(probe.get("old_reason", &""))), String(probe.get("independent_basis", ""))]
	text += "\n## Visual Semantics\n\n"
	text += "- Orange regions are formal hard-subject blocker geometry, not a mask.\n"
	text += "- Cyan is the independent current tower visual-crop anchor boundary.\n"
	text += "- Purple outlines are the old full-canvas blockers shown only for comparison and are not formal runtime inputs.\n"
	text += "- `edge_top.top_wall_core` is fully shadowed by the current 102px-up visual-crop gate for this 48px tower: its adjacent final reason is `visual_crop`, not `decor`. The reachable top mass adjacency separately returns `decor`.\n"
	text += "- Type-1 small flowers, petals, glints, isolated bubbles and small crystal chips remain non-blocking.\n"
	return text


func _build_log() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for result: Dictionary in _results:
		lines.append("%s %s :: %s" % ["PASS" if bool(result.get("passed", false)) else "FAIL", String(result.get("name", "")), String(result.get("detail", ""))])
	lines.append("CH01_R4_EDGE_BLOCKER_VERIFY tests=%d pass=%d fail=%d" % [_results.size(), _passed_count(), _results.size() - _passed_count()])
	lines.append("CH01_R4_EDGE_BLOCKER_VERIFY demo_integration=true asset_status=production_wip placement_mask=false")
	return "\n".join(lines) + "\n"


func _json_results() -> Array[Dictionary]:
	var output: Array[Dictionary] = []
	for result: Dictionary in _results:
		output.append(result.duplicate(true))
	return output


func _json_probes() -> Array[Dictionary]:
	var output: Array[Dictionary] = []
	for probe: Dictionary in _probe_records:
		var point: Vector2 = probe.get("point", Vector2.ZERO) as Vector2
		output.append({
			"id": String(probe.get("id", "")),
			"point_world_px": [point.x, point.y],
			"formal_reason": _reason_text(StringName(probe.get("formal_reason", &""))),
			"independent_review_reason": _reason_text(StringName(probe.get("draft_reason", &""))),
			"old_reason": _reason_text(StringName(probe.get("old_reason", &""))),
			"independent_basis": String(probe.get("independent_basis", "")),
		})
	return output


func _write_text(path: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	return file.get_error() == OK


func _get_visual_crop_anchor_bounds() -> Rect2:
	var canvas: Rect2 = _adapter.get_canvas_bounds()
	var minimum: Vector2 = canvas.position - _visual_bounds.position
	var maximum: Vector2 = canvas.end - (_visual_bounds.position + _visual_bounds.size)
	return Rect2(minimum, maximum - minimum)


func _footprint_rect(point: Vector2) -> Rect2:
	return Rect2(point - Vector2.ONE * _radius, Vector2.ONE * _radius * 2.0)


func _visual_rect(point: Vector2) -> Rect2:
	return Rect2(point + _visual_bounds.position, _visual_bounds.size)


func _distance_to_path(point: Vector2) -> float:
	var minimum: float = INF
	var centerline: PackedVector2Array = _adapter.get_centerline()
	for index: int in range(centerline.size() - 1):
		minimum = minf(minimum, point.distance_to(Geometry2D.get_closest_point_to_segment(point, centerline[index], centerline[index + 1])))
	return minimum


func _circle_hits_resource(point: Vector2, radius: float, resource_id: String) -> bool:
	for record: Dictionary in _shape_records:
		if String(record.get("resource_id", "")) != resource_id:
			continue
		if String(record.get("type", "")) == "rect" and _circle_hits_rect(point, radius, record.get("world_rect", Rect2()) as Rect2):
			return true
	return false


func _circle_hits_any_rect(point: Vector2, radius: float, blockers: Array[Rect2]) -> bool:
	for blocker: Rect2 in blockers:
		if _circle_hits_rect(point, radius, blocker):
			return true
	return false


func _circle_hits_rect(point: Vector2, radius: float, blocker: Rect2) -> bool:
	var closest: Vector2 = Vector2(clampf(point.x, blocker.position.x, blocker.end.x), clampf(point.y, blocker.position.y, blocker.end.y))
	return point.distance_squared_to(closest) < radius * radius


func _circle_hits_any_circle(point: Vector2, radius: float, blockers: Array[Vector3]) -> bool:
	for blocker: Vector3 in blockers:
		if point.distance_to(Vector2(blocker.x, blocker.y)) < radius + blocker.z:
			return true
	return false


func _probe_has_point(point: Vector2) -> bool:
	for probe: Dictionary in _probe_records:
		if (probe.get("point", Vector2.ZERO) as Vector2).is_equal_approx(point):
			return true
	return false


func _vector_from_array(values: Array) -> Vector2:
	return Vector2(float(values[0]), float(values[1])) if values.size() == 2 else Vector2.ZERO


func _rect_from_array(values: Array) -> Rect2:
	return Rect2(float(values[0]), float(values[1]), float(values[2]), float(values[3])) if values.size() == 4 else Rect2()


func _wait_frames(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame


func _reason_text(reason: StringName) -> String:
	return "allowed" if reason == TowerPlacementValidator.REASON_ALLOWED else String(reason)


func _assert_result(name: String, passed: bool, detail: String = "") -> void:
	_results.append({"name": name, "passed": passed, "detail": detail})


func _passed_count() -> int:
	var passed: int = 0
	for result: Dictionary in _results:
		passed += 1 if bool(result.get("passed", false)) else 0
	return passed


func _all_passed() -> bool:
	return _passed_count() == _results.size() and not _results.is_empty()


func _print_summary() -> void:
	print(_build_log())

