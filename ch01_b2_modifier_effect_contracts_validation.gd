extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-b2-modifier-effect-output="
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const HERO_DEPLOY_INTERVAL_MODIFIER: TemporaryStatModifier = preload("res://ch01_b2_hero_deploy_attack_interval_modifier.tres")

var _output_dir: String = ""
var _results: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var directory_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable B2 output directory is writable / B2稳定输出目录可写", directory_ready, "Reports are written outside the Resources under test.", "output=%s" % _output_dir, "Directory access does not prove modifier behavior.")
	if directory_ready:
		_validate_hero_effect_timeline()
		_validate_replacement_without_stacking()
		_validate_lifecycle_clear_reasons()
		_validate_invalid_contracts_fail_closed()
		_validate_unit_isolation()
		_validate_b1_baseline_is_unchanged()
	var reports_written: bool = _write_reports()
	var passed: bool = directory_ready and reports_written and _failure_count() == 0
	print("CH01_B2_MODIFIER_EFFECT_CONTRACTS tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_hero_effect_timeline() -> void:
	var runtime: TemporaryModifierRuntime = _make_runtime()
	var triggered: bool = runtime.trigger(HERO_DEPLOY_INTERVAL_MODIFIER)
	var before_delay: float = runtime.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL)
	var pending_advance: bool = runtime.advance(0.999)
	var still_pending: bool = runtime.get_effect_state(HERO_DEPLOY_INTERVAL_MODIFIER.source_id) == TemporaryModifierRuntime.EffectState.PENDING
	var before_activation: float = runtime.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL)
	var activation_advance: bool = runtime.advance(0.001)
	var active_value: float = runtime.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL)
	var active_state: bool = runtime.get_effect_state(HERO_DEPLOY_INTERVAL_MODIFIER.source_id) == TemporaryModifierRuntime.EffectState.ACTIVE
	var almost_expired: bool = runtime.advance(4.999)
	var value_before_expiry: float = runtime.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL)
	var expiry_advance: bool = runtime.advance(0.001)
	var restored_value: float = runtime.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL)
	_assert_result("Hero deployment modifier waits 1s, halves interval for 5s, then expires / 英雄部署修正在1秒后生效5秒并恢复", triggered and pending_advance and still_pending and activation_advance and active_state and almost_expired and expiry_advance and is_equal_approx(before_delay, 0.8) and is_equal_approx(before_activation, 0.8) and is_equal_approx(active_value, 0.4) and is_equal_approx(value_before_expiry, 0.4) and is_equal_approx(restored_value, 0.8) and runtime.get_effect_count() == 0, "The real hero profile supplies the independent 0.8-second B1 baseline; manual time boundaries are compared with the immutable test-value effect contract.", "before=%.3f active=%.3f restored=%.3f elapsed=%.3f" % [before_activation, active_value, restored_value, runtime.get_elapsed_seconds()], "This does not connect the effect to HeroCardManager or the Demo timer loop.")


func _validate_replacement_without_stacking() -> void:
	var runtime: TemporaryModifierRuntime = _make_runtime()
	var first_trigger: bool = runtime.trigger(HERO_DEPLOY_INTERVAL_MODIFIER)
	runtime.advance(1.0)
	var first_active_value: float = runtime.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL)
	runtime.advance(2.0)
	var replacement_trigger: bool = runtime.trigger(HERO_DEPLOY_INTERVAL_MODIFIER)
	var replacement_pending_value: float = runtime.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL)
	runtime.advance(1.0)
	var replacement_active_value: float = runtime.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL)
	var competing_modifier: TemporaryStatModifier = HERO_DEPLOY_INTERVAL_MODIFIER.duplicate_deep() as TemporaryStatModifier
	if competing_modifier != null:
		competing_modifier.source_id = &"competing_attack_interval_source"
	var competing_rejected: bool = competing_modifier != null and not runtime.trigger(competing_modifier)
	_assert_result("Repeated source replaces one temporary effect and rejects cross-source stacking / 重复来源替换单个临时效果并拒绝跨来源叠层", first_trigger and replacement_trigger and competing_rejected and is_equal_approx(first_active_value, 0.4) and is_equal_approx(replacement_pending_value, 0.8) and is_equal_approx(replacement_active_value, 0.4) and runtime.get_effect_count() == 1, "A second trigger restarts the same source's delay, while a distinct source targeting the same stat is offered to the isolated runtime and rejected.", "first=%.3f replacement_pending=%.3f replacement_active=%.3f count=%d" % [first_active_value, replacement_pending_value, replacement_active_value, runtime.get_effect_count()], "This does not authorize future multi-source composition.")


func _validate_lifecycle_clear_reasons() -> void:
	var all_reasons_clear: bool = true
	var observed_reasons: Array[StringName] = []
	for clear_reason: StringName in TemporaryStatModifier.SUPPORTED_CLEAR_REASONS:
		var runtime: TemporaryModifierRuntime = _make_runtime()
		var triggered: bool = runtime.trigger(HERO_DEPLOY_INTERVAL_MODIFIER)
		runtime.advance(1.0)
		var cleared: bool = runtime.clear_for_reason(clear_reason)
		var restored: bool = is_equal_approx(runtime.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL), 0.8)
		all_reasons_clear = all_reasons_clear and triggered and cleared and restored and runtime.get_effect_count() == 0
		observed_reasons.append(clear_reason)
	_assert_result("Temporary contract explicitly clears on death, restart, results, and scene unload / 临时合同明确覆盖死亡、重开、结算与场景卸载清除", all_reasons_clear and observed_reasons == TemporaryStatModifier.SUPPORTED_CLEAR_REASONS, "Each supported lifecycle reason independently clears a newly activated effect and the resolved interval is observed to return to the hero profile baseline.", "reasons=%s" % [observed_reasons], "This does not wire those lifecycle calls into formal Demo owners.")


func _validate_invalid_contracts_fail_closed() -> void:
	var unknown_status: TemporaryStatModifier = HERO_DEPLOY_INTERVAL_MODIFIER.duplicate_deep() as TemporaryStatModifier
	var invalid_stat: TemporaryStatModifier = HERO_DEPLOY_INTERVAL_MODIFIER.duplicate_deep() as TemporaryStatModifier
	var invalid_duration: TemporaryStatModifier = HERO_DEPLOY_INTERVAL_MODIFIER.duplicate_deep() as TemporaryStatModifier
	var invalid_clear_reason: TemporaryStatModifier = HERO_DEPLOY_INTERVAL_MODIFIER.duplicate_deep() as TemporaryStatModifier
	if unknown_status != null:
		unknown_status.numeric_status = "unknown_status"
	if invalid_stat != null:
		invalid_stat.target_stat_id = "unsupported_stat"
	if invalid_duration != null:
		invalid_duration.active_duration_seconds = 0.0
	if invalid_clear_reason != null:
		invalid_clear_reason.clear_on_reasons[0] = &"unknown_clear_reason"
	var runtime: TemporaryModifierRuntime = _make_runtime()
	var no_fallback: bool = is_equal_approx(runtime.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL), 0.8)
	var rejected: bool = unknown_status != null and invalid_stat != null and invalid_duration != null and invalid_clear_reason != null and not runtime.trigger(unknown_status) and not runtime.trigger(invalid_stat) and not runtime.trigger(invalid_duration) and not runtime.trigger(invalid_clear_reason)
	_assert_result("Invalid status, target, duration, and clear contract fail closed / 非法状态、目标、时长与清除合同失败关闭", rejected and no_fallback and runtime.get_effect_count() == 0, "Malformed independent Resource clones are passed to the runtime entry point, while the real hero baseline remains observable without a temporary fallback.", "unknown=%s stat=%s duration=%s clear=%s count=%d" % [unknown_status.is_valid() if unknown_status != null else false, invalid_stat.is_valid() if invalid_stat != null else false, invalid_duration.is_valid() if invalid_duration != null else false, invalid_clear_reason.is_valid() if invalid_clear_reason != null else false, runtime.get_effect_count()], "This does not provide a player-facing configuration repair flow.")


func _validate_unit_isolation() -> void:
	var affected_runtime: TemporaryModifierRuntime = _make_runtime()
	var unaffected_runtime: TemporaryModifierRuntime = _make_runtime()
	var triggered: bool = affected_runtime.trigger(HERO_DEPLOY_INTERVAL_MODIFIER)
	affected_runtime.advance(1.0)
	var affected_value: float = affected_runtime.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL)
	var unaffected_value: float = unaffected_runtime.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL)
	_assert_result("Temporary effects remain unit-local / 临时效果保持单位本地隔离", triggered and is_equal_approx(affected_value, 0.4) and is_equal_approx(unaffected_value, 0.8) and unaffected_runtime.get_effect_count() == 0, "Two separately configured runtimes receive deep-cloned hero stat blocks; only one receives the effect trigger.", "affected=%.3f unaffected=%.3f" % [affected_value, unaffected_value], "This does not implement any cross-unit aura or shared run state.")


func _validate_b1_baseline_is_unchanged() -> void:
	var block: UnitStatBlock = HERO_PROFILE.shared_stat_block
	var all_test_values: bool = block != null and block.is_valid()
	if block != null:
		for definition: SharedStatDefinition in block.stat_definitions:
			all_test_values = all_test_values and definition != null and definition.numeric_status == "test_value"
	_assert_result("B2 fixture reads B1 without mutating its permanent shared-stat baseline / B2夹具读取B1而不改写其永久共享属性基线", all_test_values and block.permanent_modifiers.is_empty() and is_equal_approx(block.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL), 0.8), "The formal hero profile and its B1 UnitStatBlock are inspected after all isolated runtime tests.", "baseline=%.3f permanent_modifiers=%d" % [block.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL), block.permanent_modifiers.size()], "This does not substitute for the separate B1 regression suite.")


func _make_runtime() -> TemporaryModifierRuntime:
	var profile_copy: HeroCardProfile = HERO_PROFILE.duplicate_deep() as HeroCardProfile
	var runtime: TemporaryModifierRuntime = TemporaryModifierRuntime.new()
	var configured: bool = profile_copy != null and runtime.configure(profile_copy.shared_stat_block)
	if not configured:
		push_error("B2 validation fixture could not configure a cloned hero UnitStatBlock.")
	return runtime


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			return raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()
	return ""


func _assert_result(target: String, passed: bool, independent_basis: String, evidence: String, does_not_prove: String) -> void:
	_results.append({"target": target, "passed": passed, "independent_basis": independent_basis, "evidence": evidence, "does_not_prove": does_not_prove})
	print("%s: %s :: %s" % ["PASS" if passed else "FAIL", target, evidence])


func _failure_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		count += 0 if bool(result.get("passed", false)) else 1
	return count


func _pass_count() -> int:
	return _results.size() - _failure_count()


func _write_reports() -> bool:
	if _output_dir.is_empty():
		return false
	var summary: Dictionary = {"tests": _results.size(), "pass": _pass_count(), "fail": _failure_count(), "results": _results}
	var json_file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	var log_file: FileAccess = FileAccess.open(_output_dir.path_join("command_log.txt"), FileAccess.WRITE)
	var review_file: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	if json_file == null or log_file == null or review_file == null:
		return false
	json_file.store_string(JSON.stringify(summary, "\n"))
	json_file.close()
	var review: String = "# CH01 B2 Modifier Effect Contracts / Ch01 B2 修正效果合同\n\n"
	review += "- Scope / 范围: Isolated unit-local temporary modifier contract only; no Demo lifecycle integration. / 仅隔离的单位本地临时修正合同；不接入Demo生命周期。\n"
	review += "- Result / 结果: %d/%d PASS.\n\n" % [_pass_count(), _results.size()]
	for result: Dictionary in _results:
		log_file.store_line("[%s] %s :: %s" % ["PASS" if bool(result.get("passed", false)) else "FAIL", String(result.get("target", "")), String(result.get("evidence", ""))])
		review += "## %s\n\n- Independent basis / 独立依据: %s\n- Evidence / 证据: %s\n- Does not prove / 不证明: %s\n\n" % [String(result.get("target", "")), String(result.get("independent_basis", "")), String(result.get("evidence", "")), String(result.get("does_not_prove", ""))]
	log_file.close()
	review_file.store_string(review)
	review_file.close()
	return FileAccess.file_exists(_output_dir.path_join("results.json")) and FileAccess.file_exists(_output_dir.path_join("command_log.txt")) and FileAccess.file_exists(_output_dir.path_join("review.md"))

