class_name RogueStatusProfileRules
extends RefCounted

const STATUS_DATA_VERSION: int = 1
const MIN_ACTIVE_STATUS_POOL_SIZE: int = 3
const MAX_ACTIVE_STATUS_POOL_SIZE: int = 8
const OK: StringName = &"ok"


static func initialize_missing(profile: PlayerProfile, catalog: RogueStatusCatalog) -> bool:
	if profile == null or catalog == null or not catalog.is_valid():
		return false
	if profile.status_data_version != STATUS_DATA_VERSION:
		return false
	for definition: RogueStatusDefinition in catalog.definitions:
		if definition == null:
			return false
		if not profile.status_states.has(definition.status_id):
			profile.status_states[definition.status_id] = {
				"activated": definition.workflow_default_activated,
				"rank": 1,
			}
	if profile.active_status_pool_ids.is_empty():
		for definition: RogueStatusDefinition in catalog.definitions:
			if definition != null and definition.workflow_default_activated:
				profile.active_status_pool_ids.append(definition.status_id)
	return has_valid_profile_status_data(profile, catalog)


static func has_valid_profile_status_data(profile: PlayerProfile, catalog: RogueStatusCatalog) -> bool:
	if profile == null or catalog == null or not catalog.is_valid() or profile.status_data_version != STATUS_DATA_VERSION:
		return false
	for raw_status_id: Variant in profile.status_states:
		var status_id: StringName = raw_status_id as StringName
		var definition: RogueStatusDefinition = catalog.get_definition(status_id)
		var state: Dictionary = profile.status_states.get(status_id, {}) as Dictionary
		if (
			status_id.is_empty()
			or definition == null
			or not state.has("activated")
			or not state.has("rank")
			or not (state.get("activated") is bool)
			or int(state.get("rank", 0)) < 1
			or int(state.get("rank", 0)) > definition.max_rank
		):
			return false
	for definition: RogueStatusDefinition in catalog.definitions:
		if definition == null or not profile.status_states.has(definition.status_id):
			return false
	return _is_valid_pool(profile, catalog, profile.active_status_pool_ids)


static func validate_unlock(profile: PlayerProfile, catalog: RogueStatusCatalog, status_id: StringName) -> StringName:
	if not has_valid_profile_status_data(profile, catalog):
		return &"invalid_status_data"
	var definition: RogueStatusDefinition = catalog.get_definition(status_id)
	if definition == null:
		return &"unknown_status_id"
	if bool((profile.status_states.get(status_id, {}) as Dictionary).get("activated", false)):
		return &"already_unlocked"
	return OK


static func build_unlock_candidate(profile: PlayerProfile, status_id: StringName) -> PlayerProfile:
	var candidate: PlayerProfile = profile.clone_profile()
	var state: Dictionary = candidate.status_states.get(status_id, {}) as Dictionary
	state["activated"] = true
	state["rank"] = 1
	candidate.status_states[status_id] = state
	return candidate


static func validate_rank_upgrade(profile: PlayerProfile, catalog: RogueStatusCatalog, status_id: StringName) -> StringName:
	if not has_valid_profile_status_data(profile, catalog):
		return &"invalid_status_data"
	var definition: RogueStatusDefinition = catalog.get_definition(status_id)
	if definition == null:
		return &"unknown_status_id"
	var state: Dictionary = profile.status_states.get(status_id, {}) as Dictionary
	if not bool(state.get("activated", false)):
		return &"locked"
	var current_rank: int = int(state.get("rank", 0))
	var cost: int = definition.get_rank_upgrade_cost(current_rank)
	if cost < 0:
		return &"max_rank"
	if profile.star_balance < cost:
		return &"insufficient_stars"
	return OK


static func build_rank_upgrade_candidate(profile: PlayerProfile, catalog: RogueStatusCatalog, status_id: StringName) -> PlayerProfile:
	var candidate: PlayerProfile = profile.clone_profile()
	var state: Dictionary = candidate.status_states.get(status_id, {}) as Dictionary
	var current_rank: int = int(state.get("rank", 0))
	var definition: RogueStatusDefinition = catalog.get_definition(status_id)
	var cost: int = definition.get_rank_upgrade_cost(current_rank)
	state["rank"] = current_rank + 1
	candidate.status_states[status_id] = state
	candidate.star_balance -= cost
	return candidate


static func validate_active_pool(profile: PlayerProfile, catalog: RogueStatusCatalog, status_ids: Array[StringName]) -> StringName:
	if not has_valid_profile_status_data(profile, catalog):
		return &"invalid_status_data"
	if status_ids.size() < MIN_ACTIVE_STATUS_POOL_SIZE or status_ids.size() > MAX_ACTIVE_STATUS_POOL_SIZE:
		return &"invalid_pool_size"
	var seen: Dictionary[StringName, bool] = {}
	for status_id: StringName in status_ids:
		var definition: RogueStatusDefinition = catalog.get_definition(status_id)
		if definition == null:
			return &"unknown_status_id"
		if seen.has(status_id):
			return &"duplicate_status_id"
		if not bool((profile.status_states.get(status_id, {}) as Dictionary).get("activated", false)):
			return &"locked"
		seen[status_id] = true
	return OK


static func build_active_pool_candidate(profile: PlayerProfile, status_ids: Array[StringName]) -> PlayerProfile:
	var candidate: PlayerProfile = profile.clone_profile()
	candidate.active_status_pool_ids = status_ids.duplicate()
	return candidate


static func build_snapshot_entries(profile: PlayerProfile, catalog: RogueStatusCatalog) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if not has_valid_profile_status_data(profile, catalog):
		return entries
	for status_id: StringName in profile.active_status_pool_ids:
		var definition: RogueStatusDefinition = catalog.get_definition(status_id)
		var state: Dictionary = profile.status_states.get(status_id, {}) as Dictionary
		var rank: int = int(state.get("rank", 0))
		var entry: Dictionary = definition.get_stable_summary(rank)
		if entry.is_empty():
			return []
		entries.append(entry.duplicate(true))
	return entries


static func _is_valid_pool(profile: PlayerProfile, catalog: RogueStatusCatalog, status_ids: Array[StringName]) -> bool:
	if status_ids.size() < MIN_ACTIVE_STATUS_POOL_SIZE or status_ids.size() > MAX_ACTIVE_STATUS_POOL_SIZE:
		return false
	var seen: Dictionary[StringName, bool] = {}
	for status_id: StringName in status_ids:
		if status_id.is_empty() or seen.has(status_id) or catalog.get_definition(status_id) == null:
			return false
		if not bool((profile.status_states.get(status_id, {}) as Dictionary).get("activated", false)):
			return false
		seen[status_id] = true
	return true

