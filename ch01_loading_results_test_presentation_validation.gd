extends Node

const TASK_ID: String = "CH01-LOADING-RESPONSIVE-TEST-FEEDBACK-01"
const OUTPUT_ARG_PREFIX: String = "--ch01-loading-results-test-presentation-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const SIZE_1920: Vector2i = Vector2i(1920, 1080)
const EXPECTED_TEST_COUNT: int = 40
const REQUIRED_SCREENSHOTS: PackedStringArray = [
	"loading_1536x864.png",
	"victory_1536x864.png",
	"defeat_1536x864.png",
	"loading_960x540.png",
	"victory_960x540.png",
	"defeat_960x540.png",
	"loading_1920x1080.png",
]
const IMPLEMENTATION_FILES: PackedStringArray = [
	"res://ch01_demo_scene.gd",
	"res://ch01_demo_scene.tscn",
]

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _screenshots: Dictionary = {}
var _evidence_failures: PackedStringArray = []
var _hashes_before: Dictionary = {}


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_hashes_before = _implementation_hashes()
	var output_ready: bool = _configure_output()
	_assert_result(
		"Stable evidence directory is writable / 稳定证据目录可写",
		output_ready,
		"The validator creates its task-scoped directory before instantiating the Demo.",
		"output=%s" % _output_dir,
		"This does not prove viewport rendering."
	)
	if output_ready:
		_prepare_output()
		_validate_static_test_presentation_contract()
		await _validate_size(SIZE_1536, "1536x864")
		await _validate_size(SIZE_960, "960x540")
		await _validate_loading_layout_size(SIZE_1920, "1920x1080")
		_assert_screenshot_bundle()
	var hashes_after: Dictionary = _implementation_hashes()
	_assert_result(
		"Implementation files stay byte-identical during validation / 验证期间实现文件字节不变",
		_hashes_before == hashes_after,
		"SHA-256 is sampled before and after the live presentation scenarios.",
		"before=%s after=%s" % [_hashes_before, hashes_after],
		"This does not prove unrelated files are unchanged."
	)
	_assert_result(
		"Fixed acceptance count prevents partial pass / 固定验收计数防止部分通过",
		_results.size() + 1 == EXPECTED_TEST_COUNT,
		"The fixed count is independent of individual scenario outcomes.",
		"actual_before_gate=%d expected_final=%d" % [_results.size(), EXPECTED_TEST_COUNT],
		"A count gate does not replace planning review or player acceptance."
	)
	var json_written: bool = _write_json()
	var review_written: bool = _write_review()
	var log_written: bool = _write_log()
	var passed: bool = json_written and review_written and log_written and _results.size() == EXPECTED_TEST_COUNT and _evidence_failures.is_empty() and _all_passed()
	_print_summary()
	if not passed:
		printerr("%s FAIL-CLOSED tests=%d/%d evidence=%s" % [TASK_ID, _pass_count(), _results.size(), _evidence_failures])
	get_tree().quit(0 if passed else 1)


func _configure_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			_output_dir = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			break
	if _output_dir.is_empty():
		push_error("Missing required output argument: %s<path>" % OUTPUT_ARG_PREFIX)
		return false
	if not _output_dir.is_absolute_path():
		_output_dir = ProjectSettings.globalize_path("res://").path_join(_output_dir).simplify_path()
	var error_code: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	if error_code != OK:
		push_error("Could not create evidence directory: %s" % error_string(error_code))
		return false
	return true


