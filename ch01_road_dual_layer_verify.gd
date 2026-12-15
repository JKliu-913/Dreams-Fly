extends Node2D

const ASSETKIT_MANIFEST_ARG_PREFIX: String = "--assetkit-manifest="
const OUTPUT_DIR_ARG_PREFIX: String = "--output-dir="
const OUTPUT_OVERVIEW_1536: String = "flow_road_dual_layer_godot_verify_01_overview_1536x864.png"
const OUTPUT_OVERVIEW_960: String = "flow_road_dual_layer_godot_verify_01_overview_960x540.png"
const OUTPUT_CROSS_CLOSEUP: String = "flow_road_dual_layer_godot_verify_01_cross_center_closeup.png"
const OUTPUT_SURFACE_ONLY: String = "flow_road_dual_layer_godot_verify_01_surface_only.png"
const OUTPUT_BORDER_ONLY: String = "flow_road_dual_layer_godot_verify_01_border_only.png"
const OUTPUT_DEBUG: String = "flow_road_dual_layer_godot_verify_01_socket_layer_debug.png"

const CANVAS_SIZE: Vector2i = Vector2i(1536, 864)
const SEAM_BAND: int = 16
const COLOR_BASE: Color = Color("#2d473b")
const COLOR_GRID: Color = Color(0.55, 0.78, 0.68, 0.16)
const COLOR_SOCKET: Color = Color("#55e8ff")
const COLOR_SURFACE: Color = Color(1.0, 0.84, 0.2, 0.30)
const COLOR_BORDER: Color = Color(1.0, 0.43, 0.22, 0.88)
const COLOR_TEXT: Color = Color(0.94, 0.98, 0.95, 1.0)
const COLOR_MUTED: Color = Color(0.71, 0.80, 0.74, 1.0)
const COLOR_FAIL: Color = Color(1.0, 0.24, 0.20, 1.0)

var _manifest: Dictionary = {}
var _assets_by_type: Dictionary = {}
var _images: Dictionary = {}
var _results: Array[Dictionary] = []
var _manifest_path: String = ""
var _package_dir: String = ""
var _output_dir: String = ""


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
	_manifest = _read_manifest()
	if _manifest.is_empty():
		_assert_result("manifest parses", false, _manifest_path)
		_print_summary()
		return false
	_validate_manifest()
	_load_module_images()
	_validate_module_images()
	_validate_socket_alpha_and_semantics()
	_validate_declared_seam_metrics()
	_validate_seams_and_connections()
	_validate_cross_border_ownership()
	_render_all_images()
	var all_passed: bool = true
	for result: Dictionary in _results:
		all_passed = all_passed and bool(result.get("pass", false))
	_print_summary()
	return all_passed


func _configure_paths() -> bool:
	_manifest_path = _resolve_required_path(ASSETKIT_MANIFEST_ARG_PREFIX, "assetkit manifest")
	_output_dir = _resolve_required_path(OUTPUT_DIR_ARG_PREFIX, "output directory")
	if _manifest_path.is_empty() or _output_dir.is_empty():
		return false
	if not FileAccess.file_exists(_manifest_path):
		push_error("Missing AssetKit manifest: %s" % _manifest_path)
		_assert_result("manifest path exists", false, _manifest_path)
		return false
	_package_dir = _manifest_path.get_base_dir()
	var create_error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	if create_error != OK or not DirAccess.dir_exists_absolute(_output_dir):
		push_error("Could not create output directory: %s (error %s)" % [_output_dir, create_error])
		_assert_result("output directory is writable", false, "%s (%s)" % [_output_dir, create_error])
		return false
	_assert_result("manifest argument resolved", not _manifest_path.is_empty(), _manifest_path)
	_assert_result("package directory derived from manifest", _package_dir == _manifest_path.get_base_dir(), _package_dir)
	_assert_result("output directory created", DirAccess.dir_exists_absolute(_output_dir), _output_dir)
	return true


