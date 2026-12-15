extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-demo-r4-neutral-verify-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const RUNTIME_SCENE: PackedScene = preload("res://ch01_scene_runtime_r4.tscn")
const GEOMETRY: Script = preload("res://ch01_r4_path_geometry.gd")
const ADAPTER: Script = preload("res://ch01_r4_placement_region_adapter.gd")
const TOWER_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv1_profile.tres")
const LV2_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv2_profile.tres")
const PLACEMENT_PROFILE: TowerPlacementProfile = preload("res://antibody_emission_node_placement_profile.tres")
const RUN_PROFILE: Ch01RunProfile = preload("res://ch01_run_profile.tres")

const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const LEGAL_POINT: Vector2 = Vector2(602, 480)
const ROAD_POINT: Vector2 = Vector2(850, 400)
const ENTRY_POINT: Vector2 = Vector2(747, 251)
const BASE_POINT: Vector2 = Vector2(1306, 926)
const EDGE_POINT: Vector2 = Vector2(103, 600)
const BOUNDARY_POINT: Vector2 = Vector2(10, 650)

var _output_dir: String = ""
var _adapter: Ch01R4PlacementRegionAdapter
var _validator: TowerPlacementValidator
var _results: Array[Dictionary] = []
var _notes: Array[String] = []
var _road_surface: Image


class ValidationBanner:
	extends CanvasLayer

	var label: Label

	func _ready() -> void:
		layer = 100
		label = Label.new()
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
		add_child(label)

	func configure(viewport_size: Vector2i, scenario: String) -> void:
		label.text = "NON-FINAL GRAYBOX / 非正式灰盒\n%s\nRuntime viewport / 真实运行画面" % scenario
		label.position = Vector2(maxi(viewport_size.x - 490, 330), 16)


class NonDamageCandidate:
	extends Node2D


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var implementation_hashes: Dictionary = _implementation_hashes()
	var passed: bool = await _run_validation()
	_assert_result("Demo implementation files remain byte-identical during validation", implementation_hashes == _implementation_hashes())
	_write_review()
	_print_summary()
	get_tree().quit(0 if passed and _all_passed() else 1)


func _run_validation() -> bool:
	if not _configure_output():
		return false
	_adapter = ADAPTER.new() as Ch01R4PlacementRegionAdapter
	if _adapter == null or not _adapter.is_valid():
		_assert_result("R4 placement adapter loads", false)
		return false
	_validator = _adapter.create_validator()
	_validate_static_contracts()
	await _validate_route_and_shared_path()
	await _validate_placement_lifecycle()
	await _validate_integrated_combat()
	await _validate_victory_loop()
	await _validate_defeat_loop()
	return _all_passed()


func _configure_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()
	if _output_dir.is_empty():
		push_error("Missing validation output parameter: %s" % OUTPUT_ARG_PREFIX)
		return false
	var error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	_assert_result("Stable output directory is available", error == OK and DirAccess.dir_exists_absolute(_output_dir), _output_dir)
	return error == OK


