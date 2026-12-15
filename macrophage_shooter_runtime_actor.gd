class_name MacrophageShooterRuntimeActor
extends Node2D

signal body_frame_changed(
	action: StringName,
	direction: StringName,
	frame_index: int,
	elapsed_ms: float
)
signal action_completed(action: StringName, direction: StringName)
signal projectile_spawned(
	projectile: MacrophageShooterProjectilePreview,
	direction: StringName,
	frame_index: int,
	muzzle_world: Vector2
)
signal projectile_spawn_suppressed(direction: StringName, frame_index: int, muzzle_world: Vector2)
signal hit_vfx_spawned(instance: MacrophageShooterHitVfx, source_id: StringName)
signal hit_vfx_finished(source_id: StringName)
signal death_fade_changed(alpha: float)
signal death_finished()

const ASSET_BASE: String = "res://art/heroes/ch01_macrophage_shooter/runtime_asset_pack_v0_1/"
const MANIFEST_PATH: String = ASSET_BASE + "hero_card_ch01_macrophage_shooter_runtime_manifest_v0_1.json"
const ACTION_IDLE: StringName = &"idle"
const ACTION_ATTACK: StringName = &"attack"
const ACTION_DEATH: StringName = &"death"
const DIRECTION_NORTH: StringName = &"north"
const DIRECTION_SOUTH: StringName = &"south"
const DIRECTION_EAST: StringName = &"east"
const DIRECTION_WEST: StringName = &"west"
## The actor root remains the gameplay/deployment anchor. The body sprite owns
## the presentation scale, so F02 anchors transform in the same local space.
const BODY_DISPLAY_SCALE_FACTOR: float = 0.7
const BODY_DISPLAY_SCALE: Vector2 = Vector2(BODY_DISPLAY_SCALE_FACTOR, BODY_DISPLAY_SCALE_FACTOR)
const HEALTH_BAR_WIDTH_PX: float = 64.0
const HEALTH_BAR_BODY_GAP_PX: float = 14.0

@export var death_f03_hold_seconds: float = 0.12
@export var death_fade_seconds: float = 0.45

var _manifest: Dictionary = {}
var _texture_cache: Dictionary = {}
var _body_alpha_bounds_cache: Dictionary = {}
var _body_sprite: Sprite2D
var _projectile_layer: Node2D
var _hit_vfx_layer: Node2D
var _vital_bars: Ch01VitalBars
var _temporary_modifier_icon: Sprite2D
var _temporary_muzzle_glow: Polygon2D
var _projectiles_root: Node2D
var _impact_vfx_root: Node2D
var _current_action: StringName = ACTION_IDLE
var _current_direction: StringName = DIRECTION_SOUTH
var _frame_index: int = 0
var _frame_elapsed_seconds: float = 0.0
var _action_started_usec: int = 0
var _playing: bool = false
var _death_locked: bool = false
var _death_hold_remaining: float = 0.0
var _fade_active: bool = false
var _fade_elapsed_seconds: float = 0.0
var _foot_anchor_px: Vector2 = Vector2.ZERO
var _active_hit_vfx: Array[MacrophageShooterHitVfx] = []
var _active_projectiles: Array[MacrophageShooterProjectilePreview] = []
var _last_muzzle_world: Vector2 = Vector2.ZERO
var _projectile_spawn_authorizer: Callable
var _projectile_profile: ProjectileProfile
var _temporary_modifier_active: bool = false
var _temporary_muzzle_glow_remaining: float = 0.0
var _health_bar_maximum: int = 0


func _ready() -> void:
	_build_nodes()
	if load_runtime_assets():
		reset_runtime_state()
	else:
		set_process(false)


func load_runtime_assets() -> bool:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if not parsed is Dictionary:
		return false
	_manifest = parsed as Dictionary
	var foot_values: Array = _manifest.get("foot_anchor_px", []) as Array
	if foot_values.size() != 2:
		return false
	_foot_anchor_px = Vector2(float(foot_values[0]), float(foot_values[1]))
	_body_sprite.position = -_foot_anchor_px * BODY_DISPLAY_SCALE
	_body_sprite.scale = BODY_DISPLAY_SCALE
	return _preload_referenced_textures()


