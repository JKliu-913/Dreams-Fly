class_name MacrophageShooterHitVfx
extends Node2D

signal finished(instance: MacrophageShooterHitVfx, source_id: StringName)

var source_id: StringName = &"unknown"
var _textures: Array[Texture2D] = []
var _durations_seconds: Array[float] = []
var _frame_index: int = 0
var _elapsed_seconds: float = 0.0
var _sprite: Sprite2D


func initialize(
	frames: Array[Texture2D],
	durations_seconds: Array[float],
	p_source_id: StringName
) -> void:
	_textures = frames
	_durations_seconds = durations_seconds
	source_id = p_source_id
	_sprite = Sprite2D.new()
	_sprite.name = "HitVfxVisual"
	_sprite.centered = true
	add_child(_sprite)
	_show_frame(0)
	set_process(true)


func get_frame_index() -> int:
	return _frame_index + 1


func _process(delta: float) -> void:
	if _frame_index >= _durations_seconds.size():
		return
	_elapsed_seconds += maxf(delta, 0.0)
	while _frame_index < _durations_seconds.size() and _elapsed_seconds >= _durations_seconds[_frame_index]:
		_elapsed_seconds -= _durations_seconds[_frame_index]
		_frame_index += 1
		if _frame_index >= _textures.size():
			finished.emit(self, source_id)
			queue_free()
			return
		_show_frame(_frame_index)


func _show_frame(index: int) -> void:
	_frame_index = index
	if _sprite != null and index >= 0 and index < _textures.size():
		_sprite.texture = _textures[index]

