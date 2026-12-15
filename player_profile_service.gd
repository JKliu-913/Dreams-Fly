extends Node

signal profile_loaded(profile_revision: int)
signal profile_operation_completed(result: Dictionary)
signal profile_changed(snapshot: Dictionary)

const DEFAULT_CATALOG: TowerMetaCatalog = preload("res://tower_meta_catalog.tres")
const DEFAULT_HERO_CATALOG: HeroSystemCatalog = preload("res://hero_system_catalog.tres")
const DEFAULT_ROGUE_STATUS_CATALOG: RogueStatusCatalog = preload("res://rogue_status_catalog.tres")
## This seed belongs only to the explicit in-memory workflow-test profile
## factory. It is neither a PlayerProfile schema default nor a balance value.
const WORKFLOW_TEST_FRAGMENT_SEED: int = 30

var _catalog: TowerMetaCatalog
var _hero_catalog: HeroSystemCatalog
var _rogue_status_catalog: RogueStatusCatalog
var _repository: ProfileRepository
var _profile: PlayerProfile


func _ready() -> void:
	if not configure_repository(InMemoryProfileRepository.new(_create_workflow_test_profile_seed()), DEFAULT_CATALOG, DEFAULT_HERO_CATALOG, DEFAULT_ROGUE_STATUS_CATALOG):
		push_error("PlayerProfileService could not initialize its workflow-test profile.")


func configure_repository(
	repository: ProfileRepository,
	catalog: TowerMetaCatalog = DEFAULT_CATALOG,
	hero_catalog: HeroSystemCatalog = DEFAULT_HERO_CATALOG,
	rogue_status_catalog: RogueStatusCatalog = DEFAULT_ROGUE_STATUS_CATALOG,
) -> bool:
	if repository == null or catalog == null or not catalog.is_valid() or hero_catalog == null or not hero_catalog.is_valid() or rogue_status_catalog == null or not rogue_status_catalog.is_valid():
		return false
	_catalog = catalog
	_hero_catalog = hero_catalog
	_rogue_status_catalog = rogue_status_catalog
	_repository = repository
	_profile = _repository.read_profile()
	if _profile == null or not _profile.has_valid_shape():
		return false
	_initialize_missing_tower_states(_profile)
	_initialize_missing_hero_states(_profile)
	if not RogueStatusProfileRules.initialize_missing(_profile, _rogue_status_catalog):
		return false
	profile_loaded.emit(_profile.profile_revision)
	profile_changed.emit(get_profile_snapshot())
	return true


func get_catalog() -> TowerMetaCatalog:
	return _catalog


func get_hero_catalog() -> HeroSystemCatalog:
	return _hero_catalog


func get_rogue_status_catalog() -> RogueStatusCatalog:
	return _rogue_status_catalog


func get_profile_snapshot() -> Dictionary:
	if _profile == null:
		return {}
	return {
		"schema_version": _profile.schema_version,
		"profile_revision": _profile.profile_revision,
		"star_balance": _profile.star_balance,
		"universal_fragment_balance": _profile.universal_fragment_balance,
		"tower_states": _profile.tower_states.duplicate(true),
		"hero_states": _profile.hero_states.duplicate(true),
		"squad_hero_ids": _profile.squad_hero_ids.duplicate(),
		"core_level": _profile.core_level,
		"status_data_version": _profile.status_data_version,
		"status_states": _profile.status_states.duplicate(true),
		"active_status_pool_ids": _profile.active_status_pool_ids.duplicate(),
	}


func get_tower_state(family_id: StringName) -> Dictionary:
	if _profile == null:
		return {}
	return (_profile.tower_states.get(family_id, {}) as Dictionary).duplicate(true)


func get_hero_state(hero_id: StringName) -> Dictionary:
	if _profile == null:
		return {}
	return (_profile.hero_states.get(hero_id, {}) as Dictionary).duplicate(true)


func get_squad_hero_ids() -> Array[StringName]:
	return _profile.squad_hero_ids.duplicate() if _profile != null else []


