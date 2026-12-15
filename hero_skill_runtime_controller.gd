class_name HeroSkillRuntimeController
extends Node

signal skill_cast_started(skill_index: int, ability_kind: HeroSkillDefinition.AbilityKind)
signal skill_resolved(skill_index: int, target_count: int)
signal skill_rejected(skill_index: int, reason: StringName)

enum SkillState {
	COOLDOWN,
	AUTO_CAST_WAIT,
	AUTO_READY_NO_TARGET,
	TARGETING,
	CASTING,
}

var _snapshot: HeroRunSnapshot
var _hero_provider: Callable
var _candidate_provider: Callable
var _resolver: SkillTargetResolver = SkillTargetResolver.new()
var _states: Array[SkillState] = []
var _remaining_seconds: Array[float] = []
var _manual_resume_states: Array[SkillState] = []
var _manual_resume_seconds: Array[float] = []
var _manual_selection_active: Array[bool] = []
var _last_cast_skill_index: int = -1
var _last_cast_origin: Vector2 = Vector2.INF
var _last_cast_center: Vector2 = Vector2.INF
var _last_cast_effect_radius: float = 0.0
var _last_cast_target_positions: Array[Vector2] = []


func configure(snapshot: HeroRunSnapshot, hero_provider: Callable, candidate_provider: Callable) -> bool:
	if snapshot == null or not snapshot.is_valid() or not hero_provider.is_valid() or not candidate_provider.is_valid():
		return false
	_snapshot = snapshot
	_hero_provider = hero_provider
	_candidate_provider = candidate_provider
	_states.clear()
	_remaining_seconds.clear()
	_manual_resume_states.clear()
	_manual_resume_seconds.clear()
	_manual_selection_active.clear()
	_clear_last_cast_feedback()
	for skill: HeroSkillDefinition in _snapshot.get_skill_snapshots():
		var starts_on_cooldown: bool = skill != null and skill.initial_cooldown_seconds > 0.0
		var initial_ready_state: SkillState = SkillState.AUTO_READY_NO_TARGET if skill != null and skill.automatic and not skill.allow_empty_cast else _ready_state_for(skill)
		_states.append(SkillState.COOLDOWN if starts_on_cooldown else initial_ready_state)
		_remaining_seconds.append(skill.initial_cooldown_seconds if starts_on_cooldown else (_ready_delay_for(skill) if initial_ready_state == SkillState.AUTO_CAST_WAIT else 0.0))
		_manual_resume_states.append(SkillState.TARGETING)
		_manual_resume_seconds.append(0.0)
		_manual_selection_active.append(false)
	return true


func tick(delta: float) -> void:
	if _snapshot == null:
		return
	for index: int in _states.size():
		var skill: HeroSkillDefinition = _get_skill(index)
		if skill == null or _manual_selection_active[index]:
			continue
		match _states[index]:
			SkillState.COOLDOWN:
				_remaining_seconds[index] = maxf(_remaining_seconds[index] - maxf(delta, 0.0), 0.0)
				if _remaining_seconds[index] <= 0.0:
					_enter_ready_state(index, skill)
			SkillState.AUTO_CAST_WAIT:
				if not skill.allow_empty_cast and not _has_valid_targets(index, skill):
					_states[index] = SkillState.AUTO_READY_NO_TARGET
					_remaining_seconds[index] = 0.0
				else:
					_remaining_seconds[index] = maxf(_remaining_seconds[index] - maxf(delta, 0.0), 0.0)
					if _remaining_seconds[index] <= 0.0:
						try_cast(index)
			SkillState.AUTO_READY_NO_TARGET:
				if _has_valid_targets(index, skill):
					_states[index] = SkillState.AUTO_CAST_WAIT
					_remaining_seconds[index] = _ready_delay_for(skill)


func begin_manual_targeting(skill_index: int) -> bool:
	var skill: HeroSkillDefinition = _get_skill(skill_index)
	if skill == null or skill.manual_targeting_strategy != HeroSkillDefinition.ManualTargetingStrategy.WORLD_POINT:
		_reject(skill_index, &"manual_targeting_unavailable")
		return false
	if skill_index < 0 or skill_index >= _states.size() or _states[skill_index] == SkillState.CASTING or _states[skill_index] == SkillState.COOLDOWN:
		_reject(skill_index, &"skill_not_ready")
		return false
	_manual_resume_states[skill_index] = _states[skill_index]
	_manual_resume_seconds[skill_index] = _remaining_seconds[skill_index]
	_manual_selection_active[skill_index] = true
	_states[skill_index] = SkillState.TARGETING
	return true


