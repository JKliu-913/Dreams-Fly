extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-hero-card-shooter-output="
const GEOMETRY: Script = preload("res://ch01_r4_path_geometry.gd")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const HERO_SCENE: PackedScene = preload("res://hero_card_graybox_actor.tscn")
const SHOOTER_SCENE: PackedScene = preload("res://macrophage_shooter_runtime_actor.tscn")
const MANIFEST_PATH: String = "res://art/heroes/ch01_macrophage_shooter/runtime_asset_pack_v0_1/hero_card_ch01_macrophage_shooter_runtime_manifest_v0_1.json"
const BINDER_PATH: String = "res://hero_card_shooter_visual_binder.gd"
const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const EPSILON: float = 0.05

var _output_dir: String = ""
var _tests: int = 0
var _passes: int = 0
var _failures: int = 0
var _results: Array[Dictionary] = []
var _metrics: Dictionary = {}
var _screenshots: Array[String] = []
var _manifest: Dictionary = {}


class ValidationEnemy:
	extends Node2D

	var hit_points: int = 6
	var maximum_hit_points: int = 6
	var attack_count: int = 0
	var display_name: String = "Enemy"
	var display_color: Color = Color("#f1b451")
	var bound_visual: bool = false

	func take_damage(amount: int) -> void:
		hit_points = maxi(hit_points - maxi(amount, 0), 0)
		queue_redraw()

	func is_alive() -> bool:
		return hit_points > 0

	func is_dead() -> bool:
		return hit_points <= 0

	func play_attack() -> void:
		attack_count += 1

	func _draw() -> void:
		var hp_ratio: float = float(hit_points) / float(maxi(maximum_hit_points, 1))
		draw_circle(Vector2.ZERO, 21.0, display_color, true)
		draw_circle(Vector2.ZERO, 21.0, Color("#fff4d8"), false, 3.0, true)
		if bound_visual:
			draw_circle(Vector2.ZERO, 30.0, Color("#ff4f9a"), false, 4.0, true)
		draw_rect(Rect2(-23.0, -34.0, 46.0, 6.0), Color(0.12, 0.08, 0.15, 0.95), true)
		draw_rect(Rect2(-22.0, -33.0, 44.0 * hp_ratio, 4.0), Color("#8de78e"), true)


class ReviewCanvas:
	extends Node2D

	var curve: Curve2D
	var markers: Array[Dictionary] = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, GEOMETRY.CANVAS_SIZE), Color("#172229"), true)
		if curve != null:
			var points: PackedVector2Array = curve.get_baked_points()
			draw_polyline(points, Color("#6e4952"), 136.0, true)
			draw_polyline(points, Color("#dda85b"), 104.0, true)
			draw_polyline(points, Color("#fff0bb"), 3.0, true)
		for marker: Dictionary in markers:
			var position_value: Vector2 = marker.get("position", Vector2.ZERO) as Vector2
			var color: Color = marker.get("color", Color.WHITE) as Color
			var radius: float = float(marker.get("radius", 10.0))
			draw_circle(position_value, radius, Color(color, 0.22), true)
			draw_circle(position_value, radius, color, false, 3.0, true)


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _parse_output_dir()
	if _output_dir.is_empty():
		printerr("ERROR: missing %s<directory>" % OUTPUT_ARG_PREFIX)
		get_tree().quit(2)
		return
	var create_error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	if create_error != OK:
		printerr("ERROR: cannot create output directory: %s" % _output_dir)
		get_tree().quit(3)
		return
	_manifest = _load_json(MANIFEST_PATH)
	await _run_validation()
	await _export_real_viewports()
	_write_json_log()
	_print_summary()
	get_tree().quit(0 if _failures == 0 else 1)


func _run_validation() -> void:
	_validate_static_contracts()
	await _validate_deployment_and_anchor()
	await _validate_d4_facing_and_anchors()
	await _validate_enemy_enters_interception_radius()
	await _validate_engagement_and_attack()
	await _validate_overhead_health_bar()
	await _validate_single_damage_event_semantics()
	await _validate_hit_vfx_and_body_action()
	await _validate_death_unbind_cooldown_redeploy()
	await _validate_replaceability_and_independence()


func _validate_static_contracts() -> void:
	_assert_result("Shooter manifest remains production_wip", String(_manifest.get("asset_status", "")) == "production_wip" and bool(_manifest.get("not_final", false)))
	_assert_result("P0 profile remains production_wip graybox", HERO_PROFILE.asset_status == "production_wip" and HERO_PROFILE.visual_state == "graybox" and HERO_PROFILE.not_final)
	_assert_result("P0 locked values remain Resource-driven", HERO_PROFILE.attack_profile != null and HERO_PROFILE.attack_profile.is_valid() and HERO_PROFILE.attack_profile.attack_range_px == 360.0 and HERO_PROFILE.interception_radius_px == 72.0 and HERO_PROFILE.engaged_stop_gap_px == 54.0 and is_equal_approx(HERO_PROFILE.get_effective_redeploy_cooldown_seconds(), 10.0) and HERO_PROFILE.hero_max_hp == 6 and HERO_PROFILE.attack_profile.damage == 1 and HERO_PROFILE.attack_profile.attack_interval_seconds == 0.8)
	_assert_result("Shooter visual foot anchor is manifest-defined", _vector2_from_array(_manifest.get("foot_anchor_px", [])) == Vector2(128.0, 232.0))
	var geometry_manifest: Dictionary = GEOMETRY.load_manifest()
	var route: Dictionary = geometry_manifest.get("route", {}) as Dictionary
	_assert_result("R4 remains one ordered path with no branch or intersection and two loops", bool(route.get("ordered_path", false)) and int(route.get("branches", -1)) == 0 and int(route.get("intersections", -1)) == 0 and int(route.get("readable_return_loops", -1)) == 2)
	_assert_result("R4 deployment road core remains 104px", is_equal_approx(GEOMETRY.ROAD_CORE_WIDTH, 104.0))
	var binder_source: String = FileAccess.get_file_as_string(BINDER_PATH)
	var hero_source: String = FileAccess.get_file_as_string("res://hero_card_graybox_actor.gd")
	var review_source: String = FileAccess.get_file_as_string("res://ch01_hero_card_shooter_integration_review.gd")
	var forbidden_tower_preload: String = "preload(\"res://tower_" + "placement_validator.gd\")"
	var forbidden_tower_constructor: String = "TowerPlacement" + "Validator.new"
	_assert_result("Integration does not call TowerPlacementValidator", not binder_source.contains("TowerPlacementValidator") and not binder_source.contains("tower_placement_validator") and not review_source.contains(forbidden_tower_preload) and not review_source.contains(forbidden_tower_constructor))
	_assert_result("Integration reuses one HeroCardManager and one EngagementCoordinator type", binder_source.count("HeroCardManager") >= 1 and binder_source.count("EngagementCoordinator") == 0)
	_assert_result("No Demo or asset status mutation dependency", not binder_source.contains("ch01_demo_scene") and not review_source.contains("preload(\"res://ch01_demo_scene") and not binder_source.contains("asset_status =") and not review_source.contains("set(\"asset_status\""))
	_assert_result("Hero exposes one actual-damage event contract", hero_source.contains("signal damage_received(actual_damage: int)") and hero_source.count("damage_received.emit(actual_damage)") == 1)
	var health_handler_start: int = binder_source.find("func _on_health_changed")
	var health_handler_end: int = binder_source.find("func _on_projectile_spawned", health_handler_start)
	var health_handler: String = binder_source.substr(health_handler_start, health_handler_end - health_handler_start) if health_handler_start >= 0 and health_handler_end > health_handler_start else ""
	_assert_result("Binder keeps damage_received as the sole hit-VFX event and uses health_changed only for vital-bar synchronization", binder_source.contains("damage_received.connect(_on_damage_received)") and binder_source.contains("health_changed.connect(_on_health_changed)") and binder_source.contains("spawn_self_hit_feedback") and health_handler.contains("sync_health_display") and not health_handler.contains("spawn_") and not binder_source.contains("previous_hp"))