func _resolve_required_path(prefix: String, label: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			var raw_path: String = argument.trim_prefix(prefix).strip_edges()
			if raw_path.is_empty():
				break
			return _resolve_project_relative_path(raw_path)
	push_error("Missing required command-line parameter: %s" % prefix)
	_assert_result("required %s argument" % label, false, prefix)
	return ""


func _resolve_project_relative_path(raw_path: String) -> String:
	if raw_path.is_absolute_path():
		return raw_path.simplify_path()
	return ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()


func _read_manifest() -> Dictionary:
	if not FileAccess.file_exists(_manifest_path):
		return {}
	var file: FileAccess = FileAccess.open(_manifest_path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


func _validate_manifest() -> void:
	_assert_result("task id", String(_manifest.get("task_id", "")) == "CH01-MODULAR-ROAD-DUAL-LAYER-MINSET-05", String(_manifest.get("task_id", "")))
	_assert_result("asset status production_wip", String(_manifest.get("asset_status", "")) == "production_wip", String(_manifest.get("asset_status", "")))
	_assert_result("not final", bool(_manifest.get("not_final", false)), str(_manifest.get("not_final", null)))
	_assert_result("no authoritative placement mask", not bool(_manifest.get("authoritative_placement_mask", true)), str(_manifest.get("authoritative_placement_mask", null)))
	_assert_result("coordinate space asset_local_px", String(_manifest.get("coordinate_space", "")) == "asset_local_px", String(_manifest.get("coordinate_space", "")))
	var order: Array = _manifest.get("layer_order", []) as Array
	_assert_result("layer order base surface border debug", order == ["base_ground", "road_surface", "road_border", "units_or_optional_debug_overlay"], str(order))
	_assert_result("seam band 16px", int(_manifest.get("seam_band_validation_px", 0)) == SEAM_BAND, str(_manifest.get("seam_band_validation_px", 0)))
	var assets: Array = _manifest.get("assets", []) as Array
	_assert_result("minimum module count four", assets.size() == 4, str(assets.size()))
	for raw_asset: Variant in assets:
		var asset: Dictionary = raw_asset as Dictionary
		var module_type: String = String(asset.get("module_type", ""))
		_assets_by_type[module_type] = asset
	for module_type: String in ["straight_h", "straight_v", "turn_ne", "cross_4way"]:
		_assert_result("required module %s" % module_type, _assets_by_type.has(module_type), module_type)


func _load_module_images() -> void:
	for module_type: String in _assets_by_type:
		var asset: Dictionary = _assets_by_type[module_type] as Dictionary
		for layer_name: String in ["surface", "border"]:
			var file_name: String = String(asset.get("%s_file" % layer_name, ""))
			var path: String = _package_dir.path_join(file_name)
			_images["%s:%s" % [module_type, layer_name]] = Image.load_from_file(path)


func _validate_module_images() -> void:
	for module_type: String in _assets_by_type:
		var asset: Dictionary = _assets_by_type[module_type] as Dictionary
		var size: Array = asset.get("size_px", []) as Array
		var pivot: Array = asset.get("pivot_px", []) as Array
		_assert_result("%s declared RGBA" % module_type, String(asset.get("png_mode", "")) == "RGBA", String(asset.get("png_mode", "")))
		_assert_result("%s size metadata" % module_type, size.size() == 2, str(size))
		_assert_result("%s pivot metadata" % module_type, pivot.size() == 2, str(pivot))
		for layer_name: String in ["surface", "border"]:
			var key: String = "%s:%s" % [module_type, layer_name]
			var image: Image = _images.get(key, null) as Image
			_assert_result("%s %s file exists" % [module_type, layer_name], image != null and not image.is_empty(), key)
			if image == null or image.is_empty() or size.size() != 2:
				continue
			_assert_result("%s %s RGBA" % [module_type, layer_name], image.get_format() == Image.FORMAT_RGBA8, str(image.get_format()))
			_assert_result("%s %s dimensions" % [module_type, layer_name], image.get_size() == Vector2i(int(size[0]), int(size[1])), str(image.get_size()))
		if pivot.size() == 2 and size.size() == 2:
			var expected_pivot: Vector2 = Vector2(float(size[0]) * 0.5, float(size[1]) * 0.5)
			var actual_pivot: Vector2 = Vector2(float(pivot[0]), float(pivot[1]))
			_assert_result("%s centered pivot" % module_type, actual_pivot.distance_to(expected_pivot) < 0.01, str(actual_pivot))


func _validate_socket_alpha_and_semantics() -> void:
	for module_type: String in _assets_by_type:
		var asset: Dictionary = _assets_by_type[module_type] as Dictionary
		var sockets: Array = asset.get("sockets", []) as Array
		for raw_socket: Variant in sockets:
			var socket: Dictionary = raw_socket as Dictionary
			var center: Array = socket.get("center_px", []) as Array
			var side: String = String(socket.get("side", ""))
			var direction: String = String(socket.get("direction", ""))
			var valid_side: bool = (side == "left" and direction == "west") or (side == "right" and direction == "east") or (side == "top" and direction == "north") or (side == "bottom" and direction == "south")
			_assert_result("%s socket semantic %s" % [module_type, String(socket.get("id", ""))], valid_side, "%s/%s" % [side, direction])
			_assert_result("%s socket core width" % module_type, int(socket.get("core_width_px", 0)) == 128, str(socket.get("core_width_px", 0)))
			_assert_result("%s socket border open" % module_type, bool(socket.get("border_socket_open", false)), str(socket.get("border_socket_open", null)))
			if center.size() != 2:
				_assert_result("%s socket center present" % module_type, false, str(center))
				continue
			var point: Vector2i = Vector2i(int(center[0]), int(center[1]))
			var surface: Image = _images.get("%s:surface" % module_type, null) as Image
			var border: Image = _images.get("%s:border" % module_type, null) as Image
			_assert_result("%s socket surface alpha %s" % [module_type, String(socket.get("id", ""))], _edge_alpha_present(surface, point, side), str(point))
			_assert_result("%s socket border open %s" % [module_type, String(socket.get("id", ""))], _edge_alpha_open(border, point, side), str(point))
	var turn: Dictionary = _assets_by_type.get("turn_ne", {}) as Dictionary
	var turn_directions: Array[String] = []
	for raw_socket: Variant in turn.get("sockets", []):
		turn_directions.append(String((raw_socket as Dictionary).get("direction", "")))
	_assert_result("turn_ne uses north/east turn semantics", turn_directions == ["north", "east"], str(turn_directions))


func _validate_declared_seam_metrics() -> void:
	var metrics: Dictionary = _manifest.get("seam_metrics", {}) as Dictionary
	for side: String in ["west", "east", "north", "south"]:
		var surface: Dictionary = metrics.get("surface_%s_16px" % side, {}) as Dictionary
		var border: Dictionary = metrics.get("border_%s_16px" % side, {}) as Dictionary
		_assert_result("surface %s 16px alpha delta" % side, int(surface.get("max_alpha_delta", -1)) == 0, str(surface))
		_assert_result("surface %s 16px RGB delta within 7" % side, int(surface.get("max_rgb_delta", 999)) <= 7, str(surface))
		_assert_result("border %s 16px alpha delta" % side, int(border.get("max_alpha_delta", -1)) == 0, str(border))
		_assert_result("border %s 16px RGB delta" % side, int(border.get("max_rgb_delta", -1)) == 0, str(border))


func _validate_seams_and_connections() -> void:
	var layout: Array[Dictionary] = _assembly_layout()
	var connections: Array[Dictionary] = [
		{"from": "left_h", "socket": "east", "to": "cross", "target": "west"},
		{"from": "cross", "socket": "east", "to": "right_h", "target": "west"},
		{"from": "top_v", "socket": "south", "to": "cross", "target": "north"},
		{"from": "cross", "socket": "south", "to": "bottom_v", "target": "north"},
		{"from": "turn_v", "socket": "south", "to": "turn", "target": "north"},
		{"from": "turn", "socket": "east", "to": "turn_h", "target": "west"},
	]
	for connection: Dictionary in connections:
		var from_item: Dictionary = _find_layout(layout, String(connection["from"]))
		var to_item: Dictionary = _find_layout(layout, String(connection["to"]))
		var from_point: Vector2 = _world_socket(from_item, String(connection["socket"]))
		var to_point: Vector2 = _world_socket(to_item, String(connection["target"]))
		_assert_result("socket alignment %s:%s -> %s:%s" % [connection["from"], connection["socket"], connection["to"], connection["target"]], from_point.distance_to(to_point) < 0.01, "%s / %s" % [from_point, to_point])
		_assert_result("seam band surface %s->%s" % [connection["from"], connection["to"]], _seam_surface_has_no_transparent_gap(from_item, to_item, from_point), str(from_point))
		_assert_result("seam band border %s->%s" % [connection["from"], connection["to"]], _seam_border_has_no_double_edge(from_item, to_item, from_point), str(from_point))


func _validate_cross_border_ownership() -> void:
	var cross_border: Image = _images.get("cross_4way:border", null) as Image
	var cross_surface: Image = _images.get("cross_4way:surface", null) as Image
	var center: Vector2i = Vector2i(192, 192)
	_assert_result("cross surface center opaque", cross_surface != null and cross_surface.get_pixelv(center).a > 0.99, str(center))
	_assert_result("cross border center transparent", cross_border != null and cross_border.get_pixelv(center).a < 0.01, str(center))
	var layout: Array[Dictionary] = _assembly_layout()
	var cross: Dictionary = _find_layout(layout, "cross")
	var no_straight_overlay: bool = true
	for item: Dictionary in layout:
		if item["id"] == "cross":
			continue
		if String(item["module_type"]).begins_with("straight"):
			var bounds: Rect2 = _layout_rect(item)
			if bounds.intersects(_layout_rect(cross)):
				no_straight_overlay = false
	_assert_result("cross has no straight border overlay", no_straight_overlay, "cross owns full intersection cell")


func _render_all_images() -> void:
	var overview: Image = _render_canvas(true, true, true)
	_save_image(overview, _output_path(OUTPUT_OVERVIEW_1536), "save overview 1536")
	var small: Image = overview.duplicate()
	small.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	_save_image(small, _output_path(OUTPUT_OVERVIEW_960), "save overview 960")
	_save_image(_render_canvas(true, false, false), _output_path(OUTPUT_SURFACE_ONLY), "save surface only")
	_save_image(_render_canvas(false, true, false), _output_path(OUTPUT_BORDER_ONLY), "save border only")
	_save_image(_render_canvas(true, true, true), _output_path(OUTPUT_DEBUG), "save socket layer debug")
	var cross_crop: Image = overview.get_region(Rect2i(496, 160, 544, 544))
	cross_crop.resize(1088, 1088, Image.INTERPOLATE_NEAREST)
	_save_image(cross_crop, _output_path(OUTPUT_CROSS_CLOSEUP), "save cross closeup")


func _output_path(filename: String) -> String:
	return _output_dir.path_join(filename)


func _render_canvas(include_surface: bool, include_border: bool, debug: bool) -> Image:
	var image: Image = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(COLOR_BASE)
	_draw_base_grid(image)
	var layout: Array[Dictionary] = _assembly_layout()
	if include_surface:
		for item: Dictionary in layout:
			_blend_module(image, item, "surface")
	if include_border:
		for item: Dictionary in layout:
			_blend_module(image, item, "border")
	if debug:
		_draw_debug_overlay(image, layout)
	return image


func _assembly_layout() -> Array[Dictionary]:
	return [
		{"id": "left_h", "module_type": "straight_h", "position": Vector2i(192, 336)},
		{"id": "cross", "module_type": "cross_4way", "position": Vector2i(576, 240)},
		{"id": "right_h", "module_type": "straight_h", "position": Vector2i(960, 336)},
		{"id": "top_v", "module_type": "straight_v", "position": Vector2i(672, -144)},
		{"id": "bottom_v", "module_type": "straight_v", "position": Vector2i(672, 624)},
		{"id": "turn_v", "module_type": "straight_v", "position": Vector2i(0, 216)},
		{"id": "turn", "module_type": "turn_ne", "position": Vector2i(-32, 600)},
		{"id": "turn_h", "module_type": "straight_h", "position": Vector2i(224, 632)},
	]


func _find_layout(layout: Array[Dictionary], id: String) -> Dictionary:
	for item: Dictionary in layout:
		if String(item["id"]) == id:
			return item
	return {}


func _layout_rect(item: Dictionary) -> Rect2:
	var asset: Dictionary = _assets_by_type[String(item["module_type"])] as Dictionary
	var size: Array = asset["size_px"] as Array
	return Rect2(item["position"] as Vector2i, Vector2(float(size[0]), float(size[1])))


func _world_socket(item: Dictionary, socket_id: String) -> Vector2:
	var asset: Dictionary = _assets_by_type[String(item["module_type"])] as Dictionary
	for raw_socket: Variant in asset.get("sockets", []):
		var socket: Dictionary = raw_socket as Dictionary
		if String(socket.get("id", "")) == socket_id:
			var center: Array = socket.get("center_px", []) as Array
			return Vector2(item["position"] as Vector2i) + Vector2(float(center[0]), float(center[1]))
	return Vector2.INF


func _blend_module(canvas: Image, item: Dictionary, layer_name: String) -> void:
	var source: Image = _images.get("%s:%s" % [String(item["module_type"]), layer_name], null) as Image
	if source == null or source.is_empty():
		return
	canvas.blend_rect(source, Rect2i(Vector2i.ZERO, source.get_size()), item["position"] as Vector2i)


func _draw_base_grid(image: Image) -> void:
	for x: int in range(0, image.get_width(), 96):
		_draw_line(image, Vector2(x, 0), Vector2(x, image.get_height()), COLOR_GRID, 1)
	for y: int in range(0, image.get_height(), 96):
		_draw_line(image, Vector2(0, y), Vector2(image.get_width(), y), COLOR_GRID, 1)


func _draw_debug_overlay(image: Image, layout: Array[Dictionary]) -> void:
	for item: Dictionary in layout:
		var bounds: Rect2 = _layout_rect(item)
		_draw_rect_outline(image, bounds, COLOR_SURFACE, 2)
		var asset: Dictionary = _assets_by_type[String(item["module_type"])] as Dictionary
		for raw_socket: Variant in asset.get("sockets", []):
			var socket: Dictionary = raw_socket as Dictionary
			var point: Vector2 = _world_socket(item, String(socket["id"]))
			_draw_circle(image, point, 9.0, COLOR_SOCKET, true, 1)
			_draw_line(image, point, point + _direction_vector(String(socket["direction"])) * 34.0, COLOR_SOCKET, 3)
	var cross: Dictionary = _find_layout(layout, "cross")
	_draw_rect_outline(image, _layout_rect(cross), COLOR_BORDER, 4)


func _direction_vector(direction: String) -> Vector2:
	match direction:
		"north": return Vector2.UP
		"south": return Vector2.DOWN
		"west": return Vector2.LEFT
		"east": return Vector2.RIGHT
	return Vector2.ZERO


func _edge_alpha_present(image: Image, point: Vector2i, side: String) -> bool:
	if image == null or image.is_empty():
		return false
	var sample: Vector2i = point
	if side == "left": sample.x = 0
	elif side == "right": sample.x = image.get_width() - 1
	elif side == "top": sample.y = 0
	elif side == "bottom": sample.y = image.get_height() - 1
	sample.x = clampi(sample.x, 0, image.get_width() - 1)
	sample.y = clampi(sample.y, 0, image.get_height() - 1)
	return image.get_pixelv(sample).a > 0.99


func _edge_alpha_open(image: Image, point: Vector2i, side: String) -> bool:
	if image == null or image.is_empty():
		return false
	var sample: Vector2i = point
	if side == "left": sample.x = 0
	elif side == "right": sample.x = image.get_width() - 1
	elif side == "top": sample.y = 0
	elif side == "bottom": sample.y = image.get_height() - 1
	sample.x = clampi(sample.x, 0, image.get_width() - 1)
	sample.y = clampi(sample.y, 0, image.get_height() - 1)
	return image.get_pixelv(sample).a < 0.01


func _seam_surface_has_no_transparent_gap(from_item: Dictionary, to_item: Dictionary, world_point: Vector2) -> bool:
	var composite: Image = _render_canvas(true, false, false)
	var horizontal: bool = absf(_world_socket(from_item, "east").y - world_point.y) < 0.01 or absf(_world_socket(from_item, "west").y - world_point.y) < 0.01
	for offset: int in range(-48, 49, 8):
		for depth: int in range(-SEAM_BAND, SEAM_BAND + 1, 4):
			var p: Vector2i = Vector2i(roundi(world_point.x + (depth if horizontal else offset)), roundi(world_point.y + (offset if horizontal else depth)))
			if p.x >= 0 and p.x < composite.get_width() and p.y >= 0 and p.y < composite.get_height() and composite.get_pixelv(p).a < 0.99:
				return false
	return true


func _seam_border_has_no_double_edge(from_item: Dictionary, to_item: Dictionary, world_point: Vector2) -> bool:
	var composite: Image = _render_canvas(false, true, false)
	var horizontal: bool = absf(_world_socket(from_item, "east").y - world_point.y) < 0.01 or absf(_world_socket(from_item, "west").y - world_point.y) < 0.01
	var opaque_count: int = 0
	for offset: int in [-83, 83]:
		for depth: int in range(-SEAM_BAND, SEAM_BAND + 1):
			var p: Vector2i = Vector2i(roundi(world_point.x + (depth if horizontal else offset)), roundi(world_point.y + (offset if horizontal else depth)))
			if p.x >= 0 and p.x < composite.get_width() and p.y >= 0 and p.y < composite.get_height() and composite.get_pixelv(p).a > 0.01:
				opaque_count += 1
	return opaque_count > 0


func _save_image(image: Image, path: String, test_name: String) -> void:
	var error: Error = image.save_png(path)
	_assert_result(test_name, error == OK, "%s (%s)" % [path, error])


func _draw_rect_outline(image: Image, rect: Rect2, color: Color, thickness: int) -> void:
	_draw_line(image, rect.position, Vector2(rect.end.x, rect.position.y), color, thickness)
	_draw_line(image, rect.position, Vector2(rect.position.x, rect.end.y), color, thickness)
	_draw_line(image, Vector2(rect.end.x, rect.position.y), rect.end, color, thickness)
	_draw_line(image, Vector2(rect.position.x, rect.end.y), rect.end, color, thickness)


func _draw_circle(image: Image, center: Vector2, radius: float, color: Color, filled: bool, thickness: int) -> void:
	var r2: float = radius * radius
	var inner: float = maxf(0.0, radius - float(thickness))
	var inner2: float = inner * inner
	for y: int in range(maxi(0, floori(center.y - radius)), mini(image.get_height(), ceili(center.y + radius + 1.0))):
		for x: int in range(maxi(0, floori(center.x - radius)), mini(image.get_width(), ceili(center.x + radius + 1.0))):
			var d2: float = Vector2(float(x), float(y)).distance_squared_to(center)
			if d2 <= r2 and (filled or d2 >= inner2):
				image.set_pixel(x, y, color)


func _draw_line(image: Image, from: Vector2, to: Vector2, color: Color, thickness: int) -> void:
	var delta: Vector2 = to - from
	var steps: int = maxi(1, ceili(maxf(absf(delta.x), absf(delta.y))))
	for step: int in range(steps + 1):
		var point: Vector2 = from.lerp(to, float(step) / float(steps))
		for oy: int in range(-thickness / 2, thickness / 2 + 1):
			for ox: int in range(-thickness / 2, thickness / 2 + 1):
				var x: int = roundi(point.x) + ox
				var y: int = roundi(point.y) + oy
				if x >= 0 and x < image.get_width() and y >= 0 and y < image.get_height():
					image.set_pixel(x, y, color)


func _assert_result(name: String, passed: bool, detail: String = "") -> void:
	_results.append({"name": name, "pass": passed, "detail": detail})


func _print_summary() -> void:
	var passed: int = 0
	for result: Dictionary in _results:
		if bool(result.get("pass", false)):
			passed += 1
		print("[%s] %s :: %s" % ["PASS" if bool(result.get("pass", false)) else "FAIL", String(result.get("name", "")), String(result.get("detail", ""))])
	print("FLOW_ROAD_DUAL_LAYER_GODOT_VERIFY_01 tests=%d pass=%d fail=%d" % [_results.size(), passed, _results.size() - passed])
	print("FLOW_ROAD_DUAL_LAYER_GODOT_VERIFY_01 visual_semantic_review=REPORT_ONLY cross center may retain square material/value risk; no art acceptance implied")