func is_ready_for_review() -> bool:
	return not _manifest.is_empty() and _body_sprite != null and _body_sprite.texture != null


func get_manifest() -> Dictionary:
	return _manifest


func get_current_action() -> StringName:
	return _current_action


func get_current_direction() -> StringName:
	return _current_direction


func get_current_frame_index() -> int:
	return _frame_index + 1


func get_body_sprite() -> Sprite2D:
	return _body_sprite


func get_body_alpha_bounds_world() -> Rect2:
	if _body_sprite == null or not is_instance_valid(_body_sprite) or _body_sprite.texture == null:
		return Rect2()
	var texture_id: int = _body_sprite.texture.get_instance_id()
	var local_bounds: Rect2 = _body_alpha_bounds_cache.get(texture_id, Rect2()) as Rect2
	if local_bounds.size.x <= 0.0 or local_bounds.size.y <= 0.0:
		var image: Image = _body_sprite.texture.get_image()
		if image == null or image.is_empty():
			return Rect2()
		var used: Rect2i = image.get_used_rect()
		if used.size.x <= 0 or used.size.y <= 0:
			return Rect2()
		local_bounds = Rect2(Vector2(used.position), Vector2(used.size))
		_body_alpha_bounds_cache[texture_id] = local_bounds
	if local_bounds.size.x <= 0.0 or local_bounds.size.y <= 0.0:
		return Rect2()
	var corners: Array[Vector2] = [
		_body_sprite.to_global(local_bounds.position),
		_body_sprite.to_global(Vector2(local_bounds.end.x, local_bounds.position.y)),
		_body_sprite.to_global(local_bounds.end),
		_body_sprite.to_global(Vector2(local_bounds.position.x, local_bounds.end.y)),
	]
	var minimum: Vector2 = corners[0]
	var maximum: Vector2 = corners[0]
	for corner: Vector2 in corners:
		minimum = minimum.min(corner)
		maximum = maximum.max(corner)
	return Rect2(minimum, maximum - minimum)


func get_body_display_scale() -> Vector2:
	return BODY_DISPLAY_SCALE


func sync_health_display(current_hp: int, maximum_hp: int) -> bool:
	if _vital_bars == null or not is_instance_valid(_vital_bars) or maximum_hp <= 0:
		return false
	if _health_bar_maximum != maximum_hp:
		if not _vital_bars.configure(maximum_hp, 0, HEALTH_BAR_WIDTH_PX):
			return false
		_health_bar_maximum = maximum_hp
	if not _vital_bars.set_values(current_hp, 0):
		return false
	_vital_bars.visible = true
	_sync_health_bar_placement()
	return true


func get_health_bar() -> Ch01VitalBars:
	return _vital_bars if _vital_bars != null and is_instance_valid(_vital_bars) else null


func get_health_bar_global_rect() -> Rect2:
	if _vital_bars == null or not is_instance_valid(_vital_bars) or not _vital_bars.visible:
		return Rect2()
	return Rect2(_vital_bars.global_position - Vector2(HEALTH_BAR_WIDTH_PX * 0.5, 0.0), Vector2(HEALTH_BAR_WIDTH_PX, Ch01VitalBars.BAR_HEIGHT_PX))


func get_foot_anchor_px() -> Vector2:
	return _foot_anchor_px


func get_active_hit_vfx_count() -> int:
	_prune_invalid_effects()
	return _active_hit_vfx.size()


func get_active_projectile_count() -> int:
	_prune_invalid_projectiles()
	return _active_projectiles.size()


func get_last_muzzle_world() -> Vector2:
	return _last_muzzle_world


