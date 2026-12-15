extends Node

const TASK_ID: String = "CH01-DEMO-SUBSYSTEM-DEBUG-OVERLAY-VERIFY-01B"
const OUTPUT_ARG_PREFIX: String = "--ch01-subsystem-debug-overlay-output="
const NEGATIVE_ARG: String = "--ch01-subsystem-debug-overlay-negative-missing-overlay"
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const IMPLEMENTATION_FILES: PackedStringArray = [
	"res://ch01_demo_scene.gd",
	"res://ch01_subsystem_debug_overlay.gd",
]
const SIZE: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const HERO_PROGRESS: float = 1900.0
const TOWER_TEST_PROGRESS: float = 1000.0
const EXPECTED_POSITIVE_COUNT: int = 31
const EXPECTED_NEGATIVE_COUNT: int = 2
const SCREENSHOTS: PackedStringArray = [
	"ch01_debug_overlay_on_on_1536x864.png",
	"ch01_debug_overlay_tower_off_hero_on_1536x864.png",
	"ch01_debug_overlay_tower_on_hero_off_1536x864.png",
	"ch01_debug_overlay_off_off_1536x864.png",
	"ch01_debug_overlay_960x540.png",
]

var _results: Array[Dictionary] = []
var _hashes_before: Dictionary = {}
var _hashes_after: Dictionary = {}
var _camera_unchanged: bool = true
var _output_dir: String = ""
var _screenshot_records: Dictionary = {}
var _metrics: Dictionary = {}
var _evidence_failures: PackedStringArray = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_hashes_before = _implementation_hashes()
	var negative_mode: bool = OS.get_cmdline_user_args().has(NEGATIVE_ARG)
	if not negative_mode and not _configure_output():
		printerr("%s missing or unwritable evidence output" % TASK_ID)
		get_tree().quit(1)
		return
	if not negative_mode:
		_prepare_evidence_output()
	if negative_mode:
		await _run_negative_mode()
	else:
		await _run_positive_validation()
	_hashes_after = _implementation_hashes()
	_check(
		"Implementation files remain byte-identical / 实现文件保持字节一致",
		_hashes_before == _hashes_after,
		"before=%s after=%s" % [_hashes_before, _hashes_after]
	)
	var expected_count: int = EXPECTED_NEGATIVE_COUNT if negative_mode else EXPECTED_POSITIVE_COUNT
	var passed_count: int = _passed_count()
	var artifacts_written: bool = true
	if not negative_mode:
		artifacts_written = _write_json(expected_count) and _write_review(expected_count) and _write_log()
	var all_passed: bool = _results.size() == expected_count \
		and passed_count == expected_count \
		and _evidence_failures.is_empty() \
		and artifacts_written
	print("%s tests=%d pass=%d fail=%d expected=%d" % [TASK_ID, _results.size(), passed_count, _results.size() - passed_count, expected_count])
	if not all_passed:
		printerr("%s FAIL-CLOSED mode=%s" % [TASK_ID, "negative" if negative_mode else "positive"])
	get_tree().quit(0 if all_passed else 1)