func get_core_level() -> int:
	return _profile.core_level if _profile != null else 0


func get_status_state(status_id: StringName) -> Dictionary:
	if _profile == null:
		return {}
	return (_profile.status_states.get(status_id, {}) as Dictionary).duplicate(true)


func get_active_status_pool_ids() -> Array[StringName]:
	return _profile.active_status_pool_ids.duplicate() if _profile != null else []


func get_unlocked_families() -> Array[TowerMetaFamilyDefinition]:
	var result: Array[TowerMetaFamilyDefinition] = []
	if _catalog == null or _profile == null:
		return result
	for family: TowerMetaFamilyDefinition in _catalog.families:
		if bool((_profile.tower_states.get(family.tower_family_id, {}) as Dictionary).get("unlocked", false)):
			result.append(family)
	return result


func request_unlock(family_id: StringName, expected_profile_revision: int) -> ProfileOperationResult:
	var operation: StringName = &"tower_unlock"
	if not _matches_profile_revision(expected_profile_revision):
		return _failure(operation, &"stale_profile_revision", family_id)
	var family: TowerMetaFamilyDefinition = _catalog.get_family(family_id) if _catalog != null else null
	if family == null:
		return _failure(operation, &"unknown_family", family_id)
	var state: Dictionary = _profile.tower_states.get(family_id, {}) as Dictionary
	if bool(state.get("unlocked", false)):
		return _failure(operation, &"already_unlocked", family_id)
	if family.unlock_type != "FRAGMENT":
		return _failure(operation, &"not_fragment_unlock", family_id)
	if _profile.universal_fragment_balance < family.fragment_cost:
		return _failure(operation, &"insufficient_fragments", family_id)
	var candidate: PlayerProfile = _profile.clone_profile()
	candidate.universal_fragment_balance -= family.fragment_cost
	var candidate_state: Dictionary = candidate.tower_states[family_id] as Dictionary
	candidate_state["unlocked"] = true
	candidate.tower_states[family_id] = candidate_state
	return _commit(operation, family_id, candidate, 0, -family.fragment_cost)


func request_meta_upgrade(family_id: StringName, expected_profile_revision: int) -> ProfileOperationResult:
	var operation: StringName = &"tower_meta_upgrade"
	if not _matches_profile_revision(expected_profile_revision):
		return _failure(operation, &"stale_profile_revision", family_id)
	var family: TowerMetaFamilyDefinition = _catalog.get_family(family_id) if _catalog != null else null
	if family == null:
		return _failure(operation, &"unknown_family", family_id)
	var state: Dictionary = _profile.tower_states.get(family_id, {}) as Dictionary
	if not bool(state.get("unlocked", false)):
		return _failure(operation, &"locked", family_id)
	var form_id: StringName = state.get("current_form_id", family.base_form_id) as StringName
	var form: TowerMetaFormDefinition = family.get_form(form_id)
	var levels: Dictionary = state.get("meta_levels", {}) as Dictionary
	var current_level: int = int(levels.get(form_id, 1))
	if form == null or current_level >= form.levels.size():
		return _failure(operation, &"max_level", family_id)
	var cost: int = form.levels[current_level].star_cost
	if _profile.star_balance < cost:
		return _failure(operation, &"insufficient_stars", family_id)
	var candidate: PlayerProfile = _profile.clone_profile()
	var candidate_state: Dictionary = candidate.tower_states[family_id] as Dictionary
	var candidate_levels: Dictionary = (candidate_state.get("meta_levels", {}) as Dictionary).duplicate(true)
	candidate_levels[form_id] = current_level + 1
	candidate_state["meta_levels"] = candidate_levels
	candidate.tower_states[family_id] = candidate_state
	candidate.star_balance -= cost
	return _commit(operation, family_id, candidate, -cost, 0)


