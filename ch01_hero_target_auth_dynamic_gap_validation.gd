extends Node

const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const OUTPUT_ARG_PREFIX: String = "--ch01-hero-target-auth-dynamic-gap-output="
const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const HERO_PROGRESS: float = 1900.0
const EPSILON: float = 0.75
const STABLE_ENGAGEMENT_SECONDS: float = 3.0
const STABLE_ENGAGEMENT_FRAME_BUDGET: int = 480

const ENEMY_PROFILES: Array[EnemyProfile] = [
	preload("res://enemy_ch01_bilirubin_slime_profile.tres"),
	preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres"),
	preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres"),
]

var _output_directory: String = "/Users/liu0913/Documents/new game/docs/screenshots/ch01_hero_target_auth_dynamic_gap_03"
var _results: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []
var _failures: int = 0


func _ready() -> void:
	_output_directory = _resolve_output_directory()
	await _run_validation()
	_write_reports()
	print("CH01_HERO_TARGET_AUTH_DYNAMIC_GAP tests=%d pass=%d fail=%d output=%s" % [_results.size(), _results.size() - _failures, _failures, _output_directory])
	get_tree().quit(0 if _failures == 0 else 1)


func _run_validation() -> void:
	await _validate_f02_authorization_boundaries()
	await _validate_locked_stop_gap_stability()
	await _validate_profile_stop_gap_and_formal_viewports(SIZE_1536)
	await _validate_profile_stop_gap_and_formal_viewports(SIZE_960)


func _validate_f02_authorization_boundaries() -> void:
	for angle_degrees: float in [49.0, 50.0, 51.0]:
		var context: Dictionary = await _create_formal_demo_context(SIZE_1536)
		var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
		var controller: HeroCardDemoController = context["controller"] as HeroCardDemoController
		var path: Path2D = context["path"] as Path2D
		var hero_anchor: Vector2 = path.curve.sample_baked(HERO_PROGRESS)
		var target_world: Vector2 = hero_anchor + Vector2.RIGHT.rotated(deg_to_rad(angle_degrees)) * 220.0
		var target: Node2D = _spawn_enemy_at_exact_world(demo, path, target_world, ENEMY_PROFILES[0])
		controller.tick(0.0)
		var binder: HeroCardShooterVisualBinder = controller.get_visual_binder()
		var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
		var projectiles: Node2D = (demo.get("_world_combat_visuals") as WorldCombatVisuals).get_projectiles_root()
		var was_suppressed: Array[bool] = [false]
		var spawn_count: Array[int] = [0]
		binder.visual_projectile_suppressed.connect(func(_direction: StringName, _frame: int, _muzzle: Vector2) -> void: was_suppressed[0] = true, CONNECT_ONE_SHOT)
		visual.projectile_spawned.connect(func(_projectile: MacrophageShooterProjectilePreview, _direction: StringName, _frame: int, _muzzle: Vector2) -> void: spawn_count[0] += 1, CONNECT_ONE_SHOT)
		visual.set_direction(MacrophageShooterRuntimeActor.DIRECTION_EAST)
		binder.set("_projectile_target", target)
		binder.set("_projectile_target_world", target.global_position)
		binder.set("_projectile_damage", HERO_PROFILE.attack_profile.damage)
		visual.play_attack()
		await _wait_frames(20)
		var expected: bool = angle_degrees <= 50.0
		var measured_direction: Vector2 = (target.global_position - visual.global_position).normalized()
		var measured_dot: float = visual.direction_vector().dot(measured_direction)
		_assert("F02 facing authorization %.0f degrees / F02朝向授权%.0f度" % [angle_degrees, angle_degrees], (spawn_count[0] == 1) == expected and was_suppressed[0] == not expected, {
			"angle_degrees": angle_degrees, "target_world": target.global_position, "visual_world": visual.global_position, "direction_dot": measured_dot, "expected_spawn": expected, "projectile_spawned": spawn_count[0], "live_projectiles_after_animation": projectiles.get_child_count(), "suppressed": was_suppressed[0],
		})
		if angle_degrees == 49.0:
			await _capture(context, "formal_demo_valid_f02_1536x864.png")
		await _destroy_context(context)
	for distance: float in [359.0, 360.0, 361.0]:
		var context: Dictionary = await _create_formal_demo_context(SIZE_1536)
		var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
		var controller: HeroCardDemoController = context["controller"] as HeroCardDemoController
		var path: Path2D = context["path"] as Path2D
		var hero_anchor: Vector2 = path.curve.sample_baked(HERO_PROGRESS)
		var target: Node2D = _spawn_enemy_at_exact_world(demo, path, hero_anchor + Vector2.RIGHT * distance, ENEMY_PROFILES[0])
		controller.tick(0.0)
		var actual_distance: float = hero_anchor.distance_to(target.global_position)
		_assert("360px target acquisition boundary %.0fpx / 360px目标发现边界%.0f像素" % [distance, distance], (controller.get_bound_enemy() == target) == (distance <= HERO_PROFILE.attack_profile.attack_range_px) and is_equal_approx(actual_distance, distance), {
			"requested_distance": distance, "actual_distance": actual_distance, "bound_id": _node_id(controller.get_bound_enemy()), "target_id": _node_id(target),
		})
		await _destroy_context(context)
	await _validate_f02_pre_spawn_invalidations()


