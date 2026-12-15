extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-tower-preview-range-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const D8_PREVIEW_SCRIPT: GDScript = preload("res://antibody_emission_node_d8_actor.gd")
const LV1_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv1_profile.tres")
const MANIFEST_PATH: String = "res://art/towers/ch01_antibody_emission_node/runtime_asset_pack_v0_1_r1/antibody_emission_node_manifest_v0_1_r1.json"
const LEGAL_POINT: Vector2 = Vector2(602.0, 480.0)
const ROAD_POINT: Vector2 = Vector2(850.0, 500.0)
const EPSILON: float = 0.05
const SCREENSHOTS: Array[String] = [
	"normal_legal_preview_1536x864.png",
	"normal_legal_preview_960x540.png",
	"anchor_debug_1536x864.png",
	"invalid_preview_1536x864.png",
]

var _output_dir: String = ""
var _manifest: Dictionary = {}
var _results: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []
var _tests: int = 0
var _passes: int = 0
var _failures: int = 0
var _captured_projectile_spawn_world: Vector2 = Vector2.INF


class ValidationLegend extends CanvasLayer:
	var label: Label

	func _ready() -> void:
		layer = 100
		label = Label.new()
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", Color("#eaf8ff"))
		label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)

	func configure(viewport_size: Vector2i, state_text: String) -> void:
		label.position = Vector2(maxf(280.0, float(viewport_size.x) - 520.0), 14.0)
		label.text = "RUNNING VALIDATION / 运行验证\n%s\nBlue = Attack Range / 蓝色=攻击范围；No Footprint Ring / 无占位圈" % state_text


class AnchorDebugOverlay extends Node2D:
	var range_origin: Vector2 = Vector2.ZERO
	var foot_anchor: Vector2 = Vector2.ZERO
	var base_alpha_center: Vector2 = Vector2.ZERO

	func configure(range_origin_world: Vector2, foot_anchor_world: Vector2, base_center_world: Vector2) -> void:
		range_origin = range_origin_world
		foot_anchor = foot_anchor_world
		base_alpha_center = base_center_world
		queue_redraw()

	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font
		draw_line(range_origin + Vector2(-12.0, 0.0), range_origin + Vector2(12.0, 0.0), Color("#39d6ff"), 3.0)
		draw_line(range_origin + Vector2(0.0, -12.0), range_origin + Vector2(0.0, 12.0), Color("#39d6ff"), 3.0)
		draw_circle(range_origin, 16.0, Color("#ff4fe1"), false, 3.0)
		draw_circle(base_alpha_center, 8.0, Color("#48f09a"), false, 3.0)
		draw_line(foot_anchor + Vector2(-10.0, 0.0), foot_anchor + Vector2(10.0, 0.0), Color("#ffd85a"), 3.0)
		draw_line(foot_anchor + Vector2(0.0, -10.0), foot_anchor + Vector2(0.0, 10.0), Color("#ffd85a"), 3.0)
		draw_line(foot_anchor, range_origin, Color(1.0, 1.0, 1.0, 0.72), 2.0)
		draw_string(font, range_origin + Vector2(22.0, -18.0), "Range/Combat Origin / 射程与战斗原点 (0px)", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color.WHITE)
		draw_string(font, base_alpha_center + Vector2(18.0, 22.0), "Base Alpha Center / 底座可读中心", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color("#d9ffe9"))
		draw_string(font, foot_anchor + Vector2(18.0, 22.0), "Foot/Placement Anchor / 脚底与放置锚点", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color("#fff2b0"))


class RangeTarget extends Node2D:
	var hit_points: int = 3

	func take_damage(amount: int) -> void:
		hit_points = maxi(hit_points - maxi(amount, 0), 0)

	func is_dead() -> bool:
		return hit_points <= 0


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_validation()
	print("CH01_TOWER_PREVIEW_RANGE tests=%d pass=%d fail=%d screenshots=%d" % [_tests, _passes, _failures, _screenshots.size()])
	get_tree().quit(0 if passed else 1)


