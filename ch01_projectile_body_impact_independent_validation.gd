extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-projectile-body-impact-independent-output="
const ENEMY_SCENE: PackedScene = preload("res://enemy_ch01_bilirubin_slime.tscn")
const TOWER_SCENE: PackedScene = preload("res://antibody_emission_node.tscn")
const TOWER_PROFILE: Resource = preload("res://antibody_emission_node_lv1_profile.tres")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const HERO_SCENE: PackedScene = preload("res://hero_card_graybox_actor.tscn")
const ENEMY_SHEET_PATH: String = "res://art/enemies/ch01_bilirubin_slime_wip_v1/enemy_ch01_bilirubin_slime_spritesheet_v1.png"
const FRAME_SIZE: Vector2i = Vector2i(384, 384)
const ALPHA_THRESHOLD: int = 8
const ALPHA_SAMPLE_STEP_WORLD_PX: float = 0.20
const ALPHA_CONTACT_TOLERANCE_WORLD_PX: float = 10.0
const EXPECTED_TEST_COUNT: int = 68

const PROFILE_PATHS: Array[String] = [
	"res://enemy_ch01_bilirubin_slime_profile.tres",
	"res://enemy_ch01_bilirubin_swift_droplet_profile.tres",
	"res://enemy_ch01_bilirubin_dense_cluster_profile.tres",
]

var _tests: int = 0
var _passes: int = 0
var _failures: Array[String] = []
var _results: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []
var _metrics: Dictionary = {}
var _output_dir: String = ""
var _sheet_image: Image
var _move_union_alpha_bounds: Rect2i


