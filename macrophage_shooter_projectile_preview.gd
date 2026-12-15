class_name MacrophageShooterProjectilePreview
extends Node2D

signal expired(projectile: MacrophageShooterProjectilePreview)
signal body_impacted(
	projectile: MacrophageShooterProjectilePreview,
	target: Node2D,
	position_world: Vector2,
	damage: int
)

var direction: Vector2 = Vector2.RIGHT
var speed_px_per_second: float = 0.0
var lifetime_seconds: float = 0.0
var initial_straight_distance_px: float = 0.0
var tracking_mode: StringName = &""
var invalid_target_policy: StringName = &""
var impact_resolution: StringName = &""
var _age_seconds: float = 0.0
var _travelled_distance_px: float = 0.0
var _tracking_target: Node2D
var _damage: int = 0
var _target_validity_callback: Callable
var _previous_target_origin_world: Vector2 = Vector2.INF
var _impact_resolved: bool = false
var _sprite: Sprite2D


func initialize(
	texture: Texture2D,
	p_direction: Vector2,
	profile: ProjectileProfile
) -> bool:
	if texture == null or profile == null or not profile.is_valid() or p_direction.is_zero_approx():
		set_process(false)
		return false
	direction = p_direction.normalized()
	speed_px_per_second = profile.speed_px_per_second
	lifetime_seconds = profile.lifetime_seconds
	initial_straight_distance_px = profile.initial_straight_distance_px
	tracking_mode = StringName(profile.tracking_mode)
	invalid_target_policy = StringName(profile.invalid_target_policy)
	impact_resolution = StringName(profile.impact_resolution)
	rotation = direction.angle()
	_sprite = Sprite2D.new()
	_sprite.name = "ProjectileVisual"
	_sprite.texture = texture
	_sprite.centered = true
	add_child(_sprite)
	set_process(true)
	return true


func set_tracking_target(target: Node2D, damage: int = 0, validity_callback: Callable = Callable()) -> void:
	_target_validity_callback = validity_callback
	_tracking_target = target if _is_tracking_target_valid(target) else null
	_damage = maxi(damage, 0)
	_previous_target_origin_world = ProjectileBodyHit.get_target_visual_origin_world(_tracking_target) if _tracking_target != null else Vector2.INF


func has_tracking_target() -> bool:
	if not _is_tracking_target_valid(_tracking_target):
		_tracking_target = null
	return _tracking_target != null


func get_travelled_distance_px() -> float:
	return _travelled_distance_px


func has_entered_tracking_phase() -> bool:
	return _travelled_distance_px >= initial_straight_distance_px - 0.001


func _process(delta: float) -> void:
	var safe_delta: float = maxf(delta, 0.0)
	var remaining_lifetime: float = maxf(lifetime_seconds - _age_seconds, 0.0)
	if remaining_lifetime <= 0.0:
		_expire()
		return
	var movement_delta: float = minf(safe_delta, remaining_lifetime)
	var remaining_distance: float = speed_px_per_second * movement_delta
	if tracking_mode == ProjectileProfile.TRACKING_INITIAL_STRAIGHT_THEN_TRACKING and _travelled_distance_px < initial_straight_distance_px:
		var straight_distance: float = minf(remaining_distance, initial_straight_distance_px - _travelled_distance_px)
		if _move_with_body_sweep(straight_distance):
			return
		_travelled_distance_px += straight_distance
		remaining_distance -= straight_distance
	if remaining_distance > 0.0:
		if not _is_tracking_target_valid(_tracking_target):
			if invalid_target_policy == ProjectileProfile.INVALID_TARGET_CLEAR_IMMEDIATELY:
				_expire()
				return
			_tracking_target = null
		if _tracking_target != null:
			var aim_world: Vector2 = ProjectileBodyHit.get_target_aim_world(_tracking_target)
			if not aim_world.is_finite():
				aim_world = _tracking_target.global_position
			var desired_direction: Vector2 = (aim_world - global_position).normalized()
			if not desired_direction.is_zero_approx():
				direction = desired_direction
				rotation = direction.angle()
		if _move_with_body_sweep(remaining_distance):
			return
		_travelled_distance_px += remaining_distance
	_age_seconds += movement_delta
	if _age_seconds >= lifetime_seconds - 0.000001:
		_expire()


func _move_with_body_sweep(distance: float) -> bool:
	var from_world: Vector2 = global_position
	var to_world: Vector2 = from_world + direction * maxf(distance, 0.0)
	if impact_resolution == ProjectileProfile.IMPACT_OPAQUE_BODY_FIRST_CONTACT and _is_tracking_target_valid(_tracking_target) and ProjectileBodyHit.target_has_valid_contract(_tracking_target):
		var contact: Dictionary = ProjectileBodyHit.first_contact_world(
			from_world,
			to_world,
			_tracking_target,
			_previous_target_origin_world
		)
		_previous_target_origin_world = ProjectileBodyHit.get_target_visual_origin_world(_tracking_target)
		if not contact.is_empty():
			global_position = contact.get("position_world", from_world) as Vector2
			_resolve_impact()
			return true
	global_position = to_world
	return false


func _resolve_impact() -> void:
	if _impact_resolved:
		return
	_impact_resolved = true
	var impacted_target: Node2D = _tracking_target
	_tracking_target = null
	set_process(false)
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.visible = false
	body_impacted.emit(self, impacted_target, global_position, _damage)
	_expire()


func _expire() -> void:
	set_process(false)
	expired.emit(self)
	queue_free()


func _is_tracking_target_valid(target: Node2D) -> bool:
	if target == null or not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	if target.has_method("is_dead") and bool(target.call("is_dead")):
		return false
	if target.has_method("is_alive") and not bool(target.call("is_alive")):
		return false
	if not _target_validity_callback.is_null():
		if not _target_validity_callback.is_valid() or not bool(_target_validity_callback.call(target)):
			return false
	return true

