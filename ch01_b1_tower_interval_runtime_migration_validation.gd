extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-b1-tower-interval-output="
const TOWER_SCENE: PackedScene = preload("res://antibody_emission_node.tscn")
const LV1_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv1_profile.tres")
const LV2_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv2_profile.tres")

class TestTarget extends Node2D:
	var hit_points: int = 99
	var dead: bool = false

	func take_damage(value: int) -> void:
		hit_points -= value
		dead = hit_points <= 0

	func is_dead() -> bool:
		return dead


var _results: Array[Dictionary] = []
var _output_dir: String = ""


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var directory_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable B1-02 output directory is writable / B1-02稳定输出目录可写", directory_ready, "Report files are outside the runtime Resources under test.", "output=%s" % _output_dir, "Directory access does not prove tower cooldown behavior.")
	if directory_ready:
		await _validate_profile_graph()
		await _validate_lv1_runtime_cadence()
		await _validate_lv2_runtime_cadence()
		await _validate_shared_stat_is_runtime_authority()
		await _validate_invalid_stat_contracts_fail_closed()
		await _validate_upgrade_and_instance_isolation()
	var reports_written: bool = _write_reports()
	var passed: bool = directory_ready and reports_written and _failure_count() == 0
	print("CH01_B1_TOWER_INTERVAL_RUNTIME_MIGRATION tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_profile_graph() -> void:
	var lv1_has_six: bool = LV1_PROFILE.shared_stat_block != null and LV1_PROFILE.shared_stat_block.stat_definitions.size() == SharedStatDefinition.SUPPORTED_STAT_IDS.size()
	var lv2_has_six: bool = LV2_PROFILE.shared_stat_block != null and LV2_PROFILE.shared_stat_block.stat_definitions.size() == SharedStatDefinition.SUPPORTED_STAT_IDS.size()
	var all_test_values: bool = _all_test_values(LV1_PROFILE.shared_stat_block) and _all_test_values(LV2_PROFILE.shared_stat_block)
	var lv2_modifier: PermanentStatModifier = LV2_PROFILE.shared_stat_block.permanent_modifiers[0] if LV2_PROFILE.shared_stat_block != null and LV2_PROFILE.shared_stat_block.permanent_modifiers.size() == 1 else null
	_assert_result("Profiles keep six unit-local test-value stats and Lv2 has one interval modifier / 配置保留六项单位本地测试属性且Lv2仅有一个间隔修正", LV1_PROFILE.is_valid() and LV2_PROFILE.is_valid() and lv1_has_six and lv2_has_six and all_test_values and LV1_PROFILE.shared_stat_block.permanent_modifiers.is_empty() and lv2_modifier != null and lv2_modifier.source_id == &"antibody_emission_node_lv2_attack_interval" and lv2_modifier.stat_id == SharedStatDefinition.STAT_ATTACK_INTERVAL and is_equal_approx(lv2_modifier.additive_value, -0.2) and is_equal_approx(LV1_PROFILE.attack_profile.attack_interval_seconds, 0.8) and is_equal_approx(LV2_PROFILE.attack_profile.attack_interval_seconds, 0.8) and is_equal_approx(LV1_PROFILE.get_effective_attack_interval_seconds(), 0.8) and is_equal_approx(LV2_PROFILE.get_effective_attack_interval_seconds(), 0.6), "External profile graph inspection observes six definitions, the one source_id, common AttackProfile baselines, and independently resolved effective values.", "lv1_base=%.3f lv1_effective=%.3f lv2_base=%.3f lv2_effective=%.3f modifier=%s" % [LV1_PROFILE.attack_profile.attack_interval_seconds, LV1_PROFILE.get_effective_attack_interval_seconds(), LV2_PROFILE.attack_profile.attack_interval_seconds, LV2_PROFILE.get_effective_attack_interval_seconds(), str(lv2_modifier.source_id) if lv2_modifier != null else "missing"], "This does not prove real Tower cooldown reads the effective value.")


func _validate_lv1_runtime_cadence() -> void:
	var tower: AntibodyEmissionNode = await _spawn_tower(LV1_PROFILE)
	var target: TestTarget = _spawn_target(tower.global_position + Vector2(120.0, 0.0))
	var first: bool = tower.update_combat(0.0, _candidate(target))
	var before_boundary: bool = tower.update_combat(0.799, _candidate(target))
	var boundary: bool = tower.update_combat(0.002, _candidate(target))
	_assert_result("Lv1 runtime uses the local effective 0.8s attack interval / Lv1运行时使用单位本地有效0.8秒攻击间隔", first and not before_boundary and boundary and is_equal_approx(tower.get_effective_attack_interval_seconds(), 0.8), "A real AntibodyEmissionNode is clocked across the firing boundary while its candidate remains valid.", "first=%s fire_0.799=%s fire_0.801=%s effective=%.3f" % [first, before_boundary, boundary, tower.get_effective_attack_interval_seconds()], "This does not measure projectile impact timing.")
	_cleanup([tower, target])


func _validate_lv2_runtime_cadence() -> void:
	var tower: AntibodyEmissionNode = await _spawn_tower(LV2_PROFILE)
	var target: TestTarget = _spawn_target(tower.global_position + Vector2(120.0, 0.0))
	var first: bool = tower.update_combat(0.0, _candidate(target))
	var before_boundary: bool = tower.update_combat(0.599, _candidate(target))
	var boundary: bool = tower.update_combat(0.002, _candidate(target))
	_assert_result("Lv2 runtime reaches 0.6s only through its local permanent modifier / Lv2运行时仅通过单位本地永久修正达到0.6秒", first and not before_boundary and boundary and is_equal_approx(tower.get_effective_attack_interval_seconds(), 0.6), "A real Lv2 AntibodyEmissionNode is clocked through the effective .6 second boundary, separately from its AttackProfile baseline.", "first=%s fire_0.599=%s fire_0.601=%s base=%.3f effective=%.3f" % [first, before_boundary, boundary, LV2_PROFILE.attack_profile.attack_interval_seconds, tower.get_effective_attack_interval_seconds()], "This does not prove upgrade transaction UI behavior.")
	_cleanup([tower, target])


func _validate_shared_stat_is_runtime_authority() -> void:
	var profile: AntibodyEmissionNodeProfile = LV1_PROFILE.duplicate(true) as AntibodyEmissionNodeProfile
	profile.attack_profile.attack_interval_seconds = 0.11
	var tower: AntibodyEmissionNode = await _spawn_tower(profile)
	var target: TestTarget = _spawn_target(tower.global_position + Vector2(120.0, 0.0))
	var first: bool = tower.update_combat(0.0, _candidate(target))
	var early: bool = tower.update_combat(0.79, _candidate(target))
	var boundary: bool = tower.update_combat(0.011, _candidate(target))
	var definition: SharedStatDefinition = _find_definition(profile.shared_stat_block, SharedStatDefinition.STAT_ATTACK_INTERVAL)
	if definition != null:
		definition.base_value = 0.5
	var shared_tower: AntibodyEmissionNode = await _spawn_tower(profile)
	var shared_target: TestTarget = _spawn_target(shared_tower.global_position + Vector2(120.0, 0.0))
	var shared_first: bool = shared_tower.update_combat(0.0, _candidate(shared_target))
	var shared_early: bool = shared_tower.update_combat(0.49, _candidate(shared_target))
	var shared_boundary: bool = shared_tower.update_combat(0.011, _candidate(shared_target))
	_assert_result("Tower cooldown reads UnitStatBlock rather than an AttackProfile interval mirror / 塔冷却读取单位属性表而非AttackProfile间隔镜像", first and not early and boundary and shared_first and not shared_early and shared_boundary and is_equal_approx(tower.get_effective_attack_interval_seconds(), 0.5) and is_equal_approx(shared_tower.get_effective_attack_interval_seconds(), 0.5), "The first real tower retains .8 despite a polluted .11 AttackProfile; a separately configured tower then observes only the mutated shared interval.", "attack_profile=0.110 first=.801 shared=.501 first=%s/%s shared=%s/%s" % [early, boundary, shared_early, shared_boundary], "This does not permit changing a live tower's profile after configuration.")
	_cleanup([tower, target, shared_tower, shared_target])


func _validate_invalid_stat_contracts_fail_closed() -> void:
	var missing_profile: AntibodyEmissionNodeProfile = LV1_PROFILE.duplicate(true) as AntibodyEmissionNodeProfile
	missing_profile.shared_stat_block = null
	var missing_tower: AntibodyEmissionNode = await _spawn_tower(missing_profile)
	var missing_target: TestTarget = _spawn_target(missing_tower.global_position + Vector2(120.0, 0.0))
	var invalid_profile: AntibodyEmissionNodeProfile = LV2_PROFILE.duplicate(true) as AntibodyEmissionNodeProfile
	if invalid_profile.shared_stat_block != null and not invalid_profile.shared_stat_block.permanent_modifiers.is_empty():
		invalid_profile.shared_stat_block.permanent_modifiers[0].source_id = &""
	var invalid_tower: AntibodyEmissionNode = await _spawn_tower(invalid_profile)
	var invalid_target: TestTarget = _spawn_target(invalid_tower.global_position + Vector2(120.0, 0.0))
	_assert_result("Missing or invalid local interval contracts fail closed without firing / 缺失或非法单位本地间隔合同失败关闭且不发射", not missing_profile.is_valid() and not invalid_profile.is_valid() and not missing_tower.update_combat(0.0, _candidate(missing_target)) and not invalid_tower.update_combat(0.0, _candidate(invalid_target)) and missing_tower.get_active_projectile_count() == 0 and invalid_tower.get_active_projectile_count() == 0, "Malformed clones are passed to actual tower configuration and the observable firing entry point remains closed.", "missing_valid=%s invalid_valid=%s missing_projectiles=%d invalid_projectiles=%d" % [missing_profile.is_valid(), invalid_profile.is_valid(), missing_tower.get_active_projectile_count(), invalid_tower.get_active_projectile_count()], "This does not test malformed AttackProfile or ProjectileProfile, covered by A6 contract validation.")
	_cleanup([missing_tower, missing_target, invalid_tower, invalid_target])


func _validate_upgrade_and_instance_isolation() -> void:
	var tower: AntibodyEmissionNode = await _spawn_tower(LV1_PROFILE)
	var target: TestTarget = _spawn_target(tower.global_position + Vector2(120.0, 0.0))
	var fired: bool = tower.update_combat(0.0, _candidate(target))
	var upgraded: bool = tower.configure_profile(LV2_PROFILE)
	var upgrade_early: bool = tower.update_combat(0.599, _candidate(target))
	var upgrade_boundary: bool = tower.update_combat(0.002, _candidate(target))
	var first_instance: AntibodyEmissionNode = await _spawn_tower(LV2_PROFILE)
	var second_instance: AntibodyEmissionNode = await _spawn_tower(LV2_PROFILE)
	var first_interval: float = first_instance.get_effective_attack_interval_seconds()
	var second_interval: float = second_instance.get_effective_attack_interval_seconds()
	var isolated: bool = is_equal_approx(first_interval, 0.6) and is_equal_approx(second_interval, 0.6)
	first_instance.queue_free()
	await get_tree().process_frame
	var replacement: AntibodyEmissionNode = await _spawn_tower(LV2_PROFILE)
	_assert_result("Upgrade applies the 0.6s local interval immediately and tower instances remain isolated after replacement / 升级立即应用0.6秒单位本地间隔且塔实例重建后保持隔离", fired and upgraded and not upgrade_early and upgrade_boundary and isolated and is_equal_approx(replacement.get_effective_attack_interval_seconds(), 0.6), "A real tower upgrades while its prior cooldown is active; separate and replacement instances resolve the immutable Profile resource independently.", "upgrade_fire_0.599=%s upgrade_fire_0.601=%s instance_a=%.3f instance_b=%.3f replacement=%.3f" % [upgrade_early, upgrade_boundary, first_interval, second_interval, replacement.get_effective_attack_interval_seconds()], "Existing Demo sell validation remains the evidence for energy/refund transaction semantics.")
	_cleanup([tower, target, second_instance, replacement])


func _spawn_tower(profile: AntibodyEmissionNodeProfile) -> AntibodyEmissionNode:
	var tower: AntibodyEmissionNode = TOWER_SCENE.instantiate() as AntibodyEmissionNode
	add_child(tower)
	await get_tree().process_frame
	tower.configure_profile(profile)
	return tower


func _spawn_target(position_value: Vector2) -> TestTarget:
	var target: TestTarget = TestTarget.new()
	target.global_position = position_value
	add_child(target)
	return target


func _candidate(target: TestTarget) -> Array:
	return [{"node": target, "path_progress": 100.0, "spawn_order": 1}]


func _find_definition(block: UnitStatBlock, stat_id: StringName) -> SharedStatDefinition:
	if block == null:
		return null
	for definition: SharedStatDefinition in block.stat_definitions:
		if definition != null and definition.stat_id == stat_id:
			return definition
	return null


func _all_test_values(block: UnitStatBlock) -> bool:
	if block == null:
		return false
	for definition: SharedStatDefinition in block.stat_definitions:
		if definition == null or definition.numeric_status != "test_value":
			return false
	for modifier: PermanentStatModifier in block.permanent_modifiers:
		if modifier == null or modifier.numeric_status != "test_value":
			return false
	return true


func _cleanup(nodes: Array) -> void:
	for node: Node in nodes:
		if node != null and is_instance_valid(node):
			node.queue_free()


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
	var review: String = "# CH01 B1-02 Tower Interval Runtime Migration / Ch01 B1-02 塔攻击间隔运行迁移\n\n"
	review += "- Scope / 范围: Lv2 attack interval only; no economic, projectile, placement, or visual rule change. / 仅Lv2攻击间隔；不改经济、投射物、放置或视觉规则。\n"
	review += "- Result / 结果: %d/%d PASS.\n\n" % [_pass_count(), _results.size()]
	for result: Dictionary in _results:
		log_file.store_line("[%s] %s :: %s" % ["PASS" if bool(result.get("passed", false)) else "FAIL", String(result.get("target", "")), String(result.get("evidence", ""))])
		review += "## %s\n\n- Independent basis / 独立依据: %s\n- Evidence / 证据: %s\n- Does not prove / 不证明: %s\n\n" % [String(result.get("target", "")), String(result.get("independent_basis", "")), String(result.get("evidence", "")), String(result.get("does_not_prove", ""))]
	log_file.close()
	review_file.store_string(review)
	review_file.close()
	return FileAccess.file_exists(_output_dir.path_join("results.json")) and FileAccess.file_exists(_output_dir.path_join("command_log.txt")) and FileAccess.file_exists(_output_dir.path_join("review.md"))