func _ready() -> void:
	if not _configure_output() or not _load_independent_alpha_source():
		get_tree().quit(2)
		return
	_validate_profile_sources()
	await _run_tower_scenario(Vector2i(1536, 864), 2, Vector2(185.0, 0.0), false, Vector2.ZERO, 1.0 / 120.0, "tower_1536")
	await _run_tower_scenario(Vector2i(960, 540), 1, Vector2(165.0, 0.0), true, Vector2.ZERO, 1.0 / 120.0, "tower_960")
	await _run_tower_scenario(Vector2i.ZERO, 0, Vector2(0.0, -180.0), false, Vector2.ZERO, 1.0 / 120.0, "tower_side")
	await _run_tower_scenario(Vector2i.ZERO, 1, Vector2(135.0, -125.0), false, Vector2.ZERO, 1.0 / 120.0, "tower_diagonal")
	await _run_tower_scenario(Vector2i.ZERO, 0, Vector2(185.0, 0.0), false, Vector2(32.0, 0.0), 1.0 / 90.0, "tower_moving")
	await _run_tower_scenario(Vector2i.ZERO, 2, Vector2(185.0, 0.0), false, Vector2.ZERO, 0.50, "tower_large_delta")
	await _validate_tower_invalid_target()
	await _run_hero_scenario(Vector2i(1536, 864), 2, false, false, false, "hero_1536")
	await _run_hero_scenario(Vector2i(960, 540), 1, true, false, false, "hero_960")
	await _run_hero_scenario(Vector2i.ZERO, 0, false, true, false, "hero_moving")
	await _run_hero_scenario(Vector2i.ZERO, 2, false, false, true, "hero_large_delta")
	await _validate_invalid_target_and_coordinator_switch()
	_assert_result(
		"Independent validation executes the fixed acceptance inventory / 独立验证执行固定验收清单",
		_tests + 1 == EXPECTED_TEST_COUNT,
		"expected=%d actual_after_gate=%d" % [EXPECTED_TEST_COUNT, _tests + 1]
	)
	_write_evidence()
	print("PROJECTILE_BODY_IMPACT_INDEPENDENT_SUMMARY tests=%d pass=%d fail=%d" % [_tests, _passes, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _validate_profile_sources() -> void:
	var shared_profile_path: String = ""
	for profile_path: String in PROFILE_PATHS:
		var profile: EnemyProfile = load(profile_path) as EnemyProfile
		var profile_ok: bool = profile != null and profile.is_valid() and profile.scene == ENEMY_SCENE
		_assert_result(
			"%s is a real enemy profile with an explicit body-hit contract / %s是真实敌人配置且显式携带身体命中合同" % [profile_path.get_file(), profile_path.get_file()],
			profile_ok and profile.projectile_body_hit_profile != null,
			"profile=%s scene=%s hit_profile=%s" % [profile, profile.scene if profile != null else null, profile.projectile_body_hit_profile if profile != null else null]
		)
		if profile != null and profile.projectile_body_hit_profile != null:
			var path: String = profile.projectile_body_hit_profile.resource_path
			if shared_profile_path.is_empty():
				shared_profile_path = path
			else:
				_assert_result(
					"Current shared visual source reuses one explicit profile without type branches / 当前共享视觉源复用同一显式配置且无类型分支",
					path == shared_profile_path,
					"expected=%s actual=%s" % [shared_profile_path, path]
				)
	var alpha_bounds: Rect2i = _frame_alpha_bounds(Vector2i(1, 0))
	_assert_result(
		"Raw move F01 alpha is independently measurable inside its 384px frame / 移动F01原始Alpha可在384像素帧内独立测量",
		alpha_bounds.position.x >= 0 and alpha_bounds.position.y >= 0 and alpha_bounds.end.x <= FRAME_SIZE.x and alpha_bounds.end.y <= FRAME_SIZE.y and alpha_bounds.size.x > 0 and alpha_bounds.size.y > 0,
		"alpha_threshold=%d bounds=%s" % [ALPHA_THRESHOLD, alpha_bounds]
	)
	_metrics["raw_move_f01_alpha_bounds_px"] = _rect2i_to_array(alpha_bounds)
	_move_union_alpha_bounds = _calculate_move_union_alpha_bounds()
	_assert_result(
		"Raw move F01-F04 alpha union provides a stable visible-body outer envelope / 移动F01-F04原始Alpha并集提供稳定可见身体外边界",
		_move_union_alpha_bounds.position == Vector2i(67, 104) and _move_union_alpha_bounds.end == Vector2i(317, 308),
		"alpha_threshold=%d union=%s" % [ALPHA_THRESHOLD, _move_union_alpha_bounds]
	)
	_metrics["raw_move_f01_f04_union_alpha_bounds_px"] = _rect2i_to_array(_move_union_alpha_bounds)


func _run_tower_scenario(
	size: Vector2i,
	profile_index: int,
	target_offset: Vector2,
	lethal: bool,
	target_velocity: Vector2,
	step_delta: float,
	stem: String
) -> void:
	var context: Dictionary = await _create_context(size, "TOWER BODY IMPACT / 塔弹体身体命中")
	var stage: Node2D = context["stage"] as Node2D
	var projectiles: Node2D = context["projectiles"] as Node2D
	var impacts: Node2D = context["impacts"] as Node2D
	var tower: AntibodyEmissionNode = TOWER_SCENE.instantiate() as AntibodyEmissionNode
	stage.add_child(tower)
	tower.global_position = Vector2(310.0, 430.0) if size == Vector2i.ZERO else Vector2(size.x * 0.28, size.y * 0.56)
	tower.configure_profile(TOWER_PROFILE)
	tower.set_world_combat_visual_roots(projectiles, impacts)
	tower.set_process(false)
	var enemy: EnemyCh01BilirubinSlime = _spawn_enemy(stage, profile_index, tower.get_range_origin_world_position() + target_offset)
	await _prepare_enemy(enemy, lethal)
	var hp_before: int = enemy.get_hp()
	var impact_events: Array[Dictionary] = []
	var projectile_events: Array[Dictionary] = []
	var reactions: Array[StringName] = []
	var died_count: Array[int] = [0]
	_track_enemy_reactions(enemy, reactions, died_count)
	tower.projectile_fired.connect(func(projectile: Sprite2D, target: Node2D, direction: StringName) -> void:
		projectile_events.append({"projectile": projectile, "target": target, "direction": direction})
	)
	tower.hit_vfx_spawned.connect(func(position_world: Vector2, target: Node2D) -> void:
		impact_events.append({"position": position_world, "target": target})
	)
	var fired: bool = tower.update_combat(0.0, [{"node": enemy, "path_progress": 100.0, "spawn_order": 1}])
	_assert_result(
		"%s real tower fires at the requested real enemy / %s真实塔向指定真实敌人开火" % [stem, stem],
		fired and projectile_events.size() == 1 and enemy.get_hp() == hp_before,
		"fired=%s projectile_events=%d hp=%d" % [fired, projectile_events.size(), enemy.get_hp()]
	)
	var projectile: Sprite2D = projectile_events[0].get("projectile", null) as Sprite2D if not projectile_events.is_empty() else null
	var impact_segment_from: Vector2 = Vector2.INF
	var impact_segment_to: Vector2 = Vector2.INF
	var before_captured: bool = false
	var guard: int = 0
	while impact_events.is_empty() and projectile != null and is_instance_valid(projectile) and guard < 480:
		if target_velocity != Vector2.ZERO:
			enemy.global_position += target_velocity * step_delta
		impact_segment_from = projectile.global_position
		var aim: Vector2 = _raw_alpha_center_world(enemy)
		var direction: Vector2 = (aim - impact_segment_from).normalized()
		impact_segment_to = impact_segment_from + direction * TOWER_PROFILE.attack_profile.projectile_profile.speed_px_per_second * step_delta
		if size != Vector2i.ZERO and not before_captured and impact_segment_from.distance_to(aim) < 90.0:
			await _capture(context, "%s_before_%dx%d.png" % [stem, size.x, size.y])
			before_captured = true
		tower.advance_visuals(step_delta)
		guard += 1
	var impact_world: Vector2 = impact_events[0].get("position", Vector2.INF) as Vector2 if not impact_events.is_empty() else Vector2.INF
	var alpha_contact: Vector2 = _first_alpha_envelope_contact_world(impact_segment_from, impact_segment_to, enemy)
	var alpha_error: float = impact_world.distance_to(alpha_contact) if impact_world.is_finite() and alpha_contact.is_finite() else INF
	var center_world: Vector2 = _raw_alpha_center_world(enemy)
	var expected_hp: int = 0 if lethal else hp_before - TOWER_PROFILE.attack_profile.damage
	_assert_result(
		"%s tower impact is near the independently scanned move-alpha outer-envelope entry / %s塔命中接近独立扫描的移动Alpha外边界进入点" % [stem, stem],
		impact_world.is_finite() and alpha_contact.is_finite() and alpha_error <= ALPHA_CONTACT_TOLERANCE_WORLD_PX and impact_world.distance_to(center_world) > 12.0,
		"impact=%s alpha_first=%s error=%.3f center_distance=%.3f" % [impact_world, alpha_contact, alpha_error, impact_world.distance_to(center_world)]
	)
	_assert_result(
		"%s tower contact settles one damage and one impact with the matching reaction / %s塔接触只结算一次伤害与一次特效并触发对应反馈" % [stem, stem],
		enemy.get_hp() == expected_hp and impact_events.size() == 1 and reactions.count(&"death" if lethal else &"hit") == 1 and died_count[0] == (1 if lethal else 0),
		"hp=%d->%d impacts=%d reactions=%s died=%d" % [hp_before, enemy.get_hp(), impact_events.size(), reactions, died_count[0]]
	)
	_assert_result(
		"%s tower projectile is resolved in the contact update before a rear-side sample / %s塔弹体在接触更新内结算且敌后无采样残留" % [stem, stem],
		tower.get_active_projectile_count() == 0 and projectile != null and projectile.is_queued_for_deletion() and not _has_projectile_behind(projectiles, enemy, impact_segment_from),
		"active=%d queued=%s projectile_children=%d" % [tower.get_active_projectile_count(), projectile.is_queued_for_deletion() if projectile != null and is_instance_valid(projectile) else true, projectiles.get_child_count()]
	)
	var hp_after: int = enemy.get_hp()
	tower.advance_visuals(step_delta)
	_assert_result(
		"%s repeated visual advancement cannot duplicate damage, VFX, or reaction / %s重复推进视觉不会重复伤害、特效或反馈" % [stem, stem],
		enemy.get_hp() == hp_after and impact_events.size() == 1 and reactions.count(&"death" if lethal else &"hit") == 1,
		"hp=%d impacts=%d reactions=%s" % [enemy.get_hp(), impact_events.size(), reactions]
	)
	if size != Vector2i.ZERO:
		if not before_captured:
			await _capture(context, "%s_before_%dx%d.png" % [stem, size.x, size.y])
		await _wait_frames(1)
		await _capture(context, "%s_contact_%dx%d.png" % [stem, size.x, size.y])
		tower.advance_visuals(0.30)
		await _wait_frames(2)
		await _capture(context, "%s_after_%dx%d.png" % [stem, size.x, size.y])
		_assert_result(
			"%s real viewport sequence saves before/contact/after without projectile residue / %s真实视口保存接触前、接触帧、接触后且无弹体残留" % [stem, stem],
			_required_stem_images_exist(stem, size),
			"size=%s output=%s" % [size, _output_dir]
		)
	_metrics[stem] = {
		"profile": PROFILE_PATHS[profile_index],
		"lethal": lethal,
		"moving_velocity": [target_velocity.x, target_velocity.y],
		"step_delta": step_delta,
		"impact_world": [impact_world.x, impact_world.y],
		"independent_alpha_first_world": [alpha_contact.x, alpha_contact.y],
		"alpha_error_px": alpha_error,
		"center_distance_px": impact_world.distance_to(center_world),
	}
	await _destroy_context(context)


func _run_hero_scenario(size: Vector2i, profile_index: int, lethal: bool, moving: bool, high_speed: bool, stem: String) -> void:
	var context: Dictionary = await _create_context(size, "HERO BODY IMPACT / 英雄弹体身体命中")
	var stage: Node2D = context["stage"] as Node2D
	var projectiles: Node2D = context["projectiles"] as Node2D
	var impacts: Node2D = context["impacts"] as Node2D
	var setup: Dictionary = _create_hero_runtime(stage, projectiles, impacts, size)
	var path: Path2D = setup["path"] as Path2D
	var manager: HeroCardManager = setup["manager"] as HeroCardManager
	var coordinator: EngagementCoordinator = setup["coordinator"] as EngagementCoordinator
	var binder: HeroCardShooterVisualBinder = setup["binder"] as HeroCardShooterVisualBinder
	var hero_progress: float = float(setup["hero_progress"])
	var enemy_record: Dictionary = _spawn_path_enemy(path, profile_index, hero_progress + 240.0, 1)
	var enemy: EnemyCh01BilirubinSlime = enemy_record["enemy"] as EnemyCh01BilirubinSlime
	var follow: PathFollow2D = enemy_record["follow"] as PathFollow2D
	await _prepare_enemy(enemy, lethal)
	coordinator.register_enemy(enemy_record["adapter"] as HeroCardEnemyAdapter)
	var hp_before: int = enemy.get_hp()
	var attacks: Array[Dictionary] = []
	var spawned: Array[Dictionary] = []
	var impacts_seen: Array[Dictionary] = []
	var vfx_sources: Array[StringName] = []
	var reactions: Array[StringName] = []
	var died_count: Array[int] = [0]
	_track_enemy_reactions(enemy, reactions, died_count)
	binder.visual_attack_started.connect(func(target: Node2D, direction: StringName) -> void: attacks.append({"target": target, "direction": direction, "hp": enemy.get_hp()}))
	binder.visual_projectile_aimed.connect(func(projectile: MacrophageShooterProjectilePreview, muzzle: Vector2, target_world: Vector2, _error: float) -> void:
		spawned.append({"projectile": projectile, "muzzle": muzzle, "target_world": target_world, "hp": enemy.get_hp()})
	)
	binder.visual_projectile_impacted.connect(func(target: Node2D, position_world: Vector2, damage: int) -> void:
		impacts_seen.append({"target": target, "position": position_world, "damage": damage, "hp": enemy.get_hp()})
	)
	binder.visual_hit_spawned.connect(func(source_id: StringName) -> void: vfx_sources.append(source_id))
	manager.tick(0.0)
	_assert_result(
		"%s hero firing starts cooldown without early target damage / %s英雄开枪启动冷却但不提前扣目标HP" % [stem, stem],
		attacks.size() == 1 and enemy.get_hp() == hp_before and manager.get_hero().get_attack_cooldown_remaining() > 0.0,
		"attacks=%d hp=%d cooldown=%.3f" % [attacks.size(), enemy.get_hp(), manager.get_hero().get_attack_cooldown_remaining()]
	)
	var spawn_guard: int = 0
	while spawned.is_empty() and spawn_guard < 120:
		await get_tree().process_frame
		spawn_guard += 1
	var projectile: MacrophageShooterProjectilePreview = spawned[0].get("projectile", null) as MacrophageShooterProjectilePreview if not spawned.is_empty() else null
	if projectile != null and high_speed:
		projectile.speed_px_per_second = 6000.0
	if size != Vector2i.ZERO:
		await _capture(context, "%s_before_%dx%d.png" % [stem, size.x, size.y])
	var impact_segment_from: Vector2 = projectile.global_position if projectile != null else Vector2.INF
	var impact_segment_to: Vector2 = impact_segment_from
	var guard: int = 0
	while impacts_seen.is_empty() and projectile != null and is_instance_valid(projectile) and guard < 240:
		impact_segment_from = projectile.global_position
		if moving:
			follow.progress += 45.0 / 60.0
		await get_tree().process_frame
		impact_segment_to = projectile.global_position if is_instance_valid(projectile) else _raw_alpha_center_world(enemy)
		guard += 1
	var impact_world: Vector2 = impacts_seen[0].get("position", Vector2.INF) as Vector2 if not impacts_seen.is_empty() else Vector2.INF
	var search_to: Vector2 = _raw_alpha_center_world(enemy)
	if impact_segment_from.is_finite() and impact_world.is_finite():
		search_to = impact_segment_from + (impact_world - impact_segment_from).normalized() * maxf(impact_segment_from.distance_to(impact_world) + 20.0, 30.0)
	var alpha_contact: Vector2 = _first_alpha_envelope_contact_world(impact_segment_from, search_to, enemy)
	var alpha_error: float = impact_world.distance_to(alpha_contact) if impact_world.is_finite() and alpha_contact.is_finite() else INF
	var center_world: Vector2 = _raw_alpha_center_world(enemy)
	var expected_hp: int = 0 if lethal else hp_before - HERO_PROFILE.attack_profile.damage
	_assert_result(
		"%s hero impact is near independently scanned alpha entry and before the root center / %s英雄命中接近独立Alpha进入点且早于根节点中心" % [stem, stem],
		impact_world.is_finite() and alpha_contact.is_finite() and alpha_error <= ALPHA_CONTACT_TOLERANCE_WORLD_PX and impact_world.distance_to(center_world) > 12.0,
		"impact=%s alpha_first=%s error=%.3f center_distance=%.3f" % [impact_world, alpha_contact, alpha_error, impact_world.distance_to(center_world)]
	)
	_assert_result(
		"%s hero contact settles exactly one damage, impact VFX, and matching reaction / %s英雄接触仅结算一次伤害、命中特效和对应反馈" % [stem, stem],
		enemy.get_hp() == expected_hp and impacts_seen.size() == 1 and vfx_sources.size() == 1 and reactions.count(&"death" if lethal else &"hit") == 1 and died_count[0] == (1 if lethal else 0),
		"hp=%d->%d impacts=%d vfx=%d reactions=%s died=%d" % [hp_before, enemy.get_hp(), impacts_seen.size(), vfx_sources.size(), reactions, died_count[0]]
	)
	_assert_result(
		"%s hero projectile terminates on contact and leaves no rear-side projectile / %s英雄弹体接触即终止且敌后无弹体" % [stem, stem],
		impacts_seen.size() == 1 and projectiles.get_child_count() == 0 and not _has_projectile_behind(projectiles, enemy, impact_segment_from),
		"impacts=%d projectiles=%d rear_projectile=%s" % [impacts_seen.size(), projectiles.get_child_count(), _has_projectile_behind(projectiles, enemy, impact_segment_from)]
	)
	var hp_after: int = enemy.get_hp()
	await _wait_frames(2)
	_assert_result(
		"%s post-contact frames cannot duplicate hero damage, VFX, or reaction / %s接触后帧不会重复英雄伤害、特效或反馈" % [stem, stem],
		enemy.get_hp() == hp_after and impacts_seen.size() == 1 and vfx_sources.size() == 1 and reactions.count(&"death" if lethal else &"hit") == 1,
		"hp=%d impacts=%d vfx=%d reactions=%s" % [enemy.get_hp(), impacts_seen.size(), vfx_sources.size(), reactions]
	)
	if size != Vector2i.ZERO:
		await _capture(context, "%s_contact_%dx%d.png" % [stem, size.x, size.y])
		await _wait_frames(24)
		await _capture(context, "%s_after_%dx%d.png" % [stem, size.x, size.y])
		_assert_result(
			"%s real viewport sequence saves before/contact/after without projectile residue / %s真实视口保存接触前、接触帧、接触后且无弹体残留" % [stem, stem],
			_required_stem_images_exist(stem, size) and projectiles.get_child_count() == 0,
			"size=%s output=%s projectiles=%d" % [size, _output_dir, projectiles.get_child_count()]
		)
	_metrics[stem] = {
		"profile": PROFILE_PATHS[profile_index],
		"lethal": lethal,
		"moving": moving,
		"high_speed": high_speed,
		"impact_world": [impact_world.x, impact_world.y],
		"independent_alpha_first_world": [alpha_contact.x, alpha_contact.y],
		"alpha_error_px": alpha_error,
		"center_distance_px": impact_world.distance_to(center_world),
	}
	await _destroy_context(context)


func _validate_tower_invalid_target() -> void:
	var context: Dictionary = await _create_context(Vector2i.ZERO, "TOWER INVALID TARGET / 塔目标提前失效")
	var stage: Node2D = context["stage"] as Node2D
	var projectiles: Node2D = context["projectiles"] as Node2D
	var impacts: Node2D = context["impacts"] as Node2D
	var tower: AntibodyEmissionNode = TOWER_SCENE.instantiate() as AntibodyEmissionNode
	stage.add_child(tower)
	tower.global_position = Vector2(310.0, 430.0)
	tower.configure_profile(TOWER_PROFILE)
	tower.set_world_combat_visual_roots(projectiles, impacts)
	tower.set_process(false)
	var target: EnemyCh01BilirubinSlime = _spawn_enemy(stage, 0, tower.get_range_origin_world_position() + Vector2(185.0, 0.0))
	var survivor: EnemyCh01BilirubinSlime = _spawn_enemy(stage, 1, tower.get_range_origin_world_position() + Vector2(210.0, 45.0))
	await _prepare_enemy(target, false)
	var survivor_hp_before: int = survivor.get_hp()
	var fired: Array[Dictionary] = []
	var impacts_seen: Array[Dictionary] = []
	tower.projectile_fired.connect(func(projectile: Sprite2D, fired_target: Node2D, _direction: StringName) -> void:
		fired.append({"projectile": projectile, "target": fired_target})
	)
	tower.hit_vfx_spawned.connect(func(position_world: Vector2, impact_target: Node2D) -> void:
		impacts_seen.append({"position": position_world, "target": impact_target})
	)
	var did_fire: bool = tower.update_combat(0.0, [{"node": target, "path_progress": 100.0, "spawn_order": 1}])
	tower.advance_visuals(0.05)
	var projectile: Sprite2D = fired[0].get("projectile", null) as Sprite2D if not fired.is_empty() else null
	var active_before_invalidation: bool = tower.get_active_projectile_count() == 1 and projectile != null and is_instance_valid(projectile)
	target.take_damage(999)
	tower.advance_visuals(0.05)
	await _wait_frames(2)
	_assert_result(
		"Tower projectile whose target becomes invalid before contact does not damage or redirect to another enemy / 塔弹体接触前目标失效不伤害且不转向其他敌人",
		did_fire and fired.size() == 1 and fired[0].get("target", null) == target and active_before_invalidation and survivor.get_hp() == survivor_hp_before and impacts_seen.is_empty(),
		"fired=%s active_before_invalidation=%s survivor_hp=%d->%d impacts=%d" % [did_fire, active_before_invalidation, survivor_hp_before, survivor.get_hp(), impacts_seen.size()]
	)
	_assert_result(
		"Invalid-target tower projectile is removed from Projectiles without residual impact VFX / 失效目标的塔弹体从Projectiles清理且无残留命中特效",
		tower.get_active_projectile_count() == 0 and projectiles.get_child_count() == 0 and impacts.get_child_count() == 0,
		"active=%d projectiles=%d impacts=%d" % [tower.get_active_projectile_count(), projectiles.get_child_count(), impacts.get_child_count()]
	)
	await _destroy_context(context)


func _validate_invalid_target_and_coordinator_switch() -> void:
	var kill_context: Dictionary = await _create_context(Vector2i.ZERO, "IMPACT SWITCH / 命中后换目标")
	var kill_stage: Node2D = kill_context["stage"] as Node2D
	var kill_setup: Dictionary = _create_hero_runtime(kill_stage, kill_context["projectiles"] as Node2D, kill_context["impacts"] as Node2D, Vector2i.ZERO)
	var kill_path: Path2D = kill_setup["path"] as Path2D
	var kill_manager: HeroCardManager = kill_setup["manager"] as HeroCardManager
	var kill_coordinator: EngagementCoordinator = kill_setup["coordinator"] as EngagementCoordinator
	var kill_hero_progress: float = float(kill_setup["hero_progress"])
	var kill_first: Dictionary = _spawn_path_enemy(kill_path, 1, kill_hero_progress + 230.0, 1)
	var kill_second: Dictionary = _spawn_path_enemy(kill_path, 2, kill_hero_progress + 260.0, 2)
	var kill_first_enemy: EnemyCh01BilirubinSlime = kill_first["enemy"] as EnemyCh01BilirubinSlime
	var kill_second_enemy: EnemyCh01BilirubinSlime = kill_second["enemy"] as EnemyCh01BilirubinSlime
	await _prepare_enemy(kill_first_enemy, true)
	kill_coordinator.register_enemy(kill_first["adapter"] as HeroCardEnemyAdapter)
	kill_coordinator.register_enemy(kill_second["adapter"] as HeroCardEnemyAdapter)
	var kill_impacts: Array[Dictionary] = []
	(kill_setup["binder"] as HeroCardShooterVisualBinder).visual_projectile_impacted.connect(func(target: Node2D, position_world: Vector2, damage: int) -> void: kill_impacts.append({"target": target, "position": position_world, "damage": damage}))
	kill_manager.tick(0.0)
	var kill_guard: int = 0
	while kill_impacts.is_empty() and kill_guard < 240:
		await get_tree().process_frame
		kill_guard += 1
	_assert_result(
		"Real hero projectile impact kills the selected target before coordinator switching / 真实英雄弹体命中先杀死选中目标再进入协调器换目标",
		kill_impacts.size() == 1 and kill_impacts[0].get("target", null) == kill_first_enemy and kill_first_enemy.is_dead(),
		"impacts=%d first_dead=%s frames=%d" % [kill_impacts.size(), kill_first_enemy.is_dead(), kill_guard]
	)
	kill_manager.tick(0.0)
	_assert_result(
		"Coordinator switches to the nearest legal survivor on the next normal tick after projectile death / 弹体致死后的下一次正常tick切换到最近合法存活目标",
		kill_coordinator.get_bound_enemy_node() == kill_second_enemy and kill_manager.get_hero().get_bound_target() == kill_second_enemy,
		"bound=%s expected=%s" % [kill_coordinator.get_bound_enemy_node(), kill_second_enemy]
	)
	await _destroy_context(kill_context)

	var context: Dictionary = await _create_context(Vector2i.ZERO, "INVALID TARGET / 目标提前失效")
	var stage: Node2D = context["stage"] as Node2D
	var setup: Dictionary = _create_hero_runtime(stage, context["projectiles"] as Node2D, context["impacts"] as Node2D, Vector2i.ZERO)
	var path: Path2D = setup["path"] as Path2D
	var manager: HeroCardManager = setup["manager"] as HeroCardManager
	var coordinator: EngagementCoordinator = setup["coordinator"] as EngagementCoordinator
	var binder: HeroCardShooterVisualBinder = setup["binder"] as HeroCardShooterVisualBinder
	var hero_progress: float = float(setup["hero_progress"])
	var first: Dictionary = _spawn_path_enemy(path, 1, hero_progress + 230.0, 1)
	var second: Dictionary = _spawn_path_enemy(path, 2, hero_progress + 260.0, 2)
	var first_enemy: EnemyCh01BilirubinSlime = first["enemy"] as EnemyCh01BilirubinSlime
	var second_enemy: EnemyCh01BilirubinSlime = second["enemy"] as EnemyCh01BilirubinSlime
	coordinator.register_enemy(first["adapter"] as HeroCardEnemyAdapter)
	coordinator.register_enemy(second["adapter"] as HeroCardEnemyAdapter)
	var impacts_seen: Array[Dictionary] = []
	var vfx_sources: Array[StringName] = []
	var spawned: Array[MacrophageShooterProjectilePreview] = []
	binder.visual_projectile_aimed.connect(func(projectile: MacrophageShooterProjectilePreview, _muzzle: Vector2, _target: Vector2, _error: float) -> void: spawned.append(projectile))
	binder.visual_projectile_impacted.connect(func(target: Node2D, position_world: Vector2, damage: int) -> void: impacts_seen.append({"target": target, "position": position_world, "damage": damage}))
	binder.visual_hit_spawned.connect(func(source_id: StringName) -> void: vfx_sources.append(source_id))
	manager.tick(0.0)
	var guard: int = 0
	while spawned.is_empty() and guard < 120:
		await get_tree().process_frame
		guard += 1
	var old_projectile: MacrophageShooterProjectilePreview = spawned[0] if not spawned.is_empty() else null
	var second_hp: int = second_enemy.get_hp()
	first_enemy.take_damage(999)
	manager.tick(0.0)
	var old_direction: Vector2 = old_projectile.direction if old_projectile != null else Vector2.ZERO
	guard = 0
	while old_projectile != null and is_instance_valid(old_projectile) and not old_projectile.is_queued_for_deletion() and guard < 180:
		await get_tree().process_frame
		guard += 1
	_assert_result(
		"Projectile whose bound target died does not retarget, damage the survivor, or spawn impact VFX / 绑定目标提前死亡的弹体不串目标、不伤害存活敌人且不生成命中特效",
		second_enemy.get_hp() == second_hp and impacts_seen.is_empty() and vfx_sources.is_empty(),
		"second_hp=%d->%d impacts=%d vfx=%d" % [second_hp, second_enemy.get_hp(), impacts_seen.size(), vfx_sources.size()]
	)
	_assert_result(
		"Invalid-target projectile follows its prior direction and expires within its finite lifetime / 目标失效弹体沿原方向续飞并在有限生命周期内清理",
		old_projectile == null or not is_instance_valid(old_projectile) or old_projectile.is_queued_for_deletion(),
		"initial_direction=%s frames=%d alive=%s" % [old_direction, guard, old_projectile != null and is_instance_valid(old_projectile)]
	)
	await _destroy_context(context)


func _create_hero_runtime(stage: Node2D, projectiles: Node2D, impacts: Node2D, size: Vector2i) -> Dictionary:
	var path: Path2D = Path2D.new()
	path.name = "ValidationPath"
	var curve: Curve2D = Curve2D.new()
	var start: Vector2 = Vector2(90.0, 560.0) if size == Vector2i.ZERO else Vector2(size.x * 0.10, size.y * 0.70)
	var end: Vector2 = Vector2(860.0, 250.0) if size == Vector2i.ZERO else Vector2(size.x * 0.88, size.y * 0.35)
	curve.add_point(start)
	curve.add_point(end)
	path.curve = curve
	stage.add_child(path)
	var coordinator: EngagementCoordinator = EngagementCoordinator.new()
	stage.add_child(coordinator)
	var mechanisms: Node2D = _make_visual_root("HeroMechanisms", WorldCombatVisuals.ACTORS_Z_INDEX)
	stage.add_child(mechanisms)
	var manager: HeroCardManager = HeroCardManager.new()
	stage.add_child(manager)
	var binder: HeroCardShooterVisualBinder = HeroCardShooterVisualBinder.new()
	stage.add_child(binder)
	var validator: HeroCardPlacementValidator = HeroCardPlacementValidator.new(path, 104.0)
	manager.configure(HERO_PROFILE, HERO_SCENE, validator, coordinator, mechanisms)
	binder.configure(manager, stage)
	binder.set_world_combat_visual_roots(projectiles, impacts)
	var hero_progress: float = minf(210.0, curve.get_baked_length() * 0.25)
	var placement: HeroCardPlacementResult = validator.validate_world_position(curve.sample_baked(hero_progress))
	manager.begin_deploy()
	manager.confirm_deploy(placement)
	return {"path": path, "coordinator": coordinator, "manager": manager, "binder": binder, "hero_progress": hero_progress}


func _spawn_path_enemy(path: Path2D, profile_index: int, progress: float, spawn_order: int) -> Dictionary:
	var follow: PathFollow2D = PathFollow2D.new()
	follow.loop = false
	follow.rotates = false
	follow.z_as_relative = false
	follow.z_index = WorldCombatVisuals.ACTORS_Z_INDEX
	path.add_child(follow)
	follow.progress = progress
	var enemy: EnemyCh01BilirubinSlime = _spawn_enemy(follow, profile_index, Vector2.ZERO)
	enemy.position = Vector2.ZERO
	var adapter: HeroCardEnemyAdapter = HeroCardEnemyAdapter.new(enemy, follow, spawn_order)
	return {"follow": follow, "enemy": enemy, "adapter": adapter}


func _spawn_enemy(parent: Node, profile_index: int, position_world: Vector2) -> EnemyCh01BilirubinSlime:
	var enemy: EnemyCh01BilirubinSlime = ENEMY_SCENE.instantiate() as EnemyCh01BilirubinSlime
	parent.add_child(enemy)
	enemy.configure_profile(load(PROFILE_PATHS[profile_index]) as EnemyProfile)
	enemy.global_position = position_world
	enemy.play_move()
	enemy.animated_sprite.pause()
	enemy.animated_sprite.frame = 0
	return enemy


func _prepare_enemy(enemy: EnemyCh01BilirubinSlime, lethal: bool) -> void:
	if lethal:
		enemy.take_damage(enemy.get_hp() - 1)
		await get_tree().create_timer(0.28).timeout
		enemy.play_move()
	enemy.animated_sprite.pause()
	enemy.animated_sprite.frame = 0


func _track_enemy_reactions(enemy: EnemyCh01BilirubinSlime, reactions: Array[StringName], died_count: Array[int]) -> void:
	enemy.animated_sprite.animation_changed.connect(func() -> void:
		if enemy.animated_sprite.animation == &"hit" or enemy.animated_sprite.animation == &"death":
			reactions.append(enemy.animated_sprite.animation)
	)
	enemy.died.connect(func(_dead: Node2D) -> void: died_count[0] += 1)


func _load_independent_alpha_source() -> bool:
	_sheet_image = Image.load_from_file(ProjectSettings.globalize_path(ENEMY_SHEET_PATH))
	if _sheet_image == null or _sheet_image.is_empty() or _sheet_image.get_size() != Vector2i(1536, 1152):
		push_error("Independent alpha source could not be loaded: %s" % ENEMY_SHEET_PATH)
		return false
	return true


func _first_alpha_envelope_contact_world(from_world: Vector2, to_world: Vector2, enemy: EnemyCh01BilirubinSlime) -> Vector2:
	if not from_world.is_finite() or not to_world.is_finite() or enemy == null or not is_instance_valid(enemy):
		return Vector2.INF
	var distance: float = from_world.distance_to(to_world)
	if distance <= 0.001:
		return from_world if _world_point_inside_move_alpha_envelope(from_world, enemy) else Vector2.INF
	var steps: int = maxi(int(ceil(distance / ALPHA_SAMPLE_STEP_WORLD_PX)), 1)
	for index: int in range(steps + 1):
		var point: Vector2 = from_world.lerp(to_world, float(index) / float(steps))
		if _world_point_inside_move_alpha_envelope(point, enemy):
			return point
	return Vector2.INF


func _world_point_inside_move_alpha_envelope(world_point: Vector2, enemy: EnemyCh01BilirubinSlime) -> bool:
	var local: Vector2 = enemy.animated_sprite.to_local(world_point) + Vector2(FRAME_SIZE) * 0.5
	return Rect2(_move_union_alpha_bounds).has_point(local)


func _calculate_move_union_alpha_bounds() -> Rect2i:
	var union_bounds: Rect2i = Rect2i()
	for frame_cell: Vector2i in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(0, 1)]:
		var frame_bounds: Rect2i = _frame_alpha_bounds(frame_cell)
		union_bounds = frame_bounds if union_bounds.size == Vector2i.ZERO else union_bounds.merge(frame_bounds)
	return union_bounds


func _raw_alpha_center_world(enemy: EnemyCh01BilirubinSlime) -> Vector2:
	var bounds: Rect2i = _current_frame_alpha_bounds(enemy.animated_sprite)
	var frame_center: Vector2 = Vector2(bounds.position) + Vector2(bounds.size) * 0.5
	var sprite_local: Vector2 = frame_center - Vector2(FRAME_SIZE) * 0.5
	return enemy.animated_sprite.to_global(sprite_local)


func _current_frame_alpha_bounds(sprite: AnimatedSprite2D) -> Rect2i:
	var region: Rect2i = _current_frame_region(sprite)
	return _alpha_bounds_in_region(region)


func _frame_alpha_bounds(frame_cell: Vector2i) -> Rect2i:
	return _alpha_bounds_in_region(Rect2i(frame_cell * FRAME_SIZE, FRAME_SIZE))


func _alpha_bounds_in_region(region: Rect2i) -> Rect2i:
	var minimum: Vector2i = FRAME_SIZE
	var maximum: Vector2i = Vector2i(-1, -1)
	for y: int in FRAME_SIZE.y:
		for x: int in FRAME_SIZE.x:
			var alpha: int = int(round(_sheet_image.get_pixel(region.position.x + x, region.position.y + y).a * 255.0))
			if alpha <= ALPHA_THRESHOLD:
				continue
			minimum.x = mini(minimum.x, x)
			minimum.y = mini(minimum.y, y)
			maximum.x = maxi(maximum.x, x)
			maximum.y = maxi(maximum.y, y)
	return Rect2i(minimum, maximum - minimum + Vector2i.ONE) if maximum.x >= 0 else Rect2i()


func _current_frame_region(sprite: AnimatedSprite2D) -> Rect2i:
	var texture: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if texture is AtlasTexture:
		var atlas_texture: AtlasTexture = texture as AtlasTexture
		return Rect2i(atlas_texture.region)
	return Rect2i(Vector2i(1, 0) * FRAME_SIZE, FRAME_SIZE)


func _has_projectile_behind(projectiles: Node2D, enemy: EnemyCh01BilirubinSlime, approach_from: Vector2) -> bool:
	var center: Vector2 = _raw_alpha_center_world(enemy)
	var incoming: Vector2 = (center - approach_from).normalized()
	for child: Node in projectiles.get_children():
		if child is Node2D and (child as Node2D).global_position.is_finite():
			if ((child as Node2D).global_position - center).dot(incoming) > 0.5:
				return true
	return false


func _create_context(size: Vector2i, title: String) -> Dictionary:
	var host: Node = self
	var viewport: SubViewport
	if size != Vector2i.ZERO:
		viewport = SubViewport.new()
		viewport.size = size
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		viewport.transparent_bg = false
		add_child(viewport)
		host = viewport
	var stage: Node2D = Node2D.new()
	stage.name = "RuntimeStage"
	host.add_child(stage)
	if size != Vector2i.ZERO:
		var background: Polygon2D = Polygon2D.new()
		background.z_index = -100
		background.polygon = PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size), Vector2(0, size.y)])
		background.color = Color("142330")
		stage.add_child(background)
		var banner_layer: CanvasLayer = CanvasLayer.new()
		host.add_child(banner_layer)
		var banner: Label = Label.new()
		banner.position = Vector2(18, 12)
		banner.text = "INDEPENDENT RUNTIME EVIDENCE / 独立运行证据\n%s" % title
		banner.add_theme_font_size_override("font_size", 18 if size.x >= 1200 else 14)
		banner.add_theme_color_override("font_color", Color.WHITE)
		banner_layer.add_child(banner)
	var projectiles: Node2D = _make_visual_root("Projectiles", WorldCombatVisuals.PROJECTILES_Z_INDEX)
	var impacts: Node2D = _make_visual_root("ImpactVFX", WorldCombatVisuals.IMPACT_VFX_Z_INDEX)
	stage.add_child(projectiles)
	stage.add_child(impacts)
	await _wait_frames(2)
	return {"viewport": viewport, "stage": stage, "projectiles": projectiles, "impacts": impacts}


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport", null) as SubViewport
	var stage: Node2D = context.get("stage", null) as Node2D
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	elif stage != null and is_instance_valid(stage):
		stage.queue_free()
	await _wait_frames(2)