func _validate_overhead_health_bar() -> void:
	var context: Dictionary = _create_context(true)
	var path: Path2D = context["path"] as Path2D
	var manager: HeroCardManager = context["manager"] as HeroCardManager
	var validator: HeroCardPlacementValidator = context["validator"] as HeroCardPlacementValidator
	var binder: HeroCardShooterVisualBinder = context["binder"] as HeroCardShooterVisualBinder
	var placement: HeroCardPlacementResult = validator.validate_world_position(path.curve.sample_baked(300.0))
	var deployed: bool = manager.begin_deploy() and manager.confirm_deploy(placement)
	var hero: HeroCardGrayboxActor = manager.get_hero()
	var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
	var vital_bars: Ch01VitalBars = visual.get_health_bar() if visual != null else null
	var initial_ratio: float = vital_bars.get_health_ratio() if vital_bars != null else -1.0
	var alpha_bounds: Rect2 = visual.get_body_alpha_bounds_world() if visual != null else Rect2()
	var bar_rect: Rect2 = visual.get_health_bar_global_rect() if visual != null else Rect2()
	_assert_result("Deployed formal shooter owns one no-armor 64px vital bar initialized from mechanism HP", deployed and hero != null and vital_bars != null and vital_bars.visible and not vital_bars.has_armor_bar() and is_equal_approx(initial_ratio, float(hero.get_hp()) / float(hero.get_max_hp())) and is_equal_approx(bar_rect.size.x, 64.0))
	_assert_result("Vital bar is centered above the formal alpha body bounds with the configured gap", alpha_bounds.size.x > 0.0 and is_equal_approx(bar_rect.get_center().x, alpha_bounds.get_center().x) and is_equal_approx(bar_rect.position.y, alpha_bounds.position.y - MacrophageShooterRuntimeActor.HEALTH_BAR_BODY_GAP_PX))
	var damage_events: Array[int] = []
	var visual_hit_events: Array[StringName] = []
	hero.damage_received.connect(func(actual_damage: int) -> void: damage_events.append(actual_damage))
	binder.visual_hit_spawned.connect(func(source_id: StringName) -> void: visual_hit_events.append(source_id))
	hero.take_damage(2)
	await get_tree().process_frame
	var expected_ratio: float = float(hero.get_hp()) / float(hero.get_max_hp())
	_assert_result("Damage updates the formal vital-bar ratio from mechanism HP on the next visible frame", is_equal_approx(vital_bars.get_health_ratio(), expected_ratio) and damage_events == [2])
	_assert_result("One actual damage event still creates exactly one hit VFX independently of health synchronization", visual_hit_events.size() == 1 and visual.get_active_hit_vfx_count() == 1)
	_metrics["overhead_health_initial_ratio"] = initial_ratio
	_metrics["overhead_health_damaged_ratio"] = vital_bars.get_health_ratio()
	_metrics["overhead_health_bar_rect"] = {"x": bar_rect.position.x, "y": bar_rect.position.y, "width": bar_rect.size.x, "height": bar_rect.size.y}
	await _destroy_context(context)


func _validate_deployment_and_anchor() -> void:
	var context: Dictionary = _create_context(true)
	var path: Path2D = context["path"] as Path2D
	var validator: HeroCardPlacementValidator = context["validator"] as HeroCardPlacementValidator
	var manager: HeroCardManager = context["manager"] as HeroCardManager
	var binder: HeroCardShooterVisualBinder = context["binder"] as HeroCardShooterVisualBinder
	var progress: float = 640.0
	var anchor: Vector2 = path.curve.sample_baked(progress)
	var legal: HeroCardPlacementResult = validator.validate_world_position(anchor)
	var illegal_request: Vector2 = anchor + _normal_at_progress(path.curve, progress) * 53.0
	var illegal: HeroCardPlacementResult = validator.validate_world_position(illegal_request)
	var independent_legal_distance: float = path.curve.get_closest_point(anchor).distance_to(anchor)
	var independent_illegal_distance: float = path.curve.get_closest_point(illegal_request).distance_to(illegal_request)
	_assert_result("Independent path distance marks legal and red illegal requests", independent_legal_distance <= 52.0 and independent_illegal_distance > 52.0, "legal=%.3f illegal=%.3f" % [independent_legal_distance, independent_illegal_distance])
	_assert_result("Legal centerline request is accepted", legal.allowed and legal.reason == HeroCardPlacementValidator.REASON_ALLOWED)
	_assert_result("Red off-road request is rejected", not illegal.allowed and illegal.reason == HeroCardPlacementValidator.REASON_OUTSIDE_ROAD_CORE)
	_assert_result("Right-click-equivalent cancel only cancels pending deployment", manager.begin_deploy() and manager.cancel_pending() and manager.get_state() == HeroCardManager.State.READY and manager.get_active_hero_count() == 0)
	_assert_result("Illegal confirmation returns READY without active hero", manager.begin_deploy() and not manager.confirm_deploy(illegal) and manager.get_state() == HeroCardManager.State.READY and manager.get_active_hero_count() == 0)
	var deployed: bool = manager.begin_deploy() and manager.confirm_deploy(legal)
	var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
	var mechanism: HeroCardGrayboxActor = manager.get_hero()
	_assert_result("Legal road request deploys one zero-cost hero card", deployed and manager.get_active_hero_count() == 1 and manager.get_current_deploy_cost() == 0)
	_assert_result("Successful deployment cannot be actively withdrawn", not manager.can_withdraw_deployed_hero())
	_assert_result("Binder hides graybox mechanism and attaches shooter visual", mechanism != null and not mechanism.visible and visual != null and visual.is_ready_for_review())
	var closest_anchor: Vector2 = path.curve.get_closest_point(visual.global_position)
	_assert_result("Shooter foot root is on independently sampled ordered Path2D anchor", visual.global_position.distance_to(anchor) <= EPSILON and closest_anchor.distance_to(visual.global_position) <= EPSILON)
	var foot_world: Vector2 = visual.get_body_sprite().to_global(visual.get_foot_anchor_px())
	_assert_result("Manifest foot anchor remains fixed at deployed world anchor", foot_world.distance_to(anchor) <= EPSILON, "error=%.4fpx" % foot_world.distance_to(anchor))
	_metrics["deployment_anchor_error_px"] = foot_world.distance_to(anchor)
	await _destroy_context(context)


