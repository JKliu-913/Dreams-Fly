class_name HeroRunSnapshot
extends RefCounted

## Immutable run input. All public collection accessors return deep copies.

var _hero_id: StringName
var _display_name: String
var _profile_revision: int
var _meta_level: int
var _dispatch_cost: int
var _runtime_profile: HeroCardProfile
var _skills: Array[HeroSkillDefinition]
var _core_max_hp_bonus: int
var _core_appearance_reference: StringName


func _init(
	p_hero_id: StringName,
	p_display_name: String,
	p_profile_revision: int,
	p_meta_level: int,
	p_dispatch_cost: int,
	p_runtime_profile: HeroCardProfile,
	p_skills: Array[HeroSkillDefinition],
	p_core_max_hp_bonus: int,
	p_core_appearance_reference: StringName,
) -> void:
	_hero_id = p_hero_id
	_display_name = p_display_name
	_profile_revision = p_profile_revision
	_meta_level = p_meta_level
	_dispatch_cost = p_dispatch_cost
	_runtime_profile = p_runtime_profile.duplicate(true) as HeroCardProfile if p_runtime_profile != null else null
	for skill: HeroSkillDefinition in p_skills:
		_skills.append(skill.duplicate(true) as HeroSkillDefinition if skill != null else null)
	_core_max_hp_bonus = p_core_max_hp_bonus
	_core_appearance_reference = p_core_appearance_reference


func is_valid() -> bool:
	if _hero_id.is_empty() or _profile_revision < 0 or _meta_level < 1 or _dispatch_cost < 0 or _runtime_profile == null or not _runtime_profile.has_valid_runtime_values():
		return false
	for skill: HeroSkillDefinition in _skills:
		if skill == null or not skill.is_valid():
			return false
	return true


func get_hero_id() -> StringName:
	return _hero_id


func get_display_name() -> String:
	return _display_name


func get_profile_revision() -> int:
	return _profile_revision


func get_meta_level() -> int:
	return _meta_level


func get_dispatch_cost() -> int:
	return _dispatch_cost


func get_runtime_profile() -> HeroCardProfile:
	return _runtime_profile.duplicate(true) as HeroCardProfile if _runtime_profile != null else null


func get_skill_snapshots() -> Array[HeroSkillDefinition]:
	var result: Array[HeroSkillDefinition] = []
	for skill: HeroSkillDefinition in _skills:
		result.append(skill.duplicate(true) as HeroSkillDefinition if skill != null else null)
	return result


func get_core_max_hp_bonus() -> int:
	return _core_max_hp_bonus


func get_core_appearance_reference() -> StringName:
	return _core_appearance_reference

