class_name TowerManager
extends Node2D

const WorldCombatVisualsScript: Script = preload("res://world_combat_visuals.gd")

var _tower_scene: PackedScene
var _tower_profile: Resource
var _towers: Array[Node2D] = []
var _enabled: bool = true
var _debug_ranges_visible: bool = false
var _road_path: Path2D
var _projectiles_root: Node2D
var _impact_vfx_root: Node2D
var _global_status_registry: GlobalStatusRegistry
var _tower_status_target_ids: Dictionary[int, StringName] = {}
var _tower_progressions: Dictionary[int, TowerInstanceProgression] = {}
var _tower_meta_effect_states: Dictionary[int, TowerMetaRuntimeEffectState] = {}
var _next_status_target_serial: int = 0


func configure(tower_scene: PackedScene, tower_profile: Resource, road_path: Path2D = null, projectiles_root: Node2D = null, impact_vfx_root: Node2D = null, global_status_registry: GlobalStatusRegistry = null) -> bool:
	_tower_scene = tower_scene
	_tower_profile = tower_profile
	_road_path = road_path
	_projectiles_root = projectiles_root
	_impact_vfx_root = impact_vfx_root
	_global_status_registry = global_status_registry
	return _tower_scene != null and _tower_profile != null


func set_road_path(path: Path2D) -> void:
	_road_path = path
	_prune_invalid_towers()
	for tower: Node2D in _towers:
		_inject_road_path_if_supported(tower)


func set_world_combat_visual_roots(projectiles_root: Node2D, impact_vfx_root: Node2D) -> void:
	_projectiles_root = projectiles_root
	_impact_vfx_root = impact_vfx_root
	_prune_invalid_towers()
	for tower: Node2D in _towers:
		_inject_world_combat_visual_roots_if_supported(tower)


func create_tower(world_position: Vector2) -> Node2D:
	return _create_tower_with_definition(world_position, _tower_scene, _tower_profile, {})


func create_tower_from_run_entry(world_position: Vector2, run_entry: Dictionary) -> Node2D:
	var tower_scene: PackedScene = run_entry.get("battle_scene") as PackedScene
	var tower_profile: Resource = run_entry.get("battle_profile") as Resource
	return _create_tower_with_definition(world_position, tower_scene, tower_profile, run_entry)


func _create_tower_with_definition(world_position: Vector2, tower_scene: PackedScene, tower_profile: Resource, run_entry: Dictionary) -> Node2D:
	if tower_scene == null or tower_profile == null:
		push_error("TowerManager must be configured before creating towers.")
		return null

	var tower: Node2D = tower_scene.instantiate() as Node2D
	if tower == null or not tower.has_method(&"configure_profile") or not tower.has_method(&"update_combat") or not tower.has_method(&"set_enabled"):
		push_error("TowerManager requires a Node2D tower with the managed combat interface.")
		return null

	tower.name = String(tower_profile.get(&"display_name")).replace(" ", "")
	tower.z_as_relative = false
	tower.z_index = WorldCombatVisualsScript.ACTORS_Z_INDEX
	add_child(tower)
	tower.global_position = world_position
	if not _configure_tower_profile(tower, tower_profile):
		push_error("TowerManager rejected an invalid tower runtime profile.")
		tower.queue_free()
		return null
	tower.set("show_debug_range", _debug_ranges_visible)
	tower.call("set_enabled", _enabled)
	_inject_road_path_if_supported(tower)
	_inject_world_combat_visual_roots_if_supported(tower)
	if not _register_tower_with_global_status_registry(tower):
		tower.queue_free()
		return null
	if not run_entry.is_empty():
		var progression := TowerInstanceProgression.new()
		if not progression.configure(run_entry):
			_unregister_tower_from_global_status_registry(tower.get_instance_id())
			tower.queue_free()
			return null
		_tower_progressions[tower.get_instance_id()] = progression
		tower.set_meta("tower_family_id", progression.tower_family_id)
		tower.set_meta("tower_form_id", progression.tower_form_id)
		tower.set_meta("meta_level_cap", progression.meta_level_cap)
		var effect_state := TowerMetaRuntimeEffectState.new()
		if not effect_state.configure(tower_profile as AntibodyEmissionNodeProfile):
			_tower_progressions.erase(tower.get_instance_id())
			_unregister_tower_from_global_status_registry(tower.get_instance_id())
			tower.queue_free()
			return null
		_tower_meta_effect_states[tower.get_instance_id()] = effect_state
	tower.queue_redraw()
	_towers.append(tower)
	tower.tree_exited.connect(_on_tower_tree_exited.bind(tower.get_instance_id()), CONNECT_ONE_SHOT)
	return tower


func update_combat(delta: float, candidates: Array[Dictionary]) -> int:
	_prune_invalid_towers()
	if not _enabled:
		return 0

	var attack_count: int = 0
	for tower: Node2D in _towers:
		if bool(tower.call("update_combat", delta, candidates)):
			attack_count += 1
	return attack_count


