extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-a6-04a-cleanup-output="
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const TOWER_LV1: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv1_profile.tres")
const TOWER_LV2: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv2_profile.tres")
const ENEMY_PROFILES: Array[EnemyProfile] = [
	preload("res://enemy_ch01_bilirubin_slime_profile.tres"),
	preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres"),
	preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres"),
]
const HERO_LEGACY_FIELDS: PackedStringArray = ["hero_damage", "hero_attack_cooldown", "hero_attack_range_px", "enemy_engaged_damage", "enemy_engaged_attack_cooldown"]
const TOWER_LEGACY_FIELDS: PackedStringArray = ["upgrade_cost", "upgrade_target_level", "attack_range", "damage", "attack_cooldown", "projectile_speed_px_per_second", "hit_vfx_duration_seconds"]
const RUNTIME_SOURCE_PATHS: PackedStringArray = [
	"res://ch01_demo_scene.gd",
	"res://antibody_emission_node.gd",
	"res://tower_manager.gd",
	"res://engagement_coordinator.gd",
	"res://hero_card_graybox_actor.gd",
	"res://hero_card_hud_input_controller.gd",
	"res://hero_card_shooter_visual_binder.gd",
	"res://macrophage_shooter_runtime_actor.gd",
]

var _results: Array[Dictionary] = []
var _output_dir: String = ""


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var directory_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable cleanup output directory is writable / 清理稳定输出目录可写", directory_ready, "Writes reports outside the Resources and runtime scripts under review.", "output=%s" % _output_dir, "Directory access does not prove combat ownership.")
	if directory_ready:
		_validate_serialized_legacy_removal()
		_validate_shared_contract_ownership()
		_validate_runtime_source_has_zero_legacy_reads()
		_validate_explicit_hero_vfx_routes()
		_validate_fail_closed_contracts()
	var reports_written: bool = _write_reports()
	var passed: bool = directory_ready and reports_written and _failure_count() == 0
	print("CH01_A6_LEGACY_COMBAT_CLEANUP tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_serialized_legacy_removal() -> void:
	var hero_fields_removed: bool = _has_none_of(HERO_PROFILE, HERO_LEGACY_FIELDS)
	var lv1_fields_removed: bool = _has_none_of(TOWER_LV1, TOWER_LEGACY_FIELDS)
	var lv2_fields_removed: bool = _has_none_of(TOWER_LV2, TOWER_LEGACY_FIELDS)
	_assert_result("Hero and tower Resources no longer serialize obsolete combat owners / 英雄与塔资源不再序列化废弃战斗真源", hero_fields_removed and lv1_fields_removed and lv2_fields_removed, "Runtime Resource property lists are enumerated independently from the removed field declarations.", "hero_removed=%s lv1_removed=%s lv2_removed=%s" % [hero_fields_removed, lv1_fields_removed, lv2_fields_removed], "This does not prove every runtime reader uses the replacements.")


func _validate_shared_contract_ownership() -> void:
	var hero_owned_by_attack: bool = HERO_PROFILE.attack_profile != null and HERO_PROFILE.attack_profile.is_valid()
	var tower_owned_by_contracts: bool = TOWER_LV1.attack_profile != null and TOWER_LV1.attack_profile.is_valid() and TOWER_LV1.get_upgrade_definition() != null and TOWER_LV2.attack_profile != null and TOWER_LV2.attack_profile.is_valid() and not TOWER_LV2.can_upgrade()
	var enemy_owned_by_enemy_profiles: bool = true
	for profile: EnemyProfile in ENEMY_PROFILES:
		enemy_owned_by_enemy_profiles = enemy_owned_by_enemy_profiles and profile != null and profile.is_valid() and profile.get_effective_engaged_attack_damage() > 0 and profile.get_effective_engaged_attack_interval_s() > 0.0
	_assert_result("Shared Attack, Projectile, Upgrade, and Enemy contracts remain the only serialized combat owners / 共享攻击、投射物、升级与敌人合同仍是唯一序列化战斗真源", hero_owned_by_attack and tower_owned_by_contracts and enemy_owned_by_enemy_profiles, "Actual serialized Resource references and EnemyProfile values are read without relying on removed compatibility fields.", "hero_attack=%s tower_lv1_attack=%s upgrade=%s tower_lv2_attack=%s enemy_profiles=%d" % [hero_owned_by_attack, TOWER_LV1.attack_profile != null, TOWER_LV1.get_upgrade_definition() != null, TOWER_LV2.attack_profile != null, ENEMY_PROFILES.size()], "This does not execute target selection, transactions, or projectile motion.")


func _validate_runtime_source_has_zero_legacy_reads() -> void:
	var forbidden_tokens: PackedStringArray = PackedStringArray()
	for field_name: String in HERO_LEGACY_FIELDS:
		forbidden_tokens.append(".%s" % field_name)
	for field_name: String in PackedStringArray(["upgrade_target_level"]):
		forbidden_tokens.append(".%s" % field_name)
	var hits: Array[String] = []
	for source_path: String in RUNTIME_SOURCE_PATHS:
		var absolute_path: String = ProjectSettings.globalize_path(source_path)
		var source: String = FileAccess.get_file_as_string(absolute_path)
		if source.is_empty():
			hits.append("missing:%s" % source_path)
			continue
		for token: String in forbidden_tokens:
			if source.contains(token):
				hits.append("%s:%s" % [source_path, token])
	_assert_result("Formal runtime scripts contain zero reads of removed combat fields / 正式运行脚本零读取已移除战斗字段", hits.is_empty(), "The formal runtime source set is scanned for every removed owner-specific access; generic damage/range names remain legal only on shared AttackProfile and UpgradeDefinition.", "hits=%s" % [hits], "This does not replace a full call-graph proof for future files.")


func _validate_explicit_hero_vfx_routes() -> void:
	var actor_source: String = FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://macrophage_shooter_runtime_actor.gd"))
	var binder_source: String = FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://hero_card_shooter_visual_binder.gd"))
	var separated: bool = not actor_source.contains("func spawn_hit_vfx") and actor_source.contains("func spawn_self_hit_feedback") and actor_source.contains("func spawn_projectile_impact_vfx") and binder_source.contains("spawn_self_hit_feedback") and binder_source.contains("spawn_projectile_impact_vfx")
	_assert_result("Hero self-hit and projectile-impact VFX use explicit separate routes / 英雄自身受击与投射物命中特效使用明确分离入口", separated, "Actor and Binder source are inspected for the approved explicit entry points, rather than checking visual output flags.", "legacy_wrapper=%s self_route=%s impact_route=%s" % [actor_source.contains("func spawn_hit_vfx"), actor_source.contains("func spawn_self_hit_feedback"), actor_source.contains("func spawn_projectile_impact_vfx")], "This does not validate PNG art quality or VFX timing in a viewport.")


func _validate_fail_closed_contracts() -> void:
	var invalid_hero: HeroCardProfile = HERO_PROFILE.duplicate(true) as HeroCardProfile
	invalid_hero.attack_profile = null
	var invalid_tower: AntibodyEmissionNodeProfile = TOWER_LV1.duplicate(true) as AntibodyEmissionNodeProfile
	invalid_tower.attack_profile = null
	var invalid_upgrade: AntibodyEmissionNodeProfile = TOWER_LV1.duplicate(true) as AntibodyEmissionNodeProfile
	invalid_upgrade.upgrade_definition = null
	var invalid_enemy: EnemyProfile = ENEMY_PROFILES[0].duplicate(true) as EnemyProfile
	invalid_enemy.shared_stat_block.get_definition(SharedStatDefinition.STAT_ATTACK_INTERVAL).base_value = 0.0
	_assert_result("Missing Attack, Upgrade, or Enemy contracts remain fail-closed / 缺失攻击、升级或敌人合同保持失败关闭", not invalid_hero.has_valid_runtime_values() and not invalid_tower.is_valid() and not invalid_upgrade.is_valid() and not invalid_enemy.is_valid(), "Independent duplicate mutations exercise each current owner after compatibility fields are removed.", "hero_valid=%s tower_attack_valid=%s tower_upgrade_valid=%s enemy_valid=%s" % [invalid_hero.has_valid_runtime_values(), invalid_tower.is_valid(), invalid_upgrade.is_valid(), invalid_enemy.is_valid()], "This does not test every malformed Resource serialization case.")


func _has_none_of(resource: Resource, field_names: PackedStringArray) -> bool:
	for field_name: String in field_names:
		if _has_property(resource, StringName(field_name)):
			return false
	return true


func _has_property(subject: Object, property_name: StringName) -> bool:
	for property_data: Dictionary in subject.get_property_list():
		if StringName(property_data.get("name", "")) == property_name:
			return true
	return false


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
	var review: String = "# CH01 A6-04A Legacy Combat Cleanup / Ch01 A6-04A 旧战斗清理\n\n"
	review += "- Scope / 范围: static ownership and fail-closed cleanup evidence only; gameplay behavior is covered by dedicated regressions. / 本场仅验证静态所有权与失败关闭清理；玩法行为由专项回归覆盖。\n"
	review += "- Result / 结果: %d/%d PASS.\n\n" % [_pass_count(), _results.size()]
	for result: Dictionary in _results:
		log_file.store_line("[%s] %s :: %s" % ["PASS" if bool(result.get("passed", false)) else "FAIL", String(result.get("target", "")), String(result.get("evidence", ""))])
		review += "## %s\n\n- Independent basis / 独立依据: %s\n- Evidence / 证据: %s\n- Does not prove / 不证明: %s\n\n" % [String(result.get("target", "")), String(result.get("independent_basis", "")), String(result.get("evidence", "")), String(result.get("does_not_prove", ""))]
	log_file.close()
	review_file.store_string(review)
	review_file.close()
	return FileAccess.file_exists(_output_dir.path_join("results.json")) and FileAccess.file_exists(_output_dir.path_join("command_log.txt")) and FileAccess.file_exists(_output_dir.path_join("review.md"))