func _validate_static_contracts() -> void:
	var demo_scene_text: String = FileAccess.get_file_as_string("res://ch01_demo_scene.tscn")
	var demo_script_text: String = FileAccess.get_file_as_string("res://ch01_demo_scene.gd")
	var geometry_manifest: Dictionary = GEOMETRY.load_manifest()
	var route: Dictionary = geometry_manifest.get("route", {}) as Dictionary
	var road: Dictionary = geometry_manifest.get("road", {}) as Dictionary
	_assert_result("Demo scene instantiates R4 runtime", demo_scene_text.contains("res://ch01_scene_runtime_r4.tscn") and not demo_scene_text.contains("runtime_v3"))
	_assert_result("R4 route manifest is one ordered path", bool(route.get("ordered_path", false)) and int(route.get("branches", -1)) == 0 and int(route.get("intersections", -1)) == 0)
	_assert_result("R4 route manifest declares two readable return-loops", int(route.get("readable_return_loops", -1)) == 2)
	_assert_result("R4 road contract remains 104 core and 136 visual", is_equal_approx(float(road.get("core_width_px", 0.0)), 104.0) and is_equal_approx(float(road.get("border_each_side_px", 0.0)), 16.0) and is_equal_approx(float(road.get("visual_width_px", 0.0)), 136.0))
	var forbidden_dependencies: PackedStringArray = [
		"hero_ch01_macrophage_warrior", "macrophage_lv1_combat_profile", "macrophage_lv1_placement_profile",
		"macrophage_warrior_idle", "ch01_scene_runtime_v3", "ch01_path_geometry_v3", "ch01_placement_region_adapter_v3"
	]
	var dependency_clean: bool = true
	for token: String in forbidden_dependencies:
		dependency_clean = dependency_clean and not demo_scene_text.to_lower().contains(token) and not demo_script_text.to_lower().contains(token)
	_assert_result("Active Demo has no legacy warrior scene icon or profile dependency", dependency_clean)
	_assert_result("Player-facing Demo copy uses Antibody Emission Node only", demo_script_text.contains("Place Antibody Node") and demo_script_text.contains("放置抗体发射节点") and not demo_script_text.contains("Place Basic Tower") and not demo_script_text.contains("Place Macrophage"))
	_assert_result("Legacy CLI probes are explicitly skipped rather than counted as PASS", demo_script_text.contains("placement self-test: SKIPPED") and demo_script_text.contains("combat self-test: SKIPPED"))
	_assert_result("Antibody node profiles remain production WIP", TOWER_PROFILE.asset_status == "production_wip" and TOWER_PROFILE.not_final and LV2_PROFILE.asset_status == "production_wip" and LV2_PROFILE.not_final)
	var lv1_upgrade: UpgradeDefinition = TOWER_PROFILE.get_upgrade_definition()
	_assert_result("Antibody node Profiles own locked tower data and resolve Lv2 interval through local shared stats", is_equal_approx(TOWER_PROFILE.footprint_radius_px, 48.0) and TOWER_PROFILE.build_cost == 40 and lv1_upgrade != null and lv1_upgrade.upgrade_cost == 50 and lv1_upgrade.target_profile == LV2_PROFILE and is_equal_approx(TOWER_PROFILE.preparation_sell_refund_ratio, 1.0) and is_equal_approx(TOWER_PROFILE.active_wave_sell_refund_ratio, 0.7) and TOWER_PROFILE.attack_profile != null and is_equal_approx(TOWER_PROFILE.attack_profile.attack_range_px, 220.0) and TOWER_PROFILE.attack_profile.damage == 1 and is_equal_approx(TOWER_PROFILE.attack_profile.attack_interval_seconds, 0.8) and is_equal_approx(TOWER_PROFILE.get_effective_attack_interval_seconds(), 0.8) and LV2_PROFILE.attack_profile != null and is_equal_approx(LV2_PROFILE.attack_profile.attack_range_px, 220.0) and LV2_PROFILE.attack_profile.damage == 1 and is_equal_approx(LV2_PROFILE.attack_profile.attack_interval_seconds, 0.8) and is_equal_approx(LV2_PROFILE.get_effective_attack_interval_seconds(), 0.6) and not LV2_PROFILE.can_upgrade())
	_assert_result("Demo reads initial energy from Ch01RunProfile and Base HP from CoreProfile", RUN_PROFILE.is_valid() and RUN_PROFILE.initial_energy == 100 and RUN_PROFILE.core_profile != null and RUN_PROFILE.core_profile.get_effective_max_health() == 10 and demo_script_text.contains("CH01_RUN_PROFILE") and demo_script_text.contains("_initialize_run_profile") and demo_script_text.contains("_core_profile.get_effective_max_health") and not demo_script_text.contains("INITIAL_ENERGY") and not demo_script_text.contains("BASE_MAX_HP"))
	_assert_result("Node economy and enemy rewards remain profile-driven", not demo_script_text.contains("ANTIBODY_NODE_COST") and demo_script_text.contains("_get_build_profile().build_cost") and demo_script_text.contains("profile.kill_reward") and not demo_script_text.contains("BILIRUBIN_KILL_REWARD"))
	_assert_result("No authoritative placement mask is present", not bool((_adapter.get_placement_contract()).get("authoritative_placement_mask", true)))
	_notes.append("Legacy placement/combat CLI probes are compatibility aliases and are not included in this validation PASS count.")