func set_enabled(value: bool) -> void:
	_enabled = value
	_prune_invalid_towers()
	for tower: Node2D in _towers:
		tower.call("set_enabled", value)


func is_enabled() -> bool:
	return _enabled


func stop_combat() -> void:
	set_enabled(false)
	clear_runtime_effects()


func clear_runtime_effects() -> void:
	_prune_invalid_towers()
	for tower: Node2D in _towers:
		if tower.has_method(&"clear_runtime_effects"):
			tower.call("clear_runtime_effects")


func set_debug_ranges_visible(value: bool) -> void:
	_debug_ranges_visible = value
	_prune_invalid_towers()
	for tower: Node2D in _towers:
		tower.set("show_debug_range", value)
		tower.queue_redraw()


func get_towers() -> Array[Node2D]:
	_prune_invalid_towers()
	return _towers.duplicate()


func get_occupied_footprints() -> Array[Dictionary]:
	_prune_invalid_towers()
	var footprints: Array[Dictionary] = []
	for tower: Node2D in _towers:
		footprints.append({
			"position": tower.global_position,
			"radius": _tower_footprint_radius(tower),
			"footprint_shape": _tower_footprint_shape(tower),
		})
	return footprints


func remove_tower(tower: Node2D) -> bool:
	_prune_invalid_towers()
	if tower == null or not _towers.has(tower):
		return false
	_towers.erase(tower)
	_tower_progressions.erase(tower.get_instance_id())
	_tower_meta_effect_states.erase(tower.get_instance_id())
	_unregister_tower_from_global_status_registry(tower.get_instance_id())
	tower.queue_free()
	return true


func get_tower_progression(tower: Node2D) -> TowerInstanceProgression:
	if tower == null:
		return null
	return _tower_progressions.get(tower.get_instance_id()) as TowerInstanceProgression


func get_tower_meta_effect_snapshot(tower: Node2D) -> Dictionary:
	if tower == null:
		return {}
	var state: TowerMetaRuntimeEffectState = _tower_meta_effect_states.get(tower.get_instance_id()) as TowerMetaRuntimeEffectState
	return state.to_snapshot() if state != null else {}


func get_tower_meta_effect_state(tower: Node2D) -> Dictionary:
	if tower == null:
		return {}
	var state: TowerMetaRuntimeEffectState = _tower_meta_effect_states.get(tower.get_instance_id()) as TowerMetaRuntimeEffectState
	if state == null:
		return {}
	return {
		"applied_effect_ids": state.applied_effect_ids.duplicate(),
		"unlocked_skill_ids": state.unlocked_skill_ids.duplicate(),
		"attack_behavior_ids": state.attack_behavior_ids.duplicate(),
		"status_effect_ids": state.status_effect_ids.duplicate(),
	}


func apply_tower_meta_effects(tower: Node2D, effects: Array[Dictionary], base_profile_override: AntibodyEmissionNodeProfile = null) -> bool:
	_prune_invalid_towers()
	if tower == null or not _towers.has(tower):
		return false
	var current_state: TowerMetaRuntimeEffectState = _tower_meta_effect_states.get(tower.get_instance_id()) as TowerMetaRuntimeEffectState
	if current_state == null:
		return false
	var candidate_state: TowerMetaRuntimeEffectState = current_state.clone_state()
	if not candidate_state.apply_effects(effects, base_profile_override):
		return false
	var candidate_profile: AntibodyEmissionNodeProfile = candidate_state.build_runtime_profile(tower.get_instance_id())
	if candidate_profile == null or not apply_tower_profile_and_sync_global_status(tower, candidate_profile):
		return false
	_tower_meta_effect_states[tower.get_instance_id()] = candidate_state
	return true


func restore_tower_meta_effect_snapshot(tower: Node2D, snapshot: Dictionary, profile: AntibodyEmissionNodeProfile) -> bool:
	if tower == null or snapshot.is_empty() or profile == null:
		return false
	var state := TowerMetaRuntimeEffectState.new()
	if not state.restore_snapshot(snapshot) or not apply_tower_profile_and_sync_global_status(tower, profile):
		return false
	_tower_meta_effect_states[tower.get_instance_id()] = state
	return true


func apply_tower_profile_and_sync_global_status(tower: Node2D, profile: AntibodyEmissionNodeProfile) -> bool:
	_prune_invalid_towers()
	if tower == null or profile == null or not profile.is_valid() or not _towers.has(tower) or not tower.has_method(&"configure_profile"):
		return false
	var previous_profile: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile
	if previous_profile == null or not previous_profile.is_valid():
		return false
	var target_id: StringName = get_global_status_target_id(tower)
	if _global_status_registry != null and (target_id.is_empty() or not _global_status_registry.has_registered_target(target_id)):
		return false
	if not _configure_managed_tower_profile(tower, profile):
		return false
	if _global_status_registry != null and not _replace_registered_target_stat_block(target_id, profile.shared_stat_block):
		if not _configure_managed_tower_profile(tower, previous_profile):
			push_error("TowerManager failed to rollback a tower profile after registry synchronization failed.")
		return false
	return true


