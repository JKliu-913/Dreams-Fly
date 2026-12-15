extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-b3-run-global-status-registry-output="
const TOWER_LV2_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv2_profile.tres")

var _output_dir: String = ""
var _results: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var directory_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable B3.2 output directory is writable / B3.2稳定输出目录可写", directory_ready, "Reports are written outside the Resources and registry under test.", "output=%s" % _output_dir, "Directory access does not prove registry behavior.")
	if directory_ready:
		_validate_target_category_contract()
		_validate_current_target_filtering()
		_validate_future_target_remaining_duration()
		_validate_identity_and_stacking_contract()
		_validate_replace_and_refresh_lifecycle()
		_validate_invalid_inputs_fail_closed()
		_validate_unregistration_releases_registry_record()
		_validate_b3_1_unit_local_regression()
	var reports_written: bool = _write_reports()
	var passed: bool = directory_ready and reports_written and _failure_count() == 0
	print("CH01_B3_RUN_GLOBAL_STATUS_REGISTRY tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_target_category_contract() -> void:
	var global_profile: StatusEffectProfile = _make_profile(&"category_effect", &"source", [StatusEffectProfile.TARGET_CATEGORY_TOWER, StatusEffectProfile.TARGET_CATEGORY_HERO])
	var missing_categories: StatusEffectProfile = _make_profile(&"missing_categories", &"source", [])
	var unknown_category: StatusEffectProfile = _make_profile(&"unknown_category", &"source", [StringName("unknown")])
	var duplicate_category: StatusEffectProfile = _make_profile(&"duplicate_category", &"source", [StatusEffectProfile.TARGET_CATEGORY_TOWER, StatusEffectProfile.TARGET_CATEGORY_TOWER])
	var unit_local: StatusEffectProfile = _make_profile(&"unit_local", &"source", [])
	unit_local.target_scope = String(StatusEffectProfile.TARGET_SCOPE_UNIT_LOCAL)
	var unit_local_with_categories: StatusEffectProfile = unit_local.duplicate_deep() as StatusEffectProfile
	if unit_local_with_categories != null:
		unit_local_with_categories.target_categories = [StatusEffectProfile.TARGET_CATEGORY_TOWER]
	_assert_result("Run-global profiles require explicit allowed categories while unit-local profiles reject them / 全局状态必须明确类别而单位局部状态拒绝类别", global_profile.is_valid() and global_profile.targets_category(StatusEffectProfile.TARGET_CATEGORY_TOWER) and global_profile.targets_category(StatusEffectProfile.TARGET_CATEGORY_HERO) and not global_profile.targets_category(StatusEffectProfile.TARGET_CATEGORY_ENEMY) and not missing_categories.is_valid() and not unknown_category.is_valid() and not duplicate_category.is_valid() and unit_local.is_valid() and unit_local_with_categories != null and not unit_local_with_categories.is_valid(), "Independent Resource clones cover valid multi-category selection plus missing, unknown, duplicate, and unit-local misuse cases.", "global=%s missing=%s unknown=%s duplicate=%s unit_local=%s unit_local_with_categories=%s" % [global_profile.is_valid(), missing_categories.is_valid(), unknown_category.is_valid(), duplicate_category.is_valid(), unit_local.is_valid(), unit_local_with_categories.is_valid() if unit_local_with_categories != null else false], "This does not register real Demo units or infer categories from Nodes.")


func _validate_current_target_filtering() -> void:
	var registry: GlobalStatusRegistry = GlobalStatusRegistry.new()
	var registration_ok: bool = (
		registry.register_target(&"tower_current", StatusEffectProfile.TARGET_CATEGORY_TOWER, _make_block(&"tower_current"))
		and registry.register_target(&"hero_current", StatusEffectProfile.TARGET_CATEGORY_HERO, _make_block(&"hero_current"))
		and registry.register_target(&"enemy_current", StatusEffectProfile.TARGET_CATEGORY_ENEMY, _make_block(&"enemy_current"))
		and registry.register_target(&"core_current", StatusEffectProfile.TARGET_CATEGORY_CORE, _make_block(&"core_current"))
	)
	var profile: StatusEffectProfile = _make_profile(&"current_filter", &"debug_source", [StatusEffectProfile.TARGET_CATEGORY_TOWER, StatusEffectProfile.TARGET_CATEGORY_HERO], 0.0, 10.0, StatusEffectProfile.STACKING_POLICY_REPLACE, 1, 2.0, 0.2)
	var applied: bool = registry.apply_effect(profile)
	var expected_matching: float = _manual_settlement(10.0, 2.0, 0.2)
	var tower_value: float = registry.resolve_target_value(&"tower_current", SharedStatDefinition.STAT_ATTACK_DAMAGE)
	var hero_value: float = registry.resolve_target_value(&"hero_current", SharedStatDefinition.STAT_ATTACK_DAMAGE)
	var enemy_value: float = registry.resolve_target_value(&"enemy_current", SharedStatDefinition.STAT_ATTACK_DAMAGE)
	var core_value: float = registry.resolve_target_value(&"core_current", SharedStatDefinition.STAT_ATTACK_DAMAGE)
	_assert_result("Registered tower and hero receive a current global effect while enemy and core do not / 已注册塔与英雄立即获得全局效果，敌人与主城不获得", registration_ok and applied and registry.get_registered_target_count() == 4 and is_equal_approx(tower_value, expected_matching) and is_equal_approx(hero_value, expected_matching) and is_equal_approx(enemy_value, 10.0) and is_equal_approx(core_value, 10.0) and registry.get_target_effect_state(&"tower_current", profile.effect_id) == GlobalStatusRegistry.EffectState.ACTIVE and registry.get_target_effect_state(&"hero_current", profile.effect_id) == GlobalStatusRegistry.EffectState.ACTIVE and registry.get_target_effect_state(&"enemy_current", profile.effect_id) == GlobalStatusRegistry.EffectState.NONE and registry.get_target_effect_state(&"core_current", profile.effect_id) == GlobalStatusRegistry.EffectState.NONE, "Independent arithmetic supplies the expected base-plus-additive then percentage result; four explicitly registered category records are observed through public registry queries.", "expected=%.3f tower=%.3f hero=%.3f enemy=%.3f core=%.3f" % [expected_matching, tower_value, hero_value, enemy_value, core_value], "This does not connect global effects to the formal Demo, HUD, VFX, or Node discovery.")


func _validate_future_target_remaining_duration() -> void:
	var registry: GlobalStatusRegistry = GlobalStatusRegistry.new()
	var current_registered: bool = registry.register_target(&"tower_now", StatusEffectProfile.TARGET_CATEGORY_TOWER, _make_block(&"tower_now"))
	var profile: StatusEffectProfile = _make_profile(&"remaining_time", &"source", [StatusEffectProfile.TARGET_CATEGORY_TOWER, StatusEffectProfile.TARGET_CATEGORY_HERO], 0.0, 10.0, StatusEffectProfile.STACKING_POLICY_REPLACE, 1, 5.0)
	var applied: bool = registry.apply_effect(profile)
	var advanced_to_future: bool = registry.advance(4.0)
	var future_registered: bool = registry.register_target(&"hero_later", StatusEffectProfile.TARGET_CATEGORY_HERO, _make_block(&"hero_later"))
	var remaining_when_registered: float = registry.get_target_effect_remaining_seconds(&"hero_later", profile.effect_id)
	var current_value: float = registry.resolve_target_value(&"tower_now", SharedStatDefinition.STAT_ATTACK_DAMAGE)
	var future_value: float = registry.resolve_target_value(&"hero_later", SharedStatDefinition.STAT_ATTACK_DAMAGE)
	var almost_expired: bool = registry.advance(5.9)
	var still_active: bool = registry.get_target_effect_state(&"hero_later", profile.effect_id) == GlobalStatusRegistry.EffectState.ACTIVE
	var expiry: bool = registry.advance(0.1)
	var expired: bool = registry.get_registered_effect_count() == 0 and registry.get_target_effect_state(&"tower_now", profile.effect_id) == GlobalStatusRegistry.EffectState.NONE and registry.get_target_effect_state(&"hero_later", profile.effect_id) == GlobalStatusRegistry.EffectState.NONE
	_assert_result("Future matching targets inherit remaining time instead of a new full duration / 后续匹配目标继承剩余时间而非获得完整时长", current_registered and applied and advanced_to_future and future_registered and is_equal_approx(remaining_when_registered, 6.0) and is_equal_approx(current_value, 15.0) and is_equal_approx(future_value, 15.0) and almost_expired and still_active and expiry and expired and is_equal_approx(registry.resolve_target_value(&"tower_now", SharedStatDefinition.STAT_ATTACK_DAMAGE), 10.0) and is_equal_approx(registry.resolve_target_value(&"hero_later", SharedStatDefinition.STAT_ATTACK_DAMAGE), 10.0), "Manual time boundaries independently expect 10.0 total seconds and 6.0 remaining at late registration; target value reads use distinct registered UnitStatBlocks.", "remaining=%.3f current=%.3f future=%.3f elapsed=%.3f" % [remaining_when_registered, current_value, future_value, registry.get_elapsed_seconds()], "This does not implement pause, terminal cleanup, or future target Node lifecycle wiring.")


func _validate_identity_and_stacking_contract() -> void:
	var registry: GlobalStatusRegistry = GlobalStatusRegistry.new()
	var registered: bool = registry.register_target(&"enemy_stack", StatusEffectProfile.TARGET_CATEGORY_ENEMY, _make_block(&"enemy_stack"))
	var first: StatusEffectProfile = _make_profile(&"stacking_effect", &"source_alpha", [StatusEffectProfile.TARGET_CATEGORY_ENEMY], 0.0, 10.0, StatusEffectProfile.STACKING_POLICY_STACK_LIMITED, 2, 1.0)
	var second: StatusEffectProfile = _make_profile(&"stacking_effect", &"source_beta", [StatusEffectProfile.TARGET_CATEGORY_ENEMY], 0.0, 10.0, StatusEffectProfile.STACKING_POLICY_STACK_LIMITED, 2, 1.0)
	var third: StatusEffectProfile = _make_profile(&"stacking_effect", &"source_gamma", [StatusEffectProfile.TARGET_CATEGORY_ENEMY], 0.0, 10.0, StatusEffectProfile.STACKING_POLICY_STACK_LIMITED, 2, 1.0)
	var applied: bool = registry.apply_effect(first) and registry.apply_effect(second) and registry.apply_effect(third)
	var identity: StringName = registry.get_target_effect_identity(&"enemy_stack", &"stacking_effect")
	var source_id: StringName = registry.get_target_effect_source_id(&"enemy_stack", &"stacking_effect")
	var stacked_value: float = registry.resolve_target_value(&"enemy_stack", SharedStatDefinition.STAT_ATTACK_DAMAGE)
	_assert_result("Target-plus-effect identity ignores source order while STACK_LIMITED caps active specs / target加effect身份不依赖来源顺序且STACK_LIMITED限制生效规格", registered and applied and registry.get_registered_effect_count() == 1 and identity == &"enemy_stack::stacking_effect" and source_id == &"source_gamma" and is_equal_approx(stacked_value, 12.0), "Three distinct sources apply the same effect ID to an explicitly registered enemy; independent expected math caps two additive +1 specs at 12 while the current source remains metadata.", "identity=%s source=%s resolved=%.3f effects=%d" % [identity, source_id, stacked_value, registry.get_registered_effect_count()], "This does not add stack UI or modify B3.1 identity semantics.")


func _validate_replace_and_refresh_lifecycle() -> void:
	var registry: GlobalStatusRegistry = GlobalStatusRegistry.new()
	var registered: bool = registry.register_target(&"tower_replace", StatusEffectProfile.TARGET_CATEGORY_TOWER, _make_block(&"tower_replace"))
	var replace_first: StatusEffectProfile = _make_profile(&"replace_effect", &"source_alpha", [StatusEffectProfile.TARGET_CATEGORY_TOWER], 0.0, 10.0, StatusEffectProfile.STACKING_POLICY_REPLACE, 1, 2.0)
	var replace_second: StatusEffectProfile = _make_profile(&"replace_effect", &"source_beta", [StatusEffectProfile.TARGET_CATEGORY_TOWER], 0.0, 10.0, StatusEffectProfile.STACKING_POLICY_REPLACE, 1, 4.0)
	var refresh_first: StatusEffectProfile = _make_profile(&"refresh_effect", &"source_alpha", [StatusEffectProfile.TARGET_CATEGORY_TOWER], 0.0, 10.0, StatusEffectProfile.STACKING_POLICY_REFRESH, 1, 1.0)
	var refresh_second: StatusEffectProfile = _make_profile(&"refresh_effect", &"source_beta", [StatusEffectProfile.TARGET_CATEGORY_TOWER], 0.0, 10.0, StatusEffectProfile.STACKING_POLICY_REFRESH, 1, 3.0)
	var first_applied: bool = registry.apply_effect(replace_first) and registry.apply_effect(refresh_first) and registry.advance(3.0)
	var replaced: bool = registry.apply_effect(replace_second)
	var refreshed: bool = registry.apply_effect(refresh_second)
	var resolved: float = registry.resolve_target_value(&"tower_replace", SharedStatDefinition.STAT_ATTACK_DAMAGE)
	var replace_remaining: float = registry.get_target_effect_remaining_seconds(&"tower_replace", &"replace_effect")
	var refresh_remaining: float = registry.get_target_effect_remaining_seconds(&"tower_replace", &"refresh_effect")
	_assert_result("REPLACE and REFRESH reset their one effect record without changing target identity / REPLACE与REFRESH重置单一效果记录且不改变目标身份", registered and first_applied and replaced and refreshed and registry.get_registered_effect_count() == 2 and is_equal_approx(resolved, 17.0) and is_equal_approx(replace_remaining, 10.0) and is_equal_approx(refresh_remaining, 10.0), "Independent arithmetic observes base 10 plus replacement +4 plus refreshed +3 after both records restart at elapsed 3.", "resolved=%.3f replace_remaining=%.3f refresh_remaining=%.3f" % [resolved, replace_remaining, refresh_remaining], "This does not define source persistence beyond the active run record.")


func _validate_invalid_inputs_fail_closed() -> void:
	var registry: GlobalStatusRegistry = GlobalStatusRegistry.new()
	var valid_block: UnitStatBlock = _make_block(&"valid")
	var invalid_block: UnitStatBlock = UnitStatBlock.new()
	var invalid_profile: StatusEffectProfile = _make_profile(&"invalid", &"source", [])
	var unit_local_profile: StatusEffectProfile = _make_profile(&"local", &"source", [])
	unit_local_profile.target_scope = String(StatusEffectProfile.TARGET_SCOPE_UNIT_LOCAL)
	var first_registration: bool = registry.register_target(&"tower_valid", StatusEffectProfile.TARGET_CATEGORY_TOWER, valid_block)
	var rejected: bool = (
		not registry.register_target(&"tower_unknown", &"unknown", valid_block)
		and not registry.register_target(&"tower_invalid_block", StatusEffectProfile.TARGET_CATEGORY_TOWER, invalid_block)
		and not registry.register_target(&"tower_valid", StatusEffectProfile.TARGET_CATEGORY_TOWER, valid_block)
		and not registry.apply_effect(invalid_profile)
		and not registry.apply_effect(unit_local_profile)
		and not registry.advance(-0.1)
	)
	_assert_result("Missing categories, invalid profiles, invalid registrations, and negative time fail closed / 缺失类别、非法配置、非法注册与负时间失败关闭", first_registration and rejected and registry.get_registered_target_count() == 1 and registry.get_registered_effect_count() == 0 and is_equal_approx(registry.resolve_target_value(&"tower_valid", SharedStatDefinition.STAT_ATTACK_DAMAGE), 10.0), "Malformed Resources, categories, UnitStatBlocks, duplicate target IDs, and time input are offered through public registry APIs before any effect record can be written.", "targets=%d effects=%d baseline=%.3f" % [registry.get_registered_target_count(), registry.get_registered_effect_count(), registry.resolve_target_value(&"tower_valid", SharedStatDefinition.STAT_ATTACK_DAMAGE)], "This does not auto-repair malformed formal configuration.")


func _validate_unregistration_releases_registry_record() -> void:
	var registry: GlobalStatusRegistry = GlobalStatusRegistry.new()
	var registered: bool = registry.register_target(&"core_unregister", StatusEffectProfile.TARGET_CATEGORY_CORE, _make_block(&"core_unregister"))
	var removed: bool = registry.unregister_target(&"core_unregister")
	var after_value: float = registry.resolve_target_value(&"core_unregister", SharedStatDefinition.STAT_ATTACK_DAMAGE)
	_assert_result("Unregistered targets leave no registry record or resolvable stat reference / 注销目标不保留注册表记录或可解析属性引用", registered and removed and not registry.has_registered_target(&"core_unregister") and registry.get_registered_target_count() == 0 and is_nan(after_value) and not registry.unregister_target(&"core_unregister"), "A distinct target record is explicitly registered then removed; public count, membership, repeat-removal, and resolution queries observe no retained registry entry.", "count=%d has=%s resolved_is_nan=%s" % [registry.get_registered_target_count(), registry.has_registered_target(&"core_unregister"), is_nan(after_value)], "This does not prove formal unit death or scene-unload owners call unregister yet.")


func _validate_b3_1_unit_local_regression() -> void:
	var unit_local: StatusEffectProfile = _make_profile(&"b3_1_local", &"source", [])
	unit_local.target_scope = String(StatusEffectProfile.TARGET_SCOPE_UNIT_LOCAL)
	var tower_block: UnitStatBlock = TOWER_LV2_PROFILE.shared_stat_block if TOWER_LV2_PROFILE != null else null
	var lv2_interval: float = tower_block.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL) if tower_block != null else NAN
	_assert_result("B3.1 unit-local profiles and B1 Lv2 interval remain compatible / B3.1单位局部配置与B1 Lv2攻击间隔保持兼容", unit_local.is_valid() and unit_local.target_categories.is_empty() and unit_local.get_runtime_identity(&"tower_b3_1") == &"tower_b3_1::b3_1_local" and tower_block != null and tower_block.is_valid() and is_equal_approx(lv2_interval, 0.6), "The legacy B3.1 unit-local shape is recreated without categories, while the actual Lv2 tower UnitStatBlock is resolved through its permanent modifier.", "unit_local=%s interval=%.3f" % [unit_local.is_valid(), lv2_interval], "This does not run B1 tower combat or connect B3.2 to the Demo.")


