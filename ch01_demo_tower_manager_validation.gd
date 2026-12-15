extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-demo-tower-manager-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const TOWER_MANAGER_SCRIPT: GDScript = preload("res://tower_manager.gd")
const TOWER_SCENE: PackedScene = preload("res://neutral_basic_tower.tscn")
const TOWER_PROFILE: NeutralBasicTowerProfile = preload("res://neutral_basic_tower_profile.tres")
const COMBAT_PROFILE: TowerCombatProfile = preload("res://neutral_basic_tower_combat_profile.tres")
const PLACEMENT_PROFILE: TowerPlacementProfile = preload("res://neutral_basic_tower_placement_profile.tres")
const GEOMETRY: GDScript = preload("res://ch01_r4_path_geometry.gd")

const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const LEGAL_POINT: Vector2 = Vector2(602.0, 480.0)
const ROAD_POINT: Vector2 = Vector2(500.0, 230.0)
const IMPLEMENTATION_PATHS: PackedStringArray = [
	"res://tower_manager.gd",
	"res://ch01_demo_scene.gd",
	"res://ch01_demo_scene.tscn",
]

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _implementation_hashes_before: Dictionary = {}
var _implementation_hashes_after: Dictionary = {}


class ProbeEnemy:
	extends Node2D

	var hit_points: int = 3
	var body_color: Color = Color("#f3b85b")

	func take_damage(amount: int) -> void:
		hit_points = maxi(hit_points - amount, 0)
		queue_redraw()

	func is_dead() -> bool:
		return hit_points <= 0

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 18.0, body_color, true)
		draw_circle(Vector2.ZERO, 18.0, Color.WHITE, false, 2.0, true)


class EvidenceBanner:
	extends CanvasLayer

	var panel: PanelContainer
	var label: Label

	func _ready() -> void:
		layer = 100
		panel = PanelContainer.new()
		var panel_style: StyleBoxFlat = StyleBoxFlat.new()
		panel_style.bg_color = Color(0.025, 0.04, 0.06, 0.88)
		panel_style.border_color = Color(0.35, 0.92, 1.0, 0.9)
		panel_style.set_border_width_all(2)
		panel.add_theme_stylebox_override("panel", panel_style)
		add_child(panel)
		label = Label.new()
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_shadow_color", Color.BLACK)
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		panel.add_child(label)

	func configure(viewport_size: Vector2i, title: String, details: String) -> void:
		var panel_width: float = 510.0 if viewport_size.x >= 1200 else 430.0
		panel.position = Vector2(float(viewport_size.x) - panel_width - 16.0, 16.0)
		panel.custom_minimum_size = Vector2(panel_width, 122.0)
		label.text = "NON-FINAL GRAYBOX / 非正式灰盒\n%s\n%s" % [title, details]


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_implementation_hashes_before = _implementation_hashes()
	var configured: bool = _configure_output()
	if configured:
		_validate_static_responsibility_boundary()
		await _validate_manager_lifecycle_and_toggle()
		await _validate_real_demo_end_states_and_viewports()
		_validate_r4_geometry_contract()
	_implementation_hashes_after = _implementation_hashes()
	_assert_result(
		"Implementation files remain byte-identical during independent validation",
		_implementation_hashes_before == _implementation_hashes_after,
		"SHA-256 is captured independently before and after the validation run.",
		str(_implementation_hashes_after),
		"This does not prove the implementation was unchanged before this process started.",
		"F"
	)
	_write_json()
	_write_review()
	_print_summary()
	get_tree().quit(0 if configured and _all_passed() else 1)


func _configure_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()
	if _output_dir.is_empty():
		push_error("Missing TowerManager validation output parameter: %s" % OUTPUT_ARG_PREFIX)
		return false
	var error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	_assert_result(
		"Stable evidence directory is available",
		error == OK and DirAccess.dir_exists_absolute(_output_dir),
		"DirAccess checks the requested stable output path.",
		_output_dir,
		"Directory availability does not prove screenshot content.",
		"F"
	)
	return error == OK