func _validate_d4_facing_and_anchors() -> void:
	var cases: Array[Dictionary] = [
		{"direction": &"north", "vector": Vector2.UP, "lateral_offset": 0.0},
		{"direction": &"south", "vector": Vector2.DOWN},
		{"direction": &"east", "vector": Vector2.RIGHT},
		{"direction": &"west", "vector": Vector2.LEFT},
	]
	var maximum_foot_error: float = 0.0
	var maximum_muzzle_error: float = 0.0
	var maximum_spawn_direction_error: float = 0.0
	var maximum_tracking_error: float = 0.0
	for case: Dictionary in cases:
		var context: Dictionary = _create_context(true)
		var path: Path2D = context["path"] as Path2D
		var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
		var manager: HeroCardManager = context["manager"] as HeroCardManager
		var validator: HeroCardPlacementValidator = context["validator"] as HeroCardPlacementValidator
		var binder: HeroCardShooterVisualBinder = context["binder"] as HeroCardShooterVisualBinder
		var hero_progress: float = 700.0
		var hero_anchor: Vector2 = path.curve.sample_baked(hero_progress)
		var facing: Vector2 = case["vector"] as Vector2
		var lateral: Vector2 = facing.orthogonal() * float(case.get("lateral_offset", 40.0))
		var target_world: Vector2 = hero_anchor + facing * 220.0 + lateral
		var enemy_record: Dictionary = _add_enemy(context, hero_progress + 60.0, 1, 8)
		(enemy_record["enemy"] as Node2D).global_position = target_world
		coordinator.register_enemy(enemy_record["adapter"] as HeroCardEnemyAdapter)
		manager.begin_deploy()
		manager.confirm_deploy(validator.validate_world_position(hero_anchor))
		var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
		var projectile_events: Array[Dictionary] = []
		visual.projectile_spawned.connect(func(projectile: MacrophageShooterProjectilePreview, _direction: StringName, frame_index: int, muzzle_world: Vector2) -> void:
			projectile_events.append({"projectile": projectile, "frame_index": frame_index, "muzzle_world": muzzle_world, "spawn_position": projectile.global_position, "spawn_direction": projectile.direction, "spawn_travelled": projectile.get_travelled_distance_px()})
		)
		manager.tick(0.0)
		var direction: StringName = case["direction"] as StringName
		_assert_result("%s target selects matching D4 body direction" % direction, visual.get_current_direction() == direction)
		var foot_error: float = visual.get_body_sprite().to_global(visual.get_foot_anchor_px()).distance_to(hero_anchor)
		maximum_foot_error = maxf(maximum_foot_error, foot_error)
		_assert_result("%s direction preserves foot world anchor" % direction, foot_error <= EPSILON, "error=%.4fpx" % foot_error)
		await _wait_for_projectile_event(projectile_events)
		var projectile_ok: bool = projectile_events.size() == 1 and int(projectile_events[0].get("frame_index", 0)) == 2
		_assert_result("%s attack emits one F02 projectile" % direction, projectile_ok)
		if projectile_ok:
			var event: Dictionary = projectile_events[0]
			var projectile: MacrophageShooterProjectilePreview = event["projectile"] as MacrophageShooterProjectilePreview
			var muzzle_world: Vector2 = event["muzzle_world"] as Vector2
			var muzzle_error: float = muzzle_world.distance_to(_independent_muzzle_world(visual, direction, 2))
			maximum_muzzle_error = maxf(maximum_muzzle_error, muzzle_error)
			_assert_result("%s F02 projectile starts at the manifest muzzle anchor" % direction, muzzle_error <= EPSILON, "muzzle=%.4fpx" % muzzle_error)
			var spawn_direction: Vector2 = event["spawn_direction"] as Vector2
			var spawn_direction_error: float = rad_to_deg(absf(spawn_direction.angle_to(facing)))
			_assert_result("%s F02 spawn direction matches the selected D4 vector" % direction, spawn_direction_error <= 0.05 and projectile.direction == spawn_direction, "spawn_direction=%s error=%.4fdeg" % [spawn_direction, spawn_direction_error])
			var trajectory: Dictionary = await _observe_tracking_after_launch(projectile, enemy_record["enemy"] as Node2D, "%s F02 projectile" % direction)
			maximum_spawn_direction_error = maxf(maximum_spawn_direction_error, spawn_direction_error)
			maximum_tracking_error = maxf(maximum_tracking_error, float(trajectory.get("tracking_error_degrees", 180.0)))
		await _destroy_context(context)
	_metrics["d4_max_foot_anchor_error_px"] = maximum_foot_error
	_metrics["d4_max_muzzle_anchor_error_px"] = maximum_muzzle_error
	_metrics["d4_max_projectile_spawn_direction_error_degrees"] = maximum_spawn_direction_error
	_metrics["d4_max_projectile_tracking_error_degrees"] = maximum_tracking_error


func _validate_engagement_and_attack() -> void:
	var context: Dictionary = _create_context(true)
	var path: Path2D = context["path"] as Path2D
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var manager: HeroCardManager = context["manager"] as HeroCardManager
	var validator: HeroCardPlacementValidator = context["validator"] as HeroCardPlacementValidator
	var binder: HeroCardShooterVisualBinder = context["binder"] as HeroCardShooterVisualBinder
	var hero_progress: float = 120.0
	var bound_record: Dictionary = _add_enemy(context, 180.0, 1, 5)
	var moving_record: Dictionary = _add_enemy(context, 188.0, 2, 5)
	coordinator.register_enemy(bound_record["adapter"] as HeroCardEnemyAdapter)
	coordinator.register_enemy(moving_record["adapter"] as HeroCardEnemyAdapter)
	var placement: HeroCardPlacementResult = validator.validate_world_position(path.curve.sample_baked(hero_progress))
	var deployed: bool = manager.begin_deploy() and manager.confirm_deploy(placement)
	manager.tick(0.0)
	var bound_adapter: HeroCardEnemyAdapter = bound_record["adapter"] as HeroCardEnemyAdapter
	var moving_adapter: HeroCardEnemyAdapter = moving_record["adapter"] as HeroCardEnemyAdapter
	var expected_nearest: HeroCardEnemyAdapter = bound_adapter if placement.anchor_world_position.distance_to(bound_adapter.get_world_position()) < placement.anchor_world_position.distance_to(moving_adapter.get_world_position()) else moving_adapter
	_assert_result("Independent world-distance oracle identifies immediate nearest target", expected_nearest == bound_adapter)
	_assert_result("Deploy then one real coordinator tick binds and ENGAGES the 72px target", deployed and coordinator.get_bound_enemy() == bound_adapter and coordinator.get_engaged_enemy() == bound_adapter and bound_adapter.is_movement_paused() and not moving_adapter.is_movement_paused())
	var held_progress: float = bound_adapter.get_path_progress()
	var moving_start: float = moving_adapter.get_path_progress()
	(moving_record["follow"] as PathFollow2D).progress += 2.0
	manager.tick(0.0)
	_assert_result("Only the ENGAGED enemy is held while the other bound-range candidate continues", coordinator.get_bound_enemy() == bound_adapter and coordinator.get_engaged_enemy() == bound_adapter and absf(bound_adapter.get_path_progress() - held_progress) <= EPSILON and absf(moving_adapter.get_path_progress() - moving_start - 2.0) <= EPSILON)
	var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
	var bound_enemy: ValidationEnemy = bound_record["enemy"] as ValidationEnemy
	var moving_enemy: ValidationEnemy = moving_record["enemy"] as ValidationEnemy
	var bound_hp_after_first: int = bound_enemy.hit_points
	_assert_result("Hero damages only the bound target", bound_hp_after_first == 4 and moving_enemy.hit_points == 5)
	var expected_direction: StringName = _independent_d4_direction(visual.global_position, bound_enemy.global_position)
	_assert_result("Shooter D4 facing follows bound target quadrant", visual.get_current_direction() == expected_direction, "direction=%s" % visual.get_current_direction())
	var foot_error: float = visual.get_body_sprite().to_global(visual.get_foot_anchor_px()).distance_to(placement.anchor_world_position)
	_assert_result("D4 attack does not move foot anchor", foot_error <= EPSILON, "error=%.4fpx" % foot_error)
	var projectile_events: Array[Dictionary] = []
	visual.projectile_spawned.connect(func(projectile: MacrophageShooterProjectilePreview, direction: StringName, frame_index: int, muzzle_world: Vector2) -> void:
		projectile_events.append({"projectile": projectile, "direction": direction, "frame_index": frame_index, "muzzle_world": muzzle_world, "spawn_position": projectile.global_position, "spawn_direction": projectile.direction, "spawn_travelled": projectile.get_travelled_distance_px()})
	)
	await _wait_for_projectile_event(projectile_events)
	_assert_result("Attack frame 2 spawns exactly one live projectile", projectile_events.size() == 1 and int(projectile_events[0].get("frame_index", 0)) == 2)
	if not projectile_events.is_empty():
		var event: Dictionary = projectile_events[0]
		var projectile: MacrophageShooterProjectilePreview = event["projectile"] as MacrophageShooterProjectilePreview
		var muzzle_world: Vector2 = event["muzzle_world"] as Vector2
		var expected_muzzle: Vector2 = _independent_muzzle_world(visual, visual.get_current_direction(), 2)
		_assert_result("Projectile starts at manifest muzzle anchor", muzzle_world.distance_to(expected_muzzle) <= EPSILON, "error=%.4fpx" % muzzle_world.distance_to(expected_muzzle))
		var launch_direction: Vector2 = _d4_vector(visual.get_current_direction())
		var spawn_direction: Vector2 = event["spawn_direction"] as Vector2
		var spawn_direction_error: float = rad_to_deg(absf(spawn_direction.angle_to(launch_direction)))
		_assert_result("Bound projectile F02 spawn direction matches the current D4 direction", spawn_direction_error <= 0.05 and projectile.direction == spawn_direction, "spawn_direction=%s error=%.4fdeg" % [spawn_direction, spawn_direction_error])
		var trajectory: Dictionary = await _observe_tracking_after_launch(projectile, bound_enemy, "Bound projectile")
		_metrics["projectile_spawn_direction_error_degrees"] = spawn_direction_error
		_metrics["projectile_tracking_error_degrees"] = float(trajectory.get("tracking_error_degrees", 180.0))
		_metrics["muzzle_anchor_error_px"] = muzzle_world.distance_to(expected_muzzle)
	var selected_before_external_death: HeroCardEnemyAdapter = coordinator.get_bound_enemy()
	manager.tick(0.79)
	_assert_result("Living bound target is retained during cooldown", coordinator.get_bound_enemy() == selected_before_external_death and bound_enemy.hit_points == bound_hp_after_first)
	bound_enemy.take_damage(99)
	manager.tick(0.0)
	_assert_result("Dead bound target releases and switches to the nearest legal target", coordinator.get_bound_enemy() == moving_adapter and coordinator.get_engaged_enemy() == moving_adapter and not bound_adapter.is_movement_paused() and moving_adapter.is_movement_paused())
	await _destroy_context(context)