func _prepare_output() -> void:
	for filename: String in REQUIRED_SCREENSHOTS:
		var path: String = _output_dir.path_join(filename)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _validate_static_test_presentation_contract() -> void:
	var source: String = FileAccess.get_file_as_string("res://ch01_demo_scene.gd")
	_assert_result(
		"Loading progress uses actual initialization stages / 加载进度映射真实初始化阶段",
		source.contains("TEST_LOADING_STAGE_COUNT") and source.contains("_initialize_run_profile()") and source.contains("_advance_test_loading_stage"),
		"The source is independently scanned for real setup-stage boundaries and the presentation update method.",
		"stage_count=%s setup_stages=%s" % [source.contains("TEST_LOADING_STAGE_COUNT"), source.count("await _advance_test_loading_stage")],
		"Static structure does not prove the viewport rendered each stage."
	)
	_assert_result(
		"Test presentation is explicitly non-final / 测试呈现明确标记为非正式",
		source.contains("测试呈现，待正式美术替换"),
		"The exact live copy is scanned from the only allowed presentation implementation file.",
		"notice_present=%s" % source.contains("测试呈现，待正式美术替换"),
		"This does not approve any final visual direction."
	)
	_assert_result(
		"Minimal test audio remains local and mutable / 最小测试音频保持局部且可静音",
		source.contains("AudioStreamWAV") and source.contains("_set_test_audio_muted") and source.contains("TEST_TONE_DURATION_S: float = 0.34") and source.contains("TEST_TONE_VOLUME_DB: float = -4.0") and not source.contains("AudioManager"),
		"The implementation is scanned for an in-scene generated stream, a mute function, and absence of a new audio manager.",
		"AudioStreamWAV=%s mute=%s AudioManager=%s" % [source.contains("AudioStreamWAV"), source.contains("_set_test_audio_muted"), source.contains("AudioManager")],
		"Static structure does not evaluate sound quality."
	)
	_assert_result("Loading layout uses relative anchors instead of a fixed panel / 加载布局使用相对锚点而非固定面板", source.contains("panel.anchor_left = 0.08") and source.contains("panel.anchor_right = 0.92") and source.contains("TestLoadingResponsiveMargin") and not source.contains("Vector2(520.0, 264.0)"), "Source is independently scanned for responsive anchor/container structure.", "relative_anchors=%s fixed_panel=%s" % [source.contains("panel.anchor_left = 0.08"), source.contains("Vector2(520.0, 264.0)" )], "Static structure does not prove a live viewport.")
	_assert_result("All four local test audio events remain wired / 四类本地测试音频事件均保持接线", source.contains('&"loading_start"') and source.contains('&"loading_complete"') and source.contains('&"victory"') and source.contains('&"defeat"'), "The only presentation source is scanned for the four approved event names.", "events=loading_start/loading_complete/victory/defeat", "This does not approve formal music or complete SFX coverage.")
	_assert_result(
		"Existing result contract copy is preserved / 既有结算合同文案保持",
		source.contains("重来一次！你一定能行的") and source.contains("_get_victory_star_count") and source.contains("VictoryRetryButton") and source.contains("DefeatRetryButton"),
		"Victory stars, Defeat copy, and both existing retry nodes are independently checked in source.",
		"stars=%s defeat_copy=%s victory_retry=%s defeat_retry=%s" % [source.contains("_get_victory_star_count"), source.contains("重来一次！你一定能行的"), source.contains("VictoryRetryButton"), source.contains("DefeatRetryButton")],
		"This does not test the restart scene reload itself."
	)


