class_name TowerCombatProfile
extends Resource

enum AttackType {
	MELEE,
	RANGED,
}

enum TargetingMode {
	FIRST,
	LAST,
	CLOSE,
	STRONG,
}

@export var attack_type: AttackType = AttackType.MELEE
@export_range(0.0, 2048.0, 0.1) var attack_range: float = 0.0
@export_range(0, 100000, 1) var damage: int = 1
@export_range(0.01, 60.0, 0.01) var cooldown: float = 0.8
@export var targeting_mode: TargetingMode = TargetingMode.FIRST


func has_valid_attack_range() -> bool:
	return attack_range > 0.0