func _validate_route_and_shared_path() -> void:
	var manifest: Dictionary = GEOMETRY.load_manifest()
	var expected_curve: Curve2D = GEOMETRY.build_curve(manifest)
	var centerline: PackedVector2Array = GEOMETRY.build_centerline(manifest)
	_assert_result("Independent geometry has zero segment intersections", _count_non_adjacent_intersections(centerline) == 0)
	_assert_result("Independent geometry derives exactly two readable return-loops", _count_readable_return_loops((manifest.get("route", {}) as Dictionary).get("vertices", []) as Array) == 2)
	_road_surface = await _capture_road_surface()
	_assert_result("Actual R4 RoadSurface viewport captures at 1920x1080", not _road_surface.is_empty() and _road_surface.get_size() == Vector2i(1920, 1080))
	var alpha_hits: int = 0
	for index: int in range(25):
		var ratio: float = (float(index) + 0.5) / 25.0
		var point: Vector2 = expected_curve.sample_baked(expected_curve.get_baked_length() * ratio)
		var pixel: Vector2i = Vector2i(roundi(point.x), roundi(point.y))
		if not _road_surface.is_empty() and _road_surface.get_pixelv(pixel).a > 0.01:
			alpha_hits += 1
	_assert_result("25 independent centerline samples hit actual RoadSurface alpha", alpha_hits == 25, "hits=%d/25" % alpha_hits)

	var context: Dictionary = await _create_demo_context(SIZE_1536, "START / 开局")
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var runtime: Ch01SceneRuntimeR4 = demo.get("_scene_runtime") as Ch01SceneRuntimeR4
	var runtime_path: Path2D = runtime.get_path_2d()
	_assert_result("Demo owns exactly one R4 runtime Path2D", runtime_path != null and runtime_path.curve != null)
	var maximum_curve_error: float = 0.0
	for index: int in range(21):
		var ratio: float = float(index) / 20.0
		var expected_point: Vector2 = expected_curve.sample_baked(expected_curve.get_baked_length() * ratio)
		var actual_point: Vector2 = runtime_path.curve.sample_baked(runtime_path.curve.get_baked_length() * ratio)
		maximum_curve_error = maxf(maximum_curve_error, expected_point.distance_to(actual_point))
	_assert_result("Demo Path2D matches independent R4 geometry", maximum_curve_error <= 0.1, "max_error=%.4fpx" % maximum_curve_error)
	await _capture_context(context, "start")
	var enemies: Array[Node2D] = []
	for ratio: float in [0.10, 0.20, 0.30]:
		enemies.append(demo.call("_spawn_enemy", ratio) as Node2D)
	await _wait_frames(2)
	var records: Array = demo.get("_enemy_records") as Array
	var shared_path: bool = records.size() == 3
	var distinct_follows: Dictionary = {}
	var starts: Array[float] = []
	for record_variant: Variant in records:
		var record: Dictionary = record_variant as Dictionary
		var follow: PathFollow2D = record.get("follow") as PathFollow2D
		shared_path = shared_path and follow != null and follow.get_parent() == runtime_path
		distinct_follows[follow.get_instance_id()] = true
		starts.append(follow.progress)
	demo.set_process(false)
	demo.call("_update_enemy_movement", 0.5)
	var independently_advanced: bool = true
	for index: int in range(records.size()):
		var follow: PathFollow2D = (records[index] as Dictionary).get("follow") as PathFollow2D
		independently_advanced = independently_advanced and absf(follow.progress - starts[index] - 70.0) <= 0.1
	_assert_result("Multiple enemies share R4 Path2D with distinct PathFollow2D nodes", shared_path and distinct_follows.size() == 3)
	_assert_result("Shared-path enemies advance independently at 140px/s", independently_advanced)
	var hp_before: int = int(demo.get("_base_hp"))
	var first_record: Dictionary = records[0] as Dictionary
	var first_follow: PathFollow2D = first_record.get("follow") as PathFollow2D
	first_follow.progress = runtime_path.curve.get_baked_length() - 1.0
	first_record["progress"] = first_follow.progress
	demo.call("_update_enemy_movement", 0.02)
	_assert_result("Enemy reaching R4 goal deducts one logical Base HP", int(demo.get("_base_hp")) == hp_before - 1)
	await _destroy_context(context)


