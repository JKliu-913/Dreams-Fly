class_name AntibodyEmissionNode
extends Node2D

signal target_changed(target: Node2D)
signal projectile_fired(projectile: Sprite2D, target: Node2D, direction: StringName)
signal hit_vfx_spawned(position_world: Vector2, target: Node2D)

const TowerRoadIdlePatrolScript: Script = preload("res://tower_road_idle_patrol.gd")

class ProjectileState extends RefCounted:
	var sprite: Sprite2D
	var target: Node2D
	var damage: int
	var speed_px_per_second: float
	var lifetime_seconds: float
	var elapsed_seconds: float = 0.0
	var previous_target_origin_world: Vector2 = Vector2.INF


class HitVfxState extends RefCounted:
	var sprite: Sprite2D
	var elapsed_seconds: float = 0.0
	var duration_seconds: float = 0.18


@export var runtime_profile: Resource
@export var show_debug_range: bool = true

@onready var _d8_actor: AntibodyEmissionNodeD8Actor = %D8Actor

var _enabled: bool = true
var _cooldown_remaining: float = 0.0
var _current_target: Node2D
var _active_projectiles: Array[ProjectileState] = []
var _active_hit_vfx: Array[HitVfxState] = []
var _hit_vfx_textures: Array[Texture2D] = []
var _projectile_texture: Texture2D
var _road_idle_patrol: Variant = TowerRoadIdlePatrolScript.new()
var _patrol_configuration_error_reported: bool = false
var _impact_vfx_parent: Node2D
var _global_status_registry: GlobalStatusRegistry
var _global_status_target_id: StringName = &""


func _ready() -> void:
	if runtime_profile != null:
		configure_profile(runtime_profile)
	queue_redraw()


func _process(delta: float) -> void:
	advance_visuals(delta)


func configure_profile(profile: Resource) -> bool:
	if not _is_profile_valid(profile):
		set_current_target(null)
		return false
	var effective_attack_interval_seconds: float = (profile as AntibodyEmissionNodeProfile).get_effective_attack_interval_seconds()
	if not is_finite(effective_attack_interval_seconds) or effective_attack_interval_seconds <= 0.0:
		set_current_target(null)
		return false
	var attack_profile: AttackProfile = (profile as AntibodyEmissionNodeProfile).attack_profile
	var projectile_profile: ProjectileProfile = attack_profile.projectile_profile if attack_profile != null else null
	var visual_resources: Dictionary = _load_visual_resources(projectile_profile)
	if visual_resources.is_empty():
		set_current_target(null)
		return false
	if _d8_actor == null or not _d8_actor.is_node_ready():
		runtime_profile = profile
		_projectile_texture = visual_resources.get("projectile", null) as Texture2D
		_hit_vfx_textures = visual_resources.get("impact_vfx", []) as Array[Texture2D]
		return true
	var configured: bool = _d8_actor.configure_runtime(int(profile.get(&"level")))
	if not configured:
		set_current_target(null)
		return false
	runtime_profile = profile
	_cooldown_remaining = minf(_cooldown_remaining, effective_attack_interval_seconds)
	_projectile_texture = visual_resources.get("projectile", null) as Texture2D
	_hit_vfx_textures = visual_resources.get("impact_vfx", []) as Array[Texture2D]
	_restore_orientation_after_profile_change()
	queue_redraw()
	return true


func set_enabled(value: bool) -> void:
	_enabled = value
	if not _enabled:
		set_current_target(null)


func is_enabled() -> bool:
	return _enabled


func get_current_target() -> Node2D:
	return _current_target


func get_current_direction() -> StringName:
	return _d8_actor.get_current_direction()


func get_cooldown_remaining() -> float:
	return _cooldown_remaining


func get_effective_attack_interval_seconds() -> float:
	if not _has_valid_profile():
		return NAN
	if _global_status_registry != null:
		if _global_status_target_id.is_empty() or not _global_status_registry.has_registered_target(_global_status_target_id):
			return NAN
		return _global_status_registry.resolve_target_value(_global_status_target_id, SharedStatDefinition.STAT_ATTACK_INTERVAL)
	return (runtime_profile as AntibodyEmissionNodeProfile).get_effective_attack_interval_seconds()


