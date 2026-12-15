class_name EnemyCh01BilirubinSlime
extends Node2D

signal action_finished(action_name: StringName)
signal died(enemy: Node2D)

const SPRITESHEET_PATH: String = "res://art/enemies/ch01_bilirubin_slime_wip_v1/enemy_ch01_bilirubin_slime_spritesheet_v1.png"
const FRAME_SIZE: Vector2i = Vector2i(384, 384)
const Ch01VitalBarsScript: GDScript = preload("res://ch01_vital_bars.gd")
const WorldCombatVisualsScript: Script = preload("res://world_combat_visuals.gd")
## The root stays at unit scale so collision and movement remain in gameplay
## coordinates. Only presentation children use this display transform.
const DISPLAY_SCALE: Vector2 = Vector2(0.42, 0.42)
const DISPLAY_SCALE_FACTOR: float = 0.5
const DISPLAY_VISUAL_SCALE: Vector2 = DISPLAY_SCALE * DISPLAY_SCALE_FACTOR
const MOVE_ALPHA_CENTER_OFFSET: Vector2 = Vector2(2.039, -44.198)
const ART_READABILITY_OFFSET: Vector2 = Vector2(0, -8)
const BASE_VISUAL_POSITION: Vector2 = MOVE_ALPHA_CENTER_OFFSET + ART_READABILITY_OFFSET
const MAX_HP: int = 3
const VISUAL_ALPHA_THRESHOLD: float = 0.04

const ANIM_IDLE: StringName = &"idle"
const ANIM_MOVE: StringName = &"move"
const ANIM_HIT: StringName = &"hit"
const ANIM_ATTACK: StringName = &"attack"
const ANIM_DEATH: StringName = &"death"

@onready var animated_sprite: AnimatedSprite2D = %AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = %CollisionShape2D

@export var enemy_profile: EnemyProfile

var _frames: SpriteFrames
var _sheet_texture: Texture2D
var _queued_move_after_action: bool = true
var _is_dead: bool = false
var _hp: int = MAX_HP
var _current_armor: int = 0
var _runtime_profile: EnemyProfile
var _profile_visual_label: Label
var _status_effect_debug_label: Label
var _vital_bars: Ch01VitalBars
var _debug_visuals_visible: bool = false

# Presentation-only cache. The key includes the atlas region and animation
# frame, so shared sheet textures cannot alias different visual silhouettes.
static var _visual_alpha_bounds_cache: Dictionary = {}
static var _visual_alpha_bounds_cache_hits: int = 0
static var _visual_alpha_bounds_cache_misses: int = 0
static var _visual_alpha_bounds_pixels_scanned: int = 0


func _ready() -> void:
	_setup_collision()
	_setup_animations()
	animated_sprite.animation_finished.connect(_on_animation_finished)
	if enemy_profile != null:
		configure_profile(enemy_profile)
	else:
		_apply_visual_transform()
	play_move()


func configure_profile(profile: EnemyProfile) -> bool:
	if profile == null or not profile.is_valid():
		return false
	enemy_profile = profile
	_runtime_profile = profile
	_hp = profile.get_effective_max_health()
	_current_armor = profile.get_effective_armor_max()
	if is_node_ready():
		_apply_profile_visuals()
		_ensure_vital_bars()
		_refresh_vital_bars()
	return true


func get_enemy_profile() -> EnemyProfile:
	return _runtime_profile


func get_max_hp() -> int:
	return _runtime_profile.get_effective_max_health() if _runtime_profile != null else 0


func get_current_armor() -> int:
	return _current_armor


func get_armor_max() -> int:
	return _runtime_profile.get_effective_armor_max() if _runtime_profile != null else -1


func get_vital_bars() -> Ch01VitalBars:
	return _vital_bars


func get_move_speed_px_s() -> float:
	return _runtime_profile.get_effective_move_speed_px_s() if _runtime_profile != null else NAN