func _configure_tower_profile(tower: Node2D, profile: Resource) -> bool:
	if tower == null or profile == null or not tower.has_method(&"configure_profile"):
		return false
	if profile is AntibodyEmissionNodeProfile:
		return _configure_managed_tower_profile(tower, profile as AntibodyEmissionNodeProfile)
	var configure_result: Variant = tower.call("configure_profile", profile)
	if configure_result is bool:
		return bool(configure_result)
	return tower.get("runtime_profile") == profile


func _configure_managed_tower_profile(tower: Node2D, profile: AntibodyEmissionNodeProfile) -> bool:
	return tower != null and profile != null and bool(tower.call("configure_profile", profile))


func _replace_registered_target_stat_block(target_id: StringName, stat_block: UnitStatBlock) -> bool:
	return _global_status_registry != null and _global_status_registry.replace_target_stat_block(target_id, stat_block)


func _prune_invalid_towers() -> void:
	var active_towers: Array[Node2D] = []
	for tower: Node2D in _towers:
		if tower != null and is_instance_valid(tower) and not tower.is_queued_for_deletion() and tower.is_inside_tree():
			active_towers.append(tower)
	_towers = active_towers


func _exit_tree() -> void:
	for tower_instance_id: int in _tower_status_target_ids.keys():
		_unregister_tower_from_global_status_registry(tower_instance_id)
	_towers.clear()
	_tower_progressions.clear()
	_tower_meta_effect_states.clear()


func _tower_footprint_radius(tower: Node2D) -> float:
	if tower.has_method(&"get_footprint_radius"):
		return float(tower.call("get_footprint_radius"))
	var profile: Resource = tower.get("runtime_profile") as Resource
	return float(profile.get(&"footprint_radius_px")) if profile != null else 0.0


func _tower_footprint_shape(tower: Node2D) -> Dictionary:
	if tower.has_method(&"get_footprint_shape"):
		return tower.call("get_footprint_shape") as Dictionary
	return TowerPlacementValidator.make_circle_shape(_tower_footprint_radius(tower))


func _inject_road_path_if_supported(tower: Node2D) -> void:
	if _road_path != null and is_instance_valid(_road_path) and tower.has_method(&"set_road_idle_patrol_path"):
		tower.call("set_road_idle_patrol_path", _road_path)


func _inject_world_combat_visual_roots_if_supported(tower: Node2D) -> void:
	if (
		_projectiles_root != null
		and _impact_vfx_root != null
		and is_instance_valid(_projectiles_root)
		and is_instance_valid(_impact_vfx_root)
		and tower.has_method(&"set_world_combat_visual_roots")
	):
		tower.call("set_world_combat_visual_roots", _projectiles_root, _impact_vfx_root)


func get_global_status_target_id(tower: Node2D) -> StringName:
	if tower == null:
		return &""
	return _tower_status_target_ids.get(tower.get_instance_id(), &"") as StringName


func _register_tower_with_global_status_registry(tower: Node2D) -> bool:
	if _global_status_registry == null:
		return true
	var profile: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile if tower != null else null
	if tower == null or profile == null or not profile.is_valid() or profile.shared_stat_block == null:
		push_error("TowerManager requires a valid tower shared-stat block for registry registration.")
		return false
	var target_id: StringName = StringName("ch01_tower_%d" % _next_status_target_serial)
	_next_status_target_serial += 1
	if not _global_status_registry.register_target(target_id, StatusEffectProfile.TARGET_CATEGORY_TOWER, profile.shared_stat_block):
		push_error("TowerManager could not register tower shared-stat owner.")
		return false
	_tower_status_target_ids[tower.get_instance_id()] = target_id
	if tower.has_method(&"set_global_status_runtime_context") and not bool(tower.call("set_global_status_runtime_context", _global_status_registry, target_id)):
		_unregister_tower_from_global_status_registry(tower.get_instance_id())
		push_error("TowerManager could not inject the tower global-status runtime context.")
		return false
	return true


func _unregister_tower_from_global_status_registry(tower_instance_id: int) -> void:
	var target_id: StringName = _tower_status_target_ids.get(tower_instance_id, &"") as StringName
	for tower: Node2D in _towers:
		if tower != null and is_instance_valid(tower) and tower.get_instance_id() == tower_instance_id and tower.has_method(&"set_global_status_runtime_context"):
			tower.call("set_global_status_runtime_context", null, &"")
			break
	if _global_status_registry != null and not target_id.is_empty():
		_global_status_registry.unregister_target(target_id)
	_tower_status_target_ids.erase(tower_instance_id)


func _on_tower_tree_exited(tower_instance_id: int) -> void:
	_tower_progressions.erase(tower_instance_id)
	_tower_meta_effect_states.erase(tower_instance_id)
	_unregister_tower_from_global_status_registry(tower_instance_id)
	_prune_invalid_towers()