func cancel_manual_targeting(skill_index: int) -> bool:
	if skill_index < 0 or skill_index >= _states.size() or not _manual_selection_active[skill_index]:
		return false
	_states[skill_index] = _manual_resume_states[skill_index]
	_remaining_seconds[skill_index] = _manual_resume_seconds[skill_index]
	_manual_selection_active[skill_index] = false
	return true


func confirm_manual_target(skill_index: int, target_world: Vector2) -> bool:
	if skill_index < 0 or skill_index >= _states.size() or not _manual_selection_active[skill_index]:
		_reject(skill_index, &"manual_targeting_inactive")
		return false
	var cast_succeeded: bool = try_cast(skill_index, target_world)
	if cast_succeeded:
		_manual_selection_active[skill_index] = false
	return cast_succeeded


func try_cast(skill_index: int, target_world: Vector2 = Vector2.INF) -> bool:
	var skill: HeroSkillDefinition = _get_skill(skill_index)
	var hero: Node2D = _hero_provider.call() as Node2D if _hero_provider.is_valid() else null
	if skill == null or hero == null or not is_instance_valid(hero):
		_reject(skill_index, &"missing_runtime_owner")
		return false
	if skill_index < 0 or skill_index >= _states.size() or _states[skill_index] == SkillState.COOLDOWN or _states[skill_index] == SkillState.CASTING:
		_reject(skill_index, &"skill_not_ready")
		return false
	var is_manual_point: bool = target_world.is_finite()
	if is_manual_point and (skill.manual_targeting_strategy != HeroSkillDefinition.ManualTargetingStrategy.WORLD_POINT or not _resolver.is_legal_targeted_center(skill, hero.global_position, target_world)):
		_reject(skill_index, &"invalid_target_point")
		return false
	if not is_manual_point and not skill.automatic:
		_reject(skill_index, &"manual_target_required")
		return false
	var candidates: Array[HeroCardEnemyAdapter] = _candidate_provider.call() as Array[HeroCardEnemyAdapter] if _candidate_provider.is_valid() else []
	var targets: Array[HeroCardEnemyAdapter] = _resolver.resolve_targets(skill, hero.global_position, candidates, target_world)
	if targets.is_empty() and not skill.allow_empty_cast:
		_handle_no_targets(skill_index, skill)
		return false
	_capture_cast_feedback(skill_index, skill, hero.global_position, target_world, targets, candidates)
	_states[skill_index] = SkillState.CASTING
	skill_cast_started.emit(skill_index, skill.ability_kind)
	var settled_count: int = 0
	for target: HeroCardEnemyAdapter in targets:
		if target != null and target.has_required_contract() and target.is_alive() and target.take_damage(skill.test_effect_value):
			settled_count += 1
	_states[skill_index] = SkillState.COOLDOWN
	_remaining_seconds[skill_index] = skill.cooldown_seconds
	_manual_selection_active[skill_index] = false
	skill_resolved.emit(skill_index, settled_count)
	return true


func get_skill_state(skill_index: int) -> StringName:
	return SkillState.keys()[_states[skill_index]].to_lower() as StringName if skill_index >= 0 and skill_index < _states.size() else &"missing"


func get_remaining_seconds(skill_index: int) -> float:
	return _remaining_seconds[skill_index] if skill_index >= 0 and skill_index < _remaining_seconds.size() else -1.0


func is_manual_selection_active(skill_index: int) -> bool:
	return _manual_selection_active[skill_index] if skill_index >= 0 and skill_index < _manual_selection_active.size() else false


func get_skill_count() -> int:
	return _snapshot.get_skill_snapshots().size() if _snapshot != null else 0


func get_skill_snapshot(skill_index: int) -> HeroSkillDefinition:
	var skill: HeroSkillDefinition = _get_skill(skill_index)
	return skill.duplicate(true) as HeroSkillDefinition if skill != null else null


func preview_manual_targets(skill_index: int, target_world: Vector2) -> Array[HeroCardEnemyAdapter]:
	var skill: HeroSkillDefinition = _get_skill(skill_index)
	var hero: Node2D = _hero_provider.call() as Node2D if _hero_provider.is_valid() else null
	if skill == null or hero == null or not is_instance_valid(hero) or not target_world.is_finite():
		return []
	var candidates: Array[HeroCardEnemyAdapter] = _candidate_provider.call() as Array[HeroCardEnemyAdapter] if _candidate_provider.is_valid() else []
	return _resolver.resolve_targets(skill, hero.global_position, candidates, target_world)


