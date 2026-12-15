extends Node2D

const GEOMETRY: Script = preload("res://ch01_r4_path_geometry.gd")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const HERO_SCENE: PackedScene = preload("res://hero_card_graybox_actor.tscn")

var _checks: int = 0
var _failures: int = 0


class SmokeEnemy:
	extends Node2D

	signal died(enemy: Node2D)

	var hp: int = 3
	var attack_count: int = 0

	func take_damage(amount: int) -> void:
		hp = maxi(hp - amount, 0)
		if hp <= 0:
			died.emit(self)

	func is_dead() -> bool:
		return hp <= 0

	func play_attack() -> void:
		attack_count += 1


func _ready() -> void:
	call_deferred("_run_smoke")


func _run_smoke() -> void:
	var manifest: Dictionary = GEOMETRY.load_manifest()
	var path: Path2D = Path2D.new()
	path.curve = GEOMETRY.build_curve(manifest)
	add_child(path)
	var validator: HeroCardPlacementValidator = HeroCardPlacementValidator.new(path, GEOMETRY.ROAD_CORE_WIDTH)
	var coordinator: EngagementCoordinator = EngagementCoordinator.new()
	add_child(coordinator)
	var manager: HeroCardManager = HeroCardManager.new()
	add_child(manager)
	manager.configure(HERO_PROFILE, HERO_SCENE, validator, coordinator, self)
	_smoke("profile has explicit production WIP graybox state", HERO_PROFILE.has_valid_runtime_values())
	_smoke("manager begins in READY and deploy cost is zero", manager.get_state() == HeroCardManager.State.READY and manager.get_current_deploy_cost() == 0)
	var invalid_scene: PackedScene = PackedScene.new()
	var invalid_root: Node2D = Node2D.new()
	invalid_scene.pack(invalid_root)
	invalid_root.free()
	var failure_coordinator: EngagementCoordinator = EngagementCoordinator.new()
	add_child(failure_coordinator)
	var failure_manager: HeroCardManager = HeroCardManager.new()
	add_child(failure_manager)
	failure_manager.configure(HERO_PROFILE, invalid_scene, validator, failure_coordinator, self)
	var entry_world: Vector2 = path.to_global(path.curve.sample_baked(0.0))
	var entry_placement: HeroCardPlacementResult = validator.validate_world_position(entry_world)
	_smoke("entry centerline remains a legal hero-card deployment anchor", entry_placement.allowed and is_zero_approx(entry_placement.path_progress))
	var failure_started: bool = failure_manager.begin_deploy()
	var failure_confirmed: bool = failure_manager.confirm_deploy(entry_placement)
	_smoke(
		"failed confirmation clears the temporary instance and returns DEPLOYING to READY",
		failure_started and not failure_confirmed and failure_manager.get_state() == HeroCardManager.State.READY and failure_manager.get_active_hero_count() == 0
	)
	var anchor_progress: float = 0.0
	var anchor_world: Vector2 = path.to_global(path.curve.sample_baked(anchor_progress))
	var placement: HeroCardPlacementResult = validator.validate_world_position(anchor_world)
	_smoke("R4 centerline point produces a hero-card anchor", placement.allowed and placement.reason == HeroCardPlacementValidator.REASON_ALLOWED)
	_smoke("begin_deploy enters DEPLOYING", manager.begin_deploy() and manager.get_state() == HeroCardManager.State.DEPLOYING)
	_smoke("confirm_deploy creates one free hero", manager.confirm_deploy(placement) and manager.get_state() == HeroCardManager.State.DEPLOYED and manager.get_active_hero_count() == 1)
	var enemy_follow: PathFollow2D = PathFollow2D.new()
	path.add_child(enemy_follow)
	enemy_follow.progress = anchor_progress
	var enemy: SmokeEnemy = SmokeEnemy.new()
	enemy_follow.add_child(enemy)
	var enemy_adapter: HeroCardEnemyAdapter = HeroCardEnemyAdapter.new(enemy, enemy_follow, 1)
	_smoke("enemy adapter accepts the narrow path enemy contract", coordinator.register_enemy(enemy_adapter))
	_smoke("deployment can immediately engage an enemy already at the anchor", coordinator.try_acquire_target() and coordinator.get_engaged_enemy() == enemy_adapter)
	var expected_entry_stop_progress: float = minf(HERO_PROFILE.engaged_stop_gap_px, path.curve.get_baked_length())
	var entry_fallback_passed: bool = (
		enemy_adapter.is_movement_paused()
		and coordinator.get_last_stop_direction() == EngagementCoordinator.STOP_DIRECTION_GOAL
		and is_equal_approx(coordinator.get_last_stop_progress(), expected_entry_stop_progress)
		and is_equal_approx(enemy_follow.progress, expected_entry_stop_progress)
	)
	_smoke("entry engagement falls forward toward the goal and preserves the visible stop gap", entry_fallback_passed)
	print(
		"ENTRY_FALLBACK_IMPLEMENTATION_SMOKE direction=%s hero_progress=%.2f enemy_stop_progress=%.2f gap=%.2f" % [
			coordinator.get_last_stop_direction(),
			anchor_progress,
			enemy_follow.progress,
			HERO_PROFILE.engaged_stop_gap_px,
		]
	)
	var held_progress: float = enemy_follow.progress
	enemy_follow.progress += 30.0
	manager.tick(0.0)
	_smoke("coordinator restores only the engaged enemy held progress", is_equal_approx(enemy_follow.progress, held_progress))
	var hp_before: int = enemy.hp
	manager.tick(HERO_PROFILE.attack_profile.attack_interval_seconds)
	_smoke("graybox hero attacks only its bound target", enemy.hp == hp_before - HERO_PROFILE.attack_profile.damage)
	var hero: HeroCardGrayboxActor = manager.get_hero()
	hero.take_damage(HERO_PROFILE.hero_max_hp)
	_smoke("hero death enters configurable cooldown and releases enemy", manager.get_state() == HeroCardManager.State.COOLDOWN and not enemy_adapter.is_movement_paused())
	manager.cooldown_tick(HERO_PROFILE.get_effective_redeploy_cooldown_seconds())
	_smoke("cooldown returns manager to READY for free redeploy", manager.get_state() == HeroCardManager.State.READY and manager.get_current_deploy_cost() == 0)
	_smoke("deployed hero has no active withdraw path", not manager.can_withdraw_deployed_hero())
	print("HERO_CARD_MECHANISM_IMPLEMENTATION_SMOKE checks=%d pass=%d fail=%d" % [_checks, _checks - _failures, _failures])
	get_tree().quit(0 if _failures == 0 else 1)


func _smoke(label: String, passed: bool) -> void:
	_checks += 1
	if not passed:
		_failures += 1
	print("%s implementation smoke: %s" % ["PASS" if passed else "FAIL", label])

