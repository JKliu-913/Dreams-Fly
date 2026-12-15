extends Node

const TASK_ID: String = "CH01-AUDIO-MUSIC-ATTACK-HIT-SYNC-01"
const OUTPUT_ARG_PREFIX: String = "--ch01-audio-music-attack-hit-sync-output="
const RECOVERY_OUTPUT_ARG_PREFIX: String = "--ch01-audio-music-attack-hit-sync-recovery-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const DEFAULT_ENEMY_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const LEGAL_TOWER_POINT: Vector2 = Vector2(602.0, 480.0)
const ILLEGAL_TOWER_POINT: Vector2 = Vector2(850.0, 400.0)
const HERO_PATH_PROGRESS: float = 648.0
const HERO_TARGET_DISTANCE: float = 220.0
const EXPECTED_TEST_COUNT: int = 19
const RECOVERY_EXPECTED_TEST_COUNT: int = 2
const REQUIRED_SCREENSHOTS: PackedStringArray = ["prepare_1536x864.png", "battle_960x540.png"]

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _screenshots: Dictionary = {}
var _is_recovery_run: bool = false


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	if _configure_recovery_output():
		_prepare_output()
		await _validate_invalidated_tower_projectile_recovery()
		_assert_result("Recovery acceptance count prevents partial pass / 恢复固定验收计数防止部分通过", _results.size() + 1 == RECOVERY_EXPECTED_TEST_COUNT, "The reduced recovery entry has one focused scenario plus an independent count gate.", "actual_before_gate=%d expected=%d" % [_results.size(), RECOVERY_EXPECTED_TEST_COUNT])
		var recovery_written: bool = _write_outputs()
		var recovery_passed: bool = recovery_written and _results.size() == RECOVERY_EXPECTED_TEST_COUNT and _all_passed()
		print("%s %s recovery_tests=%d/%d" % [TASK_ID, "PASS" if recovery_passed else "FAIL-CLOSED", _pass_count(), _results.size()])
		get_tree().quit(0 if recovery_passed else 1)
		return
	var ready: bool = _configure_output()
	_assert_result("Stable audio-sync evidence directory is writable / 稳定音频同步证据目录可写", ready, "The validator owns a task-scoped output path.", "output=%s" % _output_dir)
	if ready:
		_prepare_output()
		await _validate_music_and_combat_audio()
		await _validate_terminal_music_states()
		_assert_result("Required real viewports are present / 必需真实视口原图齐全", _screenshots.size() == REQUIRED_SCREENSHOTS.size(), "Each saved live SubViewport image is reopened at its expected size.", "screenshots=%s" % [_screenshots.keys()])
	_assert_result("Fixed acceptance count prevents partial pass / 固定验收计数防止部分通过", _results.size() + 1 == EXPECTED_TEST_COUNT, "The count gate is independent from individual outcomes.", "actual_before_gate=%d expected=%d" % [_results.size(), EXPECTED_TEST_COUNT])
	var written: bool = _write_outputs()
	var passed: bool = written and _results.size() == EXPECTED_TEST_COUNT and _all_passed()
	print("%s %s tests=%d/%d" % [TASK_ID, "PASS" if passed else "FAIL-CLOSED", _pass_count(), _results.size()])
	get_tree().quit(0 if passed else 1)


