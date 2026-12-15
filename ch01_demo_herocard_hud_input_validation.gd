extends Node

const TASK_ID: String = "CH01-DEMO-HEROCARD-HUD-INPUT-VERIFY-01"
const OUTPUT_ARG_PREFIX: String = "--ch01-demo-herocard-hud-input-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const HeroCardDemoControllerType = preload("res://hero_card_demo_controller.gd")
const HeroCardHUDInputControllerType = preload("res://hero_card_hud_input_controller.gd")
const GEOMETRY: GDScript = preload("res://ch01_r4_path_geometry.gd")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const TOWER_PROFILE: NeutralBasicTowerProfile = preload("res://neutral_basic_tower_profile.tres")
const TOWER_PLACEMENT_PROFILE: TowerPlacementProfile = preload("res://neutral_basic_tower_placement_profile.tres")

const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const CANVAS_CENTER: Vector2 = Vector2(960.0, 540.0)
const ROAD_HALF_WIDTH: float = 52.0
const EPSILON: float = 0.08
const EXPECTED_SUCCESS_TEST_COUNT: int = 37
const IMPLEMENTATION_HASHES: Dictionary = {
	"res://ch01_demo_scene.gd": "eab90dddabec52048dd9640e6f570a2d6111c5321d8bb18d094edf3bba98ba81",
	"res://ch01_demo_scene.tscn": "916dbd91fbead31cdcc9c70b2d96e59ecf40d196e586014baeeb27002c7afe81",
	"res://hero_card_hud_input_controller.gd": "ced33ae662023a100736ca3a5cafe050afedd3ccebd2807b394d912b54c4c2b5",
}

const SCREENSHOTS: PackedStringArray = [
	"ch01_demo_herocard_hud_input_verify_01_1536x864.png",
	"ch01_demo_herocard_hud_input_verify_01_960_legal_preview.png",
	"ch01_demo_herocard_hud_input_verify_01_960_invalid_preview.png",
	"ch01_demo_herocard_hud_input_verify_01_960_invalid_cancelled.png",
	"ch01_demo_herocard_hud_input_verify_01_960_deployed.png",
	"ch01_demo_herocard_hud_input_verify_01_960_cooldown.png",
	"ch01_demo_herocard_hud_input_verify_01_960_cooldown_ready.png",
	"ch01_demo_herocard_hud_input_verify_01_960_victory.png",
	"ch01_demo_herocard_hud_input_verify_01_960_defeat.png",
	"ch01_demo_herocard_hud_input_verify_01_960_mode_exclusion.png",
]

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _events: Array[Dictionary] = []
var _metrics: Dictionary = {}
var _hashes_before: Dictionary = {}
var _hashes_after: Dictionary = {}
var _generated_screenshots: Dictionary = {}
var _evidence_failures: PackedStringArray = []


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
		var width: float = 426.0 if compact else 560.0
		_label.add_theme_font_size_override("font_size", 12 if compact else 16)
		_panel.position = Vector2(float(viewport_size.x) - width - 12.0, 12.0)
		_panel.custom_minimum_size = Vector2(width, 88.0 if compact else 104.0)
		_label.text = "NON-FINAL GRAYBOX / 非正式灰盒\n%s\n%s" % [title, "\n".join(details)]


class WorldEvidenceOverlay:
	extends Node2D

	var requested: Vector2 = Vector2.INF
	var anchor: Vector2 = Vector2.INF
	var requested_color: Color = Color(1.0, 0.25, 0.22, 0.95)
	var label: String = ""

	func configure(requested_world: Vector2, anchor_world: Vector2, allowed: bool, text_value: String) -> void:
		requested = requested_world
		anchor = anchor_world
		requested_color = Color(0.2, 1.0, 0.42, 0.95) if allowed else Color(1.0, 0.25, 0.22, 0.95)
		label = text_value
		queue_redraw()

	func clear() -> void:
		requested = Vector2.INF
		anchor = Vector2.INF
		label = ""
		queue_redraw()

	func _draw() -> void:
		if requested == Vector2.INF:
			return
		draw_circle(requested, 12.0, Color(requested_color.r, requested_color.g, requested_color.b, 0.22), true)
		draw_circle(requested, 12.0, requested_color, false, 3.0, true)
		if anchor != Vector2.INF:
			draw_circle(anchor, 6.0, Color.WHITE, true)
			draw_line(requested, anchor, requested_color, 3.0, true)


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_hashes_before = _implementation_hashes()
	var output_ready: bool = _configure_output()
	var evidence_output_ready: bool = _prepare_evidence_output() if output_ready else false
	_validate_start_gate()
	if evidence_output_ready and _hashes_match_expected(_hashes_before):
		await _validate_1536_real_input_deploy()
		await _validate_960_preview_cancel_and_deploy()
		await _validate_mode_exclusion()
		await _validate_hp_cooldown_and_redeploy()
		await _validate_victory_full_loop()
		await _validate_defeat_via_base_hp()
	_hashes_after = _implementation_hashes()
	_assert_result(
		"Tested implementation hashes remain unchanged / 被测实现哈希保持不变",
		_hashes_before == _hashes_after and _hashes_match_expected(_hashes_after),
		"Independent SHA-256 values are captured before and after all input, battle, and capture scenarios.",
		"before=%s after=%s" % [_hashes_before, _hashes_after],
		"This does not prove files outside the locked implementation set are unchanged.",
		"Gate"
	)
	_assert_evidence_bundle()
	_assert_result(
		"Fixed acceptance count prevents partial validation pass / 固定验收计数防止部分验证误通过",
		_results.size() + 1 == EXPECTED_SUCCESS_TEST_COUNT,
		"The expected success count is a fixed task contract, independent of scenario branching.",
		"actual_before_count_gate=%d expected_final=%d" % [_results.size(), EXPECTED_SUCCESS_TEST_COUNT],
		"A fixed count does not establish semantic correctness without the individual independent assertions.",
		"Gate"
	)
	var reports_written: bool = _write_json() and _write_review()
	_print_summary()
	var passed: bool = evidence_output_ready \
		and reports_written \
		and _results.size() == EXPECTED_SUCCESS_TEST_COUNT \
		and _evidence_failures.is_empty() \
		and _all_passed()
	if not passed:
		printerr("%s FAIL-CLOSED: output_ready=%s reports_written=%s tests=%d/%d evidence_failures=%s" % [TASK_ID, evidence_output_ready, reports_written, _results.size(), EXPECTED_SUCCESS_TEST_COUNT, _evidence_failures])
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
		push_error("Could not create validation output directory: %s (%s)" % [_output_dir, error_string(create_error)])
		return false
	return true


