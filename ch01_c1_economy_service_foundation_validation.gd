extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-c1-economy-service-output="

var _output_dir: String = ""
var _result_lines: Array[String] = []
var _pass_count: int = 0
var _fail_count: int = 0


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var directory_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable C1 evidence directory is writable / C1稳定证据目录可写", directory_ready, "The validator writes reports outside the EconomyService under test.", "output=%s" % _output_dir, "Directory access does not prove economy behavior.")
	if directory_ready:
		_validate_atomic_ledger_and_order()
		_validate_fail_closed_requests()
		_validate_prepared_transaction_contract()
		_validate_instance_isolation()
		_validate_clear_run_lifecycle()
		_validate_start_new_run_atomic_lifecycle()
	var reports_written: bool = _write_reports()
	var passed: bool = directory_ready and reports_written and _fail_count == 0
	print("CH01_C1_ECONOMY_SERVICE tests=%d pass=%d fail=%d" % [_pass_count + _fail_count, _pass_count, _fail_count])
	get_tree().quit(0 if passed else 1)


func _validate_atomic_ledger_and_order() -> void:
	var service: EconomyService = EconomyService.new()
	var initialized: bool = service.begin_run(100, &"run_primary")
	var built: bool = service.try_build_spend(40, &"tower_alpha_build")
	var build_balance_correct: bool = service.get_balance() == 60 and service.get_transaction_count() == 2
	var upgraded: bool = service.try_upgrade_spend(50, &"tower_alpha_upgrade")
	var refunded: bool = service.try_sell_refund(28, &"tower_alpha_sell")
	var rewarded: bool = service.try_kill_reward(5, &"enemy_soft_reward")
	var duplicate_reward_rejected: bool = not service.try_kill_reward(5, &"enemy_soft_reward")
	var duplicate_reward_unchanged: bool = service.get_balance() == 43 and service.get_transaction_count() == 5
	var insufficient_service: EconomyService = EconomyService.new()
	var insufficient_initialized: bool = insufficient_service.begin_run(40, &"short_run")
	var insufficient_upgrade: bool = not insufficient_service.try_upgrade_spend(50, &"short_upgrade")
	var insufficient_unchanged: bool = insufficient_service.get_balance() == 40 and insufficient_service.get_transaction_count() == 1
	var reward_to_afford_upgrade: bool = insufficient_service.try_kill_reward(10, &"short_reward")
	var upgraded_after_reward: bool = insufficient_service.try_upgrade_spend(50, &"short_upgrade")
	var short_ledger_valid: bool = _assert_ledger(insufficient_service, [EconomyTransaction.TYPE_INITIAL_BALANCE, EconomyTransaction.TYPE_KILL_REWARD, EconomyTransaction.TYPE_UPGRADE_SPEND], [40, 10, -50], [&"short_run", &"short_reward", &"short_upgrade"], 0)
	var ledger_valid: bool = _assert_ledger(
		service,
		[
			EconomyTransaction.TYPE_INITIAL_BALANCE,
			EconomyTransaction.TYPE_BUILD_SPEND,
			EconomyTransaction.TYPE_UPGRADE_SPEND,
			EconomyTransaction.TYPE_SELL_REFUND,
			EconomyTransaction.TYPE_KILL_REWARD,
		],
		[100, -40, -50, 28, 5],
		[&"run_primary", &"tower_alpha_build", &"tower_alpha_upgrade", &"tower_alpha_sell", &"enemy_soft_reward"],
		43,
	)
	_assert_result("Atomic successful ledger records all five contract types in stable order / 原子成功账本按稳定顺序记录五种合同类型", initialized and built and build_balance_correct and upgraded and refunded and rewarded and duplicate_reward_rejected and duplicate_reward_unchanged and insufficient_initialized and insufficient_upgrade and insufficient_unchanged and reward_to_afford_upgrade and upgraded_after_reward and ledger_valid and short_ledger_valid, "Public transaction snapshots are independently recomputed from sequence, signed delta, before/after balance, amount, and source ID; the short-balance instance tests failed upgrade 50 before a reward makes it affordable.", "primary=%d/%d short=%d/%d" % [service.get_balance(), service.get_transaction_count(), insufficient_service.get_balance(), insufficient_service.get_transaction_count()], "This does not connect the service to the formal Demo, profile calculation, HUD, or player-facing insufficient-energy feedback.")