func request_promotion(family_id: StringName, target_form_id: StringName, expected_profile_revision: int) -> ProfileOperationResult:
	var operation: StringName = &"tower_promotion"
	if not _matches_profile_revision(expected_profile_revision):
		return _failure(operation, &"stale_profile_revision", family_id)
	var family: TowerMetaFamilyDefinition = _catalog.get_family(family_id) if _catalog != null else null
	if family == null:
		return _failure(operation, &"unknown_family", family_id)
	var state: Dictionary = _profile.tower_states.get(family_id, {}) as Dictionary
	var current_form_id: StringName = state.get("current_form_id", family.base_form_id) as StringName
	var levels: Dictionary = state.get("meta_levels", {}) as Dictionary
	var target_form: TowerMetaFormDefinition = family.get_form(target_form_id)
	if not bool(state.get("unlocked", false)) or current_form_id != family.base_form_id:
		return _failure(operation, &"promotion_unavailable", family_id)
	if int(levels.get(family.base_form_id, 1)) < family.promotion_unlock_level:
		return _failure(operation, &"promotion_level_locked", family_id)
	if target_form == null or not target_form.promotion_target:
		return _failure(operation, &"invalid_promotion_target", family_id)
	var base_form: TowerMetaFormDefinition = family.get_form(family.base_form_id)
	if not _has_configured_promotion_unlock(base_form, int(levels.get(family.base_form_id, 1)), target_form_id):
		return _failure(operation, &"promotion_not_unlocked_by_level_data", family_id)
	if _profile.star_balance < family.promotion_cost:
		return _failure(operation, &"insufficient_stars", family_id)
	var candidate: PlayerProfile = _profile.clone_profile()
	var candidate_state: Dictionary = candidate.tower_states[family_id] as Dictionary
	candidate_state["current_form_id"] = target_form_id
	candidate.tower_states[family_id] = candidate_state
	candidate.star_balance -= family.promotion_cost
	return _commit(operation, family_id, candidate, -family.promotion_cost, 0)


func request_promotion_reset(family_id: StringName, expected_profile_revision: int) -> ProfileOperationResult:
	var operation: StringName = &"tower_promotion_reset"
	if not _matches_profile_revision(expected_profile_revision):
		return _failure(operation, &"stale_profile_revision", family_id)
	var family: TowerMetaFamilyDefinition = _catalog.get_family(family_id) if _catalog != null else null
	if family == null:
		return _failure(operation, &"unknown_family", family_id)
	var state: Dictionary = _profile.tower_states.get(family_id, {}) as Dictionary
	if state.get("current_form_id", family.base_form_id) == family.base_form_id:
		return _failure(operation, &"not_promoted", family_id)
	if _profile.star_balance < family.promotion_reset_cost:
		return _failure(operation, &"insufficient_stars", family_id)
	var candidate: PlayerProfile = _profile.clone_profile()
	var candidate_state: Dictionary = candidate.tower_states[family_id] as Dictionary
	candidate_state["current_form_id"] = family.base_form_id
	candidate.tower_states[family_id] = candidate_state
	candidate.star_balance -= family.promotion_reset_cost
	return _commit(operation, family_id, candidate, -family.promotion_reset_cost, 0)


func request_hero_activation(hero_id: StringName, expected_profile_revision: int) -> HeroProfileOperationResult:
	var operation: StringName = &"hero_activate"
	if not _matches_profile_revision(expected_profile_revision):
		return _hero_failure(operation, &"stale_profile_revision", hero_id)
	var hero: HeroDefinition = _hero_catalog.get_hero(hero_id) if _hero_catalog != null else null
	if hero == null:
		return _hero_failure(operation, &"unknown_hero_id", hero_id)
	var state: Dictionary = get_hero_state(hero_id)
	if bool(state.get("activated", false)):
		return _hero_failure(operation, &"already_activated", hero_id)
	var exclusive_available: int = int(state.get("exclusive_fragments", 0))
	var deficit: int = maxi(hero.activation.exclusive_fragment_cost - exclusive_available, 0)
	if _profile.universal_fragment_balance < deficit:
		return _hero_failure(operation, &"insufficient_universal_fragments", hero_id)
	var candidate: PlayerProfile = _profile.clone_profile()
	var candidate_state: Dictionary = candidate.hero_states[hero_id] as Dictionary
	candidate_state["activated"] = true
	candidate_state["exclusive_fragments"] = maxi(exclusive_available - hero.activation.exclusive_fragment_cost, 0)
	candidate.hero_states[hero_id] = candidate_state
	candidate.universal_fragment_balance -= deficit
	return _commit_hero(operation, hero_id, candidate, 0, -deficit, candidate_state["exclusive_fragments"] - exclusive_available)