func _validate_placement_lifecycle() -> void:
	var context: Dictionary = await _create_demo_context(SIZE_1536, "LEGAL BUILD PREVIEW / 合法建造预览")
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	demo.set_process(false)
	var button: Button = demo.get("_build_button") as Button
	button.button_pressed = true
	button.pressed.emit()
	_assert_result("Basic Tower button enters placement preview", bool(demo.call("_is_placement_preview_active")))
	_assert_result("Initial Demo energy is 100", int(demo.get("_energy")) == 100)
	demo.set("_preview_probe_active", true)
	demo.set("_preview_probe_position", LEGAL_POINT)
	demo.call("_update_placement_preview")
	var preview_tower: Node2D = demo.get("_placement_preview_tower") as Node2D
	var range_fill: Polygon2D = demo.get("_placement_attack_range_fill") as Polygon2D
	var legal_reason: StringName = _validator.get_rejection_reason(LEGAL_POINT, TOWER_PROFILE.footprint_radius_px, PLACEMENT_PROFILE.get_visual_bounds_from_anchor())
	_assert_result("Legal preview independent Validator basis is allowed", legal_reason == TowerPlacementValidator.REASON_ALLOWED)
	_assert_result("Legal preview renders green while attack range stays cold-colored", preview_tower != null and preview_tower.modulate.g > preview_tower.modulate.r and range_fill != null and range_fill.color.b > range_fill.color.r)
	await _capture_context(context, "legal_preview")

	var energy_before_cancel: int = int(demo.get("_energy"))
	var right_click: InputEventMouseButton = InputEventMouseButton.new()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	right_click.pressed = true
	demo.call("_unhandled_input", right_click)
	_assert_result("Right-click cancels preview without energy cost", not bool(demo.call("_is_placement_preview_active")) and int(demo.get("_energy")) == energy_before_cancel)

	demo.call("_set_build_mode", true)
	demo.set("_preview_probe_position", ROAD_POINT)
	demo.call("_update_placement_preview")
	var road_reason: StringName = _validator.get_rejection_reason(ROAD_POINT, TOWER_PROFILE.footprint_radius_px, PLACEMENT_PROFILE.get_visual_bounds_from_anchor())
	var road_alpha: float = _road_surface.get_pixelv(Vector2i(ROAD_POINT)).a
	_assert_result("Illegal road point is independently on visible road", road_reason == TowerPlacementValidator.REASON_ROAD and road_alpha > 0.01)
	_assert_result("Illegal preview renders red while attack range color stays unchanged", preview_tower != null and preview_tower.modulate.r > preview_tower.modulate.g and range_fill != null and range_fill.color.b > range_fill.color.r)
	(context["banner"] as ValidationBanner).configure(context["viewport"].size, "ILLEGAL BUILD PREVIEW / 非法建造预览")
	await _capture_context(context, "illegal_preview")
	var energy_before_illegal: int = int(demo.get("_energy"))
	var illegal_placed: bool = bool(demo.call("_confirm_neutral_tower_placement", ROAD_POINT))
	_assert_result("Illegal left confirmation cancels and preserves energy", not illegal_placed and int(demo.get("_energy")) == energy_before_illegal and not bool(demo.call("_is_placement_preview_active")))

	_validate_placement_reason("entry", ENTRY_POINT, TowerPlacementValidator.REASON_ENTRY, _circle_hits_any(ENTRY_POINT, TOWER_PROFILE.footprint_radius_px, _adapter.get_entry_blockers()))
	_validate_placement_reason("base", BASE_POINT, TowerPlacementValidator.REASON_BASE, _circle_hits_any(BASE_POINT, TOWER_PROFILE.footprint_radius_px, _adapter.get_base_blockers()))
	_validate_placement_reason("edge", EDGE_POINT, TowerPlacementValidator.REASON_DECOR, _circle_hits_rect(EDGE_POINT, TOWER_PROFILE.footprint_radius_px, _adapter.get_edge_corner_blockers()))
	var footprint_bounds: Rect2 = Rect2(BOUNDARY_POINT - Vector2.ONE * TOWER_PROFILE.footprint_radius_px, Vector2.ONE * TOWER_PROFILE.footprint_radius_px * 2.0)
	_validate_placement_reason("boundary", BOUNDARY_POINT, TowerPlacementValidator.REASON_BOUNDARY, not _adapter.get_canvas_bounds().encloses(footprint_bounds))
	var expanded_validator: TowerPlacementValidator = _adapter.create_validator(Rect2(-500, -500, 3000, 2000))
	var outside_ground: Vector2 = Vector2(2100, 500)
	var outside_included: bool = bool(_adapter.get_base_placeable_probe().call(outside_ground, TOWER_PROFILE.footprint_radius_px))
	_assert_result("Base-placeable inclusion rejects outside source-ground alpha", not outside_included and expanded_validator.get_rejection_reason(outside_ground, TOWER_PROFILE.footprint_radius_px, Rect2()) == TowerPlacementValidator.REASON_BASE_PLACEABLE)
	_notes.append("base_placeable rejection is independently proven with an expanded test canvas; the current 1920 Demo canvas returns boundary first for the same outside-ground point.")

	demo.call("_set_build_mode", true)
	var legal_placed: bool = bool(demo.call("_confirm_neutral_tower_placement", LEGAL_POINT))
	var tower_count: int = (demo.call("_get_managed_towers") as Array).size()
	_assert_result("Legal left confirmation places one tower and deducts 40", legal_placed and int(demo.get("_energy")) == 60 and tower_count == 1 and not bool(demo.call("_is_placement_preview_active")))
	var overlap_reason: StringName = demo.call("_get_neutral_tower_placement_rejection_reason", LEGAL_POINT) as StringName
	_assert_result("Placed tower footprint causes tower_overlap", overlap_reason == TowerPlacementValidator.REASON_TOWER_OVERLAP)
	demo.call("_unhandled_input", right_click)
	_assert_result("Successful tower cannot be withdrawn by later right-click", (demo.call("_get_managed_towers") as Array).size() == 1 and int(demo.get("_energy")) == 60)
	await _destroy_context(context)