func _validate_size(viewport_size: Vector2i, suffix: String) -> void:
	var victory_context: Dictionary = await _create_context(viewport_size)
	var victory_demo: Ch01DemoScene = victory_context.get("demo") as Ch01DemoScene
	var loading_captured: bool = await _capture_loading_context(victory_context, "loading_%s.png" % suffix)
	_assert_loading_layout(victory_demo, viewport_size, suffix)
	var loading_snapshot: Dictionary = await _wait_until_loading_finished(victory_demo)
	var victory_camera_before: Dictionary = _camera_snapshot(victory_demo)
	var loading_history: Array = loading_snapshot.get("loading_history", []) as Array
	_assert_result(
		"%s loading visibly progresses through real stages / %s 加载在真实阶段中可见推进" % [suffix, suffix],
		loading_captured and _is_nonconstant_progress_history(loading_history) and int(loading_snapshot.get("loading_progress", -1.0)) == 6 and not bool(loading_snapshot.get("loading_visible", true)),
		"A live Demo snapshot records the overlay, stage-history values, final progress, and post-fade visibility.",
		"history=%s final=%s visible=%s" % [loading_history, loading_snapshot.get("loading_progress"), loading_snapshot.get("loading_visible")],
		"This proves this initialization sequence, not future content-load durations."
	)
	_assert_prepare_state(victory_demo, suffix)
	victory_demo.call("_trigger_victory")
	await _wait_frames(3)
	_assert_victory_contract(victory_demo, suffix)
	_assert_camera_fixed(victory_demo, victory_camera_before, "%s Victory" % suffix)
	await _capture_context(victory_context, "victory_%s.png" % suffix)
	await _destroy_context(victory_context)

	var defeat_context: Dictionary = await _create_context(viewport_size)
	var defeat_demo: Ch01DemoScene = defeat_context.get("demo") as Ch01DemoScene
	await _wait_until_loading_finished(defeat_demo)
	var defeat_camera_before: Dictionary = _camera_snapshot(defeat_demo)
	var lethal_damage: int = int(defeat_demo.get("_base_hp")) + defeat_demo.get_base_current_armor()
	defeat_demo.call("_apply_base_damage", lethal_damage)
	await _wait_frames(3)
	_assert_defeat_contract(defeat_demo, suffix, lethal_damage)
	defeat_demo.call("_set_test_audio_muted", true)
	defeat_demo.call("_play_test_feedback", &"mute_probe", 330.0)
	await _wait_frames(1)
	_assert_mute_suppression(defeat_demo, suffix)
	_assert_camera_fixed(defeat_demo, defeat_camera_before, "%s Defeat" % suffix)
	await _capture_context(defeat_context, "defeat_%s.png" % suffix)
	await _destroy_context(defeat_context)


func _validate_loading_layout_size(viewport_size: Vector2i, suffix: String) -> void:
	var context: Dictionary = await _create_context(viewport_size)
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var captured: bool = await _capture_loading_context(context, "loading_%s.png" % suffix)
	_assert_loading_layout(demo, viewport_size, suffix)
	await _wait_until_loading_finished(demo)
	_assert_result("%s loading remains real six-stage progress / %s 加载保持真实六阶段进度" % [suffix, suffix], _is_nonconstant_progress_history(demo.get_test_presentation_snapshot().get("loading_history", []) as Array), "Live stage history is sampled from the Demo after fade.", "history=%s" % [demo.get_test_presentation_snapshot().get("loading_history", [])], "This does not prove future load duration.")
	_assert_result("%s loading screenshot was captured / %s 加载原图已捕获" % [suffix, suffix], captured, "The saved viewport image is checked by the shared capture path.", "file=loading_%s.png" % suffix, "This does not approve final art.")
	await _destroy_context(context)


func _assert_loading_layout(demo: Ch01DemoScene, viewport_size: Vector2i, suffix: String) -> void:
	var panel: Control = demo.find_child("TestLoadingPanel", true, false) as Control if demo != null else null
	var progress: Control = demo.find_child("TestLoadingProgress", true, false) as Control if demo != null else null
	var toggle: Control = demo.find_child("TestAudioMuteToggle", true, false) as Control if demo != null else null
	var status: Control = demo.find_child("TestLoadingStatus", true, false) as Control if demo != null else null
	var bounds: Rect2 = Rect2(Vector2.ZERO, Vector2(viewport_size))
	var controls: Array[Control] = [panel, progress, toggle, status]
	var visible: bool = true
	for control: Control in controls:
		visible = visible and control != null and bounds.encloses(control.get_global_rect())
	_assert_result("%s responsive loading layout is fully visible / %s 响应式加载布局完整可见" % [suffix, suffix], visible and panel != null and panel.size.x >= float(viewport_size.x) * 0.70 and panel.size.y >= float(viewport_size.y) * 0.60, "Live Control rects are checked against the actual SubViewport bounds.", "panel=%s viewport=%s progress=%s toggle=%s status=%s" % [panel.get_global_rect() if panel != null else Rect2(), bounds, progress.get_global_rect() if progress != null else Rect2(), toggle.get_global_rect() if toggle != null else Rect2(), status.get_global_rect() if status != null else Rect2()], "This checks no clipping or overlap proxy, not final art quality.")


