extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-b1-hero-cooldown-output="
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const HERO_SCENE: PackedScene = preload("res://hero_card_graybox_actor.tscn")

class HudCooldownProbe extends Node2D:
	var profile: HeroCardProfile
	var remaining_seconds: float = 0.0

	func get_runtime_profile() -> HeroCardProfile:
		return profile

	func get_manager_state_name() -> StringName:
		return &"cooldown"

	func get_battle_result() -> StringName:
		return &""

	func get_hero_hp() -> int:
		return 0

	func get_cooldown_remaining() -> float:
		return remaining_seconds

	func is_enabled() -> bool:
		return true

	func is_engaged() -> bool:
		return false

	func is_targeting() -> bool:
		return false

	func get_deploy_temporary_modifier_state() -> TemporaryModifierRuntime.EffectState:
		return TemporaryModifierRuntime.EffectState.NONE

	func get_deploy_temporary_modifier_remaining_seconds() -> float:
		return 0.0


var _output_dir: String = ""
var _results: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var directory_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable B1-03 output directory is writable / B1-03稳定输出目录可写", directory_ready, "Reports are written outside the Resources under test.", "output=%s" % _output_dir, "Directory access does not prove cooldown behavior.")
	if directory_ready:
		await _validate_default_runtime_boundary()
		await _validate_disconnected_signal_cleanup()
		await _validate_clone_runtime_authority()
		await _validate_invalid_contracts_fail_closed()
		await _validate_hud_mask_denominator()
	var reports_written: bool = _write_reports()
	var passed: bool = directory_ready and reports_written and _failure_count() == 0
	print("CH01_B1_HERO_REDEPLOY_COOLDOWN_RUNTIME_MIGRATION tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_default_runtime_boundary() -> void:
	var fixture: Dictionary = await _create_manager_fixture(HERO_PROFILE)
	var manager: HeroCardManager = fixture["manager"] as HeroCardManager
	var validator: HeroCardPlacementValidator = fixture["validator"] as HeroCardPlacementValidator
	var first_result: HeroCardPlacementResult = validator.validate_world_position(Vector2(200.0, 0.0))
	var deployed: bool = manager.begin_deploy() and manager.confirm_deploy(first_result)
	var hero: HeroCardGrayboxActor = manager.get_hero()
	if hero != null:
		hero.take_damage(hero.get_max_hp())
	var initial_cooldown: float = manager.get_cooldown_remaining()
	manager.cooldown_tick(9.99)
	var state_at_999: HeroCardManager.State = manager.get_state()
	var blocked_at_999: bool = not manager.begin_deploy()
	manager.cooldown_tick(0.01)
	var ready_at_1000: bool = manager.get_state() == HeroCardManager.State.READY
	var redeployed: bool = ready_at_1000 and manager.begin_deploy() and manager.confirm_deploy(first_result)
	_assert_result("Death cooldown uses the shared 10.0-second value at both runtime boundaries / 死亡冷却在两个运行边界使用共享10秒值", deployed and is_equal_approx(HERO_PROFILE.get_effective_redeploy_cooldown_seconds(), 10.0) and is_equal_approx(initial_cooldown, 10.0) and state_at_999 == HeroCardManager.State.COOLDOWN and blocked_at_999 and ready_at_1000 and redeployed and manager.get_current_deploy_cost() == 0, "Real HeroCardManager state and a real hero death are observed around 9.99 and 10.00 seconds.", "initial=%.3f state_9.99=%s ready_10=%s redeployed=%s cost=%d" % [initial_cooldown, HeroCardManager.State.keys()[state_at_999], ready_at_1000, redeployed, manager.get_current_deploy_cost()], "This does not approve the 10-second test value as final balance.")
	_cleanup_fixture(fixture)


func _validate_disconnected_signal_cleanup() -> void:
	var fixture: Dictionary = await _create_manager_fixture(HERO_PROFILE)
	var manager: HeroCardManager = fixture["manager"] as HeroCardManager
	var validator: HeroCardPlacementValidator = fixture["validator"] as HeroCardPlacementValidator
	var hero_parent: Node2D = fixture["hero_parent"] as Node2D
	var result: HeroCardPlacementResult = validator.validate_world_position(Vector2(200.0, 0.0))
	var deployed: bool = manager.begin_deploy() and manager.confirm_deploy(result)
	var hero: HeroCardGrayboxActor = manager.get_hero()
	var callback_was_connected: bool = hero != null and hero.died.is_connected(manager._on_hero_died)
	if callback_was_connected:
		hero.died.disconnect(manager._on_hero_died)
	if hero != null:
		manager.hero_died(hero)
	await get_tree().process_frame
	var cleared_reference: bool = manager.get_hero() == null
	var children_after_cleanup: int = hero_parent.get_child_count()
	var cleared_tree: bool = children_after_cleanup == 0
	var entered_cooldown: bool = manager.get_state() == HeroCardManager.State.COOLDOWN and is_equal_approx(manager.get_cooldown_remaining(), 10.0)
	manager.cooldown_tick(10.0)
	var redeployed: bool = manager.get_state() == HeroCardManager.State.READY and manager.begin_deploy() and manager.confirm_deploy(result)
	_assert_result("Disconnected death signal still clears the owned hero and completes cooldown / 断开死亡信号仍清理持有英雄并完成冷却", deployed and callback_was_connected and cleared_reference and cleared_tree and entered_cooldown and redeployed, "The real deployed hero signal is intentionally disconnected before the manager receives the same valid hero through its death lifecycle entry.", "connected_before=%s hero_ref_cleared=%s children_after_cleanup=%d cooldown_start=10.000 redeployed=%s children_after_redeploy=%d" % [callback_was_connected, cleared_reference, children_after_cleanup, redeployed, hero_parent.get_child_count()], "This does not test external ownership of a hero that was never deployed by this manager.")
	_cleanup_fixture(fixture)


func _validate_clone_runtime_authority() -> void:
	var clone: HeroCardProfile = HERO_PROFILE.duplicate_deep() as HeroCardProfile
	var cooldown_definition: SharedStatDefinition = _find_definition(clone.shared_stat_block, SharedStatDefinition.STAT_COOLDOWN_DURATION)
	var legacy_mirror_present: bool = false
	for property: Dictionary in clone.get_property_list():
		if StringName(property.get("name", "")) == &"redeploy_cooldown":
			legacy_mirror_present = true
			break
	if cooldown_definition != null:
		cooldown_definition.base_value = 3.0
	var fixture: Dictionary = await _create_manager_fixture(clone)
	var manager: HeroCardManager = fixture["manager"] as HeroCardManager
	var validator: HeroCardPlacementValidator = fixture["validator"] as HeroCardPlacementValidator
	var result: HeroCardPlacementResult = validator.validate_world_position(Vector2(200.0, 0.0))
	var deployed: bool = manager.begin_deploy() and manager.confirm_deploy(result)
	var hero: HeroCardGrayboxActor = manager.get_hero()
	if hero != null:
		hero.take_damage(hero.get_max_hp())
	var initial_cooldown: float = manager.get_cooldown_remaining()
	manager.cooldown_tick(2.99)
	var blocked_before_boundary: bool = manager.get_state() == HeroCardManager.State.COOLDOWN and not manager.begin_deploy()
	manager.cooldown_tick(0.01)
	var ready_after_boundary: bool = manager.get_state() == HeroCardManager.State.READY
	_assert_result("A clone local cooldown changes runtime duration without a legacy mirror / 克隆单位本地冷却改变运行时长且无旧镜像", deployed and not legacy_mirror_present and is_equal_approx(clone.get_effective_redeploy_cooldown_seconds(), 3.0) and is_equal_approx(initial_cooldown, 3.0) and blocked_before_boundary and ready_after_boundary, "A deep-cloned HeroCardProfile mutates only its cooldown shared-stat definition before a real manager death cycle, while its actual property list is checked for the retired mirror.", "legacy_mirror_present=%s effective=%.3f initial=%.3f blocked_2.99=%s ready_3=%s" % [legacy_mirror_present, clone.get_effective_redeploy_cooldown_seconds(), initial_cooldown, blocked_before_boundary, ready_after_boundary], "This does not authorize live profile mutation after deployment.")
	_cleanup_fixture(fixture)


func _validate_invalid_contracts_fail_closed() -> void:
	var missing_profile: HeroCardProfile = HERO_PROFILE.duplicate_deep() as HeroCardProfile
	missing_profile.shared_stat_block = null
	var unknown_profile: HeroCardProfile = HERO_PROFILE.duplicate_deep() as HeroCardProfile
	var unknown_definition: SharedStatDefinition = _find_definition(unknown_profile.shared_stat_block, SharedStatDefinition.STAT_COOLDOWN_DURATION)
	if unknown_definition != null:
		unknown_definition.numeric_status = "unknown_status"
	var missing_fixture: Dictionary = await _create_manager_fixture(missing_profile)
	var unknown_fixture: Dictionary = await _create_manager_fixture(unknown_profile)
	var missing_manager: HeroCardManager = missing_fixture["manager"] as HeroCardManager
	var unknown_manager: HeroCardManager = unknown_fixture["manager"] as HeroCardManager
	_assert_result("Missing or unknown cooldown contract fails closed before deployment / 缺失或未知冷却合同在部署前失败关闭", not missing_profile.has_valid_runtime_values() and not unknown_profile.has_valid_runtime_values() and not missing_manager.begin_deploy() and not unknown_manager.begin_deploy() and missing_manager.get_state() == HeroCardManager.State.READY and unknown_manager.get_state() == HeroCardManager.State.READY, "Malformed cloned resources are offered to independently configured real HeroCardManager instances.", "missing_valid=%s unknown_valid=%s missing_begin=%s unknown_begin=%s" % [missing_profile.has_valid_runtime_values(), unknown_profile.has_valid_runtime_values(), missing_manager.begin_deploy(), unknown_manager.begin_deploy()], "This does not test an invalid profile injected after an already-valid hero death.")
	_cleanup_fixture(missing_fixture)
	_cleanup_fixture(unknown_fixture)


func _validate_hud_mask_denominator() -> void:
	var clone: HeroCardProfile = HERO_PROFILE.duplicate_deep() as HeroCardProfile
	var definition: SharedStatDefinition = _find_definition(clone.shared_stat_block, SharedStatDefinition.STAT_COOLDOWN_DURATION)
	if definition != null:
		definition.base_value = 4.0
	var probe: HudCooldownProbe = HudCooldownProbe.new()
	probe.profile = clone
	probe.remaining_seconds = 2.0
	var world: Node2D = Node2D.new()
	var hud: HeroCardHUDInputController = HeroCardHUDInputController.new()
	add_child(probe)
	add_child(world)
	add_child(hud)
	var configured: bool = hud.configure(probe, world)
	await get_tree().process_frame
	var bar: ProgressBar = hud.find_child("HeroCardCooldownMask", true, false) as ProgressBar
	_assert_result("HUD cooldown mask uses the effective shared duration as its denominator / HUD冷却遮罩以有效共享时长为分母", configured and bar != null and bar.visible and is_equal_approx(bar.value, 0.5) and hud.get_status_text().contains("Mask 50% / 冷却遮罩 50%"), "A separate HUD instance receives a clone profile through its controller boundary; remaining 2.0 over effective 4.0 is observed on the real ProgressBar.", "effective=%.3f remaining=%.3f bar=%.3f status=%s" % [clone.get_effective_redeploy_cooldown_seconds(), probe.remaining_seconds, bar.value if bar != null else -1.0, hud.get_status_text()], "This does not assess final HUD art or localization.")
	for node: Node in [hud, world, probe]:
		if is_instance_valid(node):
			node.queue_free()


func _create_manager_fixture(profile: HeroCardProfile) -> Dictionary:
	var path: Path2D = Path2D.new()
	var curve: Curve2D = Curve2D.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(800.0, 0.0))
	path.curve = curve
	var hero_parent: Node2D = Node2D.new()
	var coordinator: EngagementCoordinator = EngagementCoordinator.new()
	var manager: HeroCardManager = HeroCardManager.new()
	add_child(path)
	add_child(hero_parent)
	add_child(coordinator)
	add_child(manager)
	var validator: HeroCardPlacementValidator = HeroCardPlacementValidator.new(path, 104.0)
	manager.configure(profile, HERO_SCENE, validator, coordinator, hero_parent)
	await get_tree().process_frame
	return {"path": path, "hero_parent": hero_parent, "coordinator": coordinator, "manager": manager, "validator": validator}