func _validate_music_and_combat_audio() -> void:
	var context: Dictionary = await _create_context(Vector2i(1536, 864))
	var demo: Node = context.get("demo") as Node
	await _wait_until_loading_finished(demo)
	demo.set_process(false)
	var prepare_snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	_assert_result("Prepare music exposes a repeatable 16-step test phrase / 准备音乐暴露可重复的16步测试乐句", prepare_snapshot.get("music_state") == &"prepare" and bool(prepare_snapshot.get("music_playing", false)) and is_equal_approx(float(prepare_snapshot.get("music_loop_duration_s", 0.0)), 3.2) and int(prepare_snapshot.get("music_phrase_step_count", 0)) == 16 and bool(prepare_snapshot.get("music_is_test_only", false)), "The scene-local stream reports an explicit beat-and-melody phrase contract rather than a final music claim.", "snapshot=%s" % prepare_snapshot)
	await _capture_context(context, "prepare_1536x864.png")
	var initial_camera: Camera2D = demo.get("_main_camera") as Camera2D
	var camera_position_before: Vector2 = initial_camera.position if initial_camera != null else Vector2.INF
	var camera_zoom_before: Vector2 = initial_camera.zoom if initial_camera != null else Vector2.INF
	var placed: bool = bool(demo.call("_try_place_antibody_node", LEGAL_TOWER_POINT, true))
	var balance_after_place: int = int(demo.call("get_economy_balance"))
	var rejected: bool = not bool(demo.call("_try_place_antibody_node", ILLEGAL_TOWER_POINT, true))
	var balance_after_reject: int = int(demo.call("get_economy_balance"))
	var placement_snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var placement_counts: Dictionary = placement_snapshot.get("audio_event_counts", {}) as Dictionary
	_assert_result("Legal and illegal placement preserve existing sound and economy boundaries / 合法与非法放置保持既有声音和经济边界", placed and rejected and balance_after_place == balance_after_reject and int(placement_counts.get(&"tower_place_success", 0)) == 1 and int(placement_counts.get(&"tower_place_rejected", 0)) >= 1, "The existing Demo placement entry remains the sole source of placement and EconomyService observations.", "placed=%s rejected=%s balance=%d/%d counts=%s" % [placed, rejected, balance_after_place, balance_after_reject, placement_counts])
	var wave_started: bool = await _start_wave(demo)
	var battle_snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	_assert_result("Real wave start enters battle music and keeps UI event separation / 真实开波进入战斗音乐并保持界面事件分离", wave_started and battle_snapshot.get("music_state") == &"battle" and bool(battle_snapshot.get("music_playing", false)) and int((battle_snapshot.get("audio_event_counts", {}) as Dictionary).get(&"wave_start", 0)) == 1, "The production wave entry changes music state; it is not a substitute for attack or hit audio.", "snapshot=%s" % battle_snapshot)
	var towers: Array = demo.call("_get_managed_towers") as Array
	var tower: Node2D = towers[0] as Node2D if not towers.is_empty() else null
	var tower_enemy: Node2D = _spawn_and_position_enemy_for_source(demo, tower, 0.0)
	var tower_before: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var tower_before_counts: Dictionary = tower_before.get("audio_event_counts", {}) as Dictionary
	var tower_fired: bool = _run_tower_fire(tower, tower_enemy)
	await _wait_frames(1)
	var tower_after_fire: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var tower_fire_counts: Dictionary = tower_after_fire.get("audio_event_counts", {}) as Dictionary
	_assert_result("Tower fire SFX follows one real projectile emission / 塔开火音效跟随一次真实投射物发射", tower_fired and int(tower_fire_counts.get(&"tower_projectile_fired", 0)) == int(tower_before_counts.get(&"tower_projectile_fired", 0)) + 1 and int(tower_fire_counts.get(&"tower_projectile_hit", 0)) == int(tower_before_counts.get(&"tower_projectile_hit", 0)), "AntibodyEmissionNode emits the existing projectile_fired signal only after a real projectile exists.", "fired=%s counts=%s" % [tower_fired, tower_fire_counts])
	var tower_hit_before: int = int(tower_fire_counts.get(&"tower_projectile_hit", 0))
	var tower_impact: bool = await _advance_tower_until_impact(tower, tower_enemy)
	var tower_after_impact: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var tower_hit_counts: Dictionary = tower_after_impact.get("audio_event_counts", {}) as Dictionary
	_assert_result("Tower hit SFX follows first-body damage settlement once / 塔命中音效仅跟随首次身体伤害结算一次", tower_impact and int(tower_hit_counts.get(&"tower_projectile_hit", 0)) == tower_hit_before + 1 and _history_order_is_valid(tower_after_impact.get("audio_event_history", []) as Array, &"tower_projectile_fired", &"tower_projectile_hit"), "The hit_vfx_spawned signal is emitted only after the existing first-body take_damage settlement.", "impact=%s counts=%s history=%s" % [tower_impact, tower_hit_counts, tower_after_impact.get("audio_event_history", [])])
	var tower_ready_after_impact: bool = await _wait_for_tower_cooldown(tower)
	var invalid_enemy: Node2D = _spawn_and_position_enemy_for_source(demo, tower, 16.0)
	var invalid_hit_before: int = int(tower_hit_counts.get(&"tower_projectile_hit", 0))
	var invalid_fire_before: int = int(tower_hit_counts.get(&"tower_projectile_fired", 0))
	var invalid_fired: bool = _run_tower_fire(tower, invalid_enemy)
	if invalid_enemy != null:
		invalid_enemy.queue_free()
	await _wait_for_invalid_projectile_cleanup(tower)
	var invalid_snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var invalid_counts: Dictionary = invalid_snapshot.get("audio_event_counts", {}) as Dictionary
	_assert_result("Invalidated projectile target produces no hit SFX / 投射物目标失效时不产生命中音效", tower_ready_after_impact and invalid_fired and int(invalid_counts.get(&"tower_projectile_fired", 0)) == invalid_fire_before + 1 and int(invalid_counts.get(&"tower_projectile_hit", 0)) == invalid_hit_before, "The real projectile cleanup path is exercised only after its own fire event and target deletion.", "ready=%s fired=%s fire_before=%d hit_before=%d snapshot=%s" % [tower_ready_after_impact, invalid_fired, invalid_fire_before, invalid_hit_before, invalid_snapshot])
	var hero_controller: Node = demo.get("_hero_card_controller") as Node
	var hero_ready: bool = _deploy_real_hero(demo, hero_controller)
	var hero_enemy: Node2D = _spawn_enemy_near_hero(demo, hero_controller)
	if hero_controller != null:
		hero_controller.call("tick", 1.0)
	var hero_before: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var hero_before_counts: Dictionary = hero_before.get("audio_event_counts", {}) as Dictionary
	var hero_projectile: bool = await _wait_for_event_count(demo, &"hero_projectile_fired", int(hero_before_counts.get(&"hero_projectile_fired", 0)) + 1, 90)
	var hero_after_fire: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var hero_fire_counts: Dictionary = hero_after_fire.get("audio_event_counts", {}) as Dictionary
	_assert_result("Hero fire SFX follows an actual visual projectile spawn / 英雄射击音效跟随真实可见投射物生成", hero_ready and hero_enemy != null and hero_projectile and int(hero_fire_counts.get(&"hero_projectile_fired", 0)) == int(hero_before_counts.get(&"hero_projectile_fired", 0)) + 1, "HeroCardShooterVisualBinder emits visual_projectile_aimed only after its authorized projectile is spawned.", "hero_ready=%s enemy=%s counts=%s" % [hero_ready, hero_enemy != null, hero_fire_counts])
	var hero_hit_before: int = int(hero_fire_counts.get(&"hero_projectile_hit", 0))
	var hero_impact: bool = await _wait_for_event_count(demo, &"hero_projectile_hit", hero_hit_before + 1, 150)
	var hero_after_impact: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var hero_hit_counts: Dictionary = hero_after_impact.get("audio_event_counts", {}) as Dictionary
	_assert_result("Hero hit SFX follows body impact and settlement once / 英雄命中音效跟随身体命中及结算一次", hero_impact and int(hero_hit_counts.get(&"hero_projectile_hit", 0)) == hero_hit_before + 1 and _history_order_is_valid(hero_after_impact.get("audio_event_history", []) as Array, &"hero_projectile_fired", &"hero_projectile_hit"), "The existing visual_projectile_impacted signal is emitted after apply_projectile_damage succeeds.", "impact=%s counts=%s history=%s" % [hero_impact, hero_hit_counts, hero_after_impact.get("audio_event_history", [])])
	var kill_enemy: Node2D = _first_live_enemy(demo)
	if kill_enemy != null:
		demo.call("_on_enemy_died", kill_enemy)
	await _wait_frames(1)
	var kill_snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var kill_counts: Dictionary = kill_snapshot.get("audio_event_counts", {}) as Dictionary
	_assert_result("Kill reward remains distinct from projectile-hit audio / 击杀奖励继续与投射物命中音效分离", kill_enemy != null and int(kill_counts.get(&"enemy_kill_reward", 0)) >= 1 and int(kill_counts.get(&"enemy_kill_reward", 0)) != int(kill_counts.get(&"tower_projectile_hit", 0)) + int(kill_counts.get(&"hero_projectile_hit", 0)), "The reward transaction entry still owns reward feedback; combat hit identifiers remain separate.", "counts=%s" % kill_counts)
	var armor_before: int = int(demo.call("get_base_current_armor"))
	demo.call("_apply_base_damage", 1)
	await _wait_frames(1)
	var base_snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	_assert_result("Base-hit audio preserves armor-first damage contract / 主城受击音效保持护甲优先伤害合同", armor_before >= int(demo.call("get_base_current_armor")) and int((base_snapshot.get("audio_event_counts", {}) as Dictionary).get(&"base_hit", 0)) >= 1, "The existing armor-aware base damage entry is observed without changing its damage calculation.", "armor_before=%d armor_after=%s counts=%s" % [armor_before, demo.call("get_base_current_armor"), base_snapshot.get("audio_event_counts", {})])
	var final_camera: Camera2D = demo.get("_main_camera") as Camera2D
	_assert_result("Combat audio hooks preserve the fixed camera / 战斗音频接线保持固定相机", initial_camera != null and final_camera == initial_camera and final_camera.position == camera_position_before and final_camera.zoom == camera_zoom_before, "Camera position and zoom are sampled before and after the live combat sequence.", "before=%s/%s after=%s/%s" % [camera_position_before, camera_zoom_before, final_camera.position if final_camera != null else Vector2.INF, final_camera.zoom if final_camera != null else Vector2.INF])
	await _capture_context(context, "battle_960x540.png", Vector2i(960, 540))
	demo.call("_set_test_audio_muted", true)
	demo.call("_play_test_sfx", &"mute_probe", 330.0)
	await _wait_frames(1)
	var muted_snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	demo.call("_set_test_audio_muted", false)
	demo.call("_set_test_music_state", &"battle")
	await _wait_frames(1)
	var resumed_snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	_assert_result("Mute suppresses new SFX and battle state can resume test music / 静音抑制新音效且战斗状态可恢复测试音乐", bool(muted_snapshot.get("audio_muted", false)) and not bool(muted_snapshot.get("music_playing", true)) and (muted_snapshot.get("audio_suppressed_events", []) as Array).has(&"mute_probe") and not bool(resumed_snapshot.get("audio_muted", true)) and resumed_snapshot.get("music_state") == &"battle" and bool(resumed_snapshot.get("music_playing", false)), "The unified scene-local mute is exercised without making a user loudness claim.", "muted=%s resumed=%s" % [muted_snapshot, resumed_snapshot])
	await _destroy_context(context)