func _validate_static_responsibility_boundary() -> void:
	var demo_source: String = FileAccess.get_file_as_string("res://ch01_demo_scene.gd")
	var manager_source: String = FileAccess.get_file_as_string("res://tower_manager.gd")
	var scene_source: String = FileAccess.get_file_as_string("res://ch01_demo_scene.tscn")
	var delegation_tokens: PackedStringArray = [
		"create_tower", "get_occupied_footprints", "update_combat", "set_debug_ranges_visible", "stop_combat",
	]
	var delegates_all: bool = scene_source.contains("res://tower_manager.gd")
	for token: String in delegation_tokens:
		delegates_all = delegates_all and demo_source.contains(token)
	_assert_result(
		"Demo delegates tower creation footprints combat debug and stop to TowerManager",
		delegates_all,
		"Independent source scan requires the manager scene node and all five delegation interfaces.",
		str(delegation_tokens),
		"Source wiring alone does not prove runtime behavior.",
		"A"
	)

	var forbidden_manager_tokens: PackedStringArray = [
		"HeroCardManager", "HeroCardPlacementValidator", "EngagementCoordinator", "MacrophageShooter",
		"energy", "hud", "wave", "base_hp", "victory", "defeat",
	]
	var forbidden_hits: Array[String] = []
	for token: String in forbidden_manager_tokens:
		if manager_source.to_lower().contains(token.to_lower()):
			forbidden_hits.append(token)
	_assert_result(
		"TowerManager has no Hero Card Validator economy HUD wave base or result dependency",
		forbidden_hits.is_empty(),
		"Independent source scan checks prohibited dependency and business-state tokens.",
		"hits=%s" % str(forbidden_hits),
		"Token scanning does not prove future dynamic dependencies cannot be added.",
		"A"
	)

	var attack_is_delegated: bool = manager_source.contains("tower.call(\"update_combat\"") and not manager_source.contains("select_first_target") and not manager_source.contains("targeting_mode") and not manager_source.contains("take_damage")
	_assert_result(
		"TowerManager delegates combat without copying targeting or damage algorithms",
		attack_is_delegated,
		"Independent source scan requires the tower runtime call and rejects targeting/damage implementation tokens.",
		"tower.update_combat=true",
		"This does not prove the tower runtime algorithm itself is balanced.",
		"A"
	)