func _validate_fail_closed_requests() -> void:
	var service: EconomyService = EconomyService.new()
	var uninitialized_rejected: bool = not service.try_build_spend(40, &"before_run") and not service.try_apply_transaction(&"unknown", 1, &"before_run_unknown")
	var uninitialized_clean: bool = service.get_balance() == 0 and service.get_transaction_count() == 0
	var negative_initial_rejected: bool = not service.begin_run(-1, &"negative_initial")
	var initialized: bool = service.begin_run(100, &"run_fail_closed")
	var before_balance: int = service.get_balance()
	var before_count: int = service.get_transaction_count()
	var rejected: bool = (
		not service.begin_run(100, &"duplicate_initialize")
		and not service.try_apply_transaction(&"unknown", 5, &"unknown_type")
		and not service.try_apply_transaction(EconomyTransaction.TYPE_INITIAL_BALANCE, 5, &"initial_type_reuse")
		and not service.try_build_spend(0, &"zero_build")
		and not service.try_upgrade_spend(-1, &"negative_upgrade")
		and not service.try_sell_refund(0, &"zero_refund")
		and not service.try_kill_reward(-5, &"negative_reward")
		and not service.try_build_spend(101, &"overspend")
		and not service.try_build_spend(1, &"")
	)
	var unchanged: bool = service.get_balance() == before_balance and service.get_transaction_count() == before_count
	_assert_result("Uninitialized, duplicate-initialization, zero, negative, unknown, overspend, and empty-source requests fail closed / 未初始化、重复初始化、零值、负值、未知、透支和空来源请求失败关闭", uninitialized_rejected and uninitialized_clean and negative_initial_rejected and initialized and rejected and unchanged and _assert_ledger(service, [EconomyTransaction.TYPE_INITIAL_BALANCE], [100], [&"run_fail_closed"], 100), "Every rejected public call is sampled by balance and immutable snapshot length before and after the request.", "balance=%d transactions=%d" % [service.get_balance(), service.get_transaction_count()], "This does not define UI cancellation messaging or player-visible affordability feedback.")


func _validate_prepared_transaction_contract() -> void:
	var service: EconomyService = EconomyService.new()
	var initialized: bool = service.begin_run(100, &"prepared_run")
	var signal_counter: Array[int] = [0]
	service.balance_changed.connect(func(_new_balance: int, _old_balance: int) -> void: signal_counter[0] += 1)
	var build: EconomyReservation = service.prepare_transaction(EconomyTransaction.TYPE_BUILD_SPEND, 40, &"prepared_build")
	var prepare_unchanged: bool = build != null and service.get_balance() == 100 and service.get_transaction_count() == 1 and signal_counter[0] == 0 and service.get_available_balance() == 60
	var source_and_funds_guarded: bool = not service.try_build_spend(40, &"prepared_build") and not service.try_upgrade_spend(61, &"direct_over_reserved")
	var upgrade: EconomyReservation = service.prepare_transaction(EconomyTransaction.TYPE_UPGRADE_SPEND, 60, &"prepared_upgrade")
	var aggregate_guarded: bool = upgrade != null and service.get_available_balance() == 0 and service.prepare_transaction(EconomyTransaction.TYPE_BUILD_SPEND, 1, &"over_reserved") == null
	var cancelled: bool = service.cancel_prepared_transaction(build)
	var cancel_unchanged: bool = cancelled and service.get_balance() == 100 and service.get_transaction_count() == 1 and signal_counter[0] == 0 and not service.cancel_prepared_transaction(build) and not service.commit_prepared_transaction(build)
	var reused: EconomyReservation = service.prepare_transaction(EconomyTransaction.TYPE_BUILD_SPEND, 40, &"prepared_build")
	var committed: bool = reused != null and service.commit_prepared_transaction(reused)
	var commit_once: bool = committed and service.get_balance() == 60 and service.get_transaction_count() == 2 and signal_counter[0] == 1 and not service.commit_prepared_transaction(reused) and not service.cancel_prepared_transaction(reused)
	var signals_after_commit: int = signal_counter[0]
	var other: EconomyService = EconomyService.new()
	var other_ready: bool = other.begin_run(100, &"other_run")
	var cross_rejected: bool = not other.commit_prepared_transaction(upgrade) and not other.cancel_prepared_transaction(upgrade)
	var old_run: EconomyReservation = service.prepare_transaction(EconomyTransaction.TYPE_SELL_REFUND, 5, &"old_run_refund")
	var new_run: bool = service.start_new_run(7, &"replacement_run")
	var old_invalid: bool = old_run != null and new_run and not service.commit_prepared_transaction(old_run) and not service.cancel_prepared_transaction(old_run)
	_assert_result("Prepared transactions reserve funds and sources, cancel without effects, commit once, and expire across services and runs / 预留交易锁定资金来源、无副作用取消、单次提交并跨服务跨单局失效", initialized and prepare_unchanged and source_and_funds_guarded and aggregate_guarded and cancel_unchanged and reused != null and committed and commit_once and other_ready and cross_rejected and old_invalid and _assert_ledger(service, [EconomyTransaction.TYPE_INITIAL_BALANCE], [7], [&"replacement_run"], 7), "Signal count, public balance, available balance, immutable ledger, reservation identity, two services, and a new run are sampled independently.", "prepared=%s aggregate=%s cancelled=%s committed=%s commit_signals=%d cross=%s old_invalid=%s" % [prepare_unchanged, aggregate_guarded, cancel_unchanged, commit_once, signals_after_commit, cross_rejected, old_invalid], "This does not prove Demo gameplay operations or player-visible HUD behavior.")