func get_effective_attack_damage() -> int:
	if not _has_valid_profile():
		return 0
	if _global_status_registry != null:
		if _global_status_target_id.is_empty() or not _global_status_registry.has_registered_target(_global_status_target_id):
			return 0
		var resolved_damage: float = _global_status_registry.resolve_target_value(_global_status_target_id, SharedStatDefinition.STAT_ATTACK_DAMAGE)
		if not is_finite(resolved_damage) or resolved_damage <= 0.0 or not is_equal_approx(resolved_damage, roundf(resolved_damage)):
			return 0
		return roundi(resolved_damage)
	var attack_profile: AttackProfile = _get_attack_profile()
	return attack_profile.damage if attack_profile != null else 0


func get_effective_attack_range_px() -> float:
	if not _has_valid_profile():
		return NAN
	if _global_status_registry != null:
		if _global_status_target_id.is_empty() or not _global_status_registry.has_registered_target(_global_status_target_id):
			return NAN
		return _global_status_registry.resolve_target_value(_global_status_target_id, SharedStatDefinition.STAT_ATTACK_RANGE)
	var attack_profile: AttackProfile = _get_attack_profile()
	return attack_profile.attack_range_px if attack_profile != null else NAN


func set_global_status_runtime_context(registry: GlobalStatusRegistry, target_id: StringName) -> bool:
	if registry == null:
		_global_status_registry = null
		_global_status_target_id = &""
		return true
	if target_id.is_empty() or not registry.has_registered_target(target_id):
		return false
	_global_status_registry = registry
	_global_status_target_id = target_id
	return true


func get_footprint_radius() -> float:
	return (runtime_profile as AntibodyEmissionNodeProfile).footprint_radius_px if _has_valid_profile() else 0.0


func get_footprint_shape() -> Dictionary:
	if _has_valid_profile() and runtime_profile.has_method("get_footprint_shape"):
		return runtime_profile.call("get_footprint_shape") as Dictionary
	return TowerPlacementValidator.make_circle_shape(get_footprint_radius())


func get_display_name() -> String:
	return String(runtime_profile.get(&"display_name")) if _has_valid_profile() else ""


func get_icon_path() -> String:
	return String(runtime_profile.get(&"icon_path")) if _has_valid_profile() else ""


func get_level() -> int:
	return _profile_level() if _has_valid_profile() else 0


func get_muzzle_world_position() -> Vector2:
	return _d8_actor.get_muzzle_world_position()


func set_world_combat_visual_roots(projectiles_root: Node2D, impact_vfx_root: Node2D) -> bool:
	if _d8_actor == null or projectiles_root == null or impact_vfx_root == null:
		return false
	if not is_instance_valid(projectiles_root) or not is_instance_valid(impact_vfx_root):
		return false
	if not _d8_actor.set_projectile_parent(projectiles_root):
		return false
	_impact_vfx_parent = impact_vfx_root
	return true


func set_road_idle_patrol_path(path: Path2D) -> bool:
	if _d8_actor == null:
		return false
	var configured: bool = _road_idle_patrol.configure(path, Callable(_d8_actor, "get_nearest_direction_for_target_world_position"))
	if not configured:
		_report_patrol_configuration_error_once()
		return false
	_patrol_configuration_error_reported = false
	var first_observation: Vector2 = _road_idle_patrol.begin(get_range_origin_world_position())
	_apply_road_orientation(first_observation)
	return true


func get_road_idle_patrol() -> Variant:
	return _road_idle_patrol


func get_range_origin_world_position() -> Vector2:
	return _d8_actor.get_range_origin_world_position() if _d8_actor != null else global_position


func get_shared_base_texture_path() -> String:
	return _d8_actor.get_shared_base_texture_path()


