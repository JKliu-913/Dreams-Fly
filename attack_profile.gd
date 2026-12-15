class_name AttackProfile
extends Resource

## Shared attack data. Target acquisition, binding, health, placement, economy,
## upgrade flow, and visual anchors remain outside this contract.

const NUMERIC_STATUS_TEST_VALUE: StringName = &"test_value"
const DELIVERY_PROJECTILE: StringName = &"projectile"

@export_enum("test_value") var numeric_status: String = String(NUMERIC_STATUS_TEST_VALUE)
@export_range(1, 100000, 1) var damage: int = 1
@export_range(0.01, 60.0, 0.01) var attack_interval_seconds: float = 1.0
@export_range(0.01, 4096.0, 0.01) var attack_range_px: float = 1.0
@export_enum("projectile") var delivery_type: String = String(DELIVERY_PROJECTILE)
@export var projectile_profile: ProjectileProfile


func is_valid() -> bool:
	return (
		numeric_status == NUMERIC_STATUS_TEST_VALUE
		and damage > 0
		and attack_interval_seconds > 0.0
		and attack_range_px > 0.0
		and delivery_type == DELIVERY_PROJECTILE
		and projectile_profile != null
		and projectile_profile.is_valid()
	)