func _run_positive_validation() -> void:
	var combo: Dictionary = await _create_context()
	var demo: Ch01DemoScene = combo["demo"] as Ch01DemoScene
	var tower_manager: Node = combo["tower_manager"] as Node
	var hero_controller: Node = combo["hero_controller"] as Node
	var overlay: CanvasLayer = combo["overlay"] as CanvasLayer
	_check(
		"Demo exposes configured subsystem runtime nodes / Demo 提供已配置子系统节点",
		demo != null and tower_manager != null and hero_controller != null and overlay != null,
		"tower=%s hero=%s overlay=%s" % [tower_manager, hero_controller, overlay]
	)
	_check(
		"Initial state is ON/ON with overlay hidden / 初始双系统开启且叠层隐藏",
		bool(tower_manager.call("is_enabled")) and bool(hero_controller.call("is_enabled")) and not overlay.visible,
		_state_evidence(combo)
	)
	await _send_key(combo, KEY_D)
	_check("D shows only the DebugOverlay / D仅显示调试叠层", overlay.visible, _state_evidence(combo))
	var initial_text: String = String(overlay.call("get_debug_text"))
	_check(
		"Overlay includes every required bilingual field / 叠层包含全部必需双语字段",
		_has_required_bilingual_fields(initial_text),
		initial_text.replace("\n", " | ")
	)
	_check(
		"ON/ON overlay matches runtime truth / 双开启显示与运行真值一致",
		_overlay_matches(combo, true, true),
		_state_evidence(combo)
	)
	await _capture_context(combo, SCREENSHOTS[0], true, true)

	await _send_key(combo, KEY_F6)
	_check(
		"F6 produces Tower OFF Hero ON independently / F6独立形成塔关英雄开",
		_overlay_matches(combo, false, true),
		_state_evidence(combo)
	)
	await _capture_context(combo, SCREENSHOTS[1], false, true)
	await _send_key(combo, KEY_F6)
	await _send_key(combo, KEY_F7)
	_check(
		"F7 produces Tower ON Hero OFF independently / F7独立形成塔开英雄关",
		_overlay_matches(combo, true, false),
		_state_evidence(combo)
	)
	await _capture_context(combo, SCREENSHOTS[2], true, false)
	await _send_key(combo, KEY_F6)
	_check(
		"F6 and F7 produce OFF/OFF without coupling / F6与F7形成双关且无联动",
		_overlay_matches(combo, false, false),
		_state_evidence(combo)
	)
	await _capture_context(combo, SCREENSHOTS[3], false, false)
	var states_before_hide: Vector2i = Vector2i(int(bool(tower_manager.call("is_enabled"))), int(bool(hero_controller.call("is_enabled"))))
	await _send_key(combo, KEY_D)
	var states_after_hide: Vector2i = Vector2i(int(bool(tower_manager.call("is_enabled"))), int(bool(hero_controller.call("is_enabled"))))
	_check(
		"D hides overlay without changing subsystem states / D隐藏叠层但保持子系统状态",
		not overlay.visible and states_before_hide == states_after_hide,
		"before=%s after=%s" % [states_before_hide, states_after_hide]
	)
	_update_camera_gate(combo)
	await _destroy_context(combo)
	await _validate_960_capture()

	await _validate_tower_toggle()
	await _validate_hero_toggle()
	await _validate_battle_end(false)
	await _validate_battle_end(true)
	_check(
		"Fixed camera remains unchanged through all scenarios / 所有场景固定相机保持不变",
		_camera_unchanged,
		"position zoom and transform matched each context baseline"
	)
	_assert_evidence_bundle()


func _run_negative_mode() -> void:
	var context: Dictionary = await _create_context()
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var missing: Node = demo.get_node_or_null("Ch01SubsystemDebugOverlay__MISSING_REQUIRED")
	_check(
		"Required overlay must exist / 必需叠层必须存在",
		missing != null,
		"semantic negative requested a deliberately missing overlay node; found=%s" % missing
	)
	await _destroy_context(context)