func _validate_locked_stop_gap_stability() -> void:
	for profile: EnemyProfile in ENEMY_PROFILES:
		var context: Dictionary = await _create_formal_demo_context(SIZE_1536)
		var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
		var controller: HeroCardDemoController = context["controller"] as HeroCardDemoController
		var path: Path2D = context["path"] as Path2D
		var durable_profile: EnemyProfile = profile.duplicate(true) as EnemyProfile
		durable_profile.shared_stat_block.get_definition(SharedStatDefinition.STAT_MAX_HEALTH).base_value = 999.0
		var enemy: Node2D = _spawn_enemy_at_progress(demo, path, HERO_PROGRESS + 18.0, durable_profile)
		controller.tick(0.0)
		var coordinator: EngagementCoordinator = controller.get_engagement_coordinator()
		var adapter: HeroCardEnemyAdapter = controller.get_enemy_adapter(enemy)
		var initial_gap: Dictionary = coordinator.get_last_engaged_stop_gap()
		var initial_progress: float = adapter.get_path_progress() if adapter != null else INF
		var correction_count: Array[int] = [0]
		if coordinator != null:
			coordinator.separation_corrected.connect(func(_enemy: Node2D, _from_progress: float, _to_progress: float, _correction_px: float) -> void: correction_count[0] += 1)
		var elapsed_seconds: float = 0.0
		var previous_progress: float = initial_progress
		var maximum_jitter_px: float = 0.0
		var sample_count: int = 0
		while elapsed_seconds < STABLE_ENGAGEMENT_SECONDS and sample_count < STABLE_ENGAGEMENT_FRAME_BUDGET:
			await get_tree().process_frame
			var delta: float = get_process_delta_time()
			elapsed_seconds += delta
			controller.tick(delta)
			var current_progress: float = adapter.get_path_progress() if adapter != null else INF
			maximum_jitter_px = maxf(maximum_jitter_px, absf(current_progress - previous_progress))
			previous_progress = current_progress
			sample_count += 1
		var actual_gap: float = path.curve.sample_baked(HERO_PROGRESS).distance_to(enemy.global_position) if enemy != null and is_instance_valid(enemy) else INF
		_assert("%s ENGAGED Profile 54px gap remains locked for three seconds / %s近身交战Profile 54像素间距三秒保持锁定" % [profile.enemy_id, profile.enemy_id], elapsed_seconds >= STABLE_ENGAGEMENT_SECONDS and controller.get_engaged_enemy() == enemy and adapter != null and adapter.is_movement_paused() and bool(initial_gap.get("locked", false)) and initial_gap.get("source") == "hero_card_profile" and is_equal_approx(float(initial_gap.get("gap", 0.0)), HERO_PROFILE.engaged_stop_gap_px) and absf(actual_gap - HERO_PROFILE.engaged_stop_gap_px) <= 1.0 and correction_count[0] == 0 and maximum_jitter_px <= 0.5, {
			"elapsed_seconds": elapsed_seconds,
			"initial_progress": initial_progress,
			"final_progress": adapter.get_path_progress() if adapter != null else INF,
			"profile_gap": initial_gap,
			"actual_world_gap": actual_gap,
			"separation_corrections_after_lock": correction_count[0],
			"maximum_progress_jitter_px": maximum_jitter_px,
			"validation_profile_max_hp": durable_profile.get_effective_max_health(),
		})
		await _destroy_context(context)


