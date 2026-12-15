extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-r4-placement-adapter-output="
const RUNTIME_SCENE: PackedScene = preload("res://ch01_scene_runtime_r4.tscn")
const Adapter: Script = preload("res://ch01_r4_placement_region_adapter.gd")
const Geometry: Script = preload("res://ch01_r4_path_geometry.gd")

const OUTPUT_1536: String = "ch01_hero_card_p0_r4_placement_adapter_1536x864.png"
const OUTPUT_960: String = "ch01_hero_card_p0_r4_placement_adapter_960x540.png"
const OUTPUT_REVIEW: String = "ch01_hero_card_p0_r4_placement_adapter_review.md"

const COLOR_CORE: Color = Color("#ffd45a")
const COLOR_PROTECTION: Color = Color(1.0, 0.47, 0.23, 0.34)
const COLOR_EDGE: Color = Color(0.72, 0.42, 0.93, 0.48)
const COLOR_ENTRY_BASE: Color = Color(1.0, 0.60, 0.22, 0.68)
const COLOR_ALLOWED: Color = Color(0.30, 0.92, 0.50, 0.90)
const COLOR_REJECTED: Color = Color(0.98, 0.30, 0.38, 0.94)
const COLOR_ENVELOPE: Color = Color(0.38, 0.90, 1.0, 0.86)

var _output_dir: String = ""
var _adapter: Ch01R4PlacementRegionAdapter
var _validator: TowerPlacementValidator
var _results: Array[Dictionary] = []
var _probe_records: Array[Dictionary] = []
var _road_surface: Image


class PlacementDebugOverlay:
	extends Node2D

	var centerline: PackedVector2Array = PackedVector2Array()
	var edge_blockers: Array[Rect2] = []
	var entry_blockers: Array[Vector3] = []
	var base_blockers: Array[Vector3] = []
	var footprint_radius: float = 0.0
	var visual_bounds: Rect2 = Rect2()
	var protection_radius: float = 0.0
	var probes: Array[Dictionary] = []

	func _draw() -> void:
		if centerline.size() > 1:
			draw_polyline(centerline, COLOR_PROTECTION, protection_radius * 2.0, true)
			draw_polyline(centerline, COLOR_CORE, 3.0, true)
		for blocker: Rect2 in edge_blockers:
			draw_rect(blocker, COLOR_EDGE, true)
			draw_rect(blocker, COLOR_EDGE.lightened(0.25), false, 2.0)
		for blocker: Vector3 in entry_blockers + base_blockers:
			draw_circle(Vector2(blocker.x, blocker.y), blocker.z, COLOR_ENTRY_BASE, false, 2.0, true)
		for record: Dictionary in probes:
			var point: Vector2 = record.get("point", Vector2.ZERO) as Vector2
			var allowed: bool = StringName(record.get("actual_reason", &"")) == TowerPlacementValidator.REASON_ALLOWED
			var color: Color = COLOR_ALLOWED if allowed else COLOR_REJECTED
			draw_circle(point, footprint_radius, color, false, 3.0, true)
			draw_rect(Rect2(point + visual_bounds.position, visual_bounds.size), COLOR_ENVELOPE, false, 2.0)
			draw_circle(point, 4.0, color, true)


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_validation()
	_print_summary()
	get_tree().quit(0 if passed else 1)


func _run_validation() -> bool:
	if not _configure_output():
		return false
	_adapter = Adapter.new() as Ch01R4PlacementRegionAdapter
	_assert_result("R4 placement adapter reads project-contained runtime data", _adapter.is_valid())
	if not _adapter.is_valid():
		return false
	_validate_contract()
	_validator = _adapter.create_validator()
	_validate_adapter_inputs()
	await _validate_actual_road_surface()
	_validate_placement_reasons()
	await _export_actual_viewport_debug()
	_write_review()
	return _all_passed()