func _validate_tower_toggle() -> void:
	var context: Dictionary = await _create_context()
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var manager: Node = context["tower_manager"] as Node
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var path_point: Vector2 = path.curve.sample_baked(TOWER_TEST_PROGRESS)
	var tower_position: Vector2 = path_point + Vector2(0.0, 150.0)
	var tower: NeutralGrayboxBasicTower = demo.call("_place_neutral_tower", tower_position, false) as NeutralGrayboxBasicTower
	var enemy: Node2D = demo.call("_spawn_enemy", 0.0) as Node2D
	var record: Dictionary = demo.call("_find_enemy_record", enemy) as Dictionary
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	var offset: float = TOWER_TEST_PROGRESS
	follow.progress = offset
	record["progress"] = offset
	var tower_id: int = tower.get_instance_id() if tower != null else 0
	var hp_before: int = int(enemy.call("get_hp"))
	demo.call("_process_neutral_tower_attacks", 0.0)
	var hp_enabled: int = int(enemy.call("get_hp"))
	_check(
		"Enabled real tower damages an in-range enemy / 开启的真实塔伤害射程内敌人",
		tower != null and offset >= 0.0 and hp_enabled == hp_before - 1,
		"hp=%d->%d offset=%.2f" % [hp_before, hp_enabled, offset]
	)
	await _send_key(context, KEY_F6)
	var hp_before_off: int = int(enemy.call("get_hp"))
	demo.call("_process_neutral_tower_attacks", 1.6)
	var towers_off: Array = manager.call("get_towers") as Array
	_check(
		"F6 Tower OFF retains tower and stops damage / F6关闭塔后保留塔且停止伤害",
		not bool(manager.call("is_enabled")) and towers_off.size() == 1 and (towers_off[0] as Node).get_instance_id() == tower_id and int(enemy.call("get_hp")) == hp_before_off,
		"hp=%d towers=%d tower_id=%d" % [int(enemy.call("get_hp")), towers_off.size(), tower_id]
	)
	await _send_key(context, KEY_F6)
	demo.call("_process_neutral_tower_attacks", 1.6)
	var towers_on: Array = manager.call("get_towers") as Array
	_check(
		"F6 Tower ON resumes the same tower attack / F6重新开启同一塔并恢复攻击",
		bool(manager.call("is_enabled")) and towers_on.size() == 1 and (towers_on[0] as Node).get_instance_id() == tower_id and int(enemy.call("get_hp")) == hp_before_off - 1,
		"hp=%d tower_id=%d" % [int(enemy.call("get_hp")), tower_id]
	)
	_update_camera_gate(context)
	await _destroy_context(context)


