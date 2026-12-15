class_name CoreLevelDefinition
extends Resource

## CORE progression data. Appearance is resolved from the run level, not CORE level.

@export var level: int = 1
@export var star_cost: int = 0
@export var max_hp_bonus: int = 0


func is_valid() -> bool:
	return level >= 1 and star_cost >= 0 and max_hp_bonus >= 0