func _validate_integrated_combat() -> void:
	var context: Dictionary = await _create_demo_context(SIZE_1536, "PLACED TOWER + COMBAT / 已放塔与战斗")
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	demo.set_process(false)
	demo.call("_set_build_mode", true)
	var placed: bool = bool(demo.call("_confirm_neutral_tower_placement", LEGAL_POINT))
	var towers: Array = demo.call("_get_managed_towers") as Array
	if not placed or towers.is_empty():
		_assert_result("Combat setup places Antibody Emission Node", false)
		await _destroy_context(context)
		return
	var tower: AntibodyEmissionNode = towers[0] as AntibodyEmissionNode
	tower.show_debug_range = true
	tower.queue_redraw()
	var path: Path2D = (demo.get("_scene_runtime") as Ch01SceneRuntimeR4).get_path_2d()
	var offsets: Array[float] = _find_three_offsets_in_range(path.curve, tower.get_range_origin_world_position(), 110.0, 195.0)
	_assert_result("Independent path scan finds three visible in-range enemy offsets", offsets.size() == 3, str(offsets))
	if offsets.size() != 3:
		await _destroy_context(context)
		return
	var records: Array[Dictionary] = []
	for offset: float in offsets:
		var enemy: Node2D = demo.call("_spawn_enemy", 0.0) as Node2D
		var record: Dictionary = demo.call("_find_enemy_record", enemy) as Dictionary
		var follow: PathFollow2D = record.get("follow") as PathFollow2D
		follow.progress = offset
		record["progress"] = offset
		records.append(record)
	await _wait_frames(2)
	var fired_ids: Array[int] = []
	tower.projectile_fired.connect(func(_projectile: Sprite2D, target: Node2D, _direction: StringName) -> void: fired_ids.append(target.get_instance_id()))
	var independently_first: Dictionary = records[0]
	for record: Dictionary in records:
		if float(record.get("progress", 0.0)) > float(independently_first.get("progress", 0.0)):
			independently_first = record
	var first_enemy: Node2D = independently_first.get("enemy") as Node2D
	var hp_before: int = int(first_enemy.call("get_hp"))
	demo.call("_process_neutral_tower_attacks", 0.0)
	_advance_tower_visuals(demo, 1.0)
	_assert_result("Integrated FIRST fires at greatest path progress and projectile applies damage", not fired_ids.is_empty() and fired_ids[0] == first_enemy.get_instance_id() and int(first_enemy.call("get_hp")) == hp_before - 1)
	demo.call("_process_neutral_tower_attacks", 0.79)
	_assert_result("Integrated cooldown blocks attack before 0.8s", int(first_enemy.call("get_hp")) == hp_before - 1)
	demo.call("_process_neutral_tower_attacks", 0.011)
	_advance_tower_visuals(demo, 1.0)
	_assert_result("Integrated cooldown allows next projectile after 0.8s", int(first_enemy.call("get_hp")) == hp_before - 2)
	var energy_before_kill: int = int(demo.get("_energy"))
	var first_profile: EnemyProfile = independently_first.get("profile") as EnemyProfile
	for _shot: int in range(3):
		demo.call("_process_neutral_tower_attacks", 0.8)
		_advance_tower_visuals(demo, 1.0)
	_assert_result("Integrated enemy kill awards its EnemyProfile value", first_profile != null and bool(first_enemy.call("is_dead")) and int(demo.get("_energy")) == energy_before_kill + first_profile.kill_reward)
	demo.call("_process_neutral_tower_attacks", 0.8)
	_advance_tower_visuals(demo, 1.0)
	var second_target_id: int = fired_ids.back() if not fired_ids.is_empty() else -1
	_assert_result("One tower switches to a second enemy after first target dies", second_target_id != first_enemy.get_instance_id() and second_target_id != -1)
	await _capture_context(context, "combat")

	for _shot: int in range(8):
		demo.call("_process_neutral_tower_attacks", 0.8)
		_advance_tower_visuals(demo, 1.0)
	var unique_targets: Dictionary = {}
	for target_id: int in fired_ids:
		unique_targets[target_id] = true
	_assert_result("One tower continuously switches across multiple enemy targets", unique_targets.size() >= 3, "unique_targets=%d" % unique_targets.size())

	var tie_a: Node2D = demo.call("_spawn_enemy", 0.0) as Node2D
	var tie_b: Node2D = demo.call("_spawn_enemy", 0.0) as Node2D
	var tie_record_a: Dictionary = demo.call("_find_enemy_record", tie_a) as Dictionary
	var tie_record_b: Dictionary = demo.call("_find_enemy_record", tie_b) as Dictionary
	var tie_offset: float = offsets[1]
	for tie_record: Dictionary in [tie_record_a, tie_record_b]:
		var tie_follow: PathFollow2D = tie_record.get("follow") as PathFollow2D
		tie_follow.progress = tie_offset
		tie_record["progress"] = tie_offset
	await _wait_frames(2)
	var lower_order_enemy: Node2D = tie_record_a.get("enemy") as Node2D if int(tie_record_a.get("spawn_order")) < int(tie_record_b.get("spawn_order")) else tie_record_b.get("enemy") as Node2D
	demo.call("_process_neutral_tower_attacks", 0.8)
	_advance_tower_visuals(demo, 1.0)
	_assert_result("Integrated FIRST tie uses lower stable spawn_order", tower.get_current_target() == lower_order_enemy)

	var invalid: NonDamageCandidate = NonDamageCandidate.new()
	context["viewport"].add_child(invalid)
	invalid.global_position = tower.global_position + Vector2(30, 0)
	var valid_enemy: Node2D = lower_order_enemy
	var valid_hp: int = int(valid_enemy.call("get_hp"))
	var candidates: Array[Dictionary] = [
		{"node": invalid, "path_progress": 999999.0, "spawn_order": -1},
		{"node": valid_enemy, "path_progress": tie_offset, "spawn_order": int(tie_record_a.get("spawn_order"))},
	]
	tower.update_combat(0.8, candidates)
	_advance_tower_visuals(demo, 1.0)
	_assert_result("Candidate without take_damage is skipped without false hit", tower.get_current_target() == valid_enemy and int(valid_enemy.call("get_hp")) == valid_hp - 1)
	await _destroy_context(context)


