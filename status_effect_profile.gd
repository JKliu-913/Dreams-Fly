class_name StatusEffectProfile
extends Resource

## Resource-only B3.1 contract. B3.2 will own run-scoped registration and
## lifecycle timing; this profile only defines one effect application.

const TARGET_SCOPE_UNIT_LOCAL: StringName = &"unit_local"
const TARGET_SCOPE_RUN_GLOBAL: StringName = &"run_global"
const SUPPORTED_TARGET_SCOPES: Array[StringName] = [
	TARGET_SCOPE_UNIT_LOCAL,
	TARGET_SCOPE_RUN_GLOBAL,
]

const TARGET_CATEGORY_TOWER: StringName = &"tower"
const TARGET_CATEGORY_HERO: StringName = &"hero"
const TARGET_CATEGORY_ENEMY: StringName = &"enemy"
const TARGET_CATEGORY_CORE: StringName = &"core"
const SUPPORTED_TARGET_CATEGORIES: Array[StringName] = [
	TARGET_CATEGORY_TOWER,
	TARGET_CATEGORY_HERO,
	TARGET_CATEGORY_ENEMY,
	TARGET_CATEGORY_CORE,
]

const STACKING_POLICY_REPLACE: StringName = &"replace"
const STACKING_POLICY_REFRESH: StringName = &"refresh"
const STACKING_POLICY_STACK_LIMITED: StringName = &"stack_limited"
const SUPPORTED_STACKING_POLICIES: Array[StringName] = [
	STACKING_POLICY_REPLACE,
	STACKING_POLICY_REFRESH,
	STACKING_POLICY_STACK_LIMITED,
]

@export_enum("test_value", "balance_candidate", "balanced_baseline") var numeric_status: String = String(SharedStatDefinition.NUMERIC_STATUS_TEST_VALUE)
@export var effect_id: StringName = &""
@export_enum("unit_local", "run_global") var target_scope: String = String(TARGET_SCOPE_UNIT_LOCAL)
@export var target_categories: Array[StringName] = []
@export var source_id: StringName = &""
@export_range(0.0, 3600.0, 0.0001) var activation_delay_seconds: float = 0.0
@export_range(0.0001, 3600.0, 0.0001) var active_duration_seconds: float = 1.0
@export_enum("replace", "refresh", "stack_limited") var stacking_policy: String = String(STACKING_POLICY_REPLACE)
@export_range(1, 99, 1) var stack_limit: int = 1
@export var modifier_specs: Array[StatModifierSpec] = []
@export var feedback_id: StringName = &""
@export var feedback_visible_while_active: bool = true


func is_valid() -> bool:
	if (
		not StringName(numeric_status) in SharedStatDefinition.SUPPORTED_NUMERIC_STATUSES
		or effect_id.is_empty()
		or not StringName(target_scope) in SUPPORTED_TARGET_SCOPES
		or source_id.is_empty()
		or not is_finite(activation_delay_seconds)
		or activation_delay_seconds < 0.0
		or not is_finite(active_duration_seconds)
		or active_duration_seconds <= 0.0
		or not StringName(stacking_policy) in SUPPORTED_STACKING_POLICIES
		or stack_limit < 1
		or feedback_id.is_empty()
		or modifier_specs.is_empty()
	):
		return false
	var policy: StringName = StringName(stacking_policy)
	if (policy == STACKING_POLICY_STACK_LIMITED and stack_limit < 2) or (policy != STACKING_POLICY_STACK_LIMITED and stack_limit != 1):
		return false
	var scope: StringName = StringName(target_scope)
	if scope == TARGET_SCOPE_UNIT_LOCAL and not target_categories.is_empty():
		return false
	if scope == TARGET_SCOPE_RUN_GLOBAL:
		if target_categories.is_empty():
			return false
		var seen_categories: Dictionary[StringName, bool] = {}
		for target_category: StringName in target_categories:
			if not target_category in SUPPORTED_TARGET_CATEGORIES or seen_categories.has(target_category):
				return false
			seen_categories[target_category] = true
	var seen_stats: Dictionary[StringName, bool] = {}
	for modifier_spec: StatModifierSpec in modifier_specs:
		if modifier_spec == null or not modifier_spec.is_valid():
			return false
		var stat_key: StringName = StringName(modifier_spec.stat_id)
		if seen_stats.has(stat_key):
			return false
		seen_stats[stat_key] = true
	return true


func get_runtime_identity(target_id: StringName) -> StringName:
	if target_id.is_empty() or not is_valid():
		return &""
	return StringName("%s::%s" % [target_id, effect_id])


func targets_category(target_category: StringName) -> bool:
	return (
		is_valid()
		and StringName(target_scope) == TARGET_SCOPE_RUN_GLOBAL
		and target_category in target_categories
	)

