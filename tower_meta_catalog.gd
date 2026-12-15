class_name TowerMetaCatalog
extends Resource

@export_enum("workflow_test") var content_status: String = "workflow_test"
@export var families: Array[TowerMetaFamilyDefinition] = []


func is_valid() -> bool:
	if content_status != "workflow_test" or families.size() < 2:
		return false
	var ids: Dictionary[StringName, bool] = {}
	for family: TowerMetaFamilyDefinition in families:
		if family == null or not family.is_valid() or ids.has(family.tower_family_id):
			return false
		ids[family.tower_family_id] = true
	return true


func get_family(family_id: StringName) -> TowerMetaFamilyDefinition:
	for family: TowerMetaFamilyDefinition in families:
		if family != null and family.tower_family_id == family_id:
			return family
	return null