func request_hero_upgrade(hero_id: StringName, expected_profile_revision: int) -> HeroProfileOperationResult:
	var operation: StringName = &"hero_star_upgrade"
	if not _matches_profile_revision(expected_profile_revision):
		return _hero_failure(operation, &"stale_profile_revision", hero_id)
	var hero: HeroDefinition = _hero_catalog.get_hero(hero_id) if _hero_catalog != null else null
	var state: Dictionary = get_hero_state(hero_id)
	if hero == null:
		return _hero_failure(operation, &"unknown_hero_id", hero_id)
	if not bool(state.get("activated", false)):
		return _hero_failure(operation, &"hero_locked", hero_id)
	var current_level: int = int(state.get("level", 1))
	var next_level: HeroLevelDefinition = hero.get_level_definition(current_level + 1)
	if next_level == null:
		return _hero_failure(operation, &"max_level", hero_id)
	if _profile.star_balance < next_level.star_cost:
		return _hero_failure(operation, &"insufficient_stars", hero_id)
	var candidate: PlayerProfile = _profile.clone_profile()
	var candidate_state: Dictionary = candidate.hero_states[hero_id] as Dictionary
	candidate_state["level"] = current_level + 1
	candidate.hero_states[hero_id] = candidate_state
	candidate.star_balance -= next_level.star_cost
	return _commit_hero(operation, hero_id, candidate, -next_level.star_cost)


func request_hero_squad(squad_ids: Array[StringName], expected_profile_revision: int) -> HeroProfileOperationResult:
	var operation: StringName = &"hero_squad_set"
	if not _matches_profile_revision(expected_profile_revision):
		return _hero_failure(operation, &"stale_profile_revision", &"")
	if squad_ids.size() > _hero_catalog.squad_capacity:
		return _hero_failure(operation, &"squad_capacity_exceeded", &"")
	var seen: Dictionary[StringName, bool] = {}
	for hero_id: StringName in squad_ids:
		var hero: HeroDefinition = _hero_catalog.get_hero(hero_id)
		if hero == null:
			return _hero_failure(operation, &"unknown_hero_id", hero_id)
		if seen.has(hero_id):
			return _hero_failure(operation, &"duplicate_hero_id", hero_id)
		if not bool(get_hero_state(hero_id).get("activated", false)):
			return _hero_failure(operation, &"hero_locked", hero_id)
		seen[hero_id] = true
	var candidate: PlayerProfile = _profile.clone_profile()
	candidate.squad_hero_ids = squad_ids.duplicate()
	return _commit_hero(operation, &"", candidate)


func request_status_unlock(status_id: StringName, expected_profile_revision: int) -> RogueStatusOperationResult:
	var operation: StringName = &"rogue_status_unlock"
	if not _matches_profile_revision(expected_profile_revision):
		return _rogue_status_failure(operation, &"stale_profile_revision", status_id)
	var validation_reason: StringName = RogueStatusProfileRules.validate_unlock(_profile, _rogue_status_catalog, status_id)
	if validation_reason != RogueStatusProfileRules.OK:
		return _rogue_status_failure(operation, validation_reason, status_id)
	var candidate: PlayerProfile = RogueStatusProfileRules.build_unlock_candidate(_profile, status_id)
	if candidate == null:
		return _rogue_status_failure(operation, &"candidate_build_failed", status_id)
	return _commit_rogue_status(operation, status_id, candidate)