func get_active_projectile_count() -> int:
	return _active_projectiles.size()


func get_active_hit_vfx_count() -> int:
	return _active_hit_vfx.size()


func set_target_world_position(target_world: Vector2, bypass_hysteresis: bool = false) -> StringName:
	return _d8_actor.set_target_world_position(target_world, bypass_hysteresis)


func update_combat(delta: float, candidates: Array) -> bool:
	if not _enabled or not _has_valid_profile():
		return false
	_cooldown_remaining = maxf(_cooldown_remaining - maxf(delta, 0.0), 0.0)
	var had_target: bool = _current_target != null
	var target: Node2D = select_first_target(candidates)
	set_current_target(target)
	if target != null:
		_d8_actor.set_target_world_position(target.global_position)
	elif had_target:
		_apply_road_orientation(_road_idle_patrol.target_lost(get_range_origin_world_position()))
	else:
		_update_road_idle_patrol(delta)
	if target == null or _cooldown_remaining > 0.0:
		return false
	return _fire_projectile(target)


func select_first_target(candidates: Array) -> Node2D:
	var best_record: Dictionary = {}
	var best_distance: float = INF
	var range_origin: Vector2 = get_range_origin_world_position()
	for record: Dictionary in candidates:
		var target: Node2D = record.get("node", null) as Node2D
		if not _is_candidate_valid(target) or not is_target_in_range(target):
			continue
		var candidate_distance: float = range_origin.distance_to(target.global_position)
		if best_record.is_empty() or _is_better_first(record, candidate_distance, best_record, best_distance):
			best_record = record
			best_distance = candidate_distance
	return best_record.get("node", null) as Node2D


func is_target_in_range(target: Node2D) -> bool:
	var effective_range: float = get_effective_attack_range_px()
	return target != null and is_instance_valid(target) and _has_valid_profile() and is_finite(effective_range) and effective_range > 0.0 and get_range_origin_world_position().distance_to(target.global_position) <= effective_range + 0.001


func advance_visuals(delta: float) -> void:
	_update_hit_vfx(maxf(delta, 0.0))
	_update_projectiles(maxf(delta, 0.0))


func clear_runtime_effects() -> void:
	for state: ProjectileState in _active_projectiles:
		if state.sprite != null and is_instance_valid(state.sprite):
			state.sprite.queue_free()
	for state: HitVfxState in _active_hit_vfx:
		if state.sprite != null and is_instance_valid(state.sprite):
			state.sprite.queue_free()
	_active_projectiles.clear()
	_active_hit_vfx.clear()
	if _d8_actor != null:
		_d8_actor.clear_projectiles()


func _exit_tree() -> void:
	clear_runtime_effects()


func _fire_projectile(target: Node2D) -> bool:
	if runtime_profile == null or not _is_candidate_valid(target):
		return false
	var attack_profile: AttackProfile = _get_attack_profile()
	var projectile_profile: ProjectileProfile = attack_profile.projectile_profile if attack_profile != null else null
	var effective_attack_interval_seconds: float = get_effective_attack_interval_seconds()
	var effective_attack_damage: int = get_effective_attack_damage()
	if attack_profile == null or projectile_profile == null or _projectile_texture == null or effective_attack_damage <= 0 or not is_finite(effective_attack_interval_seconds) or effective_attack_interval_seconds <= 0.0:
		return false
	var projectile: Sprite2D = _d8_actor.trigger_attack(target.global_position, _projectile_texture)
	if projectile == null:
		return false
	var state: ProjectileState = ProjectileState.new()
	state.sprite = projectile
	state.target = target
	state.damage = effective_attack_damage
	state.speed_px_per_second = projectile_profile.speed_px_per_second
	state.lifetime_seconds = projectile_profile.lifetime_seconds
	state.previous_target_origin_world = ProjectileBodyHit.get_target_visual_origin_world(target)
	_active_projectiles.append(state)
	_cooldown_remaining = effective_attack_interval_seconds
	projectile_fired.emit(projectile, target, _d8_actor.get_current_direction())
	return true


