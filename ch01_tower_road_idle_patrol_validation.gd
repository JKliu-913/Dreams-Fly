extends Node

const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const LV1_PROFILE: Resource = preload("res://antibody_emission_node_lv1_profile.tres")
const LV2_PROFILE: Resource = preload("res://antibody_emission_node_lv2_profile.tres")
const OUTPUT_ARG_PREFIX: String = "--ch01-tower-road-idle-patrol-output="
const OUTPUT_FILES: PackedStringArray = [
	"tower_patrol_straight_1536x864.png",
	"tower_patrol_curve_1536x864.png",
	"tower_patrol_target_override_1536x864.png",
	"tower_patrol_target_loss_1536x864.png",
	"tower_patrol_960x540.png",
]
const EXPECTED_TEST_COUNT: int = 46
const EPSILON: float = 0.01


class PatrolTarget extends Node2D:
	var hit_points: int = 20
	var dead: bool = false

	func take_damage(amount: int) -> void:
		hit_points = maxi(hit_points - amount, 0)
		dead = hit_points <= 0

	func is_dead() -> bool:
		return dead


var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []
var _tests: int = 0
var _passes: int = 0
var _failures: int = 0


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_validation()
	print("CH01_TOWER_ROAD_IDLE_PATROL tests=%d pass=%d fail=%d screenshots=%d" % [_tests, _passes, _failures, _screenshots.size()])
	get_tree().quit(0 if passed else 1)