func _validate_enemy_enters_interception_radius() -> void:
	var context: Dictionary = _create_context(true)
	var path: Path2D = context["path"] as Path2D
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var manager: HeroCardManager = context["manager"] as HeroCardManager
	var validator: HeroCardPlacementValidator = context["validator"] as HeroCardPlacementValidator
	var hero_progress: float = 120.0
	var record: Dictionary = _add_enemy(context, 200.0, 1, 6)
	var adapter: HeroCardEnemyAdapter = record["adapter"] as HeroCardEnemyAdapter
	coordinator.register_enemy(adapter)
	manager.begin_deploy()
	manager.confirm_deploy(validator.validate_world_position(path.curve.sample_baked(hero_progress)))
	_assert_result("Enemy outside 72px is not prematurely engaged", coordinator.get_engaged_enemy() == null and not adapter.is_movement_paused(), "distance=%.3fpx" % path.curve.sample_baked(hero_progress).distance_to(adapter.get_world_position()))
	(record["follow"] as PathFollow2D).progress = 180.0
	var entered_distance: float = path.curve.sample_baked(hero_progress).distance_to(adapter.get_world_position())
	manager.tick(0.0)
	_assert_result("Enemy entering 72px establishes ENGAGED and pauses", entered_distance <= HERO_PROFILE.interception_radius_px and coordinator.get_engaged_enemy() == adapter and adapter.is_movement_paused(), "distance=%.3fpx" % entered_distance)
	await _destroy_context(context)


func _validate_hit_vfx_and_body_action() -> void:
	var context: Dictionary = _create_context(true)
	var path: Path2D = context["path"] as Path2D
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var manager: HeroCardManager = context["manager"] as HeroCardManager
	var validator: HeroCardPlacementValidator = context["validator"] as HeroCardPlacementValidator
	var binder: HeroCardShooterVisualBinder = context["binder"] as HeroCardShooterVisualBinder
	var record: Dictionary = _add_enemy(context, 180.0, 1, 8)
	coordinator.register_enemy(record["adapter"] as HeroCardEnemyAdapter)
	var placement: HeroCardPlacementResult = validator.validate_world_position(path.curve.sample_baked(120.0))
	manager.begin_deploy()
	manager.confirm_deploy(placement)
	manager.tick(0.0)
	var hero: HeroCardGrayboxActor = manager.get_hero()
	var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
	var action_before_hits: StringName = visual.get_current_action()
	var damage_events: Array[int] = []
	var visual_hit_events: Array[StringName] = []
	hero.damage_received.connect(func(actual_damage: int) -> void: damage_events.append(actual_damage))
	binder.visual_hit_spawned.connect(func(source_id: StringName) -> void: visual_hit_events.append(source_id))
	hero.take_damage(1)
	hero.take_damage(1)
	hero.take_damage(1)
	var hit_layer: Node = visual.get_node_or_null("HitVfxLayer")
	var visible_instances: int = hit_layer.get_child_count() if hit_layer != null else 0
	_assert_result("Three rapid damage sources create three concurrent hit VFX nodes", visual.get_active_hit_vfx_count() == 3 and visible_instances == 3, "active=%d nodes=%d" % [visual.get_active_hit_vfx_count(), visible_instances])
	_assert_result("Concurrent hit VFX does not restart or interrupt body attack", action_before_hits == MacrophageShooterRuntimeActor.ACTION_ATTACK and visual.get_current_action() == action_before_hits)
	_assert_result("Three take_damage(1) calls emit three one-damage events", damage_events == [1, 1, 1] and visual_hit_events.size() == 3, "damage_events=%s visual_events=%d" % [str(damage_events), visual_hit_events.size()])
	_assert_result("Concurrent damage remains mechanism HP damage", hero.get_hp() == HERO_PROFILE.hero_max_hp - 3)
	_metrics["hit_vfx_peak_concurrency"] = visual.get_active_hit_vfx_count()
	await get_tree().create_timer(0.35).timeout
	_assert_result("Completed concurrent hit VFX leaves no residual nodes", visual.get_active_hit_vfx_count() == 0 and hit_layer.get_child_count() == 0)
	_metrics["hit_vfx_residual_nodes"] = visual.get_active_hit_vfx_count()
	await _destroy_context(context)


func _validate_single_damage_event_semantics() -> void:
	var context: Dictionary = _create_context(true)
	var path: Path2D = context["path"] as Path2D
	var manager: HeroCardManager = context["manager"] as HeroCardManager
	var validator: HeroCardPlacementValidator = context["validator"] as HeroCardPlacementValidator
	var binder: HeroCardShooterVisualBinder = context["binder"] as HeroCardShooterVisualBinder
	manager.begin_deploy()
	manager.confirm_deploy(validator.validate_world_position(path.curve.sample_baked(500.0)))
	var hero: HeroCardGrayboxActor = manager.get_hero()
	var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
	var damage_events: Array[int] = []
	var visual_hit_events: Array[StringName] = []
	hero.damage_received.connect(func(actual_damage: int) -> void: damage_events.append(actual_damage))
	binder.visual_hit_spawned.connect(func(source_id: StringName) -> void: visual_hit_events.append(source_id))
	hero.take_damage(3)
	_assert_result("One take_damage(3) emits one actual_damage=3 event", damage_events == [3], "events=%s" % str(damage_events))
	_assert_result("One take_damage(3) subtracts 3 HP but spawns exactly one VFX", hero.get_hp() == HERO_PROFILE.hero_max_hp - 3 and visual_hit_events.size() == 1 and visual.get_active_hit_vfx_count() == 1, "hp=%d visual_events=%d active=%d" % [hero.get_hp(), visual_hit_events.size(), visual.get_active_hit_vfx_count()])
	var hp_after_valid_hit: int = hero.get_hp()
	hero.take_damage(0)
	hero.take_damage(-3)
	_assert_result("Zero and negative damage emit no event or VFX", hero.get_hp() == hp_after_valid_hit and damage_events == [3] and visual_hit_events.size() == 1)
	await get_tree().create_timer(0.35).timeout
	_assert_result("Single-hit VFX self-releases without residue", visual.get_active_hit_vfx_count() == 0)
	_metrics["single_damage_three_event_count"] = damage_events.size()
	_metrics["single_damage_three_vfx_count"] = visual_hit_events.size()
	await _destroy_context(context)