func _validate_instance_isolation() -> void:
	var first: EconomyService = EconomyService.new()
	var second: EconomyService = EconomyService.new()
	var first_ready: bool = first.begin_run(100, &"first_run")
	var second_ready: bool = second.begin_run(7, &"second_run")
	var first_changed: bool = first.try_build_spend(40, &"first_tower")
	var second_unchanged: bool = second.get_balance() == 7 and second.get_transaction_count() == 1
	var second_changed: bool = second.try_kill_reward(5, &"second_enemy")
	var first_unchanged: bool = first.get_balance() == 60 and first.get_transaction_count() == 2
	_assert_result("Two EconomyService instances isolate balance and transaction history / 两个EconomyService实例隔离余额与交易历史", first_ready and second_ready and first_changed and second_unchanged and second_changed and first_unchanged and _assert_ledger(first, [EconomyTransaction.TYPE_INITIAL_BALANCE, EconomyTransaction.TYPE_BUILD_SPEND], [100, -40], [&"first_run", &"first_tower"], 60) and _assert_ledger(second, [EconomyTransaction.TYPE_INITIAL_BALANCE, EconomyTransaction.TYPE_KILL_REWARD], [7, 5], [&"second_run", &"second_enemy"], 12), "Parallel instances expose separate public snapshots and balances, each recomputed independently.", "first=%d/%d second=%d/%d" % [first.get_balance(), first.get_transaction_count(), second.get_balance(), second.get_transaction_count()], "This does not wire scene unloading or Restart to formal gameplay lifecycle owners.")


func _validate_clear_run_lifecycle() -> void:
	var service: EconomyService = EconomyService.new()
	var seeded: bool = service.begin_run(100, &"old_run") and service.try_build_spend(40, &"old_build")
	service.clear_run()
	var cleared: bool = seeded and not service.is_initialized() and service.get_balance() == 0 and service.get_transaction_count() == 0 and service.get_transaction_snapshots().is_empty()
	_assert_result("Clear-run removes all current transaction state / 清理单局移除当前全部交易状态", cleared, "The post-clear public balance, initialization flag, and immutable snapshot are sampled independently.", "initialized=%s balance=%d transactions=%d" % [service.is_initialized(), service.get_balance(), service.get_transaction_count()], "This does not implement formal Restart or scene-unload callers.")


func _validate_start_new_run_atomic_lifecycle() -> void:
	var service: EconomyService = EconomyService.new()
	var seeded: bool = service.begin_run(100, &"reusable_run_source") and service.try_build_spend(40, &"old_build_source")
	var old_balance: int = service.get_balance()
	var old_snapshots: Array[EconomyTransaction] = service.get_transaction_snapshots()
	var rejected_negative: bool = not service.start_new_run(-1, &"new_run_negative")
	var negative_preserved: bool = _matches_snapshot(service, old_balance, old_snapshots)
	var rejected_empty_source: bool = not service.start_new_run(7, &"")
	var empty_source_preserved: bool = _matches_snapshot(service, old_balance, old_snapshots)
	var rebuilt_with_reused_source: bool = service.start_new_run(7, &"reusable_run_source")
	var isolated_new_run: bool = _assert_ledger(service, [EconomyTransaction.TYPE_INITIAL_BALANCE], [7], [&"reusable_run_source"], 7)
	_assert_result("Start-new-run validates before clearing, preserves rejected state, and permits old-run source reuse / 开启新局先校验、保留被拒绝状态并允许复用旧局来源", seeded and rejected_negative and negative_preserved and rejected_empty_source and empty_source_preserved and rebuilt_with_reused_source and isolated_new_run, "A captured balance plus every immutable transaction field is compared after each invalid start request; the succeeding new domain is independently recomputed from its sole initial record.", "old=%d/%d negative_preserved=%s empty_source_preserved=%s new=%d/%d reused_source=%s" % [old_balance, old_snapshots.size(), negative_preserved, empty_source_preserved, service.get_balance(), service.get_transaction_count(), rebuilt_with_reused_source], "This does not wire formal Restart, scene unload, or Demo lifecycle callers.")


