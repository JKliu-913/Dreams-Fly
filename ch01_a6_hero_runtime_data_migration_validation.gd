extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-a6-03a-hero-runtime-output="
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const HERO_ATTACK: AttackProfile = preload("res://ch01_a6_hero_attack_profile.tres")
const HERO_PROJECTILE: ProjectileProfile = preload("res://ch01_a6_hero_projectile_profile.tres")
const HERO_SCENE: PackedScene = preload("res://macrophage_shooter_runtime_actor.tscn")
const BINDER_PATH: String = "res://hero_card_shooter_visual_binder.gd"

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _observed_projectile: MacrophageShooterProjectilePreview


class ProbeTarget extends Node2D:
	var hp: int = 5

	func take_damage(amount: int) -> void:
		hp -= amount

	func is_alive() -> bool:
		return hp > 0

	func is_dead() -> bool:
		return hp <= 0


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable A6-03A output directory is writable / A6-03A稳定输出目录可写", output_ready, "The validation writes reports separately from the shared Resources under test.", "output=%s" % _output_dir, "Directory access does not prove hero runtime adoption.")
	if output_ready:
		_validate_serialized_contract()
		_validate_fail_closed_contracts()
		await _validate_mechanism_reads_attack_profile()
		await _validate_coordinator_range_boundaries()
		await _validate_visual_projectile_injection()
		_validate_binder_vfx_source_contract()
	var reports_written: bool = _write_reports()
	var passed: bool = output_ready and reports_written and _failure_count() == 0
	print("CH01_A6_HERO_RUNTIME_DATA_MIGRATION tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_serialized_contract() -> void:
	_assert_result("Hero Profile owns one valid shared AttackProfile reference / 英雄配置持有一个有效共享攻击配置引用", HERO_PROFILE.attack_profile == HERO_ATTACK and HERO_PROFILE.has_valid_runtime_values() and HERO_ATTACK.is_valid() and HERO_PROJECTILE.is_valid() and HERO_ATTACK.projectile_profile == HERO_PROJECTILE, "The serialized HeroCardProfile and shared Resource files are read directly and compared by identity.", "damage=%d interval=%.3f range=%.1f projectile=%s" % [HERO_ATTACK.damage, HERO_ATTACK.attack_interval_seconds, HERO_ATTACK.attack_range_px, HERO_ATTACK.projectile_profile.resource_path], "This does not yet prove a runtime reader uses the values.")
	_assert_result("Hero ProjectileProfile retains the locked visible delivery contract / 英雄投射物配置保留锁定的可见投递合同", HERO_PROJECTILE.speed_px_per_second == 420.0 and is_equal_approx(HERO_PROJECTILE.lifetime_seconds, 0.8) and is_equal_approx(HERO_PROJECTILE.initial_straight_distance_px, 24.0) and HERO_PROJECTILE.tracking_mode == ProjectileProfile.TRACKING_INITIAL_STRAIGHT_THEN_TRACKING and HERO_PROJECTILE.invalid_target_policy == ProjectileProfile.INVALID_TARGET_CONTINUE_LAST_DIRECTION and HERO_PROJECTILE.impact_resolution == ProjectileProfile.IMPACT_OPAQUE_BODY_FIRST_CONTACT and HERO_PROJECTILE.impact_vfx_resource_paths.size() == 2, "The ordered serialized Resource fields are inspected independently of the visual actor.", "speed=%.1f lifetime=%.2f initial=%.1f tracking=%s policy=%s impact=%s vfx=%s" % [HERO_PROJECTILE.speed_px_per_second, HERO_PROJECTILE.lifetime_seconds, HERO_PROJECTILE.initial_straight_distance_px, HERO_PROJECTILE.tracking_mode, HERO_PROJECTILE.invalid_target_policy, HERO_PROJECTILE.impact_resolution, HERO_PROJECTILE.impact_vfx_resource_paths], "This does not inspect sprite art quality or animation timing.")


func _validate_fail_closed_contracts() -> void:
	var missing_attack: HeroCardProfile = HERO_PROFILE.duplicate(true) as HeroCardProfile
	missing_attack.attack_profile = null
	var invalid_attack: AttackProfile = HERO_ATTACK.duplicate(true) as AttackProfile
	invalid_attack.projectile_profile = null
	var invalid_attack_holder: HeroCardProfile = HERO_PROFILE.duplicate(true) as HeroCardProfile
	invalid_attack_holder.attack_profile = invalid_attack
	var invalid_projectile: ProjectileProfile = HERO_PROJECTILE.duplicate(true) as ProjectileProfile
	invalid_projectile.visual_resource_path = "res://missing_hero_projectile.png"
	var visual: MacrophageShooterRuntimeActor = HERO_SCENE.instantiate() as MacrophageShooterRuntimeActor
	add_child(visual)
	var visual_rejected: bool = not visual.set_projectile_profile(invalid_projectile)
	visual.queue_free()
	_assert_result("Missing or invalid hero attack/projectile contracts fail closed / 缺失或非法英雄攻击投射物合同失败关闭", not missing_attack.has_valid_runtime_values() and not invalid_attack_holder.has_valid_runtime_values() and not invalid_projectile.is_valid() and visual_rejected, "Independent duplicate mutations are rejected by HeroCardProfile and the visual actor setup before a projectile can spawn.", "missing_attack=%s invalid_attack=%s invalid_projectile=%s visual_rejected=%s" % [missing_attack.has_valid_runtime_values(), invalid_attack_holder.has_valid_runtime_values(), invalid_projectile.is_valid(), visual_rejected], "This does not substitute a fallback attack or projectile configuration.")


func _validate_mechanism_reads_attack_profile() -> void:
	var profile_clone: HeroCardProfile = HERO_PROFILE.duplicate(true) as HeroCardProfile
	var hero: HeroCardGrayboxActor = HeroCardGrayboxActor.new()
	var target: ProbeTarget = ProbeTarget.new()
	add_child(hero)
	add_child(target)
	hero.initialize(profile_clone)
	hero.set_bound_target(target)
	await get_tree().process_frame
	var recorded_damages: Array[int] = []
	hero.attack_performed.connect(func(_target: Node2D, damage: int) -> void: recorded_damages.append(damage))
	var first_attack: bool = hero.tick_combat(0.0)
	var blocked_before_interval: bool = not hero.tick_combat(HERO_ATTACK.attack_interval_seconds - 0.001)
	var second_attack: bool = hero.tick_combat(0.002)
	var legacy_fields_removed: bool = not _has_property(profile_clone, &"hero_damage") and not _has_property(profile_clone, &"hero_attack_cooldown") and not _has_property(profile_clone, &"hero_attack_range_px")
	_assert_result("Hero attack damage and cooldown read AttackProfile after legacy HeroCard fields are removed / 旧英雄卡字段删除后英雄攻击伤害与冷却读取攻击配置", legacy_fields_removed and profile_clone.has_valid_runtime_values() and hero.is_alive() and first_attack and blocked_before_interval and second_attack and recorded_damages == [HERO_ATTACK.damage, HERO_ATTACK.damage] and is_equal_approx(hero.get_attack_cooldown_remaining(), HERO_ATTACK.attack_interval_seconds), "The actual HeroCardGrayboxActor ticks against a cloned Profile whose serialized contract no longer exposes legacy combat fields.", "legacy_fields_removed=%s profile_valid=%s runtime_damages=%s runtime_cooldown=%.3f" % [legacy_fields_removed, profile_clone.has_valid_runtime_values(), recorded_damages, hero.get_attack_cooldown_remaining()], "This does not settle damage before a visible projectile body impact.")
	hero.queue_free()
	target.queue_free()


func _validate_coordinator_range_boundaries() -> void:
	var results: Array[bool] = []
	var observations: Array[String] = []
	for distance: float in [359.0, 360.0, 361.0]:
		var context: Dictionary = _make_range_context(distance)
		var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
		await get_tree().process_frame
		var target: ProbeTarget = context["target"] as ProbeTarget
		target.global_position = Vector2(distance, 0.0)
		var expected_bound: bool = distance <= HERO_ATTACK.attack_range_px
		var acquired: bool = coordinator.try_acquire_target()
		var actual_distance: float = target.global_position.distance_to(Vector2.ZERO)
		results.append(acquired == expected_bound)
		observations.append("requested=%.1f actual=%.4f acquired=%s" % [distance, actual_distance, acquired])
		(context["root"] as Node).queue_free()
	_assert_result("Coordinator range boundary reads AttackProfile at 359/360/361px / 协调器在359/360/361像素读取攻击配置射程边界", results == [true, true, true] and not _has_property(HERO_PROFILE, &"hero_attack_range_px"), "A real EngagementCoordinator receives a HeroCardProfile without a legacy range field; candidates remain children of a real PathFollow2D and their resolved world positions are sampled before acquisition.", "attack_profile_range=%.1f legacy_range_removed=%s observations=%s" % [HERO_ATTACK.attack_range_px, not _has_property(HERO_PROFILE, &"hero_attack_range_px"), observations], "This does not change the independent 72px interception or 54px stop-gap contracts.")


func _make_range_context(distance: float) -> Dictionary:
	var root: Node2D = Node2D.new()
	add_child(root)
	var path: Path2D = Path2D.new()
	var curve: Curve2D = Curve2D.new()
	curve.add_point(Vector2.ZERO)
	curve.add_point(Vector2(500.0, 0.0))
	path.curve = curve
	root.add_child(path)
	var follow: PathFollow2D = PathFollow2D.new()
	path.add_child(follow)
	follow.progress = distance
	var target: ProbeTarget = ProbeTarget.new()
	follow.add_child(target)
	var profile_clone: HeroCardProfile = HERO_PROFILE.duplicate(true) as HeroCardProfile
	var hero: HeroCardGrayboxActor = HeroCardGrayboxActor.new()
	root.add_child(hero)
	hero.initialize(profile_clone)
	var coordinator: EngagementCoordinator = EngagementCoordinator.new()
	root.add_child(coordinator)
	coordinator.configure(profile_clone)
	coordinator.set_deployed_hero(hero, Vector2.ZERO, 0.0)
	coordinator.register_enemy(HeroCardEnemyAdapter.new(target, follow, 1))
	return {"root": root, "coordinator": coordinator, "target": target}


func _validate_visual_projectile_injection() -> void:
	_observed_projectile = null
	var actor: MacrophageShooterRuntimeActor = HERO_SCENE.instantiate() as MacrophageShooterRuntimeActor
	add_child(actor)
	actor.projectile_spawned.connect(_on_projectile_spawned)
	var profile_injected: bool = actor.set_projectile_profile(HERO_PROJECTILE)
	actor.set_direction(MacrophageShooterRuntimeActor.DIRECTION_EAST)
	actor.play_attack()
	await get_tree().create_timer(0.16).timeout
	var projectile: MacrophageShooterProjectilePreview = _observed_projectile
	var projectile_valid: bool = projectile != null and is_instance_valid(projectile) and projectile.speed_px_per_second == HERO_PROJECTILE.speed_px_per_second and is_equal_approx(projectile.lifetime_seconds, HERO_PROJECTILE.lifetime_seconds) and is_equal_approx(projectile.initial_straight_distance_px, HERO_PROJECTILE.initial_straight_distance_px) and projectile.tracking_mode == HERO_PROJECTILE.tracking_mode and projectile.invalid_target_policy == HERO_PROJECTILE.invalid_target_policy and projectile.impact_resolution == HERO_PROJECTILE.impact_resolution
	_assert_result("Visual actor injects ProjectileProfile values into the spawned projectile / 视觉角色将投射物配置值注入已生成投射物", profile_injected and projectile_valid, "The spawned runtime projectile is inspected directly after the F02 signal and compared against the separately serialized ProjectileProfile.", "spawned=%s speed=%.1f lifetime=%.2f initial=%.1f tracking=%s policy=%s" % [projectile != null, projectile.speed_px_per_second if projectile != null else -1.0, projectile.lifetime_seconds if projectile != null else -1.0, projectile.initial_straight_distance_px if projectile != null else -1.0, projectile.tracking_mode if projectile != null else "", projectile.invalid_target_policy if projectile != null else ""], "This does not prove body-first contact; the independent body-impact suite covers that geometry.")
	var test_impact_profile: ProjectileProfile = HERO_PROJECTILE.duplicate(true) as ProjectileProfile
	test_impact_profile.impact_vfx_resource_paths = PackedStringArray([
		HERO_PROJECTILE.impact_vfx_resource_paths[1],
		HERO_PROJECTILE.impact_vfx_resource_paths[0],
	])
	test_impact_profile.impact_vfx_duration_seconds = 0.40
	var manifest_paths: PackedStringArray = _manifest_hit_vfx_paths(actor.get_manifest())
	var profile_reinjected: bool = actor.set_projectile_profile(test_impact_profile)
	var self_vfx: MacrophageShooterHitVfx = actor.spawn_self_hit_feedback(&"a6_self_feedback")
	var impact_vfx: MacrophageShooterHitVfx = actor.spawn_projectile_impact_vfx(&"a6_projectile_impact", Vector2(64.0, 0.0))
	var self_first: Texture2D = _hit_vfx_texture(self_vfx)
	var impact_first: Texture2D = _hit_vfx_texture(impact_vfx)
	await get_tree().create_timer(0.09).timeout
	var self_second: Texture2D = _hit_vfx_texture(self_vfx)
	var impact_still_first: Texture2D = _hit_vfx_texture(impact_vfx)
	await get_tree().create_timer(0.10).timeout
	var self_finished: bool = self_vfx == null or not is_instance_valid(self_vfx) or self_vfx.is_queued_for_deletion()
	var impact_still_active: bool = impact_vfx != null and is_instance_valid(impact_vfx) and not impact_vfx.is_queued_for_deletion()
	await get_tree().create_timer(0.25).timeout
	var impact_finished: bool = impact_vfx == null or not is_instance_valid(impact_vfx) or impact_vfx.is_queued_for_deletion()
	var separated_vfx_channels: bool = profile_reinjected and manifest_paths.size() == 2 \
		and self_first != null and self_first.resource_path == manifest_paths[0] \
		and self_second != null and self_second.resource_path == manifest_paths[1] \
		and impact_first != null and impact_first.resource_path == test_impact_profile.impact_vfx_resource_paths[0] \
		and impact_still_first != null and impact_still_first.resource_path == test_impact_profile.impact_vfx_resource_paths[0] \
		and self_finished and impact_still_active and impact_finished and actor.get_active_hit_vfx_count() == 0
	_assert_result("Hero self-hit feedback stays manifest-owned while projectile impact VFX stays ProjectileProfile-owned / 英雄自身受击反馈仍由角色清单管理且弹体命中特效仍由投射物配置管理", separated_vfx_channels, "A valid cloned ProjectileProfile deliberately reverses its VFX frame paths and extends total duration to 0.40s; actual VFX nodes are compared against independently parsed manifest paths and their different cleanup windows.", "manifest=%s self=[%s,%s] projectile_first=%s self_finished_0.19=%s projectile_active_0.19=%s projectile_finished_0.44=%s" % [manifest_paths, self_first.resource_path if self_first != null else "", self_second.resource_path if self_second != null else "", impact_first.resource_path if impact_first != null else "", self_finished, impact_still_active, impact_finished], "This proves source ownership and timing separation, not artistic quality.")
	actor.queue_free()
	await get_tree().process_frame


func _on_projectile_spawned(projectile: MacrophageShooterProjectilePreview, _direction: StringName, _frame_index: int, _muzzle: Vector2) -> void:
	_observed_projectile = projectile


func _has_property(subject: Object, property_name: StringName) -> bool:
	for property_data: Dictionary in subject.get_property_list():
		if StringName(property_data.get("name", "")) == property_name:
			return true
	return false


func _hit_vfx_texture(vfx: MacrophageShooterHitVfx) -> Texture2D:
	if vfx == null or not is_instance_valid(vfx):
		return null
	var sprite: Sprite2D = vfx.get_node_or_null("HitVfxVisual") as Sprite2D
	return sprite.texture if sprite != null else null


func _manifest_hit_vfx_paths(manifest: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	var visual_data: Dictionary = manifest.get("hit_vfx", {}) as Dictionary
	for raw_frame: Variant in visual_data.get("frames", []) as Array:
		var frame: Dictionary = raw_frame as Dictionary
		var relative_path: String = String(frame.get("file", ""))
		if not relative_path.is_empty():
			result.append("res://art/heroes/ch01_macrophage_shooter/runtime_asset_pack_v0_1/" + relative_path)
	return result


func _validate_binder_vfx_source_contract() -> void:
	var source: String = FileAccess.get_file_as_string(BINDER_PATH)
	var self_callback_start: int = source.find("func _on_damage_received")
	var projectile_callback_start: int = source.find("func _on_projectile_body_impacted")
	var self_callback: String = source.substr(self_callback_start, projectile_callback_start - self_callback_start) if self_callback_start >= 0 and projectile_callback_start > self_callback_start else ""
	var projectile_callback: String = source.substr(projectile_callback_start, source.find("func _is_projectile_target_still_valid") - projectile_callback_start) if projectile_callback_start >= 0 else ""
	var separated_calls: bool = self_callback.contains("spawn_self_hit_feedback(source_id)") \
		and not self_callback.contains("spawn_projectile_impact_vfx") \
		and projectile_callback.contains("spawn_projectile_impact_vfx(source_id, position_world)") \
		and not projectile_callback.contains("spawn_self_hit_feedback")
	_assert_result("Binder routes damage_received to manifest feedback and body_impacted to ProjectileProfile impact / 绑定器将自身受击路由到角色清单且将身体命中路由到投射物配置", separated_calls, "The formal Binder source is independently sliced by callback boundary after the runtime VFX-node test has proved the two entry points resolve different Profile/manifest timelines.", "self_callback=%s projectile_callback=%s" % [self_callback.contains("spawn_self_hit_feedback"), projectile_callback.contains("spawn_projectile_impact_vfx")], "This source-contract check does not replace the body-contact geometry suite.")


func _read_output_directory() -> String:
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
	if _output_dir.is_empty():
		return false
	var payload: Dictionary = {"tests": _results.size(), "pass": _pass_count(), "fail": _failure_count(), "results": _results}
	var json_file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	var log_file: FileAccess = FileAccess.open(_output_dir.path_join("command_log.txt"), FileAccess.WRITE)
	var review_file: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	if json_file == null or log_file == null or review_file == null:
		return false
	json_file.store_string(JSON.stringify(payload, "\t"))
	json_file.close()
	var review: String = "# CH01 A6-03A Hero Runtime Data Migration / Ch01 A6-03A 英雄运行数据迁移\n\n"
	review += "- Scope / 范围: AttackProfile and ProjectileProfile adoption only; enemy engaged retaliation remains outside this batch. / 仅迁移攻击与投射物配置；敌人近身反击不在本批。\n"
	review += "- Result / 结果: %d/%d PASS.\n\n" % [_pass_count(), _results.size()]
	for result: Dictionary in _results:
		log_file.store_line("[%s] %s :: %s" % ["PASS" if bool(result.get("passed", false)) else "FAIL", String(result.get("target", "")), String(result.get("evidence", ""))])
		review += "## %s\n\n- Independent basis / 独立依据: %s\n- Evidence / 证据: %s\n- Does not prove / 不证明: %s\n\n" % [String(result.get("target", "")), String(result.get("independent_basis", "")), String(result.get("evidence", "")), String(result.get("does_not_prove", ""))]
	log_file.close()
	review_file.store_string(review)
	review_file.close()
	return true