func _prepare_evidence_output() -> bool:
	_generated_screenshots.clear()
	_evidence_failures.clear()
	var required_files: PackedStringArray = SCREENSHOTS.duplicate()
	required_files.append("ch01_demo_herocard_hud_input_verify_01.json")
	required_files.append("ch01_demo_herocard_hud_input_verify_01_review.md")
	for filename: String in required_files:
		var path: String = _output_dir.path_join(filename)
		if FileAccess.file_exists(path):
			var remove_error: Error = DirAccess.remove_absolute(path)
			if remove_error != OK:
				_record_evidence_failure("Could not clear prior evidence %s: %s" % [filename, error_string(remove_error)])
	if not _evidence_failures.is_empty():
		printerr("%s cannot prepare a fresh evidence run: %s" % [TASK_ID, _evidence_failures])
	return _evidence_failures.is_empty()


func _validate_start_gate() -> void:
	_assert_result(
		"Locked implementation hashes match the dispatch / 被测实现哈希匹配派单",
		_hashes_match_expected(_hashes_before),
		"Expected SHA-256 values are task inputs, independent from runtime state.",
		"actual=%s" % _hashes_before,
		"Hash agreement does not validate behavior.",
		"Gate"
	)
	_assert_result(
		"Hero Card runtime remains separate from TowerPlacementValidator / 英雄卡不依赖塔放置验证器",
		not FileAccess.get_file_as_string("res://hero_card_demo_controller.gd").contains("TowerPlacementValidator")
		and not FileAccess.get_file_as_string("res://hero_card_hud_input_controller.gd").contains("TowerPlacementValidator"),
		"The two active Hero Card bridge/HUD scripts are scanned independently for the tower validator symbol.",
		"controller_and_hud_have_no_TowerPlacementValidator=true",
		"Static absence does not by itself prove every runtime dependency path.",
		"Gate"
	)


func _validate_1536_real_input_deploy() -> void:
	var context: Dictionary = await _create_demo_context(SIZE_1536)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var controller: HeroCardDemoControllerType = context["controller"] as HeroCardDemoControllerType
	var manager: HeroCardManager = controller.get_manager()
	var camera_before: Vector2 = (demo.get("_main_camera") as Camera2D).position
	var initial_energy: int = int(demo.get("_energy"))
	var button: Button = hud.get_card_button()
	await _dispatch_click(context, button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "card_slot_ready_1536", false)
	_assert_result(
		"Real card-slot click enters DEPLOYING / 真实卡槽点击进入部署选择",
		manager.get_state_name() == &"deploying" and manager.get_active_hero_count() == 0 and button.disabled,
		"A press/release MouseButton pair is pushed through the real SubViewport at the actual Button center; Manager state and scene hero count are then read separately.",
		"state=%s hero_count=%d button_disabled=%s" % [manager.get_state_name(), manager.get_active_hero_count(), button.disabled],
		"This does not validate touch or keyboard navigation.",
		"Input"
	)
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var legal_progress: float = _find_safe_legal_progress(context)
	var requested: Vector2 = path.curve.sample_baked(legal_progress)
	var legal_screen: Vector2 = _world_to_screen(demo, requested)
	await _dispatch_motion(context, legal_screen, "legal_motion_1536")
	var result: HeroCardPlacementResult = hud.get_preview_result()
	var independent_anchor: Vector2 = path.curve.get_closest_point(requested)
	var preview: Node2D = demo.get_node_or_null("HeroCardPlacementPreview") as Node2D
	_assert_result(
		"MouseMotion produces green snapped R4 preview / 鼠标移动产生绿色 R4 吸附预览",
		result != null
		and result.allowed
		and result.anchor_world_position.distance_to(independent_anchor) <= EPSILON
		and preview != null
		and preview.visible
		and preview.global_position.distance_to(independent_anchor) <= EPSILON
		and _hud_accent_matches(hud, Color(0.25, 0.95, 0.42, 1.0)),
		"The expected anchor comes from the independent R4 Curve2D closest-point query; runtime result, preview node transform, and panel accent are cross-checked.",
		"requested=%s anchor=%s preview=%s distance=%.4f" % [requested, result.anchor_world_position if result != null else Vector2.INF, preview.global_position if preview != null else Vector2.INF, requested.distance_to(independent_anchor)],
		"This does not judge final HUD art quality.",
		"Preview"
	)
	var hero_count_before: int = manager.get_active_hero_count()
	await _dispatch_click(context, legal_screen, MOUSE_BUTTON_LEFT, "legal_world_click_1536", true)
	var hero: HeroCardGrayboxActor = manager.get_hero()
	_assert_result(
		"Real legal LMB deploys one zero-cost hero / 真实合法左键零费用部署一名英雄",
		manager.get_state_name() == &"deployed"
		and manager.get_active_hero_count() == hero_count_before + 1
		and hero != null
		and hero.global_position.distance_to(independent_anchor) <= EPSILON
		and int(demo.get("_energy")) == initial_energy
		and button.disabled,
		"Manager active count, real hero node position, Demo energy, and card disabled state are observed after viewport input.",
		"state=%s hero=%s energy=%d->%d button_disabled=%s" % [manager.get_state_name(), hero.global_position if hero != null else Vector2.INF, initial_energy, int(demo.get("_energy")), button.disabled],
		"This proves zero-cost P0 deployment, not final economy balance.",
		"Deploy"
	)
	var overlay: EvidenceOverlay = context["overlay"] as EvidenceOverlay
	overlay.configure(SIZE_1536, "REAL LMB DEPLOY / 真实左键部署", PackedStringArray([
		"InputEventMouseButton -> DEPLOYED / 输入事件→已部署",
		"Energy 100→100 / 能源不变  Camera fixed / 相机固定",
	]))
	(context["world_overlay"] as WorldEvidenceOverlay).configure(requested, independent_anchor, true, "legal")
	await _capture_context(context, "ch01_demo_herocard_hud_input_verify_01_1536x864.png")
	_assert_camera_fixed(demo, camera_before, "1536 deployment")
	_metrics["legal_progress_1536"] = legal_progress
	_metrics["legal_world_1536"] = _vector_json(requested)
	await _destroy_context(context)