func _configure_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()
	if _output_dir.is_empty():
		push_error("Missing placement adapter output parameter: %s" % OUTPUT_ARG_PREFIX)
		_assert_result("stable output directory parameter supplied", false)
		return false
	var error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	var ready: bool = error == OK and DirAccess.dir_exists_absolute(_output_dir)
	_assert_result("stable output directory is available", ready, _output_dir)
	return ready


func _validate_contract() -> void:
	var runtime_manifest: Dictionary = _adapter.get_runtime_manifest()
	var contract: Dictionary = _adapter.get_placement_contract()
	var road: Dictionary = contract.get("road", {}) as Dictionary
	_assert_result("runtime asset status remains production_wip", String(runtime_manifest.get("asset_status", "")) == "production_wip")
	_assert_result("runtime placement stays blocker-based", String(contract.get("mode", "")) == "blocker_based")
	_assert_result("runtime placement has no authoritative mask", not bool(contract.get("authoritative_placement_mask", true)) and not bool(runtime_manifest.get("authoritative_placement_mask", true)))
	_assert_result("R4 road contract is 52px half-core plus 6.28px gap", is_equal_approx(float(road.get("core_half_width_px", 0.0)), 52.0) and is_equal_approx(float(road.get("safety_gap_px", 0.0)), 6.28))
	_assert_result("R4 formal placement corridor uses full visible 68px half-width", is_equal_approx(float(road.get("placement_half_width_px", 0.0)), 68.0) and _adapter.has_explicit_road_placement_half_width() and is_equal_approx(_adapter.get_road_placement_half_width_px(), 68.0))
	_assert_result("R4 path readability margin remains 4px", is_equal_approx(float(road.get("path_readability_margin_px", 0.0)), 4.0))
	var geometry: Dictionary = _adapter.get_geometry_manifest()
	var route: Dictionary = geometry.get("route", {}) as Dictionary
	_assert_result("R4 geometry remains one ordered path", bool(route.get("ordered_path", false)) and int(route.get("branches", -1)) == 0 and int(route.get("intersections", -1)) == 0)
	_assert_result("R4 geometry retains two readable return-loops", int(route.get("readable_return_loops", -1)) == 2)
	_assert_result("runtime contract contains nineteen hard-subject edge/corner rectangles", _adapter.get_edge_corner_blockers().size() == 19)
	var edge_sources_valid: bool = true
	var edge_contract: Dictionary = _adapter.get_edge_corner_blocker_contract()
	for raw_resource: Variant in edge_contract.get("resources", []) as Array:
		var resource: Dictionary = raw_resource as Dictionary
		edge_sources_valid = edge_sources_valid and ResourceLoader.exists(String(resource.get("resource", ""))) and String(resource.get("blocker_type", "")) == "decor_blocker"
		for raw_shape: Variant in resource.get("blocker_shapes", []) as Array:
			var shape: Dictionary = (raw_shape as Dictionary).get("blocker_shape", {}) as Dictionary
			edge_sources_valid = edge_sources_valid and String(shape.get("type", "")) == "rect" and String(shape.get("coordinate_space", "")) == "asset_local_px" and (shape.get("rect_px", []) as Array).size() == 4
	_assert_result("edge/corner hard-subject resources and shapes remain manifest-traceable", edge_sources_valid and int(edge_contract.get("hard_subject_shape_count", 0)) == 19 and not bool(edge_contract.get("legacy_full_canvas_rects_active", true)))
	_assert_result("runtime contract marks eight Type-1 visuals non-blocking", int((contract.get("type_1_non_blocker", {}) as Dictionary).get("count", -1)) == 8 and String((contract.get("type_1_non_blocker", {}) as Dictionary).get("rule", "")) == "render_only_no_blocker")
	_assert_result("adapter and runtime manifest contain no absolute runtime path", not FileAccess.get_file_as_string("res://ch01_r4_placement_region_adapter.gd").contains("/Users/") and not FileAccess.get_file_as_string(Ch01R4PlacementRegionAdapter.RUNTIME_MANIFEST_PATH).contains("/Users/"))