func set_world_combat_visual_roots(projectiles_root: Node2D, impact_vfx_root: Node2D) -> bool:
	if projectiles_root == null or impact_vfx_root == null:
		return false
	if not is_instance_valid(projectiles_root) or not is_instance_valid(impact_vfx_root):
		return false
	_projectiles_root = projectiles_root
	_impact_vfx_root = impact_vfx_root
	return true


## The visual actor owns the F02 boundary. The combat binder supplies a
## per-attack authorization callback before this actor creates any projectile.
func set_projectile_spawn_authorizer(authorizer: Callable = Callable()) -> void:
	_projectile_spawn_authorizer = authorizer


func set_projectile_profile(profile: ProjectileProfile) -> bool:
	if profile == null or not profile.is_valid():
		_projectile_profile = null
		return false
	_projectile_profile = profile
	return true


func get_projectile_profile() -> ProjectileProfile:
	return _projectile_profile


func clear_runtime_effects() -> void:
	_clear_hit_vfx()
	_clear_projectiles()
	set_temporary_modifier_feedback_active(false)


func set_temporary_modifier_feedback_active(active: bool) -> void:
	_temporary_modifier_active = active and not _death_locked
	if _temporary_modifier_icon != null and is_instance_valid(_temporary_modifier_icon):
		_temporary_modifier_icon.visible = _temporary_modifier_active
	if not _temporary_modifier_active:
		_temporary_muzzle_glow_remaining = 0.0
		if _temporary_muzzle_glow != null and is_instance_valid(_temporary_muzzle_glow):
			_temporary_muzzle_glow.visible = false


func is_temporary_modifier_feedback_active() -> bool:
	return _temporary_modifier_active and _temporary_modifier_icon != null and _temporary_modifier_icon.visible


func set_direction(direction: StringName) -> bool:
	if _death_locked or not _is_direction_valid(direction):
		return false
	_current_direction = direction
	_set_body_frame(_frame_index, false)
	return true


func play_idle() -> bool:
	if _death_locked:
		return false
	_begin_action(ACTION_IDLE)
	return true


func play_attack() -> bool:
	if _death_locked:
		return false
	_begin_action(ACTION_ATTACK)
	return true


func play_death() -> bool:
	if _death_locked:
		return false
	_death_locked = true
	if _vital_bars != null and is_instance_valid(_vital_bars):
		_vital_bars.visible = false
	set_temporary_modifier_feedback_active(false)
	_clear_hit_vfx()
	_clear_projectiles()
	_begin_action(ACTION_DEATH)
	return true


## Character feedback remains owned by the character manifest. It must not
## inherit a projectile impact visual when a projectile profile changes.
func spawn_self_hit_feedback(source_id: StringName) -> MacrophageShooterHitVfx:
	if _death_locked or _manifest.is_empty():
		return null
	var visual_data: Dictionary = _manifest.get("hit_vfx", {}) as Dictionary
	var frames: Array = visual_data.get("frames", []) as Array
	var textures: Array[Texture2D] = []
	var durations: Array[float] = []
	for raw_frame: Variant in frames:
		var frame: Dictionary = raw_frame as Dictionary
		var texture: Texture2D = _texture_for_relative_path(String(frame.get("file", "")))
		var duration_ms: float = float(frame.get("duration_ms", 0.0))
		if texture == null or duration_ms <= 0.0:
			return null
		textures.append(texture)
		durations.append(duration_ms / 1000.0)
	return _spawn_hit_vfx_frames(textures, durations, source_id, _current_hit_anchor_world())


## Projectile impacts are owned by the ProjectileProfile and can therefore be
## changed without changing the Hero's own damage-received feedback.
func spawn_projectile_impact_vfx(source_id: StringName, position_world: Vector2) -> MacrophageShooterHitVfx:
	if _death_locked or _projectile_profile == null or not _projectile_profile.is_valid():
		return null
	var textures: Array[Texture2D] = []
	for path: String in _projectile_profile.impact_vfx_resource_paths:
		var texture: Texture2D = load(path) as Texture2D
		if texture == null:
			return null
		textures.append(texture)
	var frame_duration: float = _projectile_profile.impact_vfx_duration_seconds / float(textures.size())
	var durations: Array[float] = []
	for _index: int in textures.size():
		durations.append(frame_duration)
	return _spawn_hit_vfx_frames(textures, durations, source_id, position_world)


