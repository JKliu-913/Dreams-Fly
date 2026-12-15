class_name AntibodyEmissionNodeD8Actor
extends Node2D

signal direction_changed(previous_direction: StringName, current_direction: StringName)
signal visual_state_changed(state: StringName, direction: StringName, texture_path: String)
signal projectile_spawned(
	projectile: Sprite2D,
	direction: StringName,
	origin_world: Vector2,
	target_world: Vector2
)

const PACK_ROOT: String = "res://art/towers/ch01_antibody_emission_node/runtime_asset_pack_v0_1_r1/"
const MANIFEST_PATH: String = PACK_ROOT + "antibody_emission_node_manifest_v0_1_r1.json"
const SELECTOR_SCRIPT: Script = preload("res://antibody_node_d8_selector.gd")
const STATE_IDLE: StringName = &"idle"
const STATE_RECOIL: StringName = &"attack_recoil"
const DEFAULT_RECOIL_DURATION_SECONDS: float = 0.12
const DEFAULT_HYSTERESIS_DEGREES: float = 3.0

@export_range(1, 2, 1) var level: int = 1
@export_range(0.01, 1.0, 0.01) var recoil_duration_seconds: float = DEFAULT_RECOIL_DURATION_SECONDS
@export_range(0.0, 20.0, 0.1) var direction_hysteresis_degrees: float = DEFAULT_HYSTERESIS_DEGREES

var _manifest: Dictionary = {}
var _selector: Variant = SELECTOR_SCRIPT.new()
var _texture_cache: Dictionary = {}
var _shared_base: Sprite2D
var _rotating_emitter: Sprite2D
var _muzzle_anchor: Marker2D
var _projectile_parent: Node2D
var _spawned_projectiles: Array[Sprite2D] = []
var _foot_anchor_px: Vector2 = Vector2.ZERO
var _rotation_pivot_px: Vector2 = Vector2.ZERO
var _current_direction: StringName = &""
var _current_state: StringName = STATE_IDLE
var _recoil_remaining_seconds: float = 0.0
var _ready_for_review: bool = false
var _last_projectile: Sprite2D


func _ready() -> void:
	_build_nodes()
	_ready_for_review = _load_manifest() and _configure_selector() and _configure_level(level)
	set_process(_ready_for_review)


func _process(delta: float) -> void:
	tick_visual(delta)


func configure_runtime(requested_level: int, hysteresis_degrees: float = DEFAULT_HYSTERESIS_DEGREES) -> bool:
	level = clampi(requested_level, 1, 2)
	direction_hysteresis_degrees = maxf(hysteresis_degrees, 0.0)
	if _shared_base == null:
		_build_nodes()
	if _manifest.is_empty() and not _load_manifest():
		return false
	if not _configure_selector():
		return false
	_ready_for_review = _configure_level(level)
	set_process(_ready_for_review)
	return _ready_for_review


func set_target_world_position(target_world: Vector2, bypass_hysteresis: bool = false) -> StringName:
	if not _ready_for_review:
		return &""
	var selected: StringName = _selector.select_direction(target_world - get_range_origin_world_position(), bypass_hysteresis)
	if selected.is_empty():
		return _current_direction
	if selected != _current_direction:
		var previous: StringName = _current_direction
		_current_direction = selected
		_apply_visual_state()
		direction_changed.emit(previous, _current_direction)
	return _current_direction


func get_nearest_direction_for_target_world_position(target_world: Vector2) -> StringName:
	if not _ready_for_review:
		return &""
	return _selector.nearest_direction_without_hysteresis(target_world - get_range_origin_world_position())


func trigger_attack(target_world: Vector2, projectile_texture: Texture2D) -> Sprite2D:
	if not _ready_for_review or projectile_texture == null:
		return null
	set_target_world_position(target_world)
	_current_state = STATE_RECOIL
	_recoil_remaining_seconds = recoil_duration_seconds
	_apply_visual_state()
	var projectile: Sprite2D = Sprite2D.new()
	projectile.name = "AntibodyNodeProjectile_%d" % (_spawned_projectiles.size() + 1)
	projectile.texture = projectile_texture
	projectile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var parent: Node2D = _projectile_parent if _projectile_parent != null and is_instance_valid(_projectile_parent) else self
	parent.add_child(projectile)
	projectile.global_position = _muzzle_anchor.global_position
	var travel_direction: Vector2 = (target_world - projectile.global_position).normalized()
	projectile.rotation = travel_direction.angle()
	_spawned_projectiles.append(projectile)
	_last_projectile = projectile
	projectile_spawned.emit(projectile, _current_direction, projectile.global_position, target_world)
	return projectile


func tick_visual(delta: float) -> void:
	if not _ready_for_review or _current_state != STATE_RECOIL:
		return
	_recoil_remaining_seconds = maxf(_recoil_remaining_seconds - maxf(delta, 0.0), 0.0)
	if _recoil_remaining_seconds <= 0.0:
		_current_state = STATE_IDLE
		_apply_visual_state()


func clear_projectiles() -> void:
	for projectile: Sprite2D in _spawned_projectiles:
		if projectile != null and is_instance_valid(projectile):
			projectile.queue_free()
	_spawned_projectiles.clear()
	_last_projectile = null


func set_projectile_parent(parent: Node2D) -> bool:
	if parent == null or not is_instance_valid(parent):
		return false
	_projectile_parent = parent
	return true


func forget_projectile(projectile: Sprite2D) -> void:
	_spawned_projectiles.erase(projectile)
	if _last_projectile == projectile:
		_last_projectile = null


func is_ready_for_review() -> bool:
	return _ready_for_review


func get_manifest() -> Dictionary:
	return _manifest