func _validate_960_preview_cancel_and_deploy() -> void:
	var context: Dictionary = await _create_demo_context(SIZE_960)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var controller: HeroCardDemoControllerType = context["controller"] as HeroCardDemoControllerType
	var manager: HeroCardManager = controller.get_manager()
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var camera_before: Vector2 = (demo.get("_main_camera") as Camera2D).position
	var initial_energy: int = int(demo.get("_energy"))
	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "card_slot_ready_960", false)
	var legal_progress: float = _find_safe_legal_progress(context)
	var legal_world: Vector2 = path.curve.sample_baked(legal_progress)
	var legal_screen: Vector2 = _world_to_screen(demo, legal_world)
	await _dispatch_motion(context, legal_screen, "legal_motion_960")
	var legal_result: HeroCardPlacementResult = hud.get_preview_result()
	(context["world_overlay"] as WorldEvidenceOverlay).configure(legal_world, path.curve.get_closest_point(legal_world), true, "legal")
	(context["overlay"] as EvidenceOverlay).configure(SIZE_960, "LEGAL PREVIEW / 合法预览", PackedStringArray([
		"MouseMotion through viewport / 鼠标移动经视口分发",
		"Green snap to R4 path / 绿色吸附真实 R4 路径",
	]))
	await _capture_context(context, "ch01_demo_herocard_hud_input_verify_01_960_legal_preview.png")
	_assert_result(
		"960 legal preview remains visible and geometrically correct / 960 合法预览可见且几何正确",
		legal_result != null and legal_result.allowed and legal_result.anchor_world_position.distance_to(path.curve.get_closest_point(legal_world)) <= EPSILON and _hud_layout_is_safe(demo, hud),
		"Independent R4 curve geometry and actual Control/Sprite screen rectangles are compared with the live preview result.",
		"screen=%s world=%s layout_safe=%s" % [legal_screen, legal_world, _hud_layout_is_safe(demo, hud)],
		"This does not validate mobile touch ergonomics.",
		"Layout"
	)
	await _dispatch_click(context, Vector2(900.0, 500.0), MOUSE_BUTTON_RIGHT, "right_cancel_960", true)
	_assert_result(
		"Real RMB cancels pending deploy without hero or energy cost / 真实右键取消且无英雄与能源消耗",
		manager.get_state_name() == &"ready" and manager.get_active_hero_count() == 0 and int(demo.get("_energy")) == initial_energy,
		"A real right MouseButton event is dispatched while DEPLOYING; Manager state, hero count, and Demo energy are read afterward.",
		"state=%s hero_count=%d energy=%d" % [manager.get_state_name(), manager.get_active_hero_count(), int(demo.get("_energy"))],
		"This does not create a player-facing tutorial prompt.",
		"Cancel"
	)

	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "card_slot_for_invalid_960", false)
	var invalid_world: Vector2 = _find_safe_invalid_world(context, 53.0)
	var invalid_screen: Vector2 = _world_to_screen(demo, invalid_world)
	await _dispatch_motion(context, invalid_screen, "invalid_motion_960")
	var invalid_result: HeroCardPlacementResult = hud.get_preview_result()
	var independent_distance: float = invalid_world.distance_to(path.curve.get_closest_point(invalid_world))
	(context["world_overlay"] as WorldEvidenceOverlay).configure(invalid_world, path.curve.get_closest_point(invalid_world), false, "invalid")
	(context["overlay"] as EvidenceOverlay).configure(SIZE_960, "INVALID PREVIEW / 非法预览", PackedStringArray([
		"53px from centerline / 距中心线53px",
		"Red preview; LMB cancels / 红色预览；左键取消",
	]))
	await _capture_context(context, "ch01_demo_herocard_hud_input_verify_01_960_invalid_preview.png")
	_assert_result(
		"53px off the road core is red and rejected / 离道路核心 53px 显红并拒绝",
		invalid_result != null and not invalid_result.allowed and independent_distance > ROAD_HALF_WIDTH and _hud_accent_matches(hud, Color(1.0, 0.22, 0.18, 1.0)),
		"Independent Curve2D distance is compared with the locked 52px half-width; runtime result and live HUD border color are separate observations.",
		"distance=%.4f half_width=%.1f reason=%s" % [independent_distance, ROAD_HALF_WIDTH, invalid_result.reason if invalid_result != null else &"missing"],
		"This tests one clear outside point, not every pixel of the path boundary.",
		"Preview"
	)
	await _dispatch_click(context, invalid_screen, MOUSE_BUTTON_LEFT, "invalid_left_cancel_960", true)
	(context["world_overlay"] as WorldEvidenceOverlay).clear()
	(context["overlay"] as EvidenceOverlay).configure(SIZE_960, "INVALID CLICK CANCELLED / 非法点击已取消", PackedStringArray([
		"State READY, no hero / 状态可部署，无英雄",
		"Energy unchanged / 能源未变化",
	]))
	await _capture_context(context, "ch01_demo_herocard_hud_input_verify_01_960_invalid_cancelled.png")
	_assert_result(
		"Real invalid LMB cancels without deployment or resource change / 真实非法左键取消且不部署不扣资源",
		manager.get_state_name() == &"ready" and manager.get_active_hero_count() == 0 and int(demo.get("_energy")) == initial_energy and hud.get_preview_result() == null,
		"The invalid click travels through viewport input; Manager state, hero node count, energy, and preview clearing are cross-checked.",
		"state=%s hero_count=%d energy=%d preview=%s" % [manager.get_state_name(), manager.get_active_hero_count(), int(demo.get("_energy")), hud.get_preview_result()],
		"This does not judge whether cancellation feedback animation is final quality.",
		"Cancel"
	)

	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "card_slot_for_deploy_960", false)
	await _dispatch_motion(context, legal_screen, "legal_motion_redeploy_960")
	await _dispatch_click(context, legal_screen, MOUSE_BUTTON_LEFT, "legal_left_deploy_960", true)
	var deployed_hero: HeroCardGrayboxActor = manager.get_hero()
	var hero_id: int = deployed_hero.get_instance_id() if deployed_hero != null else -1
	await _dispatch_click(context, Vector2(900.0, 500.0), MOUSE_BUTTON_RIGHT, "right_click_after_deployed_960", true)
	(context["world_overlay"] as WorldEvidenceOverlay).configure(legal_world, legal_world, true, "deployed")
	(context["overlay"] as EvidenceOverlay).configure(SIZE_960, "DEPLOYED / 已部署", PackedStringArray([
		"Card disabled; no recall / 卡槽禁用；不可撤回",
		"RMB keeps same hero / 右键后仍为同一英雄",
	]))
	await _capture_context(context, "ch01_demo_herocard_hud_input_verify_01_960_deployed.png")
	_assert_result(
		"DEPLOYED locks redeploy and RMB cannot withdraw / 已部署后禁用重复部署且右键不能撤回",
		manager.get_state_name() == &"deployed"
		and manager.get_active_hero_count() == 1
		and manager.get_hero() != null
		and manager.get_hero().get_instance_id() == hero_id
		and not manager.can_withdraw_deployed_hero()
		and hud.get_card_button().disabled,
		"Real RMB input is sent after deployment; hero instance identity, Manager API, state, and button state are observed independently.",
		"hero_id=%d current_id=%d can_withdraw=%s button_disabled=%s" % [hero_id, manager.get_hero().get_instance_id() if manager.get_hero() != null else -1, manager.can_withdraw_deployed_hero(), hud.get_card_button().disabled],
		"This does not provide or approve any future recall mechanic.",
		"Deploy"
	)
	_assert_camera_fixed(demo, camera_before, "960 preview/cancel/deploy")
	_metrics["invalid_distance_px"] = independent_distance
	await _destroy_context(context)