func get_kill_reward() -> int:
	return _runtime_profile.kill_reward if _runtime_profile != null else 0


func get_base_damage() -> int:
	return _runtime_profile.base_damage if _runtime_profile != null else 0


func get_engaged_attack_damage() -> int:
	return _runtime_profile.get_effective_engaged_attack_damage() if _runtime_profile != null else 0


func get_engaged_attack_interval_s() -> float:
	return _runtime_profile.get_effective_engaged_attack_interval_s() if _runtime_profile != null else NAN


func get_display_visual_scale() -> Vector2:
	return _current_visual_scale()


func get_projectile_body_hit_shape() -> Dictionary:
	if _runtime_profile == null or _runtime_profile.projectile_body_hit_profile == null:
		return {}
	return _runtime_profile.projectile_body_hit_profile.get_normalized_shape()


func get_projectile_body_hit_space_node() -> Node2D:
	return animated_sprite


static func get_visual_alpha_bounds_cache_metrics() -> Dictionary:
	return {
		"hits": _visual_alpha_bounds_cache_hits,
		"misses": _visual_alpha_bounds_cache_misses,
		"pixels_scanned": _visual_alpha_bounds_pixels_scanned,
		"entries": _visual_alpha_bounds_cache.size(),
	}


static func reset_visual_alpha_bounds_cache_for_validation() -> void:
	_visual_alpha_bounds_cache.clear()
	_visual_alpha_bounds_cache_hits = 0
	_visual_alpha_bounds_cache_misses = 0
	_visual_alpha_bounds_pixels_scanned = 0


## This is presentation-only geometry for readability contracts. It never
## participates in collision, interception, targeting, or placement.
func get_current_visual_alpha_bounds_world() -> Rect2:
	if animated_sprite == null or animated_sprite.sprite_frames == null:
		return Rect2()
	var frame_texture: Texture2D = animated_sprite.sprite_frames.get_frame_texture(animated_sprite.animation, animated_sprite.frame)
	if frame_texture == null:
		return Rect2()
	var image: Image
	var region: Rect2i
	if frame_texture is AtlasTexture:
		var atlas_texture: AtlasTexture = frame_texture as AtlasTexture
		image = atlas_texture.atlas.get_image() if atlas_texture.atlas != null else null
		region = Rect2i(atlas_texture.region)
	else:
		image = frame_texture.get_image()
		region = Rect2i(Vector2i.ZERO, image.get_size() if image != null else Vector2i.ZERO)
	if image == null or image.is_empty() or region.size.x <= 0 or region.size.y <= 0:
		return Rect2()
	var cache_key: String = _visual_alpha_bounds_cache_key(frame_texture, region)
	var alpha_bounds: Rect2i
	if _visual_alpha_bounds_cache.has(cache_key):
		alpha_bounds = _visual_alpha_bounds_cache.get(cache_key) as Rect2i
		_visual_alpha_bounds_cache_hits += 1
	else:
		alpha_bounds = _alpha_bounds_in_region(image, region)
		_visual_alpha_bounds_cache[cache_key] = alpha_bounds
		_visual_alpha_bounds_cache_misses += 1
		_visual_alpha_bounds_pixels_scanned += region.size.x * region.size.y
	if alpha_bounds.size.x <= 0 or alpha_bounds.size.y <= 0:
		return Rect2()
	var corners: Array[Vector2] = []
	for local_point: Vector2 in [
		Vector2(alpha_bounds.position),
		Vector2(alpha_bounds.end.x, alpha_bounds.position.y),
		Vector2(alpha_bounds.end),
		Vector2(alpha_bounds.position.x, alpha_bounds.end.y),
	]:
		corners.append(animated_sprite.to_global(_frame_pixel_to_sprite_local(local_point, region.size)))
	var minimum: Vector2 = corners[0]
	var maximum: Vector2 = corners[0]
	for corner: Vector2 in corners:
		minimum = minimum.min(corner)
		maximum = maximum.max(corner)
	return Rect2(minimum, maximum - minimum)