func _validate_hero_toggle() -> void:
	var context: Dictionary = await _create_context()
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var controller: Node = context["hero_controller"] as Node
	var manager: Node = controller.call("get_manager") as Node
	controller.call("begin_deploy")
	await _send_key(context, KEY_F7)
	_check(
		"F7 Hero OFF cancels pending deployment / F7关闭英雄会取消待部署",
		not bool(controller.call("is_enabled")) and StringName(controller.call("get_manager_state_name")) == &"ready" and manager.call("get_hero") == null,
		_state_evidence(context)
	)
	await _send_key(context, KEY_F7)
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var anchor: Vector2 = path.curve.sample_baked(HERO_PROGRESS)
	var preview: HeroCardPlacementResult = controller.call("validate_world_position", anchor) as HeroCardPlacementResult
	controller.call("begin_deploy")
	var deployed: bool = bool(controller.call("confirm_deploy", preview))
	var hero: Node2D = manager.call("get_hero") as Node2D
	var hero_id: int = hero.get_instance_id() if hero != null else 0
	_check(
		"Hero deploy creates exactly one active hero / 英雄部署仅创建一个活动英雄",
		deployed and hero != null and StringName(controller.call("get_manager_state_name")) == &"deployed",
		"hero_id=%d state=%s" % [hero_id, controller.call("get_manager_state_name")]
	)
	var enemy: Node2D = demo.call("_spawn_enemy", 0.0) as Node2D
	var record: Dictionary = demo.call("_find_enemy_record", enemy) as Dictionary
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	follow.progress = HERO_PROGRESS
	record["progress"] = HERO_PROGRESS
	controller.call("tick", 0.0)
	var adapter: HeroCardEnemyAdapter = controller.call("get_enemy_adapter", enemy) as HeroCardEnemyAdapter
	_check(
		"Deployed hero engages and pauses one real path enemy / 已部署英雄交战并暂停一名真实路径敌人",
		controller.call("get_engaged_enemy") == enemy and adapter != null and adapter.is_movement_paused(),
		"engaged=%s paused=%s progress=%.2f" % [controller.call("get_engaged_enemy"), adapter.is_movement_paused() if adapter != null else false, follow.progress]
	)
	await _send_key(context, KEY_F7)
	var held_progress: float = follow.progress
	_check(
		"F7 Hero OFF retains hero and clears engagement / F7关闭英雄保留实体并解除交战",
		manager.call("get_hero") == hero and hero.is_inside_tree() and controller.call("get_engaged_enemy") == null and not adapter.is_movement_paused(),
		"hero_id=%d engaged=%s paused=%s" % [hero_id, controller.call("get_engaged_enemy"), adapter.is_movement_paused()]
	)
	demo.call("_update_enemy_movement", 0.1)
	var resumed_delta: float = follow.progress - held_progress
	_check(
		"Released enemy resumes PathFollow progress without hidden jump / 解绑敌人恢复路径进度且无隐藏跳跃",
		absf(resumed_delta - 14.0) <= 0.05 and absf(float(record.get("progress")) - follow.progress) <= 0.001,
		"held=%.2f current=%.2f delta=%.2f record=%.2f" % [held_progress, follow.progress, resumed_delta, float(record.get("progress"))]
	)
	await _send_key(context, KEY_F7)
	controller.call("tick", 0.0)
	_check(
		"F7 Hero ON re-engages without duplicating hero / F7开启英雄后重建交战且不复制英雄",
		bool(controller.call("is_enabled")) and controller.call("get_engaged_enemy") == enemy and manager.call("get_hero") == hero and (manager.call("get_hero") as Node).get_instance_id() == hero_id,
		"hero_id=%d engaged=%s registered=%d" % [hero_id, controller.call("get_engaged_enemy"), controller.call("get_registered_enemy_count")]
	)
	var overlay: CanvasLayer = context["overlay"] as CanvasLayer
	await _send_key(context, KEY_D)
	_check(
		"Live overlay text matches deployed engaged runtime / 实时叠层匹配已部署交战真值",
		overlay.visible and _overlay_matches(context, true, true) and String(overlay.call("get_debug_text")).contains("ENGAGED / 交战中"),
		_state_evidence(context)
	)
	var camera_before_death: Dictionary = _camera_state(context["camera"] as Camera2D)
	hero.call("take_damage", 999)
	await _wait_frames(5)
	var cooldown_remaining: float = float(controller.call("get_cooldown_remaining"))
	var cooldown_text: String = String(overlay.call("get_debug_text"))
	_check(
		"Hero death exposes real COOLDOWN state and remaining time / 英雄死亡显示真实冷却状态与剩余秒数",
		StringName(controller.call("get_manager_state_name")) == &"cooldown" \
			and cooldown_remaining > 9.9 \
			and cooldown_text.contains("Manager State / 管理器状态: COOLDOWN") \
			and cooldown_text.contains("Cooldown / 冷却: 10.0s"),
		"remaining=%.3f overlay=%s" % [cooldown_remaining, cooldown_text.replace("\n", " | ")]
	)
	var camera_after_death: Dictionary = _camera_state(context["camera"] as Camera2D)
	_check(
		"Hero death and COOLDOWN do not move the fixed camera / 英雄死亡与冷却不移动固定相机",
		camera_before_death == camera_after_death,
		"before=%s after=%s" % [camera_before_death, camera_after_death]
	)
	_metrics["cooldown"] = {
		"remaining_seconds": cooldown_remaining,
		"manager_state": String(controller.call("get_manager_state_name")),
		"camera_before": camera_before_death,
		"camera_after": camera_after_death,
		"overlay_text": cooldown_text,
	}
	_update_camera_gate(context)
	await _destroy_context(context)


func _validate_960_capture() -> void:
	var context: Dictionary = await _create_context(SIZE_960)
	await _send_key(context, KEY_D)
	await _capture_context(context, SCREENSHOTS[4], true, true)
	_update_camera_gate(context)
	await _destroy_context(context)


func _validate_battle_end(defeat: bool) -> void:
	var context: Dictionary = await _create_context()
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var controller: Node = context["hero_controller"] as Node
	if defeat:
		demo.call("_apply_base_damage", 10)
	else:
		demo.call("_trigger_victory")
	var result_before: StringName = controller.call("get_battle_result") as StringName
	await _send_key(context, KEY_F7)
	_check(
		("Defeat" if defeat else "Victory") + " prevents F7 hero reactivation / 战斗结束后F7不可重启英雄",
		not bool(controller.call("is_enabled")) and controller.call("get_battle_result") == result_before and result_before == (&"defeat" if defeat else &"victory"),
		"result=%s enabled=%s" % [result_before, controller.call("is_enabled")]
	)
	_update_camera_gate(context)
	await _destroy_context(context)


