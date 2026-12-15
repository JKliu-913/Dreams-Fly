extends Node

const TASK_ID: String = "CH01-P0-MINIMUM-VISUAL-FEEDBACK-COMPLETION-01-COOLDOWN-RECOVERY"
const OUTPUT_ARG_PREFIX: String = "--ch01-p0-visual-feedback-cooldown-recovery-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const VIEWPORT_SIZES: Array[Vector2i] = [Vector2i(1536, 864), Vector2i(960, 540)]
const EXPECTED_TEST_COUNT: int = 9

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _screenshots: Dictionary[String, Dictionary] = {}


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var writable: bool = _configure_output()
	_assert_result("Stable cooldown-recovery evidence directory is writable / 稳定冷却恢复证据目录可写", writable, "The recovery fixture owns its stable output directory.", "output=%s" % _output_dir)
	if writable:
		_prepare_output()
		for viewport_size: Vector2i in VIEWPORT_SIZES:
			await _validate_cross_zero(viewport_size)
		_assert_result("Two required cooldown-recovery viewports are present / 两张必需冷却恢复视口原图齐全", _screenshots.size() == VIEWPORT_SIZES.size(), "Each recovery screenshot is saved from a live Godot SubViewport and reopened.", "screenshots=%s" % _screenshots)
	_assert_result("Fixed recovery acceptance count prevents partial pass / 固定恢复验收计数防止部分通过", _results.size() + 1 == EXPECTED_TEST_COUNT, "The count gate is independent from the business assertions.", "actual_before_gate=%d expected=%d" % [_results.size(), EXPECTED_TEST_COUNT])
	var outputs_written: bool = _write_outputs()
	var passed: bool = outputs_written and _results.size() == EXPECTED_TEST_COUNT and _all_passed()
	print("%s %s tests=%d/%d" % [TASK_ID, "PASS" if passed else "FAIL-CLOSED", _pass_count(), _results.size()])
	get_tree().quit(0 if passed else 1)


func _validate_cross_zero(viewport_size: Vector2i) -> void:
	var suffix: String = "%dx%d" % [viewport_size.x, viewport_size.y]
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Node = DEMO_SCENE.instantiate()
	viewport.add_child(demo)
	await _wait_until_loading_finished(demo)
	var camera_before: Dictionary = _camera_state(demo)
	var hero_input: Node = demo.get("_hero_card_hud_input") as Node
	var deployed: bool = hero_input != null and bool(hero_input.call("begin_deploy")) and bool(hero_input.call("confirm_deploy_at", Vector2(602.0, 610.0)))
	var hero_controller: Node = demo.get("_hero_card_controller") as Node
	var hero_manager: HeroCardManager = hero_controller.call("get_manager") as HeroCardManager if hero_controller != null else null
	var hero: Node = hero_manager.get_hero() if hero_manager != null else null
	if hero != null:
		hero.call("take_damage", 999)
	await _wait_frames(1)
	var positive_cooldown: float = float(hero_controller.call("get_cooldown_remaining")) if hero_controller != null else 0.0
	var observed_before_completion: Dictionary = demo.call("get_minimum_visual_feedback_snapshot") as Dictionary
	if hero_controller != null:
		hero_controller.call("tick", positive_cooldown)
	demo.call("_observe_hero_redeploy_ready")
	await _wait_frames(1)
	var completed_snapshot: Dictionary = demo.call("get_minimum_visual_feedback_snapshot") as Dictionary
	var ready_event_count: int = _feedback_event_count(completed_snapshot, &"hero_redeploy_ready")
	_assert_result("%s real Hero cooldown is observed above zero before completion / %s 真实英雄冷却完成前已观察到正值" % [suffix, suffix], deployed and positive_cooldown > 0.0 and float(observed_before_completion.get("last_cooldown_remaining", 0.0)) > 0.0, "A live Hero death enters the production cooldown and the Demo processes one real frame before the test completes it.", "deployed=%s cooldown=%f snapshot=%s" % [deployed, positive_cooldown, observed_before_completion])
	_assert_result("%s cross-zero produces exactly one visible redeploy-ready feedback / %s 冷却跨零恰好产生一次可见重新部署反馈" % [suffix, suffix], hero_controller != null and hero_controller.call("get_manager_state_name") == &"ready" and is_zero_approx(float(hero_controller.call("get_cooldown_remaining"))) and ready_event_count == 1 and bool(completed_snapshot.get("hero_redeploy_visible", false)) and String(completed_snapshot.get("hero_redeploy_text", "")).contains("重新部署"), "The real Hero cooldown is advanced from its observed positive value to zero before the presentation-only event record is read.", "state=%s cooldown=%s events=%d snapshot=%s" % [hero_controller.call("get_manager_state_name") if hero_controller != null else &"missing", hero_controller.call("get_cooldown_remaining") if hero_controller != null else -1.0, ready_event_count, completed_snapshot])
	await _capture_viewport(viewport, "hero_redeploy_ready_%s.png" % suffix)
	_assert_result("%s fixed camera remains unchanged through cooldown feedback / %s 冷却反馈过程固定相机不变" % [suffix, suffix], _camera_state(demo) == camera_before, "The live Camera2D state is sampled before Hero death and after the cross-zero feedback.", "before=%s after=%s" % [camera_before, _camera_state(demo)])
	viewport.queue_free()
	await _wait_frames(2)


