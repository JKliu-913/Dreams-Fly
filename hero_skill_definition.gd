class_name HeroSkillDefinition
extends Resource

enum AbilityKind {
	SELF_AOE,
	SINGLE_TARGET_ATTACK,
	TARGETED_AOE,
	MULTI_TARGET_ATTACK,
}

enum TargetType {
	SELF,
	ENEMY,
}

enum TargetPriority {
	ENEMY_LEVEL_DESC_PATH_PROGRESS_DESC_DISTANCE_ASC_SPAWN_ID_ASC,
}

enum ManualTargetingStrategy {
	NONE,
	WORLD_POINT,
}

enum CastAreaPolicy {
	SELF_CENTER,
	TARGET_POINT_CENTER,
}

@export var skill_id: StringName
@export var display_name: String = ""
@export var ability_kind: AbilityKind = AbilityKind.SELF_AOE
@export var target_type: TargetType = TargetType.ENEMY
@export var automatic: bool = true
@export var initial_cooldown_seconds: float = 0.0
@export var cooldown_seconds: float = 1.0
@export var auto_cast_delay_seconds: float = 0.0
@export var cast_range_px: float = 0.0
@export var effect_radius_px: float = 0.0
@export var target_count: int = 1
@export var target_priority: TargetPriority = TargetPriority.ENEMY_LEVEL_DESC_PATH_PROGRESS_DESC_DISTANCE_ASC_SPAWN_ID_ASC
@export var manual_targeting_strategy: ManualTargetingStrategy = ManualTargetingStrategy.NONE
@export var cast_area_policy: CastAreaPolicy = CastAreaPolicy.SELF_CENTER
@export var allow_empty_cast: bool = false
@export var effect_reference: StringName = &"workflow_test_damage_adapter"
@export var upgrade_reference: StringName = &""
@export var test_effect_value: int = 0


func is_valid() -> bool:
	return (
		not skill_id.is_empty()
		and not display_name.is_empty()
		and initial_cooldown_seconds >= 0.0
		and cooldown_seconds > 0.0
		and auto_cast_delay_seconds >= 0.0
		and cast_range_px >= 0.0
		and effect_radius_px >= 0.0
		and target_count >= 1
		and not effect_reference.is_empty()
		and (ability_kind != AbilityKind.TARGETED_AOE or (manual_targeting_strategy == ManualTargetingStrategy.WORLD_POINT and cast_area_policy == CastAreaPolicy.TARGET_POINT_CENTER and cast_range_px > 0.0))
	)

