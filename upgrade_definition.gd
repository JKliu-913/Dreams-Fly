class_name UpgradeDefinition
extends Resource

## Minimal one-way profile-replacement definition. This is not a modifier tree,
## branching upgrade system, permanent progression record, or economy service.

const NUMERIC_STATUS_TEST_VALUE: StringName = &"test_value"
const EFFECT_REPLACE_PROFILE: StringName = &"replace_profile"

@export_enum("test_value") var numeric_status: String = String(NUMERIC_STATUS_TEST_VALUE)
@export_range(1, 100, 1) var source_level: int = 1
@export_range(2, 101, 1) var target_level: int = 2
@export_range(1, 100000, 1) var upgrade_cost: int = 1
@export var target_profile: Resource
@export_enum("replace_profile") var effect_summary: String = String(EFFECT_REPLACE_PROFILE)


func is_valid() -> bool:
	return (
		numeric_status == NUMERIC_STATUS_TEST_VALUE
		and source_level > 0
		and target_level == source_level + 1
		and upgrade_cost > 0
		and target_profile != null
		and target_profile.has_method(&"is_valid")
		and bool(target_profile.call(&"is_valid"))
		and effect_summary == EFFECT_REPLACE_PROFILE
	)