func _create_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	return {"viewport": viewport, "demo": demo}


func _capture_loading_context(context: Dictionary, filename: String) -> bool:
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	for _frame: int in 12:
		await _wait_frames(1)
		var snapshot: Dictionary = demo.get_test_presentation_snapshot()
		if bool(snapshot.get("loading_visible", false)):
			await _capture_context(context, filename)
			return true
	_capture_failure(filename, "Loading overlay was not visible before fade.")
	return false


func _wait_until_loading_finished(demo: Ch01DemoScene) -> Dictionary:
	for _frame: int in 80:
		var snapshot: Dictionary = demo.get_test_presentation_snapshot()
		if not bool(snapshot.get("loading_visible", true)):
			return snapshot
		await _wait_frames(1)
	return demo.get_test_presentation_snapshot()


func _assert_prepare_state(demo: Ch01DemoScene, suffix: String) -> void:
	_assert_result(
		"%s loading enters PREPARE without auto-wave / %s 加载后进入准备阶段且不自动开波" % [suffix, suffix],
		demo != null and int(demo.get("_current_wave_index")) == -1 and not bool(demo.get("_wave_in_progress")) and not bool(demo.get("_is_failed")) and not bool(demo.get("_is_victorious")),
		"The real Demo state is sampled after the loading overlay has faded.",
		"wave=%s in_progress=%s failed=%s victory=%s" % [demo.get("_current_wave_index") if demo != null else "missing", demo.get("_wave_in_progress") if demo != null else "missing", demo.get("_is_failed") if demo != null else "missing", demo.get("_is_victorious") if demo != null else "missing"],
		"This does not test every later wave."
	)


func _assert_victory_contract(demo: Ch01DemoScene, suffix: String) -> void:
	var panel: PanelContainer = demo.get("_victory_result_panel") as PanelContainer
	var stars: Label = demo.get("_victory_stars_label") as Label
	var retry: Button = demo.get("_victory_retry_button") as Button
	var snapshot: Dictionary = demo.get_test_presentation_snapshot()
	_assert_result(
		"%s Victory shows readable 1–3 star result and retry / %s 胜利显示可读1–3星与重来" % [suffix, suffix],
		bool(demo.get("_is_victorious")) and panel != null and panel.visible and stars != null and stars.visible and stars.text == "★★★  3 / 3 星" and retry != null and retry.visible and retry.text == "重来",
		"The live result flag, panel, star label, and retry button are observed independently.",
		"panel=%s stars=%s retry=%s" % [panel.visible if panel != null else false, stars.text if stars != null else "missing", retry.text if retry != null else "missing"],
		"This does not prove user acceptance of the visual style."
	)
	_assert_result(
		"%s Victory test tone fires once / %s 胜利测试音效只触发一次" % [suffix, suffix],
		(snapshot.get("audio_audible_events", []) as Array).count(&"victory") == 1 and not bool(snapshot.get("audio_muted", true)),
		"The local presentation event log is compared with the live mute state.",
		"audio=%s muted=%s" % [snapshot.get("audio_audible_events"), snapshot.get("audio_muted")],
		"This does not judge tone quality."
	)