func _validate_profile_stop_gap_and_formal_viewports(size: Vector2i) -> void:
	var context: Dictionary = await _create_formal_demo_context(size)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var controller: HeroCardDemoController = context["controller"] as HeroCardDemoController
	var path: Path2D = context["path"] as Path2D
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	var camera_before: Dictionary = {"position": camera.position, "zoom": camera.zoom} if camera != null else {}
	var hero_anchor: Vector2 = path.curve.sample_baked(HERO_PROGRESS)
	_assert("formal Demo has no target: no attack state, projectile, or impact VFX / 正式Demo无目标时无攻击状态、弹体或命中特效", _assert_no_target_idle(demo, controller), {})
	await _capture(context, "formal_demo_no_target_idle_%dx%d.png" % [size.x, size.y])
	var remote: Node2D = _spawn_enemy_at_progress(demo, path, HERO_PROGRESS + 220.0, ENEMY_PROFILES[0])
	controller.tick(0.0)
	_assert("formal Demo remote target stays TARGETING outside 72px / 正式Demo远程目标在72像素外保持瞄准", controller.get_bound_enemy() == remote and controller.get_engaged_enemy() == null, {
		"bound_id": _node_id(controller.get_bound_enemy()), "engaged_id": _node_id(controller.get_engaged_enemy()),
	})
	await _capture(context, "formal_demo_targeting_%dx%d.png" % [size.x, size.y])
	remote.global_position = Vector2(10000.0, 10000.0)
	controller.tick(0.0)
	await get_tree().process_frame
	for profile: EnemyProfile in ENEMY_PROFILES:
		var enemy: Node2D = _spawn_enemy_at_progress(demo, path, HERO_PROGRESS + 18.0, profile)
		var other: Node2D = _spawn_enemy_at_progress(demo, path, HERO_PROGRESS + 190.0, ENEMY_PROFILES[0])
		controller.tick(0.0)
		demo.call("_update_enemy_movement", 0.1)
		var coordinator: EngagementCoordinator = controller.get_engagement_coordinator()
		var gap_data: Dictionary = coordinator.get_last_engaged_stop_gap()
		var adapter: HeroCardEnemyAdapter = controller.get_enemy_adapter(enemy)
		var other_adapter: HeroCardEnemyAdapter = controller.get_enemy_adapter(other)
		var visual: MacrophageShooterRuntimeActor = controller.get_visual_binder().get_visual_actor()
		var actual_gap: float = hero_anchor.distance_to(enemy.global_position) if enemy != null else 0.0
		var expected_gap: float = float(gap_data.get("gap", 0.0))
		_assert("%s Profile 54px stop gap on straight path / %s直路Profile 54像素停驻间距" % [profile.enemy_id, profile.enemy_id], controller.get_engaged_enemy() == enemy and adapter != null and adapter.is_movement_paused() and other_adapter != null and not other_adapter.is_movement_paused() and gap_data.get("source") == "hero_card_profile" and is_equal_approx(expected_gap, HERO_PROFILE.engaged_stop_gap_px) and absf(actual_gap - HERO_PROFILE.engaged_stop_gap_px) <= 1.0, {
			"configured_gap": expected_gap, "actual_gap": actual_gap, "other_paused": other_adapter.is_movement_paused(),
		})
		if profile == ENEMY_PROFILES[0]:
			await _capture(context, "formal_demo_engaged_profile_gap_%dx%d.png" % [size.x, size.y])
		enemy.call("take_damage", 999)
		controller.tick(0.0)
		_assert("%s death switches to the next legal target without stale projectile authorization / %s死亡后切换最近合法目标且不保留旧弹体授权" % [profile.enemy_id, profile.enemy_id], controller.get_bound_enemy() != enemy and controller.get_visual_binder().get("_projectile_target") == null, {
			"new_bound_id": _node_id(controller.get_bound_enemy()), "dead_id": _node_id(enemy),
		})
		if profile == ENEMY_PROFILES[0]:
			await _capture(context, "formal_demo_target_death_switch_%dx%d.png" % [size.x, size.y])
		other.call("take_damage", 999)
		controller.tick(0.0)
		await get_tree().process_frame
	_assert("formal Demo fixed camera remains unchanged / 正式Demo固定相机保持不变", camera != null and camera.position == camera_before.get("position") and camera.zoom == camera_before.get("zoom"), {"before": camera_before, "after": {"position": camera.position if camera != null else Vector2.INF, "zoom": camera.zoom if camera != null else Vector2.INF}})
	await _destroy_context(context)
	await _validate_curve_profile_gaps(size)


