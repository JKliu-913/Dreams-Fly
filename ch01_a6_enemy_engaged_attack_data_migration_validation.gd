extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-a6-03b-enemy-engaged-output="
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const HERO_SCENE: PackedScene = preload("res://hero_card_graybox_actor.tscn")
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const SWIFT_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres")
const DENSE_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres")

var _output_dir: String = ""
var _results: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _resolve_output_directory()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable A6-03B output directory is writable / A6-03B稳定输出目录可写", output_ready, "The validation writes independent output outside the Resources under test.", "output=%s" % _output_dir, "Directory access does not prove combat ownership.")
	if output_ready:
		_validate_real_profile_contracts()
		await _validate_clone_profile_switching()
		await _validate_legacy_hero_fields_are_removed()
		await _validate_invalid_contracts_fail_closed()
		await _validate_bound_enemy_cannot_retaliate()
		await _validate_single_large_delta_strike()
		await _validate_cleanup_after_hero_death()
	var reports_written: bool = _write_reports()
	print("CH01_A6_ENEMY_ENGAGED_ATTACK_DATA_MIGRATION tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if output_ready and reports_written and _failure_count() == 0 else 1)


func _validate_real_profile_contracts() -> void:
	var profiles: Array[EnemyProfile] = [SLIME_PROFILE, SWIFT_PROFILE, DENSE_PROFILE]
	var valid: bool = true
	var observations: Array[String] = []
	for profile: EnemyProfile in profiles:
		valid = valid and profile.is_valid() and profile.get_effective_engaged_attack_damage() == 1 and is_equal_approx(profile.get_effective_engaged_attack_interval_s(), 1.0)
		observations.append("%s=%d/%.2fs" % [profile.enemy_id, profile.get_effective_engaged_attack_damage(), profile.get_effective_engaged_attack_interval_s()])
	_assert_result("Three real EnemyProfiles own the current 1 damage / 1.0 second engaged attack values / 三类真实敌人配置拥有当前1伤害每1秒近战反击值", valid, "The three serialized EnemyProfile Resources are read directly, independently of HeroCardProfile.", "profiles=%s" % [observations], "This does not claim these test values are final balance.")


func _validate_clone_profile_switching() -> void:
	var first_profile: EnemyProfile = SLIME_PROFILE.duplicate(true) as EnemyProfile
	first_profile.shared_stat_block.get_definition(SharedStatDefinition.STAT_ATTACK_DAMAGE).base_value = 2.0
	first_profile.shared_stat_block.get_definition(SharedStatDefinition.STAT_ATTACK_INTERVAL).base_value = 0.4
	var second_profile: EnemyProfile = SWIFT_PROFILE.duplicate(true) as EnemyProfile
	second_profile.shared_stat_block.get_definition(SharedStatDefinition.STAT_ATTACK_DAMAGE).base_value = 3.0
	second_profile.shared_stat_block.get_definition(SharedStatDefinition.STAT_ATTACK_INTERVAL).base_value = 0.7
	var context: Dictionary = await _make_context(first_profile, 70.0)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var hero: HeroCardGrayboxActor = context["hero"] as HeroCardGrayboxActor
	var first: Dictionary = context["enemy"] as Dictionary
	var hp_before: int = hero.get_hp()
	coordinator.tick(0.399)
	var blocked_before_first_interval: bool = hero.get_hp() == hp_before and _attack_count(first["actor"] as EnemyCh01BilirubinSlime) == 0
	coordinator.tick(0.002)
	var first_landed: bool = hero.get_hp() == hp_before - 2 and _attack_count(first["actor"] as EnemyCh01BilirubinSlime) == 1
	coordinator.unregister_enemy(first["adapter"] as HeroCardEnemyAdapter)
	var second: Dictionary = await _add_real_enemy(context, second_profile, 70.0, 2)
	coordinator.register_enemy(second["adapter"] as HeroCardEnemyAdapter)
	coordinator.tick(0.0)
	var hp_after_first: int = hero.get_hp()
	coordinator.tick(0.699)
	var blocked_before_second_interval: bool = hero.get_hp() == hp_after_first and _attack_count(second["actor"] as EnemyCh01BilirubinSlime) == 0
	coordinator.tick(0.002)
	var second_landed: bool = hero.get_hp() == hp_after_first - 3 and _attack_count(second["actor"] as EnemyCh01BilirubinSlime) == 1
	_assert_result("Engaged attack contract locks current EnemyProfile and re-locks after target switch / 近战反击合同锁定当前敌人配置并在切换目标后重新锁定", blocked_before_first_interval and first_landed and blocked_before_second_interval and second_landed, "Two legal cloned EnemyProfiles are injected into real enemy scenes in sequence; Hero HP and real AnimatedSprite attack playback are sampled around each profile's independent cooldown boundary.", "first=2/0.4 hp=%d second=3/0.7 hp=%d" % [hp_after_first, hero.get_hp()], "This does not add multi-hit catch-up for a large delta.")
	await _free_context(context)


func _validate_legacy_hero_fields_are_removed() -> void:
	var hero_profile: HeroCardProfile = HERO_PROFILE.duplicate(true) as HeroCardProfile
	var context: Dictionary = await _make_context(SLIME_PROFILE, 70.0, hero_profile)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var hero: HeroCardGrayboxActor = context["hero"] as HeroCardGrayboxActor
	var hp_before: int = hero.get_hp()
	coordinator.tick(0.999)
	var unchanged_before_enemy_interval: bool = hero.get_hp() == hp_before
	coordinator.tick(0.002)
	var legacy_fields_removed: bool = not _has_property(hero_profile, &"enemy_engaged_damage") and not _has_property(hero_profile, &"enemy_engaged_attack_cooldown")
	_assert_result("Removed HeroCard engaged fields do not participate in enemy retaliation / 已删除英雄卡近战字段不参与敌人反击", legacy_fields_removed and unchanged_before_enemy_interval and hero.get_hp() == hp_before - SLIME_PROFILE.get_effective_engaged_attack_damage(), "A cloned HeroCardProfile no longer exposes enemy-engaged combat fields while a real EnemyProfile remains 1/1.0.", "legacy_fields_removed=%s hp=%d->%d" % [legacy_fields_removed, hp_before, hero.get_hp()], "This does not remove the EnemyProfile retaliation contract.")
	await _free_context(context)


func _validate_invalid_contracts_fail_closed() -> void:
	var missing_context: Dictionary = await _make_context(SLIME_PROFILE, 70.0)
	var missing_coordinator: EngagementCoordinator = missing_context["coordinator"] as EngagementCoordinator
	var missing_hero: HeroCardGrayboxActor = missing_context["hero"] as HeroCardGrayboxActor
	var missing_enemy: EnemyCh01BilirubinSlime = (missing_context["enemy"] as Dictionary)["actor"] as EnemyCh01BilirubinSlime
	var missing_signals: Array[Node2D] = []
	missing_coordinator.engaged_attack_configuration_invalid.connect(func(invalid_enemy: Node2D) -> void: missing_signals.append(invalid_enemy))
	missing_enemy.set("_runtime_profile", null)
	var missing_hp_before: int = missing_hero.get_hp()
	missing_coordinator.tick(2.0)
	_assert_result("Missing EnemyProfile fails closed without attack animation / 缺失敌人配置失败关闭且不播放攻击", missing_hero.get_hp() == missing_hp_before and _attack_count(missing_enemy) == 0 and missing_signals.size() == 1, "A real engaged enemy loses its runtime EnemyProfile after engagement; Hero HP, attack animation count, and the coordinator configuration-error signal are observed.", "hp=%d attacks=%d invalid_signals=%d" % [missing_hero.get_hp(), _attack_count(missing_enemy), missing_signals.size()], "This does not claim a missing profile can remain a legal gameplay configuration.")
	await _free_context(missing_context)

	var invalid_profile: EnemyProfile = SLIME_PROFILE.duplicate(true) as EnemyProfile
	var invalid_context: Dictionary = await _make_context(invalid_profile, 70.0)
	var invalid_coordinator: EngagementCoordinator = invalid_context["coordinator"] as EngagementCoordinator
	var invalid_hero: HeroCardGrayboxActor = invalid_context["hero"] as HeroCardGrayboxActor
	var invalid_enemy: EnemyCh01BilirubinSlime = (invalid_context["enemy"] as Dictionary)["actor"] as EnemyCh01BilirubinSlime
	var invalid_signals: Array[Node2D] = []
	invalid_coordinator.engaged_attack_configuration_invalid.connect(func(configuration_enemy: Node2D) -> void: invalid_signals.append(configuration_enemy))
	invalid_profile.shared_stat_block.get_definition(SharedStatDefinition.STAT_ATTACK_DAMAGE).base_value = 0.0
	var invalid_hp_before: int = invalid_hero.get_hp()
	invalid_coordinator.tick(2.0)
	_assert_result("Runtime-invalid EnemyProfile fails closed without attack animation / 运行中非法敌人配置失败关闭且不播放攻击", invalid_hero.get_hp() == invalid_hp_before and _attack_count(invalid_enemy) == 0 and invalid_signals.size() == 1, "A valid runtime EnemyProfile becomes invalid after engagement; current EnemyProfile validation, attack animation count, and the coordinator configuration-error signal are observed.", "hp=%d attacks=%d invalid_signals=%d" % [invalid_hero.get_hp(), _attack_count(invalid_enemy), invalid_signals.size()], "This does not alter the enemy profile source of truth or add fallback values.")
	await _free_context(invalid_context)


func _validate_bound_enemy_cannot_retaliate() -> void:
	var context: Dictionary = await _make_context(SLIME_PROFILE, 120.0)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var hero: HeroCardGrayboxActor = context["hero"] as HeroCardGrayboxActor
	var enemy: EnemyCh01BilirubinSlime = (context["enemy"] as Dictionary)["actor"] as EnemyCh01BilirubinSlime
	var hp_before: int = hero.get_hp()
	coordinator.tick(2.0)
	_assert_result("BOUND remote enemy does not retaliate before the 72px ENGAGED threshold / 远程绑定敌人在72像素近身交战阈值前不反击", coordinator.get_bound_enemy() != null and coordinator.get_engaged_enemy() == null and hero.get_hp() == hp_before and _attack_count(enemy) == 0, "The real EnemyProfile actor is 120px from the deployed Hero: within 360px binding range and outside the independently configured 72px interception threshold.", "bound=%s engaged=%s hp=%d attacks=%d" % [coordinator.get_bound_enemy() != null, coordinator.get_engaged_enemy() != null, hero.get_hp(), _attack_count(enemy)], "This does not alter target acquisition or stop-gap rules.")
	await _free_context(context)


func _validate_single_large_delta_strike() -> void:
	var context: Dictionary = await _make_context(SLIME_PROFILE, 70.0)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var hero: HeroCardGrayboxActor = context["hero"] as HeroCardGrayboxActor
	var enemy: EnemyCh01BilirubinSlime = (context["enemy"] as Dictionary)["actor"] as EnemyCh01BilirubinSlime
	var hp_before: int = hero.get_hp()
	coordinator.tick(3.0)
	_assert_result("Large delta settles at most one engaged enemy strike / 大帧步至多结算一次近身敌人反击", hero.get_hp() == hp_before - 1 and _attack_count(enemy) == 1, "One real engaged EnemyProfile receives delta=3.0; HP and real attack animation are sampled after one coordinator tick.", "hp=%d->%d attacks=%d" % [hp_before, hero.get_hp(), _attack_count(enemy)], "This does not implement catch-up strikes for elapsed intervals.")
	await _free_context(context)


func _validate_cleanup_after_hero_death() -> void:
	var context: Dictionary = await _make_context(SLIME_PROFILE, 70.0)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var hero: HeroCardGrayboxActor = context["hero"] as HeroCardGrayboxActor
	var adapter: HeroCardEnemyAdapter = (context["enemy"] as Dictionary)["adapter"] as HeroCardEnemyAdapter
	hero.take_damage(hero.get_hp())
	coordinator.tick(2.0)
	_assert_result("Hero death clears engaged attack state and resumes the enemy / 英雄死亡清理近身反击状态并恢复敌人移动", coordinator.get_engaged_enemy() == null and coordinator.get_bound_enemy() == null and not adapter.is_movement_paused(), "The real hero died signal drives coordinator cleanup before a later attack tick.", "bound=%s engaged=%s paused=%s" % [coordinator.get_bound_enemy() != null, coordinator.get_engaged_enemy() != null, adapter.is_movement_paused()], "This does not cover the separate 10-second redeploy UI flow.")
	await _free_context(context)


func _make_context(profile: EnemyProfile, distance: float, hero_profile: HeroCardProfile = HERO_PROFILE) -> Dictionary:
	var root: Node2D = Node2D.new()
	add_child(root)
	var path: Path2D = Path2D.new()
	var curve: Curve2D = Curve2D.new()
	curve.add_point(Vector2.ZERO)
	curve.add_point(Vector2(600.0, 0.0))
	path.curve = curve
	root.add_child(path)
	var hero: HeroCardGrayboxActor = HERO_SCENE.instantiate() as HeroCardGrayboxActor
	root.add_child(hero)
	hero.initialize(hero_profile)
	hero.global_position = Vector2.ZERO
	var coordinator: EngagementCoordinator = EngagementCoordinator.new()
	root.add_child(coordinator)
	coordinator.configure(hero_profile)
	coordinator.set_deployed_hero(hero, Vector2.ZERO, 0.0)
	var context: Dictionary = {"root": root, "path": path, "hero": hero, "coordinator": coordinator}
	context["enemy"] = await _add_real_enemy(context, profile, distance, 1)
	coordinator.register_enemy((context["enemy"] as Dictionary)["adapter"] as HeroCardEnemyAdapter)
	coordinator.tick(0.0)
	return context


func _add_real_enemy(context: Dictionary, profile: EnemyProfile, distance: float, spawn_order: int) -> Dictionary:
	var follow: PathFollow2D = PathFollow2D.new()
	follow.rotates = false
	(context["path"] as Path2D).add_child(follow)
	follow.progress = distance
	var actor: EnemyCh01BilirubinSlime = profile.scene.instantiate() as EnemyCh01BilirubinSlime
	follow.add_child(actor)
	await get_tree().process_frame
	var configured: bool = actor.configure_profile(profile)
	var adapter: HeroCardEnemyAdapter = HeroCardEnemyAdapter.new(actor, follow, spawn_order)
	return {"actor": actor, "adapter": adapter, "configured": configured}


func _attack_count(enemy: EnemyCh01BilirubinSlime) -> int:
	var sprite: AnimatedSprite2D = enemy.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D if enemy != null and is_instance_valid(enemy) else null
	return 1 if sprite != null and sprite.animation == EnemyCh01BilirubinSlime.ANIM_ATTACK else 0


func _has_property(subject: Object, property_name: StringName) -> bool:
	for property_data: Dictionary in subject.get_property_list():
		if StringName(property_data.get("name", "")) == property_name:
			return true
	return false


func _free_context(context: Dictionary) -> void:
	var root: Node = context.get("root") as Node
	if root != null and is_instance_valid(root):
		root.queue_free()
	await get_tree().process_frame


func _resolve_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			return raw.simplify_path() if raw.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw).simplify_path()
	return ""


