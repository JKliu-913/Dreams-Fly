class_name Ch01SceneV31ArtReview
extends Node2D

const SOURCE_CANVAS_SIZE: Vector2 = Vector2(1920, 1080)
const LAYERED_DIR_ARG_PREFIX: String = "--ch01-v31-layered-dir="
const CAPTURE_ARG_PREFIX: String = "--ch01-v31-art-review-capture="
const DEBUG_ARG: String = "--ch01-v31-art-review-debug"
const QUIT_ARG: String = "--ch01-v31-art-review-quit"
const DEFAULT_LAYERED_DIR: String = "/Users/liu0913/Documents/new game/美术资源设定/塔防项目正式设定/场景/Ch01_新生儿黄疸_教学地图/正式资源/BTD6比例重构WIP/layered_v3_1"

@onready var _camera: Camera2D = %MainCamera
@onready var _layers: Node2D = %Layers

var _layered_dir: String = DEFAULT_LAYERED_DIR
var _manifest: Dictionary = {}
var _debug_enabled: bool = false
var _debug_rects: Array[Dictionary] = []
var _validation_passed: bool = false


func _ready() -> void:
	_debug_enabled = DEBUG_ARG in OS.get_cmdline_user_args()
	_layered_dir = _get_arg_value(LAYERED_DIR_ARG_PREFIX)
	if _layered_dir.is_empty():
		_layered_dir = DEFAULT_LAYERED_DIR
	if not _load_manifest():
		if QUIT_ARG in OS.get_cmdline_user_args():
			get_tree().quit(1)
		return
	_build_layers()
	_refresh_camera()
	_validation_passed = _run_validation()
	queue_redraw()
	await _capture_if_requested()
	if QUIT_ARG in OS.get_cmdline_user_args():
		get_tree().quit(0 if _validation_passed else 1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		_refresh_camera()


func _unhandled_input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo and key_event.keycode == KEY_D:
		_debug_enabled = not _debug_enabled
		queue_redraw()


func _draw() -> void:
	if not _debug_enabled:
		return
	for item: Dictionary in _debug_rects:
		var rect: Rect2 = item["rect"] as Rect2
		var color: Color = item["color"] as Color
		draw_rect(rect, color, false, 2.0)
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(8, 22), "%s z=%d" % [item["id"], item["z"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, color)


func _load_manifest() -> bool:
	var manifest_path: String = _layered_dir.path_join("scene_ch01_layer_manifest_v3_1.json")
	var file: FileAccess = FileAccess.open(manifest_path, FileAccess.READ)
	if file == null:
		push_error("Could not open Ch01 v3.1 layer manifest: %s" % manifest_path)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Invalid Ch01 v3.1 layer manifest JSON: %s" % manifest_path)
		return false
	_manifest = parsed as Dictionary
	return true


func _build_layers() -> void:
	var sorted_layers: Array[Dictionary] = _get_sorted_z_layers()
	for layer: Dictionary in sorted_layers:
		var file_name: String = str(layer["file"])
		var image: Image = Image.load_from_file(_layered_dir.path_join(file_name))
		if image == null or image.is_empty():
			push_error("Could not load Ch01 v3.1 layer: %s" % file_name)
			continue
		var sprite: Sprite2D = Sprite2D.new()
		sprite.name = str(layer["id"])
		sprite.texture = ImageTexture.create_from_image(image)
		sprite.centered = false
		sprite.z_index = int(layer["z_order"])
		_layers.add_child(sprite)
		var bbox: Rect2 = _bbox_to_rect(layer)
		if bbox.has_area():
			_debug_rects.append({
				"id": layer["id"],
				"z": layer["z_order"],
				"rect": bbox,
				"color": _debug_color(_debug_rects.size()),
			})


func _refresh_camera() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var fit: float = minf(viewport_size.x / SOURCE_CANVAS_SIZE.x, viewport_size.y / SOURCE_CANVAS_SIZE.y)
	_camera.position = SOURCE_CANVAS_SIZE * 0.5
	_camera.zoom = Vector2.ONE * fit


func _run_validation() -> bool:
	var passed: bool = true
	passed = _check(str(_manifest.get("schema", "")) == "ch01_layer_manifest_v3_1", "manifest schema is ch01_layer_manifest_v3_1") and passed
	passed = _check(str(_manifest.get("phase", "")) == "production WIP", "manifest phase is production WIP") and passed
	passed = _check(str(_manifest.get("final_status", "")) == "not final", "manifest is not final") and passed
	var canvas: Dictionary = _manifest.get("canvas", {}) as Dictionary
	passed = _check(int(canvas.get("width", 0)) == 1920 and int(canvas.get("height", 0)) == 1080, "canvas is 1920x1080") and passed
	passed = _check(int(_manifest.get("road_alpha_mismatch_pixels", -1)) == 0, "road alpha mismatch is zero") and passed
	var previous_z: int = -INF
	for layer: Dictionary in _get_sorted_z_layers():
		var file_name: String = str(layer["file"])
		var image: Image = Image.load_from_file(_layered_dir.path_join(file_name))
		var image_ok: bool = image != null and not image.is_empty()
		passed = _check(image_ok, "%s exists and loads" % file_name) and passed
		if not image_ok:
			continue
		passed = _check(image.get_width() == 1920 and image.get_height() == 1080, "%s size is 1920x1080" % file_name) and passed
		passed = _check(image.get_format() == Image.FORMAT_RGBA8, "%s is RGBA8" % file_name) and passed
		var stats: Dictionary = layer.get("stats", {}) as Dictionary
		passed = _check(_count_alpha_pixels(image) == int(stats.get("visible_pixels", -1)), "%s alpha count matches manifest" % file_name) and passed
		passed = _check(int(layer["z_order"]) >= previous_z, "%s z order is sorted" % file_name) and passed
		previous_z = int(layer["z_order"])
	passed = _check(_required_logic_guides_exist(), "logic guide files exist") and passed
	passed = _check(_recomposition_mae() <= 0.01, "recomposition MAE is within WIP tolerance") and passed
	print("Ch01 v3.1 art review validation: %s" % ("PASS" if passed else "FAIL"))
	return passed


func _required_logic_guides_exist() -> bool:
	var guides: Dictionary = _manifest.get("logic_guides", {}) as Dictionary
	for key: String in ["path", "deploy", "blocked", "final_deploy_explanation"]:
		var file_name: String = str(guides.get(key, ""))
		if file_name.is_empty() or not FileAccess.file_exists(_layered_dir.path_join(file_name)):
			return false
	return true


func _recomposition_mae() -> float:
	var recomposed_path: String = _layered_dir.path_join("scene_ch01_recomposed_check_v3_1.png")
	var expected: Image = Image.load_from_file(recomposed_path)
	if expected == null or expected.is_empty():
		return INF
	var actual: Image = Image.create(1920, 1080, false, Image.FORMAT_RGBA8)
	actual.fill(Color(0, 0, 0, 0))
	for layer: Dictionary in _get_sorted_z_layers():
		var image: Image = Image.load_from_file(_layered_dir.path_join(str(layer["file"])))
		if image == null or image.is_empty():
			continue
		actual.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
	var total_error: float = 0.0
	var sample_step: int = 4
	var sample_count: int = 0
	for y: int in range(0, expected.get_height(), sample_step):
		for x: int in range(0, expected.get_width(), sample_step):
			var a: Color = actual.get_pixel(x, y)
			var b: Color = expected.get_pixel(x, y)
			total_error += absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) + absf(a.a - b.a)
			sample_count += 4
	return total_error / float(sample_count)


func _get_sorted_z_layers() -> Array[Dictionary]:
	var layers: Array[Dictionary] = []
	for layer_value: Variant in _manifest.get("z_stack", []):
		layers.append(layer_value as Dictionary)
	layers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["z_order"]) < int(b["z_order"]))
	return layers


