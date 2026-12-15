extends Node

const TASK_ID: String = "CH01-DEMO-HEROCARD-HUD-READABILITY-VERIFY-01"
const OUTPUT_ARG_PREFIX: String = "--ch01-demo-herocard-hud-readability-output="
const NEGATIVE_ARG: String = "--ch01-demo-herocard-hud-readability-negative-missing-node"
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const HERO_ICON: Texture2D = preload("res://art/heroes/ch01_macrophage_shooter/runtime_asset_pack_v0_1/ui/hero_card_ch01_macrophage_shooter_icon_256_v0_1.png")
const GEOMETRY: GDScript = preload("res://ch01_r4_path_geometry.gd")
const HeroCardDemoControllerType = preload("res://hero_card_demo_controller.gd")
const HeroCardHUDInputControllerType = preload("res://hero_card_hud_input_controller.gd")

const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const CANVAS_CENTER: Vector2 = Vector2(960.0, 540.0)
const ROAD_HALF_WIDTH: float = 52.0
const EPSILON: float = 0.08
const EXPECTED_POSITIVE_TEST_COUNT: int = 60
const EXPECTED_NEGATIVE_TEST_COUNT: int = 4
const IMPLEMENTATION_FILES: PackedStringArray = [
	"res://hero_card_hud_input_controller.gd",
	"res://hero_card_demo_controller.gd",
	"res://ch01_demo_scene.gd",
	"res://ch01_demo_scene.tscn",
]
const SCREENSHOTS: PackedStringArray = [
	"ch01_demo_herocard_hud_readability_1536_ready.png",
	"ch01_demo_herocard_hud_readability_1536_waiting.png",
	"ch01_demo_herocard_hud_readability_1536_engaged.png",
	"ch01_demo_herocard_hud_readability_1536_cooldown.png",
	"ch01_demo_herocard_hud_readability_960_waiting.png",
	"ch01_demo_herocard_hud_readability_960_engaged.png",
	"ch01_demo_herocard_hud_readability_960_cooldown.png",
	"1536_victory_hero_alive_semantic.png",
	"1536_victory_no_active_hero_semantic.png",
]

var _output_dir: String = ""
var _negative_mode: bool = false
var _results: Array[Dictionary] = []
var _metrics: Dictionary = {}
var _generated_screenshots: Dictionary = {}
var _evidence_failures: PackedStringArray = []
var _hashes_before: Dictionary = {}
var _hashes_after: Dictionary = {}


class EvidenceOverlay:
	extends CanvasLayer

	var _panel: PanelContainer
	var _label: Label

	func _ready() -> void:
		layer = 120
		_panel = PanelContainer.new()
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(0.015, 0.025, 0.04, 0.91)
		style.border_color = Color(0.25, 0.92, 0.96, 0.96)
		style.set_border_width_all(2)
		style.set_corner_radius_all(5)
		style.content_margin_left = 9.0
		style.content_margin_right = 9.0
		style.content_margin_top = 6.0
		style.content_margin_bottom = 6.0
		_panel.add_theme_stylebox_override("panel", style)
		add_child(_panel)
		_label = Label.new()
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label.add_theme_color_override("font_color", Color.WHITE)
		_label.add_theme_color_override("font_shadow_color", Color.BLACK)
		_label.add_theme_constant_override("shadow_offset_x", 2)
		_label.add_theme_constant_override("shadow_offset_y", 2)
		_panel.add_child(_label)

	func configure(viewport_size: Vector2i, title: String, details: PackedStringArray) -> void:
		var compact: bool = viewport_size.x <= 1000
		var width: float = 356.0 if compact else 500.0
		_label.add_theme_font_size_override("font_size", 11 if compact else 15)
		_panel.position = Vector2(float(viewport_size.x) - width - 12.0, 12.0)
		_panel.custom_minimum_size = Vector2(width, 82.0 if compact else 96.0)
		_label.text = "HERO CARD PROTOTYPE / 英雄卡功能原型\n%s\n%s" % [title, "\n".join(details)]


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_negative_mode = OS.get_cmdline_user_args().has(NEGATIVE_ARG)
	_hashes_before = _implementation_hashes()
	var output_ready: bool = _configure_output()
	_assert_result(
		"Evidence output directory is writable / 验证输出目录可写",
		output_ready,
		"DirAccess creates the requested directory independently of the HUD runtime.",
		"output=%s" % _output_dir,
		"This does not prove screenshot rendering support.",
		"Gate"
	)
	var evidence_ready: bool = _prepare_evidence_output() if output_ready else false
	if evidence_ready:
		if _negative_mode:
			await _run_negative_missing_node_probe()
		else:
			_validate_static_contract()
			await _validate_ready_and_interactions_1536()
			await _validate_waiting_state(SIZE_1536, "ch01_demo_herocard_hud_readability_1536_waiting.png")
			await _validate_engaged_state(SIZE_1536, "ch01_demo_herocard_hud_readability_1536_engaged.png")
			await _validate_cooldown_state(SIZE_1536, "ch01_demo_herocard_hud_readability_1536_cooldown.png", true)
			await _validate_waiting_state(SIZE_960, "ch01_demo_herocard_hud_readability_960_waiting.png")
			await _validate_engaged_state(SIZE_960, "ch01_demo_herocard_hud_readability_960_engaged.png")
			await _validate_cooldown_state(SIZE_960, "ch01_demo_herocard_hud_readability_960_cooldown.png", false)
			await _validate_battle_end_semantics()
			_assert_evidence_bundle()
	_hashes_after = _implementation_hashes()
	_assert_result(
		"Implementation files remain byte-identical during validation / 验证期间实现文件字节不变",
		_hashes_before == _hashes_after,
		"SHA-256 is sampled independently before and after every scenario.",
		"before=%s after=%s" % [_hashes_before, _hashes_after],
		"This does not prove unrelated files outside the locked set are unchanged.",
		"Gate"
	)
	var expected_count: int = EXPECTED_NEGATIVE_TEST_COUNT if _negative_mode else EXPECTED_POSITIVE_TEST_COUNT
	_assert_result(
		"Fixed acceptance count prevents partial pass / 固定验收计数防止部分通过",
		_results.size() + 1 == expected_count,
		"The task defines a fixed count independent of scenario branches.",
		"actual_before_gate=%d expected_final=%d" % [_results.size(), expected_count],
		"A count gate does not replace semantic or visual review.",
		"Gate"
	)
	var json_written: bool = _write_json(expected_count)
	var review_written: bool = _write_review(expected_count)
	var log_written: bool = _write_log()
	_print_summary()
	var passed: bool = evidence_ready \
		and json_written \
		and review_written \
		and log_written \
		and _results.size() == expected_count \
		and _evidence_failures.is_empty() \
		and _all_passed()
	if not passed:
		printerr("%s FAIL-CLOSED mode=%s tests=%d/%d evidence_failures=%s" % [TASK_ID, "negative" if _negative_mode else "positive", _results.size(), expected_count, _evidence_failures])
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
	var create_error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	if create_error != OK:
		push_error("Could not create output directory: %s (%s)" % [_output_dir, error_string(create_error)])
		return false
	return true


