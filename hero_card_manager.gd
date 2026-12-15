class_name HeroCardManager
extends Node

signal state_changed(previous_state: State, current_state: State)
signal pending_deploy_cancelled()
signal hero_deployed(hero: HeroCardGrayboxActor, anchor_world: Vector2, path_progress: float)
signal hero_removed(reason: StringName)
signal cooldown_changed(remaining_seconds: float)

enum State {
	READY,
	DEPLOYING,
	DEPLOYED,
	COOLDOWN,
}

const REMOVE_HERO_DIED: StringName = &"hero_died"
const REMOVE_HERO_INVALID: StringName = &"hero_invalid"

@export var profile: HeroCardProfile
@export var hero_scene: PackedScene

var _state: State = State.READY
var _placement_validator: HeroCardPlacementValidator
var _engagement_coordinator: EngagementCoordinator
var _hero_parent: Node
var _hero: HeroCardGrayboxActor
var _cooldown_remaining: float = 0.0
var _has_deployed_once: bool = false
var _global_status_registry: GlobalStatusRegistry
var _hero_status_target_id: StringName = &""
var _economy_service: EconomyService
var _run_snapshot: HeroRunSnapshot
var _dispatch_attempt_sequence: int = 0


func configure(
	p_profile: HeroCardProfile,
	p_hero_scene: PackedScene,
	p_placement_validator: HeroCardPlacementValidator,
	p_engagement_coordinator: EngagementCoordinator,
	p_hero_parent: Node,
	p_economy_service: EconomyService = null,
	p_run_snapshot: HeroRunSnapshot = null,
) -> void:
	profile = p_profile
	hero_scene = p_hero_scene
	_placement_validator = p_placement_validator
	_engagement_coordinator = p_engagement_coordinator
	_hero_parent = p_hero_parent
	_economy_service = p_economy_service
	_run_snapshot = p_run_snapshot
	if _engagement_coordinator != null:
		_engagement_coordinator.configure(profile)


func set_global_status_registry(registry: GlobalStatusRegistry) -> bool:
	if registry == null:
		return false
	_global_status_registry = registry
	return true


func begin_deploy() -> bool:
	if _state != State.READY or not _is_configured() or get_active_hero_count() >= profile.max_active_heroes:
		return false
	_set_state(State.DEPLOYING)
	return true


func cancel_pending() -> bool:
	if _state != State.DEPLOYING:
		return false
	_set_state(State.READY)
	pending_deploy_cancelled.emit()
	return true


func confirm_deploy(preview_result: HeroCardPlacementResult) -> bool:
	if _state != State.DEPLOYING:
		return false
	if preview_result == null or not _is_configured():
		return _rollback_failed_confirmation()
	var reservation: EconomyReservation = _prepare_dispatch_reservation()
	if _requires_dispatch_reservation() and reservation == null:
		return _rollback_failed_confirmation()
	var confirmed: HeroCardPlacementResult = _placement_validator.validate_world_position(preview_result.requested_world_position)
	if not confirmed.allowed:
		return _rollback_failed_confirmation(null, reservation)
	if get_active_hero_count() >= profile.max_active_heroes:
		return _rollback_failed_confirmation(null, reservation)
	var instance: Node = hero_scene.instantiate()
	if instance == null:
		return _rollback_failed_confirmation(null, reservation)
	if not instance is HeroCardGrayboxActor:
		return _rollback_failed_confirmation(instance, reservation)
	_hero = instance as HeroCardGrayboxActor
	_hero_parent.add_child(_hero)
	if _hero.get_parent() != _hero_parent:
		return _rollback_failed_confirmation(_hero, reservation)
	_hero.global_position = confirmed.anchor_world_position
	_hero.initialize(profile)
	if not _hero.is_alive():
		return _rollback_failed_confirmation(_hero, reservation)
	_hero.died.connect(_on_hero_died)
	_hero.tree_exiting.connect(_on_hero_tree_exiting, CONNECT_ONE_SHOT)
	if not _engagement_coordinator.set_deployed_hero(_hero, confirmed.anchor_world_position, confirmed.path_progress):
		_engagement_coordinator.clear_hero(EngagementCoordinator.END_MANUAL_CLEAR)
		return _rollback_failed_confirmation(_hero, reservation)
	if not _hero.activate_deploy_attack_interval_modifier():
		_engagement_coordinator.clear_hero(EngagementCoordinator.END_MANUAL_CLEAR)
		return _rollback_failed_confirmation(_hero, reservation)
	if not _register_hero_with_global_status_registry():
		_engagement_coordinator.clear_hero(EngagementCoordinator.END_MANUAL_CLEAR)
		return _rollback_failed_confirmation(_hero, reservation)
	if reservation != null and not _economy_service.commit_prepared_transaction(reservation):
		_engagement_coordinator.clear_hero(EngagementCoordinator.END_MANUAL_CLEAR)
		return _rollback_failed_confirmation(_hero, reservation)
	_has_deployed_once = true
	_set_state(State.DEPLOYED)
	hero_deployed.emit(_hero, confirmed.anchor_world_position, confirmed.path_progress)
	return true