func _bbox_to_rect(layer: Dictionary) -> Rect2:
	var stats: Dictionary = layer.get("stats", {}) as Dictionary
	var bbox_value: Variant = stats.get("alpha_bbox", null)
	if bbox_value == null:
		return Rect2()
	var bbox: Array = bbox_value as Array
	if bbox.size() != 4:
		return Rect2()
	var position: Vector2 = Vector2(float(bbox[0]), float(bbox[1]))
	var end: Vector2 = Vector2(float(bbox[2]) + 1.0, float(bbox[3]) + 1.0)
	return Rect2(position, end - position)


func _count_alpha_pixels(image: Image) -> int:
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				count += 1
	return count


func _check(condition: bool, label: String) -> bool:
	print("%s %s" % ["PASS" if condition else "FAIL", label])
	return condition


func _capture_if_requested() -> void:
	var capture_path: String = _get_arg_value(CAPTURE_ARG_PREFIX)
	if capture_path.is_empty():
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var result: Error = image.save_png(capture_path)
	if result == OK:
		print("Ch01 v3.1 art review screenshot saved: %s" % capture_path)
	else:
		push_error("Could not save Ch01 v3.1 art review screenshot: %s" % capture_path)


func _get_arg_value(prefix: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""


func _debug_color(index: int) -> Color:
	var colors: Array[Color] = [Color("65e8ff"), Color("ff6f91"), Color("ffe16a"), Color("80f28b"), Color("d799ff"), Color("ff9f5f")]
	return colors[index % colors.size()]

