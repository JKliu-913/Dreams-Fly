class_name ProjectileProfile
extends Resource

## Shared projectile delivery data. It intentionally owns no damage, target-body
## hit profile, target-selection rule, or combat authorization.

const NUMERIC_STATUS_TEST_VALUE: StringName = &"test_value"
const TRACKING_CONTINUOUS: StringName = &"continuous_tracking"
const TRACKING_INITIAL_STRAIGHT_THEN_TRACKING: StringName = &"initial_straight_then_tracking"
const INVALID_TARGET_CLEAR_IMMEDIATELY: StringName = &"clear_immediately"
const INVALID_TARGET_CONTINUE_LAST_DIRECTION: StringName = &"continue_last_direction_until_lifetime_end"
const IMPACT_OPAQUE_BODY_FIRST_CONTACT: StringName = &"opaque_body_first_contact"

@export_enum("test_value") var numeric_status: String = String(NUMERIC_STATUS_TEST_VALUE)
@export_range(0.01, 4096.0, 0.01) var speed_px_per_second: float = 1.0
@export_range(0.01, 60.0, 0.01) var lifetime_seconds: float = 1.0
@export_range(0.0, 4096.0, 0.01) var initial_straight_distance_px: float = 0.0
@export_enum("continuous_tracking", "initial_straight_then_tracking") var tracking_mode: String = String(TRACKING_CONTINUOUS)
@export_enum("clear_immediately", "continue_last_direction_until_lifetime_end") var invalid_target_policy: String = String(INVALID_TARGET_CLEAR_IMMEDIATELY)
@export_enum("opaque_body_first_contact") var impact_resolution: String = String(IMPACT_OPAQUE_BODY_FIRST_CONTACT)
@export_file("*.png") var visual_resource_path: String = ""
@export_file("*.png") var impact_vfx_resource_paths: PackedStringArray = PackedStringArray()
@export_range(0.01, 10.0, 0.01) var impact_vfx_duration_seconds: float = 0.01


func is_valid() -> bool:
	return (
		numeric_status == NUMERIC_STATUS_TEST_VALUE
		and speed_px_per_second > 0.0
		and lifetime_seconds > 0.0
		and initial_straight_distance_px >= 0.0
		and tracking_mode in [TRACKING_CONTINUOUS, TRACKING_INITIAL_STRAIGHT_THEN_TRACKING]
		and invalid_target_policy in [INVALID_TARGET_CLEAR_IMMEDIATELY, INVALID_TARGET_CONTINUE_LAST_DIRECTION]
		and impact_resolution == IMPACT_OPAQUE_BODY_FIRST_CONTACT
		and _is_existing_resource_path(visual_resource_path)
		and _has_valid_impact_vfx_resource_paths()
		and impact_vfx_duration_seconds > 0.0
	)


func _has_valid_impact_vfx_resource_paths() -> bool:
	if impact_vfx_resource_paths.is_empty():
		return false
	for path: String in impact_vfx_resource_paths:
		if not _is_existing_resource_path(path):
			return false
	return true


func _is_existing_resource_path(path: String) -> bool:
	return not path.strip_edges().is_empty() and ResourceLoader.exists(path)

