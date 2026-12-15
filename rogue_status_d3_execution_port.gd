class_name RogueStatusD3ExecutionPort
extends RefCounted

## Narrow synchronous D3 port. The immutable run snapshot remains the
## execution fact source; the catalog is only a typed constructor and witness.

const OK: StringName = &"ok"
const EXECUTION_PORT_NOT_READY: StringName = &"execution_port_not_ready"
const SELECTION_NOT_IN_SNAPSHOT: StringName = &"selection_not_in_snapshot"
const SNAPSHOT_DEFINITION_MISMATCH: StringName = &"snapshot_definition_mismatch"
const UNSUPPORTED_DEFINITION_TYPE: StringName = &"unsupported_definition_type"
const PROFILE_BUILD_FAILED: StringName = &"profile_build_failed"
const REGISTRY_REJECTED: StringName = &"registry_rejected"

const STABLE_SUMMARY_FIELDS: Array[String] = [
	"status_id",
	"configuration_version",
	"numeric_status",
	"max_rank",
	"rank",
	"target_system",
	"execution_type",
	"duration_seconds",
	"effect_parameters",
	"validation_summary",
]


class D3ExecutionReadiness extends RefCounted:
	var _ready: bool
	var _reason: StringName

	var ready: bool:
		get:
			return _ready

	var reason: StringName:
		get:
			return _reason

	func _init(p_ready: bool, p_reason: StringName) -> void:
		_ready = p_ready
		_reason = p_reason


class D3ExecutionResult extends RefCounted:
	var _success: bool
	var _reason: StringName
	var _status_id: StringName
	var _selection_sequence: int

	var success: bool:
		get:
			return _success

	var reason: StringName:
		get:
			return _reason

	var status_id: StringName:
		get:
			return _status_id

	var selection_sequence: int:
		get:
			return _selection_sequence

	func _init(p_success: bool, p_reason: StringName, p_status_id: StringName, p_selection_sequence: int) -> void:
		_success = p_success
		_reason = p_reason
		_status_id = p_status_id
		_selection_sequence = p_selection_sequence


var _snapshot: RogueStatusRunSnapshot
var _catalog: RogueStatusCatalog
var _registry: GlobalStatusRegistry
var _registry_instance_id: int = 0


func _init(snapshot: RogueStatusRunSnapshot, catalog: RogueStatusCatalog, registry: GlobalStatusRegistry) -> void:
	_snapshot = snapshot
	_catalog = catalog
	_registry = registry
	_registry_instance_id = registry.get_instance_id() if registry != null else 0


func get_readiness() -> D3ExecutionReadiness:
	if (
		_snapshot == null
		or not _snapshot.is_valid()
		or _catalog == null
		or not _catalog.is_valid()
		or _registry == null
		or _registry_instance_id == 0
		or _registry.get_instance_id() != _registry_instance_id
	):
		return D3ExecutionReadiness.new(false, EXECUTION_PORT_NOT_READY)
	for entry: Dictionary in _snapshot.get_entries():
		var status_id: StringName = entry.get("status_id", &"") as StringName
		var definition: RogueStatusDefinition = _catalog.get_definition(status_id)
		if definition == null:
			return D3ExecutionReadiness.new(false, SELECTION_NOT_IN_SNAPSHOT)
		var rank: int = int(entry.get("rank", 0))
		if not _stable_summary_matches(entry, definition.get_stable_summary(rank)):
			return D3ExecutionReadiness.new(false, SNAPSHOT_DEFINITION_MISMATCH)
		if not _is_supported_definition(definition):
			return D3ExecutionReadiness.new(false, UNSUPPORTED_DEFINITION_TYPE)
	return D3ExecutionReadiness.new(true, OK)


func execute(status_id: StringName, selection_sequence: int, profile_revision: int) -> D3ExecutionResult:
	var readiness: D3ExecutionReadiness = get_readiness()
	if not readiness.ready:
		return D3ExecutionResult.new(false, readiness.reason, status_id, selection_sequence)
	if profile_revision != _snapshot.get_profile_revision():
		return D3ExecutionResult.new(false, SNAPSHOT_DEFINITION_MISMATCH, status_id, selection_sequence)
	var entry: Dictionary = _get_snapshot_entry(status_id)
	if entry.is_empty():
		return D3ExecutionResult.new(false, SELECTION_NOT_IN_SNAPSHOT, status_id, selection_sequence)
	var definition: RogueStatusDefinition = _catalog.get_definition(status_id)
	if definition == null:
		return D3ExecutionResult.new(false, SELECTION_NOT_IN_SNAPSHOT, status_id, selection_sequence)
	var rank: int = int(entry.get("rank", 0))
	if not _stable_summary_matches(entry, definition.get_stable_summary(rank)):
		return D3ExecutionResult.new(false, SNAPSHOT_DEFINITION_MISMATCH, status_id, selection_sequence)
	if not _is_supported_definition(definition):
		return D3ExecutionResult.new(false, UNSUPPORTED_DEFINITION_TYPE, status_id, selection_sequence)
	var profile: StatusEffectProfile = definition.build_run_global_effect_profile(rank)
	if profile == null or not profile.is_valid():
		return D3ExecutionResult.new(false, PROFILE_BUILD_FAILED, status_id, selection_sequence)
	if not _registry.apply_effect(profile):
		return D3ExecutionResult.new(false, REGISTRY_REJECTED, status_id, selection_sequence)
	return D3ExecutionResult.new(true, OK, status_id, selection_sequence)


func clear_for_terminal() -> void:
	_snapshot = null
	_catalog = null
	_registry = null
	_registry_instance_id = 0


func _get_snapshot_entry(status_id: StringName) -> Dictionary:
	for entry: Dictionary in _snapshot.get_entries():
		if StringName(entry.get("status_id", &"")) == status_id:
			return entry.duplicate(true)
	return {}


func _is_supported_definition(definition: RogueStatusDefinition) -> bool:
	return (
		definition is TowerRogueStatusDefinition
		or definition is HeroRogueStatusDefinition
		or definition is EnemyRogueStatusDefinition
	)


func _stable_summary_matches(snapshot_entry: Dictionary, catalog_summary: Dictionary) -> bool:
	if snapshot_entry.size() != STABLE_SUMMARY_FIELDS.size() or catalog_summary.size() != STABLE_SUMMARY_FIELDS.size():
		return false
	for field: String in STABLE_SUMMARY_FIELDS:
		if not snapshot_entry.has(field) or not catalog_summary.has(field):
			return false
		if not _deep_type_sensitive_equal(snapshot_entry[field], catalog_summary[field]):
			return false
	return true


func _deep_type_sensitive_equal(left: Variant, right: Variant) -> bool:
	if typeof(left) != typeof(right):
		return false
	if left is Dictionary:
		var left_dictionary: Dictionary = left as Dictionary
		var right_dictionary: Dictionary = right as Dictionary
		if left_dictionary.size() != right_dictionary.size():
			return false
		for key: Variant in left_dictionary:
			if not right_dictionary.has(key) or not _deep_type_sensitive_equal(left_dictionary[key], right_dictionary[key]):
				return false
		return true
	if left is Array:
		var left_array: Array = left as Array
		var right_array: Array = right as Array
		if left_array.size() != right_array.size():
			return false
		for index: int in left_array.size():
			if not _deep_type_sensitive_equal(left_array[index], right_array[index]):
				return false
		return true
	return left == right

