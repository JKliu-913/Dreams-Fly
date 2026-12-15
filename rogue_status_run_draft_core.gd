class_name RogueStatusRunDraftCore
extends RefCounted

## D2 owns only run-scoped willpower and draft-selection facts. It never
## writes PlayerProfile or applies a status effect; D3 receives a confirmed
## DraftSelection through the typed result below.

signal draft_ready(willpower: int)
signal draft_opened(offer_ids: Array[StringName])
signal draft_confirmed(selection: DraftSelection)

const OFFER_SIZE: int = 3
const OK: StringName = &"ok"
const GODOT_ENGINE_VERSION: StringName = &"4.6.1"
const DRAFT_NOT_OPEN: StringName = &"draft_not_open"
const NO_SELECTION: StringName = &"no_selection"
const CONFIRMATION_IN_PROGRESS: StringName = &"confirmation_in_progress"
const EXECUTION_PORT_UNAVAILABLE: StringName = &"execution_port_unavailable"
const RUN_TERMINAL: StringName = &"run_terminal"

enum Phase { COMBAT, DRAFT_OPEN, DRAFT_RESOLVING, TERMINAL, FAULTED }


class DraftSelection extends RefCounted:
	var _status_id: StringName
	var _selection_sequence: int
	var _profile_revision: int
	var _source_fingerprint: Dictionary

	var status_id: StringName:
		get:
			return _status_id

	var selection_sequence: int:
		get:
			return _selection_sequence

	var profile_revision: int:
		get:
			return _profile_revision

	var source_fingerprint: Dictionary:
		get:
			return _source_fingerprint.duplicate(true)

	func _init(p_status_id: StringName, p_selection_sequence: int, p_profile_revision: int, p_source_fingerprint: Dictionary) -> void:
		_status_id = p_status_id
		_selection_sequence = p_selection_sequence
		_profile_revision = p_profile_revision
		_source_fingerprint = p_source_fingerprint.duplicate(true)

	func as_dictionary() -> Dictionary:
		return {"status_id": _status_id, "selection_sequence": _selection_sequence, "profile_revision": _profile_revision, "source_fingerprint": _source_fingerprint.duplicate(true)}


class D2ConfirmationResult extends RefCounted:
	var _success: bool
	var _reason: StringName
	var _selection: DraftSelection

	var success: bool:
		get:
			return _success

	var reason: StringName:
		get:
			return _reason

	var selection: DraftSelection:
		get:
			return _selection

	func _init(p_success: bool, p_reason: StringName, p_selection: DraftSelection = null) -> void:
		_success = p_success
		_reason = p_reason
		_selection = p_selection


class EligibilitySnapshot extends RefCounted:
	var context_revision: StringName
	var context_hash: StringName
	var legal_ids: Array[StringName]

	func _init(p_context_revision: StringName, p_context_hash: StringName, p_legal_ids: Array[StringName]) -> void:
		context_revision = p_context_revision
		context_hash = p_context_hash
		legal_ids = p_legal_ids.duplicate()

	func duplicate_snapshot() -> EligibilitySnapshot:
		return EligibilitySnapshot.new(context_revision, context_hash, legal_ids)


class EligibilityProvider extends RefCounted:
	func evaluate(_snapshot: RogueStatusRunSnapshot, _context: Dictionary) -> EligibilitySnapshot:
		return null


class SnapshotEligibilityProvider extends EligibilityProvider:
	func evaluate(_snapshot: RogueStatusRunSnapshot, context: Dictionary) -> EligibilitySnapshot:
		var supplied_ids: Variant = context.get("legal_status_ids", [])
		if not supplied_ids is Array:
			return null
		var legal_ids: Array[StringName] = []
		for supplied_id: Variant in supplied_ids:
			if supplied_id is StringName:
				legal_ids.append(supplied_id as StringName)
			elif supplied_id is String:
				legal_ids.append(StringName(supplied_id))
		return EligibilitySnapshot.new(
			StringName(context.get("context_revision", &"default")),
			StringName(context.get("context_hash", &"default")),
			legal_ids,
		)


class D2OpenDecision extends RefCounted:
	var allowed: bool
	var blockers: Array[StringName]
	var legal_ids: Array[StringName]
	var profile_revision: int
	var context_revision: StringName
	var context_hash: StringName

	func _init(p_allowed: bool, p_blockers: Array[StringName], p_legal_ids: Array[StringName], p_profile_revision: int, p_context_revision: StringName, p_context_hash: StringName) -> void:
		allowed = p_allowed
		blockers = p_blockers.duplicate()
		legal_ids = p_legal_ids.duplicate()
		profile_revision = p_profile_revision
		context_revision = p_context_revision
		context_hash = p_context_hash

	func as_dictionary() -> Dictionary:
		return {
			"allowed": allowed,
			"blockers": blockers.duplicate(),
			"legal_ids": legal_ids.duplicate(),
			"profile_revision": profile_revision,
			"context_revision": context_revision,
			"context_hash": context_hash,
		}


