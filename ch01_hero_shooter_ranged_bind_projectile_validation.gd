extends Node

const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const ENGAGED_ENEMY_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const HERO_SCENE: PackedScene = preload("res://hero_card_graybox_actor.tscn")
const VISUAL_SCENE: PackedScene = preload("res://macrophage_shooter_runtime_actor.tscn")
const OUTPUT_ARGUMENT_PREFIX: String = "--ch01-hero-shooter-ranged-output="
const EXPECTED_TEST_COUNT: int = 22
const EPSILON: float = 0.01
const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)

var _test_count: int = 0
var _pass_count: int = 0
var _failures: Array[String] = []
var _evidence: Array[Dictionary] = []
var _projectile_timeline: Dictionary = {}
var _output_directory: String = "res://docs/screenshots/ch01_hero_shooter_ranged_bind_projectile_01"


class ValidationEnemy:
	extends Node2D

	var hp: int = 30
	var attack_calls: int = 0
	var enemy_profile: EnemyProfile = ENGAGED_ENEMY_PROFILE

	func take_damage(amount: int) -> void:
		hp = maxi(hp - maxi(amount, 0), 0)
		queue_redraw()

	func is_alive() -> bool:
		return hp > 0

	func is_dead() -> bool:
		return not is_alive()

	func play_attack() -> void:
		attack_calls += 1

	func get_enemy_profile() -> EnemyProfile:
		return enemy_profile

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 18.0, Color("#df6e72"), true)
		draw_circle(Vector2.ZERO, 18.0, Color("#ffe8e8"), false, 2.0, true)


class EvidenceField:
	extends Node2D

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(1536.0, 864.0)), Color("#1f3b3d"), true)
		draw_line(Vector2(96.0, 432.0), Vector2(1440.0, 432.0), Color("#6f6557"), 90.0, true)
		draw_line(Vector2(96.0, 432.0), Vector2(1440.0, 432.0), Color("#d2bb79"), 70.0, true)
		draw_line(Vector2(96.0, 432.0), Vector2(1440.0, 432.0), Color("#fff0a9"), 2.0, true)


class ProcessTimelineProbe:
	extends Node

	var visual_actor: MacrophageShooterRuntimeActor
	var observed: Dictionary
	var accumulated_process_seconds: float = 0.0
	var samples: Array[Dictionary] = []

	func configure(actor: MacrophageShooterRuntimeActor, event_store: Dictionary) -> void:
		visual_actor = actor
		observed = event_store
		process_priority = 100

	func _process(delta: float) -> void:
		var safe_delta: float = maxf(delta, 0.0)
		accumulated_process_seconds += safe_delta
		samples.append({
			"step": samples.size() + 1,
			"delta_s": safe_delta,
			"cumulative_s": accumulated_process_seconds,
			"action": String(visual_actor.get_current_action()) if visual_actor != null and is_instance_valid(visual_actor) else "invalid",
			"frame": visual_actor.get_current_frame_index() if visual_actor != null and is_instance_valid(visual_actor) else -1,
			"projectile_events": (observed.get("projectile_events", []) as Array).size(),
		})


func _ready() -> void:
	_output_directory = _resolve_output_directory()
	await _run_validation()


