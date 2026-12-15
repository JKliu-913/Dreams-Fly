class_name HeroCardDemoController
extends Node2D

const PathGeometry: GDScript = preload("res://ch01_r4_path_geometry.gd")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const HERO_SCENE: PackedScene = preload("res://hero_card_graybox_actor.tscn")

@export var runtime_profile_override: HeroCardProfile

var _manager: HeroCardManager
var _placement_validator: HeroCardPlacementValidator
var _engagement_coordinator: EngagementCoordinator
var _visual_binder: HeroCardShooterVisualBinder
var _mechanism_parent: Node2D
var _visual_parent: Node2D
var _skill_runtime: HeroSkillRuntimeController
var _enemy_adapters_by_id: Dictionary = {}
var _configured: bool = false
var _enabled: bool = true
var _battle_ended: bool = false
var _battle_result: StringName = &""
var _last_deploy_anchor: Vector2 = Vector2.ZERO
var _last_deploy_progress: float = 0.0
var _has_deploy_anchor: bool = false
var _run_snapshot: HeroRunSnapshot
var _multi_roster_rejection_reason: StringName = &""


func set_run_snapshot(snapshot: HeroRunSnapshot) -> bool:
	if snapshot == null or not snapshot.is_valid():
		return false
	if _run_snapshot != null and _run_snapshot.get_hero_id() != snapshot.get_hero_id():
		_multi_roster_rejection_reason = &"FUTURE-GAP-COMBAT-FORMULA-MULTI-ROSTER-01"
		return false
	_run_snapshot = snapshot
	return true


func can_select_run_snapshot() -> bool:
	return _manager != null and _manager.can_select_run_snapshot()


func select_pre_dispatch_run_snapshot(snapshot: HeroRunSnapshot) -> bool:
	if snapshot == null or not snapshot.is_valid() or not can_select_run_snapshot():
		return false
	var previous_snapshot: HeroRunSnapshot = _run_snapshot
	if _manager == null or not _manager.can_accept_run_snapshot(snapshot):
		return false
	for skill: HeroSkillDefinition in snapshot.get_skill_snapshots():
		if skill == null or not skill.is_valid():
			return false
	if _skill_runtime == null:
		return false
	## The manager acceptance check and skill validation above are pure. Only after
	## both succeed do the two run-owned consumers receive the replacement snapshot.
	if not _skill_runtime.configure(snapshot, Callable(self, "get_active_hero"), Callable(self, "get_registered_enemy_adapters")):
		return false
	if not _manager.set_pre_dispatch_run_snapshot(snapshot):
		if previous_snapshot != null:
			_skill_runtime.configure(previous_snapshot, Callable(self, "get_active_hero"), Callable(self, "get_registered_enemy_adapters"))
		return false
	_run_snapshot = snapshot
	_multi_roster_rejection_reason = &""
	return true


func configure(path: Path2D, economy_service: EconomyService = null) -> bool:
	if path == null or not is_instance_valid(path) or path.curve == null or path.curve.get_baked_length() <= 0.0:
		return false
	_ensure_runtime_nodes()
	_placement_validator = HeroCardPlacementValidator.new(path, PathGeometry.ROAD_CORE_WIDTH)
	_manager.configure(get_runtime_profile(), HERO_SCENE, _placement_validator, _engagement_coordinator, _mechanism_parent, economy_service, _run_snapshot)
	if _run_snapshot != null and not _skill_runtime.configure(_run_snapshot, Callable(self, "get_active_hero"), Callable(self, "get_registered_enemy_adapters")):
		return false
	path.y_sort_enabled = true
	if not _visual_binder.configure(_manager, _visual_parent, path, _engagement_coordinator):
		return false
	_configured = _placement_validator.is_configured()
	_enabled = true
	_battle_ended = false
	_battle_result = &""
	return _configured