func _visual_alpha_bounds_cache_key(frame_texture: Texture2D, region: Rect2i) -> String:
	var atlas_instance_id: int = 0
	if frame_texture is AtlasTexture:
		var atlas_texture: AtlasTexture = frame_texture as AtlasTexture
		atlas_instance_id = atlas_texture.atlas.get_instance_id() if atlas_texture.atlas != null else 0
	return "%s|%d|%d|%d|%d|%d|%d|%d" % [
		str(animated_sprite.animation),
		animated_sprite.frame,
		frame_texture.get_instance_id(),
		atlas_instance_id,
		region.position.x,
		region.position.y,
		region.size.x,
		region.size.y,
	]


func _alpha_bounds_in_region(image: Image, region: Rect2i) -> Rect2i:
	var minimum: Vector2i = region.size
	var maximum: Vector2i = Vector2i(-1, -1)
	for y: int in range(region.size.y):
		for x: int in range(region.size.x):
			if image.get_pixel(region.position.x + x, region.position.y + y).a <= VISUAL_ALPHA_THRESHOLD:
				continue
			minimum.x = mini(minimum.x, x)
			minimum.y = mini(minimum.y, y)
			maximum.x = maxi(maximum.x, x)
			maximum.y = maxi(maximum.y, y)
	return Rect2i(minimum, maximum - minimum + Vector2i.ONE) if maximum.x >= 0 else Rect2i()


func _frame_pixel_to_sprite_local(pixel: Vector2, frame_size: Vector2i) -> Vector2:
	var flipped: Vector2 = pixel
	if animated_sprite.flip_h:
		flipped.x = float(frame_size.x) - pixel.x
	if animated_sprite.flip_v:
		flipped.y = float(frame_size.y) - pixel.y
	return flipped - Vector2(frame_size) * 0.5 + animated_sprite.offset


func set_debug_visuals_visible(is_visible: bool) -> void:
	_debug_visuals_visible = is_visible
	if _profile_visual_label != null:
		_profile_visual_label.visible = _debug_visuals_visible and _runtime_profile != null and _runtime_profile.visual_state == "non_final_graybox"
	if _status_effect_debug_label != null and not _debug_visuals_visible:
		_status_effect_debug_label.visible = false


func set_debug_status_effect_marker(marker_text: String, marker_color: Color, is_visible: bool) -> void:
	if not is_visible or not _debug_visuals_visible:
		if _status_effect_debug_label != null:
			_status_effect_debug_label.visible = false
		return
	if _status_effect_debug_label == null:
		_status_effect_debug_label = Label.new()
		_status_effect_debug_label.name = "DebugStatusEffectMarker"
		_status_effect_debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_status_effect_debug_label.size = Vector2(260.0, 44.0)
		_status_effect_debug_label.position = Vector2(-130.0, -164.0)
		_status_effect_debug_label.add_theme_font_size_override("font_size", 15)
		_status_effect_debug_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 1.0))
		_status_effect_debug_label.add_theme_constant_override("shadow_offset_x", 1)
		_status_effect_debug_label.add_theme_constant_override("shadow_offset_y", 1)
		add_child(_status_effect_debug_label)
	_status_effect_debug_label.text = marker_text
	_status_effect_debug_label.add_theme_color_override("font_color", marker_color)
	_status_effect_debug_label.visible = true


func play_idle() -> void:
	if _is_dead:
		return
	_queued_move_after_action = false
	_restore_visual_transform()
	animated_sprite.play(ANIM_IDLE)


func play_move() -> void:
	if _is_dead:
		return
	_queued_move_after_action = true
	_restore_visual_transform()
	animated_sprite.play(ANIM_MOVE)