func _cleanup_fixture(fixture: Dictionary) -> void:
	for key: StringName in [&"manager", &"coordinator", &"hero_parent", &"path"]:
		var node: Node = fixture.get(key, null) as Node
		if node != null and is_instance_valid(node):
			node.queue_free()


func _find_definition(block: UnitStatBlock, stat_id: StringName) -> SharedStatDefinition:
	if block == null:
		return null
	for definition: SharedStatDefinition in block.stat_definitions:
		if definition != null and definition.stat_id == stat_id:
			return definition
	return null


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
	var review: String = "# CH01 B1-03 Hero Redeploy Cooldown Runtime Migration / Ch01 B1-03 英雄重新部署冷却运行迁移\n\n"
	review += "- Result / 结果: %d/%d PASS.\n\n" % [_pass_count(), _results.size()]
	for result: Dictionary in _results:
		log_file.store_line("[%s] %s :: %s" % ["PASS" if bool(result.get("passed", false)) else "FAIL", String(result.get("target", "")), String(result.get("evidence", ""))])
		review += "## %s\n\n- Independent basis / 独立依据: %s\n- Evidence / 证据: %s\n- Does not prove / 不证明: %s\n\n" % [String(result.get("target", "")), String(result.get("independent_basis", "")), String(result.get("evidence", "")), String(result.get("does_not_prove", ""))]
	log_file.close()
	review_file.store_string(review)
	review_file.close()
	return FileAccess.file_exists(_output_dir.path_join("results.json")) and FileAccess.file_exists(_output_dir.path_join("command_log.txt")) and FileAccess.file_exists(_output_dir.path_join("review.md"))

