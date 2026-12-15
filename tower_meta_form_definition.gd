class_name TowerMetaFormDefinition
extends Resource

@export_enum("workflow_test") var content_status: String = "workflow_test"
@export var form_id: StringName
@export var display_name: String = ""
@export var levels: Array[TowerMetaLevelDefinition] = []
@export var main_route_ids: Array[StringName] = []
@export var promotion_target: bool = false


func is_valid() -> bool:
	if content_status != "workflow_test" or form_id.is_empty() or display_name.is_empty() or levels.is_empty():
		return false
	for index: int in levels.size():
		if levels[index] == null or not levels[index].is_valid(index + 1):
			return false
	return main_route_ids.size() == 2