func play_hit() -> void:
	if _is_dead:
		return
	_queued_move_after_action = true
	_restore_visual_transform()
	animated_sprite.play(ANIM_HIT)
	var visual_position: Vector2 = _current_visual_position()
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(animated_sprite, "position:y", visual_position.y - 42.0 * _current_visual_scale().y, 0.10)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_property(animated_sprite, "position:y", visual_position.y, 0.12)


func play_attack() -> void:
	if _is_dead:
		return
	_queued_move_after_action = true
	_restore_visual_transform()
	animated_sprite.play(ANIM_ATTACK)
	var visual_position: Vector2 = _current_visual_position()
	var visual_scale: Vector2 = _current_visual_scale()
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.tween_property(animated_sprite, "position:x", visual_position.x + 34.0 * visual_scale.x, 0.12)
	tween.parallel().tween_property(animated_sprite, "scale", visual_scale * Vector2(1.10, 0.84), 0.12)
	tween.tween_property(animated_sprite, "position:x", visual_position.x, 0.16)
	tween.parallel().tween_property(animated_sprite, "scale", visual_scale, 0.16)


func play_death() -> void:
	if _is_dead:
		return
	_is_dead = true
	_queued_move_after_action = false
	collision_shape.disabled = true
	_restore_visual_transform()
	animated_sprite.play(ANIM_DEATH)
	if _vital_bars != null:
		_vital_bars.visible = false


func take_damage(amount: int) -> void:
	if _is_dead:
		return

	var remaining_damage: int = maxi(amount, 0)
	var armor_absorbed: int = mini(_current_armor, remaining_damage)
	_current_armor -= armor_absorbed
	remaining_damage -= armor_absorbed
	_hp = maxi(_hp - remaining_damage, 0)
	_refresh_vital_bars()
	if _hp <= 0:
		play_death()
		died.emit(self)
	else:
		play_hit()


func get_hp() -> int:
	return _hp


func _ensure_vital_bars() -> void:
	if _vital_bars != null or _runtime_profile == null:
		return
	var max_health: int = _runtime_profile.get_effective_max_health()
	var armor_max: int = _runtime_profile.get_effective_armor_max()
	if max_health <= 0 or armor_max < 0:
		push_error("Enemy vital bars require valid runtime HP and armor values.")
		return
	_vital_bars = Ch01VitalBarsScript.new() as Ch01VitalBars
	if _vital_bars == null or not _vital_bars.configure(max_health, armor_max, 62.0):
		_vital_bars = null
		push_error("Enemy vital bars could not configure from its runtime profile.")
		return
	_vital_bars.name = "EnemyVitalBars"
	_vital_bars.z_as_relative = false
	_vital_bars.z_index = WorldCombatVisualsScript.UNIT_STATUS_Z_INDEX
	add_child(_vital_bars)
	_position_vital_bars()


func _position_vital_bars() -> void:
	if _vital_bars == null:
		return
	var bounds: Rect2 = get_current_visual_alpha_bounds_world()
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		_vital_bars.position = Vector2(0.0, -82.0)
		return
	_vital_bars.position = to_local(Vector2(bounds.get_center().x, bounds.position.y - 14.0))


func _refresh_vital_bars() -> void:
	if _vital_bars == null:
		return
	_vital_bars.set_values(_hp, _current_armor)


func is_dead() -> bool:
	return _is_dead


func _apply_profile_visuals() -> void:
	_apply_visual_transform()
	animated_sprite.modulate = _runtime_profile.visual_tint
	if _runtime_profile.visual_state != "non_final_graybox":
		if _profile_visual_label != null:
			_profile_visual_label.visible = false
		return
	if _profile_visual_label == null:
		_profile_visual_label = Label.new()
		_profile_visual_label.name = "NonFinalGrayboxLabel"
		_profile_visual_label.size = Vector2(284.0, 46.0)
		_profile_visual_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_profile_visual_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_profile_visual_label.add_theme_font_size_override("font_size", 18)
		_profile_visual_label.add_theme_color_override("font_color", Color("fff1b8"))
		_profile_visual_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
		_profile_visual_label.add_theme_constant_override("shadow_offset_x", 2)
		_profile_visual_label.add_theme_constant_override("shadow_offset_y", 2)
		add_child(_profile_visual_label)
	var visual_scale: Vector2 = _current_visual_scale()
	_profile_visual_label.position = Vector2(-142.0, -205.0) * visual_scale
	_profile_visual_label.scale = visual_scale
	_profile_visual_label.text = _runtime_profile.visual_label
	_profile_visual_label.visible = _debug_visuals_visible


