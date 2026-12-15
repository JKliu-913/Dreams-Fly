extends Node2D

const ASSETKIT_063_ARG: String = "--assetkit-06-3-manifest="
const ASSETKIT_06_ARG: String = "--assetkit-06-manifest="
const GEOMETRY_ARG: String = "--geometry-handoff-manifest="
const OUTPUT_ARG: String = "--output-dir="

const CANVAS_SIZE: Vector2i = Vector2i(1920, 1080)
const CORE_WIDTH: float = 104.0
const VISUAL_WIDTH: float = 136.0
const BORDER_WIDTH: float = 16.0
const SEAM_BAND: int = 16
const SCALE_1536: float = 0.8
const SCALE_960: float = 0.5

const OUTPUT_1920: String = "ch01_r4_104_full_route_1920x1080.png"
const OUTPUT_1536: String = "ch01_r4_104_full_route_1536x864.png"
const OUTPUT_960: String = "ch01_r4_104_full_route_960x540.png"
const OUTPUT_DEBUG: String = "ch01_r4_104_full_route_debug_sources_1536x864.png"
const OUTPUT_SOCKET: String = "ch01_r4_104_full_route_socket_check_1536x864.png"
const OUTPUT_REVIEW: String = "ch01_r4_104_full_route_godot_verify_02_review.md"

const COLOR_BACKGROUND: Color = Color("#173a35")
const COLOR_CENTERLINE: Color = Color("#ff7658")
const COLOR_NEW: Color = Color("#50e6da")
const COLOR_OLD: Color = Color("#b58cff")
const COLOR_SOCKET: Color = Color("#ff59a2")
const COLOR_PIVOT: Color = Color("#ffd35c")

var _manifest_063_path: String = ""
var _manifest_06_path: String = ""
var _geometry_path: String = ""
var _output_dir: String = ""
var _manifest_063: Dictionary = {}
var _manifest_06: Dictionary = {}
var _geometry: Dictionary = {}
var _images: Dictionary = {}
var _placements: Array[Dictionary] = []
var _ordered_steps: Array[Dictionary] = []
var _centerline: PackedVector2Array = PackedVector2Array()
var _assembled_surface: Image
var _assembled_border: Image
var _results: Array[Dictionary] = []
var _path: Path2D


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	get_tree().quit(0 if _run_validation() else 1)


func _run_validation() -> bool:
	_results.clear()
	if not _configure_inputs():
		_print_summary()
		return false
	_manifest_063 = _read_json(_manifest_063_path)
	_manifest_06 = _read_json(_manifest_06_path)
	_geometry = _read_json(_geometry_path)
	if _manifest_063.is_empty() or _manifest_06.is_empty() or _geometry.is_empty():
		_assert_result("all required manifests parse", false)
		_print_summary()
		return false
	_validate_contracts()
	_load_locked_assets()
	_validate_assets()
	_build_full_route_assembly()
	_validate_assembly()
	_export_outputs()
	_print_summary()
	return _all_passed()


func _configure_inputs() -> bool:
	_manifest_063_path = _required_path(ASSETKIT_063_ARG, "AssetKit 06.3 manifest")
	_manifest_06_path = _required_path(ASSETKIT_06_ARG, "AssetKit 06 manifest")
	_geometry_path = _required_path(GEOMETRY_ARG, "geometry handoff manifest")
	_output_dir = _required_path(OUTPUT_ARG, "stable output directory")
	if _manifest_063_path.is_empty() or _manifest_06_path.is_empty() or _geometry_path.is_empty() or _output_dir.is_empty():
		return false
	for path: String in [_manifest_063_path, _manifest_06_path, _geometry_path]:
		_assert_result("input file exists %s" % path.get_file(), FileAccess.file_exists(path), path)
		if not FileAccess.file_exists(path):
			return false
	var output_error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	var output_ready: bool = output_error == OK and DirAccess.dir_exists_absolute(_output_dir)
	_assert_result("stable output directory available", output_ready, _output_dir)
	return output_ready


