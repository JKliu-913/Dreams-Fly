extends Node

const TASK_ID: String = "CH01-AUDIO-TEST-INTERFACE-01"
const OUTPUT_ARG_PREFIX: String = "--ch01-audio-test-interface-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const REQUIRED_SCREENSHOTS: PackedStringArray = ["prepare_1536x864.png", "battle_960x540.png"]
const EXPECTED_TEST_COUNT: int = 15

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _screenshots: Dictionary = {}


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var ready: bool = _configure_output()
	_assert_result("Stable audio evidence directory is writable / 稳定音频证据目录可写", ready, "The validator owns a task-scoped output path.", "output=%s" % _output_dir)
	if ready:
		_prepare_output()
		await _validate_prepare_and_events()
		await _validate_terminal_and_mute_states()
		_assert_result("Required real viewports are present / 必需真实视口原图齐全", _screenshots.size() == REQUIRED_SCREENSHOTS.size(), "Each saved image is reloaded after capture.", "screenshots=%s" % _screenshots.keys())
	_assert_result("Fixed acceptance count prevents partial pass / 固定验收计数防止部分通过", _results.size() + 1 == EXPECTED_TEST_COUNT, "The count is independent from individual outcomes.", "actual_before_gate=%d expected=%d" % [_results.size(), EXPECTED_TEST_COUNT])
	var written: bool = _write_outputs()
	var passed: bool = written and _results.size() == EXPECTED_TEST_COUNT and _all_passed()
	print("%s %s tests=%d/%d" % [TASK_ID, "PASS" if passed else "FAIL-CLOSED", _pass_count(), _results.size()])
	get_tree().quit(0 if passed else 1)


func _validate_prepare_and_events() -> void:
	var context: Dictionary = await _create_context(Vector2i(1536, 864))
	var demo: Node = context.get("demo") as Node
	await _wait_until_loading_finished(demo)
	var prepare_snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	_assert_result("PREPARE starts local test music / 准备阶段启动本地测试音乐", prepare_snapshot.get("music_state") == &"prepare" and bool(prepare_snapshot.get("music_playing", false)), "The live Demo snapshot exposes its scene-local music state and player state.", "snapshot=%s" % prepare_snapshot)
	await _capture_context(context, "prepare_1536x864.png")
	var success: bool = bool(demo.call("_try_place_antibody_node", Vector2(602.0, 480.0), true))
	var balance_after_success: int = int(demo.call("get_economy_balance"))
	var rejected: bool = not bool(demo.call("_try_place_antibody_node", Vector2(850.0, 400.0), true))
	var balance_after_rejected: int = int(demo.call("get_economy_balance"))
	var events_after_place: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var counts_after_place: Dictionary = events_after_place.get("audio_event_counts", {}) as Dictionary
	_assert_result("Real legal placement plays success SFX / 真实合法放置触发成功音效", success and int(counts_after_place.get(&"tower_place_success", 0)) >= 1, "A real Demo placement spends through its existing placement entry then records the scene-local SFX event.", "success=%s counts=%s" % [success, counts_after_place])
	_assert_result("Real illegal placement preserves balance and plays rejection SFX / 真实非法放置不扣费并触发拒绝音效", rejected and balance_after_rejected == balance_after_success and int(counts_after_place.get(&"tower_place_rejected", 0)) >= 1, "The existing placement entry and EconomyService balance are sampled after the blocked attempt.", "rejected=%s balance=%d/%d counts=%s" % [rejected, balance_after_success, balance_after_rejected, counts_after_place])
	var started: bool = await _start_wave_and_wait_for_enemy(demo)
	var battle_snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var battle_counts: Dictionary = battle_snapshot.get("audio_event_counts", {}) as Dictionary
	_assert_result("Wave start switches to BATTLE music and emits SFX / 开波切换战斗音乐并触发音效", started and battle_snapshot.get("music_state") == &"battle" and bool(battle_snapshot.get("music_playing", false)) and int(battle_counts.get(&"wave_start", 0)) >= 1, "The production wave entry is used before reading the music/SFX snapshot.", "snapshot=%s" % battle_snapshot)
	var enemy: Node2D = _first_live_enemy(demo)
	if enemy != null:
		demo.call("_on_enemy_died", enemy)
	await _wait_frames(2)
	var kill_snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var kill_counts: Dictionary = kill_snapshot.get("audio_event_counts", {}) as Dictionary
	_assert_result("Real kill reward emits throttled SFX / 真实击杀奖励触发节流音效", enemy != null and int(kill_counts.get(&"enemy_kill_reward", 0)) >= 1, "A spawned production enemy is resolved through the existing death entry.", "enemy=%s counts=%s" % [enemy, kill_counts])
	var armor_before: int = int(demo.call("get_base_current_armor"))
	demo.call("_apply_base_damage", 1)
	await _wait_frames(1)
	var base_snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var base_counts: Dictionary = base_snapshot.get("audio_event_counts", {}) as Dictionary
	_assert_result("Real base damage emits SFX without changing armor-first contract / 真实主城受击触发音效且保持护甲优先合同", armor_before >= int(demo.call("get_base_current_armor")) and int(base_counts.get(&"base_hit", 0)) >= 1, "The existing armor-first base-damage entry is exercised once and the event log is observed.", "armor_before=%d armor_after=%s counts=%s" % [armor_before, demo.call("get_base_current_armor"), base_counts])
	await _destroy_context(context)