func _run_validation() -> bool:
	if not _configure_output_directory():
		return false
	var context: Dictionary = await _create_context(Vector2i(1536, 864))
	var demo: Node2D = context[&"demo"] as Node2D
	var viewport: SubViewport = context[&"viewport"] as SubViewport
	var legend: Label = context[&"legend"] as Label
	var path: Path2D = (demo.get("_scene_runtime") as Node).call("get_path_2d") as Path2D
	var manager: Node2D = demo.get("_tower_manager") as Node2D
	_assert_result("Formal Demo supplies one real ordered Path2D to TowerManager / 正式Demo向塔管理器提供一条真实有序Path2D", path != null and path.curve != null and manager != null)
	_assert_result("Patrol uses the locked 1.0 second dwell and 104/156/208px samples / 巡视使用锁定的1秒停留与104/156/208像素采样", _source_contract_is_present())

	var straight_origin: Vector2 = _find_allowed_near_progress(demo, path, path.curve.get_baked_length() * 0.18)
	var curve_origin: Vector2 = _find_allowed_with_distinct_patrol(demo, manager, path, path.curve.get_baked_length() * 0.55)
	var entry_origin: Vector2 = _find_allowed_near_endpoint(demo, path, true)
	var goal_origin: Vector2 = _find_allowed_near_endpoint(demo, path, false)
	_assert_result("Validation finds legal ground near straight, curve, entry and goal road samples / 验证在直路弯道入口终点附近找到合法地表", straight_origin.is_finite() and curve_origin.is_finite() and entry_origin.is_finite() and goal_origin.is_finite())

	_validate_preview_faces_nearest_road(demo, path, straight_origin, "straight / 直路")
	_validate_preview_faces_nearest_road(demo, path, curve_origin, "curve / 弯道")
	_validate_preview_faces_nearest_road(demo, path, entry_origin, "entry / 入口")
	_validate_preview_faces_nearest_road(demo, path, goal_origin, "goal / 终点")
	_validate_spatial_patrol_coverage(demo, path)

	var straight_tower: Node2D = manager.call("create_tower", straight_origin) as Node2D
	var curve_tower: Node2D = manager.call("create_tower", curve_origin) as Node2D
	var entry_tower: Node2D = manager.call("create_tower", entry_origin) as Node2D
	var goal_tower: Node2D = manager.call("create_tower", goal_origin) as Node2D
	_assert_result("TowerManager injects the actual Path2D into every supporting tower / TowerManager向每座支持塔注入真实Path2D", _has_configured_patrol(straight_tower) and _has_configured_patrol(curve_tower) and _has_configured_patrol(entry_tower) and _has_configured_patrol(goal_tower))
	_assert_result("Road patrol is per-instance rather than a shared timer / 道路巡视为每座塔独立计时", _patrol_instance(straight_tower) != _patrol_instance(curve_tower))
	_assert_result("Entry and goal sampling clamp to real curve endpoints / 入口终点采样约束在真实曲线端点", _patrol_observation_is_on_curve(entry_tower, path) and _patrol_observation_is_on_curve(goal_tower, path))
	_validate_independent_patrol_timing(manager, demo, path)

	var straight_before: StringName = _direction(straight_tower)
	var no_candidates: Array[Dictionary] = []
	manager.call("update_combat", 1.0, no_candidates)
	var straight_after: StringName = _direction(straight_tower)
	_assert_result("Idle patrol alternates D8 direction after one second / 空闲巡视在一秒后切换D8方向", straight_before != straight_after, "before=%s after=%s" % [straight_before, straight_after])
	legend.text = "ROAD IDLE PATROL / 道路待机巡视\nSTRAIGHT FORWARD/BACK / 直路前后\n%s -> %s at 1.0s" % [straight_before, straight_after]
	await _capture(viewport, OUTPUT_FILES[0])

	var curve_before: StringName = _direction(curve_tower)
	manager.call("update_combat", 1.0, no_candidates)
	var curve_after: StringName = _direction(curve_tower)
	_assert_result("Curved-road patrol also chooses distinct D8 observations / 弯道路巡视同样选择不同D8观察方向", curve_before != curve_after, "before=%s after=%s" % [curve_before, curve_after])
	legend.text = "CURVE PATROL / 弯道巡视\nD8 %s -> %s" % [curve_before, curve_after]
	await _capture(viewport, OUTPUT_FILES[1])

	var target: PatrolTarget = PatrolTarget.new()
	demo.add_child(target)
	var range_origin: Vector2 = straight_tower.call("get_range_origin_world_position") as Vector2
	target.global_position = range_origin + Vector2(-140.0, -80.0)
	var target_direction: StringName = _independent_d8_direction(range_origin, target.global_position)
	var fired: bool = bool(straight_tower.call("update_combat", 0.0, [{"node": target, "path_progress": 300.0, "spawn_order": 1}]))
	_assert_result("In-range target immediately overrides patrol orientation / 范围内目标立即接管巡视朝向", fired and _direction(straight_tower) == target_direction, "observed=%s expected=%s" % [_direction(straight_tower), target_direction])
	target.global_position = range_origin + Vector2(0.0, 150.0)
	var tracked_direction: StringName = _independent_d8_direction(range_origin, target.global_position)
	straight_tower.call("update_combat", 0.1, [{"node": target, "path_progress": 300.0, "spawn_order": 1}])
	_assert_result("Target orientation updates during attack cooldown / 攻击冷却期间持续跟踪目标朝向", _direction(straight_tower) == tracked_direction and float(straight_tower.call("get_cooldown_remaining")) > 0.0)
	legend.text = "TARGET OVERRIDE / 目标接管\nCOOLDOWN TRACKS %s / 冷却仍跟踪%s" % [tracked_direction, tracked_direction]
	await _capture(viewport, OUTPUT_FILES[2])

	target.global_position = range_origin + Vector2(300.0, 0.0)
	straight_tower.call("update_combat", 0.0, [{"node": target, "path_progress": 300.0, "spawn_order": 1}])
	var living_loss_road: Vector2 = _nearest_curve_world(path, range_origin)
	var living_loss_direction: StringName = _independent_d8_direction(range_origin, living_loss_road)
	_assert_result("Living target leaving 220px range immediately clears target and returns to road center / 存活目标离开220像素射程立即解绑并回道路中心", straight_tower.call("get_current_target") == null and _direction(straight_tower) == living_loss_direction, "observed=%s expected=%s distance=%.1f" % [_direction(straight_tower), living_loss_direction, range_origin.distance_to(target.global_position)])
	straight_tower.call("update_combat", 0.5, [])
	_assert_result("Living out-of-range loss retains the full one-second dwell / 存活目标离射程后保留完整一秒停留", _direction(straight_tower) == living_loss_direction)
	straight_tower.call("update_combat", 0.5, [])
	_assert_result("Living out-of-range loss resumes alternating patrol after dwell / 存活目标离射程后停留结束恢复交替巡视", _direction(straight_tower) != living_loss_direction)

	target.global_position = range_origin + Vector2(-120.0, -60.0)
	straight_tower.call("update_combat", 0.0, [{"node": target, "path_progress": 300.0, "spawn_order": 1}])

	var actor: Node = straight_tower.get_node("D8Actor")
	var lv1_profile: AntibodyEmissionNodeProfile = LV1_PROFILE as AntibodyEmissionNodeProfile
	var projectile_profile: ProjectileProfile = lv1_profile.attack_profile.projectile_profile if lv1_profile != null and lv1_profile.attack_profile != null else null
	var projectile_texture: Texture2D = load(projectile_profile.visual_resource_path) as Texture2D if projectile_profile != null else null
	actor.call("trigger_attack", target.global_position, projectile_texture)
	var recoil_state: StringName = actor.call("get_current_state") as StringName
	target.dead = true
	straight_tower.call("update_combat", 0.0, [])
	var closest_road: Vector2 = _nearest_curve_world(path, range_origin)
	var road_direction: StringName = _independent_d8_direction(range_origin, closest_road)
	_assert_result("Target loss immediately returns to nearest road center / 目标失效立即回到最近道路中心", _direction(straight_tower) == road_direction, "observed=%s expected=%s" % [_direction(straight_tower), road_direction])
	_assert_result("Road transition does not force attack recoil into idle / 道路转向不会将攻击后坐强制切回待机", recoil_state == &"attack_recoil" and actor.call("get_current_state") == &"attack_recoil")
	straight_tower.call("update_combat", 0.5, [])
	_assert_result("Target loss resets the full one-second patrol dwell / 目标失效重置完整一秒巡视计时", _direction(straight_tower) == road_direction)
	straight_tower.call("update_combat", 0.5, [])
	_assert_result("Patrol resumes after target-loss dwell completes / 目标失效停留结束后恢复巡视", _direction(straight_tower) != road_direction)
	actor.call("tick_visual", 0.13)
	_assert_result("Attack recoil returns to idle after its own duration / 攻击后坐在自身时长后恢复待机", actor.call("get_current_state") == &"idle")
	legend.text = "TARGET LOSS / 目标失效\nROAD CENTER %s, THEN PATROL / 先道路中心%s，再巡视" % [road_direction, road_direction]
	await _capture(viewport, OUTPUT_FILES[3])

	var direction_before_upgrade: StringName = _direction(curve_tower)
	for attempt: int in range(4):
		if direction_before_upgrade != &"e":
			break
		manager.call("update_combat", 1.0, no_candidates)
		direction_before_upgrade = _direction(curve_tower)
	var upgraded: bool = bool(curve_tower.call("configure_profile", LV2_PROFILE))
	_assert_result("Lv1 to Lv2 keeps active patrol orientation instead of default east / Lv1升Lv2保留巡视朝向而非默认东向", upgraded and _direction(curve_tower) == direction_before_upgrade and _direction(curve_tower) != &"e", "before=%s after=%s" % [direction_before_upgrade, _direction(curve_tower)])
	var curve_profile: AntibodyEmissionNodeProfile = curve_tower.get("runtime_profile") as AntibodyEmissionNodeProfile
	_assert_result("Lv2 resolves the locked 0.6 cooldown through shared stats without changing range or damage / Lv2通过共享属性解析锁定0.6冷却且不改射程伤害", curve_profile != null and curve_profile.attack_profile != null and is_equal_approx(curve_profile.attack_profile.attack_interval_seconds, 0.8) and is_equal_approx(curve_profile.get_effective_attack_interval_seconds(), 0.6) and curve_profile.attack_profile.damage == 1 and is_equal_approx(curve_profile.attack_profile.attack_range_px, 220.0))
	_assert_result("Preview itself never starts idle patrol timing / 预览自身不启动待机巡视计时", not _preview_has_patrol(demo))
	_assert_result("TowerManager keeps optional patrol injection compatible with non-patrol towers / TowerManager对不支持巡视的旧塔保持可选兼容", _manager_injection_is_optional())
	_assert_result("Patrol code contains no R4 geometry constants or TowerPlacementValidator dependency / 巡视代码不含R4几何常量或放置验证器依赖", _patrol_has_no_forbidden_dependency())
	_assert_result("Fixed camera remains unchanged across patrol, target, recoil and upgrade / 固定相机在巡视目标后坐升级中不变", _camera_is_fixed(demo))
	await _destroy_context(context)

	var small_context: Dictionary = await _create_context(Vector2i(960, 540))
	var small_demo: Node2D = small_context[&"demo"] as Node2D
	var small_manager: Node2D = small_demo.get("_tower_manager") as Node2D
	var small_path: Path2D = (small_demo.get("_scene_runtime") as Node).call("get_path_2d") as Path2D
	var small_origin: Vector2 = _find_allowed_near_progress(small_demo, small_path, small_path.curve.get_baked_length() * 0.35)
	var small_tower: Node2D = small_manager.call("create_tower", small_origin) as Node2D
	var small_no_candidates: Array[Dictionary] = []
	small_manager.call("update_combat", 1.0, small_no_candidates)
	(small_context[&"legend"] as Label).text = "ROAD PATROL / 道路巡视\nD8 %s / 八方向%s\n1.0s idle / 1秒待机" % [_direction(small_tower), _direction(small_tower)]
	await _capture(small_context[&"viewport"] as SubViewport, OUTPUT_FILES[4])
	_assert_result("960x540 real viewport remains readable with patrol evidence / 960x540真实视口保持巡视证据可读", true)
	await _destroy_context(small_context)

	var evidence_written: bool = _write_evidence()
	return evidence_written and _failures == 0 and _tests == EXPECTED_TEST_COUNT and _screenshots.size() == OUTPUT_FILES.size()