func _run_validation() -> bool:
	if not _configure_output_directory():
		return false
	_manifest = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH)) as Dictionary
	_assert_result("D8 manifest is available for independent anchor math / D8清单可用于独立锚点计算", not _manifest.is_empty())
	_validate_static_contract()
	await _validate_viewport(Vector2i(1536, 864), SCREENSHOTS[0], SCREENSHOTS[3], SCREENSHOTS[2], true)
	await _validate_viewport(Vector2i(960, 540), SCREENSHOTS[1], "", "", false)
	var evidence_written: bool = _write_evidence()
	return _failures == 0 and evidence_written and _screenshots.size() == SCREENSHOTS.size()


func _configure_output_directory() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()
	var error: Error = DirAccess.make_dir_recursive_absolute(_output_dir) if not _output_dir.is_empty() else ERR_INVALID_PARAMETER
	var ready: bool = error == OK and DirAccess.dir_exists_absolute(_output_dir)
	_assert_result("Stable evidence directory is available / 稳定证据目录可用", ready, _output_dir)
	return ready


func _validate_static_contract() -> void:
	var source: String = FileAccess.get_file_as_string("res://ch01_demo_scene.gd")
	var tower_source: String = FileAccess.get_file_as_string("res://antibody_emission_node.gd")
	var d8_source: String = FileAccess.get_file_as_string("res://antibody_emission_node_d8_actor.gd")
	_assert_result(
		"Preview source removes footprint visuals / 预览源码移除占位视觉",
		not source.contains("FootprintFill") and not source.contains("FootprintOutline") and not source.contains("_placement_footprint_fill") and not source.contains("_placement_footprint_outline")
	)
	_assert_result(
		"Preview source reads range from the Lv1 profile / 预览源码从一级配置读取射程",
		source.contains("_make_circle_points(_get_build_attack_range(), 96)") and source.contains("attack_profile.attack_range_px") and is_equal_approx(LV1_PROFILE.attack_profile.attack_range_px, 220.0)
	)
	_assert_result("Preview source uses the D8 visual component instead of the full tower runtime / 预览源码使用D8视觉组件而非完整塔运行体", source.contains("ANTIBODY_NODE_D8_PREVIEW_SCENE.instantiate()"))
	_assert_result("Independent manifest math resolves range origin to rotation pivot minus foot anchor / 独立清单计算将射程原点解析为旋转枢轴减脚底锚点", _expected_range_origin_local().distance_to(Vector2(0.0, -42.0)) <= EPSILON, "offset=%s" % _expected_range_origin_local())
	_assert_result("Formal combat and Debug range both consume the shared origin / 正式战斗与调试射程共同读取共享原点", tower_source.contains("get_range_origin_world_position().distance_to") and tower_source.contains("draw_circle(to_local(get_range_origin_world_position())") and d8_source.contains("target_world - get_range_origin_world_position()"))


