class_name TowerPlacementProfile
extends Resource

const FOOTPRINT_SHAPE_CIRCLE: StringName = &"circle"
const FOOTPRINT_SHAPE_HORIZONTAL_CAPSULE: StringName = &"horizontal_capsule"

@export_range(0.01, 4.0, 0.01) var footprint_diameter_cells: float = 0.62
@export_group("Footprint Shape From Foot Anchor")
@export_enum("circle", "horizontal_capsule") var footprint_shape_type: String = "circle"
@export var footprint_coordinate_space: String = "asset_local_px"
@export_range(0.0, 512.0, 0.01) var footprint_circle_radius_px: float = 0.0
@export var footprint_capsule_segment_start_px: Vector2 = Vector2.ZERO
@export var footprint_capsule_segment_end_px: Vector2 = Vector2.ZERO
@export_range(0.0, 512.0, 0.01) var footprint_capsule_radius_px: float = 0.0
@export_group("Visual Bounds From Foot Anchor")
@export_range(0.0, 512.0, 0.01) var visual_safe_left: float = 0.0
@export_range(0.0, 512.0, 0.01) var visual_safe_right: float = 0.0
@export_range(0.0, 512.0, 0.01) var visual_safe_top: float = 0.0
@export_range(0.0, 512.0, 0.01) var visual_safe_bottom: float = 0.0
@export_group("Idle Occlusion Bounds From Foot Anchor")
@export_range(0.0, 512.0, 0.01) var occlusion_safe_left: float = 0.0
@export_range(0.0, 512.0, 0.01) var occlusion_safe_right: float = 0.0
@export_range(0.0, 512.0, 0.01) var occlusion_safe_top: float = 0.0
@export_range(0.0, 512.0, 0.01) var occlusion_safe_bottom: float = 0.0


func get_footprint_shape(fallback_radius_px: float = 0.0) -> Dictionary:
	if footprint_coordinate_space != TowerPlacementValidator.COORDINATE_SPACE_ASSET_LOCAL_PX:
		return TowerPlacementValidator.normalize_footprint_shape({"type": "invalid"})
	var shape_type_name: StringName = StringName(footprint_shape_type)
	if shape_type_name == FOOTPRINT_SHAPE_HORIZONTAL_CAPSULE:
		return {
			"type": FOOTPRINT_SHAPE_HORIZONTAL_CAPSULE,
			"coordinate_space": footprint_coordinate_space,
			"segment_start": footprint_capsule_segment_start_px,
			"segment_end": footprint_capsule_segment_end_px,
			"radius": footprint_capsule_radius_px,
		}
	if shape_type_name != FOOTPRINT_SHAPE_CIRCLE:
		return TowerPlacementValidator.normalize_footprint_shape({"type": "invalid"})
	var circle_radius: float = footprint_circle_radius_px if footprint_circle_radius_px > 0.0 else fallback_radius_px
	return {
		"type": FOOTPRINT_SHAPE_CIRCLE,
		"coordinate_space": footprint_coordinate_space,
		"radius": circle_radius,
	}


func get_footprint_shape_bounds(fallback_radius_px: float = 0.0) -> Rect2:
	return TowerPlacementValidator.get_shape_bounds(Vector2.ZERO, get_footprint_shape(fallback_radius_px))


func get_visual_bounds_from_anchor() -> Rect2:
	return Rect2(
		Vector2(-visual_safe_left, -visual_safe_top),
		Vector2(visual_safe_left + visual_safe_right, visual_safe_top + visual_safe_bottom)
	)


func get_occlusion_bounds_from_anchor() -> Rect2:
	return Rect2(
		Vector2(-occlusion_safe_left, -occlusion_safe_top),
		Vector2(occlusion_safe_left + occlusion_safe_right, occlusion_safe_top + occlusion_safe_bottom)
	)