func _validate_terminal_music_states() -> void:
	var victory_context: Dictionary = await _create_context(Vector2i(960, 540))
	var victory_demo: Node = victory_context.get("demo") as Node
	await _wait_until_loading_finished(victory_demo)
	victory_demo.call("_trigger_victory")
	await _wait_frames(2)
	var victory_snapshot: Dictionary = victory_demo.call("get_test_presentation_snapshot") as Dictionary
	_assert_result("Victory stops test music and retains result SFX / 胜利停止测试音乐并保留结算音效", victory_snapshot.get("music_state") == &"victory" and not bool(victory_snapshot.get("music_playing", true)) and int((victory_snapshot.get("audio_event_counts", {}) as Dictionary).get(&"victory", 0)) == 1, "The existing Victory entry remains the terminal owner of music state and result feedback.", "snapshot=%s" % victory_snapshot)
	await _destroy_context(victory_context)
	var defeat_context: Dictionary = await _create_context(Vector2i(960, 540))
	var defeat_demo: Node = defeat_context.get("demo") as Node
	await _wait_until_loading_finished(defeat_demo)
	var lethal_damage: int = int(defeat_demo.get("_base_hp")) + int(defeat_demo.call("get_base_current_armor"))
	defeat_demo.call("_apply_base_damage", lethal_damage)
	await _wait_frames(2)
	var defeat_snapshot: Dictionary = defeat_demo.call("get_test_presentation_snapshot") as Dictionary
	_assert_result("Defeat stops test music and retains result SFX / 失败停止测试音乐并保留结算音效", bool(defeat_demo.get("_is_failed")) and defeat_snapshot.get("music_state") == &"defeat" and not bool(defeat_snapshot.get("music_playing", true)) and int((defeat_snapshot.get("audio_event_counts", {}) as Dictionary).get(&"defeat", 0)) == 1, "The existing armor-aware defeat entry remains the terminal owner of music state and result feedback.", "damage=%d snapshot=%s" % [lethal_damage, defeat_snapshot])
	await _destroy_context(defeat_context)


