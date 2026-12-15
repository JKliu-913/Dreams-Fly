class_name HeroDefinition
extends Resource

## Read-only hero configuration. `workflow_test` entries are not formal heroes.

@export var hero_id: StringName
@export var display_name: String = ""
@export var formal_hero: bool = false
@export var workflow_test: bool = true
@export var default_activated: bool = false
@export var activation: HeroActivationDefinition
@export var levels: Array[HeroLevelDefinition] = []
@export var dispatch_cost: int = 0
@export var runtime_profile: HeroCardProfile
@export var skills: Array[HeroSkillDefinition] = []


func is_valid() -> bool:
	if hero_id.is_empty() or display_name.is_empty() or activation == null or not activation.is_valid() or dispatch_cost < 0 or runtime_profile == null:
		return false
	if formal_hero == workflow_test or levels.is_empty():
		return false
	for index: int in levels.size():
		var definition: HeroLevelDefinition = levels[index]
		if definition == null or not definition.is_valid() or definition.level != index + 1:
			return false
	for skill: HeroSkillDefinition in skills:
		if skill == null or not skill.is_valid():
			return false
	return true


func get_level_definition(level: int) -> HeroLevelDefinition:
	if level < 1 or level > levels.size():
		return null
	return levels[level - 1]