func _validate_viewport(viewport_size: Vector2i, legal_filename: String, invalid_filename: String, debug_filename: String, run_lifecycle: bool) -> void:
	var context: Dictionary = await _create_context(viewport_size)
	var viewport: SubViewport = context["viewport"] as SubViewport
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var legend: ValidationLegend = context["legend"] as ValidationLegend
	var anchor_overlay: AnchorDebugOverlay = context["anchor_overlay"] as AnchorDebugOverlay
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	var camera_before: Dictionary = _camera_state(camera)
	_start_preview(demo, LEGAL_POINT)
	var root: Node2D = demo.get("_placement_preview_root") as Node2D
	var tower: Node2D = demo.get("_placement_preview_tower") as Node2D
	var fill: Polygon2D = demo.get("_placement_attack_range_fill") as Polygon2D
	var outline: Line2D = demo.get("_placement_attack_range_outline") as Line2D
	_validate_preview_structure(root, tower, fill, outline)
	var independent_origin: Vector2 = root.global_position + _expected_range_origin_local()
	var preview_origin: Vector2 = tower.call("get_range_origin_world_position") as Vector2
	var circle_center: Vector2 = fill.global_position
	_assert_result("Preview circle center equals independent rotation-pivot origin / 预览圆心等于独立旋转枢轴原点", circle_center.distance_to(independent_origin) <= EPSILON, "error=%.4fpx" % circle_center.distance_to(independent_origin))
	_assert_result("Preview circle center equals preview attack origin / 预览圆心等于预览攻击原点", circle_center.distance_to(preview_origin) <= EPSILON, "error=%.4fpx" % circle_center.distance_to(preview_origin))
	var legal_fill_color: Color = fill.color
	var legal_outline_color: Color = outline.default_color
	_assert_result("Legal preview follows the requested world point / 合法预览跟随请求世界点", root.visible and root.global_position.distance_to(LEGAL_POINT) <= EPSILON)
	_assert_result("Legal preview colors only the tower green / 合法预览仅将塔染绿", tower.modulate.g > tower.modulate.r and fill.color.b > fill.color.r)
	legend.configure(viewport_size, "LEGAL PREVIEW / 合法预览")
	await _capture(viewport, legal_filename)
	if not debug_filename.is_empty():
		anchor_overlay.configure(circle_center, root.global_position, root.global_position + _expected_base_alpha_center_local())
		anchor_overlay.visible = true
		legend.configure(viewport_size, "ANCHOR DEBUG / 锚点调试")
		await _capture(viewport, debug_filename)
		anchor_overlay.visible = false

	demo.set("_preview_probe_position", ROAD_POINT)
	demo.call("_update_placement_preview")
	_assert_result("Illegal preview follows the requested world point / 非法预览跟随请求世界点", root.visible and root.global_position.distance_to(ROAD_POINT) <= EPSILON)
	_assert_result("Illegal preview colors only the tower red / 非法预览仅将塔染红", tower.modulate.r > tower.modulate.g)
	_assert_result("Attack range color is identical for legal and illegal states / 合法非法范围圈颜色完全一致", fill.color == legal_fill_color and outline.default_color == legal_outline_color)
	if not invalid_filename.is_empty():
		legend.configure(viewport_size, "INVALID PREVIEW / 非法预览")
		await _capture(viewport, invalid_filename)
	_assert_result("Fixed camera remains unchanged during preview movement / 预览移动期间固定相机不变", _camera_state(camera) == camera_before)

	if run_lifecycle:
		await _validate_lifecycle(viewport, demo, root, tower)
	await _destroy_context(context)


func _validate_preview_structure(root: Node2D, tower: Node2D, fill: Polygon2D, outline: Line2D) -> void:
	var footprint_nodes: Array[Node] = root.find_children("Footprint*", "", true, false)
	_assert_result("Preview tree has no footprint nodes / 预览树无占位节点", footprint_nodes.is_empty())
	_assert_result("Preview tree owns range fill and outline / 预览树包含范围填充和描边", fill != null and outline != null and fill.name == &"AttackRangeFill" and outline.name == &"AttackRangeOutline")
	_assert_result("Preview model cannot draw the tower-runtime footprint ring / 预览模型不会绘制塔运行体占位圈", tower != null and tower.get_script() == D8_PREVIEW_SCRIPT)
	var observed_fill_radius: float = _maximum_point_radius(fill.polygon)
	var observed_outline_radius: float = _maximum_point_radius(outline.points)
	_assert_result(
		"Range geometry equals the profile attack range / 范围几何等于配置射程",
		is_equal_approx(_demo_profile_range(), LV1_PROFILE.attack_profile.attack_range_px) and absf(observed_fill_radius - LV1_PROFILE.attack_profile.attack_range_px) <= EPSILON and absf(observed_outline_radius - LV1_PROFILE.attack_profile.attack_range_px) <= EPSILON,
		"profile=%.2f fill=%.2f outline=%.2f" % [LV1_PROFILE.attack_profile.attack_range_px, observed_fill_radius, observed_outline_radius]
	)
	_assert_result("Range renders below the preview tower / 范围圈绘制在预览塔下方", fill.z_index < tower.z_index and outline.z_index < tower.z_index)
	_assert_result("Range uses restrained cold-color styling / 范围圈使用克制冷色样式", fill.color.a <= 0.12 and fill.color.b > fill.color.r and outline.default_color.b > outline.default_color.r and outline.width <= 3.0)


