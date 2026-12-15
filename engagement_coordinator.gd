class_name EngagementCoordinator
extends Node

signal target_bound(hero: HeroCardGrayboxActor, enemy: Node2D)
signal target_released(hero: HeroCardGrayboxActor, enemy: Node2D, reason: StringName)
signal engagement_started(hero: HeroCardGrayboxActor, enemy: Node2D)
signal engagement_ended(hero: HeroCardGrayboxActor, enemy: Node2D, reason: StringName)
signal separation_corrected(enemy: Node2D, from_progress: float, to_progress: float, correction_px: float)
signal engaged_attack_configuration_invalid(enemy: Node2D)

const END_MANUAL_CLEAR: StringName = &"manual_clear"
const END_HERO_INVALID: StringName = &"hero_invalid"
const END_HERO_DIED: StringName = &"hero_died"
const END_ENEMY_INVALID: StringName = &"enemy_invalid"
const END_ENEMY_DIED: StringName = &"enemy_died"
const END_ENEMY_UNREGISTERED: StringName = &"enemy_unregistered"
const END_ENEMY_OUT_OF_ATTACK_RANGE: StringName = &"enemy_out_of_attack_range"
const STOP_DIRECTION_NONE: StringName = &"none"
const STOP_DIRECTION_INCOMING: StringName = &"incoming"
const STOP_DIRECTION_GOAL: StringName = &"goal"

var _profile: HeroCardProfile
var _hero: HeroCardGrayboxActor
var _hero_anchor_world: Vector2 = Vector2.ZERO
var _hero_path_progress: float = 0.0
var _enemy_adapters: Array[HeroCardEnemyAdapter] = []
var _bound_enemy: HeroCardEnemyAdapter
var _engaged_enemy: HeroCardEnemyAdapter
var _enemy_attack_cooldown_remaining: float = 0.0
var _engaged_attack_contract: Dictionary = {}
var _engaged_attack_config_reported: bool = false
var _last_separation_correction_px: float = 0.0
var _last_stop_direction: StringName = STOP_DIRECTION_NONE
var _last_stop_progress: float = 0.0
var _engaged_stop_gap: Dictionary = {}


func configure(profile: HeroCardProfile) -> void:
	_profile = profile


func get_last_engaged_stop_gap() -> Dictionary:
	return _engaged_stop_gap.duplicate(true)


func register_enemy(adapter: HeroCardEnemyAdapter) -> bool:
	if adapter == null or not adapter.has_required_contract() or _enemy_adapters.has(adapter):
		return false
	_enemy_adapters.append(adapter)
	var enemy: Node2D = adapter.get_enemy()
	if enemy != null and not enemy.tree_exiting.is_connected(_on_registered_enemy_tree_exiting.bind(adapter)):
		enemy.tree_exiting.connect(_on_registered_enemy_tree_exiting.bind(adapter), CONNECT_ONE_SHOT)
	return true


func unregister_enemy(adapter: HeroCardEnemyAdapter) -> void:
	if adapter == null:
		return
	if _bound_enemy == adapter:
		_release_bound_target(END_ENEMY_UNREGISTERED)
	_enemy_adapters.erase(adapter)


func set_deployed_hero(hero: HeroCardGrayboxActor, anchor_world: Vector2, path_progress: float) -> bool:
	if _profile == null or not _profile.has_valid_runtime_values() or hero == null or not is_instance_valid(hero) or not hero.is_alive():
		return false
	clear_hero(END_MANUAL_CLEAR)
	_hero = hero
	_hero_anchor_world = anchor_world
	_hero_path_progress = path_progress
	if not _hero.died.is_connected(_on_hero_died):
		_hero.died.connect(_on_hero_died)
	if not _hero.tree_exiting.is_connected(_on_hero_tree_exiting):
		_hero.tree_exiting.connect(_on_hero_tree_exiting, CONNECT_ONE_SHOT)
	try_acquire_target()
	return true


