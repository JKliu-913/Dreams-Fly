extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-hero-deploy-attack-range-preview-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const WorldCombatVisualsScript: Script = preload("res://world_combat_visuals.gd")
const EXPECTED_TEST_COUNT: int = 31
const LEGAL_PROGRESS_RATIO: float = 0.22
const INVALID_OFFSET: Vector2 = Vector2(0.0, 180.0)
const SCREENSHOTS: PackedStringArray = [
	"hero_legal_preview_1536x864.png",
	"hero_invalid_preview_1536x864.png",
	"hero_legal_preview_960x540.png",
	"hero_invalid_preview_960x540.png",
]

var _output_dir: String = ""
var _tests: int = 0
var _passes: int = 0
var _failures: PackedStringArray = PackedStringArray()
var _results: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []


class ValidationLegend:
	extends CanvasLayer

	var _label: Label

	func _ready() -> void:
		layer = 100
		_label = Label.new()
		_label.position = Vector2(18.0, 16.0)
		_label.add_theme_font_size_override("font_size", 15)
		_label.add_theme_color_override("font_color", Color("eaf8ff"))
		_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
		_label.add_theme_constant_override("shadow_offset_x", 2)
		_label.add_theme_constant_override("shadow_offset_y", 2)
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_label)

	func set_state(state_text: String) -> void:
		_label.text = "RUNTIME VALIDATION / 运行验证\n%s\nBlue = 360px attack range / 蓝色=360像素攻击范围" % state_text


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_validation()
	var reports_written: bool = _write_reports()
	print("CH01_HERO_DEPLOY_ATTACK_RANGE_PREVIEW tests=%d pass=%d fail=%d" % [_tests, _passes, _failures.size()])
	get_tree().quit(0 if passed and reports_written and _failures.is_empty() else 1)


func _run_validation() -> bool:
	_output_dir = _resolve_output_directory()
	_assert_result("Stable evidence directory is writable / 稳定证据目录可写", not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK, _output_dir)
	_validate_profile_and_source_contract()
	await _validate_resolution(Vector2i(1536, 864), "1536x864")
	await _validate_resolution(Vector2i(960, 540), "960x540")
	await _validate_battle_end_lifecycle()
	_assert_result("All required real viewport screenshots exist / 所有要求的真实视口截图存在", _screenshots.size() == SCREENSHOTS.size(), "count=%d" % _screenshots.size())
	_assert_result("Fixed acceptance count prevents partial validation pass / 固定验收计数防止部分验证误通过", _tests + 1 == EXPECTED_TEST_COUNT, "expected=%d actual_after_gate=%d" % [EXPECTED_TEST_COUNT, _tests + 1])
	return _failures.is_empty()


func _validate_profile_and_source_contract() -> void:
	var source: String = FileAccess.get_file_as_string("res://hero_card_hud_input_controller.gd")
	var attack_profile: AttackProfile = HERO_PROFILE.attack_profile
	_assert_result("Hero preview reads the formal AttackProfile range / 英雄预览读取正式攻击配置射程", attack_profile != null and attack_profile.is_valid() and is_equal_approx(attack_profile.attack_range_px, 360.0) and source.contains("configure_attack_range(attack_profile.attack_range_px)"), "profile=%.2f" % (attack_profile.attack_range_px if attack_profile != null else -1.0))
	_assert_result("Hero preview does not source the 72px interception radius / 英雄预览不使用72像素拦截半径", not source.contains("configure_attack_range(HERO_PROFILE.interception_radius_px)"), "interception=%.2f" % HERO_PROFILE.interception_radius_px)
	_assert_result("Hero preview does not render a footprint circle / 英雄预览不绘制占位圆", not source.contains("draw_circle(Vector2.ZERO, 34.0") and source.contains("AttackRangeFill") and source.contains("AttackRangeOutline"))


