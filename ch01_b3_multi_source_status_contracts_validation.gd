extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-b3-multi-source-status-output="
const TOWER_LV2_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv2_profile.tres")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const HERO_B2_MODIFIER: TemporaryStatModifier = preload("res://ch01_b2_hero_deploy_attack_interval_modifier.tres")

var _output_dir: String = ""
var _results: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var directory_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable B3.1 output directory is writable / B3.1稳定输出目录可写", directory_ready, "Reports are written outside the Resources under test.", "output=%s" % _output_dir, "Directory access does not prove status contracts.")
	if directory_ready:
		_validate_effect_profile_contract()
		_validate_multi_source_recalculation()
		_validate_target_effect_identity()
		_validate_replace_policy()
		_validate_refresh_policy()
		_validate_stack_limited_policy()
		_validate_invalid_contracts_fail_closed()
		_validate_b1_lv2_regression()
		_validate_b2_data_compatibility()
	var reports_written: bool = _write_reports()
	var passed: bool = directory_ready and reports_written and _failure_count() == 0
	print("CH01_B3_MULTI_SOURCE_STATUS_CONTRACTS tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_effect_profile_contract() -> void:
	var profile: StatusEffectProfile = _make_profile(&"tower_damage_boost", &"debug_source", StatusEffectProfile.STACKING_POLICY_REPLACE)
	var expected_identity: StringName = &"tower_alpha::tower_damage_boost"
	_assert_result("Status profile expresses identity, scope, timing, stacking, and feedback metadata / 状态配置表达身份、范围、时序、叠层与反馈元数据", profile.is_valid() and profile.numeric_status == String(SharedStatDefinition.NUMERIC_STATUS_TEST_VALUE) and profile.get_runtime_identity(&"tower_alpha") == expected_identity and profile.target_scope == String(StatusEffectProfile.TARGET_SCOPE_UNIT_LOCAL) and profile.feedback_visible_while_active, "A separately constructed test-value profile is checked through public Resource fields and its target-effect identity method.", "status=%s identity=%s scope=%s delay=%.2f duration=%.2f policy=%s feedback=%s" % [profile.numeric_status, profile.get_runtime_identity(&"tower_alpha"), profile.target_scope, profile.activation_delay_seconds, profile.active_duration_seconds, profile.stacking_policy, profile.feedback_id], "This does not create a runtime registry or HUD/VFX integration.")


func _validate_multi_source_recalculation() -> void:
	var block: UnitStatBlock = _make_block(&"tower_alpha", 100.0)
	var additive: StatModifierSpec = _make_spec(SharedStatDefinition.STAT_ATTACK_DAMAGE, 20.0, 0.0)
	var percentage: StatModifierSpec = _make_spec(SharedStatDefinition.STAT_ATTACK_DAMAGE, 0.0, 0.25)
	var forward: float = block.resolve_value_with_stat_modifier_specs(SharedStatDefinition.STAT_ATTACK_DAMAGE, [additive, percentage])
	var reverse: float = block.resolve_value_with_stat_modifier_specs(SharedStatDefinition.STAT_ATTACK_DAMAGE, [percentage, additive])
	var expected: float = _manual_settlement(100.0, 20.0, 0.25, 0.0, 1000.0)
	_assert_result("Two sources recalculate additive and percentage values from base / 两个来源从基础值重算加法与百分比", block.is_valid() and is_equal_approx(forward, expected) and is_equal_approx(reverse, expected) and is_equal_approx(expected, 150.0), "Independent arithmetic calculates the specified base-plus-sum-additive then summed-percentage formula in both source orders.", "base=100 additive=20 percent=0.25 expected=%.1f forward=%.1f reverse=%.1f" % [expected, forward, reverse], "This does not register effects, apply durations, or authorize a new gameplay bonus.")


func _validate_target_effect_identity() -> void:
	var first: StatusEffectProfile = _make_profile(&"shared_effect", &"source_alpha", StatusEffectProfile.STACKING_POLICY_REPLACE)
	var second: StatusEffectProfile = _make_profile(&"shared_effect", &"source_beta", StatusEffectProfile.STACKING_POLICY_REPLACE)
	var first_identity: StringName = first.get_runtime_identity(&"hero_alpha")
	var second_identity: StringName = second.get_runtime_identity(&"hero_alpha")
	var other_target_identity: StringName = second.get_runtime_identity(&"hero_beta")
	_assert_result("Runtime identity is target plus effect_id, not source_id or array order / 运行身份是target加effect_id，不依赖source_id或数组顺序", first.is_valid() and second.is_valid() and first_identity == second_identity and first_identity != other_target_identity and first.source_id != second.source_id, "Two otherwise identical effect IDs with different sources are queried against the same and a different target without placing them in an ordering-dependent array.", "same_target=%s/%s other_target=%s sources=%s/%s" % [first_identity, second_identity, other_target_identity, first.source_id, second.source_id], "This does not implement B3.2 target registration.")


func _validate_replace_policy() -> void:
	var state: Dictionary[StringName, Dictionary] = {}
	var first: StatusEffectProfile = _make_profile(&"effect_replace", &"source_alpha", StatusEffectProfile.STACKING_POLICY_REPLACE)
	var second: StatusEffectProfile = _make_profile(&"effect_replace", &"source_beta", StatusEffectProfile.STACKING_POLICY_REPLACE)
	var first_applied: bool = _apply_reference(state, &"tower_alpha", first, 1.0)
	var second_applied: bool = _apply_reference(state, &"tower_alpha", second, 4.0)
	var identity: StringName = second.get_runtime_identity(&"tower_alpha")
	var record: Dictionary = state.get(identity, {})
	_assert_result("REPLACE keeps one target-effect record and replaces source payload / REPLACE保留一个target-effect记录并替换来源载荷", first_applied and second_applied and state.size() == 1 and record.get("source_id", &"") == &"source_beta" and is_equal_approx(float(record.get("started_at", -1.0)), 4.0) and int(record.get("stacks", 0)) == 1, "A validation-only reference store is keyed solely by public target-effect identity, then independently observes its stored source and reset time.", "keys=%d source=%s started=%.1f stacks=%d" % [state.size(), record.get("source_id", &""), float(record.get("started_at", -1.0)), int(record.get("stacks", 0))], "This does not implement the formal run registry.")


func _validate_refresh_policy() -> void:
	var state: Dictionary[StringName, Dictionary] = {}
	var first: StatusEffectProfile = _make_profile(&"effect_refresh", &"source_alpha", StatusEffectProfile.STACKING_POLICY_REFRESH)
	var second: StatusEffectProfile = _make_profile(&"effect_refresh", &"source_beta", StatusEffectProfile.STACKING_POLICY_REFRESH)
	var first_applied: bool = _apply_reference(state, &"hero_alpha", first, 2.0)
	var second_applied: bool = _apply_reference(state, &"hero_alpha", second, 6.0)
	var identity: StringName = second.get_runtime_identity(&"hero_alpha")
	var record: Dictionary = state.get(identity, {})
	_assert_result("REFRESH keeps one stack while restarting the target-effect duration / REFRESH保持单层并重启target-effect持续时间", first_applied and second_applied and state.size() == 1 and int(record.get("stacks", 0)) == 1 and record.get("source_id", &"") == &"source_beta" and is_equal_approx(float(record.get("started_at", -1.0)), 6.0), "A validation-only reference store applies two different source records with the same target-effect identity and observes one refreshed record.", "keys=%d source=%s started=%.1f stacks=%d" % [state.size(), record.get("source_id", &""), float(record.get("started_at", -1.0)), int(record.get("stacks", 0))], "This does not create timers or lifecycle cleanup.")


func _validate_stack_limited_policy() -> void:
	var state: Dictionary[StringName, Dictionary] = {}
	var first: StatusEffectProfile = _make_profile(&"effect_stack", &"source_alpha", StatusEffectProfile.STACKING_POLICY_STACK_LIMITED)
	var second: StatusEffectProfile = _make_profile(&"effect_stack", &"source_beta", StatusEffectProfile.STACKING_POLICY_STACK_LIMITED)
	var third: StatusEffectProfile = _make_profile(&"effect_stack", &"source_gamma", StatusEffectProfile.STACKING_POLICY_STACK_LIMITED)
	first.stack_limit = 2
	second.stack_limit = 2
	third.stack_limit = 2
	var applied: bool = _apply_reference(state, &"enemy_alpha", first, 1.0) and _apply_reference(state, &"enemy_alpha", second, 2.0) and _apply_reference(state, &"enemy_alpha", third, 3.0)
	var record: Dictionary = state.get(third.get_runtime_identity(&"enemy_alpha"), {})
	_assert_result("STACK_LIMITED caps stacks by profile contract without changing identity / STACK_LIMITED按配置上限限制层数且不改变身份", applied and state.size() == 1 and int(record.get("stacks", 0)) == 2 and record.get("source_id", &"") == &"source_gamma", "Three source records are applied through a validation-only identity-keyed reference store with the Resource-provided limit.", "keys=%d stacks=%d limit=%d source=%s" % [state.size(), int(record.get("stacks", 0)), third.stack_limit, record.get("source_id", &"")], "This does not implement stack visual feedback or formal effect ticking.")


func _validate_invalid_contracts_fail_closed() -> void:
	var invalid_numeric_status: StatusEffectProfile = _make_profile(&"invalid_status", &"source", StatusEffectProfile.STACKING_POLICY_REPLACE)
	var unknown_policy: StatusEffectProfile = _make_profile(&"invalid_policy", &"source", StatusEffectProfile.STACKING_POLICY_REPLACE)
	var missing_identity: StatusEffectProfile = _make_profile(&"missing_identity", &"source", StatusEffectProfile.STACKING_POLICY_REPLACE)
	var invalid_spec: StatusEffectProfile = _make_profile(&"invalid_spec", &"source", StatusEffectProfile.STACKING_POLICY_REPLACE)
	var invalid_stack: StatusEffectProfile = _make_profile(&"invalid_stack", &"source", StatusEffectProfile.STACKING_POLICY_STACK_LIMITED)
	invalid_numeric_status.numeric_status = "unknown_status"
	unknown_policy.stacking_policy = "unknown_policy"
	missing_identity.effect_id = &""
	invalid_spec.modifier_specs[0].stat_id = "unsupported_stat"
	invalid_stack.stack_limit = 1
	var state: Dictionary[StringName, Dictionary] = {}
	var rejected: bool = not _apply_reference(state, &"tower_alpha", invalid_numeric_status, 1.0) and not _apply_reference(state, &"tower_alpha", unknown_policy, 1.0) and not _apply_reference(state, &"tower_alpha", missing_identity, 1.0) and not _apply_reference(state, &"tower_alpha", invalid_spec, 1.0) and not _apply_reference(state, &"tower_alpha", invalid_stack, 1.0)
	_assert_result("Unknown numeric status or policy and invalid identity, spec, or stack limit fail closed / 未知数值状态或策略与非法身份、规格或层数失败关闭", rejected and state.is_empty() and not invalid_numeric_status.is_valid() and not unknown_policy.is_valid() and not missing_identity.is_valid() and not invalid_spec.is_valid() and not invalid_stack.is_valid(), "Malformed independent Resource instances are offered to a separate reference store, which rejects them before writing any target-effect record.", "status=%s policy=%s missing=%s spec=%s stack=%s records=%d" % [invalid_numeric_status.is_valid(), unknown_policy.is_valid(), missing_identity.is_valid(), invalid_spec.is_valid(), invalid_stack.is_valid(), state.size()], "This does not offer automatic configuration repair or fallback values.")


func _validate_b1_lv2_regression() -> void:
	var block: UnitStatBlock = TOWER_LV2_PROFILE.shared_stat_block
	var observed: float = block.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL) if block != null else NAN
	_assert_result("B1 Lv2 tower interval remains 0.8 to 0.6 through its permanent modifier / B1 Lv2塔攻击间隔仍由永久修正从0.8到0.6", TOWER_LV2_PROFILE != null and block != null and block.is_valid() and is_equal_approx(observed, 0.6), "The actual Lv2 tower Profile Resource is resolved through its existing UnitStatBlock without B3 specs.", "profile=%s interval=%.3f" % [TOWER_LV2_PROFILE.resource_path, observed], "This does not run tower combat or migrate it into B3.")