func _validate_victory_loop() -> void:
	var context: Dictionary = await _create_demo_context(SIZE_1536, "VICTORY / 胜利")
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	demo.set_process(false)
	var tower_count: int = _install_route_test_towers(demo)
	_assert_result("Victory fixture places validator-approved route coverage towers", tower_count >= 8, "tower_count=%d" % tower_count)
	demo.set("_auto_start_waves", true)
	demo.call("_start_next_wave")
	var completed: bool = await _run_manual_battle_until(demo, true, 2800)
	_assert_result("Complete five-wave battle reaches Victory", completed and bool(demo.get("_is_victorious")) and not bool(demo.get("_is_failed")))
	_assert_result("Victory preserves all five wave configurations", int(demo.get("_current_wave_index")) == 4 and int(demo.get("_base_hp")) > 0)
	var expected_total_reward: int = 0
	for definition_variant: Variant in demo.WAVE_DEFINITIONS:
		var definition: Resource = definition_variant as Resource
		expected_total_reward += int(definition.call("get_total_kill_reward"))
	_assert_result("Victory kill rewards derive the complete five-wave 430 economy", int(demo.get("_base_hp")) == 10 and int(demo.get("_energy")) == 100 + expected_total_reward)
	await _capture_context(context, "victory")
	await _destroy_context(context)


func _validate_defeat_loop() -> void:
	var context: Dictionary = await _create_demo_context(SIZE_1536, "DEFEAT / 失败")
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	demo.set_process(false)
	demo.set("_auto_start_waves", true)
	demo.call("_start_next_wave")
	var completed: bool = await _run_manual_battle_until(demo, false, 2200)
	var wave_button: Button = demo.get("_wave_button") as Button
	_assert_result("No-tower battle reaches Defeat through endpoint damage", completed and bool(demo.get("_is_failed")) and int(demo.get("_base_hp")) == 0)
	_assert_result("Defeat HUD says Battle Failed and not All Waves Clear", wave_button.text == "Battle Failed" and not wave_button.text.contains("All Waves Clear"))
	_assert_result("Defeat stops before false Victory", not bool(demo.get("_is_victorious")))
	_notes.append("R4 placeholder base verifies logical HP and Defeat only; legacy base state animations are not restored or claimed.")
	await _capture_context(context, "defeat")
	await _destroy_context(context)


func _create_demo_context(viewport_size: Vector2i, scenario: String) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	var banner: ValidationBanner = ValidationBanner.new()
	viewport.add_child(banner)
	await _wait_frames(4)
	banner.configure(viewport_size, scenario)
	return {"viewport": viewport, "demo": demo, "banner": banner}


func _capture_context(context: Dictionary, stem: String) -> void:
	for size: Vector2i in [SIZE_1536, SIZE_960]:
		var viewport: SubViewport = context["viewport"] as SubViewport
		var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
		var banner: ValidationBanner = context["banner"] as ValidationBanner
		viewport.size = size
		demo.call("_refresh_camera_for_viewport")
		demo.call("_refresh_result_label_layout")
		banner.configure(size, banner.label.text.split("\n")[1])
		await _wait_frames(4)
		var image: Image = viewport.get_texture().get_image()
		var filename: String = "ch01_demo_r4_verify_%s_%dx%d.png" % [stem, size.x, size.y]
		_assert_result("Real viewport saves %s %dx%d" % [stem, size.x, size.y], not image.is_empty() and image.get_size() == size and image.save_png(_output_dir.path_join(filename)) == OK, filename)


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(2)


