class_name Ch01SceneV21ArtReview
extends Node2D

const CANVAS_SIZE := Vector2(1920.0, 1080.0)
const RUNTIME_ROOT := "res://art/scenes/ch01_bilirubin_v2_1"
const MANIFEST_PATH := RUNTIME_ROOT + "/scene_ch01_runtime_manifest.json"
const BASE_SCENE_PATH := "res://base_ch01_lotus_core.tscn"
const CAPTURE_ARG_PREFIX := "--ch01-art-review-capture="
const DEBUG_ARG := "--ch01-art-review-debug"
const QUIT_ARG := "--ch01-quit-after-capture"

@onready var _camera: Camera2D = %MainCamera
@onready var _layers: Node2D = %Layers
@onready var _base_state_root: Node2D = %BaseState

var _manifest: Dictionary = {}
var _debug_enabled := false
var _debug_rects: Array[Dictionary] = []
var _anchors: Array[Dictionary] = []
var _validation_passed := false


func _ready() -> void:
	_debug_enabled = DEBUG_ARG in OS.get_cmdline_user_args()
	if not _load_manifest():
		return
	_build_runtime_layers()
	_refresh_camera()
	_validation_passed = _run_validation()
	queue_redraw()
	await _capture_if_requested()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		_refresh_camera()


func _unhandled_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo and key_event.keycode == KEY_D:
		_debug_enabled = not _debug_enabled
		queue_redraw()