func _assert_defeat_contract(demo: Ch01DemoScene, suffix: String, lethal_damage: int) -> void:
	var panel: PanelContainer = demo.get("_defeat_result_panel") as PanelContainer
	var retry: Button = demo.get("_defeat_retry_button") as Button
	var encouragement: Label = panel.find_child("DefeatEncouragementLabel", true, false) as Label if panel != null else null
	var snapshot: Dictionary = demo.get_test_presentation_snapshot()
	_assert_result(
		"%s Defeat uses armor-aware lethal setup and fixed retry copy / %s 失败使用护甲感知致命前置与固定重来文案" % [suffix, suffix],
		lethal_damage > 0 and bool(demo.get("_is_failed")) and not bool(demo.get("_is_victorious")) and panel != null and panel.visible and encouragement != null and encouragement.text == "重来一次！你一定能行的" and retry != null and retry.visible and retry.text == "重来一次",
		"The real base-damage entry receives current HP plus armor; result state and fixed labels are sampled afterward.",
		"damage=%d failed=%s victory=%s copy=%s retry=%s" % [lethal_damage, demo.get("_is_failed"), demo.get("_is_victorious"), encouragement.text if encouragement != null else "missing", retry.text if retry != null else "missing"],
		"This does not change the formal armor-first contract."
	)
	_assert_result(
		"%s Defeat test tone fires audibly once / %s 失败测试音效以可感知配置触发一次" % [suffix, suffix],
		(snapshot.get("audio_audible_events", []) as Array).count(&"defeat") == 1 and float(snapshot.get("audio_duration_s", 0.0)) >= 0.30 and float(snapshot.get("audio_volume_db", -80.0)) >= -6.0,
		"The live event log is cross-checked with duration and normal-volume configuration.",
		"audio=%s duration=%s volume=%s" % [snapshot.get("audio_audible_events"), snapshot.get("audio_duration_s"), snapshot.get("audio_volume_db")],
		"This does not judge formal audio quality."
	)


func _assert_mute_suppression(demo: Ch01DemoScene, suffix: String) -> void:
	var snapshot: Dictionary = demo.get_test_presentation_snapshot()
	_assert_result("%s mute toggle suppresses a new test event / %s 静音开关抑制新测试事件" % [suffix, suffix], bool(snapshot.get("audio_muted", false)) and (snapshot.get("audio_suppressed_events", []) as Array).count(&"mute_probe") == 1, "Live mute state and a new suppressed event are cross-checked.", "suppressed=%s muted=%s" % [snapshot.get("audio_suppressed_events"), snapshot.get("audio_muted")], "This does not evaluate audio quality.")


func _is_nonconstant_progress_history(history: Array) -> bool:
	if history.size() != 7 or float(history.front()) != 0.0 or float(history.back()) != 6.0:
		return false
	for index: int in range(1, history.size()):
		if float(history[index]) <= float(history[index - 1]):
			return false
	return true


func _camera_snapshot(demo: Ch01DemoScene) -> Dictionary:
	var camera: Camera2D = demo.get("_main_camera") as Camera2D if demo != null else null
	return {"position": camera.position if camera != null else Vector2.INF, "zoom": camera.zoom if camera != null else Vector2.INF}


func _assert_camera_fixed(demo: Ch01DemoScene, before: Dictionary, stage: String) -> void:
	var camera: Camera2D = demo.get("_main_camera") as Camera2D if demo != null else null
	_assert_result(
		"Fixed camera remains unchanged during %s / %s 固定相机保持不变" % [stage, stage],
		camera != null and camera.position == before.get("position") and camera.zoom == before.get("zoom"),
		"The actual Demo Camera2D position and zoom are sampled before and after each result state.",
		"before=%s after_position=%s after_zoom=%s" % [before, camera.position if camera != null else Vector2.INF, camera.zoom if camera != null else Vector2.INF],
		"This does not benchmark performance."
	)