func _update_projectiles(delta: float) -> void:
	for index: int in range(_active_projectiles.size() - 1, -1, -1):
		var state: ProjectileState = _active_projectiles[index]
		if state.sprite == null or not is_instance_valid(state.sprite):
			_active_projectiles.remove_at(index)
			continue
		var remaining_lifetime_seconds: float = state.lifetime_seconds - state.elapsed_seconds
		if remaining_lifetime_seconds <= 0.0:
			_release_projectile(state.sprite)
			_active_projectiles.remove_at(index)
			continue
		if not _is_candidate_valid(state.target) or not ProjectileBodyHit.target_has_valid_contract(state.target):
			_release_projectile(state.sprite)
			_active_projectiles.remove_at(index)
			continue
		var target_position: Vector2 = ProjectileBodyHit.get_target_aim_world(state.target)
		if not target_position.is_finite():
			_release_projectile(state.sprite)
			_active_projectiles.remove_at(index)
			continue
		# Sweep the portion of this update that remains inside the configured lifetime
		# before deciding expiry, so a large delta cannot skip a legal first contact.
		var movement_delta: float = minf(delta, remaining_lifetime_seconds)
		var travel: float = state.speed_px_per_second * movement_delta
		var from_world: Vector2 = state.sprite.global_position
		var direction: Vector2 = (target_position - from_world).normalized()
		var to_world: Vector2 = from_world + direction * travel
		var contact: Dictionary = ProjectileBodyHit.first_contact_world(
			from_world,
			to_world,
			state.target,
			state.previous_target_origin_world
		)
		state.previous_target_origin_world = ProjectileBodyHit.get_target_visual_origin_world(state.target)
		if not contact.is_empty():
			var contact_world: Vector2 = contact.get("position_world", from_world) as Vector2
			state.sprite.global_position = contact_world
			state.target.call("take_damage", state.damage)
			_spawn_hit_vfx(contact_world, state.target)
			_release_projectile(state.sprite)
			_active_projectiles.remove_at(index)
			continue
		state.sprite.global_position = to_world
		state.sprite.rotation = direction.angle()
		state.elapsed_seconds += delta
		if state.elapsed_seconds >= state.lifetime_seconds:
			_release_projectile(state.sprite)
			_active_projectiles.remove_at(index)


func _spawn_hit_vfx(position_world: Vector2, target: Node2D) -> void:
	if _hit_vfx_textures.is_empty() or not _has_valid_profile():
		return
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = "AntibodyNodeHitVfx"
	sprite.texture = _hit_vfx_textures[0]
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.global_position = position_world
	var parent: Node2D = _impact_vfx_parent if _impact_vfx_parent != null and is_instance_valid(_impact_vfx_parent) else self
	parent.add_child(sprite)
	var state: HitVfxState = HitVfxState.new()
	state.sprite = sprite
	state.duration_seconds = _get_projectile_profile().impact_vfx_duration_seconds
	_active_hit_vfx.append(state)
	hit_vfx_spawned.emit(position_world, target)


func _update_hit_vfx(delta: float) -> void:
	for index: int in range(_active_hit_vfx.size() - 1, -1, -1):
		var state: HitVfxState = _active_hit_vfx[index]
		if state.sprite == null or not is_instance_valid(state.sprite):
			_active_hit_vfx.remove_at(index)
			continue
		state.elapsed_seconds += delta
		var normalized: float = clampf(state.elapsed_seconds / state.duration_seconds, 0.0, 1.0)
		var frame_index: int = mini(int(floor(normalized * _hit_vfx_textures.size())), _hit_vfx_textures.size() - 1)
		state.sprite.texture = _hit_vfx_textures[frame_index]
		state.sprite.modulate.a = 1.0 - normalized
		if normalized >= 1.0:
			state.sprite.queue_free()
			_active_hit_vfx.remove_at(index)