var _snapshot: RogueStatusRunSnapshot
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _seed: int
var _willpower_threshold: int
var _maximum_draft_count: int
var _minimum_draft_gap_s: float
var _remaining_rerolls: int
var _willpower: int = 0
var _completed_draft_count: int = 0
var _draft_sequence: int = 0
var _last_draft_closed_at_s: float = -1.0
var _phase: Phase = Phase.COMBAT
var _offer_bag: Array[StringName] = []
var _offer_bag_position: int = 0
var _snapshot_order: Array[StringName] = []
var _shown_ids: Dictionary[StringName, bool] = {}
var _reroll_excluded_ids: Dictionary[StringName, bool] = {}
var _settled_kill_event_ids: Dictionary[StringName, bool] = {}
var _current_offer_ids: Array[StringName] = []
var _selected_offer_id: StringName = &""
var _last_confirmed_selection: DraftSelection
var _eligibility_provider: EligibilityProvider
var _last_open_decision: D2OpenDecision
var _execution_port: RogueStatusD3ExecutionPort
var _last_confirmation_failure_reason: StringName = &""
var _fault_reason: StringName = &""


func _init(p_snapshot: RogueStatusRunSnapshot, p_seed: int, p_willpower_threshold: int, p_maximum_draft_count: int, p_minimum_draft_gap_s: float, p_reroll_count: int) -> void:
	_snapshot = p_snapshot
	_seed = p_seed
	_willpower_threshold = p_willpower_threshold
	_maximum_draft_count = p_maximum_draft_count
	_minimum_draft_gap_s = p_minimum_draft_gap_s
	_remaining_rerolls = p_reroll_count
	_rng.seed = p_seed
	_eligibility_provider = SnapshotEligibilityProvider.new()
	if not _has_valid_configuration():
		_phase = Phase.TERMINAL
		return
	for entry: Dictionary in _snapshot.get_entries():
		var status_id: StringName = entry.get("status_id", &"") as StringName
		if status_id.is_empty() or _snapshot_order.has(status_id):
			_phase = Phase.TERMINAL
			return
		_snapshot_order.append(status_id)
	_offer_bag = _snapshot_order.duplicate()
	_shuffle(_offer_bag)


func is_ready() -> bool:
	return _phase != Phase.TERMINAL and _phase != Phase.FAULTED and _snapshot != null and _snapshot.is_valid()


func set_eligibility_provider(provider: EligibilityProvider) -> bool:
	if provider == null or _phase == Phase.TERMINAL:
		return false
	_eligibility_provider = provider
	return true


func set_execution_port(port: RogueStatusD3ExecutionPort) -> bool:
	if port == null or _phase != Phase.COMBAT or not _current_offer_ids.is_empty():
		return false
	_execution_port = port
	return true


func get_open_decision(now_s: float, context: Dictionary) -> D2OpenDecision:
	var blockers: Array[StringName] = []
	var eligibility: EligibilitySnapshot = _evaluate_eligibility(context)
	var legal_ids: Array[StringName] = eligibility.legal_ids.duplicate() if eligibility != null else []
	var profile_revision: int = _snapshot.get_profile_revision() if _snapshot != null else -1
	var context_revision: StringName = eligibility.context_revision if eligibility != null else &""
	var context_hash: StringName = eligibility.context_hash if eligibility != null else &""
	if not is_ready():
		blockers.append(&"run_not_active")
	if _phase == Phase.DRAFT_OPEN:
		blockers.append(&"draft_already_open")
	if _phase == Phase.DRAFT_RESOLVING:
		blockers.append(CONFIRMATION_IN_PROGRESS)
	if _completed_draft_count >= _maximum_draft_count:
		blockers.append(&"maximum_draft_count_reached")
	if _willpower < _willpower_threshold:
		blockers.append(&"willpower_below_threshold")
	if _last_draft_closed_at_s >= 0.0 and now_s - _last_draft_closed_at_s < _minimum_draft_gap_s:
		blockers.append(&"minimum_draft_gap_not_elapsed")
	if eligibility == null:
		blockers.append(&"eligibility_unavailable")
	elif legal_ids.size() < OFFER_SIZE:
		blockers.append(&"insufficient_technical_candidates")
	if _execution_port == null:
		blockers.append(EXECUTION_PORT_UNAVAILABLE)
	else:
		var execution_readiness: RogueStatusD3ExecutionPort.D3ExecutionReadiness = _execution_port.get_readiness()
		if not execution_readiness.ready:
			blockers.append(execution_readiness.reason)
	_last_open_decision = D2OpenDecision.new(blockers.is_empty(), blockers, legal_ids, profile_revision, context_revision, context_hash)
	return _last_open_decision