func request_status_rank_upgrade(status_id: StringName, expected_profile_revision: int) -> RogueStatusOperationResult:
	var operation: StringName = &"rogue_status_rank_upgrade"
	if not _matches_profile_revision(expected_profile_revision):
		return _rogue_status_failure(operation, &"stale_profile_revision", status_id)
	var validation_reason: StringName = RogueStatusProfileRules.validate_rank_upgrade(_profile, _rogue_status_catalog, status_id)
	if validation_reason != RogueStatusProfileRules.OK:
		return _rogue_status_failure(operation, validation_reason, status_id)
	var balance_before: int = _profile.star_balance
	var candidate: PlayerProfile = RogueStatusProfileRules.build_rank_upgrade_candidate(_profile, _rogue_status_catalog, status_id)
	if candidate == null:
		return _rogue_status_failure(operation, &"candidate_build_failed", status_id)
	return _commit_rogue_status(operation, status_id, candidate, candidate.star_balance - balance_before)


func request_active_status_pool(status_ids: Array[StringName], expected_profile_revision: int) -> RogueStatusOperationResult:
	var operation: StringName = &"rogue_status_pool_set"
	if not _matches_profile_revision(expected_profile_revision):
		return _rogue_status_failure(operation, &"stale_profile_revision", &"")
	var validation_reason: StringName = RogueStatusProfileRules.validate_active_pool(_profile, _rogue_status_catalog, status_ids)
	if validation_reason != RogueStatusProfileRules.OK:
		return _rogue_status_failure(operation, validation_reason, &"")
	var candidate: PlayerProfile = RogueStatusProfileRules.build_active_pool_candidate(_profile, status_ids)
	if candidate == null:
		return _rogue_status_failure(operation, &"candidate_build_failed", &"")
	return _commit_rogue_status(operation, &"", candidate)


func create_rogue_status_run_snapshot() -> RogueStatusRunSnapshot:
	if _profile == null or _rogue_status_catalog == null:
		return null
	var entries: Array[Dictionary] = RogueStatusProfileRules.build_snapshot_entries(_profile, _rogue_status_catalog)
	if entries.is_empty():
		return null
	var snapshot: RogueStatusRunSnapshot = RogueStatusRunSnapshot.new(_profile.profile_revision, entries)
	return snapshot if snapshot.is_valid() else null


func request_core_upgrade(expected_profile_revision: int) -> HeroProfileOperationResult:
	var operation: StringName = &"core_star_upgrade"
	if not _matches_profile_revision(expected_profile_revision):
		return _hero_failure(operation, &"stale_profile_revision", &"")
	var next_level: CoreLevelDefinition = _hero_catalog.get_core_level(_profile.core_level + 1) if _hero_catalog != null else null
	if next_level == null:
		return _hero_failure(operation, &"max_core_level", &"")
	if _profile.star_balance < next_level.star_cost:
		return _hero_failure(operation, &"insufficient_stars", &"")
	var candidate: PlayerProfile = _profile.clone_profile()
	candidate.core_level += 1
	candidate.star_balance -= next_level.star_cost
	return _commit_hero(operation, &"", candidate, -next_level.star_cost)


func create_run_snapshot() -> Dictionary:
	var families: Array[Dictionary] = []
	for family: TowerMetaFamilyDefinition in get_unlocked_families():
		var state: Dictionary = get_tower_state(family.tower_family_id)
		var form_id: StringName = state.get("current_form_id", family.base_form_id) as StringName
		var form: TowerMetaFormDefinition = family.get_form(form_id)
		var level_definitions: Array[Dictionary] = []
		if form != null:
			for definition: TowerMetaLevelDefinition in form.levels:
				level_definitions.append(definition.to_run_dictionary())
		families.append({
			"tower_family_id": family.tower_family_id,
			"display_name": family.display_name,
			"current_form_id": form_id,
			"meta_level_cap": int((state.get("meta_levels", {}) as Dictionary).get(form_id, 1)),
			"battle_scene": family.battle_scene,
			"battle_profile": family.battle_profile,
			"level_definitions": level_definitions,
		})
	return {"profile_revision": _profile.profile_revision, "families": families}