func show_review_frame(
	action: StringName,
	direction: StringName,
	frame_number: int,
	alpha: float = 1.0
) -> bool:
	if not _is_action_valid(action) or not _is_direction_valid(direction):
		return false
	var frames: Array = _frames_for(action, direction)
	if frame_number < 1 or frame_number > frames.size():
		return false
	set_process(false)
	_current_action = action
	_current_direction = direction
	_frame_index = frame_number - 1
	_death_locked = action == ACTION_DEATH
	_fade_active = false
	_body_sprite.visible = alpha > 0.0
	_body_sprite.modulate.a = clampf(alpha, 0.0, 1.0)
	_set_body_frame(_frame_index, false)
	return true


func reset_runtime_state() -> void:
	_clear_hit_vfx()
	_clear_projectiles()
	_death_locked = false
	_death_hold_remaining = 0.0
	_fade_active = false
	_fade_elapsed_seconds = 0.0
	_body_sprite.visible = true
	_body_sprite.modulate = Color.WHITE
	set_temporary_modifier_feedback_active(false)
	_current_direction = DIRECTION_SOUTH
	set_process(true)
	_begin_action(ACTION_IDLE)


func direction_vector(direction: StringName = _current_direction) -> Vector2:
	match direction:
		DIRECTION_NORTH:
			return Vector2.UP
		DIRECTION_SOUTH:
			return Vector2.DOWN
		DIRECTION_EAST:
			return Vector2.RIGHT
		DIRECTION_WEST:
			return Vector2.LEFT
	return Vector2.ZERO


func _process(delta: float) -> void:
	var safe_delta: float = maxf(delta, 0.0)
	if _temporary_muzzle_glow_remaining > 0.0:
		_temporary_muzzle_glow_remaining = maxf(_temporary_muzzle_glow_remaining - safe_delta, 0.0)
		if _temporary_muzzle_glow != null and is_instance_valid(_temporary_muzzle_glow):
			_temporary_muzzle_glow.visible = _temporary_muzzle_glow_remaining > 0.0 and _temporary_modifier_active
	if _fade_active:
		_tick_death_fade(safe_delta)
		return
	if _death_hold_remaining > 0.0:
		_death_hold_remaining = maxf(_death_hold_remaining - safe_delta, 0.0)
		if _death_hold_remaining <= 0.0:
			_start_death_fade()
		return
	if not _playing:
		return
	_frame_elapsed_seconds += safe_delta
	var durations: Array[float] = _durations_for(_current_action)
	while _playing and _frame_index < durations.size() and _frame_elapsed_seconds >= durations[_frame_index]:
		_frame_elapsed_seconds -= durations[_frame_index]
		_advance_body_frame()