func _validate_lifecycle(viewport: SubViewport, demo: Ch01DemoScene, root: Node2D, preview_actor: Node2D) -> void:
	var initial_energy: int = int(demo.get("_energy"))
	var right_click: InputEventMouseButton = InputEventMouseButton.new()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	right_click.pressed = true
	viewport.push_input(right_click, true)
	await get_tree().process_frame
	_assert_result("Right-click hides tower and range preview without cost / 右键取消同步隐藏塔与范围且不扣费", not root.visible and not bool(demo.call("_is_placement_preview_active")) and int(demo.get("_energy")) == initial_energy)

	_start_preview(demo, ROAD_POINT)
	var illegal_placed: bool = bool(demo.call("_confirm_antibody_node_placement", ROAD_POINT))
	_assert_result("Illegal left confirmation hides preview without cost / 非法左键同步隐藏预览且不扣费", not illegal_placed and not root.visible and int(demo.get("_energy")) == initial_energy)

	_start_preview(demo, LEGAL_POINT)
	preview_actor.call("set_target_world_position", LEGAL_POINT + Vector2.RIGHT * 300.0, true)
	var preview_origin: Vector2 = preview_actor.call("get_range_origin_world_position") as Vector2
	var preview_muzzle: Vector2 = preview_actor.call("get_muzzle_world_position") as Vector2
	var preview_base: Sprite2D = preview_actor.call("get_shared_base_sprite") as Sprite2D
	var legal_placed: bool = bool(demo.call("_confirm_antibody_node_placement", LEGAL_POINT))
	var towers: Array = demo.get("_managed_towers") as Array
	var placed_tower: Node2D = towers.front() as Node2D if towers.size() == 1 else null
	_assert_result("Successful placement hides preview and spends 40 / 成功放置隐藏预览并消耗40", legal_placed and not root.visible and int(demo.get("_energy")) == initial_energy - LV1_PROFILE.build_cost)
	_assert_result("Placed tower has no normal-mode persistent range / 已放塔普通模式不常驻显示射程", placed_tower != null and not bool(placed_tower.get("show_debug_range")))
	if placed_tower != null:
		placed_tower.call("set_target_world_position", LEGAL_POINT + Vector2.RIGHT * 300.0, true)
		var placed_origin: Vector2 = placed_tower.call("get_range_origin_world_position") as Vector2
		var placed_muzzle: Vector2 = placed_tower.call("get_muzzle_world_position") as Vector2
		var placed_actor: AntibodyEmissionNodeD8Actor = placed_tower.get_node("D8Actor") as AntibodyEmissionNodeD8Actor
		var placed_base: Sprite2D = placed_actor.get_shared_base_sprite()
		var expected_origin: Vector2 = LEGAL_POINT + _expected_range_origin_local()
		var expected_muzzle: Vector2 = LEGAL_POINT + _expected_muzzle_local(&"e", &"idle")
		var expected_recoil_muzzle: Vector2 = LEGAL_POINT + _expected_muzzle_local(&"e", &"attack_recoil")
		_assert_result("Placed attack origin equals preview circle center / 已放塔攻击原点等于预览圆心", placed_origin.distance_to(preview_origin) <= EPSILON and placed_origin.distance_to(expected_origin) <= EPSILON, "preview_error=%.4fpx expected_error=%.4fpx" % [placed_origin.distance_to(preview_origin), placed_origin.distance_to(expected_origin)])
		_assert_result("Preview and placed D8 base visuals share the same anchor / 预览与已放塔D8底座使用同一锚点", preview_base.global_position.distance_to(placed_base.global_position) <= EPSILON)
		_assert_result("Preview and placed projectile muzzles remain aligned / 预览与已放塔炮口保持对齐", preview_muzzle.distance_to(placed_muzzle) <= EPSILON and placed_muzzle.distance_to(expected_muzzle) <= EPSILON, "preview_error=%.4fpx manifest_error=%.4fpx" % [preview_muzzle.distance_to(placed_muzzle), placed_muzzle.distance_to(expected_muzzle)])
		_validate_range_boundary(demo, placed_tower, placed_origin)
		var projectile_target: RangeTarget = _spawn_range_target(demo, placed_origin + Vector2.RIGHT * 120.0)
		_captured_projectile_spawn_world = Vector2.INF
		if not placed_actor.projectile_spawned.is_connected(_on_projectile_spawned):
			placed_actor.projectile_spawned.connect(_on_projectile_spawned)
		var fired: bool = bool(placed_tower.call("update_combat", 0.0, [{"node": projectile_target, "path_progress": 100.0, "spawn_order": 1}]))
		var projectile: Sprite2D = placed_actor.get_last_projectile()
		_assert_result("Projectile still spawns at the manifest recoil muzzle / 投射物仍从清单后坐帧炮口生成", fired and projectile != null and _captured_projectile_spawn_world.distance_to(expected_recoil_muzzle) <= EPSILON, "spawn_error=%.4fpx current_travel=%.4fpx" % [_captured_projectile_spawn_world.distance_to(expected_recoil_muzzle), projectile.global_position.distance_to(_captured_projectile_spawn_world) if projectile != null else INF])

	demo.call("_set_build_mode", true)
	demo.call("_trigger_victory")
	_assert_result("Victory hides tower and range preview / 胜利同步隐藏塔与范围预览", not root.visible and not bool(demo.call("_is_placement_preview_active")))

	var defeat_context: Dictionary = await _create_context(Vector2i(1536, 864))
	var defeat_demo: Ch01DemoScene = defeat_context["demo"] as Ch01DemoScene
	defeat_demo.call("_set_build_mode", true)
	var defeat_root: Node2D = defeat_demo.get("_placement_preview_root") as Node2D
	defeat_demo.call("_apply_base_damage", 10)
	_assert_result("Defeat hides tower and range preview / 失败同步隐藏塔与范围预览", not defeat_root.visible and not bool(defeat_demo.call("_is_placement_preview_active")))
	await _destroy_context(defeat_context)