func _start_wave(demo: Node) -> bool:
	demo.call("_start_next_wave")
	for _frame: int in 60:
		if _first_live_enemy(demo) != null:
			return true
		await _wait_frames(1)
	return false


func _spawn_and_position_enemy_for_source(demo: Node, source: Node2D, extra_distance: float) -> Node2D:
	if source == null:
		return null
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	if path == null or path.curve == null:
		return null
	var range_origin: Vector2 = source.call("get_range_origin_world_position") as Vector2
	var source_offset: float = path.curve.get_closest_offset(path.to_local(range_origin)) + extra_distance
	var enemy: Node2D = demo.call("_spawn_enemy", 0.0, DEFAULT_ENEMY_PROFILE, &"audio_sync_source_%d" % Time.get_ticks_msec()) as Node2D
	var record: Dictionary = demo.call("_find_enemy_record", enemy) as Dictionary if enemy != null else {}
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	if follow != null:
		follow.progress = clampf(source_offset, 0.0, path.curve.get_baked_length() - 1.0)
		record["progress"] = follow.progress
	return enemy


func _run_tower_fire(tower: Node2D, target: Node2D) -> bool:
	if tower == null or target == null:
		return false
	tower.set_process(false)
	return bool(tower.call("update_combat", 0.0, [{"node": target, "path_progress": 900.0, "spawn_order": 1}]))


func _advance_tower_until_impact(tower: Node2D, target: Node2D) -> bool:
	if tower == null or target == null:
		return false
	var hp_before: int = int(target.call("get_hp")) if target.has_method("get_hp") else -1
	for _step: int in 32:
		tower.call("advance_visuals", 0.04)
		await _wait_frames(1)
		if target.has_method("get_hp") and int(target.call("get_hp")) < hp_before:
			return true
	return false


func _wait_for_tower_cooldown(tower: Node2D) -> bool:
	if tower == null:
		return false
	for _step: int in 64:
		if float(tower.call("get_cooldown_remaining")) <= 0.0:
			return true
		tower.call("update_combat", 0.05, [])
		await _wait_frames(1)
	return float(tower.call("get_cooldown_remaining")) <= 0.0


func _wait_for_invalid_projectile_cleanup(tower: Node2D) -> bool:
	if tower == null:
		return false
	for _step: int in 32:
		tower.call("advance_visuals", 0.04)
		await _wait_frames(1)
		if int(tower.call("get_active_projectile_count")) == 0:
			return true
	return int(tower.call("get_active_projectile_count")) == 0


func _validate_invalidated_tower_projectile_recovery() -> void:
	var context: Dictionary = await _create_context(Vector2i(960, 540))
	var demo: Node = context.get("demo") as Node
	await _wait_until_loading_finished(demo)
	demo.set_process(false)
	var placed: bool = bool(demo.call("_try_place_antibody_node", LEGAL_TOWER_POINT, true))
	var towers: Array = demo.call("_get_managed_towers") as Array
	var tower: Node2D = towers[0] as Node2D if not towers.is_empty() else null
	var invalid_enemy: Node2D = _spawn_and_position_enemy_for_source(demo, tower, 16.0)
	var before: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var before_counts: Dictionary = before.get("audio_event_counts", {}) as Dictionary
	var fired: bool = _run_tower_fire(tower, invalid_enemy)
	if invalid_enemy != null:
		invalid_enemy.queue_free()
	var cleaned: bool = await _wait_for_invalid_projectile_cleanup(tower)
	var after: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
	var after_counts: Dictionary = after.get("audio_event_counts", {}) as Dictionary
	_assert_result("Recovery: real tower fire then invalid target produces no hit SFX / 恢复：真实塔发射后目标失效不产生命中音效", placed and fired and cleaned and int(after_counts.get(&"tower_projectile_fired", 0)) == int(before_counts.get(&"tower_projectile_fired", 0)) + 1 and int(after_counts.get(&"tower_projectile_hit", 0)) == int(before_counts.get(&"tower_projectile_hit", 0)), "A real existing tower emission is observed before its queued target is released; the existing projectile cleanup removes it without first-body settlement.", "placed=%s fired=%s cleaned=%s fire=%d/%d hit=%d/%d history=%s" % [placed, fired, cleaned, int(before_counts.get(&"tower_projectile_fired", 0)), int(after_counts.get(&"tower_projectile_fired", 0)), int(before_counts.get(&"tower_projectile_hit", 0)), int(after_counts.get(&"tower_projectile_hit", 0)), after.get("audio_event_history", [])])
	await _destroy_context(context)


func _deploy_real_hero(demo: Node, controller: Node) -> bool:
	if controller == null:
		return false
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	if path == null or path.curve == null:
		return false
	var anchor: Vector2 = path.curve.sample_baked(HERO_PATH_PROGRESS)
	var preview: Variant = controller.call("preview_deploy", anchor)
	return bool(controller.call("begin_deploy")) and preview != null and bool(controller.call("confirm_deploy", preview))


func _spawn_enemy_near_hero(demo: Node, controller: Node) -> Node2D:
	if controller == null:
		return null
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	if path == null or path.curve == null:
		return null
	var enemy: Node2D = demo.call("_spawn_enemy", 0.0, DEFAULT_ENEMY_PROFILE, &"audio_sync_hero_target") as Node2D
	var record: Dictionary = demo.call("_find_enemy_record", enemy) as Dictionary if enemy != null else {}
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	if follow != null:
		follow.progress = clampf(HERO_PATH_PROGRESS + HERO_TARGET_DISTANCE, 0.0, path.curve.get_baked_length() - 1.0)
		record["progress"] = follow.progress
	return enemy


func _wait_for_event_count(demo: Node, event_name: StringName, expected_count: int, limit_frames: int) -> bool:
	for _frame: int in limit_frames:
		var snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
		var counts: Dictionary = snapshot.get("audio_event_counts", {}) as Dictionary
		if int(counts.get(event_name, 0)) >= expected_count:
			return true
		await _wait_frames(1)
	return false


func _history_order_is_valid(history: Array, fire_name: StringName, hit_name: StringName) -> bool:
	var fire_time: int = -1
	var hit_time: int = -1
	for entry: Dictionary in history:
		if entry.get("event") == fire_name and entry.get("delivery") == &"played":
			fire_time = int(entry.get("timestamp_ms", -1))
		if entry.get("event") == hit_name and entry.get("delivery") == &"played":
			hit_time = int(entry.get("timestamp_ms", -1))
	return fire_time >= 0 and hit_time >= fire_time


func _first_live_enemy(demo: Node) -> Node2D:
	var enemies: Array = demo.get("_enemies") as Array
	for candidate: Variant in enemies:
		if candidate is Node2D and is_instance_valid(candidate) and not (candidate as Node2D).is_queued_for_deletion():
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
	for _frame: int in 120:
		var snapshot: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
		if not bool(snapshot.get("loading_visible", true)):
			return
		await _wait_frames(1)


func _capture_context(context: Dictionary, filename: String, capture_size: Vector2i = Vector2i.ZERO) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport == null or OS.has_feature("headless"):
		_assert_result("Real Godot viewport %s / 真实Godot视口%s" % [filename, filename], false, "A GUI renderer is required for runtime screenshot evidence.", "viewport=%s headless=%s" % [viewport, OS.has_feature("headless")])
		return
	if capture_size != Vector2i.ZERO:
		viewport.size = capture_size
	await _wait_frames(3)
	var path: String = _output_dir.path_join(filename)
	var image: Image = viewport.get_texture().get_image()
	var write_error: Error = image.save_png(path) if image != null and not image.is_empty() else ERR_FILE_CANT_WRITE
	var reread: Image = Image.load_from_file(path) if write_error == OK else null
	var valid: bool = reread != null and not reread.is_empty() and reread.get_size() == viewport.size
	if valid:
		_screenshots[filename] = {"path": path, "size": [reread.get_width(), reread.get_height()]}
	_assert_result("Real Godot viewport %s / 保存真实Godot视口%s" % [filename, filename], valid, "The live SubViewport image is saved then read back at the requested size.", "path=%s size=%s" % [path, reread.get_size() if reread != null else Vector2i.ZERO])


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


func _configure_recovery_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(RECOVERY_OUTPUT_ARG_PREFIX):
			_output_dir = argument.trim_prefix(RECOVERY_OUTPUT_ARG_PREFIX).strip_edges()
	if _output_dir.is_empty():
		return false
	_is_recovery_run = true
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
	var results_file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	var review_file: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	if results_file == null or review_file == null:
		return false
	var expected_count: int = RECOVERY_EXPECTED_TEST_COUNT if _is_recovery_run else EXPECTED_TEST_COUNT
	results_file.store_string(JSON.stringify({"task_id": TASK_ID, "expected": expected_count, "passed": _pass_count(), "results": _results}, "\t") + "\n")
	review_file.store_string("# 音乐可辨识化与攻击命中同步验证\n\n- 结果：%d/%d\n- 自动证据证明场景内测试音乐状态、真实发射／首次身体命中结算顺序和静音边界；不证明旋律品质、响度舒适度或用户接受。\n" % [_pass_count(), expected_count])
	return true

