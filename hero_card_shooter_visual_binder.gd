class_name HeroCardShooterVisualBinder
extends Node

signal visual_attached(visual: MacrophageShooterRuntimeActor)
signal visual_attack_started(target: Node2D, direction: StringName)
signal visual_projectile_aimed(
	projectile: MacrophageShooterProjectilePreview,
	muzzle_world: Vector2,
	target_world: Vector2,
	direction_error_degrees: float
)
signal visual_projectile_impacted(target: Node2D, position_world: Vector2, damage: int)
signal visual_projectile_suppressed(direction: StringName, frame_index: int, muzzle_world: Vector2)
signal visual_hit_spawned(source_id: StringName)
signal visual_death_started()
signal visual_death_finished()

const VISUAL_SCENE: PackedScene = preload("res://macrophage_shooter_runtime_actor.tscn")
const FACING_AUTH_DOT_MIN: float = 0.6427876097 ## cos(50 degrees)
const FACING_AUTH_NUMERIC_EPSILON: float = 0.000001
var _manager: HeroCardManager
var _visual_parent: Node
var _actors_path: Path2D
var _engagement_coordinator: EngagementCoordinator
var _mechanism_actor: HeroCardGrayboxActor
var _visual_actor: MacrophageShooterRuntimeActor
var _visual_path_follow: PathFollow2D
var _hit_sequence: int = 0
var _projectile_target_world: Vector2 = Vector2.ZERO
var _projectile_target: Node2D
var _projectile_damage: int = 0
var _projectiles_root: Node2D
var _impact_vfx_root: Node2D


func configure(
	manager: HeroCardManager,
	visual_parent: Node,
	actors_path: Path2D = null,
	engagement_coordinator: EngagementCoordinator = null
) -> bool:
	_disconnect_manager()
	_manager = manager
	_visual_parent = visual_parent
	_actors_path = actors_path
	_engagement_coordinator = engagement_coordinator
	if _manager == null or not is_instance_valid(_manager) or _visual_parent == null or not is_instance_valid(_visual_parent):
		return false
	_manager.hero_deployed.connect(_on_hero_deployed)
	_manager.hero_removed.connect(_on_hero_removed)
	_connect_coordinator()
	return true


func get_visual_actor() -> MacrophageShooterRuntimeActor:
	return _visual_actor if _visual_actor != null and is_instance_valid(_visual_actor) else null


func get_mechanism_actor() -> HeroCardGrayboxActor:
	return _mechanism_actor if _mechanism_actor != null and is_instance_valid(_mechanism_actor) else null


func has_active_visual() -> bool:
	return get_visual_actor() != null


func set_world_combat_visual_roots(
	projectiles_root: Node2D,
	impact_vfx_root: Node2D
) -> bool:
	if projectiles_root == null or impact_vfx_root == null:
		return false
	if not is_instance_valid(projectiles_root) or not is_instance_valid(impact_vfx_root):
		return false
	_projectiles_root = projectiles_root
	_impact_vfx_root = impact_vfx_root
	return _visual_actor == null or _visual_actor.set_world_combat_visual_roots(projectiles_root, impact_vfx_root)


func clear_runtime_effects() -> void:
	_clear_attack_authorization()
	if _visual_actor != null and is_instance_valid(_visual_actor):
		_visual_actor.clear_runtime_effects()
		_visual_actor.set_temporary_modifier_feedback_active(false)


func _process(_delta: float) -> void:
	_sync_temporary_modifier_feedback()


func direction_for_target(from_world: Vector2, target_world: Vector2) -> StringName:
	var delta: Vector2 = target_world - from_world
	if absf(delta.x) >= absf(delta.y):
		return MacrophageShooterRuntimeActor.DIRECTION_EAST if delta.x >= 0.0 else MacrophageShooterRuntimeActor.DIRECTION_WEST
	return MacrophageShooterRuntimeActor.DIRECTION_SOUTH if delta.y >= 0.0 else MacrophageShooterRuntimeActor.DIRECTION_NORTH


