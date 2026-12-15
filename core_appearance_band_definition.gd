class_name CoreAppearanceBandDefinition
extends Resource

## Workflow-test appearance mapping owned by a level interval, never by CORE progress.

@export var level_sequence_start: int = 1
@export var level_sequence_end: int = 1
@export var appearance_reference: StringName = &"workflow_test_core_missing"


func is_valid() -> bool:
	return level_sequence_start >= 1 and level_sequence_end >= level_sequence_start and not appearance_reference.is_empty()


func matches(level_sequence_index: int) -> bool:
	return is_valid() and level_sequence_index >= level_sequence_start and level_sequence_index <= level_sequence_end