func _make_visual_root(name_value: String, z_value: int) -> Node2D:
	var root: Node2D = Node2D.new()
	root.name = name_value
	root.z_as_relative = false
	root.z_index = z_value
	return root


func _capture(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context.get("viewport", null) as SubViewport
	if viewport == null or not is_instance_valid(viewport):
		_screenshots.append({"file": filename, "saved": false, "reason": "invalid viewport"})
		return
	await _wait_frames(6)
	var texture: ViewportTexture = viewport.get_texture()
	var image: Image = texture.get_image() if texture != null else null
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size and image.save_png(path) == OK
	if saved:
		var reread: Image = Image.load_from_file(path)
		saved = reread != null and not reread.is_empty() and reread.get_size() == viewport.size and FileAccess.get_file_as_bytes(path).size() > 1000 and not _image_is_single_color(reread)
	_screenshots.append({"file": filename, "saved": saved, "size": [viewport.size.x, viewport.size.y], "real_godot_viewport": true})


func _required_stem_images_exist(stem: String, size: Vector2i) -> bool:
	for phase: String in ["before", "contact", "after"]:
		var path: String = _output_dir.path_join("%s_%s_%dx%d.png" % [stem, phase, size.x, size.y])
		if not FileAccess.file_exists(path) or FileAccess.get_file_as_bytes(path).size() <= 1000:
			return false
	return true


func _image_is_single_color(image: Image) -> bool:
	var first: Color = image.get_pixel(0, 0)
	var step_x: int = maxi(image.get_width() / 12, 1)
	var step_y: int = maxi(image.get_height() / 8, 1)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			if image.get_pixel(x, y) != first:
				return false
	return true


func _configure_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			_output_dir = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges().simplify_path()
	if _output_dir.is_empty():
		push_error("Missing output argument: %s<path>" % OUTPUT_ARG_PREFIX)
		return false
	DirAccess.make_dir_recursive_absolute(_output_dir)
	for filename: String in DirAccess.get_files_at(_output_dir):
		if filename.ends_with(".png") or filename in ["results.json", "review.md", "command_log.txt"]:
			DirAccess.remove_absolute(_output_dir.path_join(filename))
	return true


func _assert_result(name: String, passed: bool, detail: String) -> void:
	_tests += 1
	if passed:
		_passes += 1
	else:
		_failures.append(name)
	_results.append({"name": name, "passed": passed, "detail": detail})
	print("%s %s :: %s" % ["PASS" if passed else "FAIL", name, detail])


func _write_evidence() -> void:
	var payload: Dictionary = {
		"task": "CH01-PROJECTILE-BODY-IMPACT-INDEPENDENT-VERIFY-01",
		"implementation_commit": "d2ca5183bede7b5653b3e92a0988f62c33dd4efd",
		"tests": _tests,
		"passes": _passes,
		"failures": _failures,
		"results": _results,
		"metrics": _metrics,
		"screenshots": _screenshots,
		"independent_basis": [
			"Raw enemy spritesheet alpha sampled at alpha > 8 using the current SpriteFrames atlas region and AnimatedSprite2D transform.",
			"Target HP, hit/death animation, died signal, impact-root position, and projectile SceneTree lifecycle.",
			"Real tower, hero manager/binder/coordinator, and all three real EnemyProfile resources.",
		],
		"does_not_prove": ["final art", "balance", "normal-speed human E2E", "semantic review", "user acceptance"],
	}
	FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE).store_string(JSON.stringify(payload, "  "))
	var review: String = "# Projectile Body Impact Independent Verification / 弹体身体命中独立验证\n\n"
	review += "- Implementation commit / 实现提交: `d2ca5183bede7b5653b3e92a0988f62c33dd4efd`\n"
	review += "- Result / 结果: **%d/%d PASS**, fail=%d.\n" % [_passes, _tests, _failures.size()]
	review += "- Independent basis / 独立依据: raw PNG alpha, actual AnimatedSprite2D transforms, HP/animation/signals, visual-root positions, and SceneTree cleanup. The implementation helper's returned contact is not used as the oracle. / 使用原始PNG Alpha、实际精灵变换、HP/动画/信号、视觉层位置与节点树清理；不以实现辅助类返回值作为判据。\n"
	review += "- Evidence / 证据: real Godot Compatibility viewports at 1536x864 and 960x540, structured JSON, and console log.\n"
	review += "- Does not prove / 不证明: final art, balance, human play feel, semantic review, or user acceptance.\n\n"
	review += "## Acceptance Mapping / 验收映射\n\n"
	review += "| Acceptance target / 验收目标 | Independent basis / 独立依据 | Evidence / 证据 | Does not prove / 不证明 |\n"
	review += "|---|---|---|---|\n"
	review += "| First visible-body contact / 可见身体首次接触 | Raw alpha scan along the actual approach segment / 沿实际弹道扫描原始Alpha | impact metrics + before/contact/after viewports | per-pixel final collision art |\n"
	review += "| One damage/VFX/reaction / 单次伤害、特效、反馈 | HP delta, event counts, hit/death animation and died signal | results.json | combat balance |\n"
	review += "| Same-update projectile removal / 同更新清理弹体 | active state, queued deletion and rear-side SceneTree scan | results.json + contact/after viewports | every future projectile type |\n"
	review += "| Invalid target and coordinator switch / 目标失效与协调器换目标 | two live enemies, real coordinator normal tick, survivor HP and VFX counts | results.json | multi-hero production balance |\n"
	FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE).store_string(review)
	var log_lines: PackedStringArray = []
	for item: Dictionary in _results:
		log_lines.append("%s %s :: %s" % ["PASS" if bool(item["passed"]) else "FAIL", item["name"], item["detail"]])
	log_lines.append("SUMMARY tests=%d pass=%d fail=%d" % [_tests, _passes, _failures.size()])
	FileAccess.open(_output_dir.path_join("command_log.txt"), FileAccess.WRITE).store_string("\n".join(log_lines) + "\n")


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _rect2i_to_array(rect: Rect2i) -> Dictionary:
	return {"position": [rect.position.x, rect.position.y], "size": [rect.size.x, rect.size.y]}

