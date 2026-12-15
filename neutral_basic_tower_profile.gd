class_name NeutralBasicTowerProfile
extends Resource

## P0 data bundle for a non-final, programmatic basic tower.

@export var asset_status: String = "production_wip"
@export var visual_state: String = "graybox"
@export var not_final: bool = true
@export var display_name: String = "Neutral Graybox Basic Tower"
@export_range(0, 100000, 1) var build_cost: int = 40
@export_range(0.01, 512.0, 0.01) var footprint_radius_px: float = 22.32
@export var combat_profile: TowerCombatProfile
@export var placement_profile: TowerPlacementProfile