func _validate_mode_exclusion() -> void:
	var context: Dictionary = await _create_demo_context(SIZE_960)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var controller: HeroCardDemoControllerType = context["controller"] as HeroCardDemoControllerType
	var build_button: Button = demo.get("_build_button") as Button
	await _dispatch_click(context, build_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "tower_mode_on", false)
	var tower_started: bool = bool(demo.call("_is_placement_preview_active")) and controller.get_manager_state_name() == &"ready"
	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "hero_click_closes_tower", false)
	var hero_closed_tower: bool = not bool(demo.call("_is_placement_preview_active")) and controller.get_manager_state_name() == &"deploying"
	await _dispatch_click(context, build_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "tower_click_cancels_hero", false)
	var tower_cancelled_hero: bool = bool(demo.call("_is_placement_preview_active")) and controller.get_manager_state_name() == &"ready"
	(context["overlay"] as EvidenceOverlay).configure(SIZE_960, "MODE EXCLUSION / 模式互斥", PackedStringArray([
		"Tower→Hero closes Tower / 塔→英雄关闭塔模式",
		"Hero→Tower cancels Hero / 英雄→塔取消英雄选择",
	]))
	await _capture_context(context, "ch01_demo_herocard_hud_input_verify_01_960_mode_exclusion.png")
	_assert_result(
		"Tower and Hero placement modes are mutually exclusive through real button input / 塔与英雄放置模式通过真实按钮输入互斥",
		tower_started and hero_closed_tower and tower_cancelled_hero,
		"Both actual Buttons receive viewport mouse press/release events; Demo tower placement state and Hero Manager state are sampled after each transition.",
		"tower_started=%s hero_closed_tower=%s tower_cancelled_hero=%s" % [tower_started, hero_closed_tower, tower_cancelled_hero],
		"This does not validate simultaneous multi-pointer input.",
		"Modes"
	)
	await _destroy_context(context)


func _validate_hp_cooldown_and_redeploy() -> void:
	var context: Dictionary = await _create_demo_context(SIZE_960)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var controller: HeroCardDemoControllerType = context["controller"] as HeroCardDemoControllerType
	var manager: HeroCardManager = controller.get_manager()
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var legal_world: Vector2 = path.curve.sample_baked(_find_safe_legal_progress(context))
	await _deploy_with_real_input(context, legal_world, "cooldown_initial_deploy")
	var hero: HeroCardGrayboxActor = manager.get_hero()
	if hero != null:
		hero.take_damage(1)
	await _wait_frames(2)
	_assert_result(
		"HUD HP follows the real hero HP / HUD 生命值与真实英雄一致",
		hero != null and hero.get_hp() == 5 and controller.get_hero_hp() == 5 and hud.get_status_text().contains("HP 5/6"),
		"Real actor HP, controller read model, and visible HUD text are three separate observations after actual damage.",
		"actor_hp=%d controller_hp=%d hud=%s" % [hero.get_hp() if hero != null else -1, controller.get_hero_hp(), hud.get_status_text()],
		"This does not approve final HP bar art.",
		"HP"
	)
	if hero != null:
		hero.take_damage(99)
	await _wait_frames(3)
	# The Manager cooldown is deterministic; the existing visual death/fade uses real time.
	# Wait only for that visual to clear so the evidence image cannot imply a live hero.
	await get_tree().create_timer(1.2).timeout
	(context["overlay"] as EvidenceOverlay).configure(SIZE_960, "COOLDOWN 10s / 冷却10秒", PackedStringArray([
		"Real lethal damage / 真实致死伤害",
		"No deploy during CD / 冷却期间不可部署",
	]))
	await _capture_context(context, "ch01_demo_herocard_hud_input_verify_01_960_cooldown.png")
	_assert_result(
		"Real hero death enters Resource-defined 10 second cooldown / 真实英雄死亡进入资源定义的10秒冷却",
		manager.get_state_name() == &"cooldown"
		and manager.get_hero() == null
		and absf(manager.get_cooldown_remaining() - HERO_PROFILE.get_effective_redeploy_cooldown_seconds()) <= EPSILON
		and hud.get_card_button().disabled
		and hud.get_status_text().contains("HP 0/6"),
		"Manager state/remaining time, hero scene absence, and live HUD state are cross-checked after actor damage.",
		"state=%s remaining=%.3f hero=%s hud=%s" % [manager.get_state_name(), manager.get_cooldown_remaining(), manager.get_hero(), hud.get_status_text()],
		"This validates the temporary P0 value, not final cooldown balance.",
		"Cooldown"
	)
	controller.tick(9.99)
	await _wait_frames(2)
	var state_999: StringName = manager.get_state_name()
	var remaining_999: float = manager.get_cooldown_remaining()
	controller.tick(0.01)
	await _wait_frames(2)
	(context["overlay"] as EvidenceOverlay).configure(SIZE_960, "COOLDOWN COMPLETE / 冷却结束", PackedStringArray([
		"9.99s COOLDOWN / 9.99秒仍冷却",
		"10.00s READY / 10.00秒恢复可部署",
	]))
	await _capture_context(context, "ch01_demo_herocard_hud_input_verify_01_960_cooldown_ready.png")
	_assert_result(
		"9.99s remains COOLDOWN and 10.00s returns READY / 9.99秒仍冷却且10秒恢复可部署",
		state_999 == &"cooldown"
		and remaining_999 > 0.0
		and manager.get_state_name() == &"ready"
		and absf(manager.get_cooldown_remaining()) <= EPSILON
		and not hud.get_card_button().disabled,
		"Manager state and remaining time are sampled immediately before and at the Resource-defined boundary; live button availability is cross-checked.",
		"state_9.99=%s remaining=%.4f state_10=%s button_disabled=%s" % [state_999, remaining_999, manager.get_state_name(), hud.get_card_button().disabled],
		"This does not measure wall-clock frame pacing.",
		"Cooldown"
	)
	var energy_before: int = int(demo.get("_energy"))
	await _deploy_with_real_input(context, legal_world, "real_input_redeploy_after_cooldown")
	_assert_result(
		"Cooldown completion permits free redeploy through real input / 冷却结束后可通过真实输入免费重新部署",
		manager.get_state_name() == &"deployed" and manager.get_active_hero_count() == 1 and int(demo.get("_energy")) == energy_before,
		"The card Button, MouseMotion, and legal LMB are dispatched again; Manager count and Demo energy are observed afterward.",
		"state=%s active=%d energy=%d->%d" % [manager.get_state_name(), manager.get_active_hero_count(), energy_before, int(demo.get("_energy"))],
		"This does not validate final cooldown animation or sound.",
		"Cooldown"
	)
	await _destroy_context(context)


