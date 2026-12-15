class_name RogueStatusDefinition
extends Resource

const NUMERIC_STATUS_TEST_VALUE: StringName = &"test_value"
const EXECUTION_TYPE_TIMED: StringName = &"TIMED"
const SUPPORTED_TARGET_SYSTEMS: Array[StringName] = [&"tower", &"hero", &"enemy"]

@export var status_id: StringName = &""
@export var configuration_version: int = 1
@export_enum("test_value") var numeric_status: String = String(NUMERIC_STATUS_TEST_VALUE)
@export_range(1, 3, 1) var max_rank: int = 3
@export var rank_star_costs: Array[int] = [0, 1, 2]
@export var duration_seconds_by_rank: Array[float] = [5.0, 7.0, 9.0]
@export var target_system: StringName = &""
@export_enum("TIMED") var execution_type: String = String(EXECUTION_TYPE_TIMED)
@export var validation_summary: StringName = &""
@export var workflow_default_activated: bool = true


func is_valid() -> bool:
	if (
		status_id.is_empty()
		or configuration_version < 1
		or StringName(numeric_status) != NUMERIC_STATUS_TEST_VALUE
		or max_rank != 3
		or rank_star_costs.size() != max_rank
		or duration_seconds_by_rank.size() != max_rank
		or not target_system in SUPPORTED_TARGET_SYSTEMS
		or StringName(execution_type) != EXECUTION_TYPE_TIMED
		or validation_summary.is_empty()
	):
		return false
	for rank_index: int in max_rank:
		if (
			rank_star_costs[rank_index] < 0
			or (rank_index == 0 and rank_star_costs[rank_index] != 0)
			or duration_seconds_by_rank[rank_index] <= 0.0
		):
			return false
	return true


func get_rank_upgrade_cost(current_rank: int) -> int:
	if not is_valid() or current_rank < 1 or current_rank >= max_rank:
		return -1
	return rank_star_costs[current_rank]


func get_duration_seconds(rank: int) -> float:
	if not is_valid() or rank < 1 or rank > max_rank:
		return -1.0
	return duration_seconds_by_rank[rank - 1]


func get_effect_parameters(rank: int) -> Dictionary:
	return {}


func build_run_global_effect_profile(_rank: int) -> StatusEffectProfile:
	return null


func get_stable_summary(rank: int) -> Dictionary:
	var duration_seconds: float = get_duration_seconds(rank)
	return {
		"status_id": status_id,
		"configuration_version": configuration_version,
		"numeric_status": numeric_status,
		"max_rank": max_rank,
		"rank": rank,
		"target_system": target_system,
		"execution_type": execution_type,
		"duration_seconds": duration_seconds,
		"effect_parameters": get_effect_parameters(rank).duplicate(true),
		"validation_summary": validation_summary,
	}