func _make_block(unit_id: StringName) -> UnitStatBlock:
	var block: UnitStatBlock = UnitStatBlock.new()
	block.unit_id = unit_id
	block.stat_definitions = [
		_make_definition(SharedStatDefinition.STAT_MAX_HEALTH, 100.0),
		_make_definition(SharedStatDefinition.STAT_ATTACK_DAMAGE, 10.0),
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


func _make_profile(effect_id: StringName, source_id: StringName, target_categories: Array[StringName], delay_seconds: float = 0.0, duration_seconds: float = 10.0, policy: StringName = StatusEffectProfile.STACKING_POLICY_REPLACE, stack_limit: int = 1, additive_damage: float = 1.0, percentage_damage: float = 0.0) -> StatusEffectProfile:
	var profile: StatusEffectProfile = StatusEffectProfile.new()
	profile.effect_id = effect_id
	profile.source_id = source_id
	profile.target_scope = String(StatusEffectProfile.TARGET_SCOPE_RUN_GLOBAL)
	profile.target_categories = target_categories
	profile.activation_delay_seconds = delay_seconds
	profile.active_duration_seconds = duration_seconds
	profile.stacking_policy = String(policy)
	profile.stack_limit = stack_limit
	profile.modifier_specs = [_make_damage_spec(additive_damage, percentage_damage)]
	profile.feedback_id = &"status_feedback"
	profile.feedback_visible_while_active = true
	return profile


func _make_damage_spec(additive_value: float, percentage_delta: float) -> StatModifierSpec:
	var modifier_spec: StatModifierSpec = StatModifierSpec.new()
	modifier_spec.stat_id = String(SharedStatDefinition.STAT_ATTACK_DAMAGE)
	modifier_spec.additive_value = additive_value
	modifier_spec.percentage_delta = percentage_delta
	return modifier_spec


func _manual_settlement(base_value: float, additive_value: float, percentage_delta: float) -> float:
	return clampf((base_value + additive_value) * (1.0 + percentage_delta), 0.0, 1000.0)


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
	var review: String = "# CH01 B3.2 Run-Global Status Registry / Ch01 B3.2单局全局状态注册表\n\n"
	review += "- Scope / 范围: Isolated run-scoped registry and Resource validation; no Demo, Node discovery, HUD, VFX, or lifecycle-owner integration. / 仅隔离的单局注册表与Resource验证；不接Demo、节点发现、HUD、VFX或生命周期所有者。\n"
	review += "- Result / 结果: %d/%d PASS.\n\n" % [_pass_count(), _results.size()]
	for result: Dictionary in _results:
		log_file.store_line("[%s] %s :: %s" % ["PASS" if bool(result.get("passed", false)) else "FAIL", String(result.get("target", "")), String(result.get("evidence", ""))])
		review += "## %s\n\n- Independent basis / 独立依据: %s\n- Evidence / 证据: %s\n- Does not prove / 不证明: %s\n\n" % [String(result.get("target", "")), String(result.get("independent_basis", "")), String(result.get("evidence", "")), String(result.get("does_not_prove", ""))]
	log_file.close()
	review_file.store_string(review)
	review_file.close()
	return FileAccess.file_exists(_output_dir.path_join("results.json")) and FileAccess.file_exists(_output_dir.path_join("command_log.txt")) and FileAccess.file_exists(_output_dir.path_join("review.md"))