func clear_hero(reason: StringName = END_MANUAL_CLEAR) -> void:
	_release_bound_target(reason)
	_clear_engaged_stop_gap()
	if _hero != null and is_instance_valid(_hero):
		if _hero.died.is_connected(_on_hero_died):
			_hero.died.disconnect(_on_hero_died)
		if _hero.tree_exiting.is_connected(_on_hero_tree_exiting):
			_hero.tree_exiting.disconnect(_on_hero_tree_exiting)
		_hero.clear_bound_target()
	_hero = null
	_hero_anchor_world = Vector2.ZERO
	_hero_path_progress = 0.0


func tick(delta: float) -> void:
	if not _has_live_hero():
		if _hero != null:
			clear_hero(END_HERO_INVALID)
		return
	if not _is_current_bound_target_legal():
		if _bound_enemy != null:
			_release_bound_target(_reason_for_invalid_bound_target())
		try_acquire_target()
	if _bound_enemy == null:
		return
	_hero.tick_combat(delta)
	if not _bound_enemy.is_alive():
		_release_bound_target(END_ENEMY_DIED)
		try_acquire_target()
		return
	var distance: float = _hero_anchor_world.distance_to(_bound_enemy.get_world_position())
	# The interception radius starts an engagement. Once paused, the Profile-owned
	# stop gap keeps the unit engaged even though it may exceed the entry radius.
	if _engaged_enemy == null and distance <= _profile.interception_radius_px + 0.001:
		_start_engagement(_bound_enemy)
	if _engaged_enemy != null:
		_enforce_locked_stop_gap(_engaged_enemy)
		_engaged_enemy.enforce_movement_pause()
		_tick_engaged_enemy_attack(delta)


func try_acquire_target() -> bool:
	if not _has_live_hero() or _profile == null or _profile.interception_limit < 1:
		return false
	if _is_current_bound_target_legal():
		return true
	if _bound_enemy != null:
		_release_bound_target(_reason_for_invalid_bound_target())
	var best: HeroCardEnemyAdapter
	var best_distance: float = INF
	for adapter: HeroCardEnemyAdapter in _enemy_adapters:
		if not _is_legal_candidate(adapter):
			continue
		var distance: float = _hero_anchor_world.distance_to(adapter.get_world_position())
		if distance > _attack_range_px() + 0.001:
			continue
		if best == null or _is_better_candidate(adapter, distance, best, best_distance):
			best = adapter
			best_distance = distance
	return _bind_target(best) if best != null else false


func get_bound_enemy() -> HeroCardEnemyAdapter:
	return _bound_enemy


func get_bound_enemy_node() -> Node2D:
	return _bound_enemy.get_enemy() if _bound_enemy != null else null


func get_engaged_enemy() -> HeroCardEnemyAdapter:
	return _engaged_enemy


func get_engaged_enemy_node() -> Node2D:
	return _engaged_enemy.get_enemy() if _engaged_enemy != null else null


func get_registered_enemy_count() -> int:
	return _enemy_adapters.size()


func get_last_separation_correction_px() -> float:
	return _last_separation_correction_px


func get_last_stop_direction() -> StringName:
	return _last_stop_direction


func get_last_stop_progress() -> float:
	return _last_stop_progress


func is_enemy_targeted(adapter: HeroCardEnemyAdapter) -> bool:
	return adapter != null and adapter == _bound_enemy


func is_enemy_engaged(adapter: HeroCardEnemyAdapter) -> bool:
	return adapter != null and adapter == _engaged_enemy and adapter.is_movement_paused()


func _bind_target(adapter: HeroCardEnemyAdapter) -> bool:
	if adapter == null or not adapter.claim_target(get_instance_id()):
		return false
	_bound_enemy = adapter
	_hero.set_bound_target(adapter.get_enemy())
	target_bound.emit(_hero, adapter.get_enemy())
	return true