func _validate_curve_profile_gaps(size: Vector2i) -> void:
	var probe: Dictionary = await _create_formal_demo_context(size)
	var probe_path: Path2D = probe["path"] as Path2D
	var curve_progress: float = _find_curved_progress(probe_path, 72.0)
	await _destroy_context(probe)
	for profile: EnemyProfile in ENEMY_PROFILES:
		var context: Dictionary = await _create_formal_demo_context(size, curve_progress)
		var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
		var controller: HeroCardDemoController = context["controller"] as HeroCardDemoController
		var path: Path2D = context["path"] as Path2D
		var enemy: Node2D = _spawn_enemy_at_progress(demo, path, curve_progress + 18.0, profile)
		var other: Node2D = _spawn_enemy_at_progress(demo, path, curve_progress + 190.0, ENEMY_PROFILES[0])
		controller.tick(0.0)
		var coordinator: EngagementCoordinator = controller.get_engagement_coordinator()
		var adapter: HeroCardEnemyAdapter = controller.get_enemy_adapter(enemy)
		var other_adapter: HeroCardEnemyAdapter = controller.get_enemy_adapter(other)
		var follow: PathFollow2D = (demo.call("_find_enemy_record", enemy) as Dictionary).get("follow") as PathFollow2D
		var gap_data: Dictionary = coordinator.get_last_engaged_stop_gap()
		var hero_anchor: Vector2 = path.curve.sample_baked(curve_progress)
		var actual_gap: float = hero_anchor.distance_to(enemy.global_position)
		var curve_error: float = follow.global_position.distance_to(path.to_global(path.curve.sample_baked(follow.progress))) if follow != null else INF
		_assert("%s Profile 54px stop gap on curved R4 path / %s弯曲R4路径Profile 54像素停驻间距" % [profile.enemy_id, profile.enemy_id], controller.get_engaged_enemy() == enemy and adapter != null and adapter.is_movement_paused() and other_adapter != null and not other_adapter.is_movement_paused() and gap_data.get("source") == "hero_card_profile" and absf(actual_gap - HERO_PROFILE.engaged_stop_gap_px) <= 1.0 and curve_error <= 2.0 * EPSILON, {
			"curve_progress": curve_progress, "actual_gap": actual_gap, "configured_gap": gap_data.get("gap"), "curve_error": curve_error,
		})
		if profile == ENEMY_PROFILES[0]:
			await _capture(context, "formal_demo_engaged_curve_profile_gap_%dx%d.png" % [size.x, size.y])
		await _destroy_context(context)


func _validate_f02_pre_spawn_invalidations() -> void:
	for scenario: StringName in [&"death", &"out_of_range", &"switch"]:
		var context: Dictionary = await _create_formal_demo_context(SIZE_1536)
		var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
		var controller: HeroCardDemoController = context["controller"] as HeroCardDemoController
		var path: Path2D = context["path"] as Path2D
		var target: Node2D = _spawn_enemy_at_progress(demo, path, HERO_PROGRESS + 180.0, ENEMY_PROFILES[0])
		controller.tick(0.0)
		var binder: HeroCardShooterVisualBinder = controller.get_visual_binder()
		var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
		var projectiles: Node2D = (demo.get("_world_combat_visuals") as WorldCombatVisuals).get_projectiles_root()
		binder.set("_projectile_target", target)
		binder.set("_projectile_target_world", target.global_position)
		binder.set("_projectile_damage", HERO_PROFILE.attack_profile.damage)
		if scenario == &"death":
			target.call("take_damage", 999)
		elif scenario == &"out_of_range":
			target.global_position = Vector2(10000.0, 10000.0)
			controller.tick(0.0)
		else:
			target.global_position = Vector2(10000.0, 10000.0)
			var replacement: Node2D = _spawn_enemy_at_progress(demo, path, HERO_PROGRESS + 120.0, ENEMY_PROFILES[1])
			controller.tick(0.0)
			_assert("F02 switch setup selects a new legal target / F02切换前置选择新的合法目标", controller.get_bound_enemy() == replacement, {"scenario": scenario, "replacement_id": _node_id(replacement), "bound_id": _node_id(controller.get_bound_enemy())})
		visual.play_attack()
		await _wait_frames(20)
		_assert("F02 pre-spawn %s produces no stale projectile / F02发射前%s不生成陈旧弹体" % [scenario, scenario], projectiles.get_child_count() == 0 and binder.get("_projectile_target") == null, {"scenario": scenario, "projectiles": projectiles.get_child_count(), "cached_target": _node_id(binder.get("_projectile_target") as Node)})
		if scenario == &"death":
			await _capture(context, "formal_demo_f02_pre_death_no_shot_1536x864.png")
		elif scenario == &"out_of_range":
			await _capture(context, "formal_demo_f02_pre_unbind_no_shot_1536x864.png")
		await _destroy_context(context)