func get_willpower() -> int:
	return _willpower


func get_current_offer_ids() -> Array[StringName]:
	return _current_offer_ids.duplicate()


func get_last_confirmed_selection() -> DraftSelection:
	return _last_confirmed_selection


func get_last_confirmation_failure_reason() -> StringName:
	return _last_confirmation_failure_reason


func record_settled_enemy_kill(event_id: StringName, transaction_source_id: StringName, willpower_reward: int, resolved_as_death: bool) -> StringName:
	if not is_ready():
		return &"run_not_active"
	if event_id.is_empty() or transaction_source_id.is_empty() or willpower_reward < 0:
		return &"invalid_kill_settlement"
	if not resolved_as_death:
		return &"non_death_resolution"
	if _settled_kill_event_ids.has(event_id):
		return &"duplicate_kill_settlement"
	_settled_kill_event_ids[event_id] = true
	_willpower += willpower_reward
	if _can_open_from_current_state():
		draft_ready.emit(_willpower)
	return OK


func try_open_draft(now_s: float, context: Dictionary) -> StringName:
	var decision: D2OpenDecision = get_open_decision(now_s, context)
	if decision == null:
		_fault(&"open_decision_unavailable")
		return &"d2_faulted"
	if not decision.allowed:
		return decision.blockers[0] if not decision.blockers.is_empty() else &"open_not_allowed"
	var transaction: Dictionary = _build_offer_transaction(decision.legal_ids, [])
	var candidates: Array[StringName] = transaction.get("candidates", []) as Array[StringName]
	if candidates.size() != OFFER_SIZE:
		return &"insufficient_technical_candidates"
	_offer_bag = transaction.get("offer_bag", []) as Array[StringName]
	_offer_bag_position = int(transaction.get("offer_bag_position", 0))
	_rng.state = int(transaction.get("rng_state", _rng.state))
	_willpower -= _willpower_threshold
	_draft_sequence += 1
	_current_offer_ids = candidates
	_selected_offer_id = &""
	_last_confirmation_failure_reason = &""
	_phase = Phase.DRAFT_OPEN
	for status_id: StringName in candidates:
		_shown_ids[status_id] = true
	draft_opened.emit(_current_offer_ids.duplicate())
	return OK


func get_reroll_decision(context: Dictionary) -> D2OpenDecision:
	var eligibility: EligibilitySnapshot = _evaluate_eligibility(context)
	var legal_ids: Array[StringName] = eligibility.legal_ids.duplicate() if eligibility != null else []
	var blockers: Array[StringName] = []
	if not is_ready() or _phase != Phase.DRAFT_OPEN:
		blockers.append(&"draft_not_open")
	if _remaining_rerolls <= 0:
		blockers.append(&"reroll_exhausted")
	if eligibility == null:
		blockers.append(&"eligibility_unavailable")
	var alternatives: Array[StringName] = []
	for status_id: StringName in legal_ids:
		if not _current_offer_ids.has(status_id):
			alternatives.append(status_id)
	if alternatives.size() < OFFER_SIZE:
		blockers.append(&"insufficient_reroll_alternatives")
	return D2OpenDecision.new(blockers.is_empty(), blockers, legal_ids, _snapshot.get_profile_revision() if _snapshot != null else -1, eligibility.context_revision if eligibility != null else &"", eligibility.context_hash if eligibility != null else &"")


func try_reroll(context: Dictionary) -> StringName:
	var decision: D2OpenDecision = get_reroll_decision(context)
	if not decision.allowed:
		return decision.blockers[0] if not decision.blockers.is_empty() else &"reroll_not_allowed"
	var legal_ids: Array[StringName] = decision.legal_ids.duplicate()
	var abandoned_offer_ids: Array[StringName] = _current_offer_ids.duplicate()
	var transaction: Dictionary = _build_offer_transaction(legal_ids, abandoned_offer_ids)
	var candidates: Array[StringName] = transaction.get("candidates", []) as Array[StringName]
	if candidates.size() != OFFER_SIZE:
		return &"insufficient_reroll_alternatives"
	_offer_bag = transaction.get("offer_bag", []) as Array[StringName]
	_offer_bag_position = int(transaction.get("offer_bag_position", 0))
	_rng.state = int(transaction.get("rng_state", _rng.state))
	for status_id: StringName in abandoned_offer_ids:
		_reroll_excluded_ids[status_id] = true
	_current_offer_ids = candidates
	_selected_offer_id = &""
	_remaining_rerolls -= 1
	for status_id: StringName in candidates:
		_shown_ids[status_id] = true
	return OK