func _validate_victory_full_loop() -> void:
	var context: Dictionary = await _create_demo_context(SIZE_960)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var controller: HeroCardDemoControllerType = context["controller"] as HeroCardDemoControllerType
	var manager: HeroCardManager = controller.get_manager()
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var legal_world: Vector2 = path.curve.sample_baked(_find_safe_legal_progress(context))
	await _deploy_with_real_input(context, legal_world, "victory_hero_deploy")
	var hero_before: HeroCardGrayboxActor = manager.get_hero()
	var hero_id: int = hero_before.get_instance_id() if hero_before != null else -1
	var camera_before: Vector2 = (demo.get("_main_camera") as Camera2D).position
	var tower_count: int = _install_route_test_towers(demo)
	demo.set("_auto_start_waves", true)
	demo.call("_start_next_wave")
	var completed: bool = await _run_manual_battle_until(demo, true, 3000)
	await _wait_frames(4)
	var hero_after: HeroCardGrayboxActor = manager.get_hero()
	var wave_button: Button = demo.get("_wave_button") as Button
	var victory_label: Label = demo.get("_victory_label") as Label
	var state_before_click: StringName = manager.get_state_name()
	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "victory_locked_card_click", false)
	(context["overlay"] as EvidenceOverlay).configure(SIZE_960, "VICTORY / 胜利", PackedStringArray([
		"Three real waves cleared / 真实三波清完",
		"Hero retained; input locked / 英雄保留；输入锁定",
	]))
	await _capture_context(context, "ch01_demo_herocard_hud_input_verify_01_960_victory.png")
	_assert_result(
		"Real three-wave completion reaches Victory / 真实三波清完触发胜利",
		completed
		and bool(demo.get("_is_victorious"))
		and not bool(demo.get("_is_failed"))
		and int(demo.get("_current_wave_index")) == 2
		and int(demo.get("_base_hp")) > 0
		and wave_button.text == "All Waves Clear"
		and victory_label.visible,
		"The real wave spawner, PathFollow movement, TowerManager combat, enemy resolution timers, and Demo wave completion entry run until the third wave resolves.",
		"completed=%s wave_index=%d base_hp=%d towers=%d wave_button=%s" % [completed, int(demo.get("_current_wave_index")), int(demo.get("_base_hp")), tower_count, wave_button.text],
		"The fixture uses validator-approved no-economy coverage towers; it proves closure, not that ordinary economy can win.",
		"Victory"
	)
	_assert_result(
		"Victory locks input and retains the living hero without cooldown / 胜利锁定输入并保留存活英雄且不进入冷却",
		hero_after != null
		and hero_after.get_instance_id() == hero_id
		and manager.get_state_name() == &"deployed"
		and state_before_click == manager.get_state_name()
		and absf(manager.get_cooldown_remaining()) <= EPSILON
		and controller.get_battle_result() == &"victory"
		and hud.get_card_button().disabled,
		"Hero instance ID, Manager state/cooldown, controller result, and live card Button state are compared before and after an actual post-result click.",
		"hero_id=%d current=%d state=%s cooldown=%.3f result=%s" % [hero_id, hero_after.get_instance_id() if hero_after != null else -1, manager.get_state_name(), manager.get_cooldown_remaining(), controller.get_battle_result()],
		"This does not approve final Victory UI art.",
		"Victory"
	)
	_assert_camera_fixed(demo, camera_before, "Victory")
	_metrics["victory_fixture_towers"] = tower_count
	_metrics["victory_base_hp"] = int(demo.get("_base_hp"))
	await _destroy_context(context)


func _validate_defeat_via_base_hp() -> void:
	var context: Dictionary = await _create_demo_context(SIZE_960)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var controller: HeroCardDemoControllerType = context["controller"] as HeroCardDemoControllerType
	var manager: HeroCardManager = controller.get_manager()
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var legal_world: Vector2 = path.curve.sample_baked(_find_safe_legal_progress(context))
	await _deploy_with_real_input(context, legal_world, "defeat_hero_deploy")
	var hero_before: HeroCardGrayboxActor = manager.get_hero()
	var hero_id: int = hero_before.get_instance_id() if hero_before != null else -1
	var camera_before: Vector2 = (demo.get("_main_camera") as Camera2D).position
	var hp_sequence: Array[int] = [int(demo.get("_base_hp"))]
	for _hit: int in range(10):
		demo.call("_apply_base_damage", 1)
		hp_sequence.append(int(demo.get("_base_hp")))
	await _wait_frames(4)
	var hero_after: HeroCardGrayboxActor = manager.get_hero()
	var base_label: Label = demo.get("_base_hp_label") as Label
	var failure_label: Label = demo.get("_failure_label") as Label
	var wave_button: Button = demo.get("_wave_button") as Button
	var state_before_click: StringName = manager.get_state_name()
	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "defeat_locked_card_click", false)
	(context["overlay"] as EvidenceOverlay).configure(SIZE_960, "DEFEAT / 失败", PackedStringArray([
		"Base HP 10→0 / 主城生命10→0",
		"Battle Failed; hero retained / 战斗失败；英雄保留",
	]))
	await _capture_context(context, "ch01_demo_herocard_hud_input_verify_01_960_defeat.png")
	_assert_result(
		"Base HP 10→0 real damage entry triggers Defeat / 主城生命从10降至0的真实伤害入口触发失败",
		hp_sequence == [10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0]
		and bool(demo.get("_is_failed"))
		and not bool(demo.get("_is_victorious"))
		and base_label.text == "Base HP 0/10"
		and wave_button.text == "Battle Failed"
		and failure_label.visible,
		"The real Demo base-damage entry is called ten times with one damage; internal HP, Base HP label, wave button, failure label, and result flags are cross-checked. `_trigger_defeat` is never called by this validation.",
		"hp_sequence=%s base_label=%s wave_button=%s failure_visible=%s" % [hp_sequence, base_label.text, wave_button.text, failure_label.visible],
		"This proves HP-to-Defeat semantics, not ten physical enemy leak animations; the existing Demo regression covers no-tower leakage.",
		"Defeat"
	)
	_assert_result(
		"Defeat locks input and retains the living hero without cooldown / 失败锁定输入并保留存活英雄且不进入冷却",
		hero_after != null
		and hero_after.get_instance_id() == hero_id
		and manager.get_state_name() == &"deployed"
		and state_before_click == manager.get_state_name()
		and absf(manager.get_cooldown_remaining()) <= EPSILON
		and controller.get_battle_result() == &"defeat"
		and hud.get_card_button().disabled,
		"Hero identity, Manager state/cooldown, controller result, and live Button state are sampled after Defeat and after a real post-result click.",
		"hero_id=%d current=%d state=%s cooldown=%.3f result=%s" % [hero_id, hero_after.get_instance_id() if hero_after != null else -1, manager.get_state_name(), manager.get_cooldown_remaining(), controller.get_battle_result()],
		"This does not approve final Defeat UI art or old base state animation recovery.",
		"Defeat"
	)
	_assert_result(
		"960 result/HUD/card layout remains non-overlapping / 960 结算、HUD与卡槽布局不重叠",
		_hud_layout_is_safe(demo, hud) and not _control_rect(hud.get("_panel") as Control).intersects(_control_rect(failure_label)),
		"Actual Control rectangles and actual base Sprite screen bounds are read from the live viewport.",
		"layout_safe=%s card=%s failure=%s" % [_hud_layout_is_safe(demo, hud), _control_rect(hud.get("_panel") as Control), _control_rect(failure_label)],
		"This does not validate every future localization string.",
		"Layout"
	)
	_assert_camera_fixed(demo, camera_before, "Defeat")
	_metrics["defeat_hp_sequence"] = hp_sequence
	await _destroy_context(context)


