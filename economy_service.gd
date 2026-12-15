class_name EconomyService
extends RefCounted

## Run-scoped, single-currency ledger. Callers inject all balances and amounts;
## this service deliberately owns no scene, UI, persistence, or profile reference.

signal balance_changed(new_balance: int, previous_balance: int)

var _initialized: bool = false
var _balance: int = 0
var _transactions: Array[EconomyTransaction] = []
var _settled_source_ids: Dictionary[StringName, bool] = {}
var _prepared_by_token: Dictionary[int, EconomyReservation] = {}
var _prepared_source_ids: Dictionary[StringName, bool] = {}
var _reserved_spend_total: int = 0
var _run_generation: int = 0
var _next_reservation_token: int = 1


func is_initialized() -> bool:
	return _initialized


func get_balance() -> int:
	return _balance


func get_transaction_count() -> int:
	return _transactions.size()


func get_transaction_snapshots() -> Array[EconomyTransaction]:
	var snapshots: Array[EconomyTransaction] = []
	for transaction: EconomyTransaction in _transactions:
		snapshots.append(transaction.duplicate_snapshot())
	return snapshots


func begin_run(initial_balance: int, source_id: StringName) -> bool:
	if _initialized or not _is_valid_run_input(initial_balance, source_id) or not _is_source_id_available(source_id):
		return false
	_run_generation += 1
	_initialized = true
	return _commit_transaction(EconomyTransaction.TYPE_INITIAL_BALANCE, initial_balance, initial_balance, source_id)


func start_new_run(initial_balance: int, source_id: StringName) -> bool:
	if not _is_valid_run_input(initial_balance, source_id):
		return false
	clear_run()
	return begin_run(initial_balance, source_id)


func clear_run() -> void:
	_invalidate_all_reservations()
	_run_generation += 1
	_initialized = false
	_balance = 0
	_transactions.clear()
	_settled_source_ids.clear()
	_next_reservation_token = 1


func prepare_transaction(transaction_type: StringName, amount: int, source_id: StringName) -> EconomyReservation:
	if not _initialized or amount <= 0 or not _is_source_id_available(source_id):
		return null
	if not EconomyTransaction.is_supported_type(transaction_type) or transaction_type == EconomyTransaction.TYPE_INITIAL_BALANCE:
		return null
	if not _is_credit_type(transaction_type) and get_available_balance() < amount:
		return null
	var token: int = _next_reservation_token
	_next_reservation_token += 1
	var reservation: EconomyReservation = EconomyReservation.new(get_instance_id(), _run_generation, token, transaction_type, amount, source_id)
	_prepared_by_token[token] = reservation
	_prepared_source_ids[source_id] = true
	if not _is_credit_type(transaction_type):
		_reserved_spend_total += amount
	return reservation


func cancel_prepared_transaction(reservation: EconomyReservation) -> bool:
	if not _is_valid_reservation(reservation):
		return false
	_release_reservation(reservation)
	return true


func commit_prepared_transaction(reservation: EconomyReservation) -> bool:
	if not _is_valid_reservation(reservation):
		return false
	var balance_delta: int = reservation.amount if _is_credit_type(reservation.transaction_type) else -reservation.amount
	if not _commit_transaction(reservation.transaction_type, reservation.amount, balance_delta, reservation.source_id):
		return false
	_release_reservation(reservation)
	return true


func get_available_balance() -> int:
	return _balance - _reserved_spend_total


func try_build_spend(amount: int, source_id: StringName) -> bool:
	return try_apply_transaction(EconomyTransaction.TYPE_BUILD_SPEND, amount, source_id)


func try_upgrade_spend(amount: int, source_id: StringName) -> bool:
	return try_apply_transaction(EconomyTransaction.TYPE_UPGRADE_SPEND, amount, source_id)


func try_sell_refund(amount: int, source_id: StringName) -> bool:
	return try_apply_transaction(EconomyTransaction.TYPE_SELL_REFUND, amount, source_id)


func try_kill_reward(amount: int, source_id: StringName) -> bool:
	return try_apply_transaction(EconomyTransaction.TYPE_KILL_REWARD, amount, source_id)


func try_hero_dispatch_spend(amount: int, source_id: StringName) -> bool:
	return try_apply_transaction(EconomyTransaction.TYPE_HERO_DISPATCH_SPEND, amount, source_id)


func try_apply_transaction(transaction_type: StringName, amount: int, source_id: StringName) -> bool:
	if not _initialized or amount <= 0 or not _is_source_id_available(source_id):
		return false
	if not EconomyTransaction.is_supported_type(transaction_type) or transaction_type == EconomyTransaction.TYPE_INITIAL_BALANCE:
		return false
	var balance_delta: int = amount if _is_credit_type(transaction_type) else -amount
	if balance_delta < 0 and get_available_balance() < amount:
		return false
	return _commit_transaction(transaction_type, amount, balance_delta, source_id)


func _is_source_id_available(source_id: StringName) -> bool:
	return not source_id.is_empty() and not _settled_source_ids.has(source_id) and not _prepared_source_ids.has(source_id)


func _is_valid_reservation(reservation: EconomyReservation) -> bool:
	if reservation == null:
		return false
	var token: int = reservation._get_token()
	return reservation._matches(get_instance_id(), _run_generation, token) and _prepared_by_token.get(token) == reservation


func _release_reservation(reservation: EconomyReservation) -> void:
	var token: int = reservation._get_token()
	_prepared_by_token.erase(token)
	_prepared_source_ids.erase(reservation.source_id)
	if not _is_credit_type(reservation.transaction_type):
		_reserved_spend_total -= reservation.amount
	reservation._invalidate()


func _invalidate_all_reservations() -> void:
	for reservation: EconomyReservation in _prepared_by_token.values():
		reservation._invalidate()
	_prepared_by_token.clear()
	_prepared_source_ids.clear()
	_reserved_spend_total = 0


func _is_valid_run_input(initial_balance: int, source_id: StringName) -> bool:
	return initial_balance >= 0 and not source_id.is_empty()


func _is_credit_type(transaction_type: StringName) -> bool:
	return transaction_type == EconomyTransaction.TYPE_SELL_REFUND or transaction_type == EconomyTransaction.TYPE_KILL_REWARD


func _commit_transaction(transaction_type: StringName, amount: int, balance_delta: int, source_id: StringName) -> bool:
	var balance_before: int = _balance
	var balance_after: int = balance_before + balance_delta
	if balance_after < 0:
		return false
	var transaction: EconomyTransaction = EconomyTransaction.new(
		_transactions.size() + 1,
		transaction_type,
		amount,
		balance_delta,
		balance_before,
		balance_after,
		source_id,
	)
	_balance = balance_after
	_transactions.append(transaction)
	_settled_source_ids[source_id] = true
	balance_changed.emit(balance_after, balance_before)
	return true