func _run_validation() -> void:
	_assert_result("AttackProfile exposes the locked 360px ranged binding value", HERO_PROFILE.attack_profile != null and HERO_PROFILE.attack_profile.is_valid() and is_equal_approx(HERO_PROFILE.attack_profile.attack_range_px, 360.0), "profile_range=%.3f" % (HERO_PROFILE.attack_profile.attack_range_px if HERO_PROFILE.attack_profile != null else -1.0))
	await _verify_range_boundaries()
	await _verify_targeting_and_engagement()
	await _verify_target_retention_and_switching()
	await _verify_visual_roots_and_d4_muzzles()
	await _verify_d4_first_segment_and_tracking()
	await _capture_targeting_evidence(SIZE_1536, "hero_shooter_targeting_1536x864.png")
	await _capture_targeting_evidence(SIZE_960, "hero_shooter_targeting_960x540.png")
	_assert_result("Stable evidence output includes all required real viewport captures", _required_evidence_exists(), "output=%s" % _output_directory)
	if _test_count != EXPECTED_TEST_COUNT:
		_failures.append("FAIL Fixed acceptance count is preserved | expected=%d actual=%d" % [EXPECTED_TEST_COUNT, _test_count])
		push_error(_failures.back())
	_write_evidence_files()
	print("CH01_HERO_SHOOTER_RANGED_BIND_PROJECTILE tests=%d pass=%d fail=%d" % [_test_count, _pass_count, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() and _test_count == EXPECTED_TEST_COUNT else 1)


func _verify_range_boundaries() -> void:
	for case_data: Dictionary in [
		{"distance": 359.0, "expected": true, "label": "359px"},
		{"distance": 360.0, "expected": true, "label": "360px"},
		{"distance": 361.0, "expected": false, "label": "361px"},
	]:
		var context: Dictionary = _create_context()
		var adapter: HeroCardEnemyAdapter = _spawn_enemy(context, float(case_data["distance"]), 1)
		var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
		coordinator.tick(0.0)
		_assert_result(
			"%s ranged binding boundary matches independent distance math" % String(case_data["label"]),
			(coordinator.get_bound_enemy() == adapter) == bool(case_data["expected"]),
			"distance=%.3f expected=%s bound=%s" % [float(case_data["distance"]), str(case_data["expected"]), str(coordinator.get_bound_enemy() == adapter)]
		)
		_context_free(context)
		await get_tree().process_frame


func _verify_targeting_and_engagement() -> void:
	var targeting_context: Dictionary = _create_context()
	var targeting_adapter: HeroCardEnemyAdapter = _spawn_enemy(targeting_context, 200.0, 1)
	var targeting_coordinator: EngagementCoordinator = targeting_context["coordinator"] as EngagementCoordinator
	var targeting_hero: HeroCardGrayboxActor = (targeting_context["manager"] as HeroCardManager).get_hero()
	var follow: PathFollow2D = targeting_adapter.get_path_follow()
	var hp_before: int = targeting_hero.get_hp()
	var progress_before: float = follow.progress
	targeting_coordinator.tick(1.1)
	follow.progress += 70.0
	targeting_coordinator.tick(0.5)
	_assert_result("360px-only target enters TARGETING without movement pause", targeting_coordinator.get_bound_enemy() == targeting_adapter and targeting_coordinator.get_engaged_enemy() == null and not targeting_adapter.is_movement_paused(), "distance=200 progress=%.3f" % follow.progress)
	_assert_result("Remote target continues along Path2D and cannot retaliate", is_equal_approx(follow.progress - progress_before, 70.0) and targeting_hero.get_hp() == hp_before, "progress_delta=%.3f hp=%d" % [follow.progress - progress_before, targeting_hero.get_hp()])
	_context_free(targeting_context)
	await get_tree().process_frame

	var engagement_context: Dictionary = _create_context()
	var engaged_adapter: HeroCardEnemyAdapter = _spawn_enemy(engagement_context, 70.0, 1)
	var engaged_coordinator: EngagementCoordinator = engagement_context["coordinator"] as EngagementCoordinator
	var engaged_hero: HeroCardGrayboxActor = (engagement_context["manager"] as HeroCardManager).get_hero()
	engaged_coordinator.tick(0.0)
	var other_adapter: HeroCardEnemyAdapter = _spawn_enemy(engagement_context, 65.0, 2)
	var held_progress: float = engaged_adapter.get_path_progress()
	engaged_coordinator.tick(1.0)
	_assert_result("Bound target entering 72px alone is paused near the 54px visibility gap", engaged_coordinator.get_engaged_enemy() == engaged_adapter and engaged_adapter.is_movement_paused() and is_equal_approx(engaged_adapter.get_path_progress(), held_progress), "distance=%.3f held=%.3f" % [engaged_hero.global_position.distance_to(engaged_adapter.get_world_position()), held_progress])
	_assert_result("Only the bound ENGAGED enemy retaliates while other close enemies keep moving", engaged_hero.get_hp() == HERO_PROFILE.hero_max_hp - ENGAGED_ENEMY_PROFILE.get_effective_engaged_attack_damage() and not other_adapter.is_movement_paused(), "hero_hp=%d other_paused=%s" % [engaged_hero.get_hp(), str(other_adapter.is_movement_paused())])
	_context_free(engagement_context)
	await get_tree().process_frame


func _verify_target_retention_and_switching() -> void:
	var retention_context: Dictionary = _create_context()
	var first: HeroCardEnemyAdapter = _spawn_enemy(retention_context, 220.0, 1)
	var coordinator: EngagementCoordinator = retention_context["coordinator"] as EngagementCoordinator
	coordinator.tick(0.0)
	var closer: HeroCardEnemyAdapter = _spawn_enemy(retention_context, 100.0, 2)
	coordinator.tick(0.0)
	_assert_result("A legal current target is retained when another enemy enters 72px", coordinator.get_bound_enemy() == first and coordinator.get_bound_enemy() != closer, "bound_spawn=%d closer_spawn=%d" % [first.get_spawn_order(), closer.get_spawn_order()])
	(first.get_enemy() as ValidationEnemy).take_damage(999)
	coordinator.tick(0.0)
	_assert_result("Dead bound target switches to the nearest legal ranged target", coordinator.get_bound_enemy() == closer and not first.is_movement_paused(), "selected_spawn=%d" % (coordinator.get_bound_enemy().get_spawn_order() if coordinator.get_bound_enemy() != null else -1))
	_context_free(retention_context)
	await get_tree().process_frame

	var range_context: Dictionary = _create_context()
	var departing: HeroCardEnemyAdapter = _spawn_enemy(range_context, 360.0, 1)
	var replacement: HeroCardEnemyAdapter = _spawn_enemy(range_context, 260.0, 2)
	var range_coordinator: EngagementCoordinator = range_context["coordinator"] as EngagementCoordinator
	range_coordinator.tick(0.0)
	departing.get_path_follow().progress += 1.0
	range_coordinator.tick(0.0)
	_assert_result("Target leaving 360px immediately releases and switches to a legal replacement", range_coordinator.get_bound_enemy() == replacement and not departing.is_movement_paused(), "departing_distance=%.3f" % ((range_context["hero_anchor"] as Vector2).distance_to(departing.get_world_position())))
	_context_free(range_context)
	await get_tree().process_frame

	var filter_context: Dictionary = _create_context()
	var claimed: HeroCardEnemyAdapter = _spawn_enemy(filter_context, 80.0, 1)
	claimed.claim_target(999_999)
	var valid: HeroCardEnemyAdapter = _spawn_enemy(filter_context, 140.0, 2)
	var filter_coordinator: EngagementCoordinator = filter_context["coordinator"] as EngagementCoordinator
	filter_coordinator.tick(0.0)
	_assert_result("Claimed-by-other candidates are excluded from ranged selection", filter_coordinator.get_bound_enemy() == valid, "claimed_owner_filtered=true selected=%d" % (filter_coordinator.get_bound_enemy().get_spawn_order() if filter_coordinator.get_bound_enemy() != null else -1))
	_context_free(filter_context)
	await get_tree().process_frame


func _verify_visual_roots_and_d4_muzzles() -> void:
	var viewport: SubViewport = _create_viewport(SIZE_1536)
	var stage: Node2D = Node2D.new()
	viewport.add_child(stage)
	var field: EvidenceField = EvidenceField.new()
	field.z_as_relative = false
	field.z_index = 30
	stage.add_child(field)
	var projectiles: Node2D = _make_visual_root("Projectiles", WorldCombatVisuals.PROJECTILES_Z_INDEX)
	var impacts: Node2D = _make_visual_root("ImpactVFX", WorldCombatVisuals.IMPACT_VFX_Z_INDEX)
	stage.add_child(projectiles)
	stage.add_child(impacts)
	var directions: Array[StringName] = [
		MacrophageShooterRuntimeActor.DIRECTION_NORTH,
		MacrophageShooterRuntimeActor.DIRECTION_SOUTH,
		MacrophageShooterRuntimeActor.DIRECTION_EAST,
		MacrophageShooterRuntimeActor.DIRECTION_WEST,
	]
	var positions: Array[Vector2] = [Vector2(260.0, 310.0), Vector2(700.0, 310.0), Vector2(260.0, 670.0), Vector2(1050.0, 670.0)]
	var muzzle_errors: Array[float] = []
	for index: int in directions.size():
		var actor: MacrophageShooterRuntimeActor = VISUAL_SCENE.instantiate() as MacrophageShooterRuntimeActor
		actor.global_position = positions[index]
		actor.z_as_relative = false
		actor.z_index = WorldCombatVisuals.ACTORS_Z_INDEX
		stage.add_child(actor)
		actor.set_world_combat_visual_roots(projectiles, impacts)
		actor.set_projectile_profile(HERO_PROFILE.attack_profile.projectile_profile)
		actor.set_direction(directions[index])
		actor.play_attack()
		_add_label(stage, "%s F02 / %s枪口" % [String(directions[index]).to_upper(), {&"north":"北", &"south":"南", &"east":"东", &"west":"西"}.get(directions[index], "")], positions[index] + Vector2(-70.0, 125.0), Color.WHITE)
	await get_tree().create_timer(0.145).timeout
	for index: int in directions.size():
		var actor: MacrophageShooterRuntimeActor = stage.get_children().filter(func(node: Node) -> bool: return node is MacrophageShooterRuntimeActor)[index] as MacrophageShooterRuntimeActor
		var expected: Vector2 = _independent_muzzle_world(actor, directions[index])
		muzzle_errors.append(actor.get_last_muzzle_world().distance_to(expected))
	_assert_result("All four F02 muzzle anchors spawn projectiles in the shared Projectiles 47 root", projectiles.get_child_count() == 4 and muzzle_errors.all(func(error: float) -> bool: return error <= EPSILON), "children=%d errors=%s" % [projectiles.get_child_count(), str(muzzle_errors)])
	_assert_result("Hero visual actors, projectiles, and ImpactVFX use the 45/47/48 world layer contract", _all_children_have_z(stage, WorldCombatVisuals.ACTORS_Z_INDEX) and projectiles.z_index == WorldCombatVisuals.PROJECTILES_Z_INDEX and impacts.z_index == WorldCombatVisuals.IMPACT_VFX_Z_INDEX, "actors=45 projectiles=%d impact=%d" % [projectiles.z_index, impacts.z_index])
	_add_label(stage, "D4 F02 MUZZLES / 四向F02枪口\nPROJECTILES 47 / 投射物47", Vector2(540.0, 48.0), Color("#d9f8ff"))
	await get_tree().process_frame
	await _capture_viewport(viewport, "hero_shooter_d4_muzzle_1536x864.png")
	viewport.queue_free()
	await get_tree().process_frame


func _verify_d4_first_segment_and_tracking() -> void:
	var context: Dictionary = _create_context()
	var adapter: HeroCardEnemyAdapter = _spawn_enemy(context, 220.0, 1)
	(adapter.get_enemy() as ValidationEnemy).position += Vector2(0.0, -120.0)
	var binder: HeroCardShooterVisualBinder = context["binder"] as HeroCardShooterVisualBinder
	var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
	var observed: Dictionary = {
		"attack_events": [],
		"body_frame_events": [],
		"projectile_events": [],
		"timeline_events": [],
	}
	var probe: ProcessTimelineProbe = ProcessTimelineProbe.new()
	probe.configure(visual, observed)
	(context["stage"] as Node2D).add_child(probe)
	binder.visual_attack_started.connect(func(_target: Node2D, direction: StringName) -> void:
		(observed["attack_events"] as Array).append(direction)
		(observed["timeline_events"] as Array).append({
			"event": "visual_attack_started",
			"direction": String(direction),
			"process_time_before_step_s": probe.accumulated_process_seconds,
		})
	)
	visual.body_frame_changed.connect(func(action: StringName, direction: StringName, frame: int, elapsed_ms: float) -> void:
		(observed["body_frame_events"] as Array).append({
			"action": String(action),
			"direction": String(direction),
			"frame": frame,
			"elapsed_ms": elapsed_ms,
		})
		(observed["timeline_events"] as Array).append({
			"event": "body_frame_changed",
			"action": String(action),
			"direction": String(direction),
			"frame": frame,
			"actor_elapsed_ms": elapsed_ms,
			"process_time_before_step_s": probe.accumulated_process_seconds,
		})
	)
	visual.projectile_spawned.connect(func(spawned: MacrophageShooterProjectilePreview, direction: StringName, frame: int, muzzle: Vector2) -> void:
		(observed["projectile_events"] as Array).append({
			"projectile": spawned,
			"direction": direction,
			"frame": frame,
			"muzzle": muzzle,
		})
		(observed["timeline_events"] as Array).append({
			"event": "projectile_spawned",
			"direction": String(direction),
			"frame": frame,
			"process_time_before_step_s": probe.accumulated_process_seconds,
		})
	)
	var mechanism: HeroCardGrayboxActor = (context["manager"] as HeroCardManager).get_hero()
	var timing: Dictionary = _attack_timing_budget(visual)
	(context["manager"] as HeroCardManager).tick(0.0)
	var wait_started_usec: int = Time.get_ticks_usec()
	var process_budget_seconds: float = float(timing.get("attack_total_seconds", 0.0))
	var wall_clock_guard_seconds: float = maxf(process_budget_seconds * 4.0, 1.0)
	while (observed["projectile_events"] as Array).is_empty() \
	and probe.accumulated_process_seconds < process_budget_seconds \
	and float(Time.get_ticks_usec() - wait_started_usec) / 1000000.0 < wall_clock_guard_seconds:
		await get_tree().process_frame
	var attack_events: Array = observed["attack_events"] as Array
	var body_frame_events: Array = observed["body_frame_events"] as Array
	var projectile_events: Array = observed["projectile_events"] as Array
	var projectile: MacrophageShooterProjectilePreview = projectile_events[0].get("projectile") as MacrophageShooterProjectilePreview if not projectile_events.is_empty() else null
	var timeline_events: Array = observed["timeline_events"] as Array
	var attack_event_index: int = _timeline_event_index(timeline_events, "visual_attack_started")
	var f02_event_index: int = _timeline_event_index(timeline_events, "body_frame_changed", 2)
	var projectile_event_index: int = _timeline_event_index(timeline_events, "projectile_spawned", 2)
	var ordered_f02_delivery: bool = attack_event_index >= 0 and f02_event_index > attack_event_index and projectile_event_index > f02_event_index
	_projectile_timeline = {
		"manifest_spawn_frame": timing.get("spawn_frame", 0),
		"manifest_spawn_due_seconds": timing.get("spawn_due_seconds", 0.0),
		"manifest_attack_total_seconds": process_budget_seconds,
		"observed_process_seconds": probe.accumulated_process_seconds,
		"wall_elapsed_seconds": float(Time.get_ticks_usec() - wait_started_usec) / 1000000.0,
		"events": timeline_events,
		"process_steps": probe.samples,
	}
	print("PROJECTILE_TIMELINE %s" % JSON.stringify(_projectile_timeline))
	_assert_result(
		"Binder observes east D4 attack, real F02 advance, then its projectile in the shared root",
		attack_events == [MacrophageShooterRuntimeActor.DIRECTION_EAST] and body_frame_events.any(func(event: Dictionary) -> bool: return String(event.get("action", "")) == "attack" and int(event.get("frame", 0)) == 2) and ordered_f02_delivery and projectile != null and projectile.get_parent() == context["projectiles"] and mechanism.get_attack_cooldown_remaining() > 0.0,
		"attack_events=%s f02=%s projectile=%s order=%s process=%.6f/%.3f cooldown=%.3f" % [str(attack_events), str(f02_event_index >= 0), str(projectile != null), str(ordered_f02_delivery), probe.accumulated_process_seconds, process_budget_seconds, mechanism.get_attack_cooldown_remaining()]
	)
	if projectile != null:
		var spawn_position: Vector2 = projectile.global_position
		await get_tree().create_timer(0.02).timeout
		var early_delta: Vector2 = projectile.global_position - spawn_position
		var early_direction_ok: bool = early_delta.length() > EPSILON and early_delta.normalized().dot(Vector2.RIGHT) > 0.999 and projectile.get_travelled_distance_px() < projectile.initial_straight_distance_px
		_assert_result("Real SceneTree processing keeps the first sampled segment on the east D4 launch vector", early_direction_ok, "travel=%.3f delta=%s" % [projectile.get_travelled_distance_px(), str(early_delta)])
		await get_tree().create_timer(0.06).timeout
		var target_direction: Vector2 = (adapter.get_enemy().global_position - projectile.global_position).normalized()
		var tracking_ok: bool = projectile.has_entered_tracking_phase() and projectile.has_tracking_target() and projectile.direction.dot(target_direction) > 0.99
		_assert_result("After 24px, real SceneTree processing turns the projectile toward its bound target", tracking_ok, "travel=%.3f dot=%.3f" % [projectile.get_travelled_distance_px(), projectile.direction.dot(target_direction)])
		var direction_before_death: Vector2 = projectile.direction
		(adapter.get_enemy() as ValidationEnemy).take_damage(999)
		await get_tree().create_timer(0.04).timeout
		_assert_result("A dead target clears projectile tracking and preserves its last travel direction", not projectile.has_tracking_target() and projectile.direction.dot(direction_before_death) > 0.999 and is_instance_valid(projectile), "tracking=%s direction_dot=%.3f alive=%s" % [str(projectile.has_tracking_target()), projectile.direction.dot(direction_before_death), str(is_instance_valid(projectile))])
	else:
		_assert_result("Real SceneTree processing keeps the first sampled segment on the east D4 launch vector", false, "projectile_missing")
		_assert_result("After 24px, real SceneTree processing turns the projectile toward its bound target", false, "projectile_missing")
		_assert_result("A dead target clears projectile tracking and preserves its last travel direction", false, "projectile_missing")
	_context_free(context)
	await get_tree().process_frame


func _capture_targeting_evidence(size: Vector2i, filename: String) -> void:
	var viewport: SubViewport = _create_viewport(size)
	var stage: Node2D = Node2D.new()
	viewport.add_child(stage)
	var field: EvidenceField = EvidenceField.new()
	field.z_as_relative = false
	field.z_index = 30
	stage.add_child(field)
	var projectiles: Node2D = _make_visual_root("Projectiles", WorldCombatVisuals.PROJECTILES_Z_INDEX)
	var impacts: Node2D = _make_visual_root("ImpactVFX", WorldCombatVisuals.IMPACT_VFX_Z_INDEX)
	stage.add_child(projectiles)
	stage.add_child(impacts)
	var context: Dictionary = _create_context(stage, projectiles, impacts)
	var adapter: HeroCardEnemyAdapter = _spawn_enemy(context, 220.0, 1)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	coordinator.tick(0.0)
	var hero: HeroCardGrayboxActor = (context["manager"] as HeroCardManager).get_hero()
	_add_label(stage, "TARGETING / 远程锁定\nEnemy moves, no melee pause / 敌人继续移动，不近身暂停", Vector2(20.0, 24.0), Color("#e7f9ff"))
	_add_label(stage, "HERO / 英雄", hero.global_position + Vector2(-50.0, 74.0), Color("#8fe9ff"))
	_add_label(stage, "BOUND TARGET / 已锁定目标", adapter.get_enemy().global_position + Vector2(-80.0, 52.0), Color("#ffb0b0"))
	await get_tree().create_timer(0.145).timeout
	await _capture_viewport(viewport, filename)
	_context_free(context)
	viewport.queue_free()
	await get_tree().process_frame


func _create_context(existing_stage: Node2D = null, projectiles_root: Node2D = null, impacts_root: Node2D = null) -> Dictionary:
	var stage: Node2D = existing_stage
	if stage == null:
		stage = Node2D.new()
		stage.name = "RangedValidationStage"
		add_child(stage)
	var path: Path2D = Path2D.new()
	path.name = "ValidationPath"
	var curve: Curve2D = Curve2D.new()
	curve.add_point(Vector2(120.0, 432.0))
	curve.add_point(Vector2(1416.0, 432.0))
	path.curve = curve
	stage.add_child(path)
	var coordinator: EngagementCoordinator = EngagementCoordinator.new()
	stage.add_child(coordinator)
	var container: Node2D = Node2D.new()
	container.name = "MechanismActors"
	container.z_as_relative = false
	container.z_index = WorldCombatVisuals.ACTORS_Z_INDEX
	stage.add_child(container)
	var manager: HeroCardManager = HeroCardManager.new()
	stage.add_child(manager)
	var binder: HeroCardShooterVisualBinder = HeroCardShooterVisualBinder.new()
	stage.add_child(binder)
	var projectiles: Node2D = projectiles_root
	if projectiles == null:
		projectiles = _make_visual_root("Projectiles", WorldCombatVisuals.PROJECTILES_Z_INDEX)
		stage.add_child(projectiles)
	var impacts: Node2D = impacts_root
	if impacts == null:
		impacts = _make_visual_root("ImpactVFX", WorldCombatVisuals.IMPACT_VFX_Z_INDEX)
		stage.add_child(impacts)
	var validator: HeroCardPlacementValidator = HeroCardPlacementValidator.new(path, 104.0)
	manager.configure(HERO_PROFILE, HERO_SCENE, validator, coordinator, container)
	binder.configure(manager, stage)
	binder.set_world_combat_visual_roots(projectiles, impacts)
	var hero_progress: float = 648.0
	var placement: HeroCardPlacementResult = validator.validate_world_position(path.curve.sample_baked(hero_progress))
	manager.begin_deploy()
	manager.confirm_deploy(placement)
	return {
		"stage": stage,
		"path": path,
		"manager": manager,
		"coordinator": coordinator,
		"binder": binder,
		"projectiles": projectiles,
		"impacts": impacts,
		"hero_anchor": placement.anchor_world_position,
		"hero_progress": placement.path_progress,
	}


func _spawn_enemy(context: Dictionary, distance: float, spawn_order: int) -> HeroCardEnemyAdapter:
	var path: Path2D = context["path"] as Path2D
	var follow: PathFollow2D = PathFollow2D.new()
	follow.loop = false
	path.add_child(follow)
	follow.progress = float(context["hero_progress"]) + distance
	var enemy: ValidationEnemy = ValidationEnemy.new()
	enemy.z_as_relative = false
	enemy.z_index = WorldCombatVisuals.ACTORS_Z_INDEX
	follow.add_child(enemy)
	var adapter: HeroCardEnemyAdapter = HeroCardEnemyAdapter.new(enemy, follow, spawn_order)
	(context["coordinator"] as EngagementCoordinator).register_enemy(adapter)
	return adapter


func _context_free(context: Dictionary) -> void:
	var stage: Node2D = context.get("stage") as Node2D
	if stage != null and is_instance_valid(stage) and stage.get_parent() == self:
		stage.queue_free()


func _create_viewport(size: Vector2i) -> SubViewport:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	return viewport


func _make_visual_root(node_name: String, z_index_value: int) -> Node2D:
	var root: Node2D = Node2D.new()
	root.name = node_name
	root.z_as_relative = false
	root.z_index = z_index_value
	return root


func _independent_muzzle_world(actor: MacrophageShooterRuntimeActor, direction: StringName) -> Vector2:
	var frame: Dictionary = ((actor.get_manifest().get("frames", {}) as Dictionary).get(String(direction), {}) as Dictionary).get("attack", [])[1] as Dictionary
	var muzzle: Array = frame.get("muzzle_anchor_px", []) as Array
	return actor.get_body_sprite().to_global(Vector2(float(muzzle[0]), float(muzzle[1])))


func _all_children_have_z(parent: Node2D, expected_z: int) -> bool:
	for child: Node in parent.get_children():
		if child is MacrophageShooterRuntimeActor and (child as Node2D).z_index != expected_z:
			return false
	return true


func _attack_timing_budget(actor: MacrophageShooterRuntimeActor) -> Dictionary:
	var actions: Dictionary = actor.get_manifest().get("actions", {}) as Dictionary
	var attack: Dictionary = actions.get("attack", {}) as Dictionary
	var raw_durations: Array = attack.get("test_durations_ms", []) as Array
	var spawn_frame: int = int(attack.get("projectile_spawn_frame", 0))
	var total_seconds: float = 0.0
	var spawn_due_seconds: float = 0.0
	for index: int in raw_durations.size():
		var duration_seconds: float = float(raw_durations[index]) / 1000.0
		total_seconds += duration_seconds
		if index < spawn_frame - 1:
			spawn_due_seconds += duration_seconds
	return {
		"spawn_frame": spawn_frame,
		"spawn_due_seconds": spawn_due_seconds,
		"attack_total_seconds": total_seconds,
	}


func _timeline_event_index(events: Array, event_name: String, frame: int = -1) -> int:
	for index: int in events.size():
		var event: Dictionary = events[index] as Dictionary
		if String(event.get("event", "")) != event_name:
			continue
		if frame >= 0 and int(event.get("frame", -1)) != frame:
			continue
		return index
	return -1


func _add_label(parent: Node2D, text_value: String, world_position: Vector2, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text_value
	label.position = world_position
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_font_size_override("font_size", 18)
	label.z_as_relative = false
	label.z_index = WorldCombatVisuals.DEBUG_Z_INDEX
	parent.add_child(label)


func _capture_viewport(viewport: SubViewport, filename: String) -> void:
	if viewport == null or not is_instance_valid(viewport):
		_record_capture_failure(filename, "SubViewport is invalid.")
		return
	await _wait_frames(6)
	var texture: ViewportTexture = viewport.get_texture()
	if texture == null:
		_record_capture_failure(filename, "SubViewport texture is null.")
		return
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		_record_capture_failure(filename, "SubViewport image is null or empty.")
		return
	var path: String = _output_directory.path_join(filename)
	var saved: Error = image.save_png(path)
	var reloaded: Image = Image.load_from_file(path) if saved == OK and FileAccess.file_exists(path) else null
	var valid: bool = reloaded != null and not reloaded.is_empty() and reloaded.get_size() == viewport.size and not FileAccess.get_file_as_bytes(path).is_empty()
	_evidence.append({"file": filename, "path": path, "saved": saved == OK, "verified": valid, "size": [reloaded.get_width(), reloaded.get_height()] if reloaded != null else [0, 0]})
	_assert_result("Real Godot viewport saves %s" % filename, saved == OK and valid, "path=%s size=%s save=%s" % [path, reloaded.get_size() if reloaded != null else Vector2i.ZERO, error_string(saved)])


func _record_capture_failure(filename: String, reason: String) -> void:
	_evidence.append({"file": filename, "path": _output_directory.path_join(filename), "saved": false, "verified": false, "reason": reason})
	_assert_result("Real Godot viewport saves %s" % filename, false, "capture_failure=%s" % reason)


func _wait_frames(count: int) -> void:
	for frame_index: int in range(maxi(count, 0)):
		await get_tree().process_frame


func _required_evidence_exists() -> bool:
	for filename: String in ["hero_shooter_d4_muzzle_1536x864.png", "hero_shooter_targeting_1536x864.png", "hero_shooter_targeting_960x540.png"]:
		var path: String = _output_directory.path_join(filename)
		var image: Image = Image.load_from_file(path) if FileAccess.file_exists(path) else null
		if image == null or image.is_empty() or FileAccess.get_file_as_bytes(path).is_empty():
			return false
	return true


func _write_evidence_files() -> void:
	var results: Dictionary = {
		"task": "CH01-HERO-SHOOTER-RANGED-BIND-PROJECTILE-01",
		"tests": _test_count,
		"pass": _pass_count,
		"fail": _failures.size(),
		"evidence": _evidence,
		"projectile_timeline": _projectile_timeline,
		"scope": "Independent runtime evidence for ranged binding, close engagement, D4 muzzle anchors, real SceneTree projectile launch/tracking, dead-target release, and shared visual layers.",
		"does_not_prove": "Final art, player balance, full human-input E2E pacing, final ProjectileManager architecture, or semantic/user acceptance.",
	}
	var json_file: FileAccess = FileAccess.open(_output_directory.path_join("ch01_hero_shooter_ranged_results.json"), FileAccess.WRITE)
	if json_file != null:
		json_file.store_string(JSON.stringify(results, "\t"))
	var review: String = "# CH01 Hero Shooter Ranged Bind Projectile Review\n\n"
	review += "- Ranged bind 360px / 远程锁定360像素：independent PathFollow distance math.\n"
	review += "- Close engagement 72px / 近身交战72像素：real adapter pause and hero HP cross-check.\n"
	review += "- D4 F02 muzzle / 四向F02枪口：manifest math, runtime actor muzzle, and real viewport. Proves launch-anchor placement, not final art.\n"
	review += "- D4 launch then tracking / D4离枪后追踪：real SceneTree samples prove the first segment stays D4-aligned before tracking. Does not prove player-input pacing.\n"
	review += "- Projectile timeline / 弹体时间线：the east attack observer is connected before the mechanism tick; manifest timing budgets the real process wait, then actor F02 and projectile_spawned are recorded in order. This proves event delivery in this validation lifecycle, not frame-rate performance under every device.\n"
	review += "- Dead target continuation / 目标死亡后续飞：a dead contract clears tracking and keeps the last direction. Does not prove hit/damage timing.\n"
	review += "- Projectiles 47 and ImpactVFX 48 / 投射物47与命中特效48：external world roots, not actor-local ordering. Does not prove final ProjectileManager architecture.\n"
	review += "- Does not prove final art, balance, human input pacing, semantic review, or user acceptance / 不证明最终美术、平衡、真人输入节奏、语义复审或用户接受。\n"
	var review_file: FileAccess = FileAccess.open(_output_directory.path_join("ch01_hero_shooter_ranged_review.md"), FileAccess.WRITE)
	if review_file != null:
		review_file.store_string(review)
	var log_file: FileAccess = FileAccess.open(_output_directory.path_join("ch01_hero_shooter_ranged.log"), FileAccess.WRITE)
	if log_file != null:
		log_file.store_string("tests=%d pass=%d fail=%d\n%s\nPROJECTILE_TIMELINE %s\n" % [_test_count, _pass_count, _failures.size(), "\n".join(_failures), JSON.stringify(_projectile_timeline)])


func _resolve_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARGUMENT_PREFIX):
			var requested: String = argument.trim_prefix(OUTPUT_ARGUMENT_PREFIX)
			if not requested.is_empty():
				DirAccess.make_dir_recursive_absolute(requested)
				return requested
	var fallback: String = ProjectSettings.globalize_path(_output_directory)
	DirAccess.make_dir_recursive_absolute(fallback)
	return fallback


func _assert_result(target: String, condition: bool, details: String = "") -> void:
	_test_count += 1
	if condition:
		_pass_count += 1
		print("PASS %s%s" % [target, " | " + details if not details.is_empty() else ""])
	else:
		_failures.append("FAIL %s%s" % [target, " | " + details if not details.is_empty() else ""])
		push_error(_failures.back())