func _on_hero_deployed(hero: HeroCardGrayboxActor, anchor_world: Vector2, path_progress: float) -> void:
	_clear_mechanism_connections()
	_clear_visual()
	_clear_attack_authorization()
	_mechanism_actor = hero
	_mechanism_actor.visible = false
	_hit_sequence = 0
	_mechanism_actor.attack_performed.connect(_on_attack_performed)
	_mechanism_actor.damage_received.connect(_on_damage_received)
	_mechanism_actor.health_changed.connect(_on_health_changed)
	_mechanism_actor.deploy_temporary_modifier_changed.connect(_on_deploy_temporary_modifier_changed)
	_visual_actor = VISUAL_SCENE.instantiate() as MacrophageShooterRuntimeActor
	var visual_host: Node = _visual_parent
	if _actors_path != null and is_instance_valid(_actors_path):
		_actors_path.y_sort_enabled = true
		_visual_path_follow = PathFollow2D.new()
		_visual_path_follow.name = "HeroVisualPathFollow"
		_visual_path_follow.loop = false
		_visual_path_follow.rotates = false
		_visual_path_follow.progress = path_progress
		_visual_path_follow.z_as_relative = false
		_visual_path_follow.z_index = WorldCombatVisuals.ACTORS_Z_INDEX
		_actors_path.add_child(_visual_path_follow)
		visual_host = _visual_path_follow
	visual_host.add_child(_visual_actor)
	if _visual_path_follow == null:
		_visual_actor.global_position = anchor_world
	else:
		_visual_actor.position = Vector2.ZERO
	if _projectiles_root != null and _impact_vfx_root != null:
		_visual_actor.set_world_combat_visual_roots(_projectiles_root, _impact_vfx_root)
	var attack_profile: AttackProfile = _mechanism_actor.runtime_profile.attack_profile if _mechanism_actor.runtime_profile != null else null
	if attack_profile == null or not attack_profile.is_valid() or not _visual_actor.set_projectile_profile(attack_profile.projectile_profile):
		_clear_visual()
		return
	_visual_actor.set_projectile_spawn_authorizer(_authorize_projectile_spawn)
	_visual_actor.projectile_spawned.connect(_on_projectile_spawned)
	_visual_actor.projectile_spawn_suppressed.connect(_on_projectile_spawn_suppressed)
	_visual_actor.death_finished.connect(_on_visual_death_finished)
	if not _visual_actor.sync_health_display(_mechanism_actor.get_hp(), _mechanism_actor.get_max_hp()):
		_clear_visual()
		return
	if _engagement_coordinator != null and is_instance_valid(_engagement_coordinator):
		var bound_target: Node2D = _engagement_coordinator.get_bound_enemy_node()
		if bound_target != null and is_instance_valid(bound_target):
			_visual_actor.set_direction(direction_for_target(_visual_actor.global_position, bound_target.global_position))
		_engagement_coordinator.call_deferred("tick", 0.0)
	visual_attached.emit(_visual_actor)
	_sync_temporary_modifier_feedback()


func _on_attack_performed(target: Node2D, damage: int) -> void:
	_clear_attack_authorization()
	if get_visual_actor() == null or not _has_valid_bound_target_contract(target):
		return
	_projectile_target_world = target.global_position
	_projectile_target = target
	_projectile_damage = damage
	var direction: StringName = direction_for_target(_visual_actor.global_position, _projectile_target_world)
	_visual_actor.set_direction(direction)
	_visual_actor.play_attack()
	visual_attack_started.emit(target, direction)


func _on_damage_received(_actual_damage: int) -> void:
	if get_visual_actor() == null:
		return
	_hit_sequence += 1
	var source_id: StringName = StringName("integration_hit_%d" % _hit_sequence)
	if _visual_actor.spawn_self_hit_feedback(source_id) != null:
		visual_hit_spawned.emit(source_id)


func _on_health_changed(current_hp: int, maximum_hp: int) -> void:
	if _visual_actor == null or not is_instance_valid(_visual_actor):
		return
	_visual_actor.sync_health_display(current_hp, maximum_hp)