func _create_demo_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = true
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	var world_overlay: WorldEvidenceOverlay = WorldEvidenceOverlay.new()
	world_overlay.name = "HUDInputWorldEvidence"
	world_overlay.z_as_relative = false
	world_overlay.z_index = 110
	demo.add_child(world_overlay)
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
		"world_overlay": world_overlay,
		"last_pointer": Vector2.ZERO,
	}


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(4)


func _dispatch_motion(context: Dictionary, screen_position: Vector2, label: String) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var previous: Vector2 = context.get("last_pointer", screen_position) as Vector2
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = screen_position
	event.global_position = screen_position
	event.relative = screen_position - previous
	viewport.push_input(event, true)
	context["last_pointer"] = screen_position
	_events.append({
		"label": label,
		"event_type": "InputEventMouseMotion",
		"screen": _vector_json(screen_position),
		"world": _vector_json(_screen_to_world(demo, screen_position)),
	})
	await _wait_frames(3)


func _dispatch_click(context: Dictionary, screen_position: Vector2, button: MouseButton, label: String, world_target: bool) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	await _dispatch_motion(context, screen_position, "%s_motion" % label)
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = screen_position
		event.global_position = screen_position
		event.button_index = button
		event.pressed = pressed
		event.button_mask = (1 << (int(button) - 1)) as MouseButtonMask if pressed else 0 as MouseButtonMask
		viewport.push_input(event, true)
		_events.append({
			"label": label,
			"event_type": "InputEventMouseButton",
			"button": int(button),
			"pressed": pressed,
			"screen": _vector_json(screen_position),
			"world": _vector_json(_screen_to_world(demo, screen_position)) if world_target else null,
		})
		await _wait_frames(2)


func _deploy_with_real_input(context: Dictionary, world_position: Vector2, label: String) -> bool:
	var hud: HeroCardHUDInputControllerType = context["hud"] as HeroCardHUDInputControllerType
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "%s_card" % label, false)
	var screen_position: Vector2 = _world_to_screen(demo, world_position)
	await _dispatch_motion(context, screen_position, "%s_motion" % label)
	await _dispatch_click(context, screen_position, MOUSE_BUTTON_LEFT, "%s_confirm" % label, true)
	var controller: HeroCardDemoControllerType = context["controller"] as HeroCardDemoControllerType
	return controller.get_manager_state_name() == &"deployed"


func _find_safe_legal_progress(context: Dictionary) -> float:
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var viewport: SubViewport = context["viewport"] as SubViewport
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var length: float = path.curve.get_baked_length()
	var preferred: float = clampf(1900.0, 300.0, length - 300.0)
	var offsets: Array[float] = [preferred]
	var offset: float = 400.0
	while offset < length - 300.0:
		offsets.append(offset)
		offset += 80.0
	for candidate: float in offsets:
		var screen: Vector2 = _world_to_screen(demo, path.curve.sample_baked(candidate))
		if _screen_point_is_evidence_safe(screen, viewport.size):
			return candidate
	return preferred


func _find_safe_invalid_world(context: Dictionary, target_distance: float) -> Vector2:
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var viewport: SubViewport = context["viewport"] as SubViewport
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var curve: Curve2D = path.curve
	var length: float = curve.get_baked_length()
	var offset: float = 320.0
	while offset < length - 320.0:
		var before: Vector2 = curve.sample_baked(maxf(offset - 4.0, 0.0))
		var after: Vector2 = curve.sample_baked(minf(offset + 4.0, length))
		var tangent: Vector2 = (after - before).normalized()
		var normal: Vector2 = Vector2(-tangent.y, tangent.x)
		for side: float in [1.0, -1.0]:
			var candidate: Vector2 = curve.sample_baked(offset) + normal * target_distance * side
			var actual_distance: float = candidate.distance_to(curve.get_closest_point(candidate))
			var screen: Vector2 = _world_to_screen(demo, candidate)
			if absf(actual_distance - target_distance) <= 0.2 and _screen_point_is_evidence_safe(screen, viewport.size):
				return candidate
		offset += 40.0
	return Vector2(960.0, 540.0)


func _screen_point_is_evidence_safe(point: Vector2, viewport_size: Vector2i) -> bool:
	return point.x >= 330.0 and point.x <= float(viewport_size.x) - 30.0 and point.y >= 155.0 and point.y <= float(viewport_size.y) - 145.0


func _world_to_screen(demo: Ch01DemoScene, world_position: Vector2) -> Vector2:
	return demo.get_global_transform_with_canvas() * world_position


func _screen_to_world(demo: Ch01DemoScene, screen_position: Vector2) -> Vector2:
	return demo.get_global_transform_with_canvas().affine_inverse() * screen_position


func _hud_accent_matches(hud: HeroCardHUDInputControllerType, expected: Color) -> bool:
	var panel: PanelContainer = hud.get("_panel") as PanelContainer
	if panel == null:
		return false
	var style: StyleBoxFlat = panel.get_theme_stylebox("panel") as StyleBoxFlat
	return style != null and style.border_color.is_equal_approx(expected)


func _hud_layout_is_safe(demo: Ch01DemoScene, hud: HeroCardHUDInputControllerType) -> bool:
	var panel: Control = hud.get("_panel") as Control
	var top_left: Control = demo.get_node_or_null("Ch01GameplayHUD/TopLeftPanel") as Control
	var base_sprite: Sprite2D = (demo.get("_scene_runtime") as Node2D).get_node_or_null("BaseState") as Sprite2D
	if panel == null or top_left == null or base_sprite == null:
		return false
	var panel_rect: Rect2 = _control_rect(panel)
	var base_rect: Rect2 = _sprite_screen_rect(base_sprite)
	var goal_screen: Vector2 = demo.get_global_transform_with_canvas() * GEOMETRY.goal_anchor(GEOMETRY.load_manifest())
	return not panel_rect.intersects(_control_rect(top_left)) and not panel_rect.intersects(base_rect) and not panel_rect.has_point(goal_screen)