func _validate_manager_lifecycle_and_toggle() -> void:
	var manager: Node2D = TOWER_MANAGER_SCRIPT.new() as Node2D
	manager.name = "IndependentTowerManager"
	add_child(manager)
	var configured: bool = bool(manager.call("configure", TOWER_SCENE, TOWER_PROFILE))
	var tower: NeutralGrayboxBasicTower = manager.call("create_tower", Vector2.ZERO) as NeutralGrayboxBasicTower
	var scene_tree_count: int = _count_tower_children(manager)
	var manager_count: int = (manager.call("get_towers") as Array).size()
	_assert_result(
		"Real neutral tower creation yields exactly one scene-tree and manager instance",
		configured and tower != null and scene_tree_count == 1 and manager_count == 1,
		"Scene-tree child type count is compared with Manager state after real PackedScene instantiation.",
		"tree=%d manager=%d" % [scene_tree_count, manager_count],
		"This does not prove Demo economy or placement legality.",
		"B"
	)
	var footprints: Array = manager.call("get_occupied_footprints") as Array
	var footprint: Dictionary = footprints[0] as Dictionary if footprints.size() == 1 else {}
	var footprint_matches: bool = footprints.size() == 1 and (footprint.get("position", Vector2.INF) as Vector2).distance_to(tower.global_position) <= 0.001 and is_equal_approx(float(footprint.get("radius", -1.0)), TOWER_PROFILE.footprint_radius_px)
	_assert_result(
		"Footprint world position and radius match the real tower and profile",
		footprint_matches,
		"Independent tower transform and Resource radius are compared with Manager output.",
		"position=%s radius=%.2f" % [footprint.get("position", Vector2.INF), float(footprint.get("radius", -1.0))],
		"This does not prove TowerPlacementValidator acceptance.",
		"B"
	)

	var low_progress: ProbeEnemy = _make_probe_enemy(Vector2(100.0, 0.0), Color("#f0a060"))
	var high_progress: ProbeEnemy = _make_probe_enemy(Vector2(180.0, 0.0), Color("#ffd166"))
	var candidates: Array[Dictionary] = [
		{"node": low_progress, "path_progress": 100.0, "spawn_order": 1},
		{"node": high_progress, "path_progress": 300.0, "spawn_order": 2},
	]
	manager.call("update_combat", 0.0, candidates)
	_assert_result(
		"Enabled Manager damages the independently expected FIRST target",
		high_progress.hit_points == 2 and low_progress.hit_points == 3,
		"Enemy HP and independently supplied path progress identify the expected target.",
		"high_hp=%d low_hp=%d" % [high_progress.hit_points, low_progress.hit_points],
		"This does not prove all FIRST tie-break combinations; the neutral tower regression covers them.",
		"C"
	)
	manager.call("set_debug_ranges_visible", true)
	_assert_result(
		"Manager debug toggle reaches the real tower",
		tower.show_debug_range,
		"The real tower visual property is observed independently after the manager call.",
		"show_debug_range=%s" % tower.show_debug_range,
		"This does not judge final Debug visual design.",
		"A"
	)
	manager.call("set_enabled", false)
	var hp_before_disabled: int = high_progress.hit_points
	manager.call("update_combat", COMBAT_PROFILE.cooldown * 2.0, candidates)
	var tower_still_present: bool = tower.is_inside_tree() and tower.visible and _count_tower_children(manager) == 1
	_assert_result(
		"Disabled Manager preserves the tower and prevents damage beyond one cooldown",
		high_progress.hit_points == hp_before_disabled and tower_still_present,
		"Enemy HP and scene-tree visibility are observed after 1.6 seconds of requested combat time.",
		"hp=%d tower_present=%s" % [high_progress.hit_points, tower_still_present],
		"This does not prove rendering on every platform.",
		"C"
	)
	manager.call("set_enabled", true)
	manager.call("update_combat", COMBAT_PROFILE.cooldown * 2.0, candidates)
	_assert_result(
		"Re-enabled Manager resumes attack with the same tower instance",
		high_progress.hit_points == hp_before_disabled - 1 and _count_tower_children(manager) == 1,
		"Enemy HP decreases while the original scene-tree tower count remains one.",
		"hp=%d tower_id=%d" % [high_progress.hit_points, tower.get_instance_id()],
		"This does not prove save/load persistence.",
		"C"
	)

	var range_220: ProbeEnemy = _make_probe_enemy(Vector2(220.0, 0.0), Color.WHITE)
	var range_221: ProbeEnemy = _make_probe_enemy(Vector2(221.0, 0.0), Color.WHITE)
	var hp_220_before: int = range_220.hit_points
	var range_220_candidates: Array[Dictionary] = [{"node": range_220, "path_progress": 500.0, "spawn_order": 3}]
	manager.call("update_combat", COMBAT_PROFILE.cooldown, range_220_candidates)
	var hp_221_before: int = range_221.hit_points
	var range_221_candidates: Array[Dictionary] = [{"node": range_221, "path_progress": 600.0, "spawn_order": 4}]
	manager.call("update_combat", COMBAT_PROFILE.cooldown, range_221_candidates)
	_assert_result(
		"Actual combat accepts 220px and rejects 221px",
		range_220.hit_points == hp_220_before - 1 and range_221.hit_points == hp_221_before,
		"Direct Euclidean positions and independently observed enemy HP cross-check the profile boundary.",
		"hp220=%d hp221=%d" % [range_220.hit_points, range_221.hit_points],
		"This does not change or validate formal balance.",
		"E"
	)

	tower.queue_free()
	await _wait_frames(2)
	_assert_result(
		"External tower queue_free clears Manager list and footprint next frame",
		_count_tower_children(manager) == 0 and (manager.call("get_towers") as Array).is_empty() and (manager.call("get_occupied_footprints") as Array).is_empty(),
		"Scene-tree count is independently compared with both Manager collections after two frames.",
		"tree=%d towers=%d footprints=%d" % [_count_tower_children(manager), (manager.call("get_towers") as Array).size(), (manager.call("get_occupied_footprints") as Array).size()],
		"This does not prove pooled tower reuse, which is not implemented.",
		"B"
	)
	manager.queue_free()
	for enemy: ProbeEnemy in [low_progress, high_progress, range_220, range_221]:
		enemy.queue_free()
	await _wait_frames(2)