func _start_engagement(adapter: HeroCardEnemyAdapter) -> bool:
	if adapter == null or adapter != _bound_enemy:
		return false
	var original_progress: float = adapter.get_path_progress()
	var held_progress: float = original_progress
	_last_separation_correction_px = 0.0
	_last_stop_direction = STOP_DIRECTION_NONE
	_last_stop_progress = original_progress
	_engaged_stop_gap = _resolve_profile_stop_gap()
	_engaged_stop_gap["locked"] = true
	var required_gap: float = float(_engaged_stop_gap.get("gap", _profile.engaged_stop_gap_px))
	if _hero_anchor_world.distance_to(adapter.get_world_position()) < required_gap:
		held_progress = _stop_progress_for_gap(adapter, required_gap)
		adapter.set_path_progress(held_progress)
		_last_stop_progress = adapter.get_path_progress()
		_last_separation_correction_px = absf(original_progress - adapter.get_path_progress())
		if _last_separation_correction_px > 0.001:
			separation_corrected.emit(adapter.get_enemy(), original_progress, adapter.get_path_progress(), _last_separation_correction_px)
	if not adapter.pause_movement(get_instance_id(), adapter.get_path_progress()):
		adapter.set_path_progress(original_progress)
		_last_separation_correction_px = 0.0
		_last_stop_direction = STOP_DIRECTION_NONE
		_last_stop_progress = original_progress
		_clear_engaged_stop_gap()
		return false
	_engaged_enemy = adapter
	_engaged_attack_contract = adapter.get_engaged_attack_contract()
	_engaged_attack_config_reported = false
	if _engaged_attack_contract.is_empty():
		_report_invalid_engaged_attack_contract()
		_enemy_attack_cooldown_remaining = 0.0
	else:
		_enemy_attack_cooldown_remaining = float(_engaged_attack_contract.get("interval_seconds", 0.0))
	engagement_started.emit(_hero, adapter.get_enemy())
	return true


func _enforce_locked_stop_gap(adapter: HeroCardEnemyAdapter) -> void:
	if adapter == null or not adapter.is_movement_paused():
		return
	# The contract is locked when ENGAGED begins. Animation and hit tweens may
	# alter presentation bounds, but they must not make PathFollow oscillate.
	_last_stop_progress = adapter.get_path_progress()
	_last_separation_correction_px = 0.0


func _stop_progress_for_gap(adapter: HeroCardEnemyAdapter, required_gap: float) -> float:
	var path_length: float = adapter.get_path_length()
	var use_incoming_side: bool = _hero_path_progress >= required_gap
	if use_incoming_side:
		_last_stop_direction = STOP_DIRECTION_INCOMING
	else:
		_last_stop_direction = STOP_DIRECTION_GOAL
	var signed_direction: float = -1.0 if use_incoming_side else 1.0
	var minimum_offset: int = ceili(required_gap)
	var maximum_offset: int = ceili(minf(path_length, required_gap + 640.0))
	for offset: int in range(minimum_offset, maximum_offset + 1):
		var candidate: float = clampf(_hero_path_progress + signed_direction * float(offset), 0.0, path_length)
		if adapter.get_world_position_at_progress(candidate).distance_to(_hero_anchor_world) >= required_gap - 0.25:
			return candidate
	return clampf(_hero_path_progress + signed_direction * required_gap, 0.0, path_length)


func _resolve_profile_stop_gap() -> Dictionary:
	return {
		"gap": _profile.engaged_stop_gap_px if _profile != null else 0.0,
		"source": "hero_card_profile",
	}


func _end_engagement(reason: StringName) -> void:
	if _engaged_enemy == null:
		_clear_engaged_stop_gap()
		return
	var released: HeroCardEnemyAdapter = _engaged_enemy
	var released_enemy: Node2D = released.get_enemy()
	_engaged_enemy = null
	_clear_engaged_attack_contract()
	_clear_engaged_stop_gap()
	released.resume_movement(get_instance_id(), false)
	engagement_ended.emit(_hero, released_enemy, reason)


func _release_bound_target(reason: StringName) -> void:
	if _bound_enemy == null:
		_clear_engaged_stop_gap()
		return
	if _engaged_enemy != null:
		_end_engagement(reason)
	var released: HeroCardEnemyAdapter = _bound_enemy
	var released_enemy: Node2D = released.get_enemy()
	_bound_enemy = null
	released.release_target(get_instance_id())
	if _hero != null and is_instance_valid(_hero):
		_hero.clear_bound_target()
	target_released.emit(_hero, released_enemy, reason)