func get_selector() -> Variant:
	return _selector


func get_current_direction() -> StringName:
	return _current_direction


func get_current_state() -> StringName:
	return _current_state


func get_shared_base_sprite() -> Sprite2D:
	return _shared_base


func get_rotating_emitter_sprite() -> Sprite2D:
	return _rotating_emitter


func get_muzzle_anchor() -> Marker2D:
	return _muzzle_anchor


func get_muzzle_world_position() -> Vector2:
	return _muzzle_anchor.global_position if _muzzle_anchor != null else Vector2.INF


func get_foot_anchor_px() -> Vector2:
	return _foot_anchor_px


func get_rotation_pivot_px() -> Vector2:
	return _rotation_pivot_px


func get_range_origin_local_position() -> Vector2:
	return _rotation_pivot_px - _foot_anchor_px


func get_range_origin_world_position() -> Vector2:
	return to_global(get_range_origin_local_position())


func get_current_texture_path() -> String:
	return _rotating_emitter.texture.resource_path if _rotating_emitter != null and _rotating_emitter.texture != null else ""


func get_shared_base_texture_path() -> String:
	return _shared_base.texture.resource_path if _shared_base != null and _shared_base.texture != null else ""


func get_last_projectile() -> Sprite2D:
	return _last_projectile


func _build_nodes() -> void:
	if _shared_base != null:
		return
	_shared_base = Sprite2D.new()
	_shared_base.name = "SharedBase"
	_shared_base.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_shared_base)
	_rotating_emitter = Sprite2D.new()
	_rotating_emitter.name = "RotatingEmitter"
	_rotating_emitter.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_rotating_emitter)
	_muzzle_anchor = Marker2D.new()
	_muzzle_anchor.name = "MuzzleAnchor"
	add_child(_muzzle_anchor)


func _load_manifest() -> bool:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if not parsed is Dictionary:
		return false
	_manifest = parsed as Dictionary
	_foot_anchor_px = _vector2_from_array((_manifest.get("shared_base", {}) as Dictionary).get("foot_anchor_px", []))
	_rotation_pivot_px = _vector2_from_array((_manifest.get("rotating_emitter", {}) as Dictionary).get("rotation_pivot_px", []))
	if not _foot_anchor_px.is_finite() or not _rotation_pivot_px.is_finite():
		return false
	var canvas_center: Vector2 = Vector2(128.0, 128.0)
	_shared_base.position = canvas_center - _foot_anchor_px
	_rotating_emitter.position = canvas_center - _foot_anchor_px
	return true


func _configure_selector() -> bool:
	var raw_directions: Array = (_manifest.get("rotating_emitter", {}) as Dictionary).get("directions", []) as Array
	var directions: Array[StringName] = []
	for raw_direction: Variant in raw_directions:
		directions.append(StringName(String(raw_direction)))
	return _selector.configure(directions, direction_hysteresis_degrees)


func _configure_level(requested_level: int) -> bool:
	var base_data: Dictionary = _manifest.get("shared_base", {}) as Dictionary
	var base_texture: Texture2D = _texture_for_relative_path(String(base_data.get("asset", "")))
	if base_texture == null:
		return false
	_shared_base.texture = base_texture
	_current_direction = _normalized_direction_name(StringName(String((_manifest.get("rotating_emitter", {}) as Dictionary).get("default_direction", "e"))))
	if not _selector.get_directions().has(_current_direction):
		_current_direction = _selector.get_directions()[0] if not _selector.get_directions().is_empty() else &""
	_selector.reset(_current_direction)
	_current_state = STATE_IDLE
	_recoil_remaining_seconds = 0.0
	return _apply_visual_state()


func _apply_visual_state() -> bool:
	var state_data: Dictionary = _state_data(level, _current_direction, _current_state)
	var texture: Texture2D = _texture_for_relative_path(String(state_data.get("asset", "")))
	var muzzle_anchor_px: Vector2 = _vector2_from_array(state_data.get("muzzle_anchor_px", []))
	if texture == null or not muzzle_anchor_px.is_finite():
		return false
	_rotating_emitter.texture = texture
	_muzzle_anchor.position = muzzle_anchor_px - _foot_anchor_px
	visual_state_changed.emit(_current_state, _current_direction, texture.resource_path)
	return true


func _state_data(requested_level: int, direction: StringName, state: StringName) -> Dictionary:
	var direction_data: Dictionary = (_manifest.get("rotating_emitter", {}) as Dictionary).get("direction_data", {}) as Dictionary
	var level_data: Dictionary = direction_data.get("lv%d" % requested_level, {}) as Dictionary
	var selected_direction: Dictionary = level_data.get(String(direction), {}) as Dictionary
	return selected_direction.get(String(state), {}) as Dictionary


func _texture_for_relative_path(relative_path: String) -> Texture2D:
	if relative_path.is_empty():
		return null
	var project_path: String = PACK_ROOT.path_join(relative_path)
	if _texture_cache.has(project_path):
		return _texture_cache[project_path] as Texture2D
	var texture: Texture2D = load(project_path) as Texture2D
	if texture != null:
		_texture_cache[project_path] = texture
	return texture


func _vector2_from_array(value: Variant) -> Vector2:
	if not value is Array or (value as Array).size() != 2:
		return Vector2.INF
	var values: Array = value as Array
	return Vector2(float(values[0]), float(values[1]))


func _normalized_direction_name(direction_name: StringName) -> StringName:
	var aliases: Dictionary = {
		&"north": &"n", &"northeast": &"ne", &"east": &"e", &"southeast": &"se",
		&"south": &"s", &"southwest": &"sw", &"west": &"w", &"northwest": &"nw",
	}
	return aliases.get(direction_name, direction_name) as StringName