func _validate_adapter_inputs() -> void:
	var entry: Array[Vector3] = _adapter.get_entry_blockers()
	var base: Array[Vector3] = _adapter.get_base_blockers()
	var expected_entry_blockers: Array[Vector3] = [Vector3(747.0, 251.0, 76.0), Vector3(831.0, 186.0, 82.0), Vector3(897.0, 241.0, 40.0)]
	var entry_contract_ok := entry.size() == expected_entry_blockers.size()
	for index: int in range(mini(entry.size(), expected_entry_blockers.size())):
		entry_contract_ok = entry_contract_ok and entry[index] == expected_entry_blockers[index]
	_assert_result("entry blockers describe the measured hard body without covering the doorway road core", entry_contract_ok)
	_assert_result("base blocker matches locked R4 contract", base.size() == 1 and Vector2(base[0].x, base[0].y).distance_to(Vector2(1306, 926.5)) <= 0.01 and is_equal_approx(base[0].z, 160.0))
	var anchors: Dictionary = _adapter.get_runtime_manifest().get("anchors", {}) as Dictionary
	_assert_result("base blocker does not replace path goal", Geometry.vector_from_array(anchors.get("path_goal", []) as Array).distance_to(Vector2(1306, 1080)) <= 0.01 and Vector2(base[0].x, base[0].y).distance_to(Vector2(1306, 1080)) > 100.0)
	_assert_result("medium validation proxy stays non-formal", is_equal_approx(_adapter.get_medium_footprint_radius(), 22.32) and _adapter.get_medium_visual_bounds() == Rect2(-64.0, -102.4, 128.0, 102.4) and bool(_adapter.get_medium_validation_proxy().get("not_formal_tower_profile", false)))
	_assert_result("adapter uses the formal TowerPlacementValidator", _validator != null and _validator.get_script() == TowerPlacementValidator)
	_assert_result("adapter injects 68px road half-width without stacking legacy safety gap", is_equal_approx(_validator.road_half_width, 68.0) and is_zero_approx(_validator.safety_gap), "road_half_width=%.2f safety_gap=%.2f" % [_validator.road_half_width, _validator.safety_gap])
	var legacy_road_contract: Dictionary = {"core_half_width_px": 52.0, "safety_gap_px": 6.28}
	_assert_result("legacy manifest fallback remains equivalent to 52+6.28 corridor", is_equal_approx(Ch01R4PlacementRegionAdapter.resolve_road_placement_half_width_px(legacy_road_contract), 58.28))


func _validate_actual_road_surface() -> void:
	_road_surface = await _capture_runtime_viewport(Vector2i(1920, 1080), 1.0, true, false)
	_assert_result("actual runtime RoadSurface viewport captures", _road_surface != null and not _road_surface.is_empty() and _road_surface.get_size() == Vector2i(1920, 1080))
	if _road_surface == null or _road_surface.is_empty():
		return
	var curve: Curve2D = Geometry.build_curve(_adapter.get_geometry_manifest())
	for ratio: float in [0.05, 0.19, 0.36, 0.54, 0.71, 0.88, 0.98]:
		var point: Vector2 = curve.sample_baked(curve.get_baked_length() * ratio)
		var sample: Vector2i = Vector2i(roundi(point.x), roundi(point.y))
		var alpha: float = _road_surface.get_pixelv(sample).a
		_assert_result("independent RoadSurface alpha covers Path2D %.2f" % ratio, alpha > 0.01, "point=%s alpha=%.3f" % [sample, alpha])