func _build_nodes() -> void:
	_body_sprite = Sprite2D.new()
	_body_sprite.name = "BodyVisual"
	_body_sprite.centered = false
	## This body remains in the shared Actors layer. Its parent PathFollow2D
	## supplies z=45 and y-sort; a local z offset would defeat foot-depth order.
	_body_sprite.z_index = 0
	add_child(_body_sprite)
	_projectile_layer = Node2D.new()
	_projectile_layer.name = "ProjectileLayer"
	_projectile_layer.z_index = 14
	add_child(_projectile_layer)
	_hit_vfx_layer = Node2D.new()
	_hit_vfx_layer.name = "HitVfxLayer"
	_hit_vfx_layer.z_index = 18
	add_child(_hit_vfx_layer)
	_vital_bars = Ch01VitalBars.new()
	_vital_bars.name = "HeroVitalBars"
	_vital_bars.z_as_relative = false
	_vital_bars.z_index = WorldCombatVisuals.UNIT_STATUS_Z_INDEX
	_vital_bars.visible = false
	add_child(_vital_bars)
	_temporary_modifier_icon = Sprite2D.new()
	_temporary_modifier_icon.name = "TemporaryModifierStatusIcon"
	_temporary_modifier_icon.position = Vector2(0.0, -134.0)
	_temporary_modifier_icon.scale = Vector2(0.4166667, 0.4166667)
	_temporary_modifier_icon.z_index = 1
	_temporary_modifier_icon.visible = false
	add_child(_temporary_modifier_icon)
	_temporary_muzzle_glow = Polygon2D.new()
	_temporary_muzzle_glow.name = "TemporaryModifierMuzzleGlow"
	_temporary_muzzle_glow.polygon = _make_glow_polygon(8.0, 12)
	_temporary_muzzle_glow.color = Color(0.36, 0.9, 1.0, 0.78)
	_temporary_muzzle_glow.z_index = 1
	_temporary_muzzle_glow.visible = false
	add_child(_temporary_muzzle_glow)


func _preload_referenced_textures() -> bool:
	var directions: Array[StringName] = [DIRECTION_NORTH, DIRECTION_SOUTH, DIRECTION_EAST, DIRECTION_WEST]
	var actions: Array[StringName] = [ACTION_IDLE, ACTION_ATTACK, ACTION_DEATH]
	for direction: StringName in directions:
		for action: StringName in actions:
			for raw_frame: Variant in _frames_for(action, direction):
				var frame: Dictionary = raw_frame as Dictionary
				if _texture_for_relative_path(String(frame.get("file", ""))) == null:
					return false
	var feedback: Dictionary = _manifest.get("temporary_modifier_feedback", {}) as Dictionary
	var overhead: Dictionary = feedback.get("overhead_icon", {}) as Dictionary
	if feedback.get("asset_status", "") != "production_wip" or feedback.get("source_id", "") != "ch01_hero_deploy_attack_interval" or _temporary_modifier_icon == null:
		return false
	var feedback_texture: Texture2D = _texture_for_relative_path(String(overhead.get("file", "")))
	if feedback_texture == null or int(overhead.get("display_px", 0)) != 40:
		return false
	_temporary_modifier_icon.texture = feedback_texture
	return true


func _begin_action(action: StringName) -> void:
	_current_action = action
	_frame_index = 0
	_frame_elapsed_seconds = 0.0
	_action_started_usec = Time.get_ticks_usec()
	_playing = true
	_set_body_frame(_frame_index, true)


func _advance_body_frame() -> void:
	var frames: Array = _frames_for(_current_action, _current_direction)
	if _frame_index + 1 < frames.size():
		_frame_index += 1
		_set_body_frame(_frame_index, true)
		if _current_action == ACTION_ATTACK and _frame_index == 1:
			_spawn_projectile()
		return
	var completed_action: StringName = _current_action
	var completed_direction: StringName = _current_direction
	_playing = false
	action_completed.emit(completed_action, completed_direction)
	if completed_action == ACTION_IDLE:
		_begin_action(ACTION_IDLE)
	elif completed_action == ACTION_ATTACK:
		_begin_action(ACTION_IDLE)
	elif completed_action == ACTION_DEATH:
		_death_hold_remaining = maxf(death_f03_hold_seconds, 0.0)
		if _death_hold_remaining <= 0.0:
			_start_death_fade()


func _set_body_frame(index: int, emit_change: bool) -> void:
	var frames: Array = _frames_for(_current_action, _current_direction)
	if index < 0 or index >= frames.size():
		return
	var frame: Dictionary = frames[index] as Dictionary
	_body_sprite.texture = _texture_for_relative_path(String(frame.get("file", "")))
	_sync_health_bar_placement()
	if emit_change:
		var elapsed_ms: float = float(Time.get_ticks_usec() - _action_started_usec) / 1000.0
		body_frame_changed.emit(_current_action, _current_direction, index + 1, elapsed_ms)