func _capture_road_surface() -> Image:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var runtime: Ch01SceneRuntimeR4 = RUNTIME_SCENE.instantiate() as Ch01SceneRuntimeR4
	viewport.add_child(runtime)
	await _wait_frames(4)
	for node_name: StringName in [&"Background", &"RoadBorder", &"TypeOneDecor", &"DecorEdges", &"Entrance", &"BaseState", &"ForegroundSlot"]:
		var node: CanvasItem = runtime.get_node_or_null(NodePath(node_name)) as CanvasItem
		if node != null:
			node.hide()
	await _wait_frames(3)
	var image: Image = viewport.get_texture().get_image()
	viewport.queue_free()
	await _wait_frames(2)
	return image


func _install_route_test_towers(demo: Ch01DemoScene) -> int:
	var path: Path2D = (demo.get("_scene_runtime") as Ch01SceneRuntimeR4).get_path_2d()
	var curve: Curve2D = path.curve
	var footprints: Array[Dictionary] = []
	var placed: int = 0
	var offset: float = 80.0
	while offset < curve.get_baked_length() - 80.0:
		var point: Vector2 = curve.sample_baked(offset)
		var before: Vector2 = curve.sample_baked(maxf(offset - 4.0, 0.0))
		var after: Vector2 = curve.sample_baked(minf(offset + 4.0, curve.get_baked_length()))
		var tangent: Vector2 = (after - before).normalized()
		var normal: Vector2 = Vector2(-tangent.y, tangent.x)
		for distance: float in [105.0, -105.0, 145.0, -145.0]:
			var candidate: Vector2 = point + normal * distance
			var reason: StringName = _validator.get_rejection_reason(candidate, TOWER_PROFILE.footprint_radius_px, PLACEMENT_PROFILE.get_visual_bounds_from_anchor(), Rect2(), footprints)
			if reason == TowerPlacementValidator.REASON_ALLOWED:
				demo.call("_place_neutral_tower", candidate, false)
				footprints.append({"position": candidate, "radius": TOWER_PROFILE.footprint_radius_px})
				placed += 1
				break
		offset += 180.0
	return placed


func _run_manual_battle_until(demo: Ch01DemoScene, expect_victory: bool, max_steps: int) -> bool:
	for _step: int in range(max_steps):
		if bool(demo.get("_is_victorious")) or bool(demo.get("_is_failed")):
			return bool(demo.get("_is_victorious")) if expect_victory else bool(demo.get("_is_failed"))
		demo.call("_process_wave_spawning", 0.20)
		demo.call("_update_enemy_movement", 0.20)
		demo.call("_process_neutral_tower_attacks", 0.20)
		_advance_tower_visuals(demo, 0.20)
		if _step % 20 == 0:
			await _wait_frames(1)
		var records: Array = demo.get("_enemy_records") as Array
		var any_active: bool = false
		for record_variant: Variant in records:
			any_active = any_active or bool((record_variant as Dictionary).get("active", false))
		var wave_index: int = int(demo.get("_current_wave_index"))
		var wave_definition: Resource = demo.WAVE_DEFINITIONS[wave_index] as Resource if wave_index >= 0 else null
		var wave_total: int = int(wave_definition.call("get_total_enemy_count")) if wave_definition != null else 0
		if not any_active and bool(demo.get("_wave_in_progress")) and int(demo.get("_spawned_enemy_count")) >= wave_total:
			var old_time_scale: float = Engine.time_scale
			Engine.time_scale = 100.0
			await get_tree().create_timer(1.1).timeout
			Engine.time_scale = old_time_scale
			await _wait_frames(2)
	return false


func _find_three_offsets_in_range(curve: Curve2D, origin: Vector2, minimum_distance: float, maximum_distance: float) -> Array[float]:
	var candidates: Array[float] = []
	var offset: float = 0.0
	while offset <= curve.get_baked_length():
		var distance: float = origin.distance_to(curve.sample_baked(offset))
		if distance >= minimum_distance and distance <= maximum_distance:
			candidates.append(offset)
		offset += 4.0
	if candidates.size() < 3:
		return []
	return [candidates[0], candidates[candidates.size() / 2], candidates[-1]]


func _advance_tower_visuals(demo: Ch01DemoScene, delta: float) -> void:
	for tower: Node2D in demo.call("_get_managed_towers") as Array:
		if tower != null and is_instance_valid(tower) and tower.has_method("advance_visuals"):
			tower.call("advance_visuals", delta)