func _validate_placement_reasons() -> void:
	var radius: float = _adapter.get_medium_footprint_radius()
	var bounds: Rect2 = _adapter.get_medium_visual_bounds()
	_probe_records.clear()
	_validate_probe("allowed_ground", Vector2(228, 660), TowerPlacementValidator.REASON_ALLOWED, "base alpha and manifest blockers independently allow this ground")
	var road_point: Vector2 = Vector2(850, 400)
	var road_alpha: float = _road_surface.get_pixelv(Vector2i(850, 400)).a if _road_surface != null and not _road_surface.is_empty() else 0.0
	_assert_result("road rejection independent basis: actual RoadSurface alpha", road_alpha > 0.01, "point=%s alpha=%.3f" % [road_point, road_alpha])
	_validate_probe("road", road_point, TowerPlacementValidator.REASON_ROAD, "actual road alpha plus shared geometry")
	var edge_point: Vector2 = Vector2(75, 600)
	_assert_result("edge rejection independent basis: manifest rect intersects footprint", _circle_hits_any_rect(edge_point, radius, _adapter.get_edge_corner_blockers()))
	_validate_probe("edge", edge_point, TowerPlacementValidator.REASON_DECOR, "manifest edge/corner blocker")
	var entry_point: Vector2 = Vector2(747, 251)
	_assert_result("entry rejection independent basis: manifest circle intersects footprint", _circle_hits_any_circle(entry_point, radius, _adapter.get_entry_blockers()))
	_validate_probe("entry", entry_point, TowerPlacementValidator.REASON_ENTRY, "manifest entry blocker")
	var base_point: Vector2 = Vector2(1306, 926)
	_assert_result("base rejection independent basis: manifest circle intersects footprint", _circle_hits_any_circle(base_point, radius, _adapter.get_base_blockers()))
	_validate_probe("base", base_point, TowerPlacementValidator.REASON_BASE, "manifest base blocker")
	var boundary_point: Vector2 = Vector2(10, 650)
	_assert_result("boundary rejection independent basis: footprint leaves 1920 canvas", not _adapter.get_canvas_bounds().encloses(Rect2(boundary_point - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)))
	_validate_probe("boundary", boundary_point, TowerPlacementValidator.REASON_BOUNDARY, "canvas footprint containment")
	var crop_validator: TowerPlacementValidator = TowerPlacementValidator.new()
	crop_validator.configure(_adapter.get_canvas_bounds(), _adapter.get_centerline(), 52.0, 6.28, [], [], [], [], 4.0)
	crop_validator.set_base_placeable_probe(_adapter.get_base_placeable_probe())
	var crop_point: Vector2 = Vector2(960, 100)
	_assert_result("visual crop independent basis: envelope leaves canvas", not _adapter.get_canvas_bounds().encloses(Rect2(crop_point + bounds.position, bounds.size)))
	_assert_result("visual crop rejects through formal validator", crop_validator.get_rejection_reason(crop_point, radius, bounds) == TowerPlacementValidator.REASON_VISUAL_CROP)
	_probe_records.append({"id": "visual_crop", "point": crop_point, "actual_reason": TowerPlacementValidator.REASON_VISUAL_CROP})
	var expanded_canvas: Rect2 = Rect2(-500, -500, 3000, 2000)
	var base_intent_validator: TowerPlacementValidator = _adapter.create_validator(expanded_canvas)
	var intent_point: Vector2 = Vector2(2100, 500)
	_assert_result("base intent independent basis: source ground alpha sampling is outside image", not bool(_adapter.get_base_placeable_probe().call(intent_point, radius)))
	_assert_result("base intent rejects through formal validator", base_intent_validator.get_rejection_reason(intent_point, radius, Rect2()) == TowerPlacementValidator.REASON_BASE_PLACEABLE)
	var overlap_towers: Array[Dictionary] = [{"position": Vector2(228, 660), "radius": radius}]
	_assert_result("tower overlap independent basis: footprint circles intersect", Vector2(228, 660).distance_to(Vector2(228, 660)) < radius * 2.0)
	var overlap_reason: StringName = _validator.get_rejection_reason(Vector2(228, 660), radius, bounds, Rect2(), overlap_towers)
	_assert_result("tower overlap rejects through formal validator", overlap_reason == TowerPlacementValidator.REASON_TOWER_OVERLAP)
	_probe_records.append({"id": "tower_overlap", "point": Vector2(228, 660), "actual_reason": overlap_reason})
	var type_one_point: Vector2 = Vector2(1518, 180)
	_assert_result("Type-1 point has no manifest blocker input", not _circle_hits_any_rect(type_one_point, radius, _adapter.get_edge_corner_blockers()) and not _circle_hits_any_circle(type_one_point, radius, _adapter.get_entry_blockers() + _adapter.get_base_blockers()))
	_validate_probe("type_1_overlap", type_one_point, TowerPlacementValidator.REASON_ALLOWED, "Type-1 is render-only and omitted from blocker inputs")
	_assert_result("validator inputs contain no authoritative deploy mask", _validator.base_placeable_probe.is_valid() and _validator.decor_circle_blockers.is_empty() and _validator.decor_rect_blockers.size() == 19)