func _validate_real_demo_end_states_and_viewports() -> void:
	var context: Dictionary = await _create_demo_context(SIZE_1536)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var banner: EvidenceBanner = context["banner"] as EvidenceBanner
	demo.set_process(false)
	var initial_energy: int = int(demo.get("_energy"))
	demo.call("_set_build_mode", true)
	var illegal_placed: bool = bool(demo.call("_confirm_neutral_tower_placement", ROAD_POINT))
	_assert_result(
		"Illegal road placement preserves Demo energy",
		not illegal_placed and int(demo.get("_energy")) == initial_energy,
		"R4 road point is independently fixed at a centerline coordinate and Demo energy is observed.",
		"energy=%d" % int(demo.get("_energy")),
		"This does not exhaust every blocker reason.",
		"E"
	)
	demo.call("_set_build_mode", true)
	var legal_placed: bool = bool(demo.call("_confirm_neutral_tower_placement", LEGAL_POINT))
	var manager: Node2D = demo.get("_tower_manager") as Node2D
	var towers: Array = manager.call("get_towers") as Array
	_assert_result(
		"Legal Demo placement delegates one tower and deducts exactly 40 energy",
		legal_placed and int(demo.get("_energy")) == initial_energy - 40 and towers.size() == 1,
		"Demo energy and Manager scene-backed tower count are observed independently.",
		"energy=%d towers=%d" % [int(demo.get("_energy")), towers.size()],
		"This does not prove normal-economy Victory.",
		"E"
	)
	var tower: NeutralGrayboxBasicTower = towers[0] as NeutralGrayboxBasicTower
	manager.call("set_debug_ranges_visible", true)
	var enemy: Node2D = demo.call("_spawn_enemy", 0.0) as Node2D
	var record: Dictionary = demo.call("_find_enemy_record", enemy) as Dictionary
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	var path: Path2D = (demo.get("_scene_runtime") as Ch01SceneRuntimeR4).get_path_2d()
	var enemy_offset: float = _find_curve_offset_in_distance_band(path.curve, tower.global_position, 130.0, 180.0)
	follow.progress = enemy_offset
	record["progress"] = enemy_offset
	await _wait_frames(2)
	var hp_before_attack: int = int(enemy.call("get_hp"))
	demo.call("_process_neutral_tower_attacks", 0.0)
	var hp_after_attack: int = int(enemy.call("get_hp"))
	_assert_result(
		"Real Demo Manager enabled state causes visible tower damage",
		hp_after_attack == hp_before_attack - 1,
		"Actual enemy HP is read before and after Demo delegates combat to Manager.",
		"hp=%d->%d" % [hp_before_attack, hp_after_attack],
		"This does not prove final hit VFX quality.",
		"C"
	)
	banner.configure(SIZE_1536, "MANAGER ENABLED / 管理器启用", "Tower attacks / 防御塔攻击  HP %d→%d" % [hp_before_attack, hp_after_attack])
	await _capture_context(context, SIZE_1536, "ch01_demo_tower_manager_enabled_attack_1536x864.png")

	manager.call("set_enabled", false)
	var hp_before_disabled: int = int(enemy.call("get_hp"))
	demo.call("_process_neutral_tower_attacks", COMBAT_PROFILE.cooldown * 2.0)
	var hp_after_disabled: int = int(enemy.call("get_hp"))
	var tower_count_disabled: int = (manager.call("get_towers") as Array).size()
	_assert_result(
		"Real Demo Manager disabled state preserves tower and enemy HP",
		hp_after_disabled == hp_before_disabled and tower_count_disabled == 1 and tower.visible,
		"Actual enemy HP, Manager collection, and tower visibility are observed after 1.6 seconds.",
		"hp=%d towers=%d visible=%s" % [hp_after_disabled, tower_count_disabled, tower.visible],
		"This does not prove pause-menu semantics.",
		"C"
	)
	await get_tree().create_timer(0.55).timeout
	banner.configure(SIZE_1536, "MANAGER DISABLED / 管理器禁用", "Tower retained, HP unchanged / 防御塔保留，HP不变 %d" % hp_after_disabled)
	await _capture_context(context, SIZE_1536, "ch01_demo_tower_manager_disabled_retained_1536x864.png")

	manager.call("set_enabled", true)
	demo.call("_process_neutral_tower_attacks", COMBAT_PROFILE.cooldown * 2.0)
	var hp_after_resumed: int = int(enemy.call("get_hp"))
	_assert_result(
		"Real Demo Manager re-enable resumes damage with retained tower",
		hp_after_resumed == hp_after_disabled - 1 and (manager.call("get_towers") as Array)[0] == tower,
		"Actual enemy HP and object identity are observed after re-enable.",
		"hp=%d tower_id=%d" % [hp_after_resumed, tower.get_instance_id()],
		"This does not prove a user-facing toggle UI, which is out of scope.",
		"C"
	)
	banner.configure(SIZE_1536, "MANAGER RESUMED / 管理器恢复", "Same tower attacks again / 同一防御塔恢复攻击  HP %d" % hp_after_resumed)
	await _capture_context(context, SIZE_1536, "ch01_demo_tower_manager_resumed_attack_1536x864.png")

	var energy_before_victory: int = int(demo.get("_energy"))
	var hp_before_victory: int = int(enemy.call("get_hp"))
	var tower_count_before_victory: int = (manager.call("get_towers") as Array).size()
	demo.call("_trigger_victory")
	demo.call("_process_neutral_tower_attacks", COMBAT_PROFILE.cooldown * 2.0)
	_assert_result(
		"Victory entry stops combat without deleting towers or changing energy",
		int(enemy.call("get_hp")) == hp_before_victory and (manager.call("get_towers") as Array).size() == tower_count_before_victory and int(demo.get("_energy")) == energy_before_victory,
		"Actual enemy HP, tower scene count, and Demo energy are compared before and after the real Victory entry.",
		"hp=%d towers=%d energy=%d" % [int(enemy.call("get_hp")), (manager.call("get_towers") as Array).size(), int(demo.get("_energy"))],
		"This direct entry check does not by itself prove the complete three-wave route to Victory.",
		"D"
	)
	await get_tree().create_timer(0.55).timeout
	banner.configure(SIZE_1536, "VICTORY COMBAT STOP / 胜利后停火", "Tower retained, HP and energy unchanged / 塔保留，HP与能源不变")
	await _capture_context(context, SIZE_1536, "ch01_demo_tower_manager_victory_stopped_1536x864.png")
	banner.configure(SIZE_960, "960 OVERVIEW / 960可读性总览", "Tower retained / 防御塔保留")
	await _capture_context(context, SIZE_960, "ch01_demo_tower_manager_overview_960x540.png")
	await _destroy_context(context)

	var defeat_context: Dictionary = await _create_demo_context(SIZE_1536)
	var defeat_demo: Ch01DemoScene = defeat_context["demo"] as Ch01DemoScene
	defeat_demo.set_process(false)
	defeat_demo.call("_set_build_mode", true)
	defeat_demo.call("_confirm_neutral_tower_placement", LEGAL_POINT)
	var defeat_manager: Node2D = defeat_demo.get("_tower_manager") as Node2D
	var defeat_enemy: Node2D = defeat_demo.call("_spawn_enemy", 0.0) as Node2D
	var defeat_record: Dictionary = defeat_demo.call("_find_enemy_record", defeat_enemy) as Dictionary
	var defeat_follow: PathFollow2D = defeat_record.get("follow") as PathFollow2D
	var defeat_tower: NeutralGrayboxBasicTower = (defeat_manager.call("get_towers") as Array)[0] as NeutralGrayboxBasicTower
	var defeat_path: Path2D = (defeat_demo.get("_scene_runtime") as Ch01SceneRuntimeR4).get_path_2d()
	var defeat_offset: float = _find_curve_offset_in_distance_band(defeat_path.curve, defeat_tower.global_position, 130.0, 180.0)
	defeat_follow.progress = defeat_offset
	defeat_record["progress"] = defeat_offset
	var hp_before_defeat: int = int(defeat_enemy.call("get_hp"))
	var energy_before_defeat: int = int(defeat_demo.get("_energy"))
	var towers_before_defeat: int = (defeat_manager.call("get_towers") as Array).size()
	defeat_demo.call("_trigger_defeat")
	defeat_demo.call("_process_neutral_tower_attacks", COMBAT_PROFILE.cooldown * 2.0)
	_assert_result(
		"Defeat entry stops combat without deleting towers or changing energy",
		int(defeat_enemy.call("get_hp")) == hp_before_defeat and (defeat_manager.call("get_towers") as Array).size() == towers_before_defeat and int(defeat_demo.get("_energy")) == energy_before_defeat,
		"Actual enemy HP, tower scene count, and Demo energy are compared before and after the real Defeat entry.",
		"hp=%d towers=%d energy=%d" % [int(defeat_enemy.call("get_hp")), (defeat_manager.call("get_towers") as Array).size(), int(defeat_demo.get("_energy"))],
		"This direct entry check does not by itself prove endpoint damage reaches Defeat.",
		"D"
	)
	await _destroy_context(defeat_context)