func _draw() -> void:
	if not _debug_enabled:
		return
	for item: Dictionary in _debug_rects:
		var rect := item["rect"] as Rect2
		var color := item["color"] as Color
		draw_rect(rect, color, false, 2.0)
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(8, 22), "%s  z=%d" % [item["name"], item["z"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, color)
	for item: Dictionary in _anchors:
		var point := item["position"] as Vector2
		var color := item["color"] as Color
		draw_line(point - Vector2(10, 0), point + Vector2(10, 0), color, 2.0)
		draw_line(point - Vector2(0, 10), point + Vector2(0, 10), color, 2.0)
		draw_string(ThemeDB.fallback_font, point + Vector2(12, -8), str(item["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, color)


func _load_manifest() -> bool:
	var file := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if file == null:
		push_error("Could not open Ch01 runtime manifest: %s" % MANIFEST_PATH)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Invalid Ch01 runtime manifest JSON: %s" % MANIFEST_PATH)
		return false
	_manifest = parsed as Dictionary
	return true


func _build_runtime_layers() -> void:
	var layer_defs := _manifest.get("layers", []) as Array
	for layer_value: Variant in layer_defs:
		var layer := layer_value as Dictionary
		if bool(layer.get("texture_omitted", false)):
			continue
		var node_name := str(layer["node"])
		var sprite := _layers.get_node_or_null(node_name) as Sprite2D
		if sprite == null:
			push_error("Missing review layer node: %s" % node_name)
			continue
		var runtime_path := RUNTIME_ROOT + "/" + str(layer["runtime_file"])
		var image := Image.load_from_file(runtime_path)
		if image == null or image.is_empty():
			push_error("Could not load Ch01 runtime layer: %s" % runtime_path)
			continue
		sprite.texture = ImageTexture.create_from_image(image)
		sprite.position = _array_to_vector2(layer["runtime_position"])
		sprite.z_index = int(layer["z"])
		var size := Vector2(image.get_width(), image.get_height())
		_debug_rects.append({
			"name": node_name,
			"rect": Rect2(sprite.position, size),
			"z": sprite.z_index,
			"color": _debug_color(_debug_rects.size()),
		})

	var base_scene := load(BASE_SCENE_PATH) as PackedScene
	if base_scene == null:
		push_error("Could not load external Ch01 base scene: %s" % BASE_SCENE_PATH)
		return
	var base := base_scene.instantiate() as Node2D
	if base == null:
		push_error("External Ch01 base scene root must be Node2D")
		return
	base.name = "HealthyState"
	var base_definition := _manifest["external_base_state"] as Dictionary
	var display_scale := float(base_definition["display_height_px"]) / float(base_definition["source_visible_height_px"])
	base.scale = Vector2(display_scale, display_scale)
	_base_state_root.position = _array_to_vector2(base_definition["anchor"])
	_base_state_root.z_index = int(base_definition["z"])
	_base_state_root.add_child(base)
	# The reusable base scene applies its default scale in _ready; enforce this review's measured height afterwards.
	base.scale = Vector2(display_scale, display_scale)
	_anchors.append({"name": "Base foot", "position": _base_state_root.position, "color": Color("62f4ff")})
	_anchors.append({"name": "Entrance x=0", "position": Vector2(0, 216), "color": Color("ffca61")})
	_anchors.append({"name": "ForegroundSlot z=60 (empty)", "position": Vector2(1580, 1035), "color": Color("d799ff")})


func _refresh_camera() -> void:
	if _camera == null:
		return
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var fit := minf(viewport_size.x / CANVAS_SIZE.x, viewport_size.y / CANVAS_SIZE.y)
	_camera.position = CANVAS_SIZE * 0.5
	_camera.zoom = Vector2(fit, fit)


func _run_validation() -> bool:
	var passed := true
	var canvas := _manifest["canvas"] as Dictionary
	passed = _check(int(canvas["width"]) == 1920 and int(canvas["height"]) == 1080, "runtime canvas is 1920x1080") and passed
	for layer_value: Variant in _manifest["layers"] as Array:
		var layer := layer_value as Dictionary
		if bool(layer.get("texture_omitted", false)):
			passed = _check(int(layer["alpha_pixels"]["source"]) == 0, "foreground is empty and omitted") and passed
			continue
		passed = _check(int(layer["alpha_pixels"]["source"]) == int(layer["alpha_pixels"]["runtime"]), "%s alpha count preserved" % layer["node"]) and passed
		passed = _check(int(layer["restoration_mismatch_pixels"]) == 0, "%s restoration mismatch is zero" % layer["node"]) and passed
	passed = _check(float((_manifest["layers"] as Array)[3]["runtime_position"][0]) == 0.0, "entrance remains anchored at x=0") and passed
	passed = _check(int(_manifest["validation"]["road_alpha_mismatch_pixels"]) == 0, "road geometry alpha matches locked reference") and passed
	passed = _check(not bool(_manifest["validation"]["base_baked_into_scene_layers"]), "base is not baked into scene layers") and passed
	var base_definition := _manifest["external_base_state"] as Dictionary
	var measured_height := float(base_definition["source_visible_height_px"]) * float(base_definition["display_scale"])
	passed = _check(is_equal_approx(measured_height, float(base_definition["display_height_px"])), "external base display height is 189px") and passed
	print("Ch01 v2.1 art review validation: %s" % ("PASS" if passed else "FAIL"))
	return passed


func _check(condition: bool, label: String) -> bool:
	print("%s %s" % ["PASS" if condition else "FAIL", label])
	return condition


func _capture_if_requested() -> void:
	var capture_path := _get_arg_value(CAPTURE_ARG_PREFIX)
	if capture_path.is_empty():
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var result := image.save_png(capture_path)
	if result != OK:
		push_error("Could not save Ch01 art review screenshot: %s" % capture_path)
	else:
		print("Ch01 v2.1 art review screenshot saved: %s" % capture_path)
	if QUIT_ARG in OS.get_cmdline_user_args():
		get_tree().quit(0 if _validation_passed else 1)


func _get_arg_value(prefix: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""


func _array_to_vector2(value: Variant) -> Vector2:
	var array := value as Array
	return Vector2(float(array[0]), float(array[1]))


func _debug_color(index: int) -> Color:
	var colors: Array[Color] = [Color("65e8ff"), Color("ff6f91"), Color("ffe16a"), Color("80f28b"), Color("d799ff")]
	return colors[index % colors.size()]