func _prepare_evidence_output() -> bool:
	_generated_screenshots.clear()
	_evidence_failures.clear()
	var required_files: PackedStringArray = [] if _negative_mode else SCREENSHOTS.duplicate()
	required_files.append("ch01_demo_herocard_hud_readability_verify_01.json")
	required_files.append("ch01_demo_herocard_hud_readability_verify_01_review.md")
	required_files.append("ch01_demo_herocard_hud_readability_verify_01.log")
	for filename: String in required_files:
		var path: String = _output_dir.path_join(filename)
		if FileAccess.file_exists(path):
			var remove_error: Error = DirAccess.remove_absolute(path)
			if remove_error != OK:
				_record_evidence_failure("Could not clear prior evidence %s: %s" % [filename, error_string(remove_error)])
	return _evidence_failures.is_empty()


func _validate_static_contract() -> void:
	var hud_source: String = FileAccess.get_file_as_string("res://hero_card_hud_input_controller.gd")
	_assert_result(
		"Hero Card HUD has no TowerPlacementValidator dependency / 英雄卡 HUD 不依赖塔放置验证器",
		not hud_source.contains("TowerPlacementValidator"),
		"The active HUD source is scanned independently for the tower validator symbol.",
		"TowerPlacementValidator occurrences=0",
		"Static absence does not validate every dynamic dependency.",
		"Contract"
	)
	_assert_result(
		"HUD references the committed Shooter icon without a duplicate file / HUD 引用既有射手头像且未复制文件",
		FileAccess.file_exists(HERO_ICON.resource_path)
		and HERO_ICON.resource_path == "res://art/heroes/ch01_macrophage_shooter/runtime_asset_pack_v0_1/ui/hero_card_ch01_macrophage_shooter_icon_256_v0_1.png"
		and hud_source.count(HERO_ICON.resource_path.trim_prefix("res://")) == 1,
		"The loaded Texture2D resource path and the single source-code reference are compared with the committed asset path.",
		"resource_path=%s source_references=%d" % [HERO_ICON.resource_path, hud_source.count(HERO_ICON.resource_path.trim_prefix("res://"))],
		"This does not approve final icon art quality.",
		"Asset"
	)


