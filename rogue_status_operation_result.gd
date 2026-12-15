class_name RogueStatusOperationResult
extends RefCounted

var success: bool
var operation_id: StringName
var reason: StringName
var status_id: StringName
var previous_revision: int
var current_revision: int
var star_delta: int


func _init(
	p_success: bool,
	p_operation_id: StringName,
	p_reason: StringName,
	p_status_id: StringName,
	p_previous_revision: int,
	p_current_revision: int,
	p_star_delta: int = 0,
) -> void:
	success = p_success
	operation_id = p_operation_id
	reason = p_reason
	status_id = p_status_id
	previous_revision = p_previous_revision
	current_revision = p_current_revision
	star_delta = p_star_delta


func as_dictionary() -> Dictionary:
	return {
		"success": success,
		"operation_id": operation_id,
		"reason": reason,
		"status_id": status_id,
		"previous_revision": previous_revision,
		"current_revision": current_revision,
		"star_delta": star_delta,
	}