func _apply_visual_transform() -> void:
	## Never scale this root: CollisionShape2D and PathFollow2D stay unmodified.
	scale = Vector2.ONE
	_restore_visual_transform()


func _restore_visual_transform() -> void:
	animated_sprite.position = _current_visual_position()
	animated_sprite.scale = _current_visual_scale()


func _current_visual_scale() -> Vector2:
	var profile_multiplier: float = _runtime_profile.visual_scale_multiplier if _runtime_profile != null else 1.0
	return DISPLAY_VISUAL_SCALE * profile_multiplier


func _current_visual_position() -> Vector2:
	return BASE_VISUAL_POSITION * _current_visual_scale()


func _setup_collision() -> void:
	var shape: CapsuleShape2D = CapsuleShape2D.new()
	shape.radius = 70.0
	shape.height = 118.0
	collision_shape.shape = shape
	collision_shape.position = Vector2.ZERO


func _setup_animations() -> void:
	_sheet_texture = _load_texture(SPRITESHEET_PATH)
	if _sheet_texture == null:
		push_error("Could not load bilirubin slime spritesheet: %s" % SPRITESHEET_PATH)
		return

	_frames = SpriteFrames.new()
	animated_sprite.frames = _frames

	_add_animation(ANIM_IDLE, [{"row": 0, "col": 0, "duration": 0.6}], true)
	_add_animation(ANIM_MOVE, [
		{"row": 0, "col": 1, "duration": 0.12},
		{"row": 0, "col": 2, "duration": 0.12},
		{"row": 0, "col": 3, "duration": 0.12},
		{"row": 1, "col": 0, "duration": 0.12},
	], true)
	_add_animation(ANIM_HIT, [
		{"row": 1, "col": 1, "duration": 0.10},
		{"row": 1, "col": 2, "duration": 0.12},
	], false)
	_add_animation(ANIM_ATTACK, [
		{"row": 1, "col": 3, "duration": 0.14},
		{"row": 2, "col": 0, "duration": 0.10},
		{"row": 2, "col": 1, "duration": 0.16},
	], false)
	_add_animation(ANIM_DEATH, [{"row": 2, "col": 2, "duration": 0.25}], false)


func _add_animation(animation_name: StringName, frame_specs: Array[Dictionary], is_looping: bool) -> void:
	_frames.add_animation(animation_name)
	_frames.set_animation_loop(animation_name, is_looping)
	_frames.set_animation_speed(animation_name, 1.0)

	for frame_spec: Dictionary in frame_specs:
		var atlas_texture: AtlasTexture = AtlasTexture.new()
		atlas_texture.atlas = _sheet_texture
		atlas_texture.region = Rect2(
			int(frame_spec["col"]) * FRAME_SIZE.x,
			int(frame_spec["row"]) * FRAME_SIZE.y,
			FRAME_SIZE.x,
			FRAME_SIZE.y
		)
		_frames.add_frame(animation_name, atlas_texture, float(frame_spec["duration"]))


func _load_texture(path: String) -> Texture2D:
	var image: Image = Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)


func _on_animation_finished() -> void:
	var finished_animation: StringName = animated_sprite.animation
	action_finished.emit(finished_animation)
	if _is_dead:
		animated_sprite.stop()
		return
	if _queued_move_after_action and finished_animation != ANIM_MOVE:
		play_move()

