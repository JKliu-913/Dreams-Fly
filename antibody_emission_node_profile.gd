class_name AntibodyEmissionNodeProfile
extends Resource

## Production-WIP combat data for the isolated Antibody Emission Node runtime.

@export var asset_status: String = "production_wip"
@export var not_final: bool = true
@export_enum("test_value", "balance_candidate", "balanced_baseline") var numeric_status: String = "test_value"
@export_range(1, 2, 1) var level: int = 1
@export var display_name: String = "Antibody Emission Node"
@export_range(0, 100000, 1) var build_cost: int = 40
@export_range(0.0, 1.0, 0.01) var preparation_sell_refund_ratio: float = 1.0
@export_range(0.0, 1.0, 0.01) var active_wave_sell_refund_ratio: float = 0.7
# Legacy compatibility only. Formal placement reads placement_profile's asset-local shape.
@export_range(0.01, 512.0, 0.01) var footprint_radius_px: float = 48.0
@export var placement_profile: TowerPlacementProfile
# Shared combat contracts are the only runtime source for attack and projectile data.
@export var attack_profile: AttackProfile
@export var shared_stat_block: UnitStatBlock
@export var upgrade_definition: UpgradeDefinition
@export_file("*.png") var icon_path: String = ""


func is_valid() -> bool:
	var effective_attack_interval_seconds: float = get_effective_attack_interval_seconds()
	return asset_status == "production_wip" and not_final and numeric_status == "test_value" and level in [1, 2] and build_cost >= 0 and preparation_sell_refund_ratio >= 0.0 and preparation_sell_refund_ratio <= 1.0 and active_wave_sell_refund_ratio >= 0.0 and active_wave_sell_refund_ratio <= 1.0 and footprint_radius_px > 0.0 and placement_profile != null and attack_profile != null and attack_profile.is_valid() and shared_stat_block != null and shared_stat_block.is_valid() and is_finite(effective_attack_interval_seconds) and effective_attack_interval_seconds > 0.0 and _has_valid_upgrade_contract()


func can_upgrade() -> bool:
	return get_upgrade_definition() != null


func get_upgrade_definition() -> UpgradeDefinition:
	if upgrade_definition == null or not upgrade_definition.is_valid():
		return null
	if upgrade_definition.source_level != level or upgrade_definition.target_level != level + 1:
		return null
	var target_profile: AntibodyEmissionNodeProfile = upgrade_definition.target_profile as AntibodyEmissionNodeProfile
	if target_profile == null or target_profile.level != upgrade_definition.target_level:
		return null
	return upgrade_definition


func _has_valid_upgrade_contract() -> bool:
	if level == 1:
		return get_upgrade_definition() != null
	return upgrade_definition == null


func get_sell_refund_ratio(is_wave_active: bool) -> float:
	return active_wave_sell_refund_ratio if is_wave_active else preparation_sell_refund_ratio


func get_effective_attack_interval_seconds() -> float:
	if shared_stat_block == null or not shared_stat_block.is_valid():
		return NAN
	return shared_stat_block.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL)


func get_footprint_shape() -> Dictionary:
	if placement_profile != null and placement_profile.has_method("get_footprint_shape"):
		return placement_profile.call("get_footprint_shape", footprint_radius_px) as Dictionary
	return TowerPlacementValidator.make_circle_shape(footprint_radius_px)

