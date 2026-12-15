extends Node

const ASSETKIT_MANIFEST_ARG: String = "--assetkit-manifest="
const GEOMETRY_MANIFEST_ARG: String = "--geometry-handoff-manifest="
const OUTPUT_DIR_ARG: String = "--output-dir="

const CANVAS_SIZE: Vector2i = Vector2i(1920, 1080)
const REVIEW_SCALE_1536: float = 0.8
const REVIEW_SCALE_960: float = 0.5
const SEAM_BAND_PX: int = 16
const ROAD_CORE_PX: int = 104
const ROAD_VISUAL_PX: int = 136
const ROAD_BORDER_PX: int = 16
const TEST_TURN_WORLD_PIVOT: Vector2 = Vector2(720.0, 400.0)

const OUTPUT_OVERVIEW_1536: String = "ch01_r4_104_road_godot_verify_01_1536x864.png"
const OUTPUT_OVERVIEW_960: String = "ch01_r4_104_road_godot_verify_01_960x540.png"
const OUTPUT_DEBUG_1536: String = "ch01_r4_104_road_godot_verify_01_debug_1536x864.png"
const OUTPUT_ROTATION_1536: String = "ch01_r4_104_road_godot_verify_01_rotation_debug_1536x864.png"
const OUTPUT_REVIEW: String = "ch01_r4_104_road_godot_verify_01_review.md"

const COLOR_BACKGROUND: Color = Color("#173a35")
const COLOR_MODULE_BOUNDARY: Color = Color("#4eeaff")
const COLOR_ORIGIN: Color = Color("#ff5a9e")
const COLOR_PIVOT: Color = Color("#ffd35c")
const COLOR_SOCKET: Color = Color("#d98cff")
const COLOR_CENTERLINE: Color = Color("#ff7557")

var _assetkit_manifest_path: String = ""
var _geometry_manifest_path: String = ""
var _output_dir: String = ""
var _assetkit_dir: String = ""
var _assetkit_manifest: Dictionary = {}
var _geometry_manifest: Dictionary = {}
var _images: Dictionary = {}
var _results: Array[Dictionary] = []
var _assembled_surface: Image
var _assembled_border: Image
var _placements: Array[Dictionary] = []
var _rotation_rows: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = _run_validation()
	get_tree().quit(0 if passed else 1)


func _run_validation() -> bool:
	_results.clear()
	if not _configure_paths():
		_print_summary()
		return false
	_assetkit_manifest = _read_json(_assetkit_manifest_path)
	_geometry_manifest = _read_json(_geometry_manifest_path)
	if _assetkit_manifest.is_empty() or _geometry_manifest.is_empty():
		_assert_result("both manifests parse", false, "%s | %s" % [_assetkit_manifest_path, _geometry_manifest_path])
		_print_summary()
		return false
	_validate_manifest_contracts()
	_load_assets()
	_validate_assets()
	_build_runtime_assembly()
	_validate_socket_and_pivot_data()
	_validate_rotation_data()
	_validate_runtime_scales()
	_export_review_outputs()
	_print_summary()
	return _all_passed()


func _configure_paths() -> bool:
	_assetkit_manifest_path = _resolve_required_path(ASSETKIT_MANIFEST_ARG, "AssetKit manifest")
	_geometry_manifest_path = _resolve_required_path(GEOMETRY_MANIFEST_ARG, "geometry handoff manifest")
	_output_dir = _resolve_required_path(OUTPUT_DIR_ARG, "output directory")
	if _assetkit_manifest_path.is_empty() or _geometry_manifest_path.is_empty() or _output_dir.is_empty():
		return false
	if not FileAccess.file_exists(_assetkit_manifest_path):
		push_error("Missing AssetKit manifest: %s" % _assetkit_manifest_path)
		_assert_result("AssetKit manifest exists", false, _assetkit_manifest_path)
		return false
	if not FileAccess.file_exists(_geometry_manifest_path):
		push_error("Missing geometry handoff manifest: %s" % _geometry_manifest_path)
		_assert_result("geometry handoff manifest exists", false, _geometry_manifest_path)
		return false
	_assetkit_dir = _assetkit_manifest_path.get_base_dir()
	var create_error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	if create_error != OK or not DirAccess.dir_exists_absolute(_output_dir):
		push_error("Could not create stable output directory: %s" % _output_dir)
		_assert_result("stable output directory available", false, _output_dir)
		return false
	_assert_result("AssetKit manifest argument resolved", true, _assetkit_manifest_path)
	_assert_result("geometry handoff argument resolved", true, _geometry_manifest_path)
	_assert_result("AssetKit directory derives from manifest", _assetkit_dir == _assetkit_manifest_path.get_base_dir(), _assetkit_dir)
	_assert_result("stable output directory available", true, _output_dir)
	return true