func _validate_resolution(size: Vector2i, label: String) -> void:
	var context: Dictionary = await _create_context(size)
	if context.is_empty():
		return
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var hud: HeroCardHUDInputController = context["hud"] as HeroCardHUDInputController
	var legend: ValidationLegend = context["legend"] as ValidationLegend
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	var camera_before: Dictionary = {"position": camera.position, "zoom": camera.zoom, "rotation": camera.rotation}
	var legal_world: Vector2 = _legal_world(demo)
	var invalid_world: Vector2 = _find_invalid_world(hud, legal_world)

	hud.set_preview_probe_world_position(legal_world)
	var started: bool = hud.begin_deploy()
	await _wait_frames(3)
	var preview: Node2D = demo.get_node_or_null("HeroCardPlacementPreview") as Node2D
	var legal_result: HeroCardPlacementResult = hud.get_preview_result()
	var fill: Polygon2D = preview.get_node_or_null("AttackRangeFill") as Polygon2D if preview != null else null
	var outline: Line2D = preview.get_node_or_null("AttackRangeOutline") as Line2D if preview != null else null
	_assert_result("%s legal Hero preview is active and snapped to the deployment anchor / %s合法英雄预览启用并吸附到部署锚点" % [label, label], started and legal_result != null and legal_result.allowed and preview != null and preview.visible and preview.global_position.distance_to(legal_result.anchor_world_position) <= 0.05, "preview=%s anchor=%s" % [preview.global_position if preview != null else Vector2.INF, legal_result.anchor_world_position if legal_result != null else Vector2.INF])
	_assert_result("%s legal preview shows a profile-driven blue 360px range below the hero model / %s合法预览显示配置驱动的蓝色360像素范围且位于英雄模型下方" % [label, label], fill != null and outline != null and HERO_PROFILE.attack_profile != null and is_equal_approx(_range_radius(outline.points), HERO_PROFILE.attack_profile.attack_range_px) and fill.color.b > fill.color.r and outline.default_color.b > outline.default_color.r and fill.z_index < 0 and outline.z_index < 0 and preview.z_index == WorldCombatVisualsScript.PLACEMENT_PREVIEW_Z_INDEX, "radius=%.2f fill_z=%d outline_z=%d preview_z=%d" % [_range_radius(outline.points) if outline != null else -1.0, fill.z_index if fill != null else 0, outline.z_index if outline != null else 0, preview.z_index if preview != null else 0])
	_assert_result("%s legal hero model remains green while range stays blue / %s合法英雄模型保持绿色而范围保持蓝色" % [label, label], _preview_model_color(preview).g > _preview_model_color(preview).r and outline.default_color.b > outline.default_color.r, "model=%s range=%s" % [_preview_model_color(preview), outline.default_color if outline != null else Color.TRANSPARENT])
	legend.set_state("LEGAL HERO PREVIEW / 合法英雄预览")
	await _capture(context, "hero_legal_preview_%s.png" % label)

	hud.set_preview_probe_world_position(invalid_world)
	await _wait_frames(3)
	var invalid_result: HeroCardPlacementResult = hud.get_preview_result()
	_assert_result("%s invalid hero preview follows the requested position / %s非法英雄预览跟随请求位置" % [label, label], invalid_result != null and not invalid_result.allowed and preview.visible and preview.global_position.distance_to(invalid_world) <= 0.05, "preview=%s requested=%s reason=%s" % [preview.global_position if preview != null else Vector2.INF, invalid_world, invalid_result.reason if invalid_result != null else &"missing"])
	_assert_result("%s invalid hero model is red while the 360px range remains blue / %s非法英雄模型为红色而360像素范围仍为蓝色" % [label, label], _preview_model_color(preview).r > _preview_model_color(preview).g and outline.default_color.b > outline.default_color.r and HERO_PROFILE.attack_profile != null and is_equal_approx(_range_radius(outline.points), HERO_PROFILE.attack_profile.attack_range_px), "model=%s radius=%.2f" % [_preview_model_color(preview), _range_radius(outline.points) if outline != null else -1.0])
	legend.set_state("INVALID HERO PREVIEW / 非法英雄预览")
	await _capture(context, "hero_invalid_preview_%s.png" % label)

	var energy_before: int = int(demo.get("_energy"))
	var right_click: InputEventMouseButton = InputEventMouseButton.new()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	right_click.pressed = true
	hud._unhandled_input(right_click)
	await _wait_frames(2)
	_assert_result("%s right-click clears Hero preview and range without cost / %s右键同步清理英雄预览与范围且不扣费" % [label, label], not preview.visible and hud.get_preview_result() == null and int(demo.get("_energy")) == energy_before)

	hud.set_preview_probe_world_position(invalid_world)
	hud.begin_deploy()
	await _wait_frames(2)
	var illegal_deployed: bool = hud.confirm_deploy_at(invalid_world)
	_assert_result("%s invalid left confirmation clears Hero preview and range / %s非法左键确认同步清理英雄预览与范围" % [label, label], not illegal_deployed and not preview.visible and hud.get_preview_result() == null and int(demo.get("_energy")) == energy_before)

	hud.set_preview_probe_world_position(legal_world)
	hud.begin_deploy()
	await _wait_frames(2)
	var deployed: bool = hud.confirm_deploy_at(legal_world)
	_assert_result("%s successful Hero deployment clears preview and range without persistent normal-mode range / %s英雄成功部署后清理预览与范围且普通模式不常驻" % [label, label], deployed and not preview.visible and hud.get_preview_result() == null and not _has_persistent_hero_range(demo))
	_assert_result("%s fixed camera remains unchanged through Hero preview lifecycle / %s英雄预览生命周期中固定相机不变" % [label, label], _camera_matches(camera, camera_before))
	await _destroy_context(context)


