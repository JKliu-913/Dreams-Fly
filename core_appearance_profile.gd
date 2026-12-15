class_name CoreAppearanceProfile
extends Resource

## Resolves a workflow-test appearance from stable run-level data.

@export var asset_status: StringName = &"workflow_test"
@export var bands: Array[CoreAppearanceBandDefinition] = []


func is_valid() -> bool:
	if asset_status != &"workflow_test" or bands.is_empty():
		return false
	var previous_end: int = 0
	for band: CoreAppearanceBandDefinition in bands:
		if band == null or not band.is_valid() or band.level_sequence_start <= previous_end:
			return false
		previous_end = band.level_sequence_end
	return true


func resolve_for_level_sequence(level_sequence_index: int) -> StringName:
	if not is_valid():
		return &""
	for band: CoreAppearanceBandDefinition in bands:
		if band.matches(level_sequence_index):
			return band.appearance_reference
	return &""