func _validate_r4_geometry_contract() -> void:
	var manifest: Dictionary = GEOMETRY.load_manifest()
	var route: Dictionary = manifest.get("route", {}) as Dictionary
	var road: Dictionary = manifest.get("road", {}) as Dictionary
	var centerline: PackedVector2Array = GEOMETRY.build_centerline(manifest)
	var vertices: Array = route.get("vertices", []) as Array
	var contract_valid: bool = bool(route.get("ordered_path", false)) and int(route.get("branches", -1)) == 0 and int(route.get("intersections", -1)) == 0 and int(route.get("readable_return_loops", -1)) == 2
	contract_valid = contract_valid and is_equal_approx(float(road.get("core_width_px", 0.0)), 104.0) and is_equal_approx(float(road.get("visual_width_px", 0.0)), 136.0)
	_assert_result(
		"R4 manifest remains one ordered zero-intersection path with two loops",
		contract_valid and _count_non_adjacent_intersections(centerline) == 0 and _count_readable_return_loops(vertices) == 2,
		"Manifest declarations are cross-checked with independent centerline intersection and vertex-pattern counts.",
		"segments=%d loops=%d" % [centerline.size() - 1, _count_readable_return_loops(vertices)],
		"This does not re-approve production_wip road art.",
		"E"
	)