func _validate_b2_data_compatibility() -> void:
	var block: UnitStatBlock = HERO_PROFILE.shared_stat_block
	var runtime: TemporaryModifierRuntime = TemporaryModifierRuntime.new()
	var configured: bool = block != null and runtime.configure(block.duplicate_for_unit(&"hero_b3_fixture"))
	var triggered: bool = configured and runtime.trigger(HERO_B2_MODIFIER)
	var before: float = runtime.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL)
	var advanced: bool = runtime.advance(1.0)
	var active: float = runtime.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL)
	_assert_result("B2 hero temporary interval data remains compatible with B3.1 contracts / B2英雄临时攻击间隔数据保持与B3.1合同兼容", HERO_B2_MODIFIER.is_valid() and configured and triggered and advanced and is_equal_approx(before, 0.8) and is_equal_approx(active, 0.4), "The actual B2 modifier Resource is applied to a deep-cloned actual Hero UnitStatBlock through the existing TemporaryModifierRuntime.", "before=%.3f active=%.3f modifier=%s" % [before, active, HERO_B2_MODIFIER.source_id], "This does not connect B3 profiles to the formal Hero runtime.")


func _make_block(unit_id: StringName, attack_damage_base: float) -> UnitStatBlock:
	var block: UnitStatBlock = UnitStatBlock.new()
	block.unit_id = unit_id
	block.stat_definitions = [
		_make_definition(SharedStatDefinition.STAT_MAX_HEALTH, 100.0),
		_make_definition(SharedStatDefinition.STAT_ATTACK_DAMAGE, attack_damage_base),
		_make_definition(SharedStatDefinition.STAT_ATTACK_INTERVAL, 0.8),
		_make_definition(SharedStatDefinition.STAT_ATTACK_RANGE, 220.0),
		_make_definition(SharedStatDefinition.STAT_MOVE_SPEED, 100.0),
		_make_definition(SharedStatDefinition.STAT_COOLDOWN_DURATION, 10.0),
	]
	return block