func select_offer(status_id: StringName) -> StringName:
	if not is_ready() or _phase != Phase.DRAFT_OPEN:
		return &"draft_not_open"
	if not _current_offer_ids.has(status_id):
		return &"status_not_offered"
	_selected_offer_id = status_id
	return OK


func confirm_selected_offer(now_s: float) -> D2ConfirmationResult:
	if _phase == Phase.TERMINAL or _phase == Phase.FAULTED:
		return _confirmation_failure(RUN_TERMINAL)
	if _phase == Phase.DRAFT_RESOLVING:
		return _confirmation_failure(CONFIRMATION_IN_PROGRESS)
	if _phase != Phase.DRAFT_OPEN:
		return _confirmation_failure(DRAFT_NOT_OPEN)
	if _selected_offer_id.is_empty():
		return _confirmation_failure(NO_SELECTION)
	if _execution_port == null:
		return _confirmation_failure(EXECUTION_PORT_UNAVAILABLE)
	var fingerprint: Dictionary = get_reproducibility_fingerprint()
	var selection: DraftSelection = DraftSelection.new(_selected_offer_id, _draft_sequence, _snapshot.get_profile_revision(), fingerprint)
	_phase = Phase.DRAFT_RESOLVING
	var execution_result: RogueStatusD3ExecutionPort.D3ExecutionResult = _execution_port.execute(
		selection.status_id,
		selection.selection_sequence,
		selection.profile_revision,
	)
	if not execution_result.success:
		_phase = Phase.DRAFT_OPEN
		return _confirmation_failure(execution_result.reason)
	_last_confirmed_selection = selection
	_completed_draft_count += 1
	_last_draft_closed_at_s = now_s
	_clear_current_offer_scope()
	_last_confirmation_failure_reason = &""
	_phase = Phase.COMBAT
	draft_confirmed.emit(selection)
	if _can_open_from_current_state():
		draft_ready.emit(_willpower)
	return D2ConfirmationResult.new(true, OK, selection)


func clear_for_terminal(_clear_reason: StringName) -> void:
	_willpower = 0
	_completed_draft_count = 0
	_draft_sequence = 0
	_last_draft_closed_at_s = -1.0
	_offer_bag.clear()
	_offer_bag_position = 0
	_shown_ids.clear()
	_reroll_excluded_ids.clear()
	_settled_kill_event_ids.clear()
	_current_offer_ids.clear()
	_selected_offer_id = &""
	_last_confirmed_selection = null
	_last_confirmation_failure_reason = &""
	_snapshot = null
	_phase = Phase.TERMINAL
	if _execution_port != null:
		_execution_port.clear_for_terminal()
	_execution_port = null


func get_reproducibility_fingerprint() -> Dictionary:
	return {
		"seed": _seed,
		"rng_state": _rng.state,
		"offer_bag": _offer_bag.duplicate(),
		"offer_bag_position": _offer_bag_position,
		"draft_sequence": _draft_sequence,
		"completed_draft_count": _completed_draft_count,
		"shown_ids": _ordered_ids_for(_shown_ids),
		"reroll_excluded_ids": _ordered_ids_for(_reroll_excluded_ids),
		"remaining_rerolls": _remaining_rerolls,
		"current_offer_ids": _current_offer_ids.duplicate(),
		"technical_context_status_ids": _snapshot_order.duplicate(),
		"snapshot_entries": _snapshot.get_entries() if _snapshot != null else [],
		"godot_engine_version": GODOT_ENGINE_VERSION,
		"eligibility_context": _last_open_decision.as_dictionary() if _last_open_decision != null else {},
	}


func get_runtime_snapshot() -> Dictionary:
	return {
		"ready": is_ready(),
		"phase": _phase_name(),
		"willpower": _willpower,
		"pending_draft_is_derived": _last_open_decision.allowed if _last_open_decision != null else false,
		"current_offer_ids": _current_offer_ids.duplicate(),
		"selected_offer_id": _selected_offer_id,
		"remaining_rerolls": _remaining_rerolls,
		"completed_draft_count": _completed_draft_count,
		"last_confirmation_failure_reason": _last_confirmation_failure_reason,
		"reproducibility": get_reproducibility_fingerprint(),
	}