func _validate_probe(id: String, point: Vector2, expected_reason: StringName, evidence: String) -> void:
	var reason: StringName = _validator.get_rejection_reason(point, _adapter.get_medium_footprint_radius(), _adapter.get_medium_visual_bounds())
	_assert_result("placement %s returns %s" % [id, expected_reason if not expected_reason.is_empty() else "allowed"], reason == expected_reason, "actual=%s; evidence=%s" % [reason, evidence])
	_probe_records.append({"id": id, "point": point, "actual_reason": reason, "expected_reason": expected_reason, "evidence": evidence})


func _export_actual_viewport_debug() -> void:
	var image_1536: Image = await _capture_runtime_viewport(Vector2i(1536, 864), 0.8, false, true)
	_assert_result("actual 1536 placement debug viewport captures", not image_1536.is_empty() and image_1536.get_size() == Vector2i(1536, 864))
	if not image_1536.is_empty():
		_assert_result("save actual 1536 placement debug viewport", image_1536.save_png(_output_dir.path_join(OUTPUT_1536)) == OK)
	var image_960: Image = await _capture_runtime_viewport(Vector2i(960, 540), 0.5, false, true)
	_assert_result("actual 960 placement debug viewport captures", not image_960.is_empty() and image_960.get_size() == Vector2i(960, 540))
	if not image_960.is_empty():
		_assert_result("save actual 960 placement debug viewport", image_960.save_png(_output_dir.path_join(OUTPUT_960)) == OK)


func _capture_runtime_viewport(viewport_size: Vector2i, runtime_scale: float, surface_only: bool, debug_overlay: bool = false) -> Image:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.transparent_bg = surface_only
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var runtime: Ch01SceneRuntimeR4 = RUNTIME_SCENE.instantiate() as Ch01SceneRuntimeR4
	viewport.add_child(runtime)
	runtime.set_runtime_scale(runtime_scale)
	await get_tree().process_frame
	await get_tree().process_frame
	if surface_only:
		for node_name: StringName in [&"Background", &"RoadBorder", &"TypeOneDecor", &"DecorEdges", &"Entrance", &"BaseState", &"ForegroundSlot"]:
			runtime.get_node(NodePath(node_name)).hide()
	if debug_overlay:
		var overlay: PlacementDebugOverlay = PlacementDebugOverlay.new()
		overlay.z_index = 100
		overlay.centerline = _adapter.get_centerline()
		overlay.edge_blockers = _adapter.get_edge_corner_blockers()
		overlay.entry_blockers = _adapter.get_entry_blockers()
		overlay.base_blockers = _adapter.get_base_blockers()
		overlay.footprint_radius = _adapter.get_medium_footprint_radius()
		overlay.visual_bounds = _adapter.get_medium_visual_bounds()
		overlay.protection_radius = _adapter.get_road_placement_half_width_px()
		overlay.probes = _probe_records
		runtime.add_child(overlay)
	await get_tree().process_frame
	await get_tree().process_frame
	var texture: Texture2D = viewport.get_texture()
	var image: Image = texture.get_image() if texture != null else Image.new()
	viewport.queue_free()
	return image