func _on_projectile_spawned(
	projectile: MacrophageShooterProjectilePreview,
	_direction: StringName,
	_frame_index: int,
	muzzle_world: Vector2
) -> void:
	if projectile == null or not is_instance_valid(projectile):
		return
	var authorized_target: Node2D = _projectile_target
	var authorized_target_world: Vector2 = _projectile_target_world
	var authorized_damage: int = _projectile_damage
	if not _is_target_authorized_for_f02(authorized_target):
		_clear_attack_authorization()
		projectile.set_process(false)
		projectile.visible = false
		projectile.queue_free()
		return
	projectile.set_tracking_target(authorized_target, authorized_damage, _is_projectile_target_still_valid)
	projectile.body_impacted.connect(_on_projectile_body_impacted, CONNECT_ONE_SHOT)
	var target_direction: Vector2 = (authorized_target_world - muzzle_world).normalized()
	var direction_error: float = rad_to_deg(absf(projectile.direction.angle_to(target_direction))) if not target_direction.is_zero_approx() else 0.0
	visual_projectile_aimed.emit(projectile, muzzle_world, authorized_target_world, direction_error)
	_clear_attack_authorization()


func _on_projectile_spawn_suppressed(direction: StringName, frame_index: int, muzzle_world: Vector2) -> void:
	visual_projectile_suppressed.emit(direction, frame_index, muzzle_world)


func _on_projectile_body_impacted(
	_projectile: MacrophageShooterProjectilePreview,
	target: Node2D,
	position_world: Vector2,
	damage: int
) -> void:
	if _mechanism_actor == null or not is_instance_valid(_mechanism_actor):
		return
	if not _mechanism_actor.apply_projectile_damage(target, damage):
		return
	visual_projectile_impacted.emit(target, position_world, damage)
	_hit_sequence += 1
	var source_id: StringName = StringName("projectile_impact_%d" % _hit_sequence)
	if _visual_actor != null and is_instance_valid(_visual_actor) and _visual_actor.spawn_projectile_impact_vfx(source_id, position_world) != null:
		visual_hit_spawned.emit(source_id)


func _is_projectile_target_still_valid(target: Node2D) -> bool:
	return _mechanism_actor != null and is_instance_valid(_mechanism_actor) and _mechanism_actor.get_bound_target() == target


func _on_hero_removed(reason: StringName) -> void:
	_clear_mechanism_connections()
	_clear_attack_authorization()
	if reason == HeroCardManager.REMOVE_HERO_DIED and get_visual_actor() != null:
		_visual_actor.play_death()
		visual_death_started.emit()
	else:
		_clear_visual()


func _on_visual_death_finished() -> void:
	visual_death_finished.emit()
	_clear_visual()


func _clear_mechanism_connections() -> void:
	if _mechanism_actor != null and is_instance_valid(_mechanism_actor):
		if _mechanism_actor.attack_performed.is_connected(_on_attack_performed):
			_mechanism_actor.attack_performed.disconnect(_on_attack_performed)
		if _mechanism_actor.damage_received.is_connected(_on_damage_received):
			_mechanism_actor.damage_received.disconnect(_on_damage_received)
		if _mechanism_actor.health_changed.is_connected(_on_health_changed):
			_mechanism_actor.health_changed.disconnect(_on_health_changed)
		if _mechanism_actor.deploy_temporary_modifier_changed.is_connected(_on_deploy_temporary_modifier_changed):
			_mechanism_actor.deploy_temporary_modifier_changed.disconnect(_on_deploy_temporary_modifier_changed)
	_mechanism_actor = null


func _clear_visual() -> void:
	if _visual_actor != null and is_instance_valid(_visual_actor):
		_visual_actor.clear_runtime_effects()
		_visual_actor.queue_free()
	_visual_actor = null
	if _visual_path_follow != null and is_instance_valid(_visual_path_follow):
		_visual_path_follow.queue_free()
	_visual_path_follow = null


func _on_deploy_temporary_modifier_changed(state: TemporaryModifierRuntime.EffectState, _remaining_seconds: float) -> void:
	if _visual_actor != null and is_instance_valid(_visual_actor):
		_visual_actor.set_temporary_modifier_feedback_active(state == TemporaryModifierRuntime.EffectState.ACTIVE)