func _validate_range_boundary(parent: Node, tower: Node2D, range_origin: Vector2) -> void:
	var inside: RangeTarget = _spawn_range_target(parent, range_origin + Vector2.RIGHT * 219.0)
	var boundary: RangeTarget = _spawn_range_target(parent, range_origin + Vector2.RIGHT * 220.0)
	var outside: RangeTarget = _spawn_range_target(parent, range_origin + Vector2.RIGHT * 221.0)
	var direct_distances_ok: bool = is_equal_approx(range_origin.distance_to(inside.global_position), 219.0) and is_equal_approx(range_origin.distance_to(boundary.global_position), 220.0) and is_equal_approx(range_origin.distance_to(outside.global_position), 221.0)
	_assert_result("Independent range samples are exactly 219/220/221px from the shared origin / 独立射程采样距共享原点精确为219/220/221像素", direct_distances_ok)
	_assert_result("Formal attack boundary accepts 219px and 220px but rejects 221px / 正式攻击边界接受219和220像素并拒绝221像素", bool(tower.call("is_target_in_range", inside)) and bool(tower.call("is_target_in_range", boundary)) and not bool(tower.call("is_target_in_range", outside)))


func _spawn_range_target(parent: Node, world_position: Vector2) -> RangeTarget:
	var target: RangeTarget = RangeTarget.new()
	parent.add_child(target)
	target.global_position = world_position
	return target


