class_name HeroCardProfile
extends Resource

## Data-only P0 hero-card mechanism profile. Values in the graybox resource are
## implementation-test parameters, not formal balance or a formal hero asset.

@export_group("Resource State")
@export var asset_status: String = "production_wip"
@export var visual_state: String = "graybox"
@export var not_final: bool = true
@export var display_name: String = "P0 Hero Card Graybox"

@export_group("Deployment")
@export_range(0, 100000, 1) var first_deploy_cost: int = 0
@export_range(0, 100000, 1) var redeploy_cost: int = 0
@export_range(1, 8, 1) var max_active_heroes: int = 1
@export_range(1, 8, 1) var interception_limit: int = 1
@export_range(0.0, 512.0, 0.1) var interception_radius_px: float = 72.0
@export_range(0.0, 512.0, 0.1) var engaged_stop_gap_px: float = 54.0
@export var shared_stat_block: UnitStatBlock

@export_group("Hero Combat")
@export_range(1, 100000, 1) var hero_max_hp: int = 6
@export var attack_profile: AttackProfile
@export var deploy_attack_interval_modifier: TemporaryStatModifier


func has_valid_runtime_values() -> bool:
	return (
		asset_status == "production_wip"
		and visual_state == "graybox"
		and not_final
		and first_deploy_cost == 0
		and redeploy_cost == 0
		and max_active_heroes == 1
		and interception_limit == 1
		and interception_radius_px > 0.0
		and engaged_stop_gap_px > 0.0
		and shared_stat_block != null
		and shared_stat_block.is_valid()
		and is_finite(get_effective_redeploy_cooldown_seconds())
		and get_effective_redeploy_cooldown_seconds() > 0.0
		and hero_max_hp > 0
		and attack_profile != null
		and attack_profile.is_valid()
		and deploy_attack_interval_modifier != null
		and deploy_attack_interval_modifier.is_valid()
		and StringName(deploy_attack_interval_modifier.target_stat_id) == SharedStatDefinition.STAT_ATTACK_INTERVAL
	)


func get_effective_redeploy_cooldown_seconds() -> float:
	if shared_stat_block == null or not shared_stat_block.is_valid():
		return NAN
	return shared_stat_block.resolve_value(SharedStatDefinition.STAT_COOLDOWN_DURATION)