func _create_context(viewport_size: Vector2i = SIZE) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = true
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	await _wait_frames(8)
	demo.set_process(false)
	var camera: Camera2D = demo.get_node_or_null("MainCamera") as Camera2D
	return {
		"viewport": viewport,
		"demo": demo,
		"tower_manager": demo.get("_tower_manager") as Node,
		"hero_controller": demo.get("_hero_card_controller") as Node,
		"overlay": demo.get_node_or_null("Ch01SubsystemDebugOverlay") as CanvasLayer,
		"camera": camera,
		"camera_state": _camera_state(camera),
	}


func _capture_context(context: Dictionary, filename: String, expected_tower: bool, expected_hero: bool) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var overlay: CanvasLayer = context.get("overlay") as CanvasLayer
	var manager: Node = context.get("tower_manager") as Node
	var controller: Node = context.get("hero_controller") as Node
	await _wait_frames(8)
	var display_server: String = DisplayServer.get_name()
	var texture: ViewportTexture = viewport.get_texture() if viewport != null else null
	var image: Image = texture.get_image() if texture != null else null
	var target_path: String = _output_dir.path_join(filename)
	var save_error: Error = image.save_png(target_path) if image != null and not image.is_empty() else ERR_CANT_CREATE
	var saved: Image = Image.load_from_file(target_path) if save_error == OK and FileAccess.file_exists(target_path) else null
	var panel: Control = overlay.get("_panel") as Control if overlay != null else null
	var panel_rect: Rect2 = panel.get_global_rect() if panel != null else Rect2()
	var viewport_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(viewport.size)) if viewport != null else Rect2()
	var hero_hud: CanvasLayer = demo.get("_hero_card_hud_input") as CanvasLayer if demo != null else null
	var hero_panel: Control = hero_hud.get("_panel") as Control if hero_hud != null else null
	var hero_rect: Rect2 = hero_panel.get_global_rect() if hero_panel != null else Rect2()
	var layout_valid: bool = panel != null \
		and viewport_rect.encloses(panel_rect) \
		and (hero_panel == null or not panel_rect.intersects(hero_rect))
	var state_matches: bool = manager != null and controller != null \
		and bool(manager.call("is_enabled")) == expected_tower \
		and bool(controller.call("is_enabled")) == expected_hero \
		and _overlay_matches(context, expected_tower, expected_hero)
	var capture_valid: bool = display_server.to_lower() != "headless" \
		and saved != null \
		and not saved.is_empty() \
		and saved.get_size() == viewport.size \
		and save_error == OK \
		and state_matches \
		and layout_valid
	if capture_valid:
		_screenshot_records[filename] = {
			"path": target_path,
			"sha256": FileAccess.get_sha256(target_path),
			"size": [saved.get_width(), saved.get_height()],
			"tower_enabled": bool(manager.call("is_enabled")),
			"hero_enabled": bool(controller.call("is_enabled")),
			"tower_count": (manager.call("get_towers") as Array).size(),
			"manager_state": String(controller.call("get_manager_state_name")),
			"hero_hp": int(controller.call("get_hero_hp")),
			"engaged": bool(controller.call("is_engaged")),
			"registered_enemies": int(controller.call("get_registered_enemy_count")),
			"cooldown_remaining": float(controller.call("get_cooldown_remaining")),
			"camera": _camera_state(context.get("camera") as Camera2D),
			"overlay_text": String(overlay.call("get_debug_text")),
			"overlay_rect": str(panel_rect),
			"hero_hud_rect": str(hero_rect),
		}
	else:
		_evidence_failures.append("capture=%s display=%s save=%s state=%s layout=%s" % [filename, display_server, error_string(save_error), state_matches, layout_valid])
	_check(
		"Real Godot SubViewport saves %s / 保存真实Godot子视口 %s" % [filename, filename],
		capture_valid,
		"display=%s size=%s save=%s state=%s layout=%s panel=%s hero_hud=%s" % [display_server, saved.get_size() if saved != null else Vector2i.ZERO, error_string(save_error), state_matches, layout_valid, panel_rect, hero_rect]
	)


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(4)


func _send_key(context: Dictionary, keycode: Key) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		event.echo = false
		viewport.push_input(event, true)
		await _wait_frames(2)