func _assert_ledger(service: EconomyService, expected_types: Array[StringName], expected_deltas: Array[int], expected_sources: Array[StringName], expected_balance: int) -> bool:
	var snapshots: Array[EconomyTransaction] = service.get_transaction_snapshots()
	if snapshots.size() != expected_types.size() or expected_types.size() != expected_deltas.size() or expected_types.size() != expected_sources.size():
		return false
	var recomputed_balance: int = 0
	for index: int in snapshots.size():
		var transaction: EconomyTransaction = snapshots[index]
		var expected_delta: int = expected_deltas[index]
		var expected_amount: int = absi(expected_delta)
		if transaction.sequence != index + 1 or transaction.transaction_type != expected_types[index] or transaction.amount != expected_amount or transaction.balance_delta != expected_delta or transaction.balance_before != recomputed_balance or transaction.source_id != expected_sources[index]:
			return false
		recomputed_balance += expected_delta
		if transaction.balance_after != recomputed_balance:
			return false
	return recomputed_balance == expected_balance and service.get_balance() == expected_balance


func _matches_snapshot(service: EconomyService, expected_balance: int, expected_snapshots: Array[EconomyTransaction]) -> bool:
	if service.get_balance() != expected_balance:
		return false
	var actual_snapshots: Array[EconomyTransaction] = service.get_transaction_snapshots()
	if actual_snapshots.size() != expected_snapshots.size():
		return false
	for index: int in actual_snapshots.size():
		var actual: EconomyTransaction = actual_snapshots[index]
		var expected: EconomyTransaction = expected_snapshots[index]
		if actual.sequence != expected.sequence or actual.transaction_type != expected.transaction_type or actual.amount != expected.amount or actual.balance_delta != expected.balance_delta or actual.balance_before != expected.balance_before or actual.balance_after != expected.balance_after or actual.source_id != expected.source_id:
			return false
	return true


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			return raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()
	return ""


func _assert_result(target: String, passed: bool, independent_basis: String, evidence: String, does_not_prove: String) -> void:
	var result_line: String = "[%s] %s\nIndependent basis: %s\nEvidence: %s\nDoes not prove: %s\n" % ["PASS" if passed else "FAIL", target, independent_basis, evidence, does_not_prove]
	_result_lines.append(result_line)
	if passed:
		_pass_count += 1
	else:
		_fail_count += 1
	print("%s: %s :: %s" % ["PASS" if passed else "FAIL", target, evidence])


func _write_reports() -> bool:
	if _output_dir.is_empty():
		return false
	var results_file: FileAccess = FileAccess.open(_output_dir.path_join("results.txt"), FileAccess.WRITE)
	var command_log_file: FileAccess = FileAccess.open(_output_dir.path_join("command_log.txt"), FileAccess.WRITE)
	var review_file: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	if results_file == null or command_log_file == null or review_file == null:
		return false
	var report: String = "CH01 C1 EconomyService Foundation\ntests=%d pass=%d fail=%d\n\n%s" % [_pass_count + _fail_count, _pass_count, _fail_count, "\n".join(_result_lines)]
	results_file.store_string(report)
	command_log_file.store_string(report)
	review_file.store_string("# CH01-C1 EconomyService Foundation validation\n\n- Scope: isolated run-scoped single-currency service; no Demo, HUD, profile calculation, persistence, or scene lifecycle integration.\n- Result: %d/%d PASS.\n- Independent oracle: public immutable transaction snapshots are recomputed by this validator from signed deltas and before/after balances.\n\n%s" % [_pass_count, _pass_count + _fail_count, "\n".join(_result_lines)])
	results_file.close()
	command_log_file.close()
	review_file.close()
	return FileAccess.file_exists(_output_dir.path_join("results.txt")) and FileAccess.file_exists(_output_dir.path_join("command_log.txt")) and FileAccess.file_exists(_output_dir.path_join("review.md"))