func create_hero_run_snapshot(run_profile: Ch01RunProfile = null) -> HeroRunSnapshot:
	var default_hero_id: StringName = _profile.squad_hero_ids[0] if _profile != null and not _profile.squad_hero_ids.is_empty() else &""
	return create_hero_run_snapshot_for_squad_member(default_hero_id, run_profile)


func create_hero_run_snapshot_for_squad_member(hero_id: StringName, run_profile: Ch01RunProfile = null) -> HeroRunSnapshot:
	if _profile == null or _hero_catalog == null or _profile.squad_hero_ids.is_empty():
		return null
	var effective_run_profile: Ch01RunProfile = run_profile if run_profile != null else load("res://ch01_run_profile.tres") as Ch01RunProfile
	if effective_run_profile == null or not effective_run_profile.is_valid():
		return null
	if hero_id.is_empty() or not _profile.squad_hero_ids.has(hero_id):
		return null
	var hero: HeroDefinition = _hero_catalog.get_hero(hero_id)
	var state: Dictionary = get_hero_state(hero_id)
	var core: CoreLevelDefinition = _hero_catalog.get_core_level(_profile.core_level)
	if hero == null or core == null or not bool(state.get("activated", false)):
		return null
	var snapshot := HeroRunSnapshot.new(
		hero.hero_id,
		hero.display_name,
		_profile.profile_revision,
		int(state.get("level", 1)),
		hero.dispatch_cost,
		hero.runtime_profile,
		hero.skills,
		core.max_hp_bonus,
		effective_run_profile.resolve_core_appearance_reference(),
	)
	return snapshot if snapshot.is_valid() else null


func fail_next_commit_for_test() -> void:
	if _repository is InMemoryProfileRepository:
		(_repository as InMemoryProfileRepository).fail_next_commit_for_test()


func reset_workflow_test_profile() -> bool:
	return configure_repository(InMemoryProfileRepository.new(_create_workflow_test_profile_seed()), _catalog if _catalog != null else DEFAULT_CATALOG, _hero_catalog if _hero_catalog != null else DEFAULT_HERO_CATALOG)


func _create_workflow_test_profile_seed() -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.universal_fragment_balance = WORKFLOW_TEST_FRAGMENT_SEED
	return profile


func _matches_profile_revision(expected_profile_revision: int) -> bool:
	return _profile != null and expected_profile_revision == _profile.profile_revision


func _initialize_missing_tower_states(profile: PlayerProfile) -> void:
	for family: TowerMetaFamilyDefinition in _catalog.families:
		if profile.tower_states.has(family.tower_family_id):
			continue
		var levels: Dictionary = {}
		for form: TowerMetaFormDefinition in family.forms:
			levels[form.form_id] = family.initial_meta_level if form.form_id == family.base_form_id else 1
		profile.tower_states[family.tower_family_id] = {
			"unlocked": family.default_unlocked,
			"current_form_id": family.base_form_id,
			"meta_levels": levels,
		}


func _initialize_missing_hero_states(profile: PlayerProfile) -> void:
	for hero: HeroDefinition in _hero_catalog.heroes:
		if not profile.hero_states.has(hero.hero_id):
			profile.hero_states[hero.hero_id] = {
				"activated": hero.default_activated,
				"level": 1,
				"exclusive_fragments": WORKFLOW_TEST_FRAGMENT_SEED if hero.workflow_test else 0,
			}
	if profile.squad_hero_ids.is_empty():
		for hero: HeroDefinition in _hero_catalog.heroes:
			if hero.default_activated:
				profile.squad_hero_ids = [hero.hero_id]
				break
	if profile.core_level < 1:
		profile.core_level = 1


func _has_configured_promotion_unlock(form: TowerMetaFormDefinition, current_level: int, target_form_id: StringName) -> bool:
	if form == null or current_level < 1:
		return false
	for definition: TowerMetaLevelDefinition in form.levels:
		if definition != null and definition.level <= current_level and definition.promotion_unlocks.has(target_form_id):
			return true
	return false


