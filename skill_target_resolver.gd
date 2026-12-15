class_name SkillTargetResolver
extends RefCounted

## Resolves skill-only targets. Normal Hero attacks remain owned by EngagementCoordinator.


func resolve_targets(
	skill: HeroSkillDefinition,
	origin: Vector2,
	candidates: Array[HeroCardEnemyAdapter],
	target_world: Vector2 = Vector2.INF,
) -> Array[HeroCardEnemyAdapter]:
	var result: Array[HeroCardEnemyAdapter] = []
	if skill == null or not skill.is_valid() or not origin.is_finite():
		return result
	match skill.ability_kind:
		HeroSkillDefinition.AbilityKind.SELF_AOE:
			result = _collect_in_radius(origin, skill.effect_radius_px, candidates, origin)
		HeroSkillDefinition.AbilityKind.SINGLE_TARGET_ATTACK, HeroSkillDefinition.AbilityKind.MULTI_TARGET_ATTACK:
			result = _collect_in_radius(origin, skill.cast_range_px, candidates, origin)
		HeroSkillDefinition.AbilityKind.TARGETED_AOE:
			var center: Vector2 = target_world if target_world.is_finite() else get_automatic_target_center(skill, origin, candidates)
			if not center.is_finite() or not is_legal_targeted_center(skill, origin, center):
				return result
			result = _collect_in_radius(center, skill.effect_radius_px, candidates, origin)
	return _limit_targets(result, skill.target_count)


func get_automatic_target_center(skill: HeroSkillDefinition, origin: Vector2, candidates: Array[HeroCardEnemyAdapter]) -> Vector2:
	if skill == null or skill.ability_kind != HeroSkillDefinition.AbilityKind.TARGETED_AOE:
		return Vector2.INF
	var candidates_in_cast_range: Array[HeroCardEnemyAdapter] = _collect_in_radius(origin, skill.cast_range_px, candidates, origin)
	return candidates_in_cast_range.front().get_world_position() if not candidates_in_cast_range.is_empty() else Vector2.INF


func is_legal_targeted_center(skill: HeroSkillDefinition, origin: Vector2, center: Vector2) -> bool:
	return skill != null \
		and skill.ability_kind == HeroSkillDefinition.AbilityKind.TARGETED_AOE \
		and origin.is_finite() \
		and center.is_finite() \
		and origin.distance_to(center) <= skill.cast_range_px


func _collect_in_radius(
	center: Vector2,
	radius: float,
	candidates: Array[HeroCardEnemyAdapter],
	priority_origin: Vector2,
) -> Array[HeroCardEnemyAdapter]:
	var eligible: Array[HeroCardEnemyAdapter] = []
	for adapter: HeroCardEnemyAdapter in candidates:
		if adapter == null or not adapter.has_required_contract() or not adapter.is_alive():
			continue
		var position: Vector2 = adapter.get_world_position()
		if position.is_finite() and center.distance_to(position) <= radius:
			eligible.append(adapter)
	eligible.sort_custom(func(left: HeroCardEnemyAdapter, right: HeroCardEnemyAdapter) -> bool:
		return _is_higher_priority(left, right, priority_origin)
	)
	return eligible


func _limit_targets(candidates: Array[HeroCardEnemyAdapter], maximum: int) -> Array[HeroCardEnemyAdapter]:
	var result: Array[HeroCardEnemyAdapter] = []
	for index: int in mini(maximum, candidates.size()):
		result.append(candidates[index])
	return result


func _is_higher_priority(left: HeroCardEnemyAdapter, right: HeroCardEnemyAdapter, origin: Vector2) -> bool:
	var left_level: int = _get_test_enemy_level(left)
	var right_level: int = _get_test_enemy_level(right)
	if left_level != right_level:
		return left_level > right_level
	if not is_equal_approx(left.get_path_progress(), right.get_path_progress()):
		return left.get_path_progress() > right.get_path_progress()
	var left_distance: float = origin.distance_to(left.get_world_position())
	var right_distance: float = origin.distance_to(right.get_world_position())
	if not is_equal_approx(left_distance, right_distance):
		return left_distance < right_distance
	return left.get_spawn_order() < right.get_spawn_order()


func _get_test_enemy_level(adapter: HeroCardEnemyAdapter) -> int:
	var enemy: Node2D = adapter.get_enemy() if adapter != null else null
	return int(enemy.get_meta(&"test_enemy_level", 1)) if enemy != null else 1