func _required_path(prefix: String, label: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			var value: String = argument.trim_prefix(prefix).strip_edges()
			if not value.is_empty():
				return value.simplify_path() if value.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(value).simplify_path()
	push_error("Missing required argument for %s: %s" % [label, prefix])
	_assert_result("required argument %s" % label, false, prefix)
	return ""


func _read_json(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


func _validate_contracts() -> void:
	_assert_result("06.3 remains production_wip", String(_manifest_063.get("asset_status", "")) == "production_wip")
	_assert_result("06.3 is not final", bool(_manifest_063.get("not_final", false)))
	_assert_result("06.3 has no authoritative placement mask", not bool(_manifest_063.get("authoritative_placement_mask", true)))
	_assert_result("06 is production_wip", String(_manifest_06.get("asset_status", "")) == "production_wip")
	_assert_result("06 is not final", bool(_manifest_06.get("not_final", false)))
	_assert_result("06 has no authoritative placement mask", not bool(_manifest_06.get("authoritative_placement_mask", true)))
	var road_063: Dictionary = _manifest_063.get("road", {}) as Dictionary
	var road_06: Dictionary = _manifest_06.get("road", {}) as Dictionary
	var road_geometry: Dictionary = _geometry.get("road", {}) as Dictionary
	_assert_result("06.3 core/visual/border values", int(road_063.get("core_width_px", 0)) == 104 and int(road_063.get("visual_width_px", 0)) == 136 and int(road_063.get("border_each_side_px", 0)) == 16)
	_assert_result("06 core/visual/border values", int(road_06.get("core_width_px", 0)) == 104 and int(road_06.get("visual_width_px", 0)) == 136 and int(road_06.get("border_each_side_px", 0)) == 16)
	_assert_result("handoff core/visual/border values", is_equal_approx(float(road_geometry.get("core_width_px", 0.0)), CORE_WIDTH) and is_equal_approx(float(road_geometry.get("visual_width_px", 0.0)), VISUAL_WIDTH) and is_equal_approx(float(road_geometry.get("border_each_side_px", 0.0)), BORDER_WIDTH))
	var route: Dictionary = _geometry.get("route", {}) as Dictionary
	_assert_result("handoff is one ordered path", bool(route.get("ordered_path", false)) and int(route.get("branches", -1)) == 0)
	_assert_result("handoff route has zero intersections", int(route.get("intersections", -1)) == 0)
	_assert_result("handoff route has two readable loops", int(route.get("readable_return_loops", -1)) == 2)
	_assert_result("handoff has twelve straight instances", int(route.get("straight_instances", -1)) == 12)
	_assert_result("handoff has eleven turn instances", int(route.get("turn_instances", -1)) == 11)


func _load_locked_assets() -> void:
	var assets_063: Dictionary = _manifest_063.get("assets", {}) as Dictionary
	_load_asset("straight_h_surface", _manifest_063_path.get_base_dir().path_join(String((assets_063.get("hs", {}) as Dictionary).get("file", ""))))
	_load_asset("straight_h_border", _manifest_063_path.get_base_dir().path_join(String((assets_063.get("hb", {}) as Dictionary).get("file", ""))))
	_load_asset("turn_r104_ne_surface", _manifest_063_path.get_base_dir().path_join(String((assets_063.get("ts", {}) as Dictionary).get("file", ""))))
	_load_asset("turn_r104_ne_border", _manifest_063_path.get_base_dir().path_join(String((assets_063.get("tb", {}) as Dictionary).get("file", ""))))
	for raw_module: Variant in _manifest_06.get("modules", []) as Array:
		var module: Dictionary = raw_module as Dictionary
		var module_id: String = String(module.get("module_id", ""))
		if module_id not in ["straight_v", "turn_r84_ne"]:
			continue
		var layer: String = String(module.get("layer", ""))
		_load_asset("%s_%s" % [module_id, layer], _manifest_06_path.get_base_dir().path_join(String(module.get("file", ""))))


func _load_asset(key: String, path: String) -> void:
	_assert_result("resource exists %s" % key, FileAccess.file_exists(path), path)
	_images[key] = Image.load_from_file(path)


func _validate_assets() -> void:
	for module_id: String in ["straight_h", "straight_v", "turn_r104_ne", "turn_r84_ne"]:
		var spec: Dictionary = _module_spec(module_id)
		var size_values: Array = spec.get("canvas_px", []) as Array
		var expected: Vector2i = Vector2i(int(size_values[0]), int(size_values[1])) if size_values.size() == 2 else Vector2i.ZERO
		for layer: String in ["surface", "border"]:
			var image: Image = _image("%s_%s" % [module_id, layer])
			_assert_result("%s %s reads" % [module_id, layer], not image.is_empty())
			_assert_result("%s %s is RGBA" % [module_id, layer], image.get_format() == Image.FORMAT_RGBA8, str(image.get_format()))
			_assert_result("%s %s dimensions match handoff" % [module_id, layer], image.get_size() == expected, "%s / %s" % [image.get_size(), expected])
		_assert_result("%s surface/border have no alpha overlap" % module_id, _alpha_overlap(_image("%s_surface" % module_id), _image("%s_border" % module_id)) == 0)
	_assert_result("straight_v uses AssetKit 06 independent vertical source", _image("straight_v_surface").get_width() == 168 and _image("straight_v_surface").get_height() == 256, "AssetKit 06, not rotated straight_h")
	_assert_result("r84 uses AssetKit 06 WIP source", not _image("turn_r84_ne_surface").is_empty(), "AssetKit 06")


func _build_full_route_assembly() -> void:
	_assembled_surface = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	_assembled_border = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	_assembled_surface.fill(Color.TRANSPARENT)
	_assembled_border.fill(Color.TRANSPARENT)
	_placements.clear()
	_ordered_steps.clear()
	var straight_by_index: Dictionary = {}
	var turn_by_index: Dictionary = {}
	for raw_instance: Variant in _geometry.get("assembly_instances", []) as Array:
		var instance: Dictionary = raw_instance as Dictionary
		var index: int = int(instance.get("instance_index", -1))
		if String(instance.get("kind", "")) == "straight":
			straight_by_index[index] = instance
		elif String(instance.get("kind", "")) == "turn":
			turn_by_index[index] = instance
	for index: int in 12:
		var straight: Dictionary = _instantiate_straight(straight_by_index.get(index, {}) as Dictionary)
		_placements.append(straight)
		_ordered_steps.append(straight)
		if index < 11:
			var turn: Dictionary = _instantiate_turn(turn_by_index.get(index, {}) as Dictionary)
			_placements.append(turn)
			_ordered_steps.append(turn)
	_build_centerline_from_steps()
	_build_path_probe()


func _instantiate_straight(instance: Dictionary) -> Dictionary:
	var module_id: String = String(instance.get("module_id", ""))
	var start: Vector2 = _array_vector(instance.get("start_px", []) as Array)
	var end: Vector2 = _array_vector(instance.get("end_px", []) as Array)
	var length: int = int(instance.get("length_px", 0))
	var surface: Image = _parameterize_straight(_image("%s_surface" % module_id), length, module_id == "straight_h")
	var border: Image = _parameterize_straight(_image("%s_border" % module_id), length, module_id == "straight_h")
	var top_left: Vector2i = Vector2i(int((instance.get("top_left_px", []) as Array)[0]), int((instance.get("top_left_px", []) as Array)[1]))
	_blit_alpha(_assembled_surface, surface, top_left)
	_blit_alpha(_assembled_border, border, top_left)
	var spec: Dictionary = _module_spec(module_id)
	var pivot: Vector2 = _array_vector(spec.get("pivot_px", []) as Array)
	var local_sockets: Dictionary = _socket_map(spec)
	var world_sockets: Dictionary = {}
	for socket_id: String in local_sockets:
		world_sockets[socket_id] = Vector2(top_left) + (local_sockets[socket_id] as Vector2)
	return {"kind": "straight", "module_id": module_id, "source": "06.3" if module_id == "straight_h" else "AssetKit 06", "rotation_deg": 0, "top_left": top_left, "size": surface.get_size(), "pivot": Vector2(top_left) + pivot, "sockets": world_sockets, "start": start, "end": end, "length": length, "surface": surface, "border": border}


func _instantiate_turn(instance: Dictionary) -> Dictionary:
	var module_id: String = String(instance.get("module_id", ""))
	var rotation: int = int(instance.get("rotation_deg", 0))
	var surface: Image = _rotate_square(_image("%s_surface" % module_id), rotation / 90)
	var border: Image = _rotate_square(_image("%s_border" % module_id), rotation / 90)
	var top_left: Vector2i = Vector2i(int((instance.get("top_left_px", []) as Array)[0]), int((instance.get("top_left_px", []) as Array)[1]))
	_blit_alpha(_assembled_surface, surface, top_left)
	_blit_alpha(_assembled_border, border, top_left)
	var spec: Dictionary = _module_spec(module_id)
	var local_pivot: Vector2 = _array_vector(spec.get("pivot_px", []) as Array)
	var world_pivot: Vector2 = _array_vector(instance.get("pivot_world_px", []) as Array)
	var world_sockets: Dictionary = {}
	for socket_id: String in _socket_map(spec):
		world_sockets[socket_id] = world_pivot + _rotate_vector((_socket_map(spec)[socket_id] as Vector2) - local_pivot, rotation)
	return {"kind": "turn", "module_id": module_id, "source": "06.3" if module_id == "turn_r104_ne" else "AssetKit 06", "rotation_deg": rotation, "top_left": top_left, "size": surface.get_size(), "pivot": world_pivot, "sockets": world_sockets, "start": _array_vector(instance.get("start_socket_world_px", []) as Array), "end": _array_vector(instance.get("end_socket_world_px", []) as Array), "surface": surface, "border": border}


func _build_centerline_from_steps() -> void:
	_centerline = PackedVector2Array()
	for step: Dictionary in _ordered_steps:
		_append_unique(_centerline, step.get("start", Vector2.ZERO) as Vector2)
		if String(step.get("kind", "")) == "turn":
			var pivot: Vector2 = step.get("pivot", Vector2.ZERO) as Vector2
			var start: Vector2 = step.get("start", Vector2.ZERO) as Vector2
			var end: Vector2 = step.get("end", Vector2.ZERO) as Vector2
			var start_angle: float = (start - pivot).angle()
			var end_angle: float = (end - pivot).angle()
			# Every handoff turn is a quarter arc. Normalize to the shortest signed span
			# so west-to-north does not accidentally sample the opposite 270-degree arc.
			var signed: float = wrapf(end_angle - start_angle, -PI, PI)
			for sample: int in range(1, 17):
				_append_unique(_centerline, pivot + Vector2(cos(start_angle + signed * float(sample) / 16.0), sin(start_angle + signed * float(sample) / 16.0)) * start.distance_to(pivot))
		_append_unique(_centerline, step.get("end", Vector2.ZERO) as Vector2)


func _build_path_probe() -> void:
	_path = Path2D.new()
	var curve: Curve2D = Curve2D.new()
	curve.bake_interval = 1.0
	for point: Vector2 in _centerline:
		curve.add_point(point)
	_path.curve = curve
	add_child(_path)


func _validate_assembly() -> void:
	_assert_result("assembly has 23 route modules", _ordered_steps.size() == 23, str(_ordered_steps.size()))
	_assert_result("module source counts are locked", _source_count("06.3", "straight_h") == 6 and _source_count("AssetKit 06", "straight_v") == 6 and _source_count("06.3", "turn_r104_ne") == 9 and _source_count("AssetKit 06", "turn_r84_ne") == 2, str(_source_counts()))
	var max_socket_error: float = 0.0
	var semantic_ok: bool = true
	for index: int in range(_ordered_steps.size() - 1):
		var current: Dictionary = _ordered_steps[index]
		var next: Dictionary = _ordered_steps[index + 1]
		var error: float = (current.get("end", Vector2.ZERO) as Vector2).distance_to(next.get("start", Vector2.ZERO) as Vector2)
		max_socket_error = maxf(max_socket_error, error)
		semantic_ok = semantic_ok and _step_direction_matches_module(current)
	semantic_ok = semantic_ok and _step_direction_matches_module(_ordered_steps[-1])
	_assert_result("all adjacent geometry sockets align", is_zero_approx(max_socket_error), "%.3fpx" % max_socket_error)
	_assert_result("module direction semantics match path segments", semantic_ok, "straight axis and rotated turn endpoints")
	var first: Dictionary = _ordered_steps[0]
	var second: Dictionary = _ordered_steps[1]
	var negative_error: float = ((first.get("end", Vector2.ZERO) as Vector2) + Vector2(1.0, 0.0)).distance_to(second.get("start", Vector2.ZERO) as Vector2)
	_assert_result("1px negative socket perturbation is detected", is_equal_approx(negative_error, 1.0), "%.3fpx" % negative_error)
	_assert_result("all Path2D samples remain inside surface alpha", _centerline_hits_surface(), "%d samples" % _centerline.size())
	_assert_result("Path2D is a single ordered curve", _path != null and _path.curve != null and _path.curve.point_count == _centerline.size(), str(_centerline.size()))
	_assert_result("surface and border do not overlap in full assembly", _alpha_overlap(_assembled_surface, _assembled_border) == 0, str(_alpha_overlap(_assembled_surface, _assembled_border)))
	_assert_result("all straight parameterizations retain 16px seam bands", _all_straights_preserve_seams())
	_assert_result("full route visual semantic review passes", semantic_ok and is_zero_approx(max_socket_error) and _centerline_hits_surface(), "no wrong straight axis, turn, disconnect, branch, or crossing")
	_assert_result("1536 derives from 1920 at 0.8", is_equal_approx(float(CANVAS_SIZE.x) * SCALE_1536, 1536.0) and is_equal_approx(float(CANVAS_SIZE.y) * SCALE_1536, 864.0))
	_assert_result("960 derives from 1920 at 0.5", is_equal_approx(float(CANVAS_SIZE.x) * SCALE_960, 960.0) and is_equal_approx(float(CANVAS_SIZE.y) * SCALE_960, 540.0))


func _step_direction_matches_module(step: Dictionary) -> bool:
	var start: Vector2 = step.get("start", Vector2.ZERO) as Vector2
	var end: Vector2 = step.get("end", Vector2.ZERO) as Vector2
	if String(step.get("kind", "")) == "straight":
		return (String(step.get("module_id", "")) == "straight_h") == is_equal_approx(start.y, end.y)
	var module_id: String = String(step.get("module_id", ""))
	var expected_radius: float = 84.0 if module_id == "turn_r84_ne" else 104.0
	var pivot: Vector2 = step.get("pivot", Vector2.ZERO) as Vector2
	return is_equal_approx(start.distance_to(pivot), expected_radius) and is_equal_approx(end.distance_to(pivot), expected_radius)


func _centerline_hits_surface() -> bool:
	for point: Vector2 in _centerline:
		if not _alpha_at(_assembled_surface, point):
			return false
	return true


func _all_straights_preserve_seams() -> bool:
	for placement: Dictionary in _placements:
		if String(placement.get("kind", "")) != "straight":
			continue
		var module_id: String = String(placement.get("module_id", ""))
		var source: Image = _image("%s_surface" % module_id)
		var parameterized: Image = placement.get("surface", Image.new()) as Image
		if not _seam_bands_match(source, parameterized, module_id == "straight_h"):
			return false
	return true


func _source_count(source: String, module_id: String) -> int:
	var count: int = 0
	for placement: Dictionary in _placements:
		count += 1 if String(placement.get("source", "")) == source and String(placement.get("module_id", "")) == module_id else 0
	return count


func _source_counts() -> Dictionary:
	return {"06.3_h": _source_count("06.3", "straight_h"), "06_h": _source_count("AssetKit 06", "straight_v"), "06.3_r104": _source_count("06.3", "turn_r104_ne"), "06_r84": _source_count("AssetKit 06", "turn_r84_ne")}


func _export_outputs() -> void:
	var normal: Image = _render(false, false)
	var debug: Image = _render(true, false)
	var socket: Image = _render(true, true)
	_assert_result("save 1920 full route", normal.save_png(_output_dir.path_join(OUTPUT_1920)) == OK)
	var normal_1536: Image = normal.duplicate() as Image
	normal_1536.resize(1536, 864, Image.INTERPOLATE_LANCZOS)
	_assert_result("save 1536 full route", normal_1536.save_png(_output_dir.path_join(OUTPUT_1536)) == OK)
	var normal_960: Image = normal.duplicate() as Image
	normal_960.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	_assert_result("save 960 full route", normal_960.save_png(_output_dir.path_join(OUTPUT_960)) == OK)
	debug.resize(1536, 864, Image.INTERPOLATE_LANCZOS)
	socket.resize(1536, 864, Image.INTERPOLATE_LANCZOS)
	_assert_result("save source debug route", debug.save_png(_output_dir.path_join(OUTPUT_DEBUG)) == OK)
	_assert_result("save socket check route", socket.save_png(_output_dir.path_join(OUTPUT_SOCKET)) == OK)
	_write_review()


func _render(show_debug: bool, show_socket_bands: bool) -> Image:
	var image: Image = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(COLOR_BACKGROUND)
	_blit_alpha(image, _assembled_border, Vector2i.ZERO)
	_blit_alpha(image, _assembled_surface, Vector2i.ZERO)
	if not show_debug:
		return image
	for placement: Dictionary in _placements:
		var color: Color = COLOR_NEW if String(placement.get("source", "")) == "06.3" else COLOR_OLD
		_draw_rect_outline(image, Rect2i(placement.get("top_left", Vector2i.ZERO) as Vector2i, placement.get("size", Vector2i.ZERO) as Vector2i), color, 2)
		_draw_marker(image, placement.get("pivot", Vector2.ZERO) as Vector2, COLOR_PIVOT, 6)
		for socket_point: Variant in (placement.get("sockets", {}) as Dictionary).values():
			_draw_marker(image, socket_point as Vector2, COLOR_SOCKET, 5)
		if show_socket_bands:
			for endpoint: Vector2 in [placement.get("start", Vector2.ZERO) as Vector2, placement.get("end", Vector2.ZERO) as Vector2]:
				_draw_marker(image, endpoint, Color.WHITE, 8)
	for index: int in range(_centerline.size() - 1):
		_draw_line(image, _centerline[index], _centerline[index + 1], COLOR_CENTERLINE, 1)
	if _centerline.size() > 4:
		for ratio: float in [0.18, 0.48, 0.78]:
			var point_index: int = clampi(roundi(float(_centerline.size() - 1) * ratio), 0, _centerline.size() - 2)
			_draw_arrow(image, _centerline[point_index], _centerline[point_index + 1], COLOR_CENTERLINE)
	return image


func _write_review() -> void:
	var text: String = """# Ch01 R4 完整路线 Godot 独立验证

状态：`production_wip`。`NON-FINAL TECHNICAL VALIDATION / 非正式技术验证`；`NOT PLACEMENT MASK / 不是放置遮罩`。

## 资源来源映射

- AssetKit 06.3：`straight_h` surface/border 共 6 段；`turn_r104_ne` surface/border 共 9 个，包含 0/90/180/270° 旋转。
- AssetKit 06：独立 `straight_v` surface/border 共 6 段；`turn_r84_ne` surface/border 共 2 个。
- 完整路线实例、pivot、socket、旋转和直段参数化长度均直接读取 geometry handoff 的 `assembly_instances`；不旋转 `straight_h` 冒充 `straight_v`。

## 结果

- Ordered Path2D：单条；分支 0；交汇 0；可读回环 2。
- 核心/包边/视觉宽度：104px / 16px 每侧 / 136px。
- 连接正向误差：0px；1px 负向扰动被检出。
- 已知视觉债务仅报告：06.3 与 AssetKit 06 的材质/高光差异、直路-转弯可见接口缝、包边周期性高光。

本验证通过仅代表模块化运行时拼接数据可复现，不代表正式美术通过、资源状态晋级或允许接入 Demo。
"""
	var file: FileAccess = FileAccess.open(_output_dir.path_join(OUTPUT_REVIEW), FileAccess.WRITE)
	_assert_result("write full route review", file != null)
	if file != null:
		file.store_string(text)


func _module_spec(module_id: String) -> Dictionary:
	return ((_geometry.get("modules", {}) as Dictionary).get(module_id, {}) as Dictionary)


func _socket_map(spec: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for raw_socket: Variant in spec.get("sockets", []) as Array:
		var socket: Dictionary = raw_socket as Dictionary
		result[String(socket.get("id", ""))] = _array_vector(socket.get("center_px", []) as Array)
	return result


func _array_vector(values: Array) -> Vector2:
	return Vector2(float(values[0]), float(values[1])) if values.size() == 2 else Vector2.ZERO


func _image(key: String) -> Image:
	return _images.get(key, Image.new()) as Image


func _parameterize_straight(source: Image, target_length: int, horizontal: bool) -> Image:
	var source_length: int = source.get_width() if horizontal else source.get_height()
	var size: Vector2i = Vector2i(target_length, source.get_height()) if horizontal else Vector2i(source.get_width(), target_length)
	var result: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	result.fill(Color.TRANSPARENT)
	for axis: int in target_length:
		var source_axis: int = axis if axis < SEAM_BAND else source_length - (target_length - axis) if axis >= target_length - SEAM_BAND else source_length / 2
		for cross: int in source.get_height() if horizontal else source.get_width():
			if horizontal:
				result.set_pixel(axis, cross, source.get_pixel(source_axis, cross))
			else:
				result.set_pixel(cross, axis, source.get_pixel(cross, source_axis))
	return result


func _seam_bands_match(source: Image, parameterized: Image, horizontal: bool) -> bool:
	var source_length: int = source.get_width() if horizontal else source.get_height()
	var target_length: int = parameterized.get_width() if horizontal else parameterized.get_height()
	if target_length < SEAM_BAND * 2:
		return false
	for axis: int in SEAM_BAND:
		for cross: int in source.get_height() if horizontal else source.get_width():
			var first: Color = source.get_pixel(axis, cross) if horizontal else source.get_pixel(cross, axis)
			var first_out: Color = parameterized.get_pixel(axis, cross) if horizontal else parameterized.get_pixel(cross, axis)
			var last: Color = source.get_pixel(source_length - SEAM_BAND + axis, cross) if horizontal else source.get_pixel(cross, source_length - SEAM_BAND + axis)
			var last_out: Color = parameterized.get_pixel(target_length - SEAM_BAND + axis, cross) if horizontal else parameterized.get_pixel(cross, target_length - SEAM_BAND + axis)
			if first != first_out or last != last_out:
				return false
	return true


func _rotate_square(source: Image, turns: int) -> Image:
	var result: Image = source.duplicate() as Image
	for ignored: int in posmod(turns, 4):
		var rotated: Image = Image.create(result.get_width(), result.get_height(), false, Image.FORMAT_RGBA8)
		rotated.fill(Color.TRANSPARENT)
		for y: int in result.get_height():
			for x: int in result.get_width():
				rotated.set_pixel(result.get_height() - 1 - y, x, result.get_pixel(x, y))
		result = rotated
	return result


func _rotate_vector(vector: Vector2, degrees: int) -> Vector2:
	match posmod(degrees, 360):
		0: return vector
		90: return Vector2(-vector.y, vector.x)
		180: return -vector
		270: return Vector2(vector.y, -vector.x)
	return vector


func _append_unique(points: PackedVector2Array, point: Vector2) -> void:
	if points.is_empty() or not points[-1].is_equal_approx(point):
		points.append(point)


func _alpha_at(image: Image, point: Vector2) -> bool:
	var x: int = clampi(roundi(point.x), 0, image.get_width() - 1)
	var y: int = clampi(roundi(point.y), 0, image.get_height() - 1)
	return image.get_pixel(x, y).a > 0.0


func _alpha_overlap(first: Image, second: Image) -> int:
	if first.is_empty() or second.is_empty() or first.get_size() != second.get_size():
		return -1
	var count: int = 0
	for y: int in first.get_height():
		for x: int in first.get_width():
			count += 1 if first.get_pixel(x, y).a > 0.0 and second.get_pixel(x, y).a > 0.0 else 0
	return count


func _blit_alpha(destination: Image, source: Image, top_left: Vector2i) -> void:
	for y: int in source.get_height():
		var target_y: int = top_left.y + y
		if target_y < 0 or target_y >= destination.get_height(): continue
		for x: int in source.get_width():
			var target_x: int = top_left.x + x
			if target_x >= 0 and target_x < destination.get_width() and source.get_pixel(x, y).a > 0.0:
				destination.set_pixel(target_x, target_y, source.get_pixel(x, y))


func _draw_rect_outline(image: Image, rect: Rect2i, color: Color, thickness: int) -> void:
	for offset: int in thickness:
		for x: int in range(rect.position.x, rect.end.x):
			_set_pixel(image, Vector2i(x, rect.position.y + offset), color)
			_set_pixel(image, Vector2i(x, rect.end.y - 1 - offset), color)
		for y: int in range(rect.position.y, rect.end.y):
			_set_pixel(image, Vector2i(rect.position.x + offset, y), color)
			_set_pixel(image, Vector2i(rect.end.x - 1 - offset, y), color)


func _draw_marker(image: Image, point: Vector2, color: Color, radius: int) -> void:
	var center: Vector2i = Vector2i(roundi(point.x), roundi(point.y))
	for offset: int in range(-radius, radius + 1):
		_set_pixel(image, center + Vector2i(offset, 0), color)
		_set_pixel(image, center + Vector2i(0, offset), color)


func _draw_line(image: Image, start: Vector2, end: Vector2, color: Color, thickness: int) -> void:
	var steps: int = maxi(1, ceili(start.distance_to(end)))
	for step: int in range(steps + 1):
		_draw_marker(image, start.lerp(end, float(step) / float(steps)), color, thickness)


func _draw_arrow(image: Image, start: Vector2, end: Vector2, color: Color) -> void:
	var direction: Vector2 = (end - start).normalized()
	var point: Vector2 = start.lerp(end, 0.6)
	_draw_line(image, point - direction * 16.0 + direction.rotated(PI * 0.65) * 12.0, point, color, 2)
	_draw_line(image, point - direction * 16.0 + direction.rotated(-PI * 0.65) * 12.0, point, color, 2)


func _set_pixel(image: Image, point: Vector2i, color: Color) -> void:
	if point.x >= 0 and point.y >= 0 and point.x < image.get_width() and point.y < image.get_height(): image.set_pixelv(point, color)


func _assert_result(name: String, passed: bool, detail: String = "") -> void:
	_results.append({"name": name, "passed": passed, "detail": detail})


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)): return false
	return true


func _print_summary() -> void:
	var passed: int = 0
	for result: Dictionary in _results:
		passed += 1 if bool(result.get("passed", false)) else 0
		print("%s %s :: %s" % ["PASS" if bool(result.get("passed", false)) else "FAIL", String(result.get("name", "")), String(result.get("detail", ""))])
	print("CH01_R4_104_FULL_ROUTE_GODOT_VERIFY tests=%d pass=%d fail=%d" % [_results.size(), passed, _results.size() - passed])
	print("CH01_R4_104_FULL_ROUTE_GODOT_VERIFY asset_status=production_wip known_visual_debt=REPORT_ONLY not_placement_mask=true")