func _on_projectile_spawned(_projectile: Sprite2D, _direction: StringName, spawn_world: Vector2, _target_world: Vector2) -> void:
	_captured_projectile_spawn_world = spawn_world


func _expected_range_origin_local() -> Vector2:
	var shared_base: Dictionary = _manifest.get("shared_base", {}) as Dictionary
	var emitter: Dictionary = _manifest.get("rotating_emitter", {}) as Dictionary
	return _vector2_from_array(emitter.get("rotation_pivot_px", []) as Array) - _vector2_from_array(shared_base.get("foot_anchor_px", []) as Array)


func _expected_base_alpha_center_local() -> Vector2:
	var shared_base: Dictionary = _manifest.get("shared_base", {}) as Dictionary
	var foot_anchor: Vector2 = _vector2_from_array(shared_base.get("foot_anchor_px", []) as Array)
	var asset_path: String = String(shared_base.get("asset", ""))
	for raw_asset: Variant in _manifest.get("runtime_assets", []) as Array:
		var asset: Dictionary = raw_asset as Dictionary
		if String(asset.get("path", "")) != asset_path:
			continue
		var bounds: Array = asset.get("alpha_bounds", []) as Array
		if bounds.size() == 4:
			return Vector2((float(bounds[0]) + float(bounds[2])) * 0.5, (float(bounds[1]) + float(bounds[3])) * 0.5) - foot_anchor
	return Vector2.ZERO


func _expected_muzzle_local(direction: StringName, state: StringName) -> Vector2:
	var foot_anchor: Vector2 = _vector2_from_array((_manifest.get("shared_base", {}) as Dictionary).get("foot_anchor_px", []) as Array)
	var direction_data: Dictionary = (_manifest.get("rotating_emitter", {}) as Dictionary).get("direction_data", {}) as Dictionary
	var level_data: Dictionary = direction_data.get("lv1", {}) as Dictionary
	var selected_direction: Dictionary = level_data.get(String(direction), {}) as Dictionary
	var selected_state: Dictionary = selected_direction.get(String(state), {}) as Dictionary
	return _vector2_from_array(selected_state.get("muzzle_anchor_px", []) as Array) - foot_anchor


func _vector2_from_array(values: Array) -> Vector2:
	return Vector2(float(values[0]), float(values[1])) if values.size() == 2 else Vector2.INF


func _demo_profile_range() -> float:
	return LV1_PROFILE.attack_profile.attack_range_px


func _start_preview(demo: Ch01DemoScene, position_value: Vector2) -> void:
	demo.call("_set_build_mode", true)
	demo.set("_preview_probe_active", true)
	demo.set("_preview_probe_position", position_value)
	demo.call("_update_placement_preview")


func _maximum_point_radius(points: PackedVector2Array) -> float:
	var maximum: float = 0.0
	for point: Vector2 in points:
		maximum = maxf(maximum, point.length())
	return maximum


func _create_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	var anchor_overlay: AnchorDebugOverlay = AnchorDebugOverlay.new()
	anchor_overlay.z_as_relative = false
	anchor_overlay.z_index = 95
	anchor_overlay.visible = false
	demo.add_child(anchor_overlay)
	var legend: ValidationLegend = ValidationLegend.new()
	viewport.add_child(legend)
	await get_tree().process_frame
	await get_tree().process_frame
	return {"viewport": viewport, "demo": demo, "legend": legend, "anchor_overlay": anchor_overlay}


