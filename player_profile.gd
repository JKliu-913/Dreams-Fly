class_name PlayerProfile
extends Resource

@export_enum("test_value", "balance_candidate", "balanced_baseline") var numeric_value_status: String = "test_value"
@export var schema_version: int = 1
@export var profile_revision: int = 0
@export var star_balance: int = 30
@export var universal_fragment_balance: int = 5
@export var tower_states: Dictionary = {}
@export var hero_states: Dictionary = {}
@export var squad_hero_ids: Array[StringName] = []
@export var core_level: int = 1
@export var status_data_version: int = 1
@export var status_states: Dictionary = {}
@export var active_status_pool_ids: Array[StringName] = []


func clone_profile() -> PlayerProfile:
	var copy := PlayerProfile.new()
	copy.numeric_value_status = numeric_value_status
	copy.schema_version = schema_version
	copy.profile_revision = profile_revision
	copy.star_balance = star_balance
	copy.universal_fragment_balance = universal_fragment_balance
	copy.tower_states = tower_states.duplicate(true)
	copy.hero_states = hero_states.duplicate(true)
	copy.squad_hero_ids = squad_hero_ids.duplicate()
	copy.core_level = core_level
	copy.status_data_version = status_data_version
	copy.status_states = status_states.duplicate(true)
	copy.active_status_pool_ids = active_status_pool_ids.duplicate()
	return copy


func has_valid_shape() -> bool:
	return (
		numeric_value_status == "test_value"
		and schema_version == 1
		and profile_revision >= 0
		and star_balance >= 0
		and universal_fragment_balance >= 0
		and core_level >= 1
		and status_data_version == 1
		and _has_valid_status_shape()
	)


func _has_valid_status_shape() -> bool:
	var pool_ids: Dictionary[StringName, bool] = {}
	for status_id: StringName in active_status_pool_ids:
		if status_id.is_empty() or pool_ids.has(status_id):
			return false
		pool_ids[status_id] = true
	for raw_status_id: Variant in status_states:
		var status_id: StringName = raw_status_id as StringName
		var state: Dictionary = status_states.get(status_id, {}) as Dictionary
		if status_id.is_empty() or not state.has("activated") or not state.has("rank") or int(state.get("rank", 0)) < 1:
			return false
	return true