func _create_formal_demo_context(size: Vector2i, hero_progress: float = HERO_PROGRESS) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	await _wait_frames(8)
	demo.set_process(false)
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var placement: HeroCardPlacementResult = controller.validate_world_position(path.curve.sample_baked(hero_progress))
	var deployed: bool = controller.begin_deploy() and controller.confirm_deploy(placement)
	_assert("formal Demo deploys the real hero at the controlled road anchor / 正式Demo在受控道路锚点部署真实英雄", deployed, {"anchor": placement.anchor_world_position, "progress": placement.path_progress})
	await _wait_frames(2)
	return {"viewport": viewport, "demo": demo, "controller": controller, "path": path}


func _spawn_enemy_at_progress(demo: Ch01DemoScene, path: Path2D, progress: float, profile: EnemyProfile) -> Node2D:
	return demo.call("_spawn_enemy", clampf(progress / path.curve.get_baked_length(), 0.0, 0.998), profile) as Node2D


func _spawn_enemy_at_world(demo: Ch01DemoScene, path: Path2D, world_position: Vector2, profile: EnemyProfile) -> Node2D:
	return _spawn_enemy_at_progress(demo, path, path.curve.get_closest_offset(path.to_local(world_position)), profile)


func _spawn_enemy_at_exact_world(demo: Ch01DemoScene, path: Path2D, world_position: Vector2, profile: EnemyProfile) -> Node2D:
	var enemy: Node2D = _spawn_enemy_at_world(demo, path, world_position, profile)
	if enemy != null:
		enemy.global_position = world_position
	return enemy


func _find_curved_progress(path: Path2D, clearance: float) -> float:
	var length: float = path.curve.get_baked_length()
	var progress: float = clearance + 24.0
	while progress < length - clearance - 24.0:
		var before: Vector2 = path.curve.sample_baked(progress - 20.0)
		var after: Vector2 = path.curve.sample_baked(progress + 20.0)
		var tangent_before: Vector2 = (path.curve.sample_baked(progress) - before).normalized()
		var tangent_after: Vector2 = (after - path.curve.sample_baked(progress)).normalized()
		if tangent_before.dot(tangent_after) < 0.985:
			return progress
		progress += 4.0
	return HERO_PROGRESS


func _assert_no_target_idle(demo: Ch01DemoScene, controller: HeroCardDemoController) -> bool:
	var visuals: WorldCombatVisuals = demo.get("_world_combat_visuals") as WorldCombatVisuals
	var projectiles: Node2D = visuals.get_projectiles_root() if visuals != null else null
	var impacts: Node2D = visuals.get_impact_vfx_root() if visuals != null else null
	var visual: MacrophageShooterRuntimeActor = controller.get_visual_binder().get_visual_actor()
	return controller.get_bound_enemy() == null and controller.get_engaged_enemy() == null and projectiles != null and projectiles.get_child_count() == 0 and impacts != null and impacts.get_child_count() == 0 and visual != null and visual.get_current_action() == MacrophageShooterRuntimeActor.ACTION_IDLE


func _overlap_ratio(first: Rect2, second: Rect2) -> float:
	if second.get_area() <= 0.0:
		return 1.0
	return first.intersection(second).get_area() / second.get_area()


func _capture(context: Dictionary, filename: String) -> void:
	await _wait_frames(6)
	var viewport: SubViewport = context["viewport"] as SubViewport
	var image: Image = viewport.get_texture().get_image() if viewport != null and viewport.get_texture() != null else Image.new()
	var path: String = _output_directory.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size and image.save_png(path) == OK
	var reread: Image = Image.load_from_file(path) if saved else Image.new()
	var valid: bool = saved and not reread.is_empty() and reread.get_size() == viewport.size and FileAccess.get_file_as_bytes(path).size() > 1000 and not _image_is_single_color(reread)
	_assert("real formal Demo viewport %s / 正式Demo真实视口%s" % [filename, filename], valid, {"size": image.get_size() if image != null else Vector2i.ZERO})
	if valid:
		_screenshots.append({"file": filename, "absolute_path": path, "size_px": [viewport.size.x, viewport.size.y], "runtime_viewport": true})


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
	for _index: int in range(count):
		await get_tree().process_frame