func _sync_health_bar_placement() -> void:
	if _vital_bars == null or not is_instance_valid(_vital_bars) or not _vital_bars.visible:
		return
	var alpha_bounds: Rect2 = get_body_alpha_bounds_world()
	if alpha_bounds.size.x <= 0.0 or alpha_bounds.size.y <= 0.0:
		_vital_bars.visible = false
		return
	_vital_bars.global_position = Vector2(alpha_bounds.get_center().x, alpha_bounds.position.y - HEALTH_BAR_BODY_GAP_PX)


func _spawn_projectile() -> void:
	var frame: Dictionary = _current_frame_record()
	var muzzle_values: Variant = frame.get("muzzle_anchor_px")
	if not muzzle_values is Array or (muzzle_values as Array).size() != 2:
		return
	var muzzle: Array = muzzle_values as Array
	var muzzle_local: Vector2 = Vector2(float(muzzle[0]), float(muzzle[1]))
	_last_muzzle_world = _body_sprite.to_global(muzzle_local)
	if _temporary_modifier_active and _temporary_muzzle_glow != null and is_instance_valid(_temporary_muzzle_glow):
		_temporary_muzzle_glow.global_position = _last_muzzle_world
		_temporary_muzzle_glow_remaining = 0.10
		_temporary_muzzle_glow.visible = true
	if not _projectile_spawn_authorizer.is_null():
		if not _projectile_spawn_authorizer.is_valid() or not bool(_projectile_spawn_authorizer.call(_current_direction, _frame_index + 1, _last_muzzle_world)):
			projectile_spawn_suppressed.emit(_current_direction, _frame_index + 1, _last_muzzle_world)
			return
	if _projectile_profile == null or not _projectile_profile.is_valid():
		projectile_spawn_suppressed.emit(_current_direction, _frame_index + 1, _last_muzzle_world)
		return
	var texture: Texture2D = load(_projectile_profile.visual_resource_path) as Texture2D
	if texture == null:
		return
	var projectile: MacrophageShooterProjectilePreview = MacrophageShooterProjectilePreview.new()
	projectile.name = "Projectile_%d" % (_active_projectiles.size() + 1)
	var parent: Node2D = _projectiles_root if _projectiles_root != null and is_instance_valid(_projectiles_root) else _projectile_layer
	parent.add_child(projectile)
	projectile.global_position = _last_muzzle_world
	if not projectile.initialize(texture, direction_vector(), _projectile_profile):
		projectile.queue_free()
		return
	projectile.expired.connect(_on_projectile_expired)
	_active_projectiles.append(projectile)
	projectile_spawned.emit(projectile, _current_direction, _frame_index + 1, _last_muzzle_world)


func _current_hit_anchor_world() -> Vector2:
	var frame: Dictionary = _current_frame_record()
	var hit_values: Array = frame.get("hit_anchor_px", []) as Array
	if hit_values.size() != 2:
		return global_position
	return _body_sprite.to_global(Vector2(float(hit_values[0]), float(hit_values[1])))


func _spawn_hit_vfx_frames(
	textures: Array[Texture2D],
	durations: Array[float],
	source_id: StringName,
	position_world: Vector2
) -> MacrophageShooterHitVfx:
	if textures.is_empty() or textures.size() != durations.size():
		return null
	var instance: MacrophageShooterHitVfx = MacrophageShooterHitVfx.new()
	instance.name = "HitVfx_%s_%d" % [String(source_id), _active_hit_vfx.size() + 1]
	var parent: Node2D = _impact_vfx_root if _impact_vfx_root != null and is_instance_valid(_impact_vfx_root) else _hit_vfx_layer
	parent.add_child(instance)
	instance.global_position = position_world
	instance.finished.connect(_on_hit_vfx_finished)
	instance.initialize(textures, durations, source_id)
	_active_hit_vfx.append(instance)
	hit_vfx_spawned.emit(instance, source_id)
	return instance