func _validate_terminal_and_mute_states() -> void:
	var victory_context: Dictionary = await _create_context(Vector2i(960, 540))
	var victory_demo: Node = victory_context.get("demo") as Node
	await _wait_until_loading_finished(victory_demo)
	victory_demo.call("_trigger_victory")
	await _wait_frames(2)
	var victory_snapshot: Dictionary = victory_demo.call("get_test_presentation_snapshot") as Dictionary
	var victory_counts: Dictionary = victory_snapshot.get("audio_event_counts", {}) as Dictionary
	_assert_result("Victory stops test music and emits result SFX / 胜利停止测试音乐并触发结算音效", victory_snapshot.get("music_state") == &"victory" and not bool(victory_snapshot.get("music_playing", true)) and int(victory_counts.get(&"victory", 0)) >= 1, "The existing Victory entry drives both the result state and the test-audio boundary.", "snapshot=%s" % victory_snapshot)
	await _capture_context(victory_context, "battle_960x540.png")
	victory_demo.call("_set_test_audio_muted", true)
	victory_demo.call("_play_test_sfx", &"mute_probe", 330.0)
	await _wait_frames(1)
	var muted_snapshot: Dictionary = victory_demo.call("get_test_presentation_snapshot") as Dictionary
	var suppressed: Array = muted_snapshot.get("audio_suppressed_events", []) as Array
	_assert_result("Unified mute stops music and suppresses subsequent SFX / 统一静音停止音乐并抑制后续音效", bool(muted_snapshot.get("audio_muted", false)) and not bool(muted_snapshot.get("music_playing", true)) and suppressed.has(&"mute_probe"), "The existing mute entry is toggled before a new scene-local SFX event.", "snapshot=%s" % muted_snapshot)
	victory_demo.call("_set_test_audio_muted", false)
	victory_demo.call("_set_test_music_state", &"prepare")
	await _wait_frames(1)
	var resumed_snapshot: Dictionary = victory_demo.call("get_test_presentation_snapshot") as Dictionary
	_assert_result("Unmute can resume replaceable test music / 解除静音后可恢复可替换测试音乐", not bool(resumed_snapshot.get("audio_muted", true)) and resumed_snapshot.get("music_state") == &"prepare" and bool(resumed_snapshot.get("music_playing", false)), "The same scene-local music interface restarts after the unified mute is cleared.", "snapshot=%s" % resumed_snapshot)
	await _destroy_context(victory_context)

	var defeat_context: Dictionary = await _create_context(Vector2i(960, 540))
	var defeat_demo: Node = defeat_context.get("demo") as Node
	await _wait_until_loading_finished(defeat_demo)
	var lethal_damage: int = int(defeat_demo.get("_base_hp")) + int(defeat_demo.call("get_base_current_armor"))
	defeat_demo.call("_apply_base_damage", lethal_damage)
	await _wait_frames(2)
	var defeat_snapshot: Dictionary = defeat_demo.call("get_test_presentation_snapshot") as Dictionary
	var defeat_counts: Dictionary = defeat_snapshot.get("audio_event_counts", {}) as Dictionary
	_assert_result("Defeat stops test music and emits result SFX / 失败停止测试音乐并触发结算音效", bool(defeat_demo.get("_is_failed")) and defeat_snapshot.get("music_state") == &"defeat" and not bool(defeat_snapshot.get("music_playing", true)) and int(defeat_counts.get(&"defeat", 0)) >= 1, "The real armor-aware base-damage entry reaches the existing Defeat state.", "damage=%d snapshot=%s" % [lethal_damage, defeat_snapshot])
	await _destroy_context(defeat_context)


