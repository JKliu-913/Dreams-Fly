class_name HeroCh01MacrophageWarriorLv1
extends Node2D

signal action_finished(action_name: StringName)

const SPRITESHEET_PATH: String = "res://art/heroes/ch01_macrophage_warrior_lv1_wip_v1/hero_ch01_macrophage_warrior_lv1_spritesheet_v1.png"
const COMBAT_PROFILE: TowerCombatProfile = preload("res://macrophage_lv1_combat_profile.tres")
const FRAME_SIZE: Vector2i = Vector2i(768, 768)
const DISPLAY_SCALE: Vector2 = Vector2(0.224, 0.224)
const PIVOT_OFFSET: Vector2 = Vector2(384, 690) - Vector2(384, 384)

const ANIM_IDLE: StringName = &"idle"
const ANIM_ATTACK: StringName = &"attack"
const ANIM_DEPLOY: StringName = &"deploy"

@onready var animated_sprite: AnimatedSprite2D = %AnimatedSprite2D
@onready var placement_preview: Line2D = %PlacementPreview
@onready var range_preview: Line2D = %RangePreview

var _frames: SpriteFrames
var _sheet_texture: Texture2D


func _ready() -> void:
	scale = DISPLAY_SCALE
	animated_sprite.offset = -PIVOT_OFFSET
	_setup_animations()
	_setup_debug_previews()
	animated_sprite.animation_finished.connect(_on_animation_finished)
	play_deploy()


func set_debug_visible(is_visible: bool) -> void:
	placement_preview.visible = is_visible
	range_preview.visible = is_visible


func face_target(target_position: Vector2) -> void:
	var facing_sign: float = 1.0 if target_position.x >= global_position.x else -1.0
	scale.x = abs(DISPLAY_SCALE.x) * facing_sign


func play_idle() -> void:
	animated_sprite.play(ANIM_IDLE)


func play_deploy() -> void:
	animated_sprite.play(ANIM_DEPLOY)


func play_attack() -> void:
	animated_sprite.play(ANIM_ATTACK)


func get_debug_range_world_radius() -> float:
	if range_preview.points.is_empty():
		return 0.0
	return range_preview.points[0].length() * absf(scale.x)


func _setup_animations() -> void:
	_sheet_texture = _load_texture(SPRITESHEET_PATH)
	if _sheet_texture == null:
		push_error("Could not load macrophage warrior spritesheet: %s" % SPRITESHEET_PATH)
		return

	_frames = SpriteFrames.new()
	animated_sprite.frames = _frames
	_add_animation(ANIM_IDLE, [{"col": 0, "duration": 0.6}], true)
	_add_animation(ANIM_ATTACK, [
		{"col": 1, "duration": 0.12},
		{"col": 2, "duration": 0.12},
		{"col": 3, "duration": 0.16},
	], false)
	_add_animation(ANIM_DEPLOY, [{"col": 4, "duration": 0.24}], false)


func _add_animation(animation_name: StringName, frame_specs: Array[Dictionary], is_looping: bool) -> void:
	_frames.add_animation(animation_name)
	_frames.set_animation_loop(animation_name, is_looping)
	_frames.set_animation_speed(animation_name, 1.0)

	for frame_spec: Dictionary in frame_specs:
		var atlas_texture: AtlasTexture = AtlasTexture.new()
		atlas_texture.atlas = _sheet_texture
		atlas_texture.region = Rect2(
			int(frame_spec["col"]) * FRAME_SIZE.x,
			0,
			FRAME_SIZE.x,
			FRAME_SIZE.y
		)
		_frames.add_frame(animation_name, atlas_texture, float(frame_spec["duration"]))


func _setup_debug_previews() -> void:
	placement_preview.width = 3.0
	placement_preview.default_color = Color(0.2, 0.85, 1.0, 0.8)
	placement_preview.points = _make_circle_points(66.0, 40)
	range_preview.width = 2.0
	range_preview.default_color = Color(1.0, 1.0, 1.0, 0.45)
	var local_attack_range: float = COMBAT_PROFILE.attack_range / absf(DISPLAY_SCALE.x)
	range_preview.points = _make_circle_points(local_attack_range, 80)
	set_debug_visible(false)


func _make_circle_points(radius: float, segments: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(segments + 1):
		var angle: float = TAU * float(index) / float(segments)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


func _load_texture(path: String) -> Texture2D:
	var image: Image = Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)


func _on_animation_finished() -> void:
	var finished_animation: StringName = animated_sprite.animation
	action_finished.emit(finished_animation)
	if finished_animation != ANIM_IDLE:
		play_idle()