func set_world_combat_visual_roots(
	projectiles_root: Node2D,
	impact_vfx_root: Node2D
) -> bool:
	if _visual_binder == null:
		return false
	return _visual_binder.set_world_combat_visual_roots(projectiles_root, impact_vfx_root)


func set_global_status_registry(registry: GlobalStatusRegistry) -> bool:
	return _manager != null and _manager.set_global_status_registry(registry)


func begin_deploy() -> bool:
	if not _can_tick_runtime():
		return false
	return _manager.begin_deploy()


func cancel_pending() -> bool:
	if not _configured:
		return false
	return _manager.cancel_pending()


func validate_world_position(world_position: Vector2) -> HeroCardPlacementResult:
	if not _configured or _placement_validator == null:
		return HeroCardPlacementResult.new(false, HeroCardPlacementValidator.REASON_PATH_UNAVAILABLE, world_position)
	return _placement_validator.validate_world_position(world_position)


func preview_deploy(world_position: Vector2) -> HeroCardPlacementResult:
	return validate_world_position(world_position)


func confirm_deploy(preview_result: HeroCardPlacementResult) -> bool:
	if not _can_tick_runtime() or preview_result == null:
		if _manager != null and _manager.get_state() == HeroCardManager.State.DEPLOYING:
			_manager.cancel_pending()
		return false
	var deployed: bool = _manager.confirm_deploy(preview_result)
	if deployed:
		var hero: HeroCardGrayboxActor = _manager.get_hero()
		if hero != null:
			_last_deploy_anchor = hero.global_position
			_last_deploy_progress = preview_result.path_progress
			_has_deploy_anchor = true
	return deployed


func register_enemy(enemy: Node2D, path_follow: PathFollow2D, spawn_order: int) -> HeroCardEnemyAdapter:
	if not _configured or _battle_ended or enemy == null or path_follow == null:
		return null
	if not is_instance_valid(enemy) or not is_instance_valid(path_follow):
		return null
	var enemy_id: int = enemy.get_instance_id()
	var existing: HeroCardEnemyAdapter = _enemy_adapters_by_id.get(enemy_id) as HeroCardEnemyAdapter
	if existing != null:
		if existing.get_enemy() == enemy and existing.get_path_follow() == path_follow:
			return existing
		unregister_enemy_adapter(existing)
	var adapter: HeroCardEnemyAdapter = HeroCardEnemyAdapter.new(enemy, path_follow, spawn_order)
	if not _engagement_coordinator.register_enemy(adapter):
		return null
	_enemy_adapters_by_id[enemy_id] = adapter
	enemy.tree_exiting.connect(_on_enemy_tree_exiting.bind(enemy_id), CONNECT_ONE_SHOT)
	return adapter


func unregister_enemy(enemy: Node2D) -> void:
	if enemy == null:
		return
	var enemy_id: int = enemy.get_instance_id()
	var adapter: HeroCardEnemyAdapter = _enemy_adapters_by_id.get(enemy_id) as HeroCardEnemyAdapter
	if adapter != null:
		unregister_enemy_adapter(adapter)


func unregister_enemy_adapter(adapter: HeroCardEnemyAdapter) -> void:
	if adapter == null:
		return
	_engagement_coordinator.unregister_enemy(adapter)
	var enemy: Node2D = adapter.get_enemy()
	if enemy != null:
		_enemy_adapters_by_id.erase(enemy.get_instance_id())
	else:
		_erase_adapter_reference(adapter)


func tick(delta: float) -> void:
	if not _can_tick_runtime():
		return
	_prune_invalid_enemy_adapters()
	_manager.tick(delta)
	if _skill_runtime != null:
		_skill_runtime.tick(delta)


func set_enabled(value: bool) -> void:
	if not _configured or _battle_ended or _enabled == value:
		return
	_enabled = value
	if not _enabled:
		if _manager.get_state() == HeroCardManager.State.DEPLOYING:
			_manager.cancel_pending()
		_engagement_coordinator.clear_hero(EngagementCoordinator.END_MANUAL_CLEAR)
		_visual_binder.clear_runtime_effects()
		return
	_restore_deployed_hero_to_coordinator()


