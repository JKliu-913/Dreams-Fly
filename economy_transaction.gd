class_name EconomyTransaction
extends RefCounted

## Immutable snapshot of one successful single-currency run transaction.

const TYPE_INITIAL_BALANCE: StringName = &"initial_balance"
const TYPE_BUILD_SPEND: StringName = &"build_spend"
const TYPE_UPGRADE_SPEND: StringName = &"upgrade_spend"
const TYPE_SELL_REFUND: StringName = &"sell_refund"
const TYPE_KILL_REWARD: StringName = &"kill_reward"
const TYPE_HERO_DISPATCH_SPEND: StringName = &"hero_dispatch_spend"

var _sequence: int
var _transaction_type: StringName
var _amount: int
var _balance_delta: int
var _balance_before: int
var _balance_after: int
var _source_id: StringName

var sequence: int:
	get:
		return _sequence

var transaction_type: StringName:
	get:
		return _transaction_type

var amount: int:
	get:
		return _amount

var balance_delta: int:
	get:
		return _balance_delta

var balance_before: int:
	get:
		return _balance_before

var balance_after: int:
	get:
		return _balance_after

var source_id: StringName:
	get:
		return _source_id


func _init(
	sequence_value: int,
	transaction_type_value: StringName,
	amount_value: int,
	balance_delta_value: int,
	balance_before_value: int,
	balance_after_value: int,
	source_id_value: StringName,
) -> void:
	_sequence = sequence_value
	_transaction_type = transaction_type_value
	_amount = amount_value
	_balance_delta = balance_delta_value
	_balance_before = balance_before_value
	_balance_after = balance_after_value
	_source_id = source_id_value


static func is_supported_type(transaction_type_value: StringName) -> bool:
	return transaction_type_value in [
		TYPE_INITIAL_BALANCE,
		TYPE_BUILD_SPEND,
		TYPE_UPGRADE_SPEND,
		TYPE_SELL_REFUND,
		TYPE_KILL_REWARD,
		TYPE_HERO_DISPATCH_SPEND,
	]


func duplicate_snapshot() -> EconomyTransaction:
	return EconomyTransaction.new(
		_sequence,
		_transaction_type,
		_amount,
		_balance_delta,
		_balance_before,
		_balance_after,
		_source_id,
	)

