class_name EconomyReservation
extends RefCounted

## Service-issued, run-bound, single-use prepared transaction capability.

var _owner_service_id: int
var _run_generation: int
var _token: int
var _transaction_type: StringName
var _amount: int
var _source_id: StringName
var _active: bool = true

var transaction_type: StringName:
	get:
		return _transaction_type

var amount: int:
	get:
		return _amount

var source_id: StringName:
	get:
		return _source_id

var is_active: bool:
	get:
		return _active


func _init(owner_service_id: int, run_generation: int, token: int, transaction_type: StringName, amount: int, source_id: StringName) -> void:
	_owner_service_id = owner_service_id
	_run_generation = run_generation
	_token = token
	_transaction_type = transaction_type
	_amount = amount
	_source_id = source_id


func _matches(owner_service_id: int, run_generation: int, token: int) -> bool:
	return _active and _owner_service_id == owner_service_id and _run_generation == run_generation and _token == token


func _get_token() -> int:
	return _token


func _invalidate() -> void:
	_active = false