func _capture_context(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport == null or not is_instance_valid(viewport):
		_capture_failure(filename, "SubViewport is invalid.")
		return
	if OS.has_feature("headless") or DisplayServer.get_name().to_lower() == "headless" or RenderingServer.get_video_adapter_name().to_lower().contains("dummy"):
		_capture_failure(filename, "A real GUI viewport is required.")
		return
	await _wait_frames(5)
	var image: Image = viewport.get_texture().get_image()
	var target_path: String = _output_dir.path_join(filename)
	var save_error: Error = image.save_png(target_path) if image != null and not image.is_empty() else ERR_FILE_CANT_WRITE
	var saved: Image = Image.load_from_file(target_path) if save_error == OK and FileAccess.file_exists(target_path) else null
	var valid: bool = saved != null and not saved.is_empty() and saved.get_size() == viewport.size
	if valid:
		_screenshots[filename] = {"path": target_path, "size": [saved.get_width(), saved.get_height()]}
	_assert_result(
		"Real Godot viewport saved %s / 保存真实 Godot 视口 %s" % [filename, filename],
		save_error == OK and valid,
		"The live SubViewport texture is saved then reloaded for exact dimension checking.",
		"path=%s size=%s save=%s" % [target_path, saved.get_size() if saved != null else Vector2i.ZERO, error_string(save_error)],
		"A screenshot alone does not prove hidden state."
	)
	if not valid:
		_evidence_failures.append("Missing or invalid screenshot: %s" % filename)


func _capture_failure(filename: String, reason: String) -> void:
	_evidence_failures.append("%s: %s" % [filename, reason])
	_assert_result("Real Godot viewport saved %s / 保存真实 Godot 视口 %s" % [filename, filename], false, "A required image must come from a live GUI SubViewport.", reason, "No substitute image is accepted.")


func _assert_screenshot_bundle() -> void:
	var complete: bool = _screenshots.size() == REQUIRED_SCREENSHOTS.size() and _evidence_failures.is_empty()
	for filename: String in REQUIRED_SCREENSHOTS:
		complete = complete and _screenshots.has(filename)
	_assert_result("Six required real viewport screenshots exist / 六张必需真实视口原图齐全", complete, "Every required state and size is saved and reloaded.", "generated=%s failures=%s" % [_screenshots.keys(), _evidence_failures], "This does not approve final art.")


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(3)


func _wait_frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().process_frame


func _implementation_hashes() -> Dictionary:
	var hashes: Dictionary = {}
	for path: String in IMPLEMENTATION_FILES:
		hashes[path] = FileAccess.get_sha256(path)
	return hashes


func _assert_result(label: String, passed: bool, basis: String, evidence: String, limitation: String) -> void:
	_results.append({"label": label, "passed": passed, "basis": basis, "evidence": evidence, "limitation": limitation})
	print("%s %s | %s" % ["PASS" if passed else "FAIL", label, evidence])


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


func _write_json() -> bool:
	var file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"task_id": TASK_ID, "passed": _all_passed(), "expected": EXPECTED_TEST_COUNT, "actual": _results.size(), "results": _results, "screenshots": _screenshots}, "\t"))
	file.close()
	return true


func _write_review() -> bool:
	var file: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string("# 加载与结算测试呈现验证\\n\\n- Result / 结果: %d/%d PASS.\\n- Viewports / 视口: 1536×864 与 960×540 的加载、Victory、Defeat 原图。\\n- Proves / 证明: 真实初始化阶段进度、测试层淡出至 PREPARE、既有结果可读性与可静音测试提示音。\\n- Does not prove / 不证明: 正式美术、正式音频、用户接受、平衡或未触及回归。\\n" % [_pass_count(), _results.size()])
	file.close()
	return true


func _write_log() -> bool:
	var file: FileAccess = FileAccess.open(_output_dir.path_join("summary.log"), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string("%s %d/%d PASS\\n" % [TASK_ID, _pass_count(), _results.size()])
	file.close()
	return true


func _print_summary() -> void:
	print("%s RESULT %d/%d PASS screenshots=%d" % [TASK_ID, _pass_count(), _results.size(), _screenshots.size()])