func _commit(operation_id: StringName, family_id: StringName, candidate: PlayerProfile, star_delta: int, fragment_delta: int) -> ProfileOperationResult:
	var previous_revision: int = _profile.profile_revision
	candidate.profile_revision = previous_revision + 1
	if not _repository.commit_profile(previous_revision, candidate):
		return _failure(operation_id, &"repository_rejected", family_id)
	var committed: PlayerProfile = _repository.read_profile()
	if committed == null or committed.profile_revision != candidate.profile_revision:
		return _failure(operation_id, &"repository_readback_failed", family_id)
	_profile = committed
	var result := ProfileOperationResult.new(true, operation_id, &"ok", family_id, previous_revision, _profile.profile_revision, star_delta, fragment_delta)
	profile_operation_completed.emit(result.as_dictionary())
	profile_changed.emit(get_profile_snapshot())
	return result


func _failure(operation_id: StringName, reason: StringName, family_id: StringName) -> ProfileOperationResult:
	var revision: int = _profile.profile_revision if _profile != null else -1
	var result := ProfileOperationResult.new(false, operation_id, reason, family_id, revision, revision)
	profile_operation_completed.emit(result.as_dictionary())
	return result


func _commit_hero(
	operation_id: StringName,
	hero_id: StringName,
	candidate: PlayerProfile,
	star_delta: int = 0,
	universal_fragment_delta: int = 0,
	exclusive_fragment_delta: int = 0,
) -> HeroProfileOperationResult:
	var previous_revision: int = _profile.profile_revision
	candidate.profile_revision = previous_revision + 1
	if not _repository.commit_profile(previous_revision, candidate):
		return _hero_failure(operation_id, &"repository_rejected", hero_id)
	var committed: PlayerProfile = _repository.read_profile()
	if committed == null or committed.profile_revision != candidate.profile_revision:
		return _hero_failure(operation_id, &"repository_readback_failed", hero_id)
	_profile = committed
	var result := HeroProfileOperationResult.new(
		true,
		operation_id,
		&"ok",
		hero_id,
		previous_revision,
		_profile.profile_revision,
		star_delta,
		universal_fragment_delta,
		exclusive_fragment_delta,
	)
	profile_operation_completed.emit(result.as_dictionary())
	profile_changed.emit(get_profile_snapshot())
	return result


func _hero_failure(operation_id: StringName, reason: StringName, hero_id: StringName) -> HeroProfileOperationResult:
	var revision: int = _profile.profile_revision if _profile != null else -1
	var result := HeroProfileOperationResult.new(false, operation_id, reason, hero_id, revision, revision)
	profile_operation_completed.emit(result.as_dictionary())
	return result


func _commit_rogue_status(
	operation_id: StringName,
	status_id: StringName,
	candidate: PlayerProfile,
	star_delta: int = 0,
) -> RogueStatusOperationResult:
	var previous_revision: int = _profile.profile_revision
	candidate.profile_revision = previous_revision + 1
	if not _repository.commit_profile(previous_revision, candidate):
		return _rogue_status_failure(operation_id, &"repository_rejected", status_id)
	var committed: PlayerProfile = _repository.read_profile()
	if committed == null or committed.profile_revision != candidate.profile_revision:
		return _rogue_status_failure(operation_id, &"repository_readback_failed", status_id)
	_profile = committed
	var result: RogueStatusOperationResult = RogueStatusOperationResult.new(true, operation_id, &"ok", status_id, previous_revision, _profile.profile_revision, star_delta)
	profile_operation_completed.emit(result.as_dictionary())
	profile_changed.emit(get_profile_snapshot())
	return result


func _rogue_status_failure(operation_id: StringName, reason: StringName, status_id: StringName) -> RogueStatusOperationResult:
	var revision: int = _profile.profile_revision if _profile != null else -1
	var result: RogueStatusOperationResult = RogueStatusOperationResult.new(false, operation_id, reason, status_id, revision, revision)
	profile_operation_completed.emit(result.as_dictionary())
	return result

