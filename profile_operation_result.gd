class_name ProfileOperationResult
extends RefCounted

var success: bool
var operation_id: StringName
var reason: StringName
var family_id: StringName
var previous_revision: int
var current_revision: int
var star_delta: int
var fragment_delta: int


func _init(p_success: bool, p_operation_id: StringName, p_reason: StringName, p_family_id: StringName, p_previous_revision: int, p_current_revision: int, p_star_delta: int = 0, p_fragment_delta: int = 0) -> void:
	success = p_success
	operation_id = p_operation_id
	reason = p_reason
	family_id = p_family_id
	previous_revision = p_previous_revision
	current_revision = p_current_revision
	star_delta = p_star_delta
	fragment_delta = p_fragment_delta


func as_dictionary() -> Dictionary:
	return {
		"success": success,
		"operation_id": operation_id,
		"reason": reason,
		"family_id": family_id,
		"previous_revision": previous_revision,
		"current_revision": current_revision,
		"star_delta": star_delta,
		"fragment_delta": fragment_delta,
	}

