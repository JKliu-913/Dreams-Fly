class_name RogueStatusCatalog
extends Resource

@export_enum("workflow_test") var content_status: String = "workflow_test"
@export var definitions: Array[RogueStatusDefinition] = []


func is_valid() -> bool:
	if content_status != "workflow_test" or definitions.size() < 3 or definitions.size() > 8:
		return false
	var ids: Dictionary[StringName, bool] = {}
	for definition: RogueStatusDefinition in definitions:
		if definition == null or not definition.is_valid() or ids.has(definition.status_id):
			return false
		ids[definition.status_id] = true
	return true


func get_definition(status_id: StringName) -> RogueStatusDefinition:
	for definition: RogueStatusDefinition in definitions:
		if definition != null and definition.status_id == status_id:
			return definition
	return null