func _capture(viewport: SubViewport, filename: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size and image.save_png(path) == OK and FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size() > 1000
	_assert_result("Real Godot viewport saves %s / 真实Godot视口保存" % filename, saved)
	if saved:
		_screenshots.append({"file": filename, "absolute_path": path, "size_px": [viewport.size.x, viewport.size.y], "sha256": FileAccess.get_sha256(path), "runtime_viewport": true})


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await get_tree().process_frame


func _camera_state(camera: Camera2D) -> Dictionary:
	return {"position": [camera.position.x, camera.position.y], "zoom": [camera.zoom.x, camera.zoom.y], "rotation": camera.rotation}


func _write_evidence() -> bool:
	var payload: Dictionary = {
		"task_id": "CH01-TOWER-PREVIEW-ANCHOR-01",
		"status": "independently_verified" if _failures == 0 else "failed",
		"asset_status": "production_wip",
		"tests": _tests,
		"passes": _passes,
		"failures": _failures,
		"attack_range_source": "res://antibody_emission_node_lv1_profile.tres::attack_profile.attack_range_px",
		"attack_range_px": LV1_PROFILE.attack_profile.attack_range_px,
		"range_origin_basis": "manifest rotating_emitter.rotation_pivot_px - shared_base.foot_anchor_px",
		"range_origin_local_px": [_expected_range_origin_local().x, _expected_range_origin_local().y],
		"screenshots": _screenshots,
		"results": _results,
		"proves": ["Preview circle and formal combat share the manifest rotation-pivot origin", "219/220/221px attack boundary uses that shared origin", "Preview and placed D8 visuals and muzzle anchors remain aligned", "Preview lifecycle and fixed camera remain intact"],
		"does_not_prove": ["Final UI art", "Final combat balance", "User acceptance"],
	}
	var json_ok: bool = _write_text(_output_dir.path_join("ch01_tower_preview_anchor_results.json"), JSON.stringify(payload, "  "))
	var review: String = "\n".join(PackedStringArray([
		"# Ch01 Tower Preview Anchor Validation / 塔预览攻击原点验证",
		"",
		"- Status / 状态: %d/%d PASS; production_wip / 制作中。" % [_passes, _tests],
		"- Target / 目标: align preview circle, formal combat and Debug range to one manifest-derived attack origin / 将预览圆、正式战斗与调试射程统一到清单派生的攻击原点。",
		"- Independent basis / 独立依据: rotation pivot minus foot anchor, live node transforms, direct 219/220/221px samples and manifest muzzle math / 旋转枢轴减脚底锚点、实时节点变换、直接219/220/221像素采样与清单炮口计算。",
		"- Evidence / 证据: four real Godot viewports, JSON and log / 四张真实Godot视口、JSON与日志。",
		"- Does not prove / 不证明: final UI art, final balance or user acceptance / 最终UI美术、最终平衡或用户接受。",
	]))
	var review_ok: bool = _write_text(_output_dir.path_join("ch01_tower_preview_anchor_review.md"), review)
	var log_lines: PackedStringArray = PackedStringArray()
	for result: Dictionary in _results:
		log_lines.append("[%s] %s%s" % ["PASS" if result["passed"] else "FAIL", result["name"], " :: " + String(result["detail"]) if not String(result["detail"]).is_empty() else ""])
	log_lines.append("SUMMARY tests=%d pass=%d fail=%d screenshots=%d" % [_tests, _passes, _failures, _screenshots.size()])
	var log_ok: bool = _write_text(_output_dir.path_join("ch01_tower_preview_anchor.log"), "\n".join(log_lines))
	return json_ok and review_ok and log_ok


func _write_text(path: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size() > 0


func _assert_result(name: String, condition: bool, detail: String = "") -> void:
	_tests += 1
	if condition:
		_passes += 1
		print("PASS %s%s" % [name, " | " + detail if not detail.is_empty() else ""])
	else:
		_failures += 1
		printerr("FAIL %s%s" % [name, " | " + detail if not detail.is_empty() else ""])
	_results.append({"name": name, "passed": condition, "detail": detail})