func _validate_battle_end_lifecycle() -> void:
	var wave_context: Dictionary = await _create_context(Vector2i(960, 540))
	var wave_demo: Ch01DemoScene = wave_context["demo"] as Ch01DemoScene
	var wave_hud: HeroCardHUDInputController = wave_context["hud"] as HeroCardHUDInputController
	var wave_preview: Node2D = wave_demo.get_node_or_null("HeroCardPlacementPreview") as Node2D
	var wave_point: Vector2 = _legal_world(wave_demo)
	wave_hud.set_preview_probe_world_position(wave_point)
	wave_hud.begin_deploy()
	await _wait_frames(2)
	wave_demo.call("_start_next_wave")
	_assert_result("Successful Start Wave clears pending Hero preview and range / 成功开始波次清理待部署英雄预览与范围", bool(wave_demo.get("_wave_in_progress")) and not wave_preview.visible and wave_hud.get_preview_result() == null and wave_hud.get_card_state_name() == &"ready")
	await _destroy_context(wave_context)

	var victory_context: Dictionary = await _create_context(Vector2i(960, 540))
	var victory_demo: Ch01DemoScene = victory_context["demo"] as Ch01DemoScene
	var victory_hud: HeroCardHUDInputController = victory_context["hud"] as HeroCardHUDInputController
	var victory_preview: Node2D = victory_demo.get_node_or_null("HeroCardPlacementPreview") as Node2D
	victory_hud.set_preview_probe_world_position(_legal_world(victory_demo))
	victory_hud.begin_deploy()
	await _wait_frames(2)
	victory_demo.call("_trigger_victory")
	await _wait_frames(2)
	_assert_result("Victory clears pending Hero preview and range / 胜利清理待部署英雄预览与范围", not victory_preview.visible and victory_hud.get_preview_result() == null)
	await _destroy_context(victory_context)

	var defeat_context: Dictionary = await _create_context(Vector2i(960, 540))
	var defeat_demo: Ch01DemoScene = defeat_context["demo"] as Ch01DemoScene
	var defeat_hud: HeroCardHUDInputController = defeat_context["hud"] as HeroCardHUDInputController
	var defeat_preview: Node2D = defeat_demo.get_node_or_null("HeroCardPlacementPreview") as Node2D
	defeat_hud.set_preview_probe_world_position(_legal_world(defeat_demo))
	defeat_hud.begin_deploy()
	await _wait_frames(2)
	defeat_demo.call("_trigger_defeat")
	await _wait_frames(2)
	_assert_result("Defeat clears pending Hero preview and range / 失败清理待部署英雄预览与范围", not defeat_preview.visible and defeat_hud.get_preview_result() == null)
	await _destroy_context(defeat_context)


func _legal_world(demo: Ch01DemoScene) -> Vector2:
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	return path.curve.sample_baked(path.curve.get_baked_length() * LEGAL_PROGRESS_RATIO)


func _find_invalid_world(hud: HeroCardHUDInputController, legal_world: Vector2) -> Vector2:
	var controller: Node2D = hud.get("_hero_controller") as Node2D
	if controller == null:
		return legal_world + Vector2(700.0, -450.0)
	var offsets: PackedVector2Array = PackedVector2Array([
		INVALID_OFFSET,
		Vector2(0.0, -360.0),
		Vector2(360.0, 0.0),
		Vector2(-360.0, 0.0),
		Vector2(520.0, 260.0),
	])
	for offset: Vector2 in offsets:
		var candidate: Vector2 = legal_world + offset
		var result: HeroCardPlacementResult = controller.call("preview_deploy", candidate) as HeroCardPlacementResult
		if result != null and not result.allowed:
			return candidate
	return legal_world + Vector2(700.0, -450.0)


func _preview_model_color(preview: Node2D) -> Color:
	if preview == null:
		return Color.TRANSPARENT
	return preview.call("get_visual_state_color") as Color


func _has_persistent_hero_range(demo: Ch01DemoScene) -> bool:
	var active_preview: Node2D = demo.get_node_or_null("HeroCardPlacementPreview") as Node2D
	return active_preview != null and active_preview.visible