func _load_visual_resources(projectile_profile: ProjectileProfile) -> Dictionary:
	if projectile_profile == null or not projectile_profile.is_valid():
		return {}
	var projectile_texture: Texture2D = load(projectile_profile.visual_resource_path) as Texture2D
	if projectile_texture == null:
		return {}
	var impact_vfx_textures: Array[Texture2D] = []
	for path: String in projectile_profile.impact_vfx_resource_paths:
		var texture: Texture2D = load(path) as Texture2D
		if texture == null:
			return {}
		impact_vfx_textures.append(texture)
	return {"projectile": projectile_texture, "impact_vfx": impact_vfx_textures}


func _release_projectile(projectile: Sprite2D) -> void:
	if projectile != null and is_instance_valid(projectile):
		projectile.queue_free()
	if _d8_actor != null:
		_d8_actor.forget_projectile(projectile)


func _is_better_first(candidate: Dictionary, candidate_distance: float, current: Dictionary, current_distance: float) -> bool:
	var candidate_progress: float = float(candidate.get("path_progress", 0.0))
	var current_progress: float = float(current.get("path_progress", 0.0))
	if not is_equal_approx(candidate_progress, current_progress):
		return candidate_progress > current_progress
	if not is_equal_approx(candidate_distance, current_distance):
		return candidate_distance < current_distance
	return int(candidate.get("spawn_order", 0)) < int(current.get("spawn_order", 0))


func _is_candidate_valid(target: Variant) -> bool:
	# Projectile states may retain a target through the frame in which it exits.
	# Keep that stale reference from becoming a typed-call error during cleanup.
	if target == null or not is_instance_valid(target):
		return false
	var node: Node2D = target as Node2D
	if node == null or node.is_queued_for_deletion() or not node.has_method("take_damage"):
		return false
	return not node.has_method("is_dead") or not bool(node.call("is_dead"))


func _has_valid_profile() -> bool:
	return _is_profile_valid(runtime_profile)


func _is_profile_valid(profile: Resource) -> bool:
	return profile != null and profile.has_method("is_valid") and bool(profile.call("is_valid"))


func _profile_level() -> int:
	return int(runtime_profile.get(&"level"))


func _get_attack_profile() -> AttackProfile:
	return (runtime_profile as AntibodyEmissionNodeProfile).attack_profile if _has_valid_profile() else null


func _get_projectile_profile() -> ProjectileProfile:
	var attack_profile: AttackProfile = _get_attack_profile()
	return attack_profile.projectile_profile if attack_profile != null else null


func set_current_target(target: Node2D) -> void:
	if _current_target == target:
		return
	_current_target = target
	target_changed.emit(_current_target)


func _update_road_idle_patrol(delta: float) -> void:
	if not _road_idle_patrol.is_configured():
		_report_patrol_configuration_error_once()
		return
	_apply_road_orientation(_road_idle_patrol.tick_idle(delta, get_range_origin_world_position()))


func _apply_road_orientation(road_world_position: Vector2) -> void:
	if road_world_position.is_finite():
		_d8_actor.set_target_world_position(road_world_position)


func _restore_orientation_after_profile_change() -> void:
	if _d8_actor == null:
		return
	if _is_candidate_valid(_current_target):
		_d8_actor.set_target_world_position(_current_target.global_position, true)
		return
	if _road_idle_patrol.is_configured():
		_apply_road_orientation(_road_idle_patrol.get_current_observation_world_position(get_range_origin_world_position()))


func _report_patrol_configuration_error_once() -> void:
	if _patrol_configuration_error_reported:
		return
	_patrol_configuration_error_reported = true
	push_error("Antibody Emission Node road idle patrol requires a valid Path2D and D8 direction resolver.")


func _draw() -> void:
	if _has_valid_profile() and show_debug_range:
		var effective_range: float = get_effective_attack_range_px()
		if is_finite(effective_range) and effective_range > 0.0:
			draw_circle(to_local(get_range_origin_world_position()), effective_range, Color(0.35, 0.84, 1.0, 0.08), false, 2.0, true)

