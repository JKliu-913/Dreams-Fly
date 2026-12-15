class_name HeroProfileOperationResult
extends RefCounted

var success: bool
var operation_id: StringName
var reason: StringName
var hero_id: StringName
var previous_revision: int
var current_revision: int
var star_delta: int
var universal_fragment_delta: int
var exclusive_fragment_delta: int


func _init(
	p_success: bool,
	p_operation_id: StringName,
	p_reason: StringName,
	p_hero_id: StringName,
	p_previous_revision: int,
	p_current_revision: int,
	p_star_delta: int = 0,
	p_universal_fragment_delta: int = 0,
	p_exclusive_fragment_delta: int = 0,
) -> void:
	success = p_success
	operation_id = p_operation_id
	reason = p_reason
	hero_id = p_hero_id
	previous_revision = p_previous_revision
	current_revision = p_current_revision
	star_delta = p_star_delta
	universal_fragment_delta = p_universal_fragment_delta
	exclusive_fragment_delta = p_exclusive_fragment_delta


func as_dictionary() -> Dictionary:
	return {
		"success": success,
		"operation_id": operation_id,
		"reason": reason,
		"hero_id": hero_id,
		"previous_revision": previous_revision,
		"current_revision": current_revision,
		"star_delta": star_delta,
		"universal_fragment_delta": universal_fragment_delta,
		"exclusive_fragment_delta": exclusive_fragment_delta,
	}