func _control_rect(control: Control) -> Rect2:
	return control.get_global_rect() if control != null else Rect2()


func _sprite_screen_rect(sprite: Sprite2D) -> Rect2:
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


func _assert_camera_fixed(demo: Ch01DemoScene, before: Vector2, stage: String) -> void:
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	_assert_result(
		"Fixed camera remains CANVAS_CENTER during %s / %s 阶段固定相机保持画布中心" % [stage, stage],
		camera != null and before == CANVAS_CENTER and camera.position == CANVAS_CENTER,
		"The actual Demo Camera2D position is sampled before and after the scenario and compared with the locked world center.",
		"before=%s after=%s expected=%s" % [before, camera.position if camera != null else Vector2.INF, CANVAS_CENTER],
		"This does not benchmark rendering performance.",
		"Camera"
	)


func _install_route_test_towers(demo: Ch01DemoScene) -> int:
	var path: Path2D = (demo.get("_scene_runtime") as Ch01SceneRuntimeR4).get_path_2d()
	var validator: TowerPlacementValidator = (demo.get("_placement_adapter") as Ch01R4PlacementRegionAdapter).create_validator()
	var curve: Curve2D = path.curve
	var footprints: Array[Dictionary] = []
	var placed: int = 0
	var offset: float = 80.0
	while offset < curve.get_baked_length() - 80.0:
		var point: Vector2 = curve.sample_baked(offset)
		var before: Vector2 = curve.sample_baked(maxf(offset - 4.0, 0.0))
		var after: Vector2 = curve.sample_baked(minf(offset + 4.0, curve.get_baked_length()))
		var tangent: Vector2 = (after - before).normalized()
		var normal: Vector2 = Vector2(-tangent.y, tangent.x)
		for distance: float in [105.0, -105.0, 145.0, -145.0]:
			var candidate: Vector2 = point + normal * distance
			var reason: StringName = validator.get_rejection_reason(candidate, TOWER_PROFILE.footprint_radius_px, TOWER_PLACEMENT_PROFILE.get_visual_bounds_from_anchor(), Rect2(), footprints)
			if reason == TowerPlacementValidator.REASON_ALLOWED:
				demo.call("_place_neutral_tower", candidate, false)
				footprints.append({"position": candidate, "radius": TOWER_PROFILE.footprint_radius_px})
				placed += 1
				break
		offset += 180.0
	return placed


func _run_manual_battle_until(demo: Ch01DemoScene, expect_victory: bool, max_steps: int) -> bool:
	var controller: HeroCardDemoControllerType = demo.get("_hero_card_controller") as HeroCardDemoControllerType
	for step: int in range(max_steps):
		if bool(demo.get("_is_victorious")) or bool(demo.get("_is_failed")):
			return bool(demo.get("_is_victorious")) if expect_victory else bool(demo.get("_is_failed"))
		demo.call("_process_wave_spawning", 0.20)
		demo.call("_update_enemy_movement", 0.20)
		demo.call("_process_neutral_tower_attacks", 0.20)
		controller.tick(0.20)
		if step % 20 == 0:
			await _wait_frames(1)
		var records: Array = demo.get("_enemy_records") as Array
		var any_active: bool = false
		for record_variant: Variant in records:
			any_active = any_active or bool((record_variant as Dictionary).get("active", false))
		var wave_index: int = int(demo.get("_current_wave_index"))
		var wave_definition: Resource = demo.WAVE_DEFINITIONS[wave_index] as Resource if wave_index >= 0 else null
		var wave_total: int = int(wave_definition.call("get_total_enemy_count")) if wave_definition != null else 0
		if not any_active and bool(demo.get("_wave_in_progress")) and int(demo.get("_spawned_enemy_count")) >= wave_total:
			var old_time_scale: float = Engine.time_scale
			Engine.time_scale = 100.0
			await get_tree().create_timer(1.1).timeout
			Engine.time_scale = old_time_scale
			await _wait_frames(2)
	return false


