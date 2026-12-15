extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-wave-start-cancel-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const TOWER_POINT: Vector2 = Vector2(602.0, 480.0)
const HERO_POINT: Vector2 = Vector2(850.0, 610.0)
const TOWER_INVALID_POINT: Vector2 = Vector2(850.0, 500.0)
const HERO_INVALID_POINT: Vector2 = Vector2(602.0, 480.0)
const EXPECTED_TEST_COUNT: int = 36
const WAVE_PATHS: PackedStringArray = [
	"res://ch01_wave_01.tres",
	"res://ch01_wave_02.tres",
	"res://ch01_wave_03.tres",
	"res://ch01_wave_04.tres",
	"res://ch01_wave_05.tres",
]
const SCREENSHOTS: PackedStringArray = [
	"wave_start_cancel_tower_1536x864.png",
	"wave_start_cancel_hero_960x540.png",
	"wave_start_retains_deployed_units_1536x864.png",
	"wave_start_failure_retains_pending_960x540.png",
]

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _screenshots: Dictionary = {}
var _log_lines: PackedStringArray = []


class EvidenceOverlay:
	extends CanvasLayer

	var _label: Label

	func _ready() -> void:
		layer = 100
		_label = Label.new()
		_label.position = Vector2(480.0, 18.0)
		_label.add_theme_font_size_override("font_size", 16)
		_label.add_theme_color_override("font_color", Color.WHITE)
		_label.add_theme_color_override("font_shadow_color", Color.BLACK)
		_label.add_theme_constant_override("shadow_offset_x", 2)
		_label.add_theme_constant_override("shadow_offset_y", 2)
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_label)

	func configure(size: Vector2i, title: String, details: PackedStringArray) -> void:
		_label.position.x = maxf(260.0, float(size.x) - 650.0)
		_label.add_theme_font_size_override("font_size", 12 if size.x <= 1000 else 16)
		_label.text = "%s\n%s\nREAL GODOT VIEWPORT / 真实Godot视口" % [title, "\n".join(details)]


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_dir()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable evidence directory is writable / 稳定证据目录可写", output_ready, "output=%s" % _output_dir)
	if output_ready:
		_validate_static_success_gate_order()
		await _validate_pending_tower_cancel()
		await _validate_pending_hero_cancel()
		await _validate_deployed_units_retained()
		await _validate_failed_start_retains_pending()
		await _validate_selection_cancel_regressions()
		await _validate_plain_wave_start()
	var screenshots_complete: bool = _screenshots.size() == SCREENSHOTS.size()
	_assert_result("All required real viewport screenshots exist / 所有要求的真实视口截图存在", screenshots_complete, "screenshots=%s" % str(_screenshots.keys()))
	var reports_written: bool = _write_reports()
	var passed: bool = output_ready and screenshots_complete and reports_written and _results.size() == EXPECTED_TEST_COUNT and _failure_count() == 0
	print("CH01_WAVE_START_CANCEL_DEPLOYMENT tests=%d pass=%d fail=%d screenshots=%d" % [_results.size(), _passed_count(), _failure_count(), _screenshots.size()])
	if _results.size() != EXPECTED_TEST_COUNT:
		printerr("CH01_WAVE_START_CANCEL_DEPLOYMENT FAIL-CLOSED expected=%d actual=%d" % [EXPECTED_TEST_COUNT, _results.size()])
	get_tree().quit(0 if passed else 1)