func _validate_death_unbind_cooldown_redeploy() -> void:
	var context: Dictionary = _create_context(true)
	var path: Path2D = context["path"] as Path2D
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var manager: HeroCardManager = context["manager"] as HeroCardManager
	var validator: HeroCardPlacementValidator = context["validator"] as HeroCardPlacementValidator
	var binder: HeroCardShooterVisualBinder = context["binder"] as HeroCardShooterVisualBinder
	var enemy_record: Dictionary = _add_enemy(context, 180.0, 1, 8)
	var adapter: HeroCardEnemyAdapter = enemy_record["adapter"] as HeroCardEnemyAdapter
	coordinator.register_enemy(adapter)
	var placement: HeroCardPlacementResult = validator.validate_world_position(path.curve.sample_baked(120.0))
	manager.begin_deploy()
	manager.confirm_deploy(placement)
	var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
	var observed_death_frames: Array[int] = []
	var observed_fade_alphas: Array[float] = []
	var death_finished: Array[bool] = [false]
	var lethal_damage_events: Array[int] = []
	var lethal_visual_events: Array[StringName] = []
	visual.body_frame_changed.connect(func(action: StringName, _direction: StringName, frame_index: int, _elapsed_ms: float) -> void:
		if action == MacrophageShooterRuntimeActor.ACTION_DEATH:
			observed_death_frames.append(frame_index)
	)
	visual.death_fade_changed.connect(func(alpha: float) -> void: observed_fade_alphas.append(alpha))
	binder.visual_death_finished.connect(func() -> void: death_finished[0] = true)
	binder.visual_hit_spawned.connect(func(source_id: StringName) -> void: lethal_visual_events.append(source_id))
	var hero: HeroCardGrayboxActor = manager.get_hero()
	hero.damage_received.connect(func(actual_damage: int) -> void: lethal_damage_events.append(actual_damage))
	hero.take_damage(0)
	hero.take_damage(-1)
	_assert_result("Invalid damage before death emits no event or VFX", lethal_damage_events.is_empty() and lethal_visual_events.is_empty())
	var remaining_hp_before_lethal: int = hero.get_hp()
	hero.take_damage(99)
	hero.take_damage(1)
	_assert_result("Lethal overkill emits remaining HP once and one VFX event", lethal_damage_events == [remaining_hp_before_lethal] and lethal_visual_events.size() == 1, "remaining=%d events=%s visual_events=%d" % [remaining_hp_before_lethal, str(lethal_damage_events), lethal_visual_events.size()])
	_assert_result("Damage after death emits no additional event or VFX", lethal_damage_events.size() == 1 and lethal_visual_events.size() == 1)
	var retired_damage_connections: int = 0
	var retired_health_connections: int = 0
	for connection: Dictionary in hero.damage_received.get_connections():
		var callback: Callable = connection.get("callable", Callable()) as Callable
		if callback.is_valid() and callback.get_object() == binder:
			retired_damage_connections += 1
	for connection: Dictionary in hero.health_changed.get_connections():
		var callback: Callable = connection.get("callable", Callable()) as Callable
		if callback.is_valid() and callback.get_object() == binder:
			retired_health_connections += 1
	_assert_result("Death disconnects binder damage and vital-bar listeners from the retired mechanism actor", retired_damage_connections == 0 and retired_health_connections == 0, "damage_connections=%d health_connections=%d" % [retired_damage_connections, retired_health_connections])
	_assert_result("Hero death enters 10-second COOLDOWN and removes active mechanism actor", manager.get_state() == HeroCardManager.State.COOLDOWN and manager.get_active_hero_count() == 0 and is_equal_approx(manager.get_cooldown_remaining(), 10.0))
	_assert_result("Death immediately releases ENGAGED enemy and restores movement", coordinator.get_engaged_enemy() == null and not adapter.is_movement_paused())
	_assert_result("Visual binder starts shooter death instead of dropping visual", visual.get_current_action() == MacrophageShooterRuntimeActor.ACTION_DEATH and binder.has_active_visual())
	_assert_result("Manager Coordinator and adapter hold no stale binding", manager.get_hero() == null and coordinator.get_engaged_enemy_node() == null and adapter.is_alive())
	manager.cooldown_tick(9.99)
	_assert_result("9.99 seconds remains blocked from deployment", manager.get_state() == HeroCardManager.State.COOLDOWN and not manager.begin_deploy())
	await get_tree().create_timer(1.05).timeout
	_assert_result("Shooter death plays F01 F02 F03 before fade", observed_death_frames == [1, 2, 3], "frames=%s" % str(observed_death_frames))
	_assert_result("Death visual alpha decreases and finishes hidden/freed", observed_fade_alphas.size() >= 2 and _has_decreasing_alpha(observed_fade_alphas) and death_finished[0] and not binder.has_active_visual())
	manager.cooldown_tick(0.01)
	_assert_result("10.00 seconds returns Manager READY", manager.get_state() == HeroCardManager.State.READY and manager.get_cooldown_remaining() <= 0.001)
	var second_progress: float = 1500.0
	var second: HeroCardPlacementResult = validator.validate_world_position(path.curve.sample_baked(second_progress))
	var redeployed: bool = manager.begin_deploy() and manager.confirm_deploy(second)
	var redeployed_visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
	var redeployed_hero: HeroCardGrayboxActor = manager.get_hero()
	_assert_result("Cooldown completion permits free deployment at another legal road anchor", redeployed and manager.get_current_deploy_cost() == 0 and manager.get_active_hero_count() == 1)
	_assert_result("Redeployment creates one fresh shooter visual at the new foot anchor", redeployed_visual != null and redeployed_visual.global_position.distance_to(second.anchor_world_position) <= EPSILON)
	var visual_events_before_redeploy_hit: int = lethal_visual_events.size()
	redeployed_hero.take_damage(1)
	var redeployed_vital_bars: Ch01VitalBars = redeployed_visual.get_health_bar()
	_assert_result("Redeployed hero reconnects both display listeners, restores full vital bar, and preserves one VFX per damage event", redeployed_hero.damage_received.get_connections().size() == 1 and redeployed_hero.health_changed.get_connections().size() == 1 and redeployed_vital_bars != null and is_equal_approx(redeployed_vital_bars.get_health_ratio(), 1.0) and lethal_visual_events.size() == visual_events_before_redeploy_hit + 1 and redeployed_visual.get_active_hit_vfx_count() == 1, "damage_connections=%d health_connections=%d added_events=%d active=%d" % [redeployed_hero.damage_received.get_connections().size(), redeployed_hero.health_changed.get_connections().size(), lethal_visual_events.size() - visual_events_before_redeploy_hit, redeployed_visual.get_active_hit_vfx_count()])
	_metrics["death_frames"] = observed_death_frames
	_metrics["death_fade_samples"] = observed_fade_alphas.size()
	_metrics["lethal_actual_damage_events"] = lethal_damage_events
	_metrics["lethal_visual_event_count"] = 1
	await _destroy_context(context)


func _validate_replaceability_and_independence() -> void:
	var mechanism_context: Dictionary = _create_context(false)
	var path: Path2D = mechanism_context["path"] as Path2D
	var manager: HeroCardManager = mechanism_context["manager"] as HeroCardManager
	var validator: HeroCardPlacementValidator = mechanism_context["validator"] as HeroCardPlacementValidator
	var placement: HeroCardPlacementResult = validator.validate_world_position(path.curve.sample_baked(500.0))
	var mechanism_only_deployed: bool = manager.begin_deploy() and manager.confirm_deploy(placement)
	_assert_result("Hero Card mechanism runs with shooter binder disabled", mechanism_only_deployed and manager.get_active_hero_count() == 1 and not (mechanism_context["container"] as Node).find_children("*", "MacrophageShooterRuntimeActor", true, false).size() > 0)
	await _destroy_context(mechanism_context)
	var visual_only: MacrophageShooterRuntimeActor = SHOOTER_SCENE.instantiate() as MacrophageShooterRuntimeActor
	add_child(visual_only)
	visual_only.set_projectile_profile(HERO_PROFILE.attack_profile.projectile_profile)
	_assert_result("Shooter visual controller runs without HeroCard Manager", visual_only.is_ready_for_review() and visual_only.play_idle())
	visual_only.queue_free()
	await get_tree().process_frame


func _create_context(with_binder: bool) -> Dictionary:
	var container: Node2D = Node2D.new()
	add_child(container)
	var path: Path2D = Path2D.new()
	path.curve = GEOMETRY.build_curve(GEOMETRY.load_manifest())
	container.add_child(path)
	var validator: HeroCardPlacementValidator = HeroCardPlacementValidator.new(path, GEOMETRY.ROAD_CORE_WIDTH)
	var coordinator: EngagementCoordinator = EngagementCoordinator.new()
	container.add_child(coordinator)
	var manager: HeroCardManager = HeroCardManager.new()
	container.add_child(manager)
	manager.configure(HERO_PROFILE, HERO_SCENE, validator, coordinator, container)
	var binder: HeroCardShooterVisualBinder
	if with_binder:
		binder = HeroCardShooterVisualBinder.new()
		container.add_child(binder)
		binder.configure(manager, container)
	return {"container": container, "path": path, "validator": validator, "coordinator": coordinator, "manager": manager, "binder": binder}