func _has_valid_configuration() -> bool:
	return _snapshot != null and _snapshot.is_valid() and _willpower_threshold > 0 and _maximum_draft_count > 0 and _minimum_draft_gap_s >= 0.0 and _remaining_rerolls >= 0


func _can_open_from_current_state() -> bool:
	return _phase == Phase.COMBAT and _completed_draft_count < _maximum_draft_count and _willpower >= _willpower_threshold


func _sanitize_legal_ids(technical_legal_ids: Array[StringName]) -> Array[StringName]:
	var legal_ids: Array[StringName] = []
	for status_id: StringName in technical_legal_ids:
		if status_id.is_empty() or legal_ids.has(status_id) or not _snapshot_order.has(status_id):
			continue
		legal_ids.append(status_id)
	return legal_ids


func _build_offer_transaction(legal_ids: Array[StringName], excluded_ids: Array[StringName]) -> Dictionary:
	var stable_legal_ids: Array[StringName] = _sanitize_legal_ids(legal_ids)
	stable_legal_ids.sort()
	var local_bag: Array[StringName] = _offer_bag.duplicate()
	var local_position: int = _offer_bag_position
	var local_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	local_rng.state = _rng.state
	var candidates: Array[StringName] = []
	var refill_used: bool = false
	var maximum_inspections: int = local_bag.size() + _snapshot_order.size()
	for _inspection: int in range(maximum_inspections):
		if candidates.size() == OFFER_SIZE:
			break
		if local_position >= local_bag.size():
			if refill_used:
				break
			var refill_ids: Array[StringName] = []
			for status_id: StringName in _snapshot_order:
				if _shown_ids.has(status_id) and stable_legal_ids.has(status_id) and not excluded_ids.has(status_id):
					refill_ids.append(status_id)
			if refill_ids.is_empty():
				break
			refill_ids.sort()
			_shuffle_with_rng(refill_ids, local_rng)
			local_bag = refill_ids
			local_position = 0
			refill_used = true
		var candidate_id: StringName = local_bag[local_position]
		local_position += 1
		if stable_legal_ids.has(candidate_id) and not excluded_ids.has(candidate_id) and not candidates.has(candidate_id):
			candidates.append(candidate_id)
	if candidates.size() != OFFER_SIZE:
		return {"candidates": []}
	return {"candidates": candidates, "offer_bag": local_bag, "offer_bag_position": local_position, "rng_state": local_rng.state}


func _shuffle(values: Array[StringName]) -> void:
	if values.size() < 2:
		return
	for index: int in range(values.size() - 1, 0, -1):
		var swap_index: int = _rng.randi_range(0, index)
		var temporary: StringName = values[index]
		values[index] = values[swap_index]
		values[swap_index] = temporary


func _shuffle_with_rng(values: Array[StringName], rng: RandomNumberGenerator) -> void:
	if values.size() < 2:
		return
	for index: int in range(values.size() - 1, 0, -1):
		var swap_index: int = rng.randi_range(0, index)
		var temporary: StringName = values[index]
		values[index] = values[swap_index]
		values[swap_index] = temporary


func _evaluate_eligibility(context: Dictionary) -> EligibilitySnapshot:
	if _eligibility_provider == null or _snapshot == null:
		return null
	var snapshot: EligibilitySnapshot = _eligibility_provider.evaluate(_snapshot, context)
	if snapshot == null:
		return null
	snapshot.legal_ids = _sanitize_legal_ids(snapshot.legal_ids)
	snapshot.legal_ids.sort()
	return snapshot.duplicate_snapshot()


func _clear_current_offer_scope() -> void:
	_current_offer_ids.clear()
	_selected_offer_id = &""
	_reroll_excluded_ids.clear()


func _fault(reason: StringName) -> void:
	_fault_reason = reason
	_phase = Phase.FAULTED


func _confirmation_failure(reason: StringName) -> D2ConfirmationResult:
	_last_confirmation_failure_reason = reason
	return D2ConfirmationResult.new(false, reason)


func _ordered_ids_for(source: Dictionary[StringName, bool]) -> Array[StringName]:
	var result: Array[StringName] = []
	for status_id: StringName in _snapshot_order:
		if source.has(status_id):
			result.append(status_id)
	return result


func _phase_name() -> StringName:
	match _phase:
		Phase.COMBAT:
			return &"combat"
		Phase.DRAFT_OPEN:
			return &"draft_open"
		Phase.DRAFT_RESOLVING:
			return &"draft_resolving"
		Phase.FAULTED:
			return &"faulted"
		_:
			return &"terminal"