func tick(delta: float) -> void:
	if _state == State.DEPLOYED:
		if _hero == null or not is_instance_valid(_hero) or not _hero.advance_temporary_modifiers(delta):
			push_error("HeroCardManager requires a valid deployed Hero temporary-modifier runtime.")
			return
		if _engagement_coordinator != null:
			_engagement_coordinator.tick(delta)
	elif _state == State.COOLDOWN:
		cooldown_tick(delta)


func hero_died(hero: HeroCardGrayboxActor) -> void:
	if hero == null or hero != _hero:
		return
	if _engagement_coordinator != null:
		_engagement_coordinator.clear_hero(EngagementCoordinator.END_HERO_DIED)
	_hero.clear_temporary_modifiers(TemporaryStatModifier.CLEAR_REASON_HERO_DEATH)
	_unregister_hero_from_global_status_registry()
	if _hero.died.is_connected(_on_hero_died):
		_hero.died.disconnect(_on_hero_died)
	_hero.queue_free()
	_hero = null
	var cooldown_duration: float = profile.get_effective_redeploy_cooldown_seconds() if profile != null else NAN
	if not is_finite(cooldown_duration) or cooldown_duration <= 0.0:
		push_error("HeroCardManager requires a valid local cooldown_duration_seconds shared stat.")
		_cooldown_remaining = INF
	else:
		_cooldown_remaining = cooldown_duration
	_set_state(State.COOLDOWN)
	cooldown_changed.emit(_cooldown_remaining)
	hero_removed.emit(REMOVE_HERO_DIED)


func clear_active_hero_temporary_modifier(clear_reason: StringName) -> bool:
	if _hero == null or not is_instance_valid(_hero):
		return false
	return _hero.clear_temporary_modifiers(clear_reason)


func cooldown_tick(delta: float) -> void:
	if _state != State.COOLDOWN:
		return
	_cooldown_remaining = maxf(_cooldown_remaining - maxf(delta, 0.0), 0.0)
	cooldown_changed.emit(_cooldown_remaining)
	if _cooldown_remaining <= 0.0:
		_set_state(State.READY)


func get_state() -> State:
	return _state


func get_state_name() -> StringName:
	return State.keys()[_state].to_lower() as StringName


func get_hero() -> HeroCardGrayboxActor:
	return _hero if _hero != null and is_instance_valid(_hero) else null


func get_active_hero_count() -> int:
	return 1 if get_hero() != null and get_hero().is_alive() else 0


func get_cooldown_remaining() -> float:
	return _cooldown_remaining


func get_current_deploy_cost() -> int:
	if _run_snapshot != null and _run_snapshot.is_valid():
		return _run_snapshot.get_dispatch_cost()
	if profile == null:
		return 0
	return profile.redeploy_cost if _has_deployed_once else profile.first_deploy_cost


func can_select_run_snapshot() -> bool:
	return _state == State.READY and not _has_deployed_once and get_active_hero_count() == 0


func can_accept_run_snapshot(snapshot: HeroRunSnapshot) -> bool:
	if snapshot == null or not snapshot.is_valid() or not can_select_run_snapshot():
		return false
	var next_profile: HeroCardProfile = snapshot.get_runtime_profile()
	return next_profile != null and next_profile.has_valid_runtime_values()


func set_pre_dispatch_run_snapshot(snapshot: HeroRunSnapshot) -> bool:
	if not can_accept_run_snapshot(snapshot):
		return false
	var next_profile: HeroCardProfile = snapshot.get_runtime_profile()
	_run_snapshot = snapshot
	profile = next_profile
	if _engagement_coordinator != null:
		_engagement_coordinator.configure(profile)
	return true


func can_withdraw_deployed_hero() -> bool:
	return false