func _add_enemy(context: Dictionary, progress: float, spawn_order: int, hp: int) -> Dictionary:
	var path: Path2D = context["path"] as Path2D
	var follow: PathFollow2D = PathFollow2D.new()
	follow.rotates = false
	path.add_child(follow)
	follow.progress = progress
	var enemy: ValidationEnemy = ValidationEnemy.new()
	enemy.hit_points = hp
	enemy.maximum_hit_points = hp
	enemy.display_name = "E%d" % spawn_order
	follow.add_child(enemy)
	var adapter: HeroCardEnemyAdapter = HeroCardEnemyAdapter.new(enemy, follow, spawn_order)
	return {"follow": follow, "enemy": enemy, "adapter": adapter}


func _destroy_context(context: Dictionary) -> void:
	var container: Node = context.get("container", null) as Node
	if container != null and is_instance_valid(container):
		container.queue_free()
	await get_tree().process_frame


func _export_real_viewports() -> void:
	await _capture_scenario("legal_deploy_anchor", SIZE_1536)
	await _capture_scenario("single_engaged_other_moves", SIZE_1536)
	await _capture_scenario("bound_attack_projectile", SIZE_1536)
	await _capture_scenario("concurrent_hit_vfx", SIZE_1536)
	await _capture_scenario("overhead_health_damaged", SIZE_1536)
	await _capture_scenario("death_fade_unbind", SIZE_1536)
	await _capture_scenario("cooldown_redeploy", SIZE_1536)
	await _capture_scenario("overhead_health_readability", SIZE_960)


func _capture_scenario(scenario: String, size: Vector2i) -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	add_child(viewport)
	var stage: Node2D = Node2D.new()
	stage.scale = Vector2(float(size.x) / 1920.0, float(size.y) / 1080.0)
	viewport.add_child(stage)
	var canvas: ReviewCanvas = ReviewCanvas.new()
	canvas.curve = GEOMETRY.build_curve(GEOMETRY.load_manifest())
	stage.add_child(canvas)
	var path: Path2D = Path2D.new()
	path.curve = canvas.curve
	stage.add_child(path)
	_add_title(stage, _scenario_title(scenario), _scenario_subtitle(scenario))
	var context: Dictionary = _create_stage_context(stage, path)
	await _configure_stage_scenario(context, canvas, scenario)
	var filename: String = "ch01_hero_card_shooter_%s_%dx%d.png" % [scenario, size.x, size.y]
	var path_value: String = _output_dir.path_join(filename)
	await _wait_frames(6)
	var texture: ViewportTexture = viewport.get_texture()
	var image: Image = texture.get_image() if texture != null else null
	var save_error: Error = image.save_png(path_value) if image != null and not image.is_empty() else ERR_CANT_CREATE
	var reloaded: Image = Image.load_from_file(path_value) if save_error == OK and FileAccess.file_exists(path_value) else null
	var valid_capture: bool = reloaded != null and not reloaded.is_empty() and reloaded.get_size() == size and not FileAccess.get_file_as_bytes(path_value).is_empty()
	_assert_result("Real viewport exported: %s" % filename, save_error == OK and valid_capture, "size=%s save=%s" % [reloaded.get_size() if reloaded != null else Vector2i.ZERO, error_string(save_error)])
	if save_error == OK and valid_capture:
		_screenshots.append(path_value)
	viewport.queue_free()
	await get_tree().process_frame


func _create_stage_context(stage: Node2D, path: Path2D) -> Dictionary:
	var validator: HeroCardPlacementValidator = HeroCardPlacementValidator.new(path, GEOMETRY.ROAD_CORE_WIDTH)
	var coordinator: EngagementCoordinator = EngagementCoordinator.new()
	stage.add_child(coordinator)
	var manager: HeroCardManager = HeroCardManager.new()
	stage.add_child(manager)
	manager.configure(HERO_PROFILE, HERO_SCENE, validator, coordinator, stage)
	var binder: HeroCardShooterVisualBinder = HeroCardShooterVisualBinder.new()
	stage.add_child(binder)
	binder.configure(manager, stage)
	return {"container": stage, "path": path, "validator": validator, "coordinator": coordinator, "manager": manager, "binder": binder}


