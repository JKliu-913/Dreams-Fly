extends Node

const OUTPUT_PREFIX: String = "--p4-case-01a-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const VIEWPORT_SIZES: Array[Vector2i] = [Vector2i(1536, 864), Vector2i(960, 540)]

var _output_directory: String = ""
var _results: Array[Dictionary] = []
var _fatal: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_output_directory = _read_output_directory()
	await get_tree().process_frame
	if _output_directory.is_empty():
		_fail("Output directory", "explicit stable output directory is required", "missing %s" % OUTPUT_PREFIX)
	else:
		for viewport_size: Vector2i in VIEWPORT_SIZES:
			await _validate_viewport(viewport_size)
	_write_results()
	get_tree().quit(1 if _fatal else 0)


func _validate_viewport(viewport_size: Vector2i) -> void:
	var window: Window = get_window()
	window.size = viewport_size
	await RenderingServer.frame_post_draw
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if demo == null:
		_fail("Demo instantiation", "formal scene must instantiate", "size=%s" % viewport_size)
		return
	add_child(demo)
	await get_tree().process_frame
	await get_tree().process_frame
	var camera_before: Dictionary = _camera_signature(demo)
	var markers: Array[Dictionary] = demo.get_path_direction_marker_snapshots()
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var path_ready: bool = path != null and path.curve != null and markers.size() == 4 and _markers_follow_curve(path, markers)
	_assert("Prepare markers visible and tangent-derived / 准备阶段标记可见且由路径切线派生", path_ready and _all_markers_visible(markers), "Curve2D sampled positions/rotations are cross-checked with live marker nodes", "size=%s markers=%s" % [viewport_size, markers], "Does not prove final art acceptance.")
	await _capture(viewport_size, "prepare_markers_%dx%d.png" % [viewport_size.x, viewport_size.y])
	var wave_button: Button = demo.get("_wave_button") as Button
	var pause_button: Button = demo.get("_pause_button") as Button
	_assert("Start Wave 1 button ready / 开始第1波按钮可用", wave_button != null and wave_button.text == "Start Wave 1" and not wave_button.disabled, "live Button state", "text=%s disabled=%s" % [wave_button.text if wave_button != null else "", wave_button.disabled if wave_button != null else true], "Does not prove later waves.")
	_click_button(pause_button)
	await get_tree().process_frame
	_click_button(wave_button)
	await get_tree().process_frame
	var after_failed_start: Array[Dictionary] = demo.get_path_direction_marker_snapshots()
	_assert("Failed Wave 1 attempt preserves markers / 失败开第1波保留标记", bool(demo.get("_is_game_paused")) and int(demo.get("_current_wave_index")) == -1 and _all_markers_visible(after_failed_start), "real paused Button input plus live wave state and marker snapshots", "paused=%s wave=%d markers=%s" % [demo.get("_is_game_paused"), int(demo.get("_current_wave_index")), after_failed_start], "Does not prove every rejected start reason.")
	_click_button(pause_button)
	await get_tree().process_frame
	_click_button(wave_button)
	await get_tree().process_frame
	var after_start: Array[Dictionary] = demo.get_path_direction_marker_snapshots()
	_assert("Successful Wave 1 hides markers / 成功开始第1波后隐藏标记", bool(demo.get("_wave_in_progress")) and not _any_marker_visible(after_start), "live wave state plus marker snapshots", "wave=%s markers=%s" % [demo.get("_wave_in_progress"), after_start], "Does not prove failed-start behavior.")
	_assert("Fixed camera unchanged / 固定相机未移动", _camera_signature(demo) == camera_before, "live Camera2D position and zoom", "before=%s after=%s" % [camera_before, _camera_signature(demo)], "Does not prove all combat scenarios.")
	# Test-only waiting acceleration and lethal settlement retain the real wave generator and player-input contract.
	demo.set("_time_scale", 20.0)
	var wave_one_complete: bool = await _wait_for_wave_completion(demo, 0, 600)
	_assert("Wave 1 reaches player wait state / 第1波后进入等待玩家状态", wave_one_complete, "real generator completion at test-only time scale", "wave=%d in_progress=%s" % [int(demo.get("_current_wave_index")), demo.get("_wave_in_progress")], "Does not prove normal-speed E2E.")
	if wave_one_complete:
		_assert("Start Wave 2 visible and clickable / 开始第2波可见可点击", wave_button.text == "Start Wave 2" and not wave_button.disabled, "live Button state after real Wave 1 completion", "text=%s disabled=%s" % [wave_button.text, wave_button.disabled], "Does not prove Wave 3–5 images.")
		await _capture(viewport_size, "wave2_waiting_%dx%d.png" % [viewport_size.x, viewport_size.y])
		_click_button(wave_button)
		await get_tree().process_frame
		_assert("Real Wave 2 button starts Wave 2 / 真实第2波按钮启动第2波", bool(demo.get("_wave_in_progress")) and int(demo.get("_current_wave_index")) == 1, "actual mouse input plus live wave owner state", "wave=%d in_progress=%s" % [int(demo.get("_current_wave_index")), demo.get("_wave_in_progress")], "Does not prove all later completion paths.")
		await _capture(viewport_size, "wave2_started_%dx%d.png" % [viewport_size.x, viewport_size.y])
		for next_wave_number: int in [3, 4, 5]:
			var completed_wave_index: int = next_wave_number - 2
			var prior_wave_complete: bool = await _wait_for_wave_completion(demo, completed_wave_index, 600)
			_assert("Wave %d waits for player input / 第%d波等待玩家输入" % [next_wave_number, next_wave_number], prior_wave_complete and wave_button.text == "Start Wave %d" % next_wave_number and not wave_button.disabled, "real prior-wave completion plus live Button label/index", "wave=%d text=%s disabled=%s" % [int(demo.get("_current_wave_index")), wave_button.text, wave_button.disabled], "Does not prove normal-speed completion timing.")
			if prior_wave_complete:
				await _capture(viewport_size, "wave%d_waiting_%dx%d.png" % [next_wave_number, viewport_size.x, viewport_size.y])
			if next_wave_number < 5 and prior_wave_complete:
				_click_button(wave_button)
				await get_tree().process_frame
				_assert("Real Wave %d button starts Wave %d / 真实第%d波按钮启动第%d波" % [next_wave_number, next_wave_number, next_wave_number, next_wave_number], bool(demo.get("_wave_in_progress")) and int(demo.get("_current_wave_index")) == next_wave_number - 1, "actual mouse input plus live wave owner state", "wave=%d in_progress=%s" % [int(demo.get("_current_wave_index")), demo.get("_wave_in_progress")], "Does not prove final Victory flow.")
	demo.queue_free()
	await get_tree().process_frame


