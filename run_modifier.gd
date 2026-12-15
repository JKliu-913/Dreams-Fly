class_name RunModifier
extends Resource

## Unit-local, single-run modifier identity and replacement policy.

const REPLACEMENT_REPLACE_EXISTING_SOURCE: StringName = &"replace_existing_source"
const SUPPORTED_REPLACEMENT_POLICIES: Array[StringName] = [
	REPLACEMENT_REPLACE_EXISTING_SOURCE,
]

@export_enum("test_value", "balance_candidate", "balanced_baseline") var numeric_status: String = String(SharedStatDefinition.NUMERIC_STATUS_TEST_VALUE)
@export var source_id: StringName = &""
@export_enum("replace_existing_source") var replacement_policy: String = String(REPLACEMENT_REPLACE_EXISTING_SOURCE)


func has_valid_run_contract() -> bool:
	return (
		StringName(numeric_status) in SharedStatDefinition.SUPPORTED_NUMERIC_STATUSES
		and not source_id.is_empty()
		and StringName(replacement_policy) in SUPPORTED_REPLACEMENT_POLICIES
	)