func _resolve_required_path(prefix: String, label: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			var raw_path: String = argument.trim_prefix(prefix).strip_edges()
			if raw_path.is_empty():
				break
			return raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()
	push_error("Missing required command-line argument for %s: %s" % [label, prefix])
	_assert_result("required %s argument" % label, false, prefix)
	return ""


func _read_json(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


func _validate_manifest_contracts() -> void:
	_assert_result("06.3 task id", String(_assetkit_manifest.get("task_id", "")) == "CH01-R4-104-SIMPLIFIED-BORDER-PROOF-02", String(_assetkit_manifest.get("task_id", "")))
	_assert_result("06.3 task mode revision", String(_assetkit_manifest.get("task_mode", "")) == "revision", String(_assetkit_manifest.get("task_mode", "")))
	_assert_result("06.3 asset status production_wip", String(_assetkit_manifest.get("asset_status", "")) == "production_wip", String(_assetkit_manifest.get("asset_status", "")))
	_assert_result("06.3 remains not final", bool(_assetkit_manifest.get("not_final", false)), str(_assetkit_manifest.get("not_final", null)))
	_assert_result("06.3 has no authoritative placement mask", not bool(_assetkit_manifest.get("authoritative_placement_mask", true)), str(_assetkit_manifest.get("authoritative_placement_mask", null)))
	var road: Dictionary = _assetkit_manifest.get("road", {}) as Dictionary
	_assert_result("06.3 core is 104px", int(road.get("core_width_px", 0)) == ROAD_CORE_PX, str(road.get("core_width_px", null)))
	_assert_result("06.3 border is 16px per side", int(road.get("border_each_side_px", 0)) == ROAD_BORDER_PX, str(road.get("border_each_side_px", null)))
	_assert_result("06.3 visual width is 136px", int(road.get("visual_width_px", 0)) == ROAD_VISUAL_PX, str(road.get("visual_width_px", null)))
	_assert_result("handoff uses exported module templates", String(_geometry_manifest.get("assembly_source", "")) == "exported_module_templates", String(_geometry_manifest.get("assembly_source", "")))
	var handoff_road: Dictionary = _geometry_manifest.get("road", {}) as Dictionary
	_assert_result("handoff core matches 104px", is_equal_approx(float(handoff_road.get("core_width_px", 0.0)), float(ROAD_CORE_PX)), str(handoff_road.get("core_width_px", null)))
	_assert_result("handoff visual matches 136px", is_equal_approx(float(handoff_road.get("visual_width_px", 0.0)), float(ROAD_VISUAL_PX)), str(handoff_road.get("visual_width_px", null)))
	_assert_result("handoff seam band is 16px", is_equal_approx(float(handoff_road.get("seam_band_px", 0.0)), float(SEAM_BAND_PX)), str(handoff_road.get("seam_band_px", null)))
	var modules: Dictionary = _geometry_manifest.get("modules", {}) as Dictionary
	_assert_result("handoff supplies straight_h geometry", modules.has("straight_h"))
	_assert_result("handoff supplies turn_r104_ne geometry", modules.has("turn_r104_ne"))


func _load_assets() -> void:
	var assets: Dictionary = _assetkit_manifest.get("assets", {}) as Dictionary
	for asset_key: String in ["hs", "hb", "ts", "tb"]:
		var asset: Dictionary = assets.get(asset_key, {}) as Dictionary
		var file_name: String = String(asset.get("file", ""))
		var path: String = _assetkit_dir.path_join(file_name)
		_images[asset_key] = Image.load_from_file(path)
		_assert_result("06.3 asset path exists %s" % asset_key, FileAccess.file_exists(path), path)


func _validate_assets() -> void:
	var modules: Dictionary = _geometry_manifest.get("modules", {}) as Dictionary
	var straight_spec: Dictionary = modules.get("straight_h", {}) as Dictionary
	var turn_spec: Dictionary = modules.get("turn_r104_ne", {}) as Dictionary
	_validate_asset_pair("hs", "hb", straight_spec, "straight_h")
	_validate_asset_pair("ts", "tb", turn_spec, "turn_r104_ne")
	var assets: Dictionary = _assetkit_manifest.get("assets", {}) as Dictionary
	_assert_result("straight alpha template mismatch is zero", int((assets.get("hs", {}) as Dictionary).get("alpha_mismatch_template_px", -1)) == 0, str((assets.get("hs", {}) as Dictionary).get("alpha_mismatch_template_px", null)))
	_assert_result("turn alpha template mismatch is zero", int((assets.get("ts", {}) as Dictionary).get("alpha_mismatch_template_px", -1)) == 0, str((assets.get("ts", {}) as Dictionary).get("alpha_mismatch_template_px", null)))
	_assert_result("straight surface border alpha does not overlap", _alpha_overlap(_image("hs"), _image("hb")) == 0, str(_alpha_overlap(_image("hs"), _image("hb"))))
	_assert_result("turn surface border alpha does not overlap", _alpha_overlap(_image("ts"), _image("tb")) == 0, str(_alpha_overlap(_image("ts"), _image("tb"))))
	_assert_result("straight surface core width is 104px", _max_vertical_run(_image("hs"), _image("hs").get_width() / 2) == ROAD_CORE_PX, str(_max_vertical_run(_image("hs"), _image("hs").get_width() / 2)))
	_assert_result("straight combined visual width is 136px", _max_vertical_run(_combined("hs", "hb"), _image("hs").get_width() / 2) == ROAD_VISUAL_PX, str(_max_vertical_run(_combined("hs", "hb"), _image("hs").get_width() / 2)))
	# Handoff sockets use continuous geometry coordinates. The east tangent lies on
	# the last opaque pixel row (pivot_y - 1) under Image's half-open raster grid.
	var turn_tangent_row: int = (_image("ts").get_height() >> 1) - 1
	_assert_result("turn surface core width is 104px", _max_horizontal_run(_image("ts"), turn_tangent_row) == ROAD_CORE_PX, str(_max_horizontal_run(_image("ts"), turn_tangent_row)))
	_assert_result("turn combined visual width is 136px", _max_horizontal_run(_combined("ts", "tb"), turn_tangent_row) == ROAD_VISUAL_PX, str(_max_horizontal_run(_combined("ts", "tb"), turn_tangent_row)))


func _validate_asset_pair(surface_key: String, border_key: String, spec: Dictionary, module_id: String) -> void:
	var expected_size: Array = spec.get("canvas_px", []) as Array
	var surface: Image = _image(surface_key)
	var border: Image = _image(border_key)
	_assert_result("%s handoff dimensions exist" % module_id, expected_size.size() == 2, str(expected_size))
	_assert_result("%s surface reads" % module_id, not surface.is_empty())
	_assert_result("%s border reads" % module_id, not border.is_empty())
	if expected_size.size() != 2 or surface.is_empty() or border.is_empty():
		return
	var size: Vector2i = Vector2i(int(expected_size[0]), int(expected_size[1]))
	_assert_result("%s surface RGBA" % module_id, surface.get_format() == Image.FORMAT_RGBA8, str(surface.get_format()))
	_assert_result("%s border RGBA" % module_id, border.get_format() == Image.FORMAT_RGBA8, str(border.get_format()))
	_assert_result("%s surface dimensions match handoff" % module_id, surface.get_size() == size, "%s / %s" % [surface.get_size(), size])
	_assert_result("%s border dimensions match handoff" % module_id, border.get_size() == size, "%s / %s" % [border.get_size(), size])
	var pivot: Array = spec.get("pivot_px", []) as Array
	_assert_result("%s pivot metadata exists" % module_id, pivot.size() == 2, str(pivot))
	if pivot.size() == 2:
		_assert_result("%s pivot stays inside asset canvas" % module_id, _point_inside_size(Vector2(float(pivot[0]), float(pivot[1])), size), str(pivot))
	var sockets: Array = spec.get("sockets", []) as Array
	_assert_result("%s socket data exists" % module_id, sockets.size() == 2, str(sockets))
	for raw_socket: Variant in sockets:
		var socket: Dictionary = raw_socket as Dictionary
		var center: Array = socket.get("center_px", []) as Array
		_assert_result("%s socket %s has center" % [module_id, String(socket.get("id", ""))], center.size() == 2, str(center))
		if center.size() == 2:
			_assert_result("%s socket %s sits on surface alpha" % [module_id, String(socket.get("id", ""))], _socket_surface_open(surface, Vector2i(roundi(float(center[0])), roundi(float(center[1])))), str(center))
			_assert_result("%s socket %s has open border" % [module_id, String(socket.get("id", ""))], _socket_border_open(border, Vector2i(roundi(float(center[0])), roundi(float(center[1])))), str(center))


func _build_runtime_assembly() -> void:
	_assembled_surface = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	_assembled_border = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	_assembled_surface.fill(Color.TRANSPARENT)
	_assembled_border.fill(Color.TRANSPARENT)
	_placements.clear()
	var horizontal_length: int = 470
	var vertical_length: int = 240
	var turn: Dictionary = _derive_turn_placement("turn_r104_ne", TEST_TURN_WORLD_PIVOT, 0)
	var turn_sockets: Dictionary = turn.get("sockets", {}) as Dictionary
	var horizontal: Dictionary = _derive_parameterized_straight_placement(
		"straight_h", horizontal_length, 0, turn_sockets.get("north", Vector2.ZERO) as Vector2, "east"
	)
	var vertical: Dictionary = _derive_parameterized_straight_placement(
		"straight_v_rotated", vertical_length, 90, turn_sockets.get("east", Vector2.ZERO) as Vector2, "north"
	)
	var horizontal_surface: Image = _parameterize_horizontal(_image("hs"), horizontal_length)
	var horizontal_border: Image = _parameterize_horizontal(_image("hb"), horizontal_length)
	var vertical_surface: Image = _rotate_cw(_parameterize_horizontal(_image("hs"), vertical_length))
	var vertical_border: Image = _rotate_cw(_parameterize_horizontal(_image("hb"), vertical_length))
	_blit_alpha(_assembled_surface, horizontal_surface, horizontal.get("top_left", Vector2i.ZERO) as Vector2i)
	_blit_alpha(_assembled_border, horizontal_border, horizontal.get("top_left", Vector2i.ZERO) as Vector2i)
	_blit_alpha(_assembled_surface, _image("ts"), turn.get("top_left", Vector2i.ZERO) as Vector2i)
	_blit_alpha(_assembled_border, _image("tb"), turn.get("top_left", Vector2i.ZERO) as Vector2i)
	_blit_alpha(_assembled_surface, vertical_surface, vertical.get("top_left", Vector2i.ZERO) as Vector2i)
	_blit_alpha(_assembled_border, vertical_border, vertical.get("top_left", Vector2i.ZERO) as Vector2i)
	_placements.append(horizontal)
	_placements.append(turn)
	_placements.append(vertical)
	_assert_result("assembled surface border does not overlap", _alpha_overlap(_assembled_surface, _assembled_border) == 0, str(_alpha_overlap(_assembled_surface, _assembled_border)))


func _validate_socket_and_pivot_data() -> void:
	var horizontal: Dictionary = _placement("straight_h")
	var turn: Dictionary = _placement("turn_r104_ne")
	var vertical: Dictionary = _placement("straight_v_rotated")
	var h_to_turn_error: float = _socket_transform_error(horizontal, "east", turn, "north")
	var turn_to_v_error: float = _socket_transform_error(turn, "east", vertical, "north")
	_assert_result("straight_h to r104 socket transform error is zero", is_zero_approx(h_to_turn_error), "%.3fpx" % h_to_turn_error)
	_assert_result("r104 to rotated straight_v socket transform error is zero", is_zero_approx(turn_to_v_error), "%.3fpx" % turn_to_v_error)
	_assert_result("r104 world pivot uses the single test anchor", (turn.get("pivot", Vector2.ZERO) as Vector2).is_equal_approx(TEST_TURN_WORLD_PIVOT), str(turn.get("pivot", Vector2.ZERO)))
	_assert_result("assembled road centerline is continuous", _sample_centerline_is_opaque(), "straight_h -> r104 -> straight_v")
	_assert_result("horizontal parameterization preserves 16px seam pixels", _parameterized_seam_bands_match(_image("hs"), _parameterize_horizontal(_image("hs"), int((horizontal.get("source_size", Vector2i.ZERO) as Vector2i).x))), "470px surface")
	_assert_result("vertical parameterization preserves 16px seam pixels", _parameterized_seam_bands_match(_image("hb"), _parameterize_horizontal(_image("hb"), int((vertical.get("source_size", Vector2i.ZERO) as Vector2i).x))), "240px border before rotation")
	var negative_target: Vector2 = (turn.get("sockets", {}) as Dictionary).get("north", Vector2.ZERO) as Vector2
	var negative_horizontal: Dictionary = _derive_parameterized_straight_placement("negative_offset_probe", int((horizontal.get("source_size", Vector2i.ZERO) as Vector2i).x), 0, negative_target + Vector2(1.0, 0.0), "east")
	var negative_error: float = _socket_transform_error(negative_horizontal, "east", turn, "north")
	_assert_result("1px socket target perturbation is detected", is_equal_approx(negative_error, 1.0), "%.3fpx" % negative_error)


func _validate_rotation_data() -> void:
	_rotation_rows.clear()
	var turn_spec: Dictionary = ((_geometry_manifest.get("modules", {}) as Dictionary).get("turn_r104_ne", {}) as Dictionary)
	var pivot_values: Array = turn_spec.get("pivot_px", []) as Array
	var sockets: Array = turn_spec.get("sockets", []) as Array
	var local_pivot: Vector2 = Vector2(float(pivot_values[0]), float(pivot_values[1])) if pivot_values.size() == 2 else Vector2.ZERO
	var expected: Dictionary = {0: ["north", "east"], 90: ["east", "south"], 180: ["south", "west"], 270: ["west", "north"]}
	for degrees: int in [0, 90, 180, 270]:
		var rotated_surface: Image = _rotate_quarters(_image("ts"), degrees / 90)
		var directions: Array[String] = []
		var transformed_sockets: Array[Vector2] = []
		for raw_socket: Variant in sockets:
			var socket: Dictionary = raw_socket as Dictionary
			directions.append(_rotate_direction(String(socket.get("direction", "")), degrees))
			var center: Array = socket.get("center_px", []) as Array
			if center.size() == 2:
				transformed_sockets.append(local_pivot + _rotate_vector(Vector2(float(center[0]), float(center[1])) - local_pivot, degrees))
		_rotation_rows.append({"rotation_deg": degrees, "image_size": [rotated_surface.get_width(), rotated_surface.get_height()], "socket_directions": directions, "socket_centers_px": transformed_sockets})
		_assert_result("r104 rotation %d degrees image reads" % degrees, not rotated_surface.is_empty())
		_assert_result("r104 rotation %d degrees socket semantics" % degrees, directions == (expected[degrees] as Array), str(directions))
		_assert_result("r104 rotation %d degrees preserves pivot radius" % degrees, _rotated_socket_radius_matches(transformed_sockets, local_pivot, 104.0), str(transformed_sockets))
	_assert_result("r104 supports exactly four requested rotations", _rotation_rows.size() == 4, str(_rotation_rows.size()))


func _validate_runtime_scales() -> void:
	var turn: Dictionary = _placement("turn_r104_ne")
	var pivot: Vector2 = turn.get("pivot", Vector2.ZERO) as Vector2
	var top_left: Vector2 = Vector2(turn.get("top_left", Vector2i.ZERO) as Vector2i)
	var local_pivot: Vector2 = _module_pivot("turn_r104_ne")
	var expected_1536: Vector2 = pivot * REVIEW_SCALE_1536
	var expected_960: Vector2 = pivot * REVIEW_SCALE_960
	_assert_result("1536 runtime scale is 0.8", is_equal_approx(float(CANVAS_SIZE.x) * REVIEW_SCALE_1536, 1536.0) and is_equal_approx(float(CANVAS_SIZE.y) * REVIEW_SCALE_1536, 864.0))
	_assert_result("960 review scale is 0.5", is_equal_approx(float(CANVAS_SIZE.x) * REVIEW_SCALE_960, 960.0) and is_equal_approx(float(CANVAS_SIZE.y) * REVIEW_SCALE_960, 540.0))
	_assert_result("1536 derived core width is 83.2px", is_equal_approx(float(ROAD_CORE_PX) * REVIEW_SCALE_1536, 83.2), "%.2f" % (float(ROAD_CORE_PX) * REVIEW_SCALE_1536))
	_assert_result("1536 derived visual width is 108.8px", is_equal_approx(float(ROAD_VISUAL_PX) * REVIEW_SCALE_1536, 108.8), "%.2f" % (float(ROAD_VISUAL_PX) * REVIEW_SCALE_1536))
	_assert_result("1536 derived border width is 12.8px", is_equal_approx(float(ROAD_BORDER_PX) * REVIEW_SCALE_1536, 12.8), "%.2f" % (float(ROAD_BORDER_PX) * REVIEW_SCALE_1536))
	var transformed_1536: Vector2 = (top_left + local_pivot) * REVIEW_SCALE_1536
	var transformed_960: Vector2 = (top_left + local_pivot) * REVIEW_SCALE_960
	_assert_result("pivot scale transform has zero arithmetic error", transformed_1536.is_equal_approx(expected_1536) and transformed_960.is_equal_approx(expected_960), "%s / %s" % [transformed_1536, transformed_960])


func _export_review_outputs() -> void:
	var overview_1920: Image = _render_assembly(false)
	var debug_1920: Image = _render_assembly(true)
	var overview_1536: Image = overview_1920.duplicate() as Image
	overview_1536.resize(1536, 864, Image.INTERPOLATE_LANCZOS)
	var overview_960: Image = overview_1920.duplicate() as Image
	overview_960.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	var debug_1536: Image = debug_1920.duplicate() as Image
	debug_1536.resize(1536, 864, Image.INTERPOLATE_LANCZOS)
	var rotation_1536: Image = _render_rotation_gallery()
	rotation_1536.resize(1536, 864, Image.INTERPOLATE_LANCZOS)
	_assert_result("save overview 1536", overview_1536.save_png(_output_dir.path_join(OUTPUT_OVERVIEW_1536)) == OK, OUTPUT_OVERVIEW_1536)
	_assert_result("save overview 960", overview_960.save_png(_output_dir.path_join(OUTPUT_OVERVIEW_960)) == OK, OUTPUT_OVERVIEW_960)
	_assert_result("save debug overlay 1536", debug_1536.save_png(_output_dir.path_join(OUTPUT_DEBUG_1536)) == OK, OUTPUT_DEBUG_1536)
	_assert_result("save rotation debug 1536", rotation_1536.save_png(_output_dir.path_join(OUTPUT_ROTATION_1536)) == OK, OUTPUT_ROTATION_1536)
	_write_review()


func _render_assembly(show_debug: bool) -> Image:
	var image: Image = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(COLOR_BACKGROUND)
	_blit_alpha(image, _assembled_surface, Vector2i.ZERO)
	_blit_alpha(image, _assembled_border, Vector2i.ZERO)
	if show_debug:
		for placement: Dictionary in _placements:
			var top_left: Vector2i = placement.get("top_left", Vector2i.ZERO) as Vector2i
			var size: Vector2i = placement.get("size", Vector2i.ZERO) as Vector2i
			_draw_rect_outline(image, Rect2i(top_left, size), COLOR_MODULE_BOUNDARY, 2)
			_draw_marker(image, placement.get("origin", Vector2.ZERO) as Vector2, COLOR_ORIGIN, 7)
			_draw_marker(image, placement.get("pivot", Vector2.ZERO) as Vector2, COLOR_PIVOT, 9)
			var sockets: Dictionary = placement.get("sockets", {}) as Dictionary
			for socket_point: Variant in sockets.values():
				_draw_marker(image, socket_point as Vector2, COLOR_SOCKET, 7)
		var horizontal: Dictionary = _placement("straight_h")
		var turn: Dictionary = _placement("turn_r104_ne")
		var vertical: Dictionary = _placement("straight_v_rotated")
		var horizontal_sockets: Dictionary = horizontal.get("sockets", {}) as Dictionary
		var turn_sockets: Dictionary = turn.get("sockets", {}) as Dictionary
		var vertical_sockets: Dictionary = vertical.get("sockets", {}) as Dictionary
		_draw_line(image, horizontal_sockets.get("west", Vector2.ZERO) as Vector2, horizontal_sockets.get("east", Vector2.ZERO) as Vector2, COLOR_CENTERLINE, 2)
		var turn_pivot: Vector2 = turn.get("pivot", Vector2.ZERO) as Vector2
		var north_vector: Vector2 = (turn_sockets.get("north", Vector2.ZERO) as Vector2) - turn_pivot
		var east_vector: Vector2 = (turn_sockets.get("east", Vector2.ZERO) as Vector2) - turn_pivot
		_draw_arc(image, turn_pivot, north_vector.length(), north_vector.angle(), east_vector.angle(), COLOR_CENTERLINE, 2)
		_draw_line(image, vertical_sockets.get("north", Vector2.ZERO) as Vector2, vertical_sockets.get("south", Vector2.ZERO) as Vector2, COLOR_CENTERLINE, 2)
	return image


func _render_rotation_gallery() -> Image:
	var image: Image = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(COLOR_BACKGROUND)
	var positions: Dictionary = {0: Vector2i(240, 180), 90: Vector2i(760, 180), 180: Vector2i(240, 600), 270: Vector2i(760, 600)}
	for degrees: int in [0, 90, 180, 270]:
		var surface: Image = _rotate_quarters(_image("ts"), degrees / 90)
		var border: Image = _rotate_quarters(_image("tb"), degrees / 90)
		var position: Vector2i = positions[degrees] as Vector2i
		_blit_alpha(image, surface, position)
		_blit_alpha(image, border, position)
		_draw_rect_outline(image, Rect2i(position, surface.get_size()), COLOR_MODULE_BOUNDARY, 2)
		var pivot: Vector2 = Vector2(position) + Vector2(float(surface.get_width()) * 0.5, float(surface.get_height()) * 0.5)
		_draw_marker(image, pivot, COLOR_PIVOT, 10)
		var row: Dictionary = _rotation_row(degrees)
		var centers: Array = row.get("socket_centers_px", []) as Array
		for center: Variant in centers:
			_draw_marker(image, Vector2(position) + (center as Vector2), COLOR_SOCKET, 8)
	return image


func _parameterize_horizontal(source: Image, target_length: int) -> Image:
	var result: Image = Image.create(target_length, source.get_height(), false, Image.FORMAT_RGBA8)
	result.fill(Color.TRANSPARENT)
	for x: int in target_length:
		var source_x: int
		if x < SEAM_BAND_PX:
			source_x = x
		elif x >= target_length - SEAM_BAND_PX:
			source_x = source.get_width() - (target_length - x)
		else:
			source_x = source.get_width() >> 1
		for y: int in source.get_height():
			result.set_pixel(x, y, source.get_pixel(source_x, y))
	return result


func _rotate_cw(source: Image) -> Image:
	var result: Image = Image.create(source.get_height(), source.get_width(), false, Image.FORMAT_RGBA8)
	result.fill(Color.TRANSPARENT)
	for y: int in source.get_height():
		for x: int in source.get_width():
			result.set_pixel(source.get_height() - 1 - y, x, source.get_pixel(x, y))
	return result


func _rotate_quarters(source: Image, quarter_turns: int) -> Image:
	var result: Image = source.duplicate() as Image
	for ignored: int in posmod(quarter_turns, 4):
		result = _rotate_cw(result)
	return result


func _rotate_vector(vector: Vector2, degrees: int) -> Vector2:
	match posmod(degrees, 360):
		0:
			return vector
		90:
			return Vector2(-vector.y, vector.x)
		180:
			return -vector
		270:
			return Vector2(vector.y, -vector.x)
	return vector


func _rotate_direction(direction: String, degrees: int) -> String:
	var directions: Array[String] = ["north", "east", "south", "west"]
	var index: int = directions.find(direction)
	return directions[posmod(index + degrees / 90, directions.size())] if index >= 0 else "invalid"


func _module_spec(module_id: String) -> Dictionary:
	return ((_geometry_manifest.get("modules", {}) as Dictionary).get(module_id, {}) as Dictionary)


func _module_pivot(module_id: String) -> Vector2:
	var values: Array = _module_spec(module_id).get("pivot_px", []) as Array
	return Vector2(float(values[0]), float(values[1])) if values.size() == 2 else Vector2.ZERO


func _module_socket(module_id: String, socket_id: String) -> Vector2:
	for raw_socket: Variant in _module_spec(module_id).get("sockets", []) as Array:
		var socket: Dictionary = raw_socket as Dictionary
		if String(socket.get("id", "")) == socket_id:
			var values: Array = socket.get("center_px", []) as Array
			return Vector2(float(values[0]), float(values[1])) if values.size() == 2 else Vector2.ZERO
	return Vector2.ZERO


func _parameterized_straight_geometry(length: int) -> Dictionary:
	var source_canvas: Array = _module_spec("straight_h").get("canvas_px", []) as Array
	var source_height: int = int(source_canvas[1]) if source_canvas.size() == 2 else _image("hs").get_height()
	var source_pivot: Vector2 = _module_pivot("straight_h")
	var pivot: Vector2 = Vector2(float(length) * 0.5, source_pivot.y)
	return {
		"source_size": Vector2i(length, source_height),
		"pivot": pivot,
		"sockets": {"west": Vector2(0.0, source_pivot.y), "east": Vector2(float(length), source_pivot.y)}
	}


func _transform_local_socket(local_socket: Vector2, local_pivot: Vector2, world_pivot: Vector2, degrees: int) -> Vector2:
	return world_pivot + _rotate_vector(local_socket - local_pivot, degrees)


func _world_pivot_for_socket_target(local_socket: Vector2, local_pivot: Vector2, degrees: int, target: Vector2) -> Vector2:
	return target - _rotate_vector(local_socket - local_pivot, degrees)


func _derive_turn_placement(id: String, world_pivot: Vector2, degrees: int) -> Dictionary:
	var spec: Dictionary = _module_spec("turn_r104_ne")
	var canvas: Array = spec.get("canvas_px", []) as Array
	var source_size: Vector2i = Vector2i(int(canvas[0]), int(canvas[1]))
	var local_pivot: Vector2 = _module_pivot("turn_r104_ne")
	var rotated_size: Vector2i = source_size if degrees % 180 == 0 else Vector2i(source_size.y, source_size.x)
	var rotated_pivot: Vector2 = Vector2(float(rotated_size.x) * 0.5, float(rotated_size.y) * 0.5)
	var sockets: Dictionary = {}
	for raw_socket: Variant in spec.get("sockets", []) as Array:
		var socket: Dictionary = raw_socket as Dictionary
		var socket_id: String = String(socket.get("id", ""))
		sockets[_rotate_direction(String(socket.get("direction", socket_id)), degrees)] = _transform_local_socket(_module_socket("turn_r104_ne", socket_id), local_pivot, world_pivot, degrees)
	var top_left: Vector2 = world_pivot - rotated_pivot
	return {"id": id, "kind": "turn_r104_ne", "rotation_deg": degrees, "top_left": Vector2i(roundi(top_left.x), roundi(top_left.y)), "size": rotated_size, "origin": top_left, "pivot": world_pivot, "sockets": sockets, "local_pivot": local_pivot}


func _derive_parameterized_straight_placement(id: String, length: int, degrees: int, target_socket: Vector2, target_semantic: String) -> Dictionary:
	var geometry: Dictionary = _parameterized_straight_geometry(length)
	var local_pivot: Vector2 = geometry.get("pivot", Vector2.ZERO) as Vector2
	var local_sockets: Dictionary = geometry.get("sockets", {}) as Dictionary
	var source_socket_id: String = "east" if target_semantic == "east" else "west"
	if degrees == 90:
		source_socket_id = "west" if target_semantic == "north" else "east"
	var world_pivot: Vector2 = _world_pivot_for_socket_target(local_sockets.get(source_socket_id, Vector2.ZERO) as Vector2, local_pivot, degrees, target_socket)
	var source_size: Vector2i = geometry.get("source_size", Vector2i.ZERO) as Vector2i
	var rotated_size: Vector2i = source_size if degrees % 180 == 0 else Vector2i(source_size.y, source_size.x)
	var rotated_pivot: Vector2 = Vector2(float(rotated_size.x) * 0.5, float(rotated_size.y) * 0.5)
	var sockets: Dictionary = {}
	for source_id: String in local_sockets.keys():
		sockets[_rotate_direction(source_id, degrees)] = _transform_local_socket(local_sockets[source_id] as Vector2, local_pivot, world_pivot, degrees)
	var top_left: Vector2 = world_pivot - rotated_pivot
	return {"id": id, "kind": "straight_h" if degrees == 0 else "straight_h_rotated_%d" % degrees, "rotation_deg": degrees, "top_left": Vector2i(roundi(top_left.x), roundi(top_left.y)), "size": rotated_size, "origin": top_left, "pivot": world_pivot, "sockets": sockets, "local_pivot": local_pivot, "source_size": source_size}


func _socket_transform_error(first: Dictionary, first_socket_id: String, second: Dictionary, second_socket_id: String) -> float:
	var first_sockets: Dictionary = first.get("sockets", {}) as Dictionary
	var second_sockets: Dictionary = second.get("sockets", {}) as Dictionary
	return (first_sockets.get(first_socket_id, Vector2.INF) as Vector2).distance_to(second_sockets.get(second_socket_id, Vector2.INF) as Vector2)


func _parameterized_seam_bands_match(source: Image, parameterized: Image) -> bool:
	if parameterized.get_width() < SEAM_BAND_PX * 2 or source.get_height() != parameterized.get_height():
		return false
	for y: int in source.get_height():
		for x: int in SEAM_BAND_PX:
			if source.get_pixel(x, y) != parameterized.get_pixel(x, y):
				return false
			var target_x: int = parameterized.get_width() - SEAM_BAND_PX + x
			var source_x: int = source.get_width() - SEAM_BAND_PX + x
			if source.get_pixel(source_x, y) != parameterized.get_pixel(target_x, y):
				return false
	return true


func _rotated_socket_radius_matches(centers: Array[Vector2], pivot: Vector2, radius: float) -> bool:
	if centers.size() != 2:
		return false
	for center: Vector2 in centers:
		if not is_equal_approx(center.distance_to(pivot), radius):
			return false
	return true


func _sample_centerline_is_opaque() -> bool:
	var horizontal: Dictionary = _placement("straight_h")
	var turn: Dictionary = _placement("turn_r104_ne")
	var vertical: Dictionary = _placement("straight_v_rotated")
	var horizontal_sockets: Dictionary = horizontal.get("sockets", {}) as Dictionary
	var turn_sockets: Dictionary = turn.get("sockets", {}) as Dictionary
	var vertical_sockets: Dictionary = vertical.get("sockets", {}) as Dictionary
	if not _line_centerline_is_opaque(horizontal_sockets.get("west", Vector2.ZERO) as Vector2, horizontal_sockets.get("east", Vector2.ZERO) as Vector2):
		return false
	var turn_pivot: Vector2 = turn.get("pivot", Vector2.ZERO) as Vector2
	var north_vector: Vector2 = (turn_sockets.get("north", Vector2.ZERO) as Vector2) - turn_pivot
	var east_vector: Vector2 = (turn_sockets.get("east", Vector2.ZERO) as Vector2) - turn_pivot
	if not _arc_centerline_is_opaque(turn_pivot, north_vector.length(), north_vector.angle(), east_vector.angle()):
		return false
	return _line_centerline_is_opaque(vertical_sockets.get("north", Vector2.ZERO) as Vector2, vertical_sockets.get("south", Vector2.ZERO) as Vector2)


func _line_centerline_is_opaque(start: Vector2, end: Vector2) -> bool:
	var steps: int = maxi(1, ceili(start.distance_to(end)))
	for step: int in range(steps + 1):
		if not _surface_alpha_near(start.lerp(end, float(step) / float(steps))):
			return false
	return true


func _arc_centerline_is_opaque(center: Vector2, radius: float, start_angle: float, end_angle: float) -> bool:
	for step: int in range(33):
		var angle: float = lerpf(start_angle, end_angle, float(step) / 32.0)
		if not _surface_alpha_near(center + Vector2(cos(angle), sin(angle)) * radius):
			return false
	return true


func _image(key: String) -> Image:
	return _images.get(key, Image.new()) as Image


func _combined(surface_key: String, border_key: String) -> Image:
	var surface: Image = _image(surface_key)
	var border: Image = _image(border_key)
	var result: Image = Image.create(surface.get_width(), surface.get_height(), false, Image.FORMAT_RGBA8)
	result.fill(Color.TRANSPARENT)
	_blit_alpha(result, surface, Vector2i.ZERO)
	_blit_alpha(result, border, Vector2i.ZERO)
	return result


func _placement(id: String) -> Dictionary:
	for placement: Dictionary in _placements:
		if String(placement.get("id", "")) == id:
			return placement
	return {}


func _rotation_row(degrees: int) -> Dictionary:
	for row: Dictionary in _rotation_rows:
		if int(row.get("rotation_deg", -1)) == degrees:
			return row
	return {}


func _point_inside_size(point: Vector2, size: Vector2i) -> bool:
	return point.x >= 0.0 and point.y >= 0.0 and point.x <= float(size.x) and point.y <= float(size.y)


func _socket_surface_open(image: Image, point: Vector2i) -> bool:
	for offset_y: int in range(-1, 2):
		for offset_x: int in range(-1, 2):
			var sample_x: int = clampi(point.x + offset_x, 0, image.get_width() - 1)
			var sample_y: int = clampi(point.y + offset_y, 0, image.get_height() - 1)
			if image.get_pixel(sample_x, sample_y).a > 0.99:
				return true
	return false


func _socket_border_open(image: Image, point: Vector2i) -> bool:
	for offset_y: int in range(-1, 2):
		for offset_x: int in range(-1, 2):
			var sample_x: int = clampi(point.x + offset_x, 0, image.get_width() - 1)
			var sample_y: int = clampi(point.y + offset_y, 0, image.get_height() - 1)
			if image.get_pixel(sample_x, sample_y).a > 0.01:
				return false
	return true


func _surface_alpha_near(point: Vector2) -> bool:
	var center: Vector2i = Vector2i(roundi(point.x), roundi(point.y))
	return _socket_surface_open(_assembled_surface, center)


func _max_vertical_run(image: Image, x: int) -> int:
	var longest: int = 0
	var current: int = 0
	for y: int in image.get_height():
		if image.get_pixel(x, y).a > 0.99:
			current += 1
			longest = maxi(longest, current)
		else:
			current = 0
	return longest


func _max_horizontal_run(image: Image, y: int) -> int:
	var longest: int = 0
	var current: int = 0
	for x: int in image.get_width():
		if image.get_pixel(x, y).a > 0.99:
			current += 1
			longest = maxi(longest, current)
		else:
			current = 0
	return longest


func _alpha_overlap(first: Image, second: Image) -> int:
	if first.is_empty() or second.is_empty() or first.get_size() != second.get_size():
		return -1
	var count: int = 0
	for y: int in first.get_height():
		for x: int in first.get_width():
			if first.get_pixel(x, y).a > 0.0 and second.get_pixel(x, y).a > 0.0:
				count += 1
	return count


func _blit_alpha(destination: Image, source: Image, top_left: Vector2i) -> void:
	for y: int in source.get_height():
		var target_y: int = top_left.y + y
		if target_y < 0 or target_y >= destination.get_height():
			continue
		for x: int in source.get_width():
			var target_x: int = top_left.x + x
			if target_x < 0 or target_x >= destination.get_width():
				continue
			var pixel: Color = source.get_pixel(x, y)
			if pixel.a > 0.0:
				destination.set_pixel(target_x, target_y, pixel)


func _draw_rect_outline(image: Image, rect: Rect2i, color: Color, thickness: int) -> void:
	for offset: int in thickness:
		for x: int in range(rect.position.x, rect.end.x):
			_set_pixel_if_inside(image, Vector2i(x, rect.position.y + offset), color)
			_set_pixel_if_inside(image, Vector2i(x, rect.end.y - 1 - offset), color)
		for y: int in range(rect.position.y, rect.end.y):
			_set_pixel_if_inside(image, Vector2i(rect.position.x + offset, y), color)
			_set_pixel_if_inside(image, Vector2i(rect.end.x - 1 - offset, y), color)


func _draw_marker(image: Image, point: Vector2, color: Color, radius: int) -> void:
	var center: Vector2i = Vector2i(roundi(point.x), roundi(point.y))
	for offset: int in range(-radius, radius + 1):
		_set_pixel_if_inside(image, center + Vector2i(offset, 0), color)
		_set_pixel_if_inside(image, center + Vector2i(0, offset), color)


func _draw_line(image: Image, start: Vector2, end: Vector2, color: Color, thickness: int) -> void:
	var steps: int = maxi(1, ceili(start.distance_to(end)))
	for step: int in range(steps + 1):
		var point: Vector2 = start.lerp(end, float(step) / float(steps))
		for offset_x: int in range(-thickness, thickness + 1):
			for offset_y: int in range(-thickness, thickness + 1):
				_set_pixel_if_inside(image, Vector2i(roundi(point.x) + offset_x, roundi(point.y) + offset_y), color)


func _draw_arc(image: Image, center: Vector2, radius: float, start_angle: float, end_angle: float, color: Color, thickness: int) -> void:
	for step: int in range(81):
		var angle: float = lerpf(start_angle, end_angle, float(step) / 80.0)
		var point: Vector2 = center + Vector2(cos(angle), sin(angle)) * radius
		_draw_marker(image, point, color, thickness)


func _set_pixel_if_inside(image: Image, point: Vector2i, color: Color) -> void:
	if point.x >= 0 and point.x < image.get_width() and point.y >= 0 and point.y < image.get_height():
		image.set_pixelv(point, color)


func _write_review() -> void:
	var socket_error: float = 0.0
	var socket_negative_error: float = 0.0
	var horizontal: Dictionary = _placement("straight_h")
	var turn: Dictionary = _placement("turn_r104_ne")
	var vertical: Dictionary = _placement("straight_v_rotated")
	if not horizontal.is_empty() and not turn.is_empty() and not vertical.is_empty():
		socket_error = _socket_transform_error(horizontal, "east", turn, "north")
		var turn_north: Vector2 = ((turn.get("sockets", {}) as Dictionary).get("north", Vector2.ZERO) as Vector2)
		var probe: Dictionary = _derive_parameterized_straight_placement("review_negative_probe", int((horizontal.get("source_size", Vector2i.ZERO) as Vector2i).x), 0, turn_north + Vector2(1.0, 0.0), "east")
		socket_negative_error = _socket_transform_error(probe, "east", turn, "north")
	var text: String = """# Ch01 R4 104/136 道路 Godot 独立验证

状态：`production_wip`；`NOT FINAL ART / 非正式美术验收`；`NOT PLACEMENT MASK / 不是放置遮罩`。

## 输入与权威几何

- AssetKit manifest：`%s`
- Geometry handoff manifest：`%s`
- AssetKit 目录从 manifest 父目录派生；本验证脚本没有用户目录硬编码。
- `straight_h` 与 `turn_r104_ne` 的 pivot/socket/canvas 读取 handoff manifest；06.3 manifest 仅提供实际 PNG 文件与资源状态。

## 实际拼接

- `straight_h surface/border` 参数化为 470px 横段，首尾 16px seam band 逐像素复核。
- 世界变换只保留任意测试锚点 `turn_world_pivot=(720,400)`；turn top-left 由 `world_pivot - rotated_local_pivot` 推导。
- 每个 world socket 由 `world_pivot + rotate(local_socket - local_pivot, rotation)` 推导；横/竖直路 world pivot 由目标连接 socket 反推。
- `straight_v` 由真实 `straight_h` 按 90° 旋转复用，不新增资源；纵段长度 240px。
- 连接：straight_h east -> r104 north -> rotated straight_v north。
- 正向 socket transform error：`%.3fpx`；1px 负向连接扰动检测：`%.3fpx`。

## 缩放与旋转

- 旋转检查：0°、90°、180°、270°。
- 1536×864 按 0.8 缩放：core 83.2px、visual 108.8px、border 12.8px。
- 960×540 按 0.5 缩放；两种输出均从同一 1920×1080 组合图派生。

## 已知美术债务（只报告）

- 直路与 r104 接口的局部矩形拼接印象。
- 包边周期性高光/断续感。

这些债务已由用户裁决为不阻断本次功能验证；本技术 PASS 不代表正式视觉通过、资源晋级或 Demo 接入。
""" % [_assetkit_manifest_path, _geometry_manifest_path, socket_error, socket_negative_error]
	var file: FileAccess = FileAccess.open(_output_dir.path_join(OUTPUT_REVIEW), FileAccess.WRITE)
	var written: bool = file != null
	if written:
		file.store_string(text)
	_assert_result("write technical review", written, OUTPUT_REVIEW)


func _assert_result(name: String, passed: bool, detail: String = "") -> void:
	_results.append({"name": name, "pass": passed, "detail": detail})


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("pass", false)):
			return false
	return true


func _print_summary() -> void:
	var passed_count: int = 0
	for result: Dictionary in _results:
		var passed: bool = bool(result.get("pass", false))
		passed_count += 1 if passed else 0
		print("%s %s :: %s" % ["PASS" if passed else "FAIL", String(result.get("name", "")), String(result.get("detail", ""))])
	print("CH01_R4_104_ROAD_GODOT_VERIFY tests=%d pass=%d fail=%d" % [_results.size(), passed_count, _results.size() - passed_count])
	print("CH01_R4_104_ROAD_GODOT_VERIFY asset_status=production_wip known_visual_debt=REPORT_ONLY not_placement_mask=true")