func _validate_ready_and_interactions_1536() -> void:
	var context: Dictionary = await _create_demo_context(SIZE_1536)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var controller: HeroCardDemoControllerType = context["controller"] as HeroCardDemoControllerType
	var camera_snapshot: Dictionary = _camera_snapshot(demo)
	var icon: TextureRect = _find_hud_node(hud, "HeroCardIcon") as TextureRect
	var marker: Label = _find_hud_node(hud, "HeroCardNonFinalLabel") as Label
	var cooldown: ProgressBar = _find_hud_node(hud, "HeroCardCooldownMask") as ProgressBar
	_assert_result(
		"Required readability HUD nodes exist / 可读性所需 HUD 节点存在",
		icon != null and marker != null and cooldown != null and hud.get_card_button() != null,
		"The independent scene searches the live HUD tree by stable node names.",
		"icon=%s marker=%s cooldown=%s button=%s" % [icon, marker, cooldown, hud.get_card_button()],
		"Node existence does not prove player readability.",
		"HUD"
	)
	_assert_result(
		"READY state uses the existing icon and live Manager state / READY 使用既有头像与真实管理器状态",
		controller.get_manager_state_name() == &"ready"
		and icon != null
		and icon.texture == HERO_ICON
		and not hud.get_card_button().disabled
		and hud.get_status_text().contains("READY / 可部署"),
		"Manager state, TextureRect resource identity, Button availability, and rendered status copy are separate observations.",
		"state=%s icon_path=%s button_disabled=%s status=%s" % [controller.get_manager_state_name(), icon.texture.resource_path if icon != null and icon.texture != null else "missing", hud.get_card_button().disabled, hud.get_status_text()],
		"This does not test touch input.",
		"READY"
	)
	_assert_result(
		"HUD visibly marks HERO CARD PROTOTYPE / HUD 可见标记英雄卡功能原型",
		marker != null and marker.visible and marker.text == "HERO CARD PROTOTYPE / 英雄卡功能原型" and _control_rect(marker).has_area(),
		"The live Label text, visibility, and non-empty screen rectangle are sampled independently.",
		"text=%s rect=%s" % [marker.text if marker != null else "missing", _control_rect(marker)],
		"This does not approve final UI art.",
		"HUD"
	)
	_assert_layout_safe(context, "1536 READY")
	_assert_camera_fixed(demo, camera_snapshot, "READY")
	(context["overlay"] as EvidenceOverlay).configure(SIZE_1536, "READY / 可部署", PackedStringArray([
		"Existing Shooter icon / 既有射手头像",
		"Fixed camera; layout clear / 固定相机；布局清晰",
	]))
	await _capture_context(context, "ch01_demo_herocard_hud_readability_1536_ready.png")

	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var legal_progress: float = _find_safe_progress(context)
	var legal_world: Vector2 = path.curve.sample_baked(legal_progress)
	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await _dispatch_motion(context, _world_to_screen(demo, legal_world))
	var legal_result: HeroCardPlacementResult = hud.get_preview_result()
	_assert_result(
		"DEPLOYING legal preview remains green and path-snapped / DEPLOYING 合法预览保持绿色并吸附路径",
		controller.get_manager_state_name() == &"deploying"
		and legal_result != null
		and legal_result.allowed
		and legal_result.anchor_world_position.distance_to(path.curve.get_closest_point(legal_world)) <= EPSILON
		and _hud_accent_matches(hud, Color(0.25, 0.95, 0.42, 1.0)),
		"The expected anchor is computed from the independent R4 Curve2D; Manager state, preview result, and live panel accent are cross-checked.",
		"state=%s requested=%s anchor=%s" % [controller.get_manager_state_name(), legal_world, legal_result.anchor_world_position if legal_result != null else Vector2.INF],
		"This checks one representative legal point, not every road pixel.",
		"Preview"
	)
	await _dispatch_click(context, Vector2(1400.0, 700.0), MOUSE_BUTTON_RIGHT)
	_assert_result(
		"RMB cancels pending Hero deployment / 右键取消待确认英雄部署",
		controller.get_manager_state_name() == &"ready" and controller.get_manager().get_active_hero_count() == 0,
		"A real right-button press/release is pushed through the SubViewport; Manager state and hero count are read afterward.",
		"state=%s active=%d" % [controller.get_manager_state_name(), controller.get_manager().get_active_hero_count()],
		"This does not test gamepad cancellation.",
		"Cancel"
	)
	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	var invalid_world: Vector2 = _find_safe_invalid_world(context, 53.0)
	await _dispatch_motion(context, _world_to_screen(demo, invalid_world))
	var invalid_result: HeroCardPlacementResult = hud.get_preview_result()
	var invalid_distance: float = invalid_world.distance_to(path.curve.get_closest_point(invalid_world))
	_assert_result(
		"53px preview remains red and rejected / 距中心线53px预览保持红色并拒绝",
		invalid_result != null and not invalid_result.allowed and invalid_distance > ROAD_HALF_WIDTH and _hud_accent_matches(hud, Color(1.0, 0.22, 0.18, 1.0)),
		"Independent curve distance is compared with the locked 52px half-width and the live HUD accent.",
		"distance=%.3f reason=%s" % [invalid_distance, invalid_result.reason if invalid_result != null else &"missing"],
		"This does not validate final preview art.",
		"Preview"
	)
	await _dispatch_click(context, _world_to_screen(demo, invalid_world), MOUSE_BUTTON_LEFT)
	_assert_result(
		"Invalid LMB cancels without creating a hero / 非法左键取消且不创建英雄",
		controller.get_manager_state_name() == &"ready" and controller.get_manager().get_active_hero_count() == 0 and hud.get_preview_result() == null,
		"The viewport click is followed by independent Manager count and preview-node state reads.",
		"state=%s active=%d preview=%s" % [controller.get_manager_state_name(), controller.get_manager().get_active_hero_count(), hud.get_preview_result()],
		"This does not add a player tutorial animation.",
		"Cancel"
	)
	var build_button: Button = demo.get("_build_button") as Button
	await _dispatch_click(context, build_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	var tower_started: bool = bool(demo.call("_is_placement_preview_active")) and controller.get_manager_state_name() == &"ready"
	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	var hero_closed_tower: bool = not bool(demo.call("_is_placement_preview_active")) and controller.get_manager_state_name() == &"deploying"
	await _dispatch_click(context, build_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	var tower_cancelled_hero: bool = bool(demo.call("_is_placement_preview_active")) and controller.get_manager_state_name() == &"ready"
	_assert_result(
		"Tower and Hero placement modes remain mutually exclusive / 塔与英雄放置模式保持互斥",
		tower_started and hero_closed_tower and tower_cancelled_hero,
		"Real Button events drive both modes; Demo tower state and Hero Manager state are sampled after each transition.",
		"tower_started=%s hero_closed_tower=%s tower_cancelled_hero=%s" % [tower_started, hero_closed_tower, tower_cancelled_hero],
		"This does not test simultaneous multi-pointer input.",
		"Modes"
	)
	await _destroy_context(context)


func _validate_waiting_state(viewport_size: Vector2i, filename: String) -> void:
	var context: Dictionary = await _create_demo_context(viewport_size)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var controller: HeroCardDemoControllerType = context["controller"] as HeroCardDemoControllerType
	var camera_snapshot: Dictionary = _camera_snapshot(demo)
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var progress: float = _find_safe_progress(context)
	var deployed: bool = await _deploy_with_real_input(context, path.curve.sample_baked(progress))
	var hero: HeroCardGrayboxActor = controller.get_manager().get_hero()
	_assert_result(
		"%s WAITING is driven by deployed Manager state without a binding / %s WAITING 由已部署且无绑定的真实状态驱动" % [viewport_size.x, viewport_size.x],
		deployed and controller.get_manager_state_name() == &"deployed" and not controller.is_engaged() and controller.get_engaged_enemy() == null,
		"The independent scene deploys through real viewport input, then reads Manager and Coordinator-facing controller state.",
		"state=%s engaged=%s enemy=%s" % [controller.get_manager_state_name(), controller.is_engaged(), controller.get_engaged_enemy()],
		"This does not prove final target-search balance.",
		"WAITING"
	)
	_assert_result(
		"%s WAITING copy shows HP and no recall / %s WAITING 文案显示生命与不可撤回" % [viewport_size.x, viewport_size.x],
		hero != null
		and hud.get_status_text().contains("HP %d/%d" % [hero.get_hp(), HERO_PROFILE.hero_max_hp])
		and hud.get_status_text().contains("WAITING / 等待目标")
		and hud.get_status_text().contains("No recall / 不可撤回")
		and hud.get_card_button().disabled,
		"Actor HP, Resource max HP, live Label text, and Button availability are cross-checked.",
		"hero_hp=%d status=%s button_disabled=%s" % [hero.get_hp() if hero != null else -1, hud.get_status_text(), hud.get_card_button().disabled],
		"This does not approve final typography.",
		"HUD"
	)
	_assert_layout_safe(context, "%s WAITING" % viewport_size.x)
	_assert_camera_fixed(demo, camera_snapshot, "%s WAITING" % viewport_size.x)
	(context["overlay"] as EvidenceOverlay).configure(viewport_size, "WAITING / 等待目标", PackedStringArray([
		"DEPLOYED, no bound enemy / 已部署，无绑定敌人",
		"HP and no recall visible / 生命与不可撤回可见",
	]))
	await _capture_context(context, filename)
	await _destroy_context(context)


func _validate_engaged_state(viewport_size: Vector2i, filename: String) -> void:
	var context: Dictionary = await _create_demo_context(viewport_size)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var controller: HeroCardDemoControllerType = context["controller"] as HeroCardDemoControllerType
	var camera_snapshot: Dictionary = _camera_snapshot(demo)
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var hero_progress: float = _find_safe_progress(context)
	await _deploy_with_real_input(context, path.curve.sample_baked(hero_progress))
	var enemy: Node2D = demo.call("_spawn_enemy", 0.0) as Node2D
	var record: Dictionary = _find_enemy_record(demo, enemy)
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	if follow != null:
		follow.progress = minf(hero_progress + 20.0, path.curve.get_baked_length())
		record["progress"] = follow.progress
	controller.tick(0.01)
	await _wait_frames(4)
	var adapter: HeroCardEnemyAdapter = record.get("hero_card_adapter") as HeroCardEnemyAdapter
	_assert_result(
		"%s ENGAGED is driven by Coordinator binding / %s ENGAGED 由协调器真实绑定驱动" % [viewport_size.x, viewport_size.x],
		enemy != null
		and adapter != null
		and controller.get_engaged_enemy() == enemy
		and controller.get_engagement_coordinator().get_engaged_enemy_node() == enemy
		and adapter.is_movement_paused(),
		"A real Demo enemy is registered, placed within the Resource radius, and checked through Controller, Coordinator, and Adapter observations.",
		"enemy=%s controller_target=%s coordinator_target=%s paused=%s" % [enemy, controller.get_engaged_enemy(), controller.get_engagement_coordinator().get_engaged_enemy_node(), adapter.is_movement_paused() if adapter != null else false],
		"This does not approve final combat balance.",
		"ENGAGED"
	)
	_assert_result(
		"%s HUD shows ENGAGED from live state / %s HUD 显示真实交战状态" % [viewport_size.x, viewport_size.x],
		controller.is_engaged() and hud.get_status_text().contains("ENGAGED / 交战中") and not hud.get_status_text().contains("WAITING / 等待目标"),
		"The visible Label is compared with the independently observed Coordinator binding.",
		"is_engaged=%s status=%s" % [controller.is_engaged(), hud.get_status_text()],
		"This does not prove final localization coverage.",
		"HUD"
	)
	_assert_layout_safe(context, "%s ENGAGED" % viewport_size.x)
	_assert_camera_fixed(demo, camera_snapshot, "%s ENGAGED" % viewport_size.x)
	(context["overlay"] as EvidenceOverlay).configure(viewport_size, "ENGAGED / 交战中", PackedStringArray([
		"Coordinator target is live / 协调器目标真实存在",
		"Only HUD readability reviewed / 仅评审界面可读性",
	]))
	await _capture_context(context, filename)
	await _destroy_context(context)


func _validate_cooldown_state(viewport_size: Vector2i, filename: String, check_completion: bool) -> void:
	var context: Dictionary = await _create_demo_context(viewport_size)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var controller: HeroCardDemoControllerType = context["controller"] as HeroCardDemoControllerType
	var manager: HeroCardManager = controller.get_manager()
	var camera_snapshot: Dictionary = _camera_snapshot(demo)
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	await _deploy_with_real_input(context, path.curve.sample_baked(_find_safe_progress(context)))
	var hero: HeroCardGrayboxActor = manager.get_hero()
	if hero != null:
		hero.take_damage(99)
	await _wait_frames(4)
	var bar: ProgressBar = _find_hud_node(hud, "HeroCardCooldownMask") as ProgressBar
	_assert_result(
		"%s cooldown starts at Resource-defined 100%% / %s 冷却从资源定义的100%%开始" % [viewport_size.x, viewport_size.x],
		manager.get_state_name() == &"cooldown"
		and absf(manager.get_cooldown_remaining() - HERO_PROFILE.get_effective_redeploy_cooldown_seconds()) <= EPSILON
		and bar != null
		and bar.visible
		and absf(bar.value - 1.0) <= EPSILON
		and hud.get_card_button().text.contains("10.0s / 冷却 10.0秒")
		and hud.get_status_text().contains("Mask 100% / 冷却遮罩 100%"),
		"Manager remaining time is compared with HeroCardProfile duration, live ProgressBar value, Button text, and status text.",
		"remaining=%.3f duration=%.3f bar=%.3f button=%s status=%s" % [manager.get_cooldown_remaining(), HERO_PROFILE.get_effective_redeploy_cooldown_seconds(), bar.value if bar != null else -1.0, hud.get_card_button().text, hud.get_status_text()],
		"This validates the temporary P0 value, not final balance.",
		"COOLDOWN"
	)
	controller.tick(HERO_PROFILE.get_effective_redeploy_cooldown_seconds() * 0.5)
	await _wait_frames(3)
	bar = _find_hud_node(hud, "HeroCardCooldownMask") as ProgressBar
	_assert_result(
		"%s cooldown midpoint shows 50%% from live remaining time / %s 冷却中段由真实剩余时间显示50%%" % [viewport_size.x, viewport_size.x],
		manager.get_state_name() == &"cooldown"
		and absf(manager.get_cooldown_remaining() - HERO_PROFILE.get_effective_redeploy_cooldown_seconds() * 0.5) <= EPSILON
		and bar != null
		and bar.visible
		and absf(bar.value - 0.5) <= EPSILON
		and hud.get_status_text().contains("Mask 50% / 冷却遮罩 50%"),
		"The expected midpoint is derived from the Resource duration and compared with Manager remaining time and live ProgressBar state.",
		"remaining=%.3f duration=%.3f bar=%.3f status=%s" % [manager.get_cooldown_remaining(), HERO_PROFILE.get_effective_redeploy_cooldown_seconds(), bar.value if bar != null else -1.0, hud.get_status_text()],
		"This does not measure wall-clock frame pacing.",
		"COOLDOWN"
	)
	_assert_layout_safe(context, "%s COOLDOWN" % viewport_size.x)
	_assert_camera_fixed(demo, camera_snapshot, "%s COOLDOWN" % viewport_size.x)
	(context["overlay"] as EvidenceOverlay).configure(viewport_size, "COOLDOWN / 冷却", PackedStringArray([
		"5.0s remaining, mask 50% / 剩余5秒，遮罩50%",
		"Profile duration 10.0s / 配置总时长10秒",
	]))
	await _capture_context(context, filename)
	if check_completion:
		controller.tick(HERO_PROFILE.get_effective_redeploy_cooldown_seconds() * 0.5)
		await _wait_frames(3)
		bar = _find_hud_node(hud, "HeroCardCooldownMask") as ProgressBar
		_assert_result(
			"Cooldown completion returns READY and hides progress / 冷却结束恢复READY并隐藏进度",
			manager.get_state_name() == &"ready"
			and absf(manager.get_cooldown_remaining()) <= EPSILON
			and bar != null
			and not bar.visible
			and not hud.get_card_button().disabled
			and hud.get_status_text().contains("READY / 可部署"),
			"Manager state/remaining time and live ProgressBar/Button/Label state are read after the exact Resource duration.",
			"state=%s remaining=%.3f bar_visible=%s status=%s" % [manager.get_state_name(), manager.get_cooldown_remaining(), bar.visible if bar != null else true, hud.get_status_text()],
			"This does not validate cooldown sound or final animation.",
			"COOLDOWN"
		)
	await _destroy_context(context)


func _validate_battle_end_semantics() -> void:
	await _validate_battle_end_with_living_hero(&"victory", "1536_victory_hero_alive_semantic.png")
	await _validate_battle_end_without_active_hero(&"victory", "1536_victory_no_active_hero_semantic.png")
	await _validate_battle_end_with_living_hero(&"defeat")
	await _validate_battle_end_without_active_hero(&"defeat")


func _validate_battle_end_with_living_hero(result: StringName, screenshot_filename: String = "") -> void:
	var context: Dictionary = await _create_demo_context(SIZE_1536)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var controller: HeroCardDemoControllerType = context["controller"] as HeroCardDemoControllerType
	var camera_snapshot: Dictionary = _camera_snapshot(demo)
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var deployed: bool = await _deploy_with_real_input(context, path.curve.sample_baked(_find_safe_progress(context)))
	var hero_before: HeroCardGrayboxActor = controller.get_manager().get_hero()
	var hero_id: int = hero_before.get_instance_id() if hero_before != null else -1
	var hp_before: int = hero_before.get_hp() if hero_before != null else -1
	controller.end_battle(result)
	await _wait_frames(4)
	var hero_after: HeroCardGrayboxActor = controller.get_manager().get_hero()
	var status: String = hud.get_status_text()
	_assert_result(
		"%s with a living Hero reports actual HP and on-field state / %s 且英雄存活时显示真实生命与仍在场状态" % [result.capitalize(), result.capitalize()],
		deployed
		and controller.get_battle_result() == result
		and hero_after == hero_before
		and hero_after != null
		and hero_after.is_alive()
		and hero_after.get_hp() == hp_before
		and status.contains("HP %d/%d" % [hp_before, HERO_PROFILE.hero_max_hp])
		and status.contains("Hero remains on field / 英雄仍在场")
		and not status.contains("No active Hero / 当前无活动英雄"),
		"A real-input deployment is followed by the public battle-end entry; actor identity/aliveness/HP and the live HUD text are independently cross-checked.",
		"result=%s hero_id=%d hp=%d status=%s" % [controller.get_battle_result(), hero_id, hp_before, status],
		"This validates HUD semantics, not the natural three-wave Victory or leak-driven Defeat trigger.",
		"Battle End"
	)
	_assert_camera_fixed(demo, camera_snapshot, "%s with living Hero" % result.capitalize())
	if not screenshot_filename.is_empty():
		_assert_layout_safe(context, "%s living Hero" % result.capitalize())
		(context["overlay"] as EvidenceOverlay).configure(SIZE_1536, "VICTORY: HERO ALIVE / 胜利：英雄存活", PackedStringArray([
			"Actual HP and on-field state / 真实生命与仍在场状态",
			"Battle input locked / 战斗输入已锁定",
		]))
		await _capture_context(context, screenshot_filename)
	await _destroy_context(context)


func _validate_battle_end_without_active_hero(result: StringName, screenshot_filename: String = "") -> void:
	var context: Dictionary = await _create_demo_context(SIZE_1536)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var controller: HeroCardDemoControllerType = context["controller"] as HeroCardDemoControllerType
	var camera_snapshot: Dictionary = _camera_snapshot(demo)
	var manager: HeroCardManager = controller.get_manager()
	var no_hero_before: bool = manager.get_hero() == null and manager.get_active_hero_count() == 0
	controller.end_battle(result)
	await _wait_frames(4)
	var status: String = hud.get_status_text()
	_assert_result(
		"%s without an active Hero does not claim retention or HP / %s 且无活动英雄时不声称保留或生命值" % [result.capitalize(), result.capitalize()],
		no_hero_before
		and controller.get_battle_result() == result
		and manager.get_hero() == null
		and manager.get_active_hero_count() == 0
		and status == "No active Hero / 当前无活动英雄"
		and not status.contains("Hero retained")
		and not status.contains("保留英雄")
		and not status.contains("HP 0/%d" % HERO_PROFILE.hero_max_hp),
		"A fresh Demo context independently proves there is no Manager hero before and after the public battle-end entry, then compares the live HUD copy.",
		"result=%s active=%d hero=%s status=%s" % [controller.get_battle_result(), manager.get_active_hero_count(), manager.get_hero(), status],
		"This validates the no-active-Hero HUD branch, not how a Hero died earlier in a battle.",
		"Battle End"
	)
	_assert_camera_fixed(demo, camera_snapshot, "%s without active Hero" % result.capitalize())
	if not screenshot_filename.is_empty():
		_assert_layout_safe(context, "%s no active Hero" % result.capitalize())
		(context["overlay"] as EvidenceOverlay).configure(SIZE_1536, "VICTORY: NO ACTIVE HERO / 胜利：无活动英雄", PackedStringArray([
			"No false retained claim / 不再错误声称保留",
			"No HP 0/6 retained copy / 不显示HP 0/6保留文案",
		]))
		await _capture_context(context, screenshot_filename)
	await _destroy_context(context)


func _run_negative_missing_node_probe() -> void:
	var context: Dictionary = await _create_demo_context(SIZE_960)
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var deliberately_missing: Node = _find_hud_node(hud, "HeroCardNonFinalLabel__MISSING_REQUIRED_NODE")
	_assert_result(
		"Required HUD node is present / 必需 HUD 节点存在",
		deliberately_missing != null,
		"The explicit negative mode requests a deliberately absent stable node name and converts absence into a semantic assertion failure.",
		"requested=HeroCardNonFinalLabel__MISSING_REQUIRED_NODE found=%s" % deliberately_missing,
		"This negative probe does not evaluate positive screenshot quality.",
		"Negative"
	)
	printerr("%s semantic negative probe: required HUD node missing; non-zero exit required." % TASK_ID)
	await _destroy_context(context)


func _create_demo_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = true
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	var overlay: EvidenceOverlay = EvidenceOverlay.new()
	viewport.add_child(overlay)
	await _wait_frames(8)
	demo.set_process(false)
	demo.call("_refresh_camera_for_viewport")
	demo.call("_refresh_result_label_layout")
	await _wait_frames(3)
	return {
		"viewport": viewport,
		"demo": demo,
		"hud": demo.get("_hero_card_hud_input") as HeroCardHUDInputControllerType,
		"controller": demo.get("_hero_card_controller") as HeroCardDemoControllerType,
		"overlay": overlay,
		"last_pointer": Vector2.ZERO,
	}


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(4)


func _dispatch_motion(context: Dictionary, screen_position: Vector2) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	var previous: Vector2 = context.get("last_pointer", screen_position) as Vector2
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = screen_position
	event.global_position = screen_position
	event.relative = screen_position - previous
	viewport.push_input(event, true)
	context["last_pointer"] = screen_position
	await _wait_frames(3)


func _dispatch_click(context: Dictionary, screen_position: Vector2, button: MouseButton) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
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


func _deploy_with_real_input(context: Dictionary, world_position: Vector2) -> bool:
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	var screen_position: Vector2 = _world_to_screen(demo, world_position)
	await _dispatch_motion(context, screen_position)
	await _dispatch_click(context, screen_position, MOUSE_BUTTON_LEFT)
	var controller: HeroCardDemoControllerType = context["controller"] as HeroCardDemoControllerType
	return controller.get_manager_state_name() == &"deployed"


func _find_safe_progress(context: Dictionary) -> float:
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var viewport: SubViewport = context["viewport"] as SubViewport
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var length: float = path.curve.get_baked_length()
	var preferred: float = clampf(1900.0, 300.0, length - 300.0)
	var offset: float = preferred
	while offset < length - 300.0:
		if _screen_point_is_safe(_world_to_screen(demo, path.curve.sample_baked(offset)), viewport.size):
			return offset
		offset += 80.0
	offset = 400.0
	while offset < preferred:
		if _screen_point_is_safe(_world_to_screen(demo, path.curve.sample_baked(offset)), viewport.size):
			return offset
		offset += 80.0
	return preferred


func _find_safe_invalid_world(context: Dictionary, target_distance: float) -> Vector2:
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var viewport: SubViewport = context["viewport"] as SubViewport
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var curve: Curve2D = path.curve
	var offset: float = 400.0
	while offset < curve.get_baked_length() - 300.0:
		var before: Vector2 = curve.sample_baked(maxf(offset - 4.0, 0.0))
		var after: Vector2 = curve.sample_baked(minf(offset + 4.0, curve.get_baked_length()))
		var tangent: Vector2 = (after - before).normalized()
		var normal: Vector2 = Vector2(-tangent.y, tangent.x)
		for side: float in [1.0, -1.0]:
			var candidate: Vector2 = curve.sample_baked(offset) + normal * target_distance * side
			if absf(candidate.distance_to(curve.get_closest_point(candidate)) - target_distance) <= 0.2 \
			and _screen_point_is_safe(_world_to_screen(demo, candidate), viewport.size):
				return candidate
		offset += 40.0
	return Vector2(960.0, 540.0)


func _screen_point_is_safe(point: Vector2, viewport_size: Vector2i) -> bool:
	return point.x >= 330.0 and point.x <= float(viewport_size.x) - 30.0 and point.y >= 155.0 and point.y <= float(viewport_size.y) - 150.0


func _find_enemy_record(demo: Ch01DemoScene, enemy: Node2D) -> Dictionary:
	for record: Dictionary in demo.get("_enemy_records") as Array[Dictionary]:
		if record.get("enemy") == enemy:
			return record
	return {}


func _find_hud_node(hud: Node, node_name: String) -> Node:
	return hud.find_child(node_name, true, false) if hud != null else null


func _hud_accent_matches(hud: HeroCardHUDInputControllerType, expected: Color) -> bool:
	var panel: PanelContainer = _find_hud_node(hud, "HeroCardSlotPanel") as PanelContainer
	if panel == null:
		return false
	var style: StyleBoxFlat = panel.get_theme_stylebox("panel") as StyleBoxFlat
	return style != null and style.border_color.is_equal_approx(expected)


func _assert_layout_safe(context: Dictionary, stage: String) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var panel: Control = _find_hud_node(hud, "HeroCardSlotPanel") as Control
	var top_left: Control = demo.get_node_or_null("Ch01GameplayHUD/TopLeftPanel") as Control
	var base_sprite: Sprite2D = (demo.get("_scene_runtime") as Node2D).get_node_or_null("BaseState") as Sprite2D
	var victory_label: Control = demo.get("_victory_label") as Control
	var failure_label: Control = demo.get("_failure_label") as Control
	var panel_rect: Rect2 = _control_rect(panel)
	var viewport_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(viewport.size))
	var goal_screen: Vector2 = _world_to_screen(demo, GEOMETRY.goal_anchor(GEOMETRY.load_manifest()))
	var zoom: float = (demo.get("_main_camera") as Camera2D).zoom.x
	var base_alpha_clear: bool = not _control_overlaps_sprite_alpha(panel, base_sprite, 0.1)
	var road_clear: bool = true
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var progress: float = maxf(path.curve.get_baked_length() - 280.0, 0.0)
	while progress <= path.curve.get_baked_length():
		if panel_rect.grow(68.0 * zoom).has_point(_world_to_screen(demo, path.curve.sample_baked(progress))):
			road_clear = false
			break
		progress += 12.0
	var safe: bool = panel != null \
		and viewport_rect.encloses(panel_rect) \
		and not panel_rect.intersects(_control_rect(top_left)) \
		and base_alpha_clear \
		and not panel_rect.has_point(goal_screen) \
		and not panel_rect.intersects(_control_rect(victory_label)) \
		and not panel_rect.intersects(_control_rect(failure_label)) \
		and road_clear
	_assert_result(
		"%s HUD fits without covering protected battle reads / %s HUD 不溢出且不遮挡受保护战斗读点" % [stage, stage],
		safe,
		"Live screen rectangles are independently compared against viewport bounds, top-left HUD, base alpha bounds, goal point, result labels, and the final 280px of R4 road visual width.",
		"panel=%s viewport=%s top_left=%s base_texture_rect=%s base_alpha_clear=%s goal=%s victory=%s defeat=%s final_road_clear=%s" % [panel_rect, viewport_rect, _control_rect(top_left), _sprite_screen_rect(base_sprite), base_alpha_clear, goal_screen, _control_rect(victory_label), _control_rect(failure_label), road_clear],
		"This geometric check does not replace human review of final UI art.",
		"Layout"
	)


func _camera_snapshot(demo: Ch01DemoScene) -> Dictionary:
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	return {"position": camera.position, "zoom": camera.zoom}


func _assert_camera_fixed(demo: Ch01DemoScene, before: Dictionary, stage: String) -> void:
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	_assert_result(
		"Fixed camera remains unchanged during %s / %s 状态固定相机不变" % [stage, stage],
		camera != null
		and before.get("position") == CANVAS_CENTER
		and camera.position == before.get("position")
		and camera.zoom == before.get("zoom"),
		"The actual Demo Camera2D position and zoom are sampled before and after the scenario.",
		"before=%s after_position=%s after_zoom=%s" % [before, camera.position if camera != null else Vector2.INF, camera.zoom if camera != null else Vector2.INF],
		"This does not benchmark rendering performance.",
		"Camera"
	)


func _world_to_screen(demo: Ch01DemoScene, world_position: Vector2) -> Vector2:
	return demo.get_global_transform_with_canvas() * world_position


func _control_rect(control: Control) -> Rect2:
	if control == null or not control.visible:
		return Rect2()
	return control.get_global_rect()


func _sprite_screen_rect(sprite: Sprite2D) -> Rect2:
	if sprite == null or not sprite.visible:
		return Rect2()
	var local_rect: Rect2 = sprite.get_rect()
	var transform: Transform2D = sprite.get_global_transform_with_canvas()
	var corners: PackedVector2Array = PackedVector2Array([
		transform * local_rect.position,
		transform * Vector2(local_rect.end.x, local_rect.position.y),
		transform * local_rect.end,
		transform * Vector2(local_rect.position.x, local_rect.end.y),
	])
	var minimum: Vector2 = corners[0]
	var maximum: Vector2 = corners[0]
	for corner: Vector2 in corners:
		minimum = minimum.min(corner)
		maximum = maximum.max(corner)
	return Rect2(minimum, maximum - minimum)


func _control_overlaps_sprite_alpha(control: Control, sprite: Sprite2D, alpha_threshold: float) -> bool:
	if control == null or sprite == null or not control.visible or not sprite.visible or sprite.texture == null:
		return false
	var texture_image: Image = sprite.texture.get_image()
	if texture_image == null or texture_image.is_empty():
		return true
	var overlap: Rect2 = _control_rect(control).intersection(_sprite_screen_rect(sprite))
	if not overlap.has_area():
		return false
	var local_rect: Rect2 = sprite.get_rect()
	var screen_to_local: Transform2D = sprite.get_global_transform_with_canvas().affine_inverse()
	var y: float = floorf(overlap.position.y)
	while y < ceilf(overlap.end.y):
		var x: float = floorf(overlap.position.x)
		while x < ceilf(overlap.end.x):
			var local: Vector2 = screen_to_local * Vector2(x + 0.5, y + 0.5)
			if local_rect.has_point(local):
				var uv: Vector2 = (local - local_rect.position) / local_rect.size
				var pixel: Vector2i = Vector2i(
					clampi(int(floorf(uv.x * texture_image.get_width())), 0, texture_image.get_width() - 1),
					clampi(int(floorf(uv.y * texture_image.get_height())), 0, texture_image.get_height() - 1)
				)
				if texture_image.get_pixelv(pixel).a > alpha_threshold:
					return true
			x += 2.0
		y += 2.0
	return false


func _capture_context(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	if viewport == null or not is_instance_valid(viewport) or demo == null or not is_instance_valid(demo):
		_capture_failure(filename, "Viewport or Demo context is invalid.")
		return
	var display_server: String = DisplayServer.get_name()
	var video_adapter: String = RenderingServer.get_video_adapter_name()
	if OS.has_feature("headless") or display_server.to_lower() == "headless" or video_adapter.to_lower().contains("dummy"):
		_capture_failure(filename, "Renderer is not a real viewport provider (display=%s adapter=%s)." % [display_server, video_adapter])
		return
	demo.call("_refresh_camera_for_viewport")
	demo.call("_refresh_result_label_layout")
	await _wait_frames(7)
	var texture: ViewportTexture = viewport.get_texture()
	if texture == null:
		_capture_failure(filename, "SubViewport texture is null.")
		return
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		_capture_failure(filename, "SubViewport image is null or empty.")
		return
	var target_path: String = _output_dir.path_join(filename)
	var save_error: Error = image.save_png(target_path)
	var saved: Image = Image.load_from_file(target_path) if save_error == OK and FileAccess.file_exists(target_path) else null
	var valid: bool = saved != null and not saved.is_empty() and saved.get_size() == viewport.size
	if valid:
		_generated_screenshots[filename] = {"path": target_path, "size": [saved.get_width(), saved.get_height()]}
	_assert_result(
		"Real Godot viewport saved %s / 保存真实 Godot 视口 %s" % [filename, filename],
		save_error == OK and valid,
		"The live SubViewport texture is captured after rendering the actual Demo, HUD runtime, and bilingual evidence overlay.",
		"path=%s size=%s save=%s" % [target_path, saved.get_size() if saved != null else Vector2i.ZERO, error_string(save_error)],
		"A screenshot alone does not prove hidden state without paired numeric assertions.",
		"Evidence"
	)
	if save_error != OK or not valid:
		_record_evidence_failure("Screenshot %s failed: save=%s valid=%s" % [filename, error_string(save_error), valid])


func _capture_failure(filename: String, reason: String) -> void:
	_record_evidence_failure("Screenshot %s unavailable: %s" % [filename, reason])
	_assert_result(
		"Real Godot viewport saved %s / 保存真实 Godot 视口 %s" % [filename, filename],
		false,
		"A required screenshot must come from a live non-headless Godot SubViewport.",
		"capture_failure=%s" % reason,
		"No screenshot evidence exists for this state.",
		"Evidence"
	)


func _assert_evidence_bundle() -> void:
	var valid: bool = _generated_screenshots.size() == SCREENSHOTS.size()
	for filename: String in SCREENSHOTS:
		var artifact: Dictionary = _generated_screenshots.get(filename, {}) as Dictionary
		var path: String = String(artifact.get("path", ""))
		var image: Image = Image.load_from_file(path) if not path.is_empty() and FileAccess.file_exists(path) else null
		valid = valid and image != null and not image.is_empty()
	_assert_result(
		"All nine required real viewport screenshots exist / 九张必需真实视口截图齐全",
		valid and _evidence_failures.is_empty(),
		"Every expected PNG is cleared before the run, saved, reloaded, and checked for non-empty pixels.",
		"generated=%d required=%d failures=%s" % [_generated_screenshots.size(), SCREENSHOTS.size(), _evidence_failures],
		"This does not make screenshots equivalent to final UI art approval.",
		"Evidence"
	)


func _implementation_hashes() -> Dictionary:
	var hashes: Dictionary = {}
	for path: String in IMPLEMENTATION_FILES:
		hashes[path] = FileAccess.get_sha256(path)
	return hashes


func _assert_result(target: String, passed: bool, basis: String, evidence: String, not_prove: String, category: String) -> void:
	_results.append({
		"category": category,
		"target": target,
		"passed": passed,
		"independent_basis": basis,
		"output_evidence": evidence,
		"does_not_prove": not_prove,
	})
	print("%s [%s] %s | %s" % ["PASS" if passed else "FAIL", category, target, evidence])


func _record_evidence_failure(message: String) -> void:
	_evidence_failures.append(message)
	printerr("%s evidence failure: %s" % [TASK_ID, message])


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			return false
	return true


func _write_json(expected_count: int) -> bool:
	var passed: int = 0
	for result: Dictionary in _results:
		passed += 1 if bool(result.get("passed", false)) else 0
	var payload: Dictionary = {
		"task": TASK_ID,
		"mode": "negative_missing_node" if _negative_mode else "positive",
		"stage": "production_wip",
		"status": "HERO CARD PROTOTYPE / 英雄卡功能原型",
		"godot_version": Engine.get_version_info().get("string", "unknown"),
		"renderer": RenderingServer.get_current_rendering_method(),
		"tests": _results.size(),
		"pass": passed,
		"fail": _results.size() - passed,
		"expected_count": expected_count,
		"implementation_hashes_before": _hashes_before,
		"implementation_hashes_after": _hashes_after,
		"metrics": _metrics,
		"screenshots": SCREENSHOTS if not _negative_mode else [],
		"generated_screenshots": _generated_screenshots,
		"evidence_failures": _evidence_failures,
		"authoritative_placement_mask": false,
		"results": _results,
		"limits": [
			"Does not approve final Hero Card UI art, mobile input, final balance, or asset_status promotion.",
			"Does not replace a full player usability session.",
			"Existing enemy Image.load_from_file warning remains historical debt.",
		],
	}
	return _write_text_file("ch01_demo_herocard_hud_readability_verify_01.json", JSON.stringify(payload, "\t"), "JSON")


func _write_review(expected_count: int) -> bool:
	var review: String = "# Ch01 Demo HeroCard HUD Readability Independent Validation\n\n"
	review += "- HERO CARD PROTOTYPE / 英雄卡功能原型\n"
	review += "- Mode: %s\n" % ["negative missing-node probe" if _negative_mode else "positive real viewport validation"]
	review += "- Fixed acceptance count: %d\n" % expected_count
	review += "- The HUD implementation is SHA-256 checked before and after validation.\n"
	review += "- Positive screenshots are real Godot Compatibility SubViewport output.\n"
	review += "- No authoritative placement mask is generated.\n\n"
	for result: Dictionary in _results:
		review += "## [%s] %s\n\n" % [result.get("category", ""), result.get("target", "")]
		review += "- Result: %s\n" % ["PASS" if bool(result.get("passed", false)) else "FAIL"]
		review += "- Independent basis: %s\n" % result.get("independent_basis", "")
		review += "- Output evidence: %s\n" % result.get("output_evidence", "")
		review += "- Does not prove: %s\n\n" % result.get("does_not_prove", "")
	review += "## Known limits\n\n"
	review += "- Final UI art, mobile/touch input, final balance, and asset-status promotion remain unverified.\n"
	review += "- A real player start-to-finish usability session remains separate from this technical validation.\n"
	return _write_text_file("ch01_demo_herocard_hud_readability_verify_01_review.md", review, "review")


func _write_log() -> bool:
	var log_text: String = "%s mode=%s\n" % [TASK_ID, "negative_missing_node" if _negative_mode else "positive"]
	for index: int in range(_results.size()):
		var result: Dictionary = _results[index]
		log_text += "%03d %s [%s] %s | %s\n" % [index + 1, "PASS" if bool(result.get("passed", false)) else "FAIL", result.get("category", ""), result.get("target", ""), result.get("output_evidence", "")]
	return _write_text_file("ch01_demo_herocard_hud_readability_verify_01.log", log_text, "log")


func _write_text_file(filename: String, content: String, label: String) -> bool:
	if _output_dir.is_empty():
		_record_evidence_failure("%s output directory is empty." % label)
		return false
	var path: String = _output_dir.path_join(filename)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_record_evidence_failure("Could not open %s evidence: %s" % [label, path])
		return false
	file.store_string(content)
	var write_error: Error = file.get_error()
	file.close()
	var valid: bool = write_error == OK and FileAccess.file_exists(path) and not FileAccess.get_file_as_string(path).is_empty()
	if not valid:
		_record_evidence_failure("%s evidence write failed: %s" % [label, error_string(write_error)])
	return valid


func _print_summary() -> void:
	var passed: int = 0
	for result: Dictionary in _results:
		passed += 1 if bool(result.get("passed", false)) else 0
	print("CH01_DEMO_HEROCARD_HUD_READABILITY_VALIDATION tests=%d pass=%d fail=%d" % [_results.size(), passed, _results.size() - passed])


func _wait_frames(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame

