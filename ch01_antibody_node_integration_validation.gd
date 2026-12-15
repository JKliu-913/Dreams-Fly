extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-antibody-node-integration-output="
const TOWER_SCENE: PackedScene = preload("res://antibody_emission_node.tscn")
const LV1_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv1_profile.tres")
const LV2_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv2_profile.tres")
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const PLACEMENT_PROFILE: TowerPlacementProfile = preload("res://antibody_emission_node_placement_profile.tres")
const R4_ADAPTER: GDScript = preload("res://ch01_r4_placement_region_adapter.gd")
const MANIFEST_PATH: String = "res://art/towers/ch01_antibody_emission_node/runtime_asset_pack_v0_1_r1/antibody_emission_node_manifest_v0_1_r1.json"
const PACK_ROOT: String = "res://art/towers/ch01_antibody_emission_node/runtime_asset_pack_v0_1_r1/"
const OUTPUT_1536: String = "ch01_antibody_node_integration_1536x864.png"
const OUTPUT_960: String = "ch01_antibody_node_integration_960x540.png"
const OUTPUT_MEASUREMENTS: String = "ch01_antibody_node_alpha_measurements.json"
const OUTPUT_REVIEW: String = "ch01_antibody_node_integration_review.md"
const OUTPUT_LOG: String = "ch01_antibody_node_integration.log"
const DEMO_OUTPUTS: Array[String] = [
	"ch01_antibody_node_demo_build_preview_1536x864.png",
	"ch01_antibody_node_demo_build_preview_960x540.png",
	"ch01_antibody_node_demo_lv1_combat_1536x864.png",
	"ch01_antibody_node_demo_lv1_combat_960x540.png",
	"ch01_antibody_node_demo_upgrade_1536x864.png",
	"ch01_antibody_node_demo_upgrade_960x540.png",
	"ch01_antibody_node_demo_sell_refund_1536x864.png",
	"ch01_antibody_node_demo_sell_refund_960x540.png",
	"ch01_antibody_node_demo_victory_1536x864.png",
	"ch01_antibody_node_demo_victory_960x540.png",
	"ch01_antibody_node_demo_defeat_1536x864.png",
	"ch01_antibody_node_demo_defeat_960x540.png",
]
const CANVAS_CENTER: Vector2 = Vector2(768.0, 432.0)
const DEMO_LEGAL_POINT: Vector2 = Vector2(602.0, 480.0)
const DEMO_ROAD_POINT: Vector2 = Vector2(850.0, 400.0)
const DIRECTION_VECTORS: Dictionary = {
	&"n": Vector2(0.0, -1.0), &"ne": Vector2(0.70710678, -0.70710678), &"e": Vector2(1.0, 0.0), &"se": Vector2(0.70710678, 0.70710678),
	&"s": Vector2(0.0, 1.0), &"sw": Vector2(-0.70710678, 0.70710678), &"w": Vector2(-1.0, 0.0), &"nw": Vector2(-0.70710678, -0.70710678),
}

class TestEnemy extends Node2D:
	var hit_points: int = 12
	var visual_color: Color = Color("#f5bf64")
	var spawn_order: int = 0

	func take_damage(amount: int) -> void:
		hit_points = maxi(hit_points - amount, 0)
		queue_redraw()

	func is_dead() -> bool:
		return hit_points <= 0

	func get_projectile_body_hit_space_node() -> Node2D:
		return self

	func get_projectile_body_hit_shape() -> Dictionary:
		return {
			"type": ProjectileBodyHitProfile.SHAPE_CIRCLE,
			"coordinate_space": ProjectileBodyHitProfile.COORDINATE_SPACE_ANIMATED_SPRITE_LOCAL_PX,
			"center_px": Vector2.ZERO,
			"radius_px": 18.0,
		}

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 18.0, visual_color, true)
		draw_circle(Vector2.ZERO, 18.0, Color("#fff5d5"), false, 2.0, true)
		draw_rect(Rect2(-13.0, -30.0, 26.0, 6.0), Color("#2a3543"), true)
		draw_rect(Rect2(-13.0, -30.0, 26.0 * float(hit_points) / 12.0, 6.0), Color("#ff6b77"), true)


class ProfileInjectedDemo extends Ch01DemoScene:
	var lv1_profile_override: AntibodyEmissionNodeProfile

	func _get_build_profile() -> AntibodyEmissionNodeProfile:
		return lv1_profile_override if lv1_profile_override != null else super._get_build_profile()


class DemoEvidenceBanner extends CanvasLayer:
	var label: Label

	func _ready() -> void:
		layer = 100
		label = Label.new()
		label.position = Vector2(330.0, 16.0)
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", Color("#fff0bc"))
		label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
		add_child(label)

	func configure(scenario: String) -> void:
		label.text = "ANTIBODY NODE DEMO VALIDATION / 抗体发射节点Demo验证\n%s\nNON-FINAL FUNCTION HUD / 非正式功能界面" % scenario


var _output_dir: String = ""
var _manifest: Dictionary = {}
var _results: Array[Dictionary] = []
var _tests: int = 0
var _passes: int = 0
var _failures: int = 0
var _measurement_payload: Dictionary = {}
var _screenshot_records: Array[Dictionary] = []
var _camera_records: Dictionary = {}


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_validation()
	_print_summary()
	get_tree().quit(0 if passed else 1)


func _run_validation() -> bool:
	if not _configure_output_directory():
		return false
	if not _load_manifest():
		return false
	_validate_profiles_and_resource_contract()
	await _validate_runtime_combat_and_d8()
	_measure_alpha_and_visual_envelopes()
	await _validate_demo_integration()
	await _validate_profile_driven_demo_transactions()
	await _capture_runtime_viewport(Vector2i(1536, 864), OUTPUT_1536)
	await _capture_runtime_viewport(Vector2i(960, 540), OUTPUT_960)
	_validate_evidence_outputs()
	var write_ok: bool = _write_evidence_files()
	print("EVIDENCE_WRITE status=%s stable_tests=%d stable_pass=%d stable_fail=%d" % ["PASS" if write_ok else "FAIL", _tests, _passes, _failures])
	return _failures == 0 and write_ok


func _configure_output_directory() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var requested_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = requested_path.simplify_path() if requested_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(requested_path).simplify_path()
	var ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK and DirAccess.dir_exists_absolute(_output_dir)
	_assert_result("Stable output directory is available", ready, _output_dir)
	return ready


func _load_manifest() -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	_manifest = parsed as Dictionary if parsed is Dictionary else {}
	var ready: bool = not _manifest.is_empty() and String(_manifest.get("asset_status", "")) == "production_wip" and String((_manifest.get("rotating_emitter", {}) as Dictionary).get("default_direction", "")) == "e"
	_assert_result("Project-local D8 manifest remains production_wip with default direction e", ready)
	return ready


func _validate_profiles_and_resource_contract() -> void:
	_assert_result("Lv1 Profile owns tower data and references the authoritative shared combat and upgrade contracts", _profile_is_valid(LV1_PROFILE) and LV1_PROFILE.level == 1 and LV1_PROFILE.build_cost == 40 and is_equal_approx(LV1_PROFILE.preparation_sell_refund_ratio, 1.0) and is_equal_approx(LV1_PROFILE.active_wave_sell_refund_ratio, 0.7) and LV1_PROFILE.attack_profile != null and LV1_PROFILE.attack_profile.is_valid() and LV1_PROFILE.attack_profile.damage == 1 and is_equal_approx(LV1_PROFILE.attack_profile.attack_range_px, 220.0) and is_equal_approx(LV1_PROFILE.attack_profile.attack_interval_seconds, 0.8) and LV1_PROFILE.shared_stat_block != null and LV1_PROFILE.shared_stat_block.is_valid() and is_equal_approx(LV1_PROFILE.get_effective_attack_interval_seconds(), 0.8) and LV1_PROFILE.get_upgrade_definition() != null and LV1_PROFILE.get_upgrade_definition().upgrade_cost == 50 and not LV1_PROFILE.icon_path.is_empty())
	_assert_result("Lv2 Profile keeps an independent baseline AttackProfile and derives its effective cooldown from one local permanent modifier", _profile_is_valid(LV2_PROFILE) and LV2_PROFILE.level == 2 and LV2_PROFILE.build_cost == 40 and not LV2_PROFILE.can_upgrade() and LV2_PROFILE.upgrade_definition == null and LV2_PROFILE.attack_profile != null and LV2_PROFILE.attack_profile.is_valid() and LV2_PROFILE.attack_profile != LV1_PROFILE.attack_profile and LV2_PROFILE.attack_profile.damage == 1 and is_equal_approx(LV2_PROFILE.attack_profile.attack_range_px, 220.0) and is_equal_approx(LV2_PROFILE.attack_profile.attack_interval_seconds, 0.8) and LV2_PROFILE.shared_stat_block != null and LV2_PROFILE.shared_stat_block.is_valid() and LV2_PROFILE.shared_stat_block.permanent_modifiers.size() == 1 and LV2_PROFILE.shared_stat_block.permanent_modifiers[0].source_id == &"antibody_emission_node_lv2_attack_interval" and is_equal_approx(LV2_PROFILE.get_effective_attack_interval_seconds(), 0.6) and not LV2_PROFILE.icon_path.is_empty())
	_assert_result("Profiles retain production_wip, non-final, and test-value semantics", _profile_string(LV1_PROFILE, &"asset_status") == "production_wip" and _profile_string(LV2_PROFILE, &"asset_status") == "production_wip" and _profile_bool(LV1_PROFILE, &"not_final") and _profile_bool(LV2_PROFILE, &"not_final") and LV1_PROFILE.numeric_status == "test_value" and LV2_PROFILE.numeric_status == "test_value")
	var lv1_icon_path: String = _profile_string(LV1_PROFILE, &"icon_path")
	var lv2_icon_path: String = _profile_string(LV2_PROFILE, &"icon_path")
	_assert_result("Lv1 and Lv2 use distinct existing package icons", FileAccess.file_exists(lv1_icon_path) and FileAccess.file_exists(lv2_icon_path) and lv1_icon_path != lv2_icon_path)
	var source_text: String = FileAccess.get_file_as_string("res://antibody_emission_node.gd") + FileAccess.get_file_as_string("res://antibody_emission_node_profile.gd")
	_assert_result("Isolated combat runtime has no Demo or HeroCard dependency", not source_text.contains("ch01_demo_scene") and not source_text.contains("HeroCard"))
	var demo_source: String = FileAccess.get_file_as_string("res://ch01_demo_scene.gd")
	_assert_result("Demo delegates node cost, refund, HUD combat fields, and upgrade availability to Profiles", not demo_source.contains("ANTIBODY_NODE_COST") and demo_source.contains("_get_build_profile().build_cost") and demo_source.contains("profile.get_sell_refund_ratio") and demo_source.contains("_get_upgrade_target_profile") and not demo_source.contains("Range 220 / 射程220"))


func _validate_runtime_combat_and_d8() -> void:
	var tower: Variant = await _spawn_tower(LV1_PROFILE, Vector2.ZERO)
	var directions: Array = ((_manifest.get("rotating_emitter", {}) as Dictionary).get("directions", []) as Array)
	for raw_direction: Variant in directions:
		var direction: StringName = StringName(String(raw_direction))
		var target_position: Vector2 = tower.global_position + (DIRECTION_VECTORS[direction] as Vector2) * 180.0
		var observed: StringName = tower.set_target_world_position(target_position, true)
		_assert_result("D8 runtime selects %s from manifest direction vector" % direction, observed == direction)
	_assert_result("One tower scene contains one D8 actor and one shared-base sprite", tower.find_children("D8Actor", "Node2D", true, false).size() == 1 and tower.get_node("D8Actor").find_children("SharedBase", "Sprite2D", true, false).size() == 1)
	var lv2_tower: Variant = await _spawn_tower(LV2_PROFILE, Vector2(40.0, 0.0))
	_assert_result("Lv1 and Lv2 resolve the same shared-base resource", tower.get_shared_base_texture_path() == lv2_tower.get_shared_base_texture_path() and tower.get_shared_base_texture_path().ends_with("antibody_emission_node_shared_base_256x256_v0_1_r1.png"))
	var high_progress: TestEnemy = _spawn_enemy(Vector2(180.0, 0.0), Color("#f7bd67"), 3)
	var low_progress: TestEnemy = _spawn_enemy(Vector2(120.0, 0.0), Color("#b89be8"), 1)
	var tie_near: TestEnemy = _spawn_enemy(Vector2(80.0, 0.0), Color("#7ad6bd"), 2)
	var candidates: Array[Dictionary] = [
		{"node": low_progress, "path_progress": 110.0, "spawn_order": 1},
		{"node": high_progress, "path_progress": 300.0, "spawn_order": 3},
		{"node": tie_near, "path_progress": 300.0, "spawn_order": 2},
	]
	var independently_expected: Node2D = _expected_first_target(candidates, tower.get_range_origin_world_position(), LV1_PROFILE.attack_profile.attack_range_px)
	_assert_result("Independent FIRST basis selects high progress then nearer target", independently_expected == tie_near)
	var fired: bool = tower.update_combat(0.0, candidates)
	_assert_result("Lv1 fires one projectile at independent FIRST target", fired and tower.get_current_target() == independently_expected and tower.get_active_projectile_count() == 1)
	_assert_result("Projectile originates at active D8 muzzle", tower.get_muzzle_world_position().distance_to((tower.get_node("D8Actor") as AntibodyEmissionNodeD8Actor).get_last_projectile().global_position) <= 0.01)
	var hp_before: int = tie_near.hit_points
	var impact_observed: bool = false
	for step: int in range(20):
		tower.advance_visuals(0.02)
		if tie_near.hit_points < hp_before:
			impact_observed = true
			break
	_assert_result("Projectile impact applies exactly one target damage and spawns hit VFX", impact_observed and tie_near.hit_points == hp_before - 1 and tower.get_active_projectile_count() == 0 and tower.get_active_hit_vfx_count() == 1)
	tower.advance_visuals(LV1_PROFILE.attack_profile.projectile_profile.impact_vfx_duration_seconds + 0.01)
	_assert_result("Normal hit VFX expires after its configured preview duration", tower.get_active_hit_vfx_count() == 0)
	var lv1_cooldown_before: float = tower.get_cooldown_remaining()
	var lv1_early_fire: bool = tower.update_combat(0.79, candidates)
	var lv1_boundary_fire: bool = tower.update_combat(0.011, candidates)
	_assert_result("Lv1 cooldown blocks before 0.8 and permits the boundary tick", lv1_cooldown_before > 0.0 and not lv1_early_fire and lv1_boundary_fire)
	var lv2_fired: bool = lv2_tower.update_combat(0.0, [{"node": high_progress, "path_progress": 300.0, "spawn_order": 3}])
	var lv2_early_fire: bool = lv2_tower.update_combat(0.59, [{"node": high_progress, "path_progress": 300.0, "spawn_order": 3}])
	var lv2_boundary_fire: bool = lv2_tower.update_combat(0.011, [{"node": high_progress, "path_progress": 300.0, "spawn_order": 3}])
	_assert_result("Lv2 cooldown blocks before 0.6 and permits the boundary tick", lv2_fired and not lv2_early_fire and lv2_boundary_fire)
	_assert_result("Lv1 and Lv2 retain common AttackProfile baselines while their local effective intervals differ", is_equal_approx(LV1_PROFILE.attack_profile.attack_range_px, LV2_PROFILE.attack_profile.attack_range_px) and LV1_PROFILE.attack_profile.damage == LV2_PROFILE.attack_profile.damage and is_equal_approx(LV1_PROFILE.attack_profile.attack_interval_seconds, LV2_PROFILE.attack_profile.attack_interval_seconds) and is_equal_approx(LV1_PROFILE.get_effective_attack_interval_seconds(), 0.8) and is_equal_approx(LV2_PROFILE.get_effective_attack_interval_seconds(), 0.6))
	var invalid_profile: AntibodyEmissionNodeProfile = LV1_PROFILE.duplicate(true) as AntibodyEmissionNodeProfile
	var invalid_attack: AttackProfile = LV1_PROFILE.attack_profile.duplicate(true) as AttackProfile
	invalid_attack.projectile_profile = null
	invalid_profile.attack_profile = invalid_attack
	var invalid_tower: Variant = TOWER_SCENE.instantiate()
	add_child(invalid_tower)
	invalid_tower.global_position = Vector2(320.0, 260.0)
	await get_tree().process_frame
	var invalid_target: TestEnemy = _spawn_enemy(Vector2(420.0, 260.0), Color("#c785ff"), 8)
	var invalid_configured: bool = invalid_tower != null and not bool(invalid_tower.configure_profile(invalid_profile))
	var invalid_fired: bool = invalid_tower.update_combat(0.0, [{"node": invalid_target, "path_progress": 100.0, "spawn_order": 8}]) if invalid_tower != null else true
	_assert_result("Invalid AttackProfile fails closed: tower cannot configure, fire, or create a projectile", invalid_tower != null and invalid_configured and not invalid_fired and invalid_tower.get_active_projectile_count() == 0, "The duplicate removes the required ProjectileProfile reference; tower runtime and projectile count are observed externally.")
	invalid_tower.queue_free()
	invalid_target.queue_free()
	await get_tree().process_frame
	_cleanup_nodes([tower, lv2_tower, high_progress, low_progress, tie_near])


func _validate_demo_integration() -> void:
	var adapter: Ch01R4PlacementRegionAdapter = R4_ADAPTER.new() as Ch01R4PlacementRegionAdapter
	_assert_result("R4 placement adapter remains available for formal tower validation", adapter != null and adapter.is_valid())
	if adapter == null or not adapter.is_valid():
		return
	var validator: TowerPlacementValidator = adapter.create_validator()
	var legal_reason: StringName = validator.get_rejection_reason(DEMO_LEGAL_POINT, 48.0, PLACEMENT_PROFILE.get_visual_bounds_from_anchor(), Rect2())
	var road_reason: StringName = validator.get_rejection_reason(DEMO_ROAD_POINT, 48.0, PLACEMENT_PROFILE.get_visual_bounds_from_anchor(), Rect2())
	_assert_result("48px footprint has an independently allowed R4 ground point", legal_reason == TowerPlacementValidator.REASON_ALLOWED, "reason=%s" % legal_reason)
	_assert_result("48px footprint independently rejects a road-core point", road_reason == TowerPlacementValidator.REASON_ROAD, "reason=%s" % road_reason)

	var context: Dictionary = await _create_demo_context(Vector2i(1536, 864), "BUILD PREVIEW / 建造预览")
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var camera_before: Dictionary = _camera_state(demo.get("_main_camera") as Camera2D)
	var build_button: Button = demo.get("_build_button") as Button
	build_button.button_pressed = true
	build_button.pressed.emit()
	demo.set("_preview_probe_active", true)
	demo.set("_preview_probe_position", DEMO_LEGAL_POINT)
	demo.call("_update_placement_preview")
	var preview_tower: Node2D = demo.get("_placement_preview_tower") as Node2D
	var range_fill: Polygon2D = demo.get("_placement_attack_range_fill") as Polygon2D
	_assert_result("Demo player build control enters antibody-node preview with green legal feedback", bool(demo.call("_is_placement_preview_active")) and preview_tower != null and preview_tower.modulate.g > preview_tower.modulate.r and range_fill != null and range_fill.color.b > range_fill.color.r)
	await _capture_demo_context(context, DEMO_OUTPUTS[0], Vector2i(1536, 864))
	await _capture_demo_context(context, DEMO_OUTPUTS[1], Vector2i(960, 540))

	var energy_before_invalid: int = int(demo.get("_energy"))
	var invalid_placed: bool = bool(demo.call("_confirm_antibody_node_placement", DEMO_ROAD_POINT))
	_assert_result("Illegal player placement cancels without spending energy", not invalid_placed and int(demo.get("_energy")) == energy_before_invalid and not bool(demo.call("_is_placement_preview_active")))

	demo.call("_set_build_mode", true)
	var placed: bool = bool(demo.call("_confirm_antibody_node_placement", DEMO_LEGAL_POINT))
	var towers: Array = demo.get("_managed_towers") as Array
	var tower: Node2D = towers[0] as Node2D if towers.size() == 1 else null
	var profile: Resource = tower.get("runtime_profile") as Resource if tower != null else null
	_assert_result("Demo places one Antibody Emission Node and deducts 40", placed and tower != null and int(demo.get("_energy")) == 60 and int(profile.get(&"level")) == 1 and String(profile.get(&"display_name")).begins_with("Antibody Emission Node"))
	_assert_result("Placed Demo node exposes 48px footprint and report-only visual envelope", tower != null and is_equal_approx(float(tower.call("get_footprint_radius")), 48.0) and PLACEMENT_PROFILE.get_occlusion_bounds_from_anchor().size == Vector2.ZERO and PLACEMENT_PROFILE.get_visual_bounds_from_anchor() == Rect2(-48.0, -102.0, 95.0, 102.0))
	var overlap_reason: StringName = demo.call("_get_antibody_node_placement_rejection_reason", DEMO_LEGAL_POINT) as StringName
	_assert_result("48px occupied footprint rejects an overlapping second tower", overlap_reason == TowerPlacementValidator.REASON_TOWER_OVERLAP, "reason=%s" % overlap_reason)

	var path: Path2D = (demo.get("_scene_runtime") as Ch01SceneRuntimeR4).get_path_2d()
	var enemy: Node2D = demo.call("_spawn_enemy", 0.0) as Node2D
	var record: Dictionary = demo.call("_find_enemy_record", enemy) as Dictionary
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	follow.progress = _find_curve_offset_at_distance(path.curve, tower.global_position, 160.0)
	record["progress"] = follow.progress
	await get_tree().process_frame
	var hp_before: int = int(enemy.call("get_hp"))
	demo.call("_process_antibody_node_attacks", 0.0)
	_assert_result("Demo tower FIRST path uses the formal Antibody Node projectile component", tower.call("get_current_target") == enemy and int(tower.call("get_active_projectile_count")) == 1, "distance=%.2f projectile_count=%d" % [tower.global_position.distance_to(enemy.global_position), int(tower.call("get_active_projectile_count"))])
	(context["banner"] as DemoEvidenceBanner).configure("Lv1 PROJECTILE COMBAT / 一级投射物战斗")
	await _capture_demo_context(context, DEMO_OUTPUTS[2], Vector2i(1536, 864))
	await _capture_demo_context(context, DEMO_OUTPUTS[3], Vector2i(960, 540))
	tower.call("advance_visuals", 0.5)
	_assert_result("Demo projectile applies one damage and keeps normal hit-VFX runtime", int(enemy.call("get_hp")) == hp_before - 1 and int(tower.call("get_active_hit_vfx_count")) >= 1, "hp_before=%d hp_after=%d hit_vfx=%d" % [hp_before, int(enemy.call("get_hp")), int(tower.call("get_active_hit_vfx_count"))])

	demo.call("_select_tower_at", DEMO_LEGAL_POINT)
	var selection_panel: PanelContainer = demo.get("_tower_selection_panel") as PanelContainer
	var upgrade_button: Button = demo.get("_tower_upgrade_button") as Button
	_assert_result("Selecting a placed tower reveals its functional Lv1 upgrade and sell controls", selection_panel != null and selection_panel.visible and upgrade_button != null and not upgrade_button.disabled)
	upgrade_button.pressed.emit()
	profile = tower.get("runtime_profile") as Resource
	var upgraded_attack: AttackProfile = (profile as AntibodyEmissionNodeProfile).attack_profile if profile != null else null
	_assert_result("Lv1 to Lv2 consumes UpgradeDefinition cost and applies the local effective 0.6s interval", profile != null and int(profile.get(&"level")) == 2 and int(demo.get("_energy")) == 10 and upgraded_attack != null and is_equal_approx(upgraded_attack.attack_range_px, 220.0) and upgraded_attack.damage == 1 and is_equal_approx(upgraded_attack.attack_interval_seconds, 0.8) and is_equal_approx((profile as AntibodyEmissionNodeProfile).get_effective_attack_interval_seconds(), 0.6) and not (profile as AntibodyEmissionNodeProfile).can_upgrade() and not upgrade_button.visible, "level=%d energy=%d invested=%d" % [int(profile.get(&"level")) if profile != null else -1, int(demo.get("_energy")), int(tower.get_meta("tower_total_invested", -1))])
	(context["banner"] as DemoEvidenceBanner).configure("Lv2 SELECTED / 已选二级")
	await _capture_demo_context(context, DEMO_OUTPUTS[4], Vector2i(1536, 864))
	await _capture_demo_context(context, DEMO_OUTPUTS[5], Vector2i(960, 540))
	var sell_button: Button = demo.get("_tower_sell_button") as Button
	sell_button.pressed.emit()
	_assert_result("Preparation sell refunds 100 percent of total 90 investment", (demo.get("_managed_towers") as Array).is_empty() and int(demo.get("_energy")) == 100)
	(context["banner"] as DemoEvidenceBanner).configure("PREPARATION SELL +90 / 准备期出售返还90")
	await _capture_demo_context(context, DEMO_OUTPUTS[6], Vector2i(1536, 864))
	await _capture_demo_context(context, DEMO_OUTPUTS[7], Vector2i(960, 540))
	var camera_after: Dictionary = _camera_state(demo.get("_main_camera") as Camera2D)
	_assert_result("Formal Demo camera stays fixed through placement, upgrade, and sell", camera_before["position"] == camera_after["position"] and camera_after["position"] == [960.0, 540.0])
	await _destroy_demo_context(context)

	var refund_context: Dictionary = await _create_demo_context(Vector2i(1536, 864), "WAVE SELL / 波中出售")
	var refund_demo: Ch01DemoScene = refund_context["demo"] as Ch01DemoScene
	refund_demo.call("_set_build_mode", true)
	var refund_placed: bool = bool(refund_demo.call("_confirm_antibody_node_placement", DEMO_LEGAL_POINT))
	refund_demo.call("_select_tower_at", DEMO_LEGAL_POINT)
	(refund_demo.get("_tower_upgrade_button") as Button).pressed.emit()
	refund_demo.call("_start_next_wave")
	(refund_demo.get("_tower_sell_button") as Button).pressed.emit()
	_assert_result("Wave and inter-wave sell refunds floor(total investment * 0.70)", refund_placed and int(refund_demo.get("_energy")) == 73 and int(refund_demo.get("_current_wave_index")) == 0, "energy=%d wave=%d" % [int(refund_demo.get("_energy")), int(refund_demo.get("_current_wave_index"))])
	await _destroy_demo_context(refund_context)

	var result_context: Dictionary = await _create_demo_context(Vector2i(1536, 864), "BATTLE END CONTROLS DISABLED / 结算操作禁用")
	var result_demo: Ch01DemoScene = result_context["demo"] as Ch01DemoScene
	result_demo.call("_set_build_mode", true)
	result_demo.call("_confirm_antibody_node_placement", DEMO_LEGAL_POINT)
	result_demo.call("_select_tower_at", DEMO_LEGAL_POINT)
	result_demo.call("_trigger_victory")
	_assert_result("Victory disables selected-tower upgrade and sell controls", (result_demo.get("_tower_upgrade_button") as Button).disabled and (result_demo.get("_tower_sell_button") as Button).disabled)
	await _capture_demo_context(result_context, DEMO_OUTPUTS[8], Vector2i(1536, 864))
	await _capture_demo_context(result_context, DEMO_OUTPUTS[9], Vector2i(960, 540))
	await _destroy_demo_context(result_context)

	var defeat_context: Dictionary = await _create_demo_context(Vector2i(1536, 864), "DEFEAT CONTROLS DISABLED / 失败操作禁用")
	var defeat_demo: Ch01DemoScene = defeat_context["demo"] as Ch01DemoScene
	defeat_demo.call("_set_build_mode", true)
	defeat_demo.call("_confirm_antibody_node_placement", DEMO_LEGAL_POINT)
	defeat_demo.call("_select_tower_at", DEMO_LEGAL_POINT)
	var defeat_hp_before: int = int(defeat_demo.get("_base_hp"))
	var defeat_armor_before: int = defeat_demo.get_base_current_armor()
	var defeat_damage: int = defeat_hp_before + defeat_armor_before
	print("Ch01 antibody validation defeat lethal damage hp=%d armor=%d damage=%d" % [defeat_hp_before, defeat_armor_before, defeat_damage])
	defeat_demo.call("_apply_base_damage", defeat_damage)
	_assert_result("Defeat disables selected-tower upgrade and sell controls", bool(defeat_demo.get("_is_failed")) and (defeat_demo.get("_tower_upgrade_button") as Button).disabled and (defeat_demo.get("_tower_sell_button") as Button).disabled)
	await _capture_demo_context(defeat_context, DEMO_OUTPUTS[10], Vector2i(1536, 864))
	await _capture_demo_context(defeat_context, DEMO_OUTPUTS[11], Vector2i(960, 540))
	await _destroy_demo_context(defeat_context)


func _validate_profile_driven_demo_transactions() -> void:
	var lv1_clone: AntibodyEmissionNodeProfile = LV1_PROFILE.duplicate(true) as AntibodyEmissionNodeProfile
	var lv2_clone: AntibodyEmissionNodeProfile = LV2_PROFILE.duplicate(true) as AntibodyEmissionNodeProfile
	var lv1_attack_clone: AttackProfile = LV1_PROFILE.attack_profile.duplicate(true) as AttackProfile
	var lv2_attack_clone: AttackProfile = LV2_PROFILE.attack_profile.duplicate(true) as AttackProfile
	var projectile_clone: ProjectileProfile = LV1_PROFILE.attack_profile.projectile_profile.duplicate(true) as ProjectileProfile
	var upgrade_clone: UpgradeDefinition = LV1_PROFILE.get_upgrade_definition().duplicate(true) as UpgradeDefinition
	var lv1_interval_definition: SharedStatDefinition = _find_shared_stat_definition(lv1_clone.shared_stat_block, SharedStatDefinition.STAT_ATTACK_INTERVAL)
	lv1_clone.resource_name = "ValidationLv1ProfileClone"
	lv2_clone.resource_name = "ValidationLv2ProfileClone"
	lv1_clone.build_cost = 41
	lv1_clone.preparation_sell_refund_ratio = 0.5
	lv1_clone.active_wave_sell_refund_ratio = 0.6
	lv2_clone.preparation_sell_refund_ratio = 0.5
	lv2_clone.active_wave_sell_refund_ratio = 0.6
	lv1_attack_clone.attack_range_px = 196.0
	lv1_attack_clone.damage = 2
	if lv1_interval_definition != null:
		lv1_interval_definition.base_value = 0.7
	projectile_clone.speed_px_per_second = 600.0
	projectile_clone.impact_vfx_duration_seconds = 0.12
	lv1_attack_clone.projectile_profile = projectile_clone
	lv1_clone.attack_profile = lv1_attack_clone
	lv2_attack_clone.projectile_profile = projectile_clone
	lv2_clone.attack_profile = lv2_attack_clone
	upgrade_clone.upgrade_cost = 51
	upgrade_clone.target_profile = lv2_clone
	lv1_clone.upgrade_definition = upgrade_clone
	var context: Dictionary = await _create_demo_context(Vector2i(1536, 864), "PROFILE CLONE / 配置克隆", lv1_clone)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	demo.call("_set_build_mode", true)
	var placed: bool = bool(demo.call("_confirm_antibody_node_placement", DEMO_LEGAL_POINT))
	var towers: Array = demo.get("_managed_towers") as Array
	var tower: Node2D = towers[0] as Node2D if towers.size() == 1 else null
	var runtime_profile: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile if tower != null else null
	demo.call("_select_tower_at", DEMO_LEGAL_POINT)
	var details: Label = demo.get("_tower_selection_details") as Label
	var clone_tower: Variant = await _spawn_tower(lv1_clone, Vector2(-400.0, 0.0))
	var clone_path: Path2D = (demo.get("_scene_runtime") as Node2D).call("get_path_2d") as Path2D
	var clone_patrol_configured: bool = clone_tower != null and clone_path != null and bool(clone_tower.call("set_road_idle_patrol_path", clone_path))
	var clone_enemy: TestEnemy = _spawn_enemy(Vector2(-250.0, 0.0), Color("#f7bd67"), 9)
	var clone_target_in_range: bool = clone_tower.is_target_in_range(clone_enemy)
	var clone_fired: bool = clone_tower.update_combat(0.0, [{"node": clone_enemy, "path_progress": 100.0, "spawn_order": 9}])
	var clone_projectile: Sprite2D = (clone_tower.get_node("D8Actor") as AntibodyEmissionNodeD8Actor).get_last_projectile()
	var clone_projectile_origin: Vector2 = clone_projectile.global_position if clone_projectile != null else Vector2.INF
	clone_tower.advance_visuals(0.1)
	var clone_speed_distance: float = clone_projectile_origin.distance_to(clone_projectile.global_position) if clone_projectile != null and is_instance_valid(clone_projectile) else -1.0
	clone_tower.advance_visuals(0.5)
	var clone_hit_started: bool = clone_enemy.hit_points == 10 and clone_tower.get_active_hit_vfx_count() == 1
	clone_tower.advance_visuals(0.11)
	var clone_vfx_before_duration: bool = clone_tower.get_active_hit_vfx_count() == 1
	clone_tower.advance_visuals(0.02)
	var clone_vfx_after_duration: bool = clone_tower.get_active_hit_vfx_count() == 0
	var clone_refired_at_0699: bool = clone_tower.update_combat(0.699, [{"node": clone_enemy, "path_progress": 100.0, "spawn_order": 9}])
	var clone_projectiles_at_0699: int = clone_tower.get_active_projectile_count()
	var clone_refired_at_0701: bool = clone_tower.update_combat(0.002, [{"node": clone_enemy, "path_progress": 100.0, "spawn_order": 9}])
	var clone_projectiles_at_0701: int = clone_tower.get_active_projectile_count()
	var clone_cooldown_rejected_at_0699: bool = not clone_refired_at_0699 and clone_projectiles_at_0699 == 0
	var clone_cooldown_allows_after_0701: bool = clone_refired_at_0701 and clone_projectiles_at_0701 == 1
	_assert_result("Injected Lv1 clone blocks refire through 0.699s and permits the 0.701s cooldown boundary", clone_cooldown_rejected_at_0699 and clone_cooldown_allows_after_0701, "effective_cooldown=%.3f fired_0.699=%s projectiles_0.699=%d fired_0.701=%s projectiles_0.701=%d" % [runtime_profile.get_effective_attack_interval_seconds() if runtime_profile != null else NAN, str(clone_refired_at_0699), clone_projectiles_at_0699, str(clone_refired_at_0701), clone_projectiles_at_0701])
	_assert_result("Injected clone contracts drive real Demo build, HUD, tower combat, projectile speed, and hit-VFX duration", bool(context.get("profile_injected", false)) and placed and int(demo.get("_energy")) == 59 and runtime_profile == lv1_clone and runtime_profile != null and runtime_profile.attack_profile == lv1_attack_clone and is_equal_approx(runtime_profile.attack_profile.attack_range_px, 196.0) and runtime_profile.attack_profile.damage == 2 and is_equal_approx(runtime_profile.attack_profile.attack_interval_seconds, 0.8) and is_equal_approx(runtime_profile.get_effective_attack_interval_seconds(), 0.7) and is_equal_approx(runtime_profile.attack_profile.projectile_profile.speed_px_per_second, 600.0) and is_equal_approx(runtime_profile.attack_profile.projectile_profile.impact_vfx_duration_seconds, 0.12) and (demo.get("_build_button") as Button).text.contains("41") and details != null and details.text.contains("Range 196") and details.text.contains("Damage 2") and details.text.contains("Cooldown 0.7") and clone_patrol_configured and clone_target_in_range and clone_fired and is_equal_approx(clone_speed_distance, 60.0) and clone_hit_started and clone_vfx_before_duration and clone_vfx_after_duration)
	demo.call("_select_tower_at", DEMO_LEGAL_POINT)
	(demo.get("_tower_upgrade_button") as Button).pressed.emit()
	var profile_after_upgrade: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile if tower != null else null
	(demo.get("_tower_sell_button") as Button).pressed.emit()
	var preparation_refund_ok: bool = profile_after_upgrade == lv2_clone and int(demo.get("_energy")) == 54
	await _destroy_demo_context(context)

	var wave_context: Dictionary = await _create_demo_context(Vector2i(1536, 864), "PROFILE CLONE WAVE SELL / 配置克隆波中出售", lv1_clone)
	var wave_demo: Ch01DemoScene = wave_context["demo"] as Ch01DemoScene
	wave_demo.call("_set_build_mode", true)
	var wave_placed: bool = bool(wave_demo.call("_confirm_antibody_node_placement", DEMO_LEGAL_POINT))
	wave_demo.call("_select_tower_at", DEMO_LEGAL_POINT)
	(wave_demo.get("_tower_upgrade_button") as Button).pressed.emit()
	wave_demo.call("_start_next_wave")
	(wave_demo.get("_tower_sell_button") as Button).pressed.emit()
	_assert_result("Injected clones drive real Demo upgrade plus preparation and active-wave refund policies", preparation_refund_ok and wave_placed and int(wave_demo.get("_energy")) == 63 and int(wave_demo.get("_current_wave_index")) == 0, "preparation_energy=54 wave_energy=%d" % int(wave_demo.get("_energy")))
	await _destroy_demo_context(wave_context)

	var blocked_upgrade_lv1: AntibodyEmissionNodeProfile = lv1_clone.duplicate(true) as AntibodyEmissionNodeProfile
	var blocked_upgrade_lv2: AntibodyEmissionNodeProfile = lv2_clone.duplicate(true) as AntibodyEmissionNodeProfile
	var blocked_upgrade_definition: UpgradeDefinition = upgrade_clone.duplicate(true) as UpgradeDefinition
	blocked_upgrade_definition.target_profile = blocked_upgrade_lv2
	blocked_upgrade_lv1.upgrade_definition = blocked_upgrade_definition
	var blocked_context: Dictionary = await _create_demo_context(Vector2i(1536, 864), "INVALID UPGRADE / 非法升级", blocked_upgrade_lv1)
	var blocked_demo: Ch01DemoScene = blocked_context["demo"] as Ch01DemoScene
	blocked_demo.call("_set_build_mode", true)
	var blocked_placed: bool = bool(blocked_demo.call("_confirm_antibody_node_placement", DEMO_LEGAL_POINT))
	var blocked_towers: Array = blocked_demo.get("_managed_towers") as Array
	var blocked_tower: Node2D = blocked_towers[0] as Node2D if blocked_towers.size() == 1 else null
	var blocked_energy_before: int = int(blocked_demo.get("_energy"))
	if blocked_upgrade_definition != null:
		blocked_upgrade_definition.target_profile = null
	blocked_demo.call("_select_tower_at", DEMO_LEGAL_POINT)
	(blocked_demo.get("_tower_upgrade_button") as Button).pressed.emit()
	var blocked_runtime_profile: AntibodyEmissionNodeProfile = blocked_tower.get("runtime_profile") as AntibodyEmissionNodeProfile if blocked_tower != null else null
	var blocked_invested: int = int(blocked_tower.get_meta("tower_total_invested", -1)) if blocked_tower != null else -1
	_assert_result("Invalid upgrade definition fails closed in the real Demo without an energy charge or profile replacement", bool(blocked_context.get("profile_injected", false)) and blocked_placed and blocked_energy_before == 59 and int(blocked_demo.get("_energy")) == blocked_energy_before and blocked_runtime_profile == blocked_upgrade_lv1 and blocked_runtime_profile.level == 1 and blocked_invested == 41, "placed=%s energy_before=%d energy_after=%d runtime_level=%d invested=%d; cloned definition was invalidated immediately before the UI transaction." % [str(blocked_placed), blocked_energy_before, int(blocked_demo.get("_energy")), blocked_runtime_profile.level if blocked_runtime_profile != null else -1, blocked_invested])
	await _destroy_demo_context(blocked_context)


func _create_demo_context(viewport_size: Vector2i, scenario: String, lv1_profile_override: AntibodyEmissionNodeProfile = null) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if lv1_profile_override != null:
		demo.set_script(ProfileInjectedDemo)
		demo.set(&"lv1_profile_override", lv1_profile_override)
	viewport.add_child(demo)
	var banner: DemoEvidenceBanner = DemoEvidenceBanner.new()
	viewport.add_child(banner)
	banner.configure(scenario)
	await get_tree().process_frame
	await get_tree().process_frame
	var profile_injected: bool = false
	if lv1_profile_override != null:
		var tower_manager: TowerManager = demo.get("_tower_manager") as TowerManager
		var scene_runtime: Node2D = demo.get("_scene_runtime") as Node2D
		var combat_visuals: Node2D = demo.get("_world_combat_visuals") as Node2D
		var path: Path2D = scene_runtime.call("get_path_2d") as Path2D if scene_runtime != null else null
		var projectiles_root: Node2D = combat_visuals.call("get_projectiles_root") as Node2D if combat_visuals != null else null
		var impact_vfx_root: Node2D = combat_visuals.call("get_impact_vfx_root") as Node2D if combat_visuals != null else null
		profile_injected = tower_manager != null and path != null and projectiles_root != null and impact_vfx_root != null and tower_manager.configure(TOWER_SCENE, lv1_profile_override, path, projectiles_root, impact_vfx_root)
	return {"viewport": viewport, "demo": demo, "banner": banner, "profile_injected": profile_injected}


func _capture_demo_context(context: Dictionary, filename: String, requested_size: Vector2i = Vector2i.ZERO) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	if requested_size != Vector2i.ZERO:
		viewport.size = requested_size
		demo.call("_refresh_camera_for_viewport")
		demo.call("_refresh_result_label_layout")
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var output_path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size and image.save_png(output_path) == OK and FileAccess.file_exists(output_path) and FileAccess.get_file_as_bytes(output_path).size() > 1000
	_assert_result("Real Demo viewport saves %s" % filename, saved)
	if saved:
		_screenshot_records.append({"file": filename, "absolute_path": output_path, "size_px": [viewport.size.x, viewport.size.y], "sha256": FileAccess.get_sha256(output_path), "runtime_viewport": true, "demo_integration": true})


func _destroy_demo_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await get_tree().process_frame


func _find_curve_offset_at_distance(curve: Curve2D, origin: Vector2, requested_distance: float) -> float:
	var best_offset: float = 0.0
	var best_error: float = INF
	var length: float = curve.get_baked_length()
	for index: int in range(ceili(length / 2.0) + 1):
		var offset: float = minf(length, float(index) * 2.0)
		var error: float = absf(curve.sample_baked(offset).distance_to(origin) - requested_distance)
		if error < best_error:
			best_error = error
			best_offset = offset
	return best_offset


func _measure_alpha_and_visual_envelopes() -> void:
	var runtime_assets: Array = _manifest.get("runtime_assets", []) as Array
	var measured_assets: Array[Dictionary] = []
	var mismatches: Array[String] = []
	for raw_asset: Variant in runtime_assets:
		var asset: Dictionary = raw_asset as Dictionary
		var relative_path: String = String(asset.get("path", ""))
		var image: Image = Image.load_from_file(ProjectSettings.globalize_path(PACK_ROOT.path_join(relative_path)))
		var actual_bounds: Array[int] = _alpha_bounds(image)
		var expected_bounds: Array[int] = _int_array(asset.get("alpha_bounds", []))
		var manifest_convention_bounds: Array[int] = _inclusive_bounds_to_manifest_convention(actual_bounds)
		var matches: bool = manifest_convention_bounds == expected_bounds
		if not matches:
			mismatches.append(relative_path)
		measured_assets.append({"path": relative_path, "size_px": [image.get_width(), image.get_height()], "actual_alpha_bounds_inclusive": actual_bounds, "actual_alpha_bounds_manifest_convention": manifest_convention_bounds, "manifest_alpha_bounds": expected_bounds, "matches_manifest": matches})
	_assert_result("All 55 package PNG alpha bounds match the manifest", measured_assets.size() == 55 and mismatches.is_empty(), str(mismatches))
	var base_data: Dictionary = _manifest.get("shared_base", {}) as Dictionary
	var foot_anchor: Vector2 = _vector2(base_data.get("foot_anchor_px", []))
	var base_image: Image = Image.load_from_file(ProjectSettings.globalize_path(PACK_ROOT.path_join(String(base_data.get("asset", "")))))
	var base_bounds: Array[int] = _alpha_bounds(base_image)
	var horizontal_left: float = foot_anchor.x - float(base_bounds[0])
	var horizontal_right: float = float(base_bounds[2]) - foot_anchor.x
	var ground_contact_candidate_radius: float = maxf(horizontal_left, horizontal_right)
	var legacy_visual_radius: float = ceilf(_max_alpha_distance_from(base_image, foot_anchor))
	var envelopes: Dictionary = {"lv1": _visual_envelope_for_level(1, foot_anchor, base_bounds), "lv2": _visual_envelope_for_level(2, foot_anchor, base_bounds)}
	var legacy_proxy_radius: float = 22.32
	_measurement_payload = {
		"task_id": "CH01-ANTIBODY-NODE-DEMO-INTEGRATION-02",
		"asset_status": "production_wip",
		"not_final": true,
		"measurement_scope_only": true,
		"placement_footprint_locked": false,
		"foot_anchor_px": [foot_anchor.x, foot_anchor.y],
		"shared_base_actual_alpha_bounds": base_bounds,
		"placement_footprint_candidate": {
			"definition": "ground-contact/base horizontal alpha extent from foot anchor",
			"radius_px": ground_contact_candidate_radius,
			"base_alpha_bounds_inclusive": base_bounds,
			"horizontal_extent_left_px": horizontal_left,
			"horizontal_extent_right_px": horizontal_right,
			"placement_footprint_locked": false,
			"not_a_blocker_or_validator_input": true,
		},
		"legacy_visual_radius_observation": {
			"definition": "maximum Euclidean distance from foot anchor to shared-base alpha",
			"radius_px": legacy_visual_radius,
			"not_a_footprint": true,
		},
		"legacy_graybox_proxy_radius_observation_px": legacy_proxy_radius,
		"candidate_requires_planning_user_confirmation": true,
		"visual_envelope_from_foot_anchor_px": envelopes,
		"all_runtime_asset_alpha_measurements": measured_assets,
		"note": "Measured from package PNG alpha only. The 48px ground-contact candidate is report-only; visual envelope and legacy Euclidean radius are not blocker, validator, or placement inputs.",
	}
	var lv1_envelope: Dictionary = envelopes.get("lv1", {}) as Dictionary
	_assert_result("Ground-contact 48px footprint candidate stays report-only and separate from visual envelope", is_equal_approx(ground_contact_candidate_radius, 48.0) and is_equal_approx(horizontal_left, 48.0) and is_equal_approx(horizontal_right, 47.0) and not bool((_measurement_payload.get("placement_footprint_candidate", {}) as Dictionary).get("placement_footprint_locked", true)) and bool((_measurement_payload.get("placement_footprint_candidate", {}) as Dictionary).get("not_a_blocker_or_validator_input", false)) and bool((_measurement_payload.get("legacy_visual_radius_observation", {}) as Dictionary).get("not_a_footprint", false)) and is_equal_approx(float(lv1_envelope.get("left", -1.0)), 48.0) and is_equal_approx(float(lv1_envelope.get("right", -1.0)), 47.0) and is_equal_approx(float(lv1_envelope.get("up", -1.0)), 102.0) and is_equal_approx(float(lv1_envelope.get("down", -1.0)), 0.0))


func _visual_envelope_for_level(level: int, foot_anchor: Vector2, base_bounds: Array[int]) -> Dictionary:
	var union_bounds: Array[int] = base_bounds.duplicate()
	var emitter: Dictionary = _manifest.get("rotating_emitter", {}) as Dictionary
	var direction_data: Dictionary = (emitter.get("direction_data", {}) as Dictionary).get("lv%d" % level, {}) as Dictionary
	for raw_direction: Variant in emitter.get("directions", []) as Array:
		var direction_data_entry: Dictionary = direction_data.get(String(raw_direction), {}) as Dictionary
		for state_name: String in ["idle", "attack_recoil"]:
			var state: Dictionary = direction_data_entry.get(state_name, {}) as Dictionary
			var image: Image = Image.load_from_file(ProjectSettings.globalize_path(PACK_ROOT.path_join(String(state.get("asset", "")))))
			union_bounds = _union_bounds(union_bounds, _alpha_bounds(image))
	return {
		"alpha_bounds_px": union_bounds,
		"left": foot_anchor.x - float(union_bounds[0]),
		"right": float(union_bounds[2]) - foot_anchor.x,
		"up": foot_anchor.y - float(union_bounds[1]),
		"down": maxf(0.0, float(union_bounds[3]) - foot_anchor.y),
		"lowest_alpha_relative_to_foot_anchor_y": float(union_bounds[3]) - foot_anchor.y,
	}


func _capture_runtime_viewport(viewport_size: Vector2i, filename: String) -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	viewport.world_2d = World2D.new()
	add_child(viewport)
	var background_layer: CanvasLayer = CanvasLayer.new()
	background_layer.layer = -10
	viewport.add_child(background_layer)
	var background: ColorRect = ColorRect.new()
	background.color = Color("#14222b")
	background.size = Vector2(viewport_size)
	background_layer.add_child(background)
	var world: Node2D = Node2D.new()
	viewport.add_child(world)
	var camera: Camera2D = Camera2D.new()
	camera.position = CANVAS_CENTER
	camera.zoom = Vector2.ONE if viewport_size.x >= 1536 else Vector2(0.625, 0.625)
	world.add_child(camera)
	camera.make_current()
	var camera_before: Dictionary = _camera_state(camera)
	var lv1: Variant = await _spawn_tower_into(world, LV1_PROFILE, Vector2(550.0, 470.0))
	var lv2: Variant = await _spawn_tower_into(world, LV2_PROFILE, Vector2(970.0, 470.0))
	var enemy_a: TestEnemy = _spawn_enemy_into(world, Vector2(720.0, 430.0), Color("#ffbd6d"), 1)
	var enemy_b: TestEnemy = _spawn_enemy_into(world, Vector2(1150.0, 390.0), Color("#a6e27a"), 2)
	lv1.update_combat(0.0, [{"node": enemy_a, "path_progress": 220.0, "spawn_order": 1}])
	lv2.update_combat(0.0, [{"node": enemy_b, "path_progress": 340.0, "spawn_order": 2}])
	_add_overlay(viewport, viewport_size, lv1, lv2, enemy_a, enemy_b)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var camera_after: Dictionary = _camera_state(camera)
	var image: Image = viewport.get_texture().get_image()
	var output_path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport_size and image.save_png(output_path) == OK and FileAccess.file_exists(output_path) and FileAccess.get_file_as_bytes(output_path).size() > 1000
	_assert_result("Real Godot viewport saves %s" % filename, saved)
	_assert_result("Fixed camera remains unchanged for %s" % filename, camera_before == camera_after and camera_before["position"] == [CANVAS_CENTER.x, CANVAS_CENTER.y])
	_camera_records[filename] = {"before": camera_before, "after": camera_after}
	if saved:
		_screenshot_records.append({"file": filename, "absolute_path": output_path, "size_px": [viewport_size.x, viewport_size.y], "sha256": FileAccess.get_sha256(output_path), "runtime_viewport": true})
	viewport.queue_free()
	await get_tree().process_frame


func _add_overlay(viewport: SubViewport, viewport_size: Vector2i, lv1: Node2D, lv2: Node2D, enemy_a: TestEnemy, enemy_b: TestEnemy) -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	viewport.add_child(layer)
	var panel: ColorRect = ColorRect.new()
	panel.position = Vector2(20.0, 18.0)
	panel.size = Vector2(minf(float(viewport_size.x) - 40.0, 820.0), 84.0 if viewport_size.x >= 1536 else 72.0)
	panel.color = Color(0.03, 0.07, 0.09, 0.90)
	layer.add_child(panel)
	_add_label(layer, Vector2(34.0, 27.0), "ANTIBODY NODE INTEGRATION / 抗体发射节点隔离运行", 20 if viewport_size.x >= 1536 else 14, Color("#effaff"))
	_add_label(layer, Vector2(34.0, 57.0), "NON-FINAL STRUCTURAL VALIDATION / 非正式结构验证  |  production_wip / 制作中", 14 if viewport_size.x >= 1536 else 10, Color("#ffcf66"))
	_add_world_label(layer, lv1.global_position + Vector2(-92.0, 70.0), viewport_size, "Lv1 FIRST / 一级最前目标")
	_add_world_label(layer, lv2.global_position + Vector2(-92.0, 70.0), viewport_size, "Lv2 FIRST / 二级最前目标")
	_add_world_label(layer, enemy_a.global_position + Vector2(-64.0, 42.0), viewport_size, "Target A / 目标甲")
	_add_world_label(layer, enemy_b.global_position + Vector2(-64.0, 42.0), viewport_size, "Target B / 目标乙")


func _validate_evidence_outputs() -> void:
	_assert_result("All isolated and Demo runtime viewport evidence files exist", _screenshot_records.size() == 2 + DEMO_OUTPUTS.size())
	for record: Dictionary in _screenshot_records:
		var image: Image = Image.load_from_file(String(record["absolute_path"]))
		_assert_result("Viewport evidence is non-empty RGBA: %s" % record["file"], image != null and not image.is_empty() and image.get_format() == Image.FORMAT_RGBA8)


func _write_evidence_files() -> bool:
	var measurement_path: String = _output_dir.path_join(OUTPUT_MEASUREMENTS)
	var review_path: String = _output_dir.path_join(OUTPUT_REVIEW)
	var log_path: String = _output_dir.path_join(OUTPUT_LOG)
	var stable_summary: Dictionary = {"tests": _tests, "passes": _passes, "failures": _failures, "evidence_write_is_not_a_test": true}
	_measurement_payload["stable_test_summary"] = stable_summary
	var measurements_ok: bool = _write_text(measurement_path, JSON.stringify(_measurement_payload, "  "))
	var review_lines: PackedStringArray = PackedStringArray([
		"# Ch01 Antibody Emission Node Integration / 抗体发射节点隔离接入评审",
		"",
		"- Status / 状态: production_wip / 制作中；NON-FINAL / 非最终。",
		"- Scope / 范围: isolated component plus Ch01 Demo integration validation / 隔离组件加Ch01 Demo接入验证；not final art / 非最终美术。",
		"- Stable result / 稳定结果: %d/%d PASS" % [_passes, _tests],
		"- Evidence write / 证据写入: checked after this stable snapshot and not counted as a test / 在此稳定快照后检查，不计入测试数。",
		"",
		"## Acceptance Mapping / 验收映射",
		"",
		"| Target / 目标 | Independent basis / 独立依据 | Evidence / 证据 | Does not prove / 不证明 |",
		"|---|---|---|---|",
		"| D8 component / 八方向组件 | Manifest direction vectors + actual actor texture paths / 清单向量与真实actor纹理 | Assertions + real viewports / 断言与真实视口 | Demo connection or final art / Demo接入或最终美术 |",
		"| Shared base / 共用底座 | Resource path equality and child-node count / 资源路径与节点计数 | Validation log + viewport / 日志与视口 | Final memory optimization / 最终内存优化 |",
		"| FIRST and cooldowns / 最前目标与冷却 | Independently sorted candidate table and observed projectile count / 独立排序与投射物计数 | Assertion log / 断言日志 | Full-wave balance / 完整波次平衡 |",
		"| Muzzle, projectile, hit VFX / 炮口投射物命中特效 | Manifest anchor, moved Sprite2D, target HP and VFX count / 清单锚点、移动精灵、目标HP与特效计数 | Assertion log + viewport / 日志与视口 | Formal ballistics or enemy death rules / 正式弹道或敌人死亡规则 |",
		"| Footprint candidate / 占位候选 | Pixel-scanned PNG alpha and manifest foot anchor / PNG逐像素alpha与脚底锚点 | alpha measurements JSON / alpha测量JSON | Locked placement or blocker rule / 锁定放置或阻挡规则 |",
		"| Demo build, upgrade, sell / Demo建造升级出售 | Actual Demo instance, independent validator geometry, energy and runtime profile state / 实际Demo实例、独立验证器几何、能量和运行配置状态 | Assertions + real Demo viewports / 断言加真实Demo视口 | Final UI, balance or full player playtest / 最终UI、平衡或完整玩家试玩 |",
		"| Battle-end operation lock / 结算操作锁定 | Actual Demo Victory/Defeat state with selected-tower buttons / 实际Demo胜败状态与已选塔按钮 | Assertions + real Demo viewports / 断言加真实Demo视口 | Three-wave normal-economy completion / 三波正常经济通关 |",
		"",
		"## Measurement Risk / 测量风险",
		"",
		"Placement footprint candidate uses ground-contact/base horizontal alpha extent: max(foot_anchor.x - alpha_min_x, alpha_max_x - foot_anchor.x) = max(48px, 47px) = 48px. It is report-only and is not a blocker or placement input. / 放置占位候选使用地面接触/底座相对脚底锚点的水平alpha外扩：max(脚底x-alpha最小x, alpha最大x-脚底x)=max(48px,47px)=48px。仅用于报告，不是阻挡器或放置输入。",
		"Visual envelope remains separate: left=48px, right=47px, up=102px, down=0px; it reports visual overlap risk only. The 64px Euclidean alpha distance remains a legacy visual-radius observation, not a footprint. / 视觉包围保持独立：左48px、右47px、上102px、下0px；仅报告视觉穿插风险。64px欧氏alpha距离保留为历史视觉半径观察，不是占位。",
	])
	var review_ok: bool = _write_text(review_path, "\n".join(review_lines))
	var log_lines: PackedStringArray = PackedStringArray()
	for result: Dictionary in _results:
		log_lines.append("[%s] %s%s" % ["PASS" if result["passed"] else "FAIL", result["name"], " :: " + String(result["detail"]) if not String(result["detail"]).is_empty() else ""])
	log_lines.append("SUMMARY stable_tests=%d stable_pass=%d stable_fail=%d" % [_tests, _passes, _failures])
	log_lines.append("EVIDENCE_WRITE is checked after this stable snapshot and is not counted as a test.")
	var log_ok: bool = _write_text(log_path, "\n".join(log_lines))
	return measurements_ok and review_ok and log_ok


func _spawn_tower(profile: Resource, position_value: Vector2) -> Variant:
	return await _spawn_tower_into(self, profile, position_value)


func _spawn_tower_into(parent: Node, profile: Resource, position_value: Vector2) -> Variant:
	var tower: Variant = TOWER_SCENE.instantiate()
	parent.add_child(tower)
	tower.global_position = position_value
	await get_tree().process_frame
	tower.configure_profile(profile)
	return tower


func _spawn_enemy(position_value: Vector2, color: Color, spawn_order: int) -> TestEnemy:
	return _spawn_enemy_into(self, position_value, color, spawn_order)


func _spawn_enemy_into(parent: Node, position_value: Vector2, color: Color, spawn_order: int) -> TestEnemy:
	var enemy: TestEnemy = TestEnemy.new()
	enemy.global_position = position_value
	enemy.visual_color = color
	enemy.spawn_order = spawn_order
	parent.add_child(enemy)
	return enemy


func _expected_first_target(candidates: Array[Dictionary], tower_position: Vector2, attack_range: float) -> Node2D:
	var ordered: Array[Dictionary] = []
	for candidate: Dictionary in candidates:
		var target: Node2D = candidate.get("node", null) as Node2D
		if target == null or not is_instance_valid(target) or target.is_queued_for_deletion() or not target.has_method("take_damage") or (target.has_method("is_dead") and bool(target.call("is_dead"))):
			continue
		if tower_position.distance_to(target.global_position) > attack_range + 0.001:
			continue
		ordered.append(candidate)
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_progress: float = float(a.get("path_progress", 0.0))
		var b_progress: float = float(b.get("path_progress", 0.0))
		if not is_equal_approx(a_progress, b_progress):
			return a_progress > b_progress
		var a_distance: float = tower_position.distance_to((a.get("node") as Node2D).global_position)
		var b_distance: float = tower_position.distance_to((b.get("node") as Node2D).global_position)
		if not is_equal_approx(a_distance, b_distance):
			return a_distance < b_distance
		return int(a.get("spawn_order", 0)) < int(b.get("spawn_order", 0))
	)
	return ordered.front().get("node", null) as Node2D if not ordered.is_empty() else null


func _alpha_bounds(image: Image) -> Array[int]:
	if image == null or image.is_empty():
		return []
	var min_x: int = image.get_width()
	var min_y: int = image.get_height()
	var max_x: int = -1
	var max_y: int = -1
	for y: int in range(image.get_height()):
		for x: int in range(image.get_width()):
			if image.get_pixel(x, y).a <= 0.0:
				continue
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	var bounds: Array[int] = []
	if max_x >= 0:
		bounds.append_array([min_x, min_y, max_x, max_y])
	return bounds


func _max_alpha_distance_from(image: Image, anchor: Vector2) -> float:
	var maximum: float = 0.0
	for y: int in range(image.get_height()):
		for x: int in range(image.get_width()):
			if image.get_pixel(x, y).a > 0.0:
				maximum = maxf(maximum, anchor.distance_to(Vector2(x, y)))
	return maximum


func _union_bounds(first: Array[int], second: Array[int]) -> Array[int]:
	if first.is_empty():
		return second.duplicate()
	if second.is_empty():
		return first.duplicate()
	return [mini(first[0], second[0]), mini(first[1], second[1]), maxi(first[2], second[2]), maxi(first[3], second[3])]


func _inclusive_bounds_to_manifest_convention(bounds: Array[int]) -> Array[int]:
	if bounds.is_empty():
		return []
	return [bounds[0], bounds[1], bounds[2] + 1, bounds[3] + 1]


func _int_array(value: Variant) -> Array[int]:
	var values: Array[int] = []
	if value is Array:
		for item: Variant in value as Array:
			values.append(int(item))
	return values


func _profile_is_valid(profile: Resource) -> bool:
	return profile != null and profile.has_method("is_valid") and bool(profile.call("is_valid"))


func _find_shared_stat_definition(block: UnitStatBlock, stat_id: StringName) -> SharedStatDefinition:
	if block == null:
		return null
	for definition: SharedStatDefinition in block.stat_definitions:
		if definition != null and definition.stat_id == stat_id:
			return definition
	return null


func _profile_int(profile: Resource, property_name: StringName) -> int:
	return int(profile.get(property_name))


func _profile_float(profile: Resource, property_name: StringName) -> float:
	return float(profile.get(property_name))


func _profile_bool(profile: Resource, property_name: StringName) -> bool:
	return bool(profile.get(property_name))


func _profile_string(profile: Resource, property_name: StringName) -> String:
	return String(profile.get(property_name))


func _vector2(value: Variant) -> Vector2:
	if not value is Array or (value as Array).size() != 2:
		return Vector2.INF
	var values: Array = value as Array
	return Vector2(float(values[0]), float(values[1]))


func _camera_state(camera: Camera2D) -> Dictionary:
	return {"position": [camera.position.x, camera.position.y], "zoom": [camera.zoom.x, camera.zoom.y], "rotation": camera.rotation}


func _world_to_screen(world_position: Vector2, viewport_size: Vector2i) -> Vector2:
	var zoom: float = 1.0 if viewport_size.x >= 1536 else 0.625
	return (world_position - CANVAS_CENTER) * zoom + Vector2(viewport_size) * 0.5


func _add_label(layer: CanvasLayer, position_value: Vector2, text_value: String, font_size: int, color: Color) -> void:
	var label: Label = Label.new()
	label.position = position_value
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	layer.add_child(label)


func _add_world_label(layer: CanvasLayer, world_position: Vector2, viewport_size: Vector2i, text_value: String) -> void:
	var label: Label = Label.new()
	label.position = _world_to_screen(world_position, viewport_size)
	label.size = Vector2(180.0, 24.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = text_value
	label.add_theme_font_size_override("font_size", 14 if viewport_size.x >= 1536 else 10)
	label.add_theme_color_override("font_color", Color("#effaff"))
	layer.add_child(label)


func _cleanup_nodes(nodes: Array) -> void:
	for node: Node in nodes:
		if node != null and is_instance_valid(node):
			node.queue_free()


func _write_text(path: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size() > 0


func _assert_result(name: String, condition: bool, detail: String = "") -> void:
	_tests += 1
	if condition:
		_passes += 1
		print("PASS: %s%s" % [name, " :: " + detail if not detail.is_empty() else ""])
	else:
		_failures += 1
		printerr("FAIL: %s%s" % [name, " :: " + detail if not detail.is_empty() else ""])
	_results.append({"name": name, "passed": condition, "detail": detail})


func _print_summary() -> void:
	print("CH01_ANTIBODY_NODE_INTEGRATION tests=%d pass=%d fail=%d screenshots=%d" % [_tests, _passes, _failures, _screenshot_records.size()])