func _configure_stage_scenario(context: Dictionary, canvas: ReviewCanvas, scenario: String) -> void:
	var path: Path2D = context["path"] as Path2D
	var validator: HeroCardPlacementValidator = context["validator"] as HeroCardPlacementValidator
	var manager: HeroCardManager = context["manager"] as HeroCardManager
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var binder: HeroCardShooterVisualBinder = context["binder"] as HeroCardShooterVisualBinder
	match scenario:
		"legal_deploy_anchor":
			var progress: float = 640.0
			var anchor: Vector2 = path.curve.sample_baked(progress)
			var invalid: Vector2 = anchor + _normal_at_progress(path.curve, progress) * 70.0
			canvas.markers = [{"position": anchor, "color": Color("#67ef8b"), "radius": 34.0}, {"position": invalid, "color": Color("#ff5f6d"), "radius": 34.0}]
			manager.begin_deploy()
			manager.confirm_deploy(validator.validate_world_position(path.to_global(anchor)))
			_add_label(context["container"] as Node, "GREEN LEGAL ANCHOR / 绿色合法锚点", Vector2(690.0, 845.0), 24, Color("#7effa0"))
			_add_label(context["container"] as Node, "RED CANCELS PENDING / 红色仅取消待确认", Vector2(690.0, 890.0), 22, Color("#ff8b93"))
		"single_engaged_other_moves":
			var bound: Dictionary = _add_stage_enemy(context, 180.0, 1, 6, true)
			var moving: Dictionary = _add_stage_enemy(context, 205.0, 2, 6, false)
			coordinator.register_enemy(bound["adapter"] as HeroCardEnemyAdapter)
			coordinator.register_enemy(moving["adapter"] as HeroCardEnemyAdapter)
			manager.begin_deploy()
			manager.confirm_deploy(validator.validate_world_position(path.to_global(path.curve.sample_baked(120.0))))
			(moving["follow"] as PathFollow2D).progress += 35.0
			manager.tick(0.0)
			_add_label(context["container"] as Node, "ENGAGED + PAUSED / 已绑定并暂停", Vector2(145.0, 560.0), 23, Color("#ff6ba8"))
			_add_label(context["container"] as Node, "UNBOUND MOVES / 未绑定继续", Vector2(145.0, 605.0), 23, Color("#79d9ff"))
		"bound_attack_projectile":
			var target: Dictionary = _add_stage_enemy(context, 180.0, 1, 8, true)
			coordinator.register_enemy(target["adapter"] as HeroCardEnemyAdapter)
			manager.begin_deploy()
			manager.confirm_deploy(validator.validate_world_position(path.to_global(path.curve.sample_baked(120.0))))
			manager.tick(0.0)
			await get_tree().create_timer(0.16).timeout
			_add_label(context["container"] as Node, "F02 PROJECTILE FROM MUZZLE / F02投射物从枪口生成", Vector2(180.0, 560.0), 24, Color("#78e6ff"))
			_add_label(context["container"] as Node, "BOUND TARGET ONLY / 只攻击绑定目标", Vector2(180.0, 605.0), 22, Color("#ff78ac"))
		"concurrent_hit_vfx":
			var target: Dictionary = _add_stage_enemy(context, 180.0, 1, 8, true)
			coordinator.register_enemy(target["adapter"] as HeroCardEnemyAdapter)
			manager.begin_deploy()
			manager.confirm_deploy(validator.validate_world_position(path.to_global(path.curve.sample_baked(120.0))))
			manager.tick(0.0)
			await get_tree().create_timer(0.145).timeout
			var hero: HeroCardGrayboxActor = manager.get_hero()
			hero.take_damage(1)
			hero.take_damage(1)
			hero.take_damage(1)
			var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
			var hit_layer: Node = visual.get_node_or_null("HitVfxLayer")
			if hit_layer != null and hit_layer.get_child_count() == 3:
				var hit_anchor_local: Vector2 = (context["container"] as Node2D).to_local((hit_layer.get_child(0) as Node2D).global_position)
				_add_hit_instance_outlines(context["container"] as Node2D, hit_anchor_local)
			_add_label(context["container"] as Node, "3 LIVE HIT VFX, SAME ANCHOR / 3个并发受击特效，同一锚点", Vector2(140.0, 560.0), 24, Color("#ff8c91"))
			_add_label(context["container"] as Node, "OUTLINES IDENTIFY NODES, NOT EFFECT ART / 轮廓标节点，不是特效素材", Vector2(140.0, 605.0), 20, Color("#78e6ff"))
			_add_label(context["container"] as Node, "BODY ACTION UNINTERRUPTED / 主体动作不中断", Vector2(140.0, 645.0), 22, Color("#ffe08a"))
		"overhead_health_damaged", "overhead_health_readability":
			var target: Dictionary = _add_stage_enemy(context, 180.0, 1, 8, true)
			coordinator.register_enemy(target["adapter"] as HeroCardEnemyAdapter)
			manager.begin_deploy()
			manager.confirm_deploy(validator.validate_world_position(path.to_global(path.curve.sample_baked(120.0))))
			var hero: HeroCardGrayboxActor = manager.get_hero()
			hero.take_damage(2)
			var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
			var vital_bars: Ch01VitalBars = visual.get_health_bar() if visual != null else null
			_assert_result("Overhead-health viewport keeps the damaged bar synchronized", vital_bars != null and is_equal_approx(vital_bars.get_health_ratio(), float(hero.get_hp()) / float(hero.get_max_hp())))
			_add_label(context["container"] as Node, "OVERHEAD HEALTH BAR / 头顶生命条", Vector2(145.0, 560.0), 24, Color("#7effa0"))
			_add_label(context["container"] as Node, "DAMAGED RATIO, NO NUMERIC TEXT / 受伤比例，无数字文字", Vector2(145.0, 605.0), 22, Color("#78e6ff"))
		"death_fade_unbind":
			var target: Dictionary = _add_stage_enemy(context, 180.0, 1, 8, false)
			coordinator.register_enemy(target["adapter"] as HeroCardEnemyAdapter)
			manager.begin_deploy()
			manager.confirm_deploy(validator.validate_world_position(path.to_global(path.curve.sample_baked(120.0))))
			manager.get_hero().take_damage(HERO_PROFILE.hero_max_hp)
			(target["follow"] as PathFollow2D).progress += 45.0
			await get_tree().create_timer(0.72).timeout
			_add_label(context["container"] as Node, "DEATH F03 + VISUAL FADE / 死亡F03与视觉渐隐", Vector2(150.0, 560.0), 24, Color("#f5c7ff"))
			_add_label(context["container"] as Node, "ENEMY RELEASED + MOVING / 敌人解绑并恢复移动", Vector2(150.0, 605.0), 22, Color("#7ff0a0"))
		"cooldown_redeploy":
			manager.begin_deploy()
			manager.confirm_deploy(validator.validate_world_position(path.to_global(path.curve.sample_baked(120.0))))
			manager.get_hero().take_damage(HERO_PROFILE.hero_max_hp)
			await get_tree().process_frame
			manager.cooldown_tick(10.0)
			var redeploy_anchor: Vector2 = path.curve.sample_baked(1500.0)
			manager.begin_deploy()
			manager.confirm_deploy(validator.validate_world_position(path.to_global(redeploy_anchor)))
			_assert_result("Redeploy viewport contains a fresh integrated shooter visual", binder.get_visual_actor() != null and binder.get_visual_actor().is_ready_for_review())
			canvas.markers = [{"position": redeploy_anchor, "color": Color("#67ef8b"), "radius": 38.0}]
			_add_label(context["container"] as Node, "10.00s → READY → FREE REDEPLOY / 10秒后就绪并免费重部署", redeploy_anchor + Vector2(-300.0, -125.0), 24, Color("#7effa0"))
		"readability":
			var target: Dictionary = _add_stage_enemy(context, 180.0, 1, 8, true)
			var moving: Dictionary = _add_stage_enemy(context, 230.0, 2, 8, false)
			coordinator.register_enemy(target["adapter"] as HeroCardEnemyAdapter)
			coordinator.register_enemy(moving["adapter"] as HeroCardEnemyAdapter)
			manager.begin_deploy()
			manager.confirm_deploy(validator.validate_world_position(path.to_global(path.curve.sample_baked(120.0))))
			manager.tick(0.0)
			await get_tree().create_timer(0.145).timeout
			manager.get_hero().take_damage(1)
			_add_label(context["container"] as Node, "960×540 ORIGINAL SCALE / 960×540原比例", Vector2(145.0, 555.0), 24, Color("#78e6ff"))
			_add_label(context["container"] as Node, "SHOOTER + PROJECTILE + HIT VFX / 射手、投射物与受击特效", Vector2(145.0, 600.0), 22, Color("#ffe08a"))
	canvas.queue_redraw()
	var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
	if visual != null:
		_add_foot_marker(context["container"] as Node2D, (context["container"] as Node2D).to_local(visual.global_position))


func _add_stage_enemy(context: Dictionary, progress: float, spawn_order: int, hp: int, bound_visual: bool) -> Dictionary:
	var record: Dictionary = _add_enemy(context, progress, spawn_order, hp)
	var enemy: ValidationEnemy = record["enemy"] as ValidationEnemy
	enemy.bound_visual = bound_visual
	enemy.display_color = Color("#e9ad4d") if bound_visual else Color("#5db6d4")
	enemy.queue_redraw()
	return record


func _add_title(parent: Node, title: String, subtitle: String) -> void:
	_add_label(parent, title, Vector2(58.0, 42.0), 36, Color("#f4fbff"))
	_add_label(parent, subtitle, Vector2(60.0, 93.0), 22, Color("#a9c1ca"))
	_add_label(parent, "REAL GODOT VIEWPORT / 真实Godot视口", Vector2(1450.0, 50.0), 21, Color("#72e1ff"))
	_add_label(parent, "NON-FINAL GRAYBOX / 非正式灰盒", Vector2(1450.0, 88.0), 20, Color("#ffcf72"))