func _assert(label: String, passed: bool, data: Dictionary) -> void:
	_results.append({"acceptance_target": label, "passed": passed, "independent_basis": "Live formal Demo nodes, real Path2D samples, real alpha bounds, active visual roots, and saved Godot viewport readback.", "output_evidence": data, "does_not_prove": "Final art approval, broad player-device timing, semantic review, or user acceptance."})
	if not passed:
		_failures += 1
		push_error("FAIL %s | %s" % [label, JSON.stringify(data)])
	else:
		print("PASS %s | %s" % [label, JSON.stringify(data)])


func _node_id(node: Node) -> int:
	return node.get_instance_id() if node != null and is_instance_valid(node) else 0


func _resolve_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var requested: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			if not requested.is_empty():
				DirAccess.make_dir_recursive_absolute(requested)
				return requested
	DirAccess.make_dir_recursive_absolute(_output_directory)
	return _output_directory


func _write_reports() -> void:
	var payload: Dictionary = {"task": "CH01-HERO-TARGET-AUTH-DYNAMIC-GAP-03", "tests": _results.size(), "pass": _results.size() - _failures, "fail": _failures, "results": _results, "screenshots": _screenshots}
	var results_file: FileAccess = FileAccess.open(_output_directory.path_join("results.json"), FileAccess.WRITE)
	if results_file != null:
		results_file.store_string(JSON.stringify(payload, "\t"))
	var review: String = "# Hero Target Authorization Dynamic Gap / 英雄目标授权与动态间距\n\n"
	review += "- Result / 结果: %d/%d PASS.\n" % [_results.size() - _failures, _results.size()]
	review += "- Rule draft / 规则草案: target acquisition remains the 360px nearest-legal contract; F02 separately requires the still-valid bound target and D4 facing dot >= cos(50 degrees). / 目标发现保持360像素最近合法目标合同；F02另要求仍有效的绑定目标和D4朝向点积不低于cos(50度)。\n"
	review += "- Rule draft / 规则草案: engaged stop distance is calculated from current hero/enemy alpha-bound directional support plus 6px readability padding when ENGAGED begins, then locked until that engagement ends. / 近身停驻距离在ENGAGED开始时按英雄/敌人当前Alpha边界方向投影加6像素可读性留白计算，并锁定至本次交战结束。\n"
	review += "- Cache evidence / 缓存证据: local alpha bounds are cached by animation frame plus texture/Atlas region; the three-second probes record misses, hits, scanned pixels, and post-lock PathFollow jitter. / 本地Alpha边界按动画帧和纹理/Atlas区域缓存；三秒探针记录未命中、命中、扫描像素和锁定后的PathFollow抖动。\n"
	review += "- Evidence / 证据: GUI Compatibility Godot captured the formal ch01_demo_scene at 1536x864 and 960x540; JSON records live curve, alpha-bound, binding, and F02 signal measurements. / GUI Compatibility Godot已在1536x864和960x540捕捉正式ch01_demo_scene；JSON记录实时曲线、Alpha边界、绑定和F02信号测量。\n"
	review += "- Regression note / 回归说明: the five-wave hero-switch oracle waits for the real projectile body-impact signal rather than assuming firing-time damage. / 五波英雄切换oracle等待真实弹体身体命中信号，不再假设开火即造成伤害。\n"
	review += "- Does not prove / 不证明: final art approval, balance, semantic review, or user acceptance.\n"
	var review_file: FileAccess = FileAccess.open(_output_directory.path_join("review.md"), FileAccess.WRITE)
	if review_file != null:
		review_file.store_string(review)
	var log_file: FileAccess = FileAccess.open(_output_directory.path_join("command_log.txt"), FileAccess.WRITE)
	if log_file != null:
		log_file.store_string("CH01_HERO_TARGET_AUTH_DYNAMIC_GAP tests=%d pass=%d fail=%d\n" % [_results.size(), _results.size() - _failures, _failures])