func _overlay_matches(context: Dictionary, tower_enabled: bool, hero_enabled: bool) -> bool:
	var manager: Node = context["tower_manager"] as Node
	var controller: Node = context["hero_controller"] as Node
	var overlay: CanvasLayer = context["overlay"] as CanvasLayer
	if manager == null or controller == null or overlay == null:
		return false
	var text_value: String = String(overlay.call("get_debug_text"))
	var tower_state: String = "ON / 开" if tower_enabled else "OFF / 关"
	var hero_state: String = "ON / 开" if hero_enabled else "OFF / 关"
	return bool(manager.call("is_enabled")) == tower_enabled \
		and bool(controller.call("is_enabled")) == hero_enabled \
		and text_value.contains("Tower System / 塔系统: %s" % tower_state) \
		and text_value.contains("Hero Card / 英雄卡: %s" % hero_state) \
		and text_value.contains("Towers / 当前塔数量: %d" % (manager.call("get_towers") as Array).size()) \
		and text_value.contains("Manager State / 管理器状态: %s" % String(controller.call("get_manager_state_name")).to_upper()) \
		and text_value.contains("Registered Enemies / 注册敌人: %d" % int(controller.call("get_registered_enemy_count")))


func _has_required_bilingual_fields(text_value: String) -> bool:
	for field: String in [
		"DEBUG ONLY / 仅调试",
		"Tower System / 塔系统",
		"Towers / 当前塔数量",
		"Hero Card / 英雄卡",
		"Manager State / 管理器状态",
		"HP / 生命",
		"Engagement / 交战",
		"Registered Enemies / 注册敌人",
		"Cooldown / 冷却",
	]:
		if not text_value.contains(field):
			return false
	return true


func _state_evidence(context: Dictionary) -> String:
	var manager: Node = context.get("tower_manager") as Node
	var controller: Node = context.get("hero_controller") as Node
	var overlay: CanvasLayer = context.get("overlay") as CanvasLayer
	return "tower=%s hero=%s towers=%d state=%s hp=%d engaged=%s registered=%d cooldown=%.2f overlay=%s" % [
		manager.call("is_enabled") if manager != null else false,
		controller.call("is_enabled") if controller != null else false,
		(manager.call("get_towers") as Array).size() if manager != null else -1,
		controller.call("get_manager_state_name") if controller != null else &"missing",
		controller.call("get_hero_hp") if controller != null else -1,
		controller.call("is_engaged") if controller != null else false,
		controller.call("get_registered_enemy_count") if controller != null else -1,
		controller.call("get_cooldown_remaining") if controller != null else -1.0,
		overlay.visible if overlay != null else false,
	]


func _camera_state(camera: Camera2D) -> Dictionary:
	if camera == null:
		return {}
	return {"position": camera.position, "zoom": camera.zoom, "transform": camera.transform}


func _update_camera_gate(context: Dictionary) -> void:
	var camera: Camera2D = context.get("camera") as Camera2D
	_camera_unchanged = _camera_unchanged and camera != null and _camera_state(camera) == context.get("camera_state", {})


func _implementation_hashes() -> Dictionary:
	var hashes: Dictionary = {}
	for path: String in IMPLEMENTATION_FILES:
		hashes[path] = FileAccess.get_sha256(path)
	return hashes


func _configure_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()
	if _output_dir.is_empty():
		return false
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	return directory_error == OK and DirAccess.dir_exists_absolute(_output_dir)


func _prepare_evidence_output() -> void:
	for filename: String in SCREENSHOTS:
		var path: String = _output_dir.path_join(filename)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	for filename: String in ["validation_results.json", "validation_review.md", "validation.log"]:
		var path: String = _output_dir.path_join(filename)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _assert_evidence_bundle() -> void:
	var valid: bool = _screenshot_records.size() == SCREENSHOTS.size()
	for filename: String in SCREENSHOTS:
		var record: Dictionary = _screenshot_records.get(filename, {}) as Dictionary
		var path: String = _output_dir.path_join(filename)
		valid = valid \
			and FileAccess.file_exists(path) \
			and not String(record.get("sha256", "")).is_empty() \
			and FileAccess.get_sha256(path) == String(record.get("sha256", ""))
	if not valid:
		_evidence_failures.append("required screenshot bundle is incomplete or hash-mismatched")
	_check(
		"All five screenshot files exist with current-run SHA-256 / 五张截图存在且具有本轮SHA-256",
		valid,
		"generated=%d required=%d" % [_screenshot_records.size(), SCREENSHOTS.size()]
	)


