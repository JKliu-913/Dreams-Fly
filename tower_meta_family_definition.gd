class_name TowerMetaFamilyDefinition
extends Resource

@export_enum("workflow_test") var content_status: String = "workflow_test"
@export_enum("test_value", "balance_candidate", "balanced_baseline") var numeric_value_status: String = "test_value"
@export var tower_family_id: StringName
@export var display_name: String = ""
@export_enum("STORY", "FRAGMENT") var unlock_type: String = "STORY"
@export_range(0, 999999, 1) var fragment_cost: int = 0
@export var default_unlocked: bool = false
@export_range(1, 99, 1) var initial_meta_level: int = 1
@export var base_form_id: StringName
@export var forms: Array[TowerMetaFormDefinition] = []
@export_range(1, 99, 1) var promotion_unlock_level: int = 6
@export_range(0, 999999, 1) var promotion_cost: int = 6
@export_range(0, 999999, 1) var promotion_reset_cost: int = 2
@export var battle_scene: PackedScene
@export var battle_profile: AntibodyEmissionNodeProfile


func is_valid() -> bool:
	if content_status != "workflow_test" or numeric_value_status != "test_value" or tower_family_id.is_empty() or display_name.is_empty() or base_form_id.is_empty():
		return false
	if unlock_type == "STORY" and fragment_cost != 0:
		return false
	if unlock_type == "FRAGMENT" and fragment_cost <= 0:
		return false
	if forms.is_empty() or battle_scene == null or battle_profile == null or not battle_profile.is_valid():
		return false
	var ids: Dictionary[StringName, bool] = {}
	for form: TowerMetaFormDefinition in forms:
		if form == null or not form.is_valid() or ids.has(form.form_id):
			return false
		ids[form.form_id] = true
	var base_form: TowerMetaFormDefinition = get_form(base_form_id)
	return ids.has(base_form_id) and base_form != null and initial_meta_level <= base_form.levels.size() and promotion_unlock_level >= 1 and promotion_cost >= 0 and promotion_reset_cost >= 0


func get_form(form_id: StringName) -> TowerMetaFormDefinition:
	for form: TowerMetaFormDefinition in forms:
		if form != null and form.form_id == form_id:
			return form
	return null