func _capture_context(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	if viewport == null or not is_instance_valid(viewport) or demo == null or not is_instance_valid(demo):
		_capture_failure(filename, "Viewport or Demo context is invalid before capture.")
		return
	var display_server: String = DisplayServer.get_name()
	var video_adapter: String = RenderingServer.get_video_adapter_name()
	if OS.has_feature("headless") or display_server.to_lower() == "headless" or video_adapter.to_lower().contains("dummy"):
		_capture_failure(filename, "Renderer cannot provide the required real viewport screenshot (display=%s adapter=%s)." % [display_server, video_adapter])
		return
	demo.call("_refresh_camera_for_viewport")
	demo.call("_refresh_result_label_layout")
	await _wait_frames(7)
	var texture: ViewportTexture = viewport.get_texture()
	if texture == null:
		_capture_failure(filename, "SubViewport texture is null after the render wait.")
		return
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		_capture_failure(filename, "SubViewport texture image is null or empty.")
		return
	var target_path: String = _output_dir.path_join(filename)
	var save_error: Error = image.save_png(target_path)
	var saved_image: Image = Image.load_from_file(target_path) if save_error == OK and FileAccess.file_exists(target_path) else null
	var saved_valid: bool = saved_image != null and not saved_image.is_empty() and saved_image.get_size() == viewport.size
	if save_error == OK and saved_valid:
		_generated_screenshots[filename] = {
			"path": target_path,
			"size": saved_image.get_size(),
		}
	_assert_result(
		"Real Godot viewport saved %s / 保存真实 Godot 视口 %s" % [filename, filename],
		image.get_size() == viewport.size and save_error == OK and saved_valid,
		"The live SubViewport texture is read after rendering the actual Demo scene, HUD/Input runtime, and evidence-only bilingual overlay.",
		"size=%s expected=%s save=%s saved_valid=%s" % [image.get_size(), viewport.size, error_string(save_error), saved_valid],
		"A screenshot alone does not prove hidden state without paired numeric assertions.",
		"Evidence"
	)
	if save_error != OK or not saved_valid:
		_record_evidence_failure("Screenshot %s failed after capture: save=%s saved_valid=%s" % [filename, error_string(save_error), saved_valid])


func _capture_failure(filename: String, reason: String) -> void:
	_record_evidence_failure("Screenshot %s unavailable: %s" % [filename, reason])
	_assert_result(
		"Real Godot viewport saved %s / 保存真实 Godot 视口 %s" % [filename, filename],
		false,
		"A required screenshot must come from a live non-headless Godot SubViewport and be saved successfully.",
		"capture_failure=%s" % reason,
		"No screenshot evidence is available for this scenario.",
		"Evidence"
	)


func _record_evidence_failure(message: String) -> void:
	_evidence_failures.append(message)
	printerr("%s evidence failure: %s" % [TASK_ID, message])


func _assert_evidence_bundle() -> void:
	var files_valid: bool = _generated_screenshots.size() == SCREENSHOTS.size()
	for filename: String in SCREENSHOTS:
		var artifact: Dictionary = _generated_screenshots.get(filename, {}) as Dictionary
		var path: String = String(artifact.get("path", ""))
		var saved_image: Image = Image.load_from_file(path) if not path.is_empty() and FileAccess.file_exists(path) else null
		files_valid = files_valid and saved_image != null and not saved_image.is_empty()
	_assert_result(
		"All required viewport screenshots were produced in this run / 本轮生成全部必需视口截图",
		files_valid and _evidence_failures.is_empty(),
		"The run clears only its named evidence files before capture, then reloads every expected PNG after successful save.",
		"generated=%d required=%d failures=%s" % [_generated_screenshots.size(), SCREENSHOTS.size(), _evidence_failures],
		"This does not make a headless or programmatic image equivalent to a real viewport screenshot.",
		"Evidence"
	)


func _implementation_hashes() -> Dictionary:
	var hashes: Dictionary = {}
	for path: String in IMPLEMENTATION_HASHES.keys():
		hashes[path] = FileAccess.get_sha256(path)
	return hashes


func _hashes_match_expected(actual: Dictionary) -> bool:
	for path: String in IMPLEMENTATION_HASHES.keys():
		if String(actual.get(path, "")) != String(IMPLEMENTATION_HASHES[path]):
			return false
	return true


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


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			return false
	return true


func _vector_json(value: Vector2) -> Array[float]:
	return [snappedf(value.x, 0.001), snappedf(value.y, 0.001)]


func _wait_frames(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame


func _write_json() -> bool:
	if _output_dir.is_empty():
		_record_evidence_failure("JSON output directory is empty.")
		return false
	var passed: int = 0
	for result: Dictionary in _results:
		passed += 1 if bool(result.get("passed", false)) else 0
	var payload: Dictionary = {
		"task": TASK_ID,
		"stage": "production_wip",
		"status": "NON-FINAL GRAYBOX / 非正式灰盒",
		"godot_version": Engine.get_version_info().get("string", "unknown"),
		"renderer": RenderingServer.get_current_rendering_method(),
		"tests": _results.size(),
		"pass": passed,
		"fail": _results.size() - passed,
		"implementation_hashes_before": _hashes_before,
		"implementation_hashes_after": _hashes_after,
		"input_events": _events,
		"metrics": _metrics,
		"screenshots": SCREENSHOTS,
		"generated_screenshots": _generated_screenshots,
		"evidence_failures": _evidence_failures,
		"expected_success_test_count": EXPECTED_SUCCESS_TEST_COUNT,
		"authoritative_placement_mask": false,
		"results": _results,
		"limits": [
			"Does not approve final Hero Card HUD art, mobile/touch input, final balance, or asset_status promotion.",
			"Victory uses validator-approved no-economy coverage towers to prove the real three-wave closure, not normal-economy winnability.",
			"Defeat uses the real Demo base-damage entry from HP 10 to 0; it does not replay ten enemy leak animations.",
			"Existing enemy Image.load_from_file warning is a recorded historical debt and is not modified.",
		],
	}
	var path: String = _output_dir.path_join("ch01_demo_herocard_hud_input_verify_01.json")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_record_evidence_failure("Could not open JSON evidence file: %s" % path)
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	var write_error: Error = file.get_error()
	file.close()
	var valid: bool = write_error == OK and FileAccess.file_exists(path) and not FileAccess.get_file_as_string(path).is_empty()
	if not valid:
		_record_evidence_failure("JSON evidence write failed: %s" % error_string(write_error))
	return valid


func _write_review() -> bool:
	if _output_dir.is_empty():
		_record_evidence_failure("Review output directory is empty.")
		return false
	var review: String = "# Ch01 Demo HeroCard HUD/Input Independent Validation\n\n"
	review += "- NON-FINAL GRAYBOX / 非正式灰盒\n"
	review += "- Real InputEventMouseMotion and InputEventMouseButton objects are dispatched through the test SubViewport.\n"
	review += "- All screenshots are real Godot viewport output with an evidence-only bilingual overlay.\n"
	review += "- Evidence is fail-closed: every required PNG is cleared before the run, saved, reloaded, and checked; missing viewport capture, JSON, or review output exits non-zero.\n"
	review += "- Expected successful acceptance count is fixed at %d; a partial scenario run cannot pass by reporting fewer checks.\n" % EXPECTED_SUCCESS_TEST_COUNT
	review += "- Tested implementation files are SHA-256 checked before and after validation.\n"
	review += "- No authoritative placement mask is generated.\n\n"
	for result: Dictionary in _results:
		review += "## [%s] %s\n\n" % [result.get("category", ""), result.get("target", "")]
		review += "- Result: %s\n" % ["PASS" if bool(result.get("passed", false)) else "FAIL"]
		review += "- Independent basis: %s\n" % result.get("independent_basis", "")
		review += "- Output evidence: %s\n" % result.get("output_evidence", "")
		review += "- Does not prove: %s\n\n" % result.get("does_not_prove", "")
	review += "## Known limits\n\n"
	review += "- Final UI art, mobile/touch input, final balance, and asset-status promotion remain unverified.\n"
	review += "- Victory closure uses validation towers without economy; normal-economy winnability is not claimed.\n"
	review += "- Defeat validates Base HP 10→0 semantics through the real damage entry, not ten visible leak animations.\n"
	var path: String = _output_dir.path_join("ch01_demo_herocard_hud_input_verify_01_review.md")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_record_evidence_failure("Could not open review evidence file: %s" % path)
		return false
	file.store_string(review)
	var write_error: Error = file.get_error()
	file.close()
	var valid: bool = write_error == OK and FileAccess.file_exists(path) and not FileAccess.get_file_as_string(path).is_empty()
	if not valid:
		_record_evidence_failure("Review evidence write failed: %s" % error_string(write_error))
	return valid


func _print_summary() -> void:
	var passed: int = 0
	for result: Dictionary in _results:
		passed += 1 if bool(result.get("passed", false)) else 0
	print("CH01_DEMO_HEROCARD_HUD_INPUT_VALIDATION tests=%d pass=%d fail=%d" % [_results.size(), passed, _results.size() - passed])