func _range_radius(points: PackedVector2Array) -> float:
	var radius: float = 0.0
	for point: Vector2 in points:
		radius = maxf(radius, point.length())
	return radius


func _camera_matches(camera: Camera2D, before: Dictionary) -> bool:
	return camera.position == before["position"] and camera.zoom == before["zoom"] and is_equal_approx(camera.rotation, float(before["rotation"]))


func _create_context(size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if demo == null:
		_assert_result("Formal Ch01 Demo instantiates / 正式Ch01 Demo可实例化", false)
		viewport.queue_free()
		return {}
	viewport.add_child(demo)
	var legend: ValidationLegend = ValidationLegend.new()
	viewport.add_child(legend)
	await _wait_frames(8)
	return {"viewport": viewport, "demo": demo, "hud": demo.get("_hero_card_hud_input") as HeroCardHUDInputController, "legend": legend}


func _capture(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	await _wait_frames(6)
	var image: Image = viewport.get_texture().get_image() if viewport != null and viewport.get_texture() != null else Image.new()
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size and image.save_png(path) == OK
	var reread: Image = Image.load_from_file(path) if saved else Image.new()
	var valid: bool = saved and not reread.is_empty() and reread.get_size() == viewport.size and FileAccess.get_file_as_bytes(path).size() > 1000 and not _image_is_single_color(reread)
	_assert_result("Real Godot viewport saves %s / 真实Godot视口保存%s" % [filename, filename], valid)
	if valid:
		_screenshots.append({"file": filename, "absolute_path": path, "size_px": [viewport.size.x, viewport.size.y], "sha256": FileAccess.get_sha256(path), "runtime_viewport": true})


func _image_is_single_color(image: Image) -> bool:
	var first: Color = image.get_pixel(0, 0)
	for y: int in range(0, image.get_height(), maxi(image.get_height() / 8, 1)):
		for x: int in range(0, image.get_width(), maxi(image.get_width() / 12, 1)):
			if image.get_pixel(x, y) != first:
				return false
	return true


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(3)


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _resolve_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
	return ""


func _write_reports() -> bool:
	var payload: Dictionary = {
		"task": "CH01-HERO-DEPLOY-ATTACK-RANGE-PREVIEW-01",
		"tests": _tests,
		"pass": _passes,
		"fail": _failures.size(),
		"failures": _failures,
		"attack_range_source": "res://hero_card_p0_graybox_profile.tres::attack_profile.attack_range_px",
		"attack_range_px": HERO_PROFILE.attack_profile.attack_range_px if HERO_PROFILE.attack_profile != null else 0.0,
		"screenshots": _screenshots,
		"results": _results,
		"proves": ["Hero deployment preview reads the 360px profile range", "Legal and invalid previews retain blue range color while the hero model communicates validity", "Cancellation, deploy, wave start, Victory, and Defeat clear the preview range"],
		"does_not_prove": ["final UI art", "normal-speed human input", "combat balance", "user acceptance"],
	}
	var review: String = "# Ch01 Hero Deploy Attack Range Preview / 英雄部署攻击范围预览\n\n- Result / 结果: %d/%d PASS; failures=%d.\n- Independent basis / 独立依据: real Demo node state, profile Resource, live Path2D anchor geometry, real input-equivalent controller calls, fixed camera state, and saved Godot viewport readback. / 正式Demo节点状态、配置资源、实时Path2D锚点几何、真实输入等价控制器调用、固定相机状态与Godot视口回读。\n- PASS proves / 通过证明: pending Hero deployment shows only the blue profile-driven attack range and the green/red preview model; it clears on every specified exit. / 待部署英雄仅显示配置驱动的蓝色攻击范围和绿红预览模型，并在指定退出点清理。\n- Does not prove / 不证明: final UI art, normal-speed human E2E, combat balance, semantic review, or user acceptance.\n" % [_passes, _tests, _failures.size()]
	var log: String = "CH01_HERO_DEPLOY_ATTACK_RANGE_PREVIEW tests=%d pass=%d fail=%d\n%s\n" % [_tests, _passes, _failures.size(), "\n".join(_failures)]
	return _write_text("results.json", JSON.stringify(payload, "  ")) and _write_text("review.md", review) and _write_text("command_log.txt", log)


func _write_text(filename: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(_output_dir.path_join(filename), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return FileAccess.file_exists(_output_dir.path_join(filename))


func _assert_result(name: String, passed: bool, detail: String = "") -> void:
	_tests += 1
	if passed:
		_passes += 1
	else:
		_failures.append(name)
	_results.append({"name": name, "passed": passed, "detail": detail})
	print("%s %s :: %s" % ["PASS" if passed else "FAIL", name, detail])