func _wait_until_loading_finished(demo: Node) -> void:
	for _frame: int in 120:
		var presentation: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
		if not bool(presentation.get("loading_visible", true)):
			return
		await _wait_frames(1)


func _feedback_event_count(snapshot: Dictionary, event_id: StringName) -> int:
	var count: int = 0
	for candidate: Variant in snapshot.get("events", []) as Array:
		if (candidate as Dictionary).get("event_id", &"") == event_id:
			count += 1
	return count


func _camera_state(demo: Node) -> Dictionary:
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	return {"position": camera.position if camera != null else Vector2.ZERO, "zoom": camera.zoom if camera != null else Vector2.ZERO}


func _capture_viewport(viewport: SubViewport, filename: String) -> void:
	if viewport == null or OS.has_feature("headless"):
		return
	await _wait_frames(4)
	var path: String = _output_dir.path_join(filename)
	var image: Image = viewport.get_texture().get_image()
	var save_error: Error = image.save_png(path) if image != null and not image.is_empty() else ERR_FILE_CANT_WRITE
	var saved: Image = Image.load_from_file(path) if save_error == OK else null
	if saved != null and not saved.is_empty() and saved.get_size() == viewport.size and FileAccess.get_file_as_bytes(path).size() > 1000:
		_screenshots[filename] = {"path": path, "size": [saved.get_width(), saved.get_height()], "real_godot_viewport": true}


func _wait_frames(frame_count: int) -> void:
	for _frame: int in frame_count:
		await get_tree().process_frame


func _configure_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			_output_dir = argument.trim_prefix(OUTPUT_ARG_PREFIX)
			break
	if _output_dir.is_empty():
		printerr("%s requires %s<stable-output-dir>" % [TASK_ID, OUTPUT_ARG_PREFIX])
		return false
	return DirAccess.make_dir_recursive_absolute(_output_dir) == OK


func _prepare_output() -> void:
	for filename: String in ["hero_redeploy_ready_1536x864.png", "hero_redeploy_ready_960x540.png", "results.json", "review.md"]:
		var path: String = _output_dir.path_join(filename)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _write_outputs() -> bool:
	var payload: Dictionary = {"task_id": TASK_ID, "expected_test_count": EXPECTED_TEST_COUNT, "tests": _results, "pass_count": _pass_count(), "screenshots": _screenshots, "scope": "single structured cooldown cross-zero recovery; no full matrix rerun"}
	var file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload, "\t") + "\n")
	file.close()
	var review: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	if review == null:
		return false
	review.store_string("# Cooldown Cross-Zero Recovery / 冷却跨零缩小恢复\n\n- Result / 结果: %d/%d PASS.\n- PASS proves / 通过证明: after a real positive cooldown frame, crossing to zero displays exactly one graybox redeploy-ready feedback without moving the camera.\n- Does not prove / 不证明: complete GUI matrix rerun, final UI art, player readability, audio acceptance, or user acceptance.\n" % [_pass_count(), _results.size()])
	review.close()
	return FileAccess.file_exists(_output_dir.path_join("results.json")) and FileAccess.file_exists(_output_dir.path_join("review.md"))


func _assert_result(label: String, passed: bool, independent_basis: String, evidence: String) -> void:
	_results.append({"acceptance_target": label, "passed": passed, "independent_basis": independent_basis, "output_evidence": evidence, "does_not_prove": "Formal art, full-matrix rerun, audio acceptance, or user acceptance."})
	print("%s %s" % ["PASS" if passed else "FAIL", label])


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			return false
	return true


func _pass_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("passed", false)):
			count += 1
	return count