func _validate_static_success_gate_order() -> void:
	var source: String = FileAccess.get_file_as_string("res://ch01_demo_scene.gd")
	var start_offset: int = source.find("func _start_next_wave()")
	var end_offset: int = source.find("\n\nfunc _process_wave_spawning", start_offset)
	var start_source: String = source.substr(start_offset, end_offset - start_offset) if start_offset >= 0 and end_offset > start_offset else ""
	var state_guard_offset: int = start_source.find("if _is_game_paused or _wave_in_progress or _is_failed or _is_victorious")
	var index_guard_offset: int = start_source.find("if _current_wave_index + 1 >= WAVE_DEFINITIONS.size()")
	var configure_offset: int = start_source.find("if generator == null or not generator.configure(definition)")
	var cancel_offset: int = start_source.find("_cancel_pending_deployments_for_wave_start()")
	var commit_offset: int = start_source.find("_current_wave_index = next_wave_index")
	_assert_result(
		"Cancellation is gated after every failed-start return and before wave commit / 取消位于全部开波失败返回之后且波次提交之前",
		state_guard_offset >= 0 and index_guard_offset > state_guard_offset and configure_offset > index_guard_offset and cancel_offset > configure_offset and commit_offset > cancel_offset,
		"state=%d index=%d configure=%d cancel=%d commit=%d" % [state_guard_offset, index_guard_offset, configure_offset, cancel_offset, commit_offset]
	)
	var helper_offset: int = source.find("func _cancel_pending_deployments_for_wave_start()")
	var helper_end: int = source.find("\n\nfunc _start_next_wave", helper_offset)
	var helper_source: String = source.substr(helper_offset, helper_end - helper_offset) if helper_offset >= 0 and helper_end > helper_offset else ""
	_assert_result(
		"Wave-start cleanup reuses tower and Hero pending-cancel interfaces / 开波清理复用塔与英雄待部署取消接口",
		helper_source.contains("_set_build_mode(false)") and helper_source.contains("_hero_card_hud_input.cancel_pending()"),
		helper_source.strip_edges()
	)