func _make_definition(stat_id: StringName, base_value: float) -> SharedStatDefinition:
	var definition: SharedStatDefinition = SharedStatDefinition.new()
	definition.stat_id = String(stat_id)
	definition.base_value = base_value
	definition.clamp_minimum = 0.0
	definition.clamp_maximum = 1000.0
	return definition


func _make_spec(stat_id: StringName, additive_value: float, percentage_delta: float) -> StatModifierSpec:
	var modifier_spec: StatModifierSpec = StatModifierSpec.new()
	modifier_spec.stat_id = String(stat_id)
	modifier_spec.additive_value = additive_value
	modifier_spec.percentage_delta = percentage_delta
	return modifier_spec


func _make_profile(effect_id: StringName, source_id: StringName, policy: StringName) -> StatusEffectProfile:
	var profile: StatusEffectProfile = StatusEffectProfile.new()
	profile.effect_id = effect_id
	profile.source_id = source_id
	profile.target_scope = String(StatusEffectProfile.TARGET_SCOPE_UNIT_LOCAL)
	profile.activation_delay_seconds = 1.0
	profile.active_duration_seconds = 5.0
	profile.stacking_policy = String(policy)
	profile.stack_limit = 2 if policy == StatusEffectProfile.STACKING_POLICY_STACK_LIMITED else 1
	profile.modifier_specs = [_make_spec(SharedStatDefinition.STAT_ATTACK_DAMAGE, 1.0, 0.0)]
	profile.feedback_id = &"status_feedback"
	profile.feedback_visible_while_active = true
	return profile