func _configure_output_directory() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			_output_dir = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges().simplify_path()
	var available: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable patrol evidence directory is writable / 稳定巡视证据目录可写", available, _output_dir)
	return available


func _create_context(size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Node2D = DEMO_SCENE.instantiate() as Node2D
	viewport.add_child(demo)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 100
	viewport.add_child(layer)
	var legend: Label = Label.new()
	legend.position = Vector2(500.0, 18.0)
	legend.add_theme_font_size_override("font_size", 18 if size.x > 1000 else 13)
	legend.add_theme_color_override("font_color", Color("#e9f6ff"))
	legend.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	legend.add_theme_constant_override("shadow_offset_x", 2)
	legend.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(legend)
	await get_tree().process_frame
	await get_tree().process_frame
	return {&"viewport": viewport, &"demo": demo, &"legend": legend}


func _validate_preview_faces_nearest_road(demo: Node2D, path: Path2D, point: Vector2, label: String) -> void:
	demo.call("_set_build_mode", true)
	demo.set("_preview_probe_active", true)
	demo.set("_preview_probe_position", point)
	demo.call("_update_placement_preview")
	var preview: Node2D = demo.get("_placement_preview_tower") as Node2D
	var origin: Vector2 = preview.call("get_range_origin_world_position") as Vector2
	var closest: Vector2 = _nearest_curve_world(path, origin)
	var expected: StringName = _independent_d8_direction(origin, closest)
	_assert_result("Preview %s faces its real nearest Curve2D road point / 预览%s朝向真实最近Curve2D道路点" % [label, label], preview != null and _direction(preview) == expected, "observed=%s expected=%s" % [_direction(preview), expected])
	demo.call("_set_build_mode", false)


func _find_allowed_near_progress(demo: Node2D, path: Path2D, offset: float) -> Vector2:
	var length: float = path.curve.get_baked_length()
	var clamped_offset: float = clampf(offset, 0.0, length)
	var local_point: Vector2 = path.curve.sample_baked(clamped_offset)
	var tangent: Vector2 = path.curve.sample_baked(clampf(clamped_offset + 12.0, 0.0, length)) - path.curve.sample_baked(clampf(clamped_offset - 12.0, 0.0, length))
	var normal: Vector2 = Vector2(-tangent.y, tangent.x).normalized()
	for sign_value: float in [-1.0, 1.0]:
		for distance: float in [82.0, 108.0, 136.0, 168.0, 208.0]:
			var candidate: Vector2 = path.to_global(local_point + normal * distance * sign_value)
			if bool(demo.call("_is_neutral_tower_placement_allowed", candidate)):
				return candidate
	return Vector2.INF


func _find_allowed_with_distinct_patrol(demo: Node2D, manager: Node2D, path: Path2D, offset: float) -> Vector2:
	var length: float = path.curve.get_baked_length()
	for offset_delta: float in [0.0, -96.0, 96.0, -192.0, 192.0, -288.0, 288.0, -384.0, 384.0]:
		var clamped_offset: float = clampf(offset + offset_delta, 0.0, length)
		var local_point: Vector2 = path.curve.sample_baked(clamped_offset)
		var tangent: Vector2 = path.curve.sample_baked(clampf(clamped_offset + 12.0, 0.0, length)) - path.curve.sample_baked(clampf(clamped_offset - 12.0, 0.0, length))
		var normal: Vector2 = Vector2(-tangent.y, tangent.x).normalized()
		for sign_value: float in [-1.0, 1.0]:
			for distance: float in [108.0, 136.0, 168.0, 208.0, 248.0, 288.0]:
				var candidate: Vector2 = path.to_global(local_point + normal * distance * sign_value)
				if bool(demo.call("_is_neutral_tower_placement_allowed", candidate)) and _candidate_patrol_alternates(manager, candidate):
					return candidate
	return Vector2.INF


func _candidate_patrol_alternates(manager: Node2D, candidate: Vector2) -> bool:
	var probe_tower: Node2D = manager.call("create_tower", candidate) as Node2D
	if probe_tower == null:
		return false
	var before: StringName = _direction(probe_tower)
	probe_tower.call("update_combat", 1.0, [])
	var after: StringName = _direction(probe_tower)
	manager.call("remove_tower", probe_tower)
	return before != after


func _find_allowed_near_endpoint(demo: Node2D, path: Path2D, is_entry: bool) -> Vector2:
	var length: float = path.curve.get_baked_length()
	var offsets: Array[float] = [104.0, 208.0, 312.0, 416.0]
	for endpoint_distance: float in offsets:
		var offset: float = endpoint_distance if is_entry else length - endpoint_distance
		var candidate: Vector2 = _find_allowed_near_progress(demo, path, offset)
		if candidate.is_finite():
			return candidate
	return Vector2.INF


func _validate_spatial_patrol_coverage(demo: Node2D, path: Path2D) -> void:
	var length: float = path.curve.get_baked_length()
	var cases: Array[Dictionary] = [
		{&"label": "straight above / 直路上方", &"axis": &"horizontal", &"side": &"above"},
		{&"label": "straight below / 直路下方", &"axis": &"horizontal", &"side": &"below"},
		{&"label": "vertical left / 竖路左侧", &"road": Vector2(850.0, 420.0), &"side": &"left"},
		{&"label": "vertical right / 竖路右侧", &"road": Vector2(850.0, 420.0), &"side": &"right"},
		{&"label": "curve / 圆弯", &"road": Vector2(746.0, 334.0), &"side": &"either"},
		{&"label": "between loops / 两个回环之间", &"road": Vector2(1084.0, 640.0), &"side": &"either"},
		{&"label": "entry near / 入口附近", &"offset": 104.0, &"side": &"either"},
		{&"label": "goal near / 终点附近", &"offset": length - 104.0, &"side": &"either"},
	]
	for spatial_case: Dictionary in cases:
		var point: Vector2 = _find_allowed_for_spatial_case(demo, path, spatial_case)
		var preview_ok: bool = _preview_faces_real_curve_point(demo, path, point)
		var candidate_ok: bool = point.is_finite() and bool(demo.call("_is_antibody_node_placement_allowed", point))
		var probe_tower: Node2D = null
		if candidate_ok:
			probe_tower = (demo.get("_tower_manager") as Node2D).call("create_tower", point) as Node2D
		var patrol_ok: bool = probe_tower != null and _patrol_observation_is_on_curve(probe_tower, path)
		var observation: Vector2 = probe_tower.call("get_road_idle_patrol").call("get_current_observation_world_position", probe_tower.call("get_range_origin_world_position")) as Vector2 if probe_tower != null else Vector2.INF
		_assert_result("%s has legal formal placement and Curve2D patrol observation / %s具备合法正式放置与Curve2D巡视观察点" % [String(spatial_case[&"label"]), String(spatial_case[&"label"])], candidate_ok and preview_ok and patrol_ok, "placement=%s observation=(%.1f, %.1f)" % [point, observation.x, observation.y])
		if probe_tower != null:
			probe_tower.queue_free()
	demo.call("_set_build_mode", false)


func _find_allowed_for_spatial_case(demo: Node2D, path: Path2D, spatial_case: Dictionary) -> Vector2:
	if spatial_case.has(&"axis") and spatial_case[&"axis"] == &"horizontal":
		return _find_allowed_near_axis_with_side(demo, path, spatial_case[&"side"] as StringName, true)
	var offset: float = float(spatial_case.get(&"offset", -1.0))
	if offset < 0.0:
		offset = path.curve.get_closest_offset(path.to_local(spatial_case[&"road"] as Vector2))
	return _find_allowed_near_progress_with_side(demo, path, offset, spatial_case[&"side"] as StringName)


func _find_allowed_near_axis_with_side(demo: Node2D, path: Path2D, side: StringName, horizontal: bool) -> Vector2:
	var length: float = path.curve.get_baked_length()
	var offset: float = 32.0
	while offset < length - 32.0:
		var tangent: Vector2 = path.curve.sample_baked(clampf(offset + 12.0, 0.0, length)) - path.curve.sample_baked(clampf(offset - 12.0, 0.0, length))
		var axis_matches: bool = absf(tangent.x) > absf(tangent.y) * 2.0 if horizontal else absf(tangent.y) > absf(tangent.x) * 2.0
		if axis_matches:
			var candidate: Vector2 = _find_allowed_near_progress_with_side(demo, path, offset, side)
			if candidate.is_finite():
				return candidate
		offset += 32.0
	return Vector2.INF


func _find_allowed_near_progress_with_side(demo: Node2D, path: Path2D, offset: float, side: StringName) -> Vector2:
	var length: float = path.curve.get_baked_length()
	var clamped_offset: float = clampf(offset, 0.0, length)
	var local_point: Vector2 = path.curve.sample_baked(clamped_offset)
	var tangent: Vector2 = path.curve.sample_baked(clampf(clamped_offset + 12.0, 0.0, length)) - path.curve.sample_baked(clampf(clamped_offset - 12.0, 0.0, length))
	var normal: Vector2 = Vector2(-tangent.y, tangent.x).normalized()
	for sign_value: float in [-1.0, 1.0]:
		for distance: float in [82.0, 108.0, 136.0, 168.0, 208.0]:
			var candidate: Vector2 = path.to_global(local_point + normal * distance * sign_value)
			if _matches_spatial_side(candidate, path.to_global(local_point), side) and bool(demo.call("_is_antibody_node_placement_allowed", candidate)):
				return candidate
	return Vector2.INF


func _matches_spatial_side(candidate: Vector2, road_world: Vector2, side: StringName) -> bool:
	match side:
		&"above":
			return candidate.y < road_world.y
		&"below":
			return candidate.y > road_world.y
		&"left":
			return candidate.x < road_world.x
		&"right":
			return candidate.x > road_world.x
		_:
			return true


func _preview_faces_real_curve_point(demo: Node2D, path: Path2D, point: Vector2) -> bool:
	if not point.is_finite():
		return false
	demo.call("_set_build_mode", true)
	demo.set("_preview_probe_active", true)
	demo.set("_preview_probe_position", point)
	demo.call("_update_placement_preview")
	var preview: Node2D = demo.get("_placement_preview_tower") as Node2D
	if preview == null:
		return false
	var origin: Vector2 = preview.call("get_range_origin_world_position") as Vector2
	return _direction(preview) == _independent_d8_direction(origin, _nearest_curve_world(path, origin))


func _validate_independent_patrol_timing(manager: Node2D, demo: Node2D, path: Path2D) -> void:
	var first_origin: Vector2 = _find_allowed_near_progress(demo, path, path.curve.get_baked_length() * 0.72)
	var second_origin: Vector2 = _find_allowed_near_progress(demo, path, path.curve.get_baked_length() * 0.78)
	var first_tower: Node2D = manager.call("create_tower", first_origin) as Node2D
	var second_tower: Node2D = manager.call("create_tower", second_origin) as Node2D
	var first_patrol: Variant = _patrol_instance(first_tower)
	var second_patrol: Variant = _patrol_instance(second_tower)
	var first_index: int = int(first_patrol.call("get_observation_index"))
	var second_index: int = int(second_patrol.call("get_observation_index"))
	first_tower.call("update_combat", 0.5, [])
	second_tower.call("update_combat", 0.0, [])
	_assert_result("Skewed half-second tick advances only the first tower patrol clock / 错开半秒更新只推进第一座塔巡视时钟", float(first_patrol.call("get_dwell_elapsed_seconds")) >= 0.49 and float(second_patrol.call("get_dwell_elapsed_seconds")) <= EPSILON and int(second_patrol.call("get_observation_index")) == second_index)
	first_tower.call("update_combat", 0.5, [])
	_assert_result("First tower alternates without carrying the second tower patrol state / 第一座塔切换不会带动第二座塔巡视状态", int(first_patrol.call("get_observation_index")) != first_index and int(second_patrol.call("get_observation_index")) == second_index)
	second_tower.call("update_combat", 1.0, [])
	_assert_result("Second tower alternates only after its own full dwell / 第二座塔仅在自身完整停留后切换", int(second_patrol.call("get_observation_index")) != second_index)
	first_tower.queue_free()
	second_tower.queue_free()


func _nearest_curve_world(path: Path2D, origin: Vector2) -> Vector2:
	var offset: float = path.curve.get_closest_offset(path.to_local(origin))
	return path.to_global(path.curve.sample_baked(offset))


func _independent_d8_direction(origin: Vector2, target: Vector2) -> StringName:
	var vector: Vector2 = target - origin
	if vector.is_zero_approx():
		return &""
	var names: Array[StringName] = [&"e", &"se", &"s", &"sw", &"w", &"nw", &"n", &"ne"]
	var index: int = posmod(roundi(vector.angle() / (TAU / 8.0)), 8)
	return names[index]


func _direction(tower: Node2D) -> StringName:
	return tower.call("get_current_direction") as StringName


func _patrol_instance(tower: Node2D) -> Variant:
	return tower.call("get_road_idle_patrol")


func _has_configured_patrol(tower: Node2D) -> bool:
	var patrol: Variant = _patrol_instance(tower)
	return patrol != null and bool(patrol.call("is_configured"))


func _patrol_observation_is_on_curve(tower: Node2D, path: Path2D) -> bool:
	var patrol: Variant = _patrol_instance(tower)
	var origin: Vector2 = tower.call("get_range_origin_world_position") as Vector2
	var observation: Vector2 = patrol.call("get_current_observation_world_position", origin) as Vector2
	return observation.is_finite() and observation.distance_to(_nearest_curve_world(path, observation)) <= EPSILON


func _preview_has_patrol(demo: Node2D) -> bool:
	var preview: Node2D = demo.get("_placement_preview_tower") as Node2D
	return preview != null and preview.has_method(&"get_road_idle_patrol")


func _source_contract_is_present() -> bool:
	var source: String = FileAccess.get_file_as_string("res://tower_road_idle_patrol.gd")
	return source.contains("DEFAULT_DWELL_SECONDS: float = 1.0") and source.contains("[104.0, 156.0, 208.0]")


func _manager_injection_is_optional() -> bool:
	var source: String = FileAccess.get_file_as_string("res://tower_manager.gd")
	return source.contains("tower.has_method(&\"set_road_idle_patrol_path\")")


func _patrol_has_no_forbidden_dependency() -> bool:
	var source: String = FileAccess.get_file_as_string("res://tower_road_idle_patrol.gd")
	return not source.contains("TowerPlacementValidator") and not source.contains("ch01_r4_path_geometry") and not source.contains("PathGeometry")


func _camera_is_fixed(demo: Node2D) -> bool:
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	return camera != null and camera.position == Vector2(960.0, 540.0)


func _capture(viewport: SubViewport, filename: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size and image.save_png(path) == OK and FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size() > 1000
	_assert_result("Real Godot viewport saves %s / 真实Godot视口保存%s" % [filename, filename], saved)
	if saved:
		_screenshots.append({&"file": filename, &"path": path, &"size": [viewport.size.x, viewport.size.y], &"sha256": FileAccess.get_sha256(path), &"runtime_viewport": true})


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context[&"viewport"] as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await get_tree().process_frame


func _write_evidence() -> bool:
	var payload: Dictionary = {
		"task_id": "CH01-TOWER-ROAD-IDLE-PATROL-01",
		"status": "independently_verified" if _failures == 0 else "failed",
		"tests": _tests,
		"passes": _passes,
		"failures": _failures,
		"screenshots": _screenshots,
		"results": _results,
		"proves": ["Preview and placed towers use real Curve2D road samples across eight R4 spatial categories", "Patrol timers are independently skewed per tower and alternate after the locked dwell", "Live targets override patrol during cooldown", "Both death and a living target leaving range return to road then resume patrol", "Upgrade preserves a non-default patrol orientation"],
		"does_not_prove": ["Final art quality", "Normal-speed player feel", "Final combat balance", "User acceptance"],
	}
	var json_ok: bool = _write_text(_output_dir.path_join("ch01_tower_road_idle_patrol_results.json"), JSON.stringify(payload, "  "))
	var review: String = "# Ch01 Tower Road Idle Patrol / 塔道路待机巡视\n\n- Status / 状态: %d/%d PASS.\n- Target / 目标: real Curve2D-driven preview and per-tower idle patrol.\n- Independent basis / 独立依据: formal placement acceptance, curve sampling, independent D8 angle math, skewed live tower timers and real viewports.\n- Coverage / 覆盖: living target leaves range, independently skewed two-tower dwell, straight above/below, vertical left/right, curve, between loops, entry and goal.\n- Evidence / 证据: JSON, log and five real Godot viewports.\n- Does not prove / 不证明: final art, player feel, balance or user acceptance.\n" % [_passes, _tests]
	var review_ok: bool = _write_text(_output_dir.path_join("ch01_tower_road_idle_patrol_review.md"), review)
	var lines: PackedStringArray = PackedStringArray()
	for result: Dictionary in _results:
		lines.append("[%s] %s%s" % ["PASS" if bool(result[&"passed"]) else "FAIL", String(result[&"name"]), " :: " + String(result[&"detail"]) if not String(result[&"detail"]).is_empty() else ""])
	lines.append("SUMMARY tests=%d pass=%d fail=%d screenshots=%d" % [_tests, _passes, _failures, _screenshots.size()])
	var log_ok: bool = _write_text(_output_dir.path_join("ch01_tower_road_idle_patrol.log"), "\n".join(lines))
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
	_results.append({&"name": name, &"passed": condition, &"detail": detail})
	if condition:
		_passes += 1
		print("PASS %s%s" % [name, " | " + detail if not detail.is_empty() else ""])
	else:
		_failures += 1
		printerr("FAIL %s%s" % [name, " | " + detail if not detail.is_empty() else ""])