func _click_button(button: Button) -> void:
	if button == null:
		return
	var point: Vector2 = button.get_global_rect().get_center()
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.position = point
	press.global_position = point
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	Input.parse_input_event(press)
	var release: InputEventMouseButton = press.duplicate() as InputEventMouseButton
	release.pressed = false
	Input.parse_input_event(release)


func _markers_follow_curve(path: Path2D, markers: Array[Dictionary]) -> bool:
	var length: float = path.curve.get_baked_length()
	if length <= 0.0:
		return false
	for index: int in markers.size():
		var local_expected: Transform2D = path.curve.sample_baked_with_rotation([0.18, 0.36, 0.54, 0.72][index] * length, true)
		var expected: Transform2D = path.global_transform * local_expected
		var expected_position: Vector2 = expected.origin
		if expected_position.distance_to(markers[index].get("position", Vector2.INF) as Vector2) > 0.1 or absf(angle_difference(expected.get_rotation(), float(markers[index].get("rotation", 0.0)))) > 0.01:
			return false
	return true


func _all_markers_visible(markers: Array[Dictionary]) -> bool:
	for marker: Dictionary in markers:
		if not bool(marker.get("visible", false)):
			return false
	return not markers.is_empty()


func _any_marker_visible(markers: Array[Dictionary]) -> bool:
	for marker: Dictionary in markers:
		if bool(marker.get("visible", false)):
			return true
	return false


func _camera_signature(demo: Ch01DemoScene) -> Dictionary:
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	return {"position": camera.position if camera != null else Vector2.INF, "zoom": camera.zoom if camera != null else Vector2.INF}


func _wait_until(predicate: Callable, max_frames: int) -> bool:
	for _frame: int in max_frames:
		if predicate.call():
			return true
		await get_tree().process_frame
	return false


func _wait_for_wave_completion(demo: Ch01DemoScene, expected_wave_index: int, max_frames: int) -> bool:
	for _frame: int in max_frames:
		_force_resolve_active_enemies(demo)
		if not bool(demo.get("_wave_in_progress")) and int(demo.get("_current_wave_index")) == expected_wave_index:
			return true
		await get_tree().process_frame
	return false


func _force_resolve_active_enemies(demo: Ch01DemoScene) -> void:
	var records: Array[Dictionary] = demo.get("_enemy_records") as Array[Dictionary]
	for record: Dictionary in records.duplicate():
		var enemy: Node2D = record.get("enemy") as Node2D
		if enemy != null and is_instance_valid(enemy) and enemy.has_method("take_damage"):
			enemy.call("take_damage", 100000)


func _capture(viewport_size: Vector2i, filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var output_path: String = _output_directory.path_join(filename)
	var ok: bool = image != null and not image.is_empty() and image.get_size() == viewport_size and image.save_png(output_path) == OK
	_assert("Root viewport capture %s / 原始根视口截图 %s" % [viewport_size, viewport_size], ok, "real root Window image saved and sized", "path=%s" % output_path, "Does not prove subjective readability.")


func _assert(title: String, passed: bool, basis: String, detail: String, not_proven: String) -> void:
	_results.append({"title": title, "passed": passed, "basis": basis, "detail": detail, "not_proven": not_proven})
	if not passed:
		_fail(title, basis, detail)


func _fail(title: String, basis: String, detail: String) -> void:
	_fatal = true
	push_error("%s | %s | %s" % [title, basis, detail])


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_PREFIX):
			var directory: String = argument.trim_prefix(OUTPUT_PREFIX)
			if DirAccess.dir_exists_absolute(directory):
				return directory
	return ""


func _write_results() -> void:
	if _output_directory.is_empty():
		return
	var file: FileAccess = FileAccess.open(_output_directory.path_join("results.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"task_id": "P4-CASE-01A-MINIMUM-FEEDBACK-IMPLEMENTATION-01", "results": _results}, "\t"))
		file.close()