func is_enabled() -> bool:
	return _enabled and not _battle_ended


func end_battle(result: StringName) -> void:
	if not _configured or _battle_ended:
		return
	_battle_ended = true
	_battle_result = result
	_enabled = false
	if _manager.get_state() == HeroCardManager.State.DEPLOYING:
		_manager.cancel_pending()
	if result in TemporaryStatModifier.SUPPORTED_CLEAR_REASONS:
		_manager.clear_active_hero_temporary_modifier(result)
	_engagement_coordinator.clear_hero(EngagementCoordinator.END_MANUAL_CLEAR)
	_visual_binder.clear_runtime_effects()
	_clear_enemy_registry()


func get_manager_state() -> HeroCardManager.State:
	return _manager.get_state() if _manager != null else HeroCardManager.State.READY


func get_manager_state_name() -> StringName:
	return _manager.get_state_name() if _manager != null else &"ready"


func get_hero_hp() -> int:
	var hero: HeroCardGrayboxActor = _manager.get_hero() if _manager != null else null
	return hero.get_hp() if hero != null else 0


func get_cooldown_remaining() -> float:
	return _manager.get_cooldown_remaining() if _manager != null else 0.0


func get_current_deploy_cost() -> int:
	return _manager.get_current_deploy_cost() if _manager != null else 0


func get_deploy_temporary_modifier_state() -> TemporaryModifierRuntime.EffectState:
	var hero: HeroCardGrayboxActor = _manager.get_hero() if _manager != null else null
	return hero.get_deploy_modifier_state() if hero != null else TemporaryModifierRuntime.EffectState.NONE


func get_deploy_temporary_modifier_remaining_seconds() -> float:
	var hero: HeroCardGrayboxActor = _manager.get_hero() if _manager != null else null
	return hero.get_deploy_modifier_remaining_seconds() if hero != null else 0.0


func get_runtime_profile() -> HeroCardProfile:
	if _run_snapshot != null and _run_snapshot.is_valid():
		return _run_snapshot.get_runtime_profile()
	if _manager != null and _manager.profile != null:
		return _manager.profile
	return runtime_profile_override if runtime_profile_override != null else HERO_PROFILE


func get_run_snapshot() -> HeroRunSnapshot:
	return _run_snapshot


func get_multi_roster_rejection_reason() -> StringName:
	return _multi_roster_rejection_reason


func get_run_display_name() -> String:
	return _run_snapshot.get_display_name() if _run_snapshot != null and _run_snapshot.is_valid() else "巨噬细胞射手"


func is_engaged() -> bool:
	return get_engaged_enemy() != null


func is_targeting() -> bool:
	return get_bound_enemy() != null


func get_bound_enemy() -> Node2D:
	return _engagement_coordinator.get_bound_enemy_node() if _engagement_coordinator != null else null


func get_engaged_enemy() -> Node2D:
	return _engagement_coordinator.get_engaged_enemy_node() if _engagement_coordinator != null else null


func get_registered_enemy_count() -> int:
	_prune_invalid_enemy_adapters()
	return _enemy_adapters_by_id.size()


func get_enemy_adapter(enemy: Node2D) -> HeroCardEnemyAdapter:
	if enemy == null:
		return null
	return _enemy_adapters_by_id.get(enemy.get_instance_id()) as HeroCardEnemyAdapter


func get_manager() -> HeroCardManager:
	return _manager


func get_global_status_target_id() -> StringName:
	return _manager.get_global_status_target_id() if _manager != null else &""


func get_engagement_coordinator() -> EngagementCoordinator:
	return _engagement_coordinator


func get_visual_binder() -> HeroCardShooterVisualBinder:
	return _visual_binder