func _current_frame_record() -> Dictionary:
	var frames: Array = _frames_for(_current_action, _current_direction)
	if _frame_index < 0 or _frame_index >= frames.size():
		return {}
	return frames[_frame_index] as Dictionary


func _frames_for(action: StringName, direction: StringName) -> Array:
	var directions_data: Dictionary = _manifest.get("frames", {}) as Dictionary
	var direction_data: Dictionary = directions_data.get(String(direction), {}) as Dictionary
	return direction_data.get(String(action), []) as Array


func _durations_for(action: StringName) -> Array[float]:
	var result: Array[float] = []
	var actions_data: Dictionary = _manifest.get("actions", {}) as Dictionary
	var action_data: Dictionary = actions_data.get(String(action), {}) as Dictionary
	for raw_duration: Variant in action_data.get("test_durations_ms", []) as Array:
		result.append(float(raw_duration) / 1000.0)
	return result


func _texture_for_relative_path(relative_path: String) -> Texture2D:
	if relative_path.is_empty():
		return null
	if _texture_cache.has(relative_path):
		return _texture_cache[relative_path] as Texture2D
	var full_path: String = ASSET_BASE + relative_path
	var texture: Texture2D = load(full_path) as Texture2D
	if texture != null:
		_texture_cache[relative_path] = texture
	return texture


func _start_death_fade() -> void:
	_fade_active = true
	_fade_elapsed_seconds = 0.0
	death_fade_changed.emit(1.0)


func _tick_death_fade(delta: float) -> void:
	_fade_elapsed_seconds += delta
	var duration: float = maxf(death_fade_seconds, 0.001)
	var alpha: float = clampf(1.0 - _fade_elapsed_seconds / duration, 0.0, 1.0)
	_body_sprite.modulate.a = alpha
	death_fade_changed.emit(alpha)
	if alpha <= 0.0:
		_fade_active = false
		_body_sprite.visible = false
		death_finished.emit()


func _clear_hit_vfx() -> void:
	for instance: MacrophageShooterHitVfx in _active_hit_vfx:
		if instance != null and is_instance_valid(instance):
			instance.queue_free()
	_active_hit_vfx.clear()


func _clear_projectiles() -> void:
	for projectile: MacrophageShooterProjectilePreview in _active_projectiles:
		if projectile != null and is_instance_valid(projectile):
			projectile.queue_free()
	_active_projectiles.clear()


func _prune_invalid_effects() -> void:
	for index: int in range(_active_hit_vfx.size() - 1, -1, -1):
		var instance: MacrophageShooterHitVfx = _active_hit_vfx[index]
		if instance == null or not is_instance_valid(instance) or instance.is_queued_for_deletion():
			_active_hit_vfx.remove_at(index)


func _prune_invalid_projectiles() -> void:
	for index: int in range(_active_projectiles.size() - 1, -1, -1):
		var projectile: MacrophageShooterProjectilePreview = _active_projectiles[index]
		if projectile == null or not is_instance_valid(projectile) or projectile.is_queued_for_deletion():
			_active_projectiles.remove_at(index)


func _on_hit_vfx_finished(instance: MacrophageShooterHitVfx, source_id: StringName) -> void:
	_active_hit_vfx.erase(instance)
	hit_vfx_finished.emit(source_id)


func _on_projectile_expired(projectile: MacrophageShooterProjectilePreview) -> void:
	_active_projectiles.erase(projectile)


func _exit_tree() -> void:
	clear_runtime_effects()


func _make_glow_polygon(radius: float, segments: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in segments:
		var angle: float = TAU * float(index) / float(segments)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


func _is_direction_valid(direction: StringName) -> bool:
	return direction in [DIRECTION_NORTH, DIRECTION_SOUTH, DIRECTION_EAST, DIRECTION_WEST]


func _is_action_valid(action: StringName) -> bool:
	return action in [ACTION_IDLE, ACTION_ATTACK, ACTION_DEATH]

