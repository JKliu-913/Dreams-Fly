class_name HeroActivationDefinition
extends Resource

## Workflow-test activation cost. The hero profile service is the only writer.

@export var exclusive_fragment_cost: int = 0


func is_valid() -> bool:
	return exclusive_fragment_cost >= 0