func _clear_engaged_stop_gap() -> void:
	_engaged_stop_gap.clear()


func _tick_engaged_enemy_attack(delta: float) -> void:
	if _engaged_enemy == null or not _engaged_enemy.is_engaged_attack_contract_valid(_engaged_attack_contract):
		_report_invalid_engaged_attack_contract()
		return
	_enemy_attack_cooldown_remaining = maxf(_enemy_attack_cooldown_remaining - maxf(delta, 0.0), 0.0)
	if _enemy_attack_cooldown_remaining <= 0.0:
		var damage: int = int(_engaged_attack_contract.get("damage", 0))
		var interval: float = float(_engaged_attack_contract.get("interval_seconds", 0.0))
		if damage <= 0 or interval <= 0.0:
			_report_invalid_engaged_attack_contract()
			return
		if _engaged_enemy.perform_engaged_attack(_hero, damage):
			_enemy_attack_cooldown_remaining = interval


func _clear_engaged_attack_contract() -> void:
	_engaged_attack_contract.clear()
	_engaged_attack_config_reported = false
	_enemy_attack_cooldown_remaining = 0.0


func _report_invalid_engaged_attack_contract() -> void:
	if _engaged_attack_config_reported:
		return
	_engaged_attack_config_reported = true
	var enemy: Node2D = _engaged_enemy.get_enemy() if _engaged_enemy != null else null
	push_error("Engaged enemy is missing a valid EnemyProfile attack contract.")
	engaged_attack_configuration_invalid.emit(enemy)


func _is_current_bound_target_legal() -> bool:
	if _bound_enemy == null or not _is_legal_candidate(_bound_enemy):
		return false
	return _hero_anchor_world.distance_to(_bound_enemy.get_world_position()) <= _attack_range_px() + 0.001


func _reason_for_invalid_bound_target() -> StringName:
	if _bound_enemy == null or not _bound_enemy.has_required_contract():
		return END_ENEMY_INVALID
	if not _bound_enemy.is_alive():
		return END_ENEMY_DIED
	if _hero_anchor_world.distance_to(_bound_enemy.get_world_position()) > _attack_range_px() + 0.001:
		return END_ENEMY_OUT_OF_ATTACK_RANGE
	return END_ENEMY_INVALID


func _is_legal_candidate(adapter: HeroCardEnemyAdapter) -> bool:
	return adapter != null and adapter.has_required_contract() and adapter.is_alive() and not adapter.is_claimed_by_other(get_instance_id())


func _attack_range_px() -> float:
	if _profile == null or _profile.attack_profile == null or not _profile.attack_profile.is_valid():
		return 0.0
	return _profile.attack_profile.attack_range_px


func _is_better_candidate(
	candidate: HeroCardEnemyAdapter,
	candidate_distance: float,
	current: HeroCardEnemyAdapter,
	current_distance: float
) -> bool:
	if not is_equal_approx(candidate_distance, current_distance):
		return candidate_distance < current_distance
	if not is_equal_approx(candidate.get_path_progress(), current.get_path_progress()):
		return candidate.get_path_progress() > current.get_path_progress()
	return candidate.get_spawn_order() < current.get_spawn_order()


func _has_live_hero() -> bool:
	return _hero != null and is_instance_valid(_hero) and not _hero.is_queued_for_deletion() and _hero.is_alive()


func _on_hero_died(_dead_hero: HeroCardGrayboxActor) -> void:
	clear_hero(END_HERO_DIED)


func _on_hero_tree_exiting() -> void:
	clear_hero(END_HERO_INVALID)


func _on_registered_enemy_tree_exiting(adapter: HeroCardEnemyAdapter) -> void:
	if _bound_enemy == adapter:
		_release_bound_target(END_ENEMY_INVALID)
	_enemy_adapters.erase(adapter)


func _exit_tree() -> void:
	clear_hero(END_MANUAL_CLEAR)