func _validate_pending_tower_cancel() -> void:
	var context: Dictionary = await _create_context(SIZE_1536, "START WAVE CANCELS TOWER / 开波取消放塔", ["Pending tower preview cleared / 待放置塔预览已清除", "No tower and no energy cost / 不生成塔且不扣能量"])
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var camera_before: Dictionary = _camera_signature(demo)
	var build_button: Button = demo.get("_build_button") as Button
	var wave_button: Button = demo.get("_wave_button") as Button
	await _dispatch_click(context, build_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await _dispatch_motion(context, _world_to_screen(demo, TOWER_POINT))
	demo.call("_update_placement_preview")
	var preview_root: Node2D = demo.get("_placement_preview_root") as Node2D
	var region: Sprite2D = demo.get("_placement_region_sprite") as Sprite2D
	var energy_before: int = int(demo.get("_energy"))
	var towers_before: int = (demo.get("_managed_towers") as Array).size()
	_assert_result("Tower selection is pending before wave start / 开波前塔选择处于待放置状态", bool(demo.call("_is_placement_preview_active")) and preview_root.visible, "preview=%s visible=%s" % [demo.call("_is_placement_preview_active"), preview_root.visible])
	await _dispatch_click(context, wave_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	var cancelled: bool = (
		bool(demo.get("_wave_in_progress"))
		and int(demo.get("_current_wave_index")) == 0
		and not bool(demo.call("_is_placement_preview_active"))
		and not preview_root.visible
		and not region.visible
		and not build_button.button_pressed
		and int(demo.get("_energy")) == energy_before
		and (demo.get("_managed_towers") as Array).size() == towers_before
	)
	_assert_result("Real Start Wave cancels pending tower without cost / 真实开始波次取消待放置塔且不产生消耗", cancelled, "wave=%s preview=%s energy=%d->%d towers=%d->%d" % [demo.get("_wave_in_progress"), demo.call("_is_placement_preview_active"), energy_before, int(demo.get("_energy")), towers_before, (demo.get("_managed_towers") as Array).size()])
	_assert_result("Fixed camera is unchanged while tower selection is cancelled / 取消塔选择时固定相机不变", _camera_signature(demo) == camera_before, "before=%s after=%s" % [camera_before, _camera_signature(demo)])
	await _capture(context, SCREENSHOTS[0])
	await _destroy_context(context)


func _validate_pending_hero_cancel() -> void:
	var context: Dictionary = await _create_context(SIZE_960, "START WAVE CANCELS HERO / 开波取消英雄部署", ["Hero state returns to READY / 英雄状态回到可部署", "No Hero spawned / 不生成英雄"])
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var camera_before: Dictionary = _camera_signature(demo)
	var hud: HeroCardHUDInputController = demo.get("_hero_card_hud_input") as HeroCardHUDInputController
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	var wave_button: Button = demo.get("_wave_button") as Button
	var energy_before: int = int(demo.get("_energy"))
	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await _dispatch_motion(context, _world_to_screen(demo, HERO_POINT))
	var hero_preview: Node2D = hud.get("_preview") as Node2D
	_assert_result("Hero selection is pending before wave start / 开波前英雄卡处于待部署状态", hud.is_deploying() and controller.get_manager_state_name() == &"deploying" and hero_preview.visible, "state=%s preview=%s" % [controller.get_manager_state_name(), hero_preview.visible])
	await _dispatch_click(context, wave_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	var cancelled: bool = (
		bool(demo.get("_wave_in_progress"))
		and int(demo.get("_current_wave_index")) == 0
		and controller.get_manager_state_name() == &"ready"
		and controller.get_manager().get_active_hero_count() == 0
		and not hero_preview.visible
		and hud.get_preview_result() == null
	)
	_assert_result("Real Start Wave cancels pending Hero Card without spawning / 真实开始波次取消待部署英雄卡且不生成英雄", cancelled, "wave=%s state=%s active=%d preview=%s" % [demo.get("_wave_in_progress"), controller.get_manager_state_name(), controller.get_manager().get_active_hero_count(), hero_preview.visible])
	_assert_result("Cancelling pending Hero at wave start does not change energy / 开波取消待部署英雄不改变能源", int(demo.get("_energy")) == energy_before, "energy=%d->%d" % [energy_before, int(demo.get("_energy"))])
	_assert_result("Fixed camera is unchanged while Hero selection is cancelled / 取消英雄选择时固定相机不变", _camera_signature(demo) == camera_before, "before=%s after=%s" % [camera_before, _camera_signature(demo)])
	await _capture(context, SCREENSHOTS[1])
	await _destroy_context(context)


func _validate_deployed_units_retained() -> void:
	var context: Dictionary = await _create_context(SIZE_1536, "START WAVE RETAINS DEPLOYED UNITS / 开波保留已部署单位", ["Confirmed tower and Hero remain / 已确认塔与英雄保留", "Only pending selections are cancelled / 仅取消待确认选择"])
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var camera_before: Dictionary = _camera_signature(demo)
	var tower_placed: bool = await _place_tower(context, TOWER_POINT)
	var hero_deployed: bool = await _deploy_hero(context, HERO_POINT)
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	var hero_before: HeroCardGrayboxActor = controller.get_manager().get_hero()
	var hero_id: int = hero_before.get_instance_id() if hero_before != null else -1
	var tower_before: Node2D = (demo.get("_managed_towers") as Array)[0] as Node2D if not (demo.get("_managed_towers") as Array).is_empty() else null
	var tower_id: int = tower_before.get_instance_id() if tower_before != null else -1
	await _dispatch_click(context, (demo.get("_wave_button") as Button).get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	var hero_after: HeroCardGrayboxActor = controller.get_manager().get_hero()
	var towers_after: Array = demo.get("_managed_towers") as Array
	var records: Array = demo.get("_enemy_records") as Array
	var retained: bool = (
		tower_placed
		and hero_deployed
		and bool(demo.get("_wave_in_progress"))
		and towers_after.size() == 1
		and (towers_after[0] as Node2D).get_instance_id() == tower_id
		and hero_after != null
		and hero_after.get_instance_id() == hero_id
		and controller.get_manager_state_name() == &"deployed"
	)
	_assert_result("Wave start retains confirmed tower and Hero / 开始波次保留已确认塔与英雄", retained, "tower=%s hero=%s state=%s wave=%s" % [tower_placed, hero_deployed, controller.get_manager_state_name(), demo.get("_wave_in_progress")])
	_assert_result("Successful Wave 1 start emits its first real enemy immediately / 成功开始第一波立即生成首个真实敌人", records.size() == 1 and bool((records[0] as Dictionary).get("active", false)), "records=%d spawned=%d" % [records.size(), int(demo.get("_spawned_enemy_count"))])
	var tower_fired_ids: Array[int] = []
	var first_record: Dictionary = records[0] as Dictionary if not records.is_empty() else {}
	var first_enemy: Node2D = first_record.get("enemy") as Node2D
	var first_follow: PathFollow2D = first_record.get("follow") as PathFollow2D
	var path: Path2D = (demo.get("_scene_runtime") as Node).call("get_path_2d") as Path2D
	if tower_before != null and tower_before.has_signal(&"projectile_fired"):
		tower_before.connect(&"projectile_fired", func(_projectile: Sprite2D, target: Node2D, _direction: StringName) -> void: tower_fired_ids.append(target.get_instance_id()))
	var tower_range_origin: Vector2 = tower_before.call("get_range_origin_world_position") as Vector2 if tower_before != null else Vector2.INF
	var tower_target_offset: float = _find_curve_offset_in_range(path.curve if path != null else null, tower_range_origin, 0.0, 219.0)
	if first_follow != null and tower_target_offset >= 0.0:
		first_follow.progress = tower_target_offset
		first_record["progress"] = tower_target_offset
		demo.call("_process_antibody_node_attacks", 0.0)
	_assert_result("Retained tower participates after real wave start / 保留的塔在真实开波后参与战斗", first_enemy != null and not tower_fired_ids.is_empty() and tower_fired_ids[0] == first_enemy.get_instance_id(), "offset=%.2f fired=%s" % [tower_target_offset, tower_fired_ids])
	var hero_hp_target_before: int = int(first_enemy.call("get_hp")) if first_enemy != null else -1
	if hero_after != null and first_follow != null and path != null:
		var hero_progress: float = path.curve.get_closest_offset(hero_after.global_position)
		first_follow.progress = hero_progress
		first_record["progress"] = hero_progress
		controller.tick(0.0)
	var hero_participates: bool = controller.get_engaged_enemy() == first_enemy and first_enemy != null and int(first_enemy.call("get_hp")) <= hero_hp_target_before
	_assert_result("Retained Hero participates through real engagement after wave start / 保留的英雄在开波后通过真实交战参战", hero_participates, "engaged=%s hp=%d->%d" % [controller.get_engaged_enemy() == first_enemy, hero_hp_target_before, int(first_enemy.call("get_hp")) if first_enemy != null else -1])
	_assert_result("Wave start neither duplicates nor replaces deployed units / 开波不复制也不替换已部署单位", towers_after.size() == 1 and controller.get_manager().get_active_hero_count() == 1 and (towers_after[0] as Node2D).get_instance_id() == tower_id and controller.get_manager().get_hero().get_instance_id() == hero_id, "towers=%d heroes=%d" % [towers_after.size(), controller.get_manager().get_active_hero_count()])
	_assert_result("Fixed camera is unchanged with retained units / 保留已部署单位时固定相机不变", _camera_signature(demo) == camera_before, "before=%s after=%s" % [camera_before, _camera_signature(demo)])
	await _capture(context, SCREENSHOTS[2])
	await _destroy_context(context)


func _validate_failed_start_retains_pending() -> void:
	var context: Dictionary = await _create_context(SIZE_960, "FAILED START RETAINS PENDING / 开波失败保留待部署", ["Disabled Start Wave does not cancel / 无法开波时不取消", "Tower and Hero cases / 塔与英雄两类"])
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var camera_before: Dictionary = _camera_signature(demo)
	var wave_button: Button = demo.get("_wave_button") as Button
	await _dispatch_click(context, wave_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await _dispatch_click(context, (demo.get("_build_button") as Button).get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await _dispatch_motion(context, _world_to_screen(demo, TOWER_POINT))
	demo.call("_update_placement_preview")
	var preview_root: Node2D = demo.get("_placement_preview_root") as Node2D
	var energy_before: int = int(demo.get("_energy"))
	await _dispatch_click(context, wave_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	_assert_result("State-limited wave start preserves pending tower placement / 波次进行中无法开波时保留待放置塔", wave_button.disabled and bool(demo.call("_is_placement_preview_active")) and preview_root.visible and int(demo.get("_energy")) == energy_before, "disabled=%s preview=%s" % [wave_button.disabled, demo.call("_is_placement_preview_active")])
	var hud: HeroCardHUDInputController = demo.get("_hero_card_hud_input") as HeroCardHUDInputController
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	var hero_preview: Node2D = hud.get("_preview") as Node2D
	await _dispatch_motion(context, _world_to_screen(demo, HERO_POINT))
	await _dispatch_click(context, wave_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	_assert_result("State-limited wave start preserves pending Hero deployment / 波次进行中无法开波时保留待部署英雄", wave_button.disabled and controller.get_manager_state_name() == &"deploying" and hero_preview.visible and controller.get_manager().get_active_hero_count() == 0, "disabled=%s state=%s preview=%s" % [wave_button.disabled, controller.get_manager_state_name(), hero_preview.visible])
	await _capture(context, SCREENSHOTS[3])
	var active_camera_after: Dictionary = _camera_signature(demo)
	await _destroy_context(context)

	var exhausted_context: Dictionary = await _create_context(SIZE_960, "EXHAUSTED INDEX RETAINS PENDING / 波次索引结束保留待部署", ["No next wave / 无下一波", "Pending tower remains / 待放置塔保持"])
	var exhausted_demo: Ch01DemoScene = exhausted_context.get("demo") as Ch01DemoScene
	var exhausted_camera_before: Dictionary = _camera_signature(exhausted_demo)
	exhausted_demo.set("_current_wave_index", WAVE_PATHS.size() - 1)
	exhausted_demo.call("_refresh_gameplay_hud")
	var exhausted_button: Button = exhausted_demo.get("_wave_button") as Button
	await _dispatch_click(exhausted_context, (exhausted_demo.get("_build_button") as Button).get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	var exhausted_preview: Node2D = exhausted_demo.get("_placement_preview_root") as Node2D
	await _dispatch_click(exhausted_context, exhausted_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	_assert_result("Out-of-range wave index preserves pending deployment / 波次索引越界时保留待部署状态", exhausted_button.disabled and bool(exhausted_demo.call("_is_placement_preview_active")) and exhausted_preview.visible and int(exhausted_demo.get("_current_wave_index")) == WAVE_PATHS.size() - 1, "disabled=%s index=%d" % [exhausted_button.disabled, int(exhausted_demo.get("_current_wave_index"))])
	_assert_result("Fixed camera remains unchanged across failed-start cases / 开波失败场景固定相机不变", active_camera_after == camera_before and _camera_signature(exhausted_demo) == exhausted_camera_before, "active=%s exhausted=%s" % [active_camera_after, _camera_signature(exhausted_demo)])
	await _destroy_context(exhausted_context)


func _validate_selection_cancel_regressions() -> void:
	var context: Dictionary = await _create_context(SIZE_1536, "SELECTION CANCEL REGRESSION / 选择取消回归", ["Tower and Hero remain exclusive / 塔与英雄模式互斥", "Right-click and invalid-click cancel / 右键与非法左键取消"])
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var camera_before: Dictionary = _camera_signature(demo)
	var build_button: Button = demo.get("_build_button") as Button
	var hud: HeroCardHUDInputController = demo.get("_hero_card_hud_input") as HeroCardHUDInputController
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	var energy_before: int = int(demo.get("_energy"))

	await _dispatch_click(context, build_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	_assert_result("Selecting Hero while tower is pending cancels tower mode / 待放置塔时选择英雄会取消塔模式", not bool(demo.call("_is_placement_preview_active")) and controller.get_manager_state_name() == &"deploying", "tower=%s hero=%s" % [demo.call("_is_placement_preview_active"), controller.get_manager_state_name()])
	await _dispatch_click(context, Vector2(900.0, 420.0), MOUSE_BUTTON_RIGHT)

	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await _dispatch_click(context, build_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	_assert_result("Selecting tower while Hero is pending cancels Hero mode / 待部署英雄时选择塔会取消英雄模式", bool(demo.call("_is_placement_preview_active")) and controller.get_manager_state_name() == &"ready", "tower=%s hero=%s" % [demo.call("_is_placement_preview_active"), controller.get_manager_state_name()])
	await _dispatch_click(context, Vector2(900.0, 420.0), MOUSE_BUTTON_RIGHT)
	_assert_result("Tower right-click cancellation remains intact / 塔右键取消保持有效", not bool(demo.call("_is_placement_preview_active")) and (demo.get("_managed_towers") as Array).is_empty(), "energy=%d" % int(demo.get("_energy")))

	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await _dispatch_click(context, Vector2(900.0, 420.0), MOUSE_BUTTON_RIGHT)
	_assert_result("Hero right-click cancellation remains intact / 英雄右键取消保持有效", controller.get_manager_state_name() == &"ready" and controller.get_manager().get_active_hero_count() == 0 and not (hud.get("_preview") as Node2D).visible, "state=%s" % controller.get_manager_state_name())

	await _dispatch_click(context, build_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await _dispatch_click(context, _world_to_screen(demo, TOWER_INVALID_POINT), MOUSE_BUTTON_LEFT)
	_assert_result("Tower invalid left-click still cancels without placement / 塔非法左键仍取消且不生成塔", not bool(demo.call("_is_placement_preview_active")) and (demo.get("_managed_towers") as Array).is_empty(), "energy=%d" % int(demo.get("_energy")))

	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await _dispatch_click(context, _world_to_screen(demo, HERO_INVALID_POINT), MOUSE_BUTTON_LEFT)
	_assert_result("Hero invalid left-click still cancels without deployment / 英雄非法左键仍取消且不生成英雄", controller.get_manager_state_name() == &"ready" and controller.get_manager().get_active_hero_count() == 0, "state=%s" % controller.get_manager_state_name())
	_assert_result("All cancel and exclusion paths preserve energy and unit counts / 全部取消与互斥路径保持能源和单位数量", int(demo.get("_energy")) == energy_before and (demo.get("_managed_towers") as Array).is_empty() and controller.get_manager().get_active_hero_count() == 0, "energy=%d->%d" % [energy_before, int(demo.get("_energy"))])
	_assert_result("Fixed camera is unchanged through exclusion and cancel paths / 互斥与取消路径固定相机不变", _camera_signature(demo) == camera_before, "before=%s after=%s" % [camera_before, _camera_signature(demo)])
	await _destroy_context(context)


func _validate_plain_wave_start() -> void:
	var context: Dictionary = await _create_context(SIZE_960, "PLAIN WAVE START / 普通开波", ["No pending selection / 无待部署选择"])
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	await _dispatch_click(context, (demo.get("_wave_button") as Button).get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	_assert_result("Wave start without pending selection remains unchanged / 无待部署选择时开波逻辑保持", bool(demo.get("_wave_in_progress")) and int(demo.get("_current_wave_index")) == 0 and (demo.get("_enemy_records") as Array).size() == 1, "wave=%s index=%d enemies=%d" % [demo.get("_wave_in_progress"), int(demo.get("_current_wave_index")), (demo.get("_enemy_records") as Array).size()])
	var loaded_waves: Array[WaveDefinition] = []
	for path: String in WAVE_PATHS:
		var definition: WaveDefinition = load(path) as WaveDefinition
		if definition != null:
			loaded_waves.append(definition)
	var sequential: bool = loaded_waves.size() == WAVE_PATHS.size()
	for index: int in range(loaded_waves.size()):
		sequential = sequential and loaded_waves[index].wave_number == index + 1 and loaded_waves[index].is_valid()
	_assert_result("Formal five-wave definitions remain valid and sequential / 正式五波定义保持有效且连续", sequential, "waves=%s" % str(loaded_waves.map(func(definition: WaveDefinition) -> int: return definition.wave_number)))
	_assert_result("Plain wave start does not create or remove deployed units / 普通开波不创建或删除已部署单位", (demo.get("_managed_towers") as Array).is_empty() and (demo.get("_hero_card_controller") as HeroCardDemoController).get_manager().get_active_hero_count() == 0, "towers=%d heroes=%d" % [(demo.get("_managed_towers") as Array).size(), (demo.get("_hero_card_controller") as HeroCardDemoController).get_manager().get_active_hero_count()])
	await _destroy_context(context)


func _place_tower(context: Dictionary, world_position: Vector2) -> bool:
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	await _dispatch_click(context, (demo.get("_build_button") as Button).get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	var screen_position: Vector2 = _world_to_screen(demo, world_position)
	await _dispatch_motion(context, screen_position)
	demo.call("_update_placement_preview")
	await _dispatch_click(context, screen_position, MOUSE_BUTTON_LEFT)
	return (demo.get("_managed_towers") as Array).size() == 1


func _deploy_hero(context: Dictionary, world_position: Vector2) -> bool:
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var hud: HeroCardHUDInputController = demo.get("_hero_card_hud_input") as HeroCardHUDInputController
	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	var screen_position: Vector2 = _world_to_screen(demo, world_position)
	await _dispatch_motion(context, screen_position)
	await _dispatch_click(context, screen_position, MOUSE_BUTTON_LEFT)
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	return controller.get_manager_state_name() == &"deployed"


func _find_curve_offset_in_range(curve: Curve2D, origin: Vector2, minimum_distance: float, maximum_distance: float) -> float:
	if curve == null or not origin.is_finite():
		return -1.0
	var offset: float = 0.0
	while offset <= curve.get_baked_length():
		var distance: float = origin.distance_to(curve.sample_baked(offset))
		if distance >= minimum_distance and distance <= maximum_distance:
			return offset
		offset += 4.0
	return -1.0


func _create_context(size: Vector2i, title: String, details: PackedStringArray) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = true
	viewport.world_2d = World2D.new()
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	var overlay: EvidenceOverlay = EvidenceOverlay.new()
	viewport.add_child(overlay)
	overlay.configure(size, title, details)
	await _wait_frames(8)
	demo.set_process(false)
	demo.call("_refresh_camera_for_viewport")
	return {"viewport": viewport, "demo": demo, "last_pointer": Vector2.ZERO}


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(3)


func _dispatch_motion(context: Dictionary, screen_position: Vector2) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	var previous: Vector2 = context.get("last_pointer", screen_position) as Vector2
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = screen_position
	event.global_position = screen_position
	event.relative = screen_position - previous
	viewport.push_input(event, true)
	context["last_pointer"] = screen_position
	await _wait_frames(2)


func _dispatch_click(context: Dictionary, screen_position: Vector2, button: MouseButton) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	await _dispatch_motion(context, screen_position)
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = screen_position
		event.global_position = screen_position
		event.button_index = button
		event.pressed = pressed
		event.button_mask = (1 << (int(button) - 1)) as MouseButtonMask if pressed else 0 as MouseButtonMask
		viewport.push_input(event, true)
		await _wait_frames(2)


func _capture(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	var valid_renderer: bool = not OS.has_feature("headless") and DisplayServer.get_name().to_lower() != "headless" and not RenderingServer.get_video_adapter_name().to_lower().contains("dummy")
	if viewport == null or not valid_renderer:
		_assert_result("Real viewport renderer is available / 真实视口渲染器可用", false, "display=%s adapter=%s" % [DisplayServer.get_name(), RenderingServer.get_video_adapter_name()])
		return
	await _wait_frames(8)
	var image: Image = viewport.get_texture().get_image()
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.save_png(path) == OK
	var loaded: Image = Image.load_from_file(path) if saved else null
	var valid: bool = loaded != null and not loaded.is_empty() and loaded.get_size() == viewport.size
	if valid:
		_screenshots[filename] = {"path": path, "size": [viewport.size.x, viewport.size.y], "sha256": FileAccess.get_sha256(path), "real_viewport": true}
	_assert_result("Real viewport screenshot %s / 真实视口截图%s" % [filename, filename], valid, "path=%s size=%s" % [path, viewport.size])


func _camera_signature(demo: Ch01DemoScene) -> Dictionary:
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	return {"position": camera.position, "zoom": camera.zoom}


func _world_to_screen(demo: Ch01DemoScene, world_position: Vector2) -> Vector2:
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	return camera.get_canvas_transform() * world_position


func _wait_frames(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame


func _read_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
	return ""


func _write_reports() -> bool:
	var mapping: Array[Dictionary] = _acceptance_mapping()
	var payload: Dictionary = {
		"task_id": "CH01-WAVE-START-CANCEL-PENDING-01",
		"status": "independently_verified_candidate",
		"tests": _results.size(),
		"expected_tests": EXPECTED_TEST_COUNT,
		"passed": _passed_count(),
		"failed": _failure_count(),
		"results": _results,
		"acceptance_mapping": mapping,
		"screenshots": _screenshots,
		"godot": Engine.get_version_info().get("string", "unknown"),
		"renderer": RenderingServer.get_video_adapter_name(),
	}
	var json_ok: bool = _write_text(_output_dir.path_join("validation_results.json"), JSON.stringify(payload, "  "))
	var review: String = "# Ch01 Wave Start Deployment Cancellation\n\n"
	review += "- Status: independently_verified candidate / 独立验证候选。\n"
	review += "- Scope: pending tower and Hero Card selection cancellation through the real Start Wave button. / 范围：通过真实开始波次按钮取消待放置塔与待部署英雄卡。\n"
	review += "- Does not prove normal-speed balance, final UI art, or user acceptance. / 不证明正常速度平衡、最终UI美术或用户接受。\n\n"
	review += "## Acceptance Mapping / 验收映射\n\n"
	for item: Dictionary in mapping:
		review += "### %s\n\n" % String(item.get("id", ""))
		review += "- Target / 验收目标: %s\n" % String(item.get("target", ""))
		review += "- Independent basis / 独立判定依据: %s\n" % String(item.get("basis", ""))
		review += "- Evidence / 输出证据: %s\n" % String(item.get("evidence", ""))
		review += "- Not proven / 未覆盖: %s\n\n" % String(item.get("not_proven", ""))
	review += "## Assertions / 独立断言\n\n"
	for result: Dictionary in _results:
		review += "- %s %s — %s\n" % ["PASS" if bool(result.get("passed")) else "FAIL", result.get("target"), result.get("evidence")]
	var review_ok: bool = _write_text(_output_dir.path_join("validation_review.md"), review)
	var log_ok: bool = _write_text(_output_dir.path_join("validation.log"), "\n".join(_log_lines) + "\n")
	return json_ok and review_ok and log_ok


func _acceptance_mapping() -> Array[Dictionary]:
	return [
		{
			"id": "A. Pending tower / 待放置塔",
			"target": "A successful real Start Wave click clears tower model, range preview, placement highlight and selected build button without spending energy or creating a tower.",
			"basis": "SubViewport mouse events plus wave state, preview root, derived region, button, energy and TowerManager list cross-checks.",
			"evidence": "wave_start_cancel_tower_1536x864.png and validation.log.",
			"not_proven": "Final placement UI art or player preference.",
		},
		{
			"id": "B. Pending Hero / 待部署英雄",
			"target": "A successful real Start Wave click returns DEPLOYING to READY, clears Hero preview/result and creates no Hero.",
			"basis": "Real card and wave button input cross-checked against HUD preview, HeroCardManager state/count and unchanged energy.",
			"evidence": "wave_start_cancel_hero_960x540.png and validation.log.",
			"not_proven": "Final Hero Card HUD art.",
		},
		{
			"id": "C. Confirmed units / 已确认单位",
			"target": "Confirmed tower and Hero keep identity and participate after wave start.",
			"basis": "Instance IDs/counts, real Wave 1 enemy, tower projectile signal, enemy HP and real EngagementCoordinator binding.",
			"evidence": "wave_start_retains_deployed_units_1536x864.png and validation.log.",
			"not_proven": "Long-term balance or complete combat pacing.",
		},
		{
			"id": "D. Five-wave regression / 五波回归",
			"target": "No-pending Wave 1 start and formal Wave 1-5 definitions remain valid; complete five-wave Victory remains intact.",
			"basis": "This scene loads all five definitions independently; the existing Demo R4 validation runs the full formal wave loop.",
			"evidence": "validation.log plus regression_demo_r4/ch01_demo_r4_verify_victory_1536x864.png.",
			"not_proven": "Normal-speed human play feel or economy balance.",
		},
		{
			"id": "E. Failed start / 无法开波",
			"target": "State-limited and out-of-range wave starts retain current pending deployment; configuration failure returns before cleanup.",
			"basis": "Disabled real wave-button input and live pending state, plus independent source-order inspection for configuration failure.",
			"evidence": "wave_start_failure_retains_pending_960x540.png and validation.log.",
			"not_proven": "Recovery from externally corrupted Resource files.",
		},
		{
			"id": "F. Input regression / 输入回归",
			"target": "Tower/Hero mutual exclusion, right-click cancellation and invalid left-click cancellation remain intact.",
			"basis": "Real mouse events cross-checked with Manager states, preview nodes, energy and unit counts.",
			"evidence": "validation.log.",
			"not_proven": "Mobile touch input.",
		},
		{
			"id": "G. Result and camera regression / 胜负与相机回归",
			"target": "Victory, Defeat and fixed camera remain unchanged.",
			"basis": "Camera signatures in every new scenario plus existing full Demo Victory/Defeat validation.",
			"evidence": "validation.log and regression_demo_r4 Victory/Defeat screenshots and review.",
			"not_proven": "Final result-screen presentation.",
		},
	]


func _write_text(path: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size() > 0


func _assert_result(target: String, passed: bool, evidence: String) -> void:
	_results.append({"target": target, "passed": passed, "evidence": evidence})
	_log_lines.append("%s | %s | %s" % ["PASS" if passed else "FAIL", target, evidence])
	print("%s %s | %s" % ["PASS" if passed else "FAIL", target, evidence])


func _failure_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		count += 0 if bool(result.get("passed")) else 1
	return count


func _passed_count() -> int:
	return _results.size() - _failure_count()