func _write_json(expected_count: int) -> bool:
	var payload: Dictionary = {
		"task": TASK_ID,
		"stage": "production_wip",
		"status": "DEBUG ONLY / 仅调试",
		"godot_version": Engine.get_version_info().get("string", "unknown"),
		"renderer": RenderingServer.get_current_rendering_method(),
		"display_server": DisplayServer.get_name(),
		"tests": _results.size(),
		"pass": _passed_count(),
		"fail": _results.size() - _passed_count(),
		"expected_count": expected_count,
		"implementation_hashes_before": _hashes_before,
		"implementation_hashes_after": _hashes_after,
		"screenshots": _screenshot_records,
		"metrics": _metrics,
		"evidence_failures": _evidence_failures,
		"authoritative_placement_mask": false,
		"results": _results,
		"limits": [
			"This validates DebugOverlay subsystem semantics and runtime evidence, not final UI or art approval.",
			"This does not validate long-term combat balance.",
			"The historical enemy Image.load_from_file warning remains unresolved.",
		],
	}
	return _write_text_file("validation_results.json", JSON.stringify(payload, "\t"))


func _write_review(expected_count: int) -> bool:
	var review: String = "# Ch01 Demo Subsystem DebugOverlay Independent Validation\n\n"
	review += "- DEBUG ONLY / 仅调试\n"
	review += "- Fixed acceptance count: %d\n" % expected_count
	review += "- Screenshots are real Godot Compatibility SubViewport output created by D/F6/F7 InputEventKey dispatch.\n"
	review += "- Implementation SHA-256 is checked before and after validation.\n\n"
	for result: Dictionary in _results:
		review += "## %s\n\n" % result.get("target", "")
		review += "- Result: %s\n" % ("PASS" if bool(result.get("passed", false)) else "FAIL")
		review += "- Independent basis: %s\n" % result.get("independent_basis", "")
		review += "- Output evidence: %s\n" % result.get("evidence", "")
		review += "- PASS proves: %s\n" % result.get("proves", "")
		review += "- Does not prove: %s\n\n" % result.get("does_not_prove", "")
	review += "## Limits / 限制\n\n"
	review += "- PASS does not approve final art or final UI.\n"
	review += "- PASS does not establish long-term balance.\n"
	review += "- The historical enemy Image.load_from_file warning remains unresolved.\n"
	return _write_text_file("validation_review.md", review)


func _write_log() -> bool:
	var log_text: String = "%s\n" % TASK_ID
	for index: int in range(_results.size()):
		var result: Dictionary = _results[index]
		log_text += "%03d %s %s | %s\n" % [index + 1, "PASS" if bool(result.get("passed", false)) else "FAIL", result.get("target", ""), result.get("evidence", "")]
	return _write_text_file("validation.log", log_text)


func _write_text_file(filename: String, content: String) -> bool:
	var path: String = _output_dir.path_join(filename)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_evidence_failures.append("cannot open evidence file %s" % path)
		return false
	file.store_string(content)
	var write_error: Error = file.get_error()
	file.close()
	var valid: bool = write_error == OK and FileAccess.file_exists(path) and not FileAccess.get_file_as_string(path).is_empty()
	if not valid:
		_evidence_failures.append("failed writing evidence file %s error=%s" % [path, error_string(write_error)])
	return valid


func _check(target: String, passed: bool, evidence: String) -> void:
	_results.append({
		"target": target,
		"passed": passed,
		"independent_basis": "Actual Manager, Controller, scene-tree, enemy HP, PathFollow, camera, or saved viewport evidence is compared independently from overlay labels.",
		"evidence": evidence,
		"proves": target if passed else "No acceptance claim; this item failed.",
		"does_not_prove": "Final UI/art approval, long-term balance, or asset-status promotion.",
	})
	print("%s %s | %s" % ["PASS" if passed else "FAIL", target, evidence])


func _passed_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		count += 1 if bool(result.get("passed", false)) else 0
	return count


func _wait_frames(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame

