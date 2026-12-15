extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-b1-shared-stat-output="

var _results: Array[Dictionary] = []
var _output_dir: String = ""


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var directory_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable B1 output directory is writable / B1稳定输出目录可写", directory_ready, "Validation writes reports outside Resources under test.", "output=%s" % _output_dir, "Directory access does not prove stat settlement.")
	if directory_ready:
		_validate_shared_stat_contract()
		_validate_numeric_status_contract()
		_validate_settlement_order_and_clamp()
		_validate_negative_modifiers()
		_validate_determinism()
		_validate_duplicate_source_rejection()
		_validate_invalid_fields_fail_closed()
		_validate_unit_isolation()
	var reports_written: bool = _write_reports()
	var passed: bool = directory_ready and reports_written and _failure_count() == 0
	print("CH01_B1_SHARED_STAT_CONTRACTS tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_shared_stat_contract() -> void:
	var block: UnitStatBlock = _make_valid_block(&"tower_alpha")
	var resolved_ids: Array[StringName] = []
	for stat_id: StringName in SharedStatDefinition.SUPPORTED_STAT_IDS:
		if not is_nan(block.resolve_value(stat_id)):
			resolved_ids.append(stat_id)
	_assert_result("Seven shared stat definitions resolve from one unit-local block / 七项共享属性从一个单位本地属性表解析", block.is_valid() and resolved_ids == SharedStatDefinition.SUPPORTED_STAT_IDS, "The validation enumerates the fixed public stat-id set and observes resolved values from a separate UnitStatBlock.", "unit=%s resolved=%s" % [block.unit_id, resolved_ids], "This does not connect the new contract to Demo runtime profiles.")


func _validate_numeric_status_contract() -> void:
	var status_blocks_valid: bool = true
	var observed_statuses: Array[StringName] = []
	for numeric_status: StringName in SharedStatDefinition.SUPPORTED_NUMERIC_STATUSES:
		var block: UnitStatBlock = _make_valid_block(&"status_%s" % numeric_status)
		block.stat_definitions[0].numeric_status = String(numeric_status)
		var modifier: PermanentStatModifier = _make_modifier(&"status_source_%s" % numeric_status, SharedStatDefinition.STAT_ATTACK_DAMAGE, 1.0, 0.0)
		modifier.numeric_status = String(numeric_status)
		block.permanent_modifiers = [modifier]
		status_blocks_valid = status_blocks_valid and block.is_valid() and not is_nan(block.resolve_value(SharedStatDefinition.STAT_ATTACK_DAMAGE))
		observed_statuses.append(numeric_status)
	var unknown_block: UnitStatBlock = _make_valid_block(&"unknown_status")
	unknown_block.stat_definitions[0].numeric_status = "unknown_status"
	var unknown_modifier: PermanentStatModifier = _make_modifier(&"unknown_source", SharedStatDefinition.STAT_ATTACK_DAMAGE, 1.0, 0.0)
	unknown_modifier.numeric_status = "unknown_status"
	var current_fixture: UnitStatBlock = _make_valid_block(&"current_test_fixture")
	var current_fixture_modifier: PermanentStatModifier = _make_modifier(&"current_test_source", SharedStatDefinition.STAT_ATTACK_DAMAGE, 1.0, 0.0)
	current_fixture.permanent_modifiers = [current_fixture_modifier]
	var current_fixture_is_test_value: bool = true
	for definition: SharedStatDefinition in current_fixture.stat_definitions:
		current_fixture_is_test_value = current_fixture_is_test_value and definition.numeric_status == String(SharedStatDefinition.NUMERIC_STATUS_TEST_VALUE)
	_assert_result("Three formal numeric statuses pass while unknown status fails closed / 三种正式数值状态通过且未知状态失败关闭", status_blocks_valid and observed_statuses == SharedStatDefinition.SUPPORTED_NUMERIC_STATUSES and not unknown_block.is_valid() and not unknown_modifier.is_valid() and current_fixture.is_valid() and current_fixture_is_test_value and current_fixture_modifier.numeric_status == String(SharedStatDefinition.NUMERIC_STATUS_TEST_VALUE), "Valid status blocks resolve through UnitStatBlock; separately constructed unknown-status definition and modifier are rejected before resolution.", "accepted=%s unknown_definition=%s unknown_modifier=%s current_fixture=test_value" % [observed_statuses, unknown_block.is_valid(), unknown_modifier.is_valid()], "This does not promote any current Ch01 gameplay value beyond test_value.")


func _validate_settlement_order_and_clamp() -> void:
	var block: UnitStatBlock = _make_valid_block(&"tower_beta")
	block.stat_definitions[1].base_value = 10.0
	block.stat_definitions[1].clamp_minimum = 1.0
	block.stat_definitions[1].clamp_maximum = 40.0
	block.permanent_modifiers = [_make_modifier(&"lv2_upgrade", SharedStatDefinition.STAT_ATTACK_DAMAGE, 15.0, 1.0)]
	var observed: float = block.resolve_value(SharedStatDefinition.STAT_ATTACK_DAMAGE)
	var expected: float = _manual_settlement(10.0, 15.0, 1.0, 1.0, 40.0)
	_assert_result("Settlement follows base then additive then percentage then clamp / 结算遵循基础值后加减后百分比后限制", block.is_valid() and is_equal_approx(observed, expected) and is_equal_approx(observed, 40.0), "An independent arithmetic calculation verifies the ordered transform and final clamp.", "base=10 additive=15 percent=1.0 expected=%.1f observed=%.1f" % [expected, observed], "This does not authorize stacking or temporary effects.")


func _validate_negative_modifiers() -> void:
	var block: UnitStatBlock = _make_valid_block(&"hero_alpha")
	block.stat_definitions[5].base_value = 10.0
	block.stat_definitions[5].clamp_minimum = 2.0
	block.stat_definitions[5].clamp_maximum = 30.0
	block.permanent_modifiers = [_make_modifier(&"cooldown_training", SharedStatDefinition.STAT_COOLDOWN_DURATION, -20.0, -0.5)]
	var observed: float = block.resolve_value(SharedStatDefinition.STAT_COOLDOWN_DURATION)
	var expected: float = _manual_settlement(10.0, -20.0, -0.5, 2.0, 30.0)
	_assert_result("Negative additive and percentage effects clamp safely / 负加减与负百分比修正安全限制", block.is_valid() and is_equal_approx(observed, expected) and is_equal_approx(observed, 2.0), "Independent arithmetic confirms negative values are transformed before the configured lower clamp.", "base=10 additive=-20 percent=-0.5 expected=%.1f observed=%.1f" % [expected, observed], "This does not change the current 10-second Hero cooldown.")


func _validate_determinism() -> void:
	var first: UnitStatBlock = _make_valid_block(&"enemy_first")
	var second: UnitStatBlock = _make_valid_block(&"enemy_second")
	first.permanent_modifiers = [_make_modifier(&"speed_source", SharedStatDefinition.STAT_MOVE_SPEED, 12.0, 0.1), _make_modifier(&"range_source", SharedStatDefinition.STAT_ATTACK_RANGE, -10.0, 0.25)]
	second.permanent_modifiers = [_make_modifier(&"range_source", SharedStatDefinition.STAT_ATTACK_RANGE, -10.0, 0.25), _make_modifier(&"speed_source", SharedStatDefinition.STAT_MOVE_SPEED, 12.0, 0.1)]
	var first_speed: float = first.resolve_value(SharedStatDefinition.STAT_MOVE_SPEED)
	var second_speed: float = second.resolve_value(SharedStatDefinition.STAT_MOVE_SPEED)
	var first_range: float = first.resolve_value(SharedStatDefinition.STAT_ATTACK_RANGE)
	var second_range: float = second.resolve_value(SharedStatDefinition.STAT_ATTACK_RANGE)
	_assert_result("Modifier list order is deterministic without multi-source composition / 修正列表顺序确定且不支持多来源叠加", first.is_valid() and second.is_valid() and is_equal_approx(first_speed, second_speed) and is_equal_approx(first_range, second_range), "Two independently allocated blocks contain the same one-per-stat effects in opposite array order.", "speed=%.2f/%.2f range=%.2f/%.2f" % [first_speed, second_speed, first_range, second_range], "This does not permit two modifiers for one stat.")


func _validate_duplicate_source_rejection() -> void:
	var block: UnitStatBlock = _make_valid_block(&"tower_duplicate")
	block.permanent_modifiers = [_make_modifier(&"same_source", SharedStatDefinition.STAT_ATTACK_DAMAGE, 1.0, 0.0), _make_modifier(&"same_source", SharedStatDefinition.STAT_ATTACK_RANGE, 1.0, 0.0)]
	_assert_result("Duplicate permanent source_id fails closed / 重复永久source_id失败关闭", not block.is_valid() and is_nan(block.resolve_value(SharedStatDefinition.STAT_ATTACK_DAMAGE)), "A unit-local block with two otherwise valid effects sharing source_id is evaluated externally through its failed resolved value.", "valid=%s resolved_is_nan=%s" % [block.is_valid(), is_nan(block.resolve_value(SharedStatDefinition.STAT_ATTACK_DAMAGE))], "This does not define cross-unit source uniqueness.")


func _validate_invalid_fields_fail_closed() -> void:
	var invalid_stat: SharedStatDefinition = _make_definition(SharedStatDefinition.STAT_MAX_HEALTH, 10.0)
	invalid_stat.stat_id = "unsupported_stat"
	var invalid_modifier: PermanentStatModifier = _make_modifier(&"bad", SharedStatDefinition.STAT_ATTACK_DAMAGE, 0.0, 0.0)
	var duplicate_stat_block: UnitStatBlock = _make_valid_block(&"duplicate_stat")
	duplicate_stat_block.stat_definitions[5].stat_id = String(SharedStatDefinition.STAT_MOVE_SPEED)
	var multi_modifier_block: UnitStatBlock = _make_valid_block(&"multi_modifier")
	multi_modifier_block.permanent_modifiers = [_make_modifier(&"one", SharedStatDefinition.STAT_ATTACK_DAMAGE, 1.0, 0.0), _make_modifier(&"two", SharedStatDefinition.STAT_ATTACK_DAMAGE, 2.0, 0.0)]
	_assert_result("Invalid stat fields and unsupported multi-source composition fail closed / 非法属性字段与不支持的多来源组合失败关闭", not invalid_stat.is_valid() and not invalid_modifier.is_valid() and not duplicate_stat_block.is_valid() and not multi_modifier_block.is_valid() and is_nan(multi_modifier_block.resolve_value(SharedStatDefinition.STAT_ATTACK_DAMAGE)), "Invalid enum, no-op effect, duplicate base stat, and two sources on one stat are independently constructed before resolution.", "invalid_stat=%s invalid_modifier=%s duplicate_stat=%s multi_modifier=%s" % [invalid_stat.is_valid(), invalid_modifier.is_valid(), duplicate_stat_block.is_valid(), multi_modifier_block.is_valid()], "This does not introduce armor or stacking support.")


func _validate_unit_isolation() -> void:
	var original: UnitStatBlock = _make_valid_block(&"tower_original")
	original.permanent_modifiers = [_make_modifier(&"damage_upgrade", SharedStatDefinition.STAT_ATTACK_DAMAGE, 2.0, 0.0)]
	var copy: UnitStatBlock = original.duplicate_for_unit(&"tower_copy")
	var original_value: float = original.resolve_value(SharedStatDefinition.STAT_ATTACK_DAMAGE)
	copy.permanent_modifiers[0].additive_value = 9.0
	var copied_value: float = copy.resolve_value(SharedStatDefinition.STAT_ATTACK_DAMAGE)
	var preserved_original: float = original.resolve_value(SharedStatDefinition.STAT_ATTACK_DAMAGE)
	_assert_result("Deep duplicated unit blocks remain isolated / 深复制单位属性表保持隔离", original.is_valid() and copy != null and copy.is_valid() and original.unit_id != copy.unit_id and is_equal_approx(original_value, preserved_original) and not is_equal_approx(preserved_original, copied_value), "A deep duplicate is mutated after creation, then both units are resolved through separate blocks.", "original=%.1f copy=%.1f source=%s" % [preserved_original, copied_value, copy.permanent_modifiers[0].source_id], "This does not connect instance duplication to current Demo runtime.")


func _make_valid_block(unit_id: StringName) -> UnitStatBlock:
	var block: UnitStatBlock = UnitStatBlock.new()
	block.unit_id = unit_id
	block.stat_definitions = [
		_make_definition(SharedStatDefinition.STAT_MAX_HEALTH, 100.0),
		_make_definition(SharedStatDefinition.STAT_ATTACK_DAMAGE, 10.0),
		_make_definition(SharedStatDefinition.STAT_ATTACK_INTERVAL, 1.0),
		_make_definition(SharedStatDefinition.STAT_ATTACK_RANGE, 220.0),
		_make_definition(SharedStatDefinition.STAT_MOVE_SPEED, 100.0),
		_make_definition(SharedStatDefinition.STAT_COOLDOWN_DURATION, 10.0),
		_make_definition(SharedStatDefinition.STAT_ARMOR_MAX, 0.0),
	]
	return block


func _make_definition(stat_id: StringName, base_value: float) -> SharedStatDefinition:
	var definition: SharedStatDefinition = SharedStatDefinition.new()
	definition.stat_id = String(stat_id)
	definition.base_value = base_value
	definition.clamp_minimum = 0.0
	definition.clamp_maximum = 100000.0
	return definition


func _make_modifier(source_id: StringName, stat_id: StringName, additive_value: float, percentage_delta: float) -> PermanentStatModifier:
	var modifier: PermanentStatModifier = PermanentStatModifier.new()
	modifier.source_id = source_id
	modifier.stat_id = String(stat_id)
	modifier.additive_value = additive_value
	modifier.percentage_delta = percentage_delta
	return modifier


func _manual_settlement(base_value: float, additive_value: float, percentage_delta: float, clamp_minimum: float, clamp_maximum: float) -> float:
	return clampf((base_value + additive_value) * (1.0 + percentage_delta), clamp_minimum, clamp_maximum)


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
	json_file.store_string(JSON.stringify(summary, "\t"))
	json_file.close()
	var review: String = "# CH01 B1 Shared Stat Contracts / Ch01 B1 共享属性合同\n\n"
	review += "- Scope / 范围: Resource-only B1 contract; no Demo runtime migration. / 仅Resource合同；不迁移Demo运行。\n"
	review += "- Result / 结果: %d/%d PASS.\n\n" % [_pass_count(), _results.size()]
	for result: Dictionary in _results:
		log_file.store_line("[%s] %s :: %s" % ["PASS" if bool(result.get("passed", false)) else "FAIL", String(result.get("target", "")), String(result.get("evidence", ""))])
		review += "## %s\n\n- Independent basis / 独立依据: %s\n- Evidence / 证据: %s\n- Does not prove / 不证明: %s\n\n" % [String(result.get("target", "")), String(result.get("independent_basis", "")), String(result.get("evidence", "")), String(result.get("does_not_prove", ""))]
	log_file.close()
	review_file.store_string(review)
	review_file.close()
	return FileAccess.file_exists(_output_dir.path_join("results.json")) and FileAccess.file_exists(_output_dir.path_join("command_log.txt")) and FileAccess.file_exists(_output_dir.path_join("review.md"))