func _assert_result(target: String, passed: bool, independent_basis: String, evidence: String, does_not_prove: String) -> void:
	_results.append({"target": target, "passed": passed, "independent_basis": independent_basis, "evidence": evidence, "does_not_prove": does_not_prove})
	print("%s: %s :: %s" % ["PASS" if passed else "FAIL", target, evidence])


func _failure_count() -> int:
	var failures: int = 0
	for result: Dictionary in _results:
		failures += 0 if bool(result.get("passed", false)) else 1
	return failures


func _pass_count() -> int:
	return _results.size() - _failure_count()


func _write_reports() -> bool:
	var results_file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	var log_file: FileAccess = FileAccess.open(_output_dir.path_join("command_log.txt"), FileAccess.WRITE)
	var review_file: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	if results_file == null or log_file == null or review_file == null:
		return false
	results_file.store_string(JSON.stringify({"tests": _results.size(), "pass": _pass_count(), "fail": _failure_count(), "results": _results}, "\t"))
	results_file.close()
	var review: String = "# CH01 A6-03B Enemy Engaged Attack Data Migration / Ch01 A6-03B 敌人近身反击数据迁移\n\n"
	for result: Dictionary in _results:
		log_file.store_line("[%s] %s :: %s" % ["PASS" if bool(result.get("passed", false)) else "FAIL", String(result.get("target", "")), String(result.get("evidence", ""))])
		review += "## %s\n\n- Independent basis / 独立依据: %s\n- Evidence / 证据: %s\n- Does not prove / 不证明: %s\n\n" % [String(result.get("target", "")), String(result.get("independent_basis", "")), String(result.get("evidence", "")), String(result.get("does_not_prove", ""))]
	log_file.close()
	review_file.store_string(review)
	review_file.close()
	return true