func _sync_temporary_modifier_feedback() -> void:
	if _visual_actor == null or not is_instance_valid(_visual_actor):
		return
	var active: bool = _mechanism_actor != null and is_instance_valid(_mechanism_actor) and _mechanism_actor.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.ACTIVE
	_visual_actor.set_temporary_modifier_feedback_active(active)


func _disconnect_manager() -> void:
	_disconnect_coordinator()
	if _manager != null and is_instance_valid(_manager):
		if _manager.hero_deployed.is_connected(_on_hero_deployed):
			_manager.hero_deployed.disconnect(_on_hero_deployed)
		if _manager.hero_removed.is_connected(_on_hero_removed):
			_manager.hero_removed.disconnect(_on_hero_removed)
	_clear_mechanism_connections()
	_clear_visual()
	_manager = null
	_actors_path = null
	_clear_attack_authorization()


func _exit_tree() -> void:
	_disconnect_manager()


func _authorize_projectile_spawn(_direction: StringName, _frame_index: int, _muzzle_world: Vector2) -> bool:
	if _is_target_authorized_for_f02(_projectile_target):
		return true
	_clear_attack_authorization()
	return false


func _is_target_authorized_for_f02(target: Node2D) -> bool:
	if not _has_valid_bound_target_contract(target):
		return false
	if _visual_actor == null or not is_instance_valid(_visual_actor):
		return false
	var target_direction: Vector2 = (target.global_position - _visual_actor.global_position).normalized()
	return not target_direction.is_zero_approx() and _visual_actor.direction_vector().dot(target_direction) >= FACING_AUTH_DOT_MIN - FACING_AUTH_NUMERIC_EPSILON


func _has_valid_bound_target_contract(target: Node2D) -> bool:
	if target == null or not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	if target.has_method("is_dead") and bool(target.call("is_dead")):
		return false
	if target.has_method("is_alive") and not bool(target.call("is_alive")):
		return false
	if _mechanism_actor == null or not is_instance_valid(_mechanism_actor) or not _mechanism_actor.is_alive():
		return false
	if _mechanism_actor.get_bound_target() != target:
		return false
	var profile: HeroCardProfile = _mechanism_actor.runtime_profile
	var attack_profile: AttackProfile = profile.attack_profile if profile != null else null
	if attack_profile == null or not attack_profile.is_valid() or _mechanism_actor.global_position.distance_to(target.global_position) > attack_profile.attack_range_px + 0.001:
		return false
	return true


func _clear_attack_authorization() -> void:
	_projectile_target_world = Vector2.ZERO
	_projectile_target = null
	_projectile_damage = 0


func _connect_coordinator() -> void:
	if _engagement_coordinator == null or not is_instance_valid(_engagement_coordinator):
		return
	if not _engagement_coordinator.target_bound.is_connected(_on_target_bound):
		_engagement_coordinator.target_bound.connect(_on_target_bound)
	if not _engagement_coordinator.target_released.is_connected(_on_target_released):
		_engagement_coordinator.target_released.connect(_on_target_released)


func _disconnect_coordinator() -> void:
	if _engagement_coordinator != null and is_instance_valid(_engagement_coordinator):
		if _engagement_coordinator.target_bound.is_connected(_on_target_bound):
			_engagement_coordinator.target_bound.disconnect(_on_target_bound)
		if _engagement_coordinator.target_released.is_connected(_on_target_released):
			_engagement_coordinator.target_released.disconnect(_on_target_released)
	_engagement_coordinator = null


func _on_target_bound(hero: HeroCardGrayboxActor, target: Node2D) -> void:
	if hero != _mechanism_actor:
		return
	if _projectile_target != null and _projectile_target != target:
		_clear_attack_authorization()
	if _visual_actor != null and is_instance_valid(_visual_actor) and target != null and is_instance_valid(target):
		_visual_actor.set_direction(direction_for_target(_visual_actor.global_position, target.global_position))


func _on_target_released(hero: HeroCardGrayboxActor, target: Node2D, _reason: StringName) -> void:
	if hero != _mechanism_actor:
		return
	if _projectile_target == target:
		_clear_attack_authorization()