func _create_demo_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	var banner: EvidenceBanner = EvidenceBanner.new()
	viewport.add_child(banner)
	await _wait_frames(5)
	return {"viewport": viewport, "demo": demo, "banner": banner}


func _capture_context(context: Dictionary, viewport_size: Vector2i, filename: String) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	viewport.size = viewport_size
	demo.call("_refresh_camera_for_viewport")
	demo.call("_refresh_result_label_layout")
	await _wait_frames(5)
	var image: Image = viewport.get_texture().get_image()
	var save_error: Error = image.save_png(_output_dir.path_join(filename)) if not image.is_empty() else ERR_CANT_CREATE
	_assert_result(
		"Real Godot viewport saves %s" % filename,
		not image.is_empty() and image.get_size() == viewport_size and save_error == OK,
		"The live SubViewport texture is read after rendering the real Demo scene.",
		"size=%s error=%s" % [image.get_size(), error_string(save_error)],
		"A screenshot does not prove hidden state without the paired HP assertions.",
		"F"
	)


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(2)


func _make_probe_enemy(position_value: Vector2, color: Color) -> ProbeEnemy:
	var enemy: ProbeEnemy = ProbeEnemy.new()
	add_child(enemy)
	enemy.global_position = position_value
	enemy.body_color = color
	return enemy


