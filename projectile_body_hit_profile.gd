class_name ProjectileBodyHitProfile
extends Resource

const COORDINATE_SPACE_ANIMATED_SPRITE_LOCAL_PX: StringName = &"animated_sprite_local_px"
const SHAPE_CIRCLE: StringName = &"circle"
const SHAPE_CAPSULE: StringName = &"capsule"
const SHAPE_RECT: StringName = &"rect"

@export_enum("circle", "capsule", "rect") var shape_type: String = "capsule"
@export var coordinate_space: StringName = COORDINATE_SPACE_ANIMATED_SPRITE_LOCAL_PX
@export var center_px: Vector2 = Vector2.ZERO
@export var radius_px: float = 0.0
@export var segment_start_px: Vector2 = Vector2.ZERO
@export var segment_end_px: Vector2 = Vector2.ZERO
@export var half_extents_px: Vector2 = Vector2.ZERO
@export_multiline var measurement_note: String = ""


func is_valid() -> bool:
	if coordinate_space != COORDINATE_SPACE_ANIMATED_SPRITE_LOCAL_PX:
		return false
	match StringName(shape_type):
		SHAPE_CIRCLE:
			return radius_px > 0.0
		SHAPE_CAPSULE:
			return radius_px > 0.0 and segment_start_px.distance_to(segment_end_px) > 0.001
		SHAPE_RECT:
			return half_extents_px.x > 0.0 and half_extents_px.y > 0.0
	return false


func get_normalized_shape() -> Dictionary:
	if not is_valid():
		return {}
	var normalized: Dictionary = {
		"type": StringName(shape_type),
		"coordinate_space": coordinate_space,
	}
	match StringName(shape_type):
		SHAPE_CIRCLE:
			normalized["center_px"] = center_px
			normalized["radius_px"] = radius_px
		SHAPE_CAPSULE:
			normalized["segment_start_px"] = segment_start_px
			normalized["segment_end_px"] = segment_end_px
			normalized["radius_px"] = radius_px
		SHAPE_RECT:
			normalized["center_px"] = center_px
			normalized["half_extents_px"] = half_extents_px
	return normalized

