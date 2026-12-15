extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-projectile-body-impact-output="
const ENEMY_SCENE: PackedScene = preload("res://enemy_ch01_bilirubin_slime.tscn")
const ENEMY_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const TOWER_SCENE: PackedScene = preload("res://antibody_emission_node.tscn")
const TOWER_PROFILE: Resource = preload("res://antibody_emission_node_lv1_profile.tres")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const HERO_SCENE: PackedScene = preload("res://hero_card_graybox_actor.tscn")
const EPSILON: float = 0.05

var _tests: int = 0
var _passes: int = 0
var _failures: Array[String] = []
var _results: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []
var _metrics: Dictionary = {}
var _output_dir: String = ""


func _ready() -> void:
	if not _configure_output_directory():
		get_tree().quit(2)
		return
	_validate_profile_and_geometry()
	await _validate_tower_scenario(Vector2i(1536, 864), "tower")
	await _validate_tower_scenario(Vector2i(960, 540), "tower_960")
	await _validate_hero_scenario(Vector2i(1536, 864), "hero")
	await _validate_hero_scenario(Vector2i(960, 540), "hero_960")
	await _validate_invalid_target_continuation()
	_write_evidence()
	print("PROJECTILE_BODY_IMPACT_SUMMARY tests=%d pass=%d fail=%d" % [_tests, _passes, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _validate_profile_and_geometry() -> void:
	var profile: ProjectileBodyHitProfile = ENEMY_PROFILE.projectile_body_hit_profile
	var shape: Dictionary = profile.get_normalized_shape() if profile != null else {}
	_assert_result(
		"Enemy profile exposes measured sprite-local projectile body shape / 敌人配置提供实测精灵局部弹体身体边界",
		profile != null and profile.is_valid() \
			and StringName(shape.get("coordinate_space", &"")) == ProjectileBodyHitProfile.COORDINATE_SPACE_ANIMATED_SPRITE_LOCAL_PX \
			and StringName(shape.get("type", &"")) == ProjectileBodyHitProfile.SHAPE_CAPSULE \
			and (shape.get("segment_start_px", Vector2.ZERO) as Vector2) == Vector2(-23.0, 14.0) \
			and (shape.get("segment_end_px", Vector2.ZERO) as Vector2) == Vector2(23.0, 14.0) \
			and is_equal_approx(float(shape.get("radius_px", 0.0)), 102.0),
		str(shape)
	)
	var stage: Node2D = Node2D.new()
	add_child(stage)
	var enemy: EnemyCh01BilirubinSlime = _spawn_enemy(stage, Vector2(600.0, 360.0))
	var world_shape: Dictionary = ProjectileBodyHit.get_target_world_shape(enemy)
	var world_start: Vector2 = world_shape.get("segment_start_world", Vector2.INF) as Vector2
	var world_end: Vector2 = world_shape.get("segment_end_world", Vector2.INF) as Vector2
	var world_radius: float = float(world_shape.get("radius_world", -1.0))
	var bounds: Rect2 = Rect2(
		Vector2(minf(world_start.x, world_end.x) - world_radius, minf(world_start.y, world_end.y) - world_radius),
		Vector2(absf(world_end.x - world_start.x) + world_radius * 2.0, world_radius * 2.0)
	)
	_assert_result(
		"Runtime body capsule maps measured move-frame alpha union without using gameplay collision / 运行身体胶囊映射移动帧Alpha并未使用玩法碰撞体",
		bounds.position.distance_to(Vector2(574.178, 330.558)) <= 0.05 and bounds.size.distance_to(Vector2(52.5, 42.84)) <= 0.05,
		"bounds=%s gameplay_collision_radius=70" % bounds
	)
	var origin: Vector2 = ProjectileBodyHit.get_target_visual_origin_world(enemy)
	var cases: Array[Dictionary] = [
		{"name": "front", "from": Vector2(500.0, 352.0), "to": Vector2(700.0, 352.0)},
		{"name": "side", "from": Vector2(600.0, 260.0), "to": Vector2(600.0, 450.0)},
		{"name": "diagonal", "from": Vector2(500.0, 260.0), "to": Vector2(700.0, 450.0)},
		{"name": "large_delta", "from": Vector2(200.0, 352.0), "to": Vector2(1000.0, 352.0)},
	]
	for case_data: Dictionary in cases:
		var contact: Dictionary = ProjectileBodyHit.first_contact_world(case_data["from"], case_data["to"], enemy, origin)
		var point: Vector2 = contact.get("position_world", Vector2.INF) as Vector2
		_assert_result(
			"%s swept segment resolves first body-boundary contact / %s连续线段解析身体边界首次接触" % [case_data["name"], case_data["name"]],
			not contact.is_empty() and point.distance_to(ProjectileBodyHit.get_target_aim_world(enemy)) > 12.0 and _point_on_world_capsule_boundary(point, world_shape, 0.15),
			"contact=%s aim=%s fraction=%.5f" % [point, ProjectileBodyHit.get_target_aim_world(enemy), float(contact.get("fraction", -1.0))]
		)
	var previous_origin: Vector2 = ProjectileBodyHit.get_target_visual_origin_world(enemy)
	enemy.global_position += Vector2(35.0, 0.0)
	var moving_contact: Dictionary = ProjectileBodyHit.first_contact_world(Vector2(500.0, 352.0), Vector2(800.0, 352.0), enemy, previous_origin)
	_assert_result(
		"Relative sweep catches a moving target under a large frame step / 相对扫掠在大帧步中捕获移动目标",
		not moving_contact.is_empty() and float(moving_contact.get("fraction", -1.0)) > 0.0 and float(moving_contact.get("fraction", 2.0)) < 1.0,
		str(moving_contact)
	)
	_metrics["measured_alpha_union_local_px"] = {"position": [-125, -88], "size": [250, 204], "alpha_threshold": 8}
	_metrics["runtime_body_bounds_world_px"] = _rect_to_array(bounds)
	stage.queue_free()


func _validate_tower_scenario(size: Vector2i, prefix: String) -> void:
	var context: Dictionary = await _create_stage(size, "ANTIBODY BODY IMPACT / 抗体塔身体命中")
	var stage: Node2D = context["stage"] as Node2D
	var tower: AntibodyEmissionNode = TOWER_SCENE.instantiate() as AntibodyEmissionNode
	stage.add_child(tower)
	tower.global_position = Vector2(420.0, minf(430.0, size.y - 100.0))
	tower.configure_profile(TOWER_PROFILE)
	tower.set_process(false)
	var projectiles: Node2D = _make_visual_root("Projectiles", WorldCombatVisuals.PROJECTILES_Z_INDEX)
	var impacts: Node2D = _make_visual_root("ImpactVFX", WorldCombatVisuals.IMPACT_VFX_Z_INDEX)
	stage.add_child(projectiles)
	stage.add_child(impacts)
	tower.set_world_combat_visual_roots(projectiles, impacts)
	var enemy: EnemyCh01BilirubinSlime = _spawn_enemy(stage, tower.get_range_origin_world_position() + Vector2(185.0, 0.0))
	var hp_before: int = enemy.get_hp()
	var projectile_events: Array[Dictionary] = []
	var impact_events: Array[Dictionary] = []
	tower.projectile_fired.connect(func(projectile: Sprite2D, target: Node2D, direction: StringName) -> void:
		projectile_events.append({"projectile_id": projectile.get_instance_id(), "target_id": target.get_instance_id(), "direction": direction})
	)
	tower.hit_vfx_spawned.connect(func(position_world: Vector2, target: Node2D) -> void:
		impact_events.append({"position": position_world, "target_id": target.get_instance_id()})
	)
	var fired: bool = tower.update_combat(0.0, [{"node": enemy, "path_progress": 100.0, "spawn_order": 1}])
	for _step: int in 14:
		tower.advance_visuals(1.0 / 120.0)
	await _capture(context["viewport"] as SubViewport, "%s_before_%dx%d.png" % [prefix, size.x, size.y])
	var guard: int = 0
	while tower.get_active_projectile_count() > 0 and guard < 120:
		tower.advance_visuals(1.0 / 120.0)
		guard += 1
	var impact_point: Vector2 = impact_events[0]["position"] as Vector2 if not impact_events.is_empty() else Vector2.INF
	var target_center: Vector2 = ProjectileBodyHit.get_target_aim_world(enemy)
	_assert_result(
		"%s tower damage waits for first body contact and settles once / %s塔伤害等待身体首次接触且只结算一次" % [prefix, prefix],
		fired and enemy.get_hp() == hp_before - 1 and projectile_events.size() == 1 and impact_events.size() == 1 \
			and tower.get_active_projectile_count() == 0 and projectiles.get_child_count() == 1 \
			and impact_point.distance_to(target_center) > 12.0,
		"hp=%d->%d projectile_events=%d impact_events=%d impact=%s center=%s" % [hp_before, enemy.get_hp(), projectile_events.size(), impact_events.size(), impact_point, target_center]
	)
	await _wait_frames(2)
	_assert_result(
		"%s tower projectile is absent behind the enemy on the next visible frame / %s塔弹体下一可见帧未出现在敌人后方" % [prefix, prefix],
		projectiles.get_child_count() == 0 and impacts.get_child_count() == 1,
		"projectiles=%d impacts=%d" % [projectiles.get_child_count(), impacts.get_child_count()]
	)
	await _capture(context["viewport"] as SubViewport, "%s_contact_%dx%d.png" % [prefix, size.x, size.y])
	tower.advance_visuals(0.25)
	await _wait_frames(2)
	await _capture(context["viewport"] as SubViewport, "%s_after_%dx%d.png" % [prefix, size.x, size.y])
	_assert_result(
		"%s tower impact VFX completes without residue / %s塔命中特效完成且无残留" % [prefix, prefix],
		projectiles.get_child_count() == 0 and impacts.get_child_count() == 0,
		"projectiles=%d impacts=%d" % [projectiles.get_child_count(), impacts.get_child_count()]
	)
	_metrics["%s_impact" % prefix] = {"point": [impact_point.x, impact_point.y], "target_center": [target_center.x, target_center.y], "center_distance": impact_point.distance_to(target_center)}
	await _destroy_stage(context)


func _validate_hero_scenario(size: Vector2i, prefix: String) -> void:
	var context: Dictionary = await _create_stage(size, "HERO BODY IMPACT / 英雄身体命中")
	var stage: Node2D = context["stage"] as Node2D
	var path: Path2D = Path2D.new()
	var curve: Curve2D = Curve2D.new()
	var y: float = minf(430.0, size.y - 100.0)
	curve.add_point(Vector2(120.0, y))
	curve.add_point(Vector2(maxf(size.x - 80.0, 880.0), y))
	path.curve = curve
	stage.add_child(path)
	var coordinator: EngagementCoordinator = EngagementCoordinator.new()
	stage.add_child(coordinator)
	var mechanism_parent: Node2D = _make_visual_root("HeroMechanisms", WorldCombatVisuals.ACTORS_Z_INDEX)
	stage.add_child(mechanism_parent)
	var manager: HeroCardManager = HeroCardManager.new()
	stage.add_child(manager)
	var binder: HeroCardShooterVisualBinder = HeroCardShooterVisualBinder.new()
	stage.add_child(binder)
	var projectiles: Node2D = _make_visual_root("Projectiles", WorldCombatVisuals.PROJECTILES_Z_INDEX)
	var impacts: Node2D = _make_visual_root("ImpactVFX", WorldCombatVisuals.IMPACT_VFX_Z_INDEX)
	stage.add_child(projectiles)
	stage.add_child(impacts)
	var validator: HeroCardPlacementValidator = HeroCardPlacementValidator.new(path, 104.0)
	manager.configure(HERO_PROFILE, HERO_SCENE, validator, coordinator, mechanism_parent)
	binder.configure(manager, stage)
	binder.set_world_combat_visual_roots(projectiles, impacts)
	var hero_progress: float = 300.0
	var placement: HeroCardPlacementResult = validator.validate_world_position(path.curve.sample_baked(hero_progress))
	manager.begin_deploy()
	manager.confirm_deploy(placement)
	var follow: PathFollow2D = PathFollow2D.new()
	follow.loop = false
	follow.rotates = false
	follow.z_as_relative = false
	follow.z_index = WorldCombatVisuals.ACTORS_Z_INDEX
	path.add_child(follow)
	follow.progress = placement.path_progress + 240.0
	var enemy: EnemyCh01BilirubinSlime = ENEMY_SCENE.instantiate() as EnemyCh01BilirubinSlime
	enemy.configure_profile(ENEMY_PROFILE)
	follow.add_child(enemy)
	var adapter: HeroCardEnemyAdapter = HeroCardEnemyAdapter.new(enemy, follow, 1)
	coordinator.register_enemy(adapter)
	var hp_before: int = enemy.get_hp()
	var impact_events: Array[Dictionary] = []
	binder.visual_projectile_impacted.connect(func(target: Node2D, position_world: Vector2, damage: int) -> void:
		impact_events.append({"target_id": target.get_instance_id(), "position": position_world, "damage": damage})
	)
	manager.tick(0.0)
	_assert_result(
		"%s hero firing starts cooldown without early damage / %s英雄开枪启动冷却但不提前伤害" % [prefix, prefix],
		enemy.get_hp() == hp_before and manager.get_hero().get_attack_cooldown_remaining() > 0.0,
		"hp=%d cooldown=%.3f" % [enemy.get_hp(), manager.get_hero().get_attack_cooldown_remaining()]
	)
	var guard: int = 0
	while projectiles.get_child_count() == 0 and guard < 45:
		await get_tree().process_frame
		guard += 1
	var projectile: MacrophageShooterProjectilePreview = projectiles.get_child(0) as MacrophageShooterProjectilePreview if projectiles.get_child_count() > 0 else null
	while projectile != null and is_instance_valid(projectile) and projectile.get_travelled_distance_px() < 70.0 and guard < 100:
		await get_tree().process_frame
		guard += 1
	await _capture(context["viewport"] as SubViewport, "%s_before_%dx%d.png" % [prefix, size.x, size.y])
	while impact_events.is_empty() and guard < 180:
		await get_tree().process_frame
		guard += 1
	var impact_point: Vector2 = impact_events[0]["position"] as Vector2 if not impact_events.is_empty() else Vector2.INF
	var target_center: Vector2 = ProjectileBodyHit.get_target_aim_world(enemy)
	_assert_result(
		"%s hero projectile contact applies exactly one delayed damage and impact / %s英雄弹体接触后仅结算一次延迟伤害与命中" % [prefix, prefix],
		enemy.get_hp() == hp_before - HERO_PROFILE.attack_profile.damage and impact_events.size() == 1 \
			and projectiles.get_child_count() == 0 and impact_point.distance_to(target_center) > 12.0,
		"hp=%d->%d impacts=%d impact=%s center=%s" % [hp_before, enemy.get_hp(), impact_events.size(), impact_point, target_center]
	)
	await _capture(context["viewport"] as SubViewport, "%s_contact_%dx%d.png" % [prefix, size.x, size.y])
	await _wait_frames(18)
	await _capture(context["viewport"] as SubViewport, "%s_after_%dx%d.png" % [prefix, size.x, size.y])
	_assert_result(
		"%s hero projectile and impact VFX finish without rear-side residue / %s英雄弹体与命中特效结束且敌后无残留" % [prefix, prefix],
		projectiles.get_child_count() == 0 and impacts.get_child_count() == 0,
		"projectiles=%d impacts=%d" % [projectiles.get_child_count(), impacts.get_child_count()]
	)
	_metrics["%s_impact" % prefix] = {"point": [impact_point.x, impact_point.y], "target_center": [target_center.x, target_center.y], "center_distance": impact_point.distance_to(target_center)}
	await _destroy_stage(context)


func _validate_invalid_target_continuation() -> void:
	var stage: Node2D = Node2D.new()
	add_child(stage)
	var projectile: MacrophageShooterProjectilePreview = MacrophageShooterProjectilePreview.new()
	stage.add_child(projectile)
	var projectile_profile: ProjectileProfile = HERO_PROFILE.attack_profile.projectile_profile if HERO_PROFILE.attack_profile != null else null
	var projectile_texture: Texture2D = load(projectile_profile.visual_resource_path) as Texture2D if projectile_profile != null else null
	projectile.initialize(projectile_texture, Vector2.RIGHT, projectile_profile)
	var enemy: EnemyCh01BilirubinSlime = _spawn_enemy(stage, Vector2(180.0, 0.0))
	var validity: Array[bool] = [true]
	var impact_count: Array[int] = [0]
	projectile.body_impacted.connect(func(_p: MacrophageShooterProjectilePreview, _t: Node2D, _position: Vector2, _damage: int) -> void: impact_count[0] += 1)
	projectile.set_tracking_target(enemy, 1, func(_target: Node2D) -> bool: return validity[0])
	projectile.set_process(false)
	projectile.call("_process", 0.08)
	var direction_before_death: Vector2 = projectile.direction
	validity[0] = false
	projectile.call("_process", 0.12)
	var continued_position: Vector2 = projectile.global_position
	_assert_result(
		"Invalidated bound target clears tracking; projectile continues last direction without impact or retarget / 绑定目标失效后弹体沿末方向续飞且不命中不串目标",
		not projectile.has_tracking_target() and projectile.direction.dot(direction_before_death) > 0.999 \
			and continued_position.x > 24.0 and impact_count[0] == 0,
		"position=%s direction_dot=%.5f impacts=%d" % [continued_position, projectile.direction.dot(direction_before_death), impact_count[0]]
	)
	stage.queue_free()


func _spawn_enemy(parent: Node, position_world: Vector2) -> EnemyCh01BilirubinSlime:
	var enemy: EnemyCh01BilirubinSlime = ENEMY_SCENE.instantiate() as EnemyCh01BilirubinSlime
	enemy.configure_profile(ENEMY_PROFILE)
	parent.add_child(enemy)
	enemy.global_position = position_world
	return enemy


func _create_stage(size: Vector2i, title: String) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	add_child(viewport)
	var stage: Node2D = Node2D.new()
	viewport.add_child(stage)
	var background: ColorRect = ColorRect.new()
	background.size = Vector2(size)
	background.color = Color("203b46")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport.add_child(background)
	viewport.move_child(background, 0)
	var banner: Label = Label.new()
	banner.position = Vector2(24.0, 18.0)
	banner.text = "%s\nFOCUSED SELF-TEST / 聚焦自测  |  NON-FINAL DEBUG / 非正式调试" % title
	banner.add_theme_font_size_override("font_size", 20 if size.x >= 1200 else 15)
	banner.add_theme_color_override("font_color", Color.WHITE)
	viewport.add_child(banner)
	await _wait_frames(3)
	return {"viewport": viewport, "stage": stage}


func _destroy_stage(context: Dictionary) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	viewport.queue_free()
	await get_tree().process_frame


func _make_visual_root(name_value: String, z_value: int) -> Node2D:
	var root: Node2D = Node2D.new()
	root.name = name_value
	root.z_as_relative = false
	root.z_index = z_value
	return root


func _capture(viewport: SubViewport, filename: String) -> void:
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size \
		and image.save_png(path) == OK and FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size() > 1000
	_assert_result("Real Godot viewport saves %s / 真实Godot视口保存%s" % [filename, filename], saved)
	if saved:
		_screenshots.append({"file": filename, "path": path, "size": [viewport.size.x, viewport.size.y], "sha256": FileAccess.get_sha256(path), "runtime_viewport": true})


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _point_on_world_capsule_boundary(point: Vector2, world_shape: Dictionary, tolerance: float) -> bool:
	var start: Vector2 = world_shape.get("segment_start_world", Vector2.ZERO) as Vector2
	var end: Vector2 = world_shape.get("segment_end_world", Vector2.ZERO) as Vector2
	var radius: float = float(world_shape.get("radius_world", 0.0))
	return absf(_distance_to_segment(point, start, end) - radius) <= tolerance


func _distance_to_segment(point: Vector2, start: Vector2, end: Vector2) -> float:
	var segment: Vector2 = end - start
	if segment.length_squared() <= 0.00001:
		return point.distance_to(start)
	var fraction: float = clampf((point - start).dot(segment) / segment.length_squared(), 0.0, 1.0)
	return point.distance_to(start + segment * fraction)


func _rect_to_array(rect: Rect2) -> Dictionary:
	return {"position": [rect.position.x, rect.position.y], "size": [rect.size.x, rect.size.y]}


func _configure_output_directory() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			_output_dir = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges().simplify_path()
	return not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK


func _write_evidence() -> void:
	var payload: Dictionary = {
		"task_id": "CH01-PROJECTILE-BODY-IMPACT-IMPLEMENT-01",
		"status": "focused_self_test_passed" if _failures.is_empty() else "focused_self_test_failed",
		"tests": _tests,
		"passes": _passes,
		"failures": _failures,
		"metrics": _metrics,
		"screenshots": _screenshots,
		"results": _results,
		"proves": ["Measured visible-body hit profile", "Swept first-contact geometry", "Tower and Hero damage occurs at body contact", "No projectile appears behind the target after impact"],
		"does_not_prove": ["Independent verification", "Semantic review", "User acceptance", "Final VFX art", "Every future enemy silhouette"],
	}
	_write_text(_output_dir.path_join("results.json"), JSON.stringify(payload, "  "))
	var review: String = "# Projectile Body Impact / 弹体身体命中\n\n- Status / 状态: focused self-test %d/%d PASS.\n- Implementation basis / 实现依据: measured enemy move-frame alpha, runtime AnimatedSprite2D transform, and swept-segment first-contact tests.\n- Evidence / 证据: real Godot Compatibility viewports plus runtime HP, signal, and node-tree observations.\n- Does not prove / 不证明: independent verification, semantic acceptance, final art, balance, or every future enemy.\n" % [_passes, _tests]
	_write_text(_output_dir.path_join("review.md"), review)
	var lines: PackedStringArray = []
	for result: Dictionary in _results:
		lines.append("[%s] %s :: %s" % ["PASS" if bool(result["passed"]) else "FAIL", result["name"], result["detail"]])
	lines.append("SUMMARY tests=%d pass=%d fail=%d" % [_tests, _passes, _failures.size()])
	_write_text(_output_dir.path_join("command_log.txt"), "\n".join(lines))


func _write_text(path: String, content: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(content)
		file.close()


func _assert_result(name: String, condition: bool, detail: String = "") -> void:
	_tests += 1
	_results.append({"name": name, "passed": condition, "detail": detail})
	if condition:
		_passes += 1
		print("PASS %s | %s" % [name, detail])
	else:
		_failures.append("%s | %s" % [name, detail])
		printerr("FAIL %s | %s" % [name, detail])