func _validate_placement_reason(label: String, point: Vector2, expected: StringName, independent_basis: bool) -> void:
	var actual: StringName = _validator.get_rejection_reason(point, TOWER_PROFILE.footprint_radius_px, PLACEMENT_PROFILE.get_visual_bounds_from_anchor())
	_assert_result("Placement %s has independent geometric basis" % label, independent_basis)
	_assert_result("Placement %s returns %s" % [label, expected], actual == expected, "actual=%s" % actual)


func _circle_hits_any(point: Vector2, radius: float, blockers: Array[Vector3]) -> bool:
	for blocker: Vector3 in blockers:
		if point.distance_to(Vector2(blocker.x, blocker.y)) < radius + blocker.z:
			return true
	return false


func _circle_hits_rect(point: Vector2, radius: float, blockers: Array[Rect2]) -> bool:
	for blocker: Rect2 in blockers:
		var closest: Vector2 = Vector2(clampf(point.x, blocker.position.x, blocker.end.x), clampf(point.y, blocker.position.y, blocker.end.y))
		if point.distance_squared_to(closest) < radius * radius:
			return true
	return false


func _count_non_adjacent_intersections(points: PackedVector2Array) -> int:
	var count: int = 0
	for first: int in range(points.size() - 1):
		for second: int in range(first + 2, points.size() - 1):
			if second == first + 1:
				continue
			var intersection: Variant = Geometry2D.segment_intersects_segment(points[first], points[first + 1], points[second], points[second + 1])
			if intersection != null:
				var point: Vector2 = intersection as Vector2
				var shared_endpoint: bool = point.distance_to(points[first]) < 0.01 or point.distance_to(points[first + 1]) < 0.01
				shared_endpoint = shared_endpoint and (point.distance_to(points[second]) < 0.01 or point.distance_to(points[second + 1]) < 0.01)
				if not shared_endpoint:
					count += 1
	return count


func _count_readable_return_loops(raw_vertices: Array) -> int:
	var vertices: Array[Vector2] = []
	for raw: Variant in raw_vertices:
		vertices.append(GEOMETRY.vector_from_array(raw as Array))
	var count: int = 0
	for index: int in range(vertices.size() - 3):
		var first: Vector2 = vertices[index + 1] - vertices[index]
		var second: Vector2 = vertices[index + 2] - vertices[index + 1]
		var third: Vector2 = vertices[index + 3] - vertices[index + 2]
		if first.x > 0.0 and is_zero_approx(first.y) and second.y > 0.0 and is_zero_approx(second.x) and third.x < 0.0 and is_zero_approx(third.y):
			count += 1
	return count


func _implementation_hashes() -> Dictionary:
	return {
		"script": FileAccess.get_sha256("res://ch01_demo_scene.gd"),
		"scene": FileAccess.get_sha256("res://ch01_demo_scene.tscn"),
	}


func _wait_frames(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame


func _assert_result(label: String, passed: bool, evidence: String = "") -> void:
	_results.append({"label": label, "passed": passed, "evidence": evidence})
	print("%s %s%s" % ["PASS" if passed else "FAIL", label, " | " + evidence if not evidence.is_empty() else ""])


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			return false
	return true


func _write_review() -> void:
	if _output_dir.is_empty():
		return
	var review: String = "# Ch01 Demo R4 Antibody Emission Node Independent Validation\n\n"
	review += "- Status: NON-FINAL GRAYBOX / 非正式灰盒\n"
	review += "- Runtime evidence: actual Godot viewport; no programmatic composite.\n"
	review += "- Scope: R4 Demo integration, placement lifecycle, Antibody Emission Node combat, Victory/Defeat.\n\n"
	review += "## Results\n\n"
	for result: Dictionary in _results:
		review += "- [%s] %s" % ["x" if bool(result.get("passed")) else " ", String(result.get("label"))]
		if not String(result.get("evidence", "")).is_empty():
			review += " — %s" % String(result.get("evidence"))
		review += "\n"
	review += "\n## Known limits\n\n"
	for note: String in _notes:
		review += "- %s\n" % note
	review += "- Existing bilirubin slime Image.load_from_file export warning is recorded, not fixed.\n"
	review += "- No hero-card, ENGAGED, formal Shooter, or base-state animation acceptance is claimed.\n"
	var file: FileAccess = FileAccess.open(_output_dir.path_join("ch01_demo_r4_neutral_tower_verify_review.md"), FileAccess.WRITE)
	if file != null:
		file.store_string(review)


func _print_summary() -> void:
	var passed: int = 0
	for result: Dictionary in _results:
		passed += 1 if bool(result.get("passed", false)) else 0
	print("CH01_DEMO_R4_NEUTRAL_VERIFY tests=%d pass=%d fail=%d" % [_results.size(), passed, _results.size() - passed])