func _is_configured() -> bool:
	return (
		profile != null
		and profile.has_valid_runtime_values()
		and hero_scene != null
		and _placement_validator != null
		and _placement_validator.is_configured()
		and _engagement_coordinator != null
		and is_instance_valid(_engagement_coordinator)
		and _hero_parent != null
		and is_instance_valid(_hero_parent)
	)


func _rollback_failed_confirmation(temporary_instance: Node = null, reservation: EconomyReservation = null) -> bool:
	if reservation != null and _economy_service != null:
		_economy_service.cancel_prepared_transaction(reservation)
	if temporary_instance != null and is_instance_valid(temporary_instance):
		if temporary_instance == _hero:
			_unregister_hero_from_global_status_registry()
			if _hero.died.is_connected(_on_hero_died):
				_hero.died.disconnect(_on_hero_died)
			_hero = null
		if temporary_instance.is_inside_tree():
			temporary_instance.queue_free()
		else:
			temporary_instance.free()
	if _state == State.DEPLOYING:
		_set_state(State.READY)
		pending_deploy_cancelled.emit()
	return false


func _requires_dispatch_reservation() -> bool:
	return _run_snapshot != null and _run_snapshot.is_valid() and _run_snapshot.get_dispatch_cost() > 0


func _prepare_dispatch_reservation() -> EconomyReservation:
	if not _requires_dispatch_reservation() or _economy_service == null or not _economy_service.is_initialized():
		return null
	_dispatch_attempt_sequence += 1
	var source_id: StringName = StringName("hero_dispatch_%s_%d" % [_run_snapshot.get_hero_id(), _dispatch_attempt_sequence])
	return _economy_service.prepare_transaction(EconomyTransaction.TYPE_HERO_DISPATCH_SPEND, _run_snapshot.get_dispatch_cost(), source_id)


func _set_state(value: State) -> void:
	if _state == value:
		return
	var previous: State = _state
	_state = value
	state_changed.emit(previous, _state)


func _on_hero_died(dead_hero: HeroCardGrayboxActor) -> void:
	hero_died(dead_hero)


func _on_hero_tree_exiting() -> void:
	if _state != State.DEPLOYED or _hero == null:
		return
	if _engagement_coordinator != null:
		_engagement_coordinator.clear_hero(EngagementCoordinator.END_HERO_INVALID)
	_hero.clear_temporary_modifiers(TemporaryStatModifier.CLEAR_REASON_SCENE_UNLOAD)
	_unregister_hero_from_global_status_registry()
	if _hero.died.is_connected(_on_hero_died):
		_hero.died.disconnect(_on_hero_died)
	_hero = null
	_cooldown_remaining = 0.0
	_set_state(State.READY)
	hero_removed.emit(REMOVE_HERO_INVALID)


func _exit_tree() -> void:
	clear_active_hero_temporary_modifier(TemporaryStatModifier.CLEAR_REASON_SCENE_UNLOAD)
	_unregister_hero_from_global_status_registry()
	if _engagement_coordinator != null:
		_engagement_coordinator.clear_hero(EngagementCoordinator.END_MANUAL_CLEAR)


func get_global_status_target_id() -> StringName:
	return _hero_status_target_id


func _register_hero_with_global_status_registry() -> bool:
	if _global_status_registry == null:
		return true
	if _hero == null or profile == null or not profile.has_valid_runtime_values():
		push_error("HeroCardManager requires a valid hero shared-stat block for registry registration.")
		return false
	_hero_status_target_id = StringName("ch01_hero_%d" % _hero.get_instance_id())
	if not _global_status_registry.register_target(_hero_status_target_id, StatusEffectProfile.TARGET_CATEGORY_HERO, profile.shared_stat_block):
		_hero_status_target_id = &""
		push_error("HeroCardManager could not register hero shared-stat owner.")
		return false
	if not _hero.set_global_status_runtime_context(_global_status_registry, _hero_status_target_id):
		_global_status_registry.unregister_target(_hero_status_target_id)
		_hero_status_target_id = &""
		push_error("HeroCardManager could not inject the hero global-status runtime context.")
		return false
	return true


func _unregister_hero_from_global_status_registry() -> void:
	if _hero != null and is_instance_valid(_hero):
		_hero.set_global_status_runtime_context(null, &"")
	if _global_status_registry != null and not _hero_status_target_id.is_empty():
		_global_status_registry.unregister_target(_hero_status_target_id)
	_hero_status_target_id = &""