func _start_wave_and_wait_for_enemy(demo: Node) -> bool:
	demo.call("_start_next_wave")
	for _frame: int in 30:
		if _first_live_enemy(demo) != null:
			return true
		await _wait_frames(1)
	return false


func _first_live_enemy(demo: Node) -> Node2D:
	var enemies: Array = demo.get("_enemies") as Array
	for candidate: Variant in enemies:
		if candidate is Node2D and is_instance_valid(candidate):
			return candidate as Node2D
	return null


func _create_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Node = DEMO_SCENE.instantiate()
	viewport.add_child(demo)
	return {"viewport": viewport, "demo": demo}


func _wait_until_loading_finished(demo: Node) -> void:
	for _frame: int in 100:
		var snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
		if not bool(snapshot.get("loading_visible", true)):
			return
		await _wait_frames(1)


func _capture_context(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport == null or OS.has_feature("headless"):
		return
	await _wait_frames(4)
	var path: String = _output_dir.path_join(filename)
	var image: Image = viewport.get_texture().get_image()
	var error_code: Error = image.save_png(path) if image != null and not image.is_empty() else ERR_FILE_CANT_WRITE
	var saved: Image = Image.load_from_file(path) if error_code == OK else null
	if saved != null and not saved.is_empty() and saved.get_size() == viewport.size:
		_screenshots[filename] = {"path": path, "size": [saved.get_width(), saved.get_height()]}
	_assert_result("Real Godot viewport saved %s / 保存真实 Godot 视口 %s" % [filename, filename], saved != null and not saved.is_empty() and saved.get_size() == viewport.size, "The live SubViewport image is saved and reloaded.", "path=%s size=%s" % [path, saved.get_size() if saved != null else Vector2i.ZERO])


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null:
		viewport.queue_free()
	await _wait_frames(2)


func _wait_frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().process_frame


func _configure_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			_output_dir = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
	if _output_dir.is_empty():
		push_error("Missing output argument: %s<path>" % OUTPUT_ARG_PREFIX)
		return false
	return DirAccess.make_dir_recursive_absolute(_output_dir) == OK


func _prepare_output() -> void:
	for filename: String in REQUIRED_SCREENSHOTS:
		var path: String = _output_dir.path_join(filename)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _assert_result(name: String, passed: bool, basis: String, evidence: String) -> void:
	_results.append({"name": name, "passed": passed, "basis": basis, "evidence": evidence})
	print("%s %s :: %s" % ["PASS" if passed else "FAIL", name, evidence])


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


func _write_outputs() -> bool:
	var results_path: String = _output_dir.path_join("results.json")
	var review_path: String = _output_dir.path_join("review.md")
	var results_file: FileAccess = FileAccess.open(results_path, FileAccess.WRITE)
	var review_file: FileAccess = FileAccess.open(review_path, FileAccess.WRITE)
	if results_file == null or review_file == null:
		return false
	results_file.store_string(JSON.stringify({"task_id": TASK_ID, "expected": EXPECTED_TEST_COUNT, "passed": _pass_count(), "results": _results}, "\t") + "\n")
	review_file.store_string("# 音乐与事件音效测试接口验证\n\n- 结果：%d/%d\n- 自动证据只证明场景内测试音乐／音效的触发、切换、静音与替换边界；不证明正式音乐品质或用户听感。\n" % [_pass_count(), EXPECTED_TEST_COUNT])
	return true