func _apply_reference(state: Dictionary[StringName, Dictionary], target_id: StringName, profile: StatusEffectProfile, started_at_seconds: float) -> bool:
	if profile == null or not profile.is_valid() or not is_finite(started_at_seconds):
		return false
	var identity: StringName = profile.get_runtime_identity(target_id)
	if identity.is_empty():
		return false
	var existing: Dictionary = state.get(identity, {})
	var existing_stacks: int = int(existing.get("stacks", 0))
	var policy: StringName = StringName(profile.stacking_policy)
	var stacks: int = 1
	if policy == StatusEffectProfile.STACKING_POLICY_REFRESH:
		stacks = 1
	elif policy == StatusEffectProfile.STACKING_POLICY_STACK_LIMITED:
		stacks = mini(existing_stacks + 1, profile.stack_limit)
	state[identity] = {
		"source_id": profile.source_id,
		"started_at": started_at_seconds,
		"stacks": stacks,
	}
	return true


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
	var review: String = "# CH01 B3.1 Multi-Source Status Contracts / Ch01 B3.1多来源状态合同\n\n"
	review += "- Scope / 范围: Resource contracts and isolated validation only; no Demo, registry, or lifecycle integration. / 仅Resource合同与隔离验证；不接Demo、注册表或生命周期。\n"
	review += "- Result / 结果: %d/%d PASS.\n\n" % [_pass_count(), _results.size()]
	for result: Dictionary in _results:
		log_file.store_line("[%s] %s :: %s" % ["PASS" if bool(result.get("passed", false)) else "FAIL", String(result.get("target", "")), String(result.get("evidence", ""))])
		review += "## %s\n\n- Independent basis / 独立依据: %s\n- Evidence / 证据: %s\n- Does not prove / 不证明: %s\n\n" % [String(result.get("target", "")), String(result.get("independent_basis", "")), String(result.get("evidence", "")), String(result.get("does_not_prove", ""))]
	log_file.close()
	review_file.store_string(review)
	review_file.close()
	return FileAccess.file_exists(_output_dir.path_join("results.json")) and FileAccess.file_exists(_output_dir.path_join("command_log.txt")) and FileAccess.file_exists(_output_dir.path_join("review.md"))

