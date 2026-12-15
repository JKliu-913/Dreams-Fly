class_name HeroCardPlacementResult
extends RefCounted

var allowed: bool = false
var reason: StringName = &"path_unavailable"
var requested_world_position: Vector2 = Vector2.ZERO
var anchor_world_position: Vector2 = Vector2.ZERO
var path_progress: float = 0.0
var distance_to_path_px: float = INF


func _init(
	p_allowed: bool = false,
	p_reason: StringName = &"path_unavailable",
	p_requested_world_position: Vector2 = Vector2.ZERO,
	p_anchor_world_position: Vector2 = Vector2.ZERO,
	p_path_progress: float = 0.0,
	p_distance_to_path_px: float = INF
) -> void:
	allowed = p_allowed
	reason = p_reason
	requested_world_position = p_requested_world_position
	anchor_world_position = p_anchor_world_position
	path_progress = p_path_progress
	distance_to_path_px = p_distance_to_path_px

