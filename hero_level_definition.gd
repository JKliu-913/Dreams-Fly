class_name HeroLevelDefinition
extends Resource

## Test-value progression only; this does not define final hero balance.

@export var level: int = 1
@export var star_cost: int = 0
@export var display_name: String = ""
@export var max_health_bonus: int = 0


func is_valid() -> bool:
	return level >= 1 and star_cost >= 0 and max_health_bonus >= 0 and not display_name.is_empty()