func _count_tower_children(parent: Node) -> int:
	var count: int = 0
	for child: Node in parent.get_children():
		if child is NeutralGrayboxBasicTower:
			count += 1
	return count


func _find_curve_offset_in_distance_band(curve: Curve2D, origin: Vector2, minimum_distance: float, maximum_distance: float) -> float:
	var offset: float = 0.0
	while offset <= curve.get_baked_length():
		var point: Vector2 = curve.sample_baked(offset)
		if origin.distance_to(point) >= minimum_distance and origin.distance_to(point) <= maximum_distance:
			return offset
		offset += 2.0
	return -1.0


func _count_non_adjacent_intersections(points: PackedVector2Array) -> int:
	var count: int = 0
	for first: int in range(points.size() - 1):
		for second: int in range(first + 2, points.size() - 1):
			var intersection: Variant = Geometry2D.segment_intersects_segment(points[first], points[first + 1], points[second], points[second + 1])
			if intersection != null:
				var point: Vector2 = intersection as Vector2
				var shared_first: bool = point.distance_to(points[first]) < 0.01 or point.distance_to(points[first + 1]) < 0.01
				var shared_second: bool = point.distance_to(points[second]) < 0.01 or point.distance_to(points[second + 1]) < 0.01
				if not (shared_first and shared_second):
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
	var hashes: Dictionary = {}
	for path: String in IMPLEMENTATION_PATHS:
		hashes[path] = FileAccess.get_sha256(path)
	return hashes


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _assert_result(label: String, passed: bool, basis: String, evidence: String, not_prove: String, category: String) -> void:
	_results.append({
		"category": category,
		"target": label,
		"passed": passed,
		"independent_basis": basis,
		"output_evidence": evidence,
		"does_not_prove": not_prove,
	})
	print("%s [%s] %s | %s" % ["PASS" if passed else "FAIL", category, label, evidence])


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			return false
	return true


func _write_json() -> void:
	if _output_dir.is_empty():
		return
	var payload: Dictionary = {
		"task": "CH01-DEMO-TOWER-MANAGER-VERIFY-01",
		"status": "NON-FINAL GRAYBOX / 非正式灰盒",
		"godot_version": Engine.get_version_info().get("string", "unknown"),
		"renderer": RenderingServer.get_current_rendering_method(),
		"implementation_hashes_before": _implementation_hashes_before,
		"implementation_hashes_after": _implementation_hashes_after,
		"authoritative_placement_mask": false,
		"results": _results,
		"limits": [
			"Does not integrate Hero Card systems.",
			"Does not approve final tower art or balance.",
			"Existing enemy image-loading warning is recorded and not fixed.",
		],
	}
	var file: FileAccess = FileAccess.open(_output_dir.path_join("ch01_demo_tower_manager_validation.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload, "\t"))


func _write_review() -> void:
	if _output_dir.is_empty():
		return
	var review: String = "# Ch01 Demo TowerManager Independent Validation\n\n"
	review += "- NON-FINAL GRAYBOX / 非正式灰盒\n"
	review += "- Runtime screenshots are real Godot SubViewport output.\n"
	review += "- This validates TowerManager extraction, not Hero Card integration, final art, or balance.\n\n"
	for result: Dictionary in _results:
		review += "## [%s] %s\n\n" % [result.get("category", ""), result.get("target", "")]
		review += "- Result: %s\n" % ["PASS" if bool(result.get("passed", false)) else "FAIL"]
		review += "- Independent basis: %s\n" % result.get("independent_basis", "")
		review += "- Output evidence: %s\n" % result.get("output_evidence", "")
		review += "- Does not prove: %s\n\n" % result.get("does_not_prove", "")
	var file: FileAccess = FileAccess.open(_output_dir.path_join("ch01_demo_tower_manager_validation_review.md"), FileAccess.WRITE)
	if file != null:
		file.store_string(review)


func _print_summary() -> void:
	var passed: int = 0
	for result: Dictionary in _results:
		passed += 1 if bool(result.get("passed", false)) else 0
	print("CH01_DEMO_TOWER_MANAGER_VALIDATION tests=%d pass=%d fail=%d" % [_results.size(), passed, _results.size() - passed])

