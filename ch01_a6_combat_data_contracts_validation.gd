extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-a6-contract-output="
const TOWER_ATTACK: AttackProfile = preload("res://ch01_a6_tower_attack_profile.tres")
const TOWER_LV2_ATTACK: AttackProfile = preload("res://ch01_a6_tower_lv2_attack_profile.tres")
const HERO_ATTACK: AttackProfile = preload("res://ch01_a6_hero_attack_profile.tres")
const TOWER_PROJECTILE: ProjectileProfile = preload("res://ch01_a6_tower_projectile_profile.tres")
const HERO_PROJECTILE: ProjectileProfile = preload("res://ch01_a6_hero_projectile_profile.tres")
const LV1_TO_LV2: UpgradeDefinition = preload("res://ch01_a6_antibody_lv1_to_lv2_upgrade.tres")
const ENEMY_PROFILES: Array[EnemyProfile] = [
	preload("res://enemy_ch01_bilirubin_slime_profile.tres"),
	preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres"),
	preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres"),
]

var _results: Array[Dictionary] = []
var _output_dir: String = ""


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var directory_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable A6 contract output directory is writable / A6合同稳定输出目录可写", directory_ready, "Validation writes separate reports outside the Resource under test.", "output=%s" % _output_dir, "Directory access does not prove the contract itself.")
	if directory_ready:
		_validate_valid_contracts()
		_validate_tower_lifetime_chase_bound()
		_validate_attack_fail_closed()
		_validate_projectile_fail_closed()
		_validate_upgrade_fail_closed()
	var reports_written: bool = _write_reports()
	var passed: bool = directory_ready and reports_written and _failure_count() == 0
	print("CH01_A6_COMBAT_DATA_CONTRACTS tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_valid_contracts() -> void:
	_assert_result("Tower Lv1/Lv2 AttackProfiles retain the shared 0.8-second baseline and projectile reference / 塔Lv1/Lv2攻击配置保留共享0.8秒基础值与同一投射物引用", TOWER_PROJECTILE.is_valid() and TOWER_ATTACK.is_valid() and TOWER_LV2_ATTACK.is_valid() and TOWER_ATTACK.projectile_profile == TOWER_PROJECTILE and TOWER_LV2_ATTACK.projectile_profile == TOWER_PROJECTILE and TOWER_ATTACK.damage == 1 and TOWER_LV2_ATTACK.damage == 1 and is_equal_approx(TOWER_ATTACK.attack_interval_seconds, 0.8) and is_equal_approx(TOWER_LV2_ATTACK.attack_interval_seconds, 0.8) and is_equal_approx(TOWER_ATTACK.attack_range_px, 220.0) and is_equal_approx(TOWER_LV2_ATTACK.attack_range_px, 220.0) and is_equal_approx(TOWER_PROJECTILE.speed_px_per_second, 560.0) and TOWER_PROJECTILE.invalid_target_policy == ProjectileProfile.INVALID_TARGET_CLEAR_IMMEDIATELY and TOWER_PROJECTILE.impact_resolution == ProjectileProfile.IMPACT_OPAQUE_BODY_FIRST_CONTACT, "Serialized AttackProfile baselines are compared directly; the B1 UnitStatBlock migration separately owns the Lv2 effective interval.", "lv1_base=%.2fs lv2_base=%.2fs damage=%d range=%.1f speed=%.1f policy=%s impact=%s" % [TOWER_ATTACK.attack_interval_seconds, TOWER_LV2_ATTACK.attack_interval_seconds, TOWER_ATTACK.damage, TOWER_ATTACK.attack_range_px, TOWER_PROJECTILE.speed_px_per_second, TOWER_PROJECTILE.invalid_target_policy, TOWER_PROJECTILE.impact_resolution], "This does not connect the Resources to the tower runtime.")
	_assert_result("Projectile contracts carry complete ordered tower and hero impact VFX frame identities / 投射物合同携带完整有序的塔与英雄命中特效帧身份", TOWER_PROJECTILE.is_valid() and HERO_PROJECTILE.is_valid() and TOWER_PROJECTILE.impact_vfx_resource_paths == PackedStringArray(["res://art/towers/ch01_antibody_emission_node/runtime_asset_pack_v0_1_r1/vfx/antibody_emission_node_hit_vfx_f01_128x128_v0_1.png", "res://art/towers/ch01_antibody_emission_node/runtime_asset_pack_v0_1_r1/vfx/antibody_emission_node_hit_vfx_f02_128x128_v0_1.png", "res://art/towers/ch01_antibody_emission_node/runtime_asset_pack_v0_1_r1/vfx/antibody_emission_node_hit_vfx_f03_128x128_v0_1.png"]) and HERO_PROJECTILE.impact_vfx_resource_paths == PackedStringArray(["res://art/heroes/ch01_macrophage_shooter/runtime_asset_pack_v0_1/vfx/hit/hero_card_ch01_macrophage_shooter_hit_vfx_f01_v0_1.png", "res://art/heroes/ch01_macrophage_shooter/runtime_asset_pack_v0_1/vfx/hit/hero_card_ch01_macrophage_shooter_hit_vfx_f02_v0_1.png"]), "Ordered serialized path arrays are compared directly with the approved f01-to-final-frame identities.", "tower_frames=%s hero_frames=%s" % [TOWER_PROJECTILE.impact_vfx_resource_paths, HERO_PROJECTILE.impact_vfx_resource_paths], "This does not change VFX duration or art status.")
	_assert_result("Hero projectile and attack contract preserve binding-only delivery values / 英雄投射物与攻击合同保留仅绑定目标投递值", HERO_PROJECTILE.is_valid() and HERO_ATTACK.is_valid() and HERO_ATTACK.projectile_profile == HERO_PROJECTILE and HERO_ATTACK.damage == 1 and is_equal_approx(HERO_ATTACK.attack_interval_seconds, 0.8) and is_equal_approx(HERO_ATTACK.attack_range_px, 360.0) and is_equal_approx(HERO_PROJECTILE.speed_px_per_second, 420.0) and is_equal_approx(HERO_PROJECTILE.lifetime_seconds, 0.8) and is_equal_approx(HERO_PROJECTILE.initial_straight_distance_px, 24.0) and HERO_PROJECTILE.tracking_mode == ProjectileProfile.TRACKING_INITIAL_STRAIGHT_THEN_TRACKING and HERO_PROJECTILE.invalid_target_policy == ProjectileProfile.INVALID_TARGET_CONTINUE_LAST_DIRECTION and HERO_PROJECTILE.impact_resolution == ProjectileProfile.IMPACT_OPAQUE_BODY_FIRST_CONTACT, "Serialized Resource fields are compared with the locked Hero Card contract; target binding remains outside this Resource.", "damage=%d interval=%.2f range=%.1f speed=%.1f lifetime=%.2f straight=%.1f policy=%s" % [HERO_ATTACK.damage, HERO_ATTACK.attack_interval_seconds, HERO_ATTACK.attack_range_px, HERO_PROJECTILE.speed_px_per_second, HERO_PROJECTILE.lifetime_seconds, HERO_PROJECTILE.initial_straight_distance_px, HERO_PROJECTILE.invalid_target_policy], "This does not change Hero target selection or bind the Resource into the hero runtime.")
	_assert_result("Lv1 to Lv2 upgrade definition is a single profile replacement / Lv1到Lv2升级定义是单次配置替换", LV1_TO_LV2.is_valid() and LV1_TO_LV2.source_level == 1 and LV1_TO_LV2.target_level == 2 and LV1_TO_LV2.upgrade_cost == 50 and LV1_TO_LV2.target_profile != null and LV1_TO_LV2.effect_summary == UpgradeDefinition.EFFECT_REPLACE_PROFILE, "The target is the existing Lv2 Resource and source/target/cost are checked independently of any UI transaction.", "source=%d target=%d cost=%d target_profile=%s effect=%s" % [LV1_TO_LV2.source_level, LV1_TO_LV2.target_level, LV1_TO_LV2.upgrade_cost, LV1_TO_LV2.target_profile.resource_path, LV1_TO_LV2.effect_summary], "This does not migrate the current Demo upgrade transaction.")


func _validate_tower_lifetime_chase_bound() -> void:
	var speeds: Array[float] = []
	var profile_ids: Array[String] = []
	for profile: EnemyProfile in ENEMY_PROFILES:
		if profile == null or not profile.is_valid():
			_assert_result("Tower projectile lifetime exceeds the worst legal same-direction chase bound / 塔投射物寿命超过最坏同向追及上界", false, "The three current EnemyProfile Resources must be valid before the bound is evaluated.", "invalid_enemy_profile", "This does not alter the projectile lifetime.")
			return
		speeds.append(profile.get_effective_move_speed_px_s())
		profile_ids.append(String(profile.enemy_id))
	var max_enemy_speed: float = 0.0
	for speed: float in speeds:
		max_enemy_speed = maxf(max_enemy_speed, speed)
	var relative_speed: float = TOWER_PROJECTILE.speed_px_per_second - max_enemy_speed
	var catch_time_upper_bound: float = TOWER_ATTACK.attack_range_px / relative_speed if relative_speed > 0.0 else INF
	var lifetime_margin: float = TOWER_PROJECTILE.lifetime_seconds - catch_time_upper_bound
	_assert_result("Tower projectile lifetime exceeds the worst legal same-direction chase bound / 塔投射物寿命超过最坏同向追及上界", relative_speed > 0.0 and TOWER_PROJECTILE.lifetime_seconds > catch_time_upper_bound and lifetime_margin > 0.0, "Current EnemyProfile Resources provide the maximum real enemy speed. The bound is range / (projectile speed - maximum same-direction enemy speed); opaque-body first contact occurs no later than root-point arrival.", "profiles=%s speeds=%s max_enemy_speed=%.1f projectile_speed=%.1f range=%.1f relative_speed=%.1f catch_upper_bound=%.6fs lifetime=%.6fs margin=%.6fs" % [profile_ids, speeds, max_enemy_speed, TOWER_PROJECTILE.speed_px_per_second, TOWER_ATTACK.attack_range_px, relative_speed, catch_time_upper_bound, TOWER_PROJECTILE.lifetime_seconds, lifetime_margin], "This does not simulate every moving trajectory or change the lifetime contract.")


func _validate_attack_fail_closed() -> void:
	var no_projectile: AttackProfile = TOWER_ATTACK.duplicate(true) as AttackProfile
	no_projectile.projectile_profile = null
	var zero_damage: AttackProfile = TOWER_ATTACK.duplicate(true) as AttackProfile
	zero_damage.damage = 0
	var zero_interval: AttackProfile = TOWER_ATTACK.duplicate(true) as AttackProfile
	zero_interval.attack_interval_seconds = 0.0
	var zero_range: AttackProfile = TOWER_ATTACK.duplicate(true) as AttackProfile
	zero_range.attack_range_px = 0.0
	var invalid_delivery: AttackProfile = TOWER_ATTACK.duplicate(true) as AttackProfile
	invalid_delivery.delivery_type = "hitscan"
	_assert_result("AttackProfile fails closed for missing projectile, zero combat values, and invalid delivery / 攻击配置对缺失投射物、零战斗数值和非法投递失败关闭", not no_projectile.is_valid() and not zero_damage.is_valid() and not zero_interval.is_valid() and not zero_range.is_valid() and not invalid_delivery.is_valid(), "Independent duplicate mutations test each invalid field before any runtime scene is instantiated.", "missing_projectile=%s zero_damage=%s zero_interval=%s zero_range=%s invalid_delivery=%s" % [no_projectile.is_valid(), zero_damage.is_valid(), zero_interval.is_valid(), zero_range.is_valid(), invalid_delivery.is_valid()], "This does not test future non-projectile delivery types.")


func _validate_projectile_fail_closed() -> void:
	var zero_speed: ProjectileProfile = TOWER_PROJECTILE.duplicate(true) as ProjectileProfile
	zero_speed.speed_px_per_second = 0.0
	var zero_lifetime: ProjectileProfile = TOWER_PROJECTILE.duplicate(true) as ProjectileProfile
	zero_lifetime.lifetime_seconds = 0.0
	var invalid_tracking: ProjectileProfile = TOWER_PROJECTILE.duplicate(true) as ProjectileProfile
	invalid_tracking.tracking_mode = "retarget_any_enemy"
	var invalid_policy: ProjectileProfile = TOWER_PROJECTILE.duplicate(true) as ProjectileProfile
	invalid_policy.invalid_target_policy = "retarget_any_enemy"
	var invalid_impact: ProjectileProfile = TOWER_PROJECTILE.duplicate(true) as ProjectileProfile
	invalid_impact.impact_resolution = "center_arrival"
	var empty_vfx: ProjectileProfile = TOWER_PROJECTILE.duplicate(true) as ProjectileProfile
	empty_vfx.impact_vfx_resource_paths = PackedStringArray()
	var blank_vfx_path: ProjectileProfile = TOWER_PROJECTILE.duplicate(true) as ProjectileProfile
	blank_vfx_path.impact_vfx_resource_paths = PackedStringArray(["", TOWER_PROJECTILE.impact_vfx_resource_paths[1]])
	var missing_vfx_path: ProjectileProfile = TOWER_PROJECTILE.duplicate(true) as ProjectileProfile
	missing_vfx_path.impact_vfx_resource_paths = PackedStringArray(["res://missing_impact_frame.png"])
	_assert_result("ProjectileProfile fails closed for illegal motion, policy, impact contract, and VFX frame sets / 投射物配置对非法运动、策略、命中合同和特效帧集失败关闭", not zero_speed.is_valid() and not zero_lifetime.is_valid() and not invalid_tracking.is_valid() and not invalid_policy.is_valid() and not invalid_impact.is_valid() and not empty_vfx.is_valid() and not blank_vfx_path.is_valid() and not missing_vfx_path.is_valid(), "Independent duplicate mutations cover numeric, enum, empty, blank, and missing-frame rejection without fallback defaults.", "zero_speed=%s zero_lifetime=%s invalid_tracking=%s invalid_policy=%s invalid_impact=%s empty_vfx=%s blank_vfx=%s missing_vfx=%s" % [zero_speed.is_valid(), zero_lifetime.is_valid(), invalid_tracking.is_valid(), invalid_policy.is_valid(), invalid_impact.is_valid(), empty_vfx.is_valid(), blank_vfx_path.is_valid(), missing_vfx_path.is_valid()], "This does not load or alter the referenced PNG assets.")


func _validate_upgrade_fail_closed() -> void:
	var invalid_levels: UpgradeDefinition = LV1_TO_LV2.duplicate(true) as UpgradeDefinition
	invalid_levels.target_level = 3
	var zero_cost: UpgradeDefinition = LV1_TO_LV2.duplicate(true) as UpgradeDefinition
	zero_cost.upgrade_cost = 0
	var missing_target: UpgradeDefinition = LV1_TO_LV2.duplicate(true) as UpgradeDefinition
	missing_target.target_profile = null
	var invalid_effect: UpgradeDefinition = LV1_TO_LV2.duplicate(true) as UpgradeDefinition
	invalid_effect.effect_summary = "add_modifier"
	_assert_result("UpgradeDefinition fails closed for illegal levels, cost, target, and non-replacement effects / 升级定义对非法等级、费用、目标和非替换效果失败关闭", not invalid_levels.is_valid() and not zero_cost.is_valid() and not missing_target.is_valid() and not invalid_effect.is_valid(), "Independent duplicate mutations validate the one-way Profile replacement boundary.", "invalid_levels=%s zero_cost=%s missing_target=%s invalid_effect=%s" % [invalid_levels.is_valid(), zero_cost.is_valid(), missing_target.is_valid(), invalid_effect.is_valid()], "This does not add upgrade branches, modifiers, or an economy service.")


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
	var review: String = "# CH01 A6 Combat Data Contracts / Ch01 A6 战斗数据合同\n\n"
	review += "- Scope / 范围: this scene validates shared Resource contracts only; A6-02 runtime adoption is evidenced separately by the antibody-node integration validator. / 本场仅验证共享Resource合同；A6-02运行接入由抗体节点集成验证器另行证明。\n"
	review += "- Result / 结果: %d/%d PASS.\n\n" % [_pass_count(), _results.size()]
	for result: Dictionary in _results:
		log_file.store_line("[%s] %s :: %s" % ["PASS" if bool(result.get("passed", false)) else "FAIL", String(result.get("target", "")), String(result.get("evidence", ""))])
		review += "## %s\n\n- Independent basis / 独立依据: %s\n- Evidence / 证据: %s\n- Does not prove / 不证明: %s\n\n" % [String(result.get("target", "")), String(result.get("independent_basis", "")), String(result.get("evidence", "")), String(result.get("does_not_prove", ""))]
	log_file.close()
	review_file.store_string(review)
	review_file.close()
	return FileAccess.file_exists(_output_dir.path_join("results.json")) and FileAccess.file_exists(_output_dir.path_join("command_log.txt")) and FileAccess.file_exists(_output_dir.path_join("review.md"))

