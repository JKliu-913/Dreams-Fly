class_name HeroSystemCatalog
extends Resource

## Data source for the first workflow-test vertical slice. No profile state lives here.

@export_enum("test_value", "balance_candidate", "balanced_baseline") var numeric_value_status: String = "test_value"
@export var squad_capacity: int = 5
@export var heroes: Array[HeroDefinition] = []
@export var core_levels: Array[CoreLevelDefinition] = []


func is_valid() -> bool:
	if not numeric_value_status in ["test_value", "balance_candidate", "balanced_baseline"] or squad_capacity < 1 or heroes.is_empty() or core_levels.is_empty():
		return false
	var ids: Dictionary[StringName, bool] = {}
	for hero: HeroDefinition in heroes:
		if hero == null or not hero.is_valid() or ids.has(hero.hero_id):
			return false
		ids[hero.hero_id] = true
	for index: int in core_levels.size():
		var definition: CoreLevelDefinition = core_levels[index]
		if definition == null or not definition.is_valid() or definition.level != index + 1:
			return false
	return true


func get_hero(hero_id: StringName) -> HeroDefinition:
	for hero: HeroDefinition in heroes:
		if hero != null and hero.hero_id == hero_id:
			return hero
	return null


func get_core_level(level: int) -> CoreLevelDefinition:
	if level < 1 or level > core_levels.size():
		return null
	return core_levels[level - 1]

