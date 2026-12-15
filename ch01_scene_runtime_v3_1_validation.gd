class_name Ch01SceneRuntimeV31Validation
extends Node2D

const CAPTURE_ARG_PREFIX: String = "--ch01-v31-runtime-capture="
const QUIT_ARG: String = "--ch01-v31-runtime-validation-quit"

@onready var _runtime_scene: Node2D = %RuntimeScene
@onready var _camera: Camera2D = %MainCamera

var _validation_passed: bool = false


func _ready() -> void:
	_refresh_camera()
	await get_tree().process_frame
	_validation_passed = _runtime_scene.validate_visual_integrity()
	print("Ch01 v3.1 runtime validation: %s" % ("PASS" if _validation_passed else "FAIL"))
	await _capture_if_requested()
	if QUIT_ARG in OS.get_cmdline_user_args():
		get_tree().quit(0 if _validation_passed else 1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		_refresh_camera()


func _refresh_camera() -> void:
	if _camera == null:
		return
	var viewport_size: Vector2 = get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var runtime_canvas: Vector2 = _runtime_scene.get_canvas_size() if _runtime_scene != null else Vector2(1536, 864)
	var fit: float = minf(viewport_size.x / runtime_canvas.x, viewport_size.y / runtime_canvas.y)
	_camera.position = runtime_canvas * 0.5
	_camera.zoom = Vector2.ONE * fit


func _capture_if_requested() -> void:
	var capture_path: String = _get_arg_value(CAPTURE_ARG_PREFIX)
	if capture_path.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		print("SKIP v3.1 runtime screenshot capture in headless display server")
		return
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var image: Image = get_viewport().get_texture().get_image()
	var result: Error = image.save_png(capture_path)
	if result == OK:
		print("Ch01 v3.1 runtime screenshot saved: %s" % capture_path)
	else:
		print("FAIL could not save Ch01 v3.1 runtime screenshot: %s" % capture_path)


func _get_arg_value(prefix: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""