func get_active_hero() -> HeroCardGrayboxActor:
	return _manager.get_hero() if _manager != null else null


func get_registered_enemy_adapters() -> Array[HeroCardEnemyAdapter]:
	_prune_invalid_enemy_adapters()
	var adapters: Array[HeroCardEnemyAdapter] = []
	for value: Variant in _enemy_adapters_by_id.values():
		var adapter: HeroCardEnemyAdapter = value as HeroCardEnemyAdapter
		if adapter != null:
			adapters.append(adapter)
	return adapters


func get_skill_runtime() -> HeroSkillRuntimeController:
	return _skill_runtime


func get_battle_result() -> StringName:
	return _battle_result


func _ensure_runtime_nodes() -> void:
	if _engagement_coordinator != null:
		return
	_engagement_coordinator = EngagementCoordinator.new()
	_engagement_coordinator.name = "EngagementCoordinator"
	add_child(_engagement_coordinator)
	_manager = HeroCardManager.new()
	_manager.name = "HeroCardManager"
	add_child(_manager)
	_visual_binder = HeroCardShooterVisualBinder.new()
	_visual_binder.name = "HeroCardShooterVisualBinder"
	add_child(_visual_binder)
	_skill_runtime = HeroSkillRuntimeController.new()
	_skill_runtime.name = "HeroSkillRuntimeController"
	add_child(_skill_runtime)
	_mechanism_parent = Node2D.new()
	_mechanism_parent.name = "HeroMechanismActors"
	_mechanism_parent.z_as_relative = false
	_mechanism_parent.z_index = 45
	add_child(_mechanism_parent)
	_visual_parent = Node2D.new()
	_visual_parent.name = "HeroShooterVisuals"
	_visual_parent.z_as_relative = false
	_visual_parent.z_index = 45
	add_child(_visual_parent)


func _can_tick_runtime() -> bool:
	return _configured and _enabled and not _battle_ended and _manager != null


func _restore_deployed_hero_to_coordinator() -> void:
	if not _has_deploy_anchor or _manager.get_state() != HeroCardManager.State.DEPLOYED:
		return
	var hero: HeroCardGrayboxActor = _manager.get_hero()
	if hero != null:
		_engagement_coordinator.set_deployed_hero(hero, _last_deploy_anchor, _last_deploy_progress)


func _prune_invalid_enemy_adapters() -> void:
	for key: Variant in _enemy_adapters_by_id.keys():
		var adapter: HeroCardEnemyAdapter = _enemy_adapters_by_id.get(key) as HeroCardEnemyAdapter
		if adapter == null or adapter.get_enemy() == null or adapter.get_path_follow() == null:
			if adapter != null:
				_engagement_coordinator.unregister_enemy(adapter)
			_enemy_adapters_by_id.erase(key)


func _clear_enemy_registry() -> void:
	for value: Variant in _enemy_adapters_by_id.values():
		var adapter: HeroCardEnemyAdapter = value as HeroCardEnemyAdapter
		if adapter != null:
			_engagement_coordinator.unregister_enemy(adapter)
	_enemy_adapters_by_id.clear()


func _erase_adapter_reference(adapter: HeroCardEnemyAdapter) -> void:
	for key: Variant in _enemy_adapters_by_id.keys():
		if _enemy_adapters_by_id.get(key) == adapter:
			_enemy_adapters_by_id.erase(key)
			return


func _on_enemy_tree_exiting(enemy_id: int) -> void:
	var adapter: HeroCardEnemyAdapter = _enemy_adapters_by_id.get(enemy_id) as HeroCardEnemyAdapter
	if adapter != null:
		_engagement_coordinator.unregister_enemy(adapter)
	_enemy_adapters_by_id.erase(enemy_id)


func _exit_tree() -> void:
	if _engagement_coordinator != null:
		_engagement_coordinator.clear_hero(EngagementCoordinator.END_MANUAL_CLEAR)
		_clear_enemy_registry()