func _add_label(parent: Node, text: String, position: Vector2, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.position = position
	label.size = Vector2(1000.0, 48.0)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


func _add_foot_marker(parent: Node2D, position_value: Vector2) -> void:
	var horizontal: Line2D = Line2D.new()
	horizontal.points = PackedVector2Array([position_value + Vector2(-16.0, 0.0), position_value + Vector2(16.0, 0.0)])
	horizontal.default_color = Color("#68f58a")
	horizontal.width = 4.0
	horizontal.z_index = 50
	parent.add_child(horizontal)
	var vertical: Line2D = Line2D.new()
	vertical.points = PackedVector2Array([position_value + Vector2(0.0, -16.0), position_value + Vector2(0.0, 16.0)])
	vertical.default_color = Color("#68f58a")
	vertical.width = 4.0
	vertical.z_index = 50
	parent.add_child(vertical)


func _add_hit_instance_outlines(parent: Node2D, center: Vector2) -> void:
	var colors: Array[Color] = [Color("#ff6f77"), Color("#ffd166"), Color("#65d9ff")]
	for index: int in range(3):
		var outline: Line2D = Line2D.new()
		var points: PackedVector2Array = PackedVector2Array()
		var radius: float = 36.0 + float(index) * 9.0
		for point_index: int in range(33):
			var angle: float = TAU * float(point_index) / 32.0
			points.append(center + Vector2(cos(angle), sin(angle)) * radius)
		outline.points = points
		outline.default_color = colors[index]
		outline.width = 2.5
		outline.z_index = 60
		parent.add_child(outline)


func _scenario_title(scenario: String) -> String:
	match scenario:
		"legal_deploy_anchor": return "LEGAL DEPLOY + FOOT ANCHOR / 合法部署与脚底锚定"
		"single_engaged_other_moves": return "ONE ENGAGED, OTHERS MOVE / 单敌交战，其他继续"
		"bound_attack_projectile": return "BOUND ATTACK + PROJECTILE / 绑定攻击与投射物"
		"concurrent_hit_vfx": return "CONCURRENT HIT VFX / 并发受击特效"
		"death_fade_unbind": return "DEATH FADE + UNBIND / 死亡渐隐与解绑"
		"cooldown_redeploy": return "COOLDOWN + REDEPLOY / 冷却与重新部署"
		"overhead_health_damaged": return "OVERHEAD HEALTH AFTER DAMAGE / 受伤后的头顶生命条"
		"overhead_health_readability": return "OVERHEAD HEALTH READABILITY / 头顶生命条可读性"
	return "INTEGRATION REVIEW / 整合评审"


func _scenario_subtitle(_scenario: String) -> String:
	return "Hero Card P0 mechanism + Macrophage Shooter R1 visual / 英雄卡P0机制 + 巨噬细胞射手R1视觉"


func _normal_at_progress(curve: Curve2D, progress: float) -> Vector2:
	var before: Vector2 = curve.sample_baked(maxf(progress - 2.0, 0.0))
	var after: Vector2 = curve.sample_baked(minf(progress + 2.0, curve.get_baked_length()))
	return (after - before).normalized().orthogonal()


func _independent_d4_direction(from_world: Vector2, target_world: Vector2) -> StringName:
	var delta: Vector2 = target_world - from_world
	if absf(delta.x) >= absf(delta.y):
		return &"east" if delta.x >= 0.0 else &"west"
	return &"south" if delta.y >= 0.0 else &"north"


func _d4_vector(direction: StringName) -> Vector2:
	match direction:
		&"north": return Vector2.UP
		&"south": return Vector2.DOWN
		&"west": return Vector2.LEFT
	return Vector2.RIGHT


func _observe_tracking_after_launch(projectile: MacrophageShooterProjectilePreview, target: Node2D, label: String) -> Dictionary:
	for frame_index: int in range(8):
		if not is_instance_valid(projectile) or projectile.get_travelled_distance_px() > projectile.initial_straight_distance_px + EPSILON:
			break
		await get_tree().process_frame
	var tracking_error: float = 180.0
	if is_instance_valid(projectile) and target != null and is_instance_valid(target):
		var desired_direction: Vector2 = (target.global_position - projectile.global_position).normalized()
		if not desired_direction.is_zero_approx():
			tracking_error = rad_to_deg(absf(projectile.direction.angle_to(desired_direction)))
	_assert_result("%s turns toward its bound target after the first 24px" % label, is_instance_valid(projectile) and projectile.has_entered_tracking_phase() and tracking_error <= 0.05, "travel=%.3f tracking_error=%.4fdeg" % [projectile.get_travelled_distance_px() if is_instance_valid(projectile) else -1.0, tracking_error])
	return {"tracking_error_degrees": tracking_error}


func _wait_frames(count: int) -> void:
	for frame_index: int in range(maxi(count, 0)):
		await get_tree().process_frame


func _wait_for_projectile_event(events: Array[Dictionary]) -> void:
	for frame_index: int in range(16):
		if not events.is_empty():
			return
		await get_tree().process_frame


func _independent_muzzle_world(actor: MacrophageShooterRuntimeActor, direction: StringName, frame_number: int) -> Vector2:
	var frames: Dictionary = _manifest.get("frames", {}) as Dictionary
	var direction_frames: Dictionary = frames.get(String(direction), {}) as Dictionary
	var attack_frames: Array = direction_frames.get("attack", []) as Array
	if frame_number < 1 or frame_number > attack_frames.size():
		return Vector2.INF
	var frame: Dictionary = attack_frames[frame_number - 1] as Dictionary
	var muzzle: Vector2 = _vector2_from_array(frame.get("muzzle_anchor_px", []))
	return actor.get_body_sprite().to_global(muzzle)


func _vector2_from_array(value: Variant) -> Vector2:
	if not value is Array or (value as Array).size() != 2:
		return Vector2.INF
	var values: Array = value as Array
	return Vector2(float(values[0]), float(values[1]))


func _has_decreasing_alpha(values: Array[float]) -> bool:
	var saw_drop: bool = false
	for index: int in range(1, values.size()):
		if values[index] < values[index - 1] - 0.001:
			saw_drop = true
		if values[index] > values[index - 1] + 0.001:
			return false
	return saw_drop and values[-1] <= 0.001


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}


func _assert_result(label: String, passed: bool, evidence: String = "") -> void:
	_tests += 1
	if passed:
		_passes += 1
		print("PASS hero card shooter integration: %s%s" % [label, " | " + evidence if not evidence.is_empty() else ""])
	else:
		_failures += 1
		printerr("FAIL hero card shooter integration: %s%s" % [label, " | " + evidence if not evidence.is_empty() else ""])
	_results.append({"label": label, "passed": passed, "evidence": evidence})


func _write_json_log() -> void:
	var report: Dictionary = {
		"task_id": "CH01-HEROCARD-SHOOTER-INTEGRATION-VERIFY-01",
		"asset_status": "production_wip",
		"not_final": true,
		"demo_integration": false,
		"godot_version": Engine.get_version_info().get("string", ""),
		"renderer": RenderingServer.get_current_rendering_method(),
		"tests": _tests,
		"passes": _passes,
		"failures": _failures,
		"metrics": _metrics,
		"screenshots": _screenshots,
		"results": _results,
		"acceptance_evidence": {
			"deployment": {"basis": "Curve2D closest-point distance and manifest foot anchor", "evidence": "legal deploy screenshot plus measured anchor error", "does_not_prove": "Demo input or final HUD"},
			"engagement": {"basis": "Independent enemy progress deltas and nearest-distance oracle", "evidence": "bound pause and unbound movement records", "does_not_prove": "navigation or multi-path behavior"},
			"attack": {"basis": "Manifest F02 muzzle transform, four signal-time D4 spawn directions, and post-24px tracking against a live bound target", "evidence": "F02 projectile screenshot plus spawn/tracking metrics", "does_not_prove": "the first 24px SceneTree movement; that is independently covered by CH01-HERO-SHOOTER-RANGED-BIND-PROJECTILE-01"},
			"damage_event": {"basis": "Independent damage_received payload and binder visual-hit event counts", "evidence": "take_damage(3) -> one [3] event/one VFX; three take_damage(1) -> [1,1,1]/three VFX; overkill -> remaining HP once", "does_not_prove": "armor, resistance, shields, critical hits, or future combat settlement rules"},
			"hit_vfx": {"basis": "Independent damage-event count, live-node count and body action observation", "evidence": "one valid damage call maps to one VFX event; three calls peak at three nodes and release to zero", "does_not_prove": "future VFX throttling policy or final visual density approval"},
			"death_cooldown": {"basis": "Manager state, adapter pause flag, frame/fade signals and exact ticks", "evidence": "death sequence, released enemy, 9.99/10.00 records", "does_not_prove": "Demo HUD or economy tradeoff"},
			"independence": {"basis": "Mechanism-only and visual-only instantiation", "evidence": "both modes run without the other", "does_not_prove": "arbitrary future replacement compatibility"},
		},
		"evidence_responsibility": {
			"integration_review": "Four-direction F02 muzzle and signal-time D4 direction, post-24px tracking, BOUND/ENGAGED, damage, death, cooldown, redeploy, screenshots, and replaceability.",
			"ranged_projectile_specialist": "Real SceneTree first-24px movement for direct and diagonal targets, 359/360/361 and 72px boundaries, dead-target continuation, and 45/47/48 layers.",
			"combined_scope": "Both validation scenes together cover the approved ranged-binding and visual-projectile contract; neither scene alone proves the full contract.",
		},
		"known_limits": [
			"This is an independent integration review, not formal Demo integration.",
			"P0 values remain temporary mechanism-test values, not formal balance.",
			"Macrophage Shooter R1 remains production_wip and not final art.",
			"The known progress=0 graybox crop debt is not addressed here.",
		],
	}
	var file: FileAccess = FileAccess.open(_output_dir.path_join("ch01_hero_card_shooter_integration_validation.json"), FileAccess.WRITE)
	if file == null:
		printerr("ERROR: cannot write integration validation JSON")
		return
	file.store_string(JSON.stringify(report, "\t"))


func _print_summary() -> void:
	print("CH01_HERO_CARD_SHOOTER_INTEGRATION tests=%d pass=%d fail=%d" % [_tests, _passes, _failures])
	print("HERO_CARD_SHOOTER_METRIC anchor_error_px=%.4f muzzle_error_px=%.4f tracking_error_deg=%.4f hit_peak=%d hit_residual=%d" % [
		float(_metrics.get("deployment_anchor_error_px", -1.0)),
		float(_metrics.get("muzzle_anchor_error_px", -1.0)),
		float(_metrics.get("projectile_tracking_error_degrees", -1.0)),
		int(_metrics.get("hit_vfx_peak_concurrency", -1)),
		int(_metrics.get("hit_vfx_residual_nodes", -1)),
	])


func _parse_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
	return ""

