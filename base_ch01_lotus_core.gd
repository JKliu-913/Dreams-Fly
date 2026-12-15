class_name BaseCh01LotusCore
extends Node2D

signal state_changed(state_name: StringName)

const ASSET_ROOT: String = "res://art/base/ch01_lotus_core_wip_v1"
const DISPLAY_SCALE: Vector2 = Vector2(0.52, 0.52)
const PIVOT_OFFSET: Vector2 = Vector2(256, 494) - Vector2(256, 256)

const STATE_HEALTHY: StringName = &"healthy"
const STATE_HIT: StringName = &"hit"
const STATE_DAMAGED: StringName = &"damaged"
const STATE_CRITICAL: StringName = &"critical"
const STATE_HEALED: StringName = &"healed"

const STATE_TEXTURE_PATHS: Dictionary = {
	STATE_HEALTHY: "base_ch01_lotus_core_healthy_01.png",
	STATE_HIT: "base_ch01_lotus_core_hit_01.png",
	STATE_DAMAGED: "base_ch01_lotus_core_damaged_01.png",
	STATE_CRITICAL: "base_ch01_lotus_core_critical_01.png",
	STATE_HEALED: "base_ch01_lotus_core_healed_01.png",
}

@onready var sprite: Sprite2D = %Sprite2D

var _textures: Dictionary = {}
var _stable_state: StringName = STATE_HEALTHY
var _current_state: StringName = STATE_HEALTHY


func _ready() -> void:
	scale = DISPLAY_SCALE
	sprite.centered = true
	sprite.offset = -PIVOT_OFFSET
	_load_state_textures()
	set_state(STATE_HEALTHY)


func set_state(state_name: StringName) -> void:
	if not _textures.has(state_name):
		push_warning("Unknown Ch01 lotus core state: %s" % state_name)
		return

	_current_state = state_name
	if state_name != STATE_HIT:
		_stable_state = state_name
	sprite.texture = _textures[state_name]
	state_changed.emit(state_name)


func play_hit_feedback() -> void:
	set_state(STATE_HIT)
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.tween_property(sprite, "scale", Vector2(1.08, 0.94), 0.08)
	tween.tween_property(sprite, "scale", Vector2.ONE, 0.12)
	await get_tree().create_timer(0.18).timeout
	if _current_state == STATE_HIT:
		set_state(_stable_state)


func set_healthy() -> void:
	set_state(STATE_HEALTHY)


func set_hit() -> void:
	play_hit_feedback()


func set_damaged() -> void:
	set_state(STATE_DAMAGED)


func set_critical() -> void:
	set_state(STATE_CRITICAL)


func set_healed() -> void:
	set_state(STATE_HEALED)


func _load_state_textures() -> void:
	for state_name: StringName in STATE_TEXTURE_PATHS.keys():
		var texture_path: String = "%s/%s" % [ASSET_ROOT, STATE_TEXTURE_PATHS[state_name]]
		var texture: Texture2D = ResourceLoader.load(texture_path, "Texture2D") as Texture2D
		if texture == null:
			push_error("Could not load imported Ch01 lotus core texture: %s" % texture_path)
			continue
		_textures[state_name] = texture