func can_manual_cast_now(skill_index: int) -> bool:
	var skill: HeroSkillDefinition = _get_skill(skill_index)
	var hero: Node2D = _hero_provider.call() as Node2D if _hero_provider.is_valid() else null
	if skill == null or hero == null or not is_instance_valid(hero):
		return false
	if skill_index < 0 or skill_index >= _states.size() or _states[skill_index] in [SkillState.COOLDOWN, SkillState.CASTING]:
		return false
	return _has_valid_targets(skill_index, skill) or skill.allow_empty_cast


func get_last_cast_feedback(skill_index: int) -> Dictionary:
	if skill_index != _last_cast_skill_index:
		return {}
	return {
		"skill_index": _last_cast_skill_index,
		"origin": _last_cast_origin,
		"center": _last_cast_center,
		"effect_radius": _last_cast_effect_radius,
		"target_positions": _last_cast_target_positions.duplicate(),
	}


func _ready_state_for(skill: HeroSkillDefinition) -> SkillState:
	return SkillState.AUTO_CAST_WAIT if skill != null and skill.automatic else SkillState.TARGETING


func _ready_delay_for(skill: HeroSkillDefinition) -> float:
	return skill.auto_cast_delay_seconds if skill != null and skill.automatic else 0.0


func _enter_ready_state(skill_index: int, skill: HeroSkillDefinition) -> void:
	if skill == null or skill_index < 0 or skill_index >= _states.size():
		return
	if not skill.automatic:
		_states[skill_index] = SkillState.TARGETING
		_remaining_seconds[skill_index] = 0.0
		return
	if skill.allow_empty_cast or _has_valid_targets(skill_index, skill):
		_states[skill_index] = SkillState.AUTO_CAST_WAIT
		_remaining_seconds[skill_index] = _ready_delay_for(skill)
	else:
		_states[skill_index] = SkillState.AUTO_READY_NO_TARGET
		_remaining_seconds[skill_index] = 0.0


func _has_valid_targets(_skill_index: int, skill: HeroSkillDefinition) -> bool:
	var hero: Node2D = _hero_provider.call() as Node2D if _hero_provider.is_valid() else null
	if skill == null or hero == null or not is_instance_valid(hero):
		return false
	var candidates: Array[HeroCardEnemyAdapter] = _candidate_provider.call() as Array[HeroCardEnemyAdapter] if _candidate_provider.is_valid() else []
	return not _resolver.resolve_targets(skill, hero.global_position, candidates).is_empty()


func _handle_no_targets(skill_index: int, skill: HeroSkillDefinition) -> void:
	if skill.automatic:
		_states[skill_index] = SkillState.AUTO_READY_NO_TARGET
		_remaining_seconds[skill_index] = 0.0
	else:
		_states[skill_index] = SkillState.TARGETING
	_reject(skill_index, &"no_valid_target")


func _get_skill(skill_index: int) -> HeroSkillDefinition:
	var skills: Array[HeroSkillDefinition] = _snapshot.get_skill_snapshots() if _snapshot != null else []
	return skills[skill_index] if skill_index >= 0 and skill_index < skills.size() else null


func _capture_cast_feedback(
	skill_index: int,
	skill: HeroSkillDefinition,
	origin: Vector2,
	target_world: Vector2,
	targets: Array[HeroCardEnemyAdapter],
	candidates: Array[HeroCardEnemyAdapter],
) -> void:
	_last_cast_skill_index = skill_index
	_last_cast_origin = origin
	_last_cast_center = origin
	_last_cast_effect_radius = skill.effect_radius_px
	_last_cast_target_positions.clear()
	for target: HeroCardEnemyAdapter in targets:
		if target != null:
			var target_position: Vector2 = target.get_world_position()
			if target_position.is_finite():
				_last_cast_target_positions.append(target_position)
	match skill.ability_kind:
		HeroSkillDefinition.AbilityKind.TARGETED_AOE:
			_last_cast_center = target_world if target_world.is_finite() else _resolver.get_automatic_target_center(skill, origin, candidates)
		HeroSkillDefinition.AbilityKind.SINGLE_TARGET_ATTACK, HeroSkillDefinition.AbilityKind.MULTI_TARGET_ATTACK:
			if not _last_cast_target_positions.is_empty():
				_last_cast_center = _last_cast_target_positions.front()


func _clear_last_cast_feedback() -> void:
	_last_cast_skill_index = -1
	_last_cast_origin = Vector2.INF
	_last_cast_center = Vector2.INF
	_last_cast_effect_radius = 0.0
	_last_cast_target_positions.clear()


func _reject(skill_index: int, reason: StringName) -> void:
	skill_rejected.emit(skill_index, reason)