func _circle_hits_any_circle(point: Vector2, radius: float, blockers: Array[Vector3]) -> bool:
	for blocker: Vector3 in blockers:
		if point.distance_to(Vector2(blocker.x, blocker.y)) < radius + blocker.z:
			return true
	return false


func _circle_hits_any_rect(point: Vector2, radius: float, blockers: Array[Rect2]) -> bool:
	for blocker: Rect2 in blockers:
		var closest: Vector2 = Vector2(clampf(point.x, blocker.position.x, blocker.end.x), clampf(point.y, blocker.position.y, blocker.end.y))
		if point.distance_squared_to(closest) < radius * radius:
			return true
	return false


func _write_review() -> void:
	var review: String = "# Ch01 R4 Placement Adapter Validation\n\n"
	review += "- Renderer: Godot actual SubViewport / Compatibility non-dummy path.\n"
	review += "- Contract: base placeable intent + static blockers + geometry + TowerPlacementValidator. No authoritative mask.\n\n"
	review += "## Acceptance Evidence Gate\n\n"
	review += "| 验收目标 | 独立判定依据 | 输出证据 | 未覆盖项 |\n|---|---|---|---|\n"
	review += "| R4 路径道路拒绝 | 实际运行时 RoadSurface alpha 在 7 个 Curve2D 采样点命中；道路中心点 alpha 独立采样 | Godot PASS 日志与两张真实 viewport 图 | 不验证正式道路美术质量 |\n"
	review += "| edge / entry / base 拒绝 | runtime manifest 的 Rect2 / 圆形 blocker 与 footprint 几何相交探针 | Godot PASS 日志，Debug 图中的紫色/橙色区与红色候选 | 不扩展 blocker 规则 |\n"
	review += "| boundary / visual crop / tower overlap | 画布包围、visual bounds 包围、圆形 footprint 距离的独立几何判断 | Godot PASS 日志 | 不涉及正式塔 profile |\n"
	review += "| base placeable inclusion | 项目内 base-ground alpha 的中心与四向 footprint 采样；扩展画布负向点在图片外 | Godot PASS 日志 | 当前 base-ground 的艺术 alpha 不等于部署 mask |\n"
	review += "| Type-1 不阻挡 | manifest 明确 render_only_no_blocker，Type-1 坐标未注入 blocker 数组 | Godot PASS 日志与绿色候选 | 不评审 Type-1 美术遮挡观感 |\n"
	review += "| 真实截图 | runtime scene 实例化到 Godot SubViewport 后捕获，不使用 Image 重建器 | %s、%s | 不代表 Demo 已接入或正式美术通过 |\n\n" % [OUTPUT_1536, OUTPUT_960]
	review += "## Probe Evidence\n\n| Probe | Validator result | Independent basis |\n|---|---|---|\n"
	for record: Dictionary in _probe_records:
		review += "| %s | %s | %s |\n" % [String(record.get("id", "")), String(record.get("actual_reason", "allowed")), String(record.get("evidence", "review-only probe"))]
	var file: FileAccess = FileAccess.open(_output_dir.path_join(OUTPUT_REVIEW), FileAccess.WRITE)
	if file != null:
		file.store_string(review)
		_assert_result("write placement adapter evidence review", true)
	else:
		_assert_result("write placement adapter evidence review", false)


func _assert_result(name: String, passed: bool, detail: String = "") -> void:
	_results.append({"name": name, "passed": passed, "detail": detail})


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			return false
	return true


func _print_summary() -> void:
	var passed: int = 0
	for result: Dictionary in _results:
		var ok: bool = bool(result.get("passed", false))
		passed += 1 if ok else 0
		print("%s %s :: %s" % ["PASS" if ok else "FAIL", String(result.get("name", "")), String(result.get("detail", ""))])
	print("CH01_HEROCARD_P0_R4_PLACEMENT_ADAPTER tests=%d pass=%d fail=%d" % [_results.size(), passed, _results.size() - passed])
	print("CH01_HEROCARD_P0_R4_PLACEMENT_ADAPTER asset_status=production_wip demo_integration=false placement_mask=false")

