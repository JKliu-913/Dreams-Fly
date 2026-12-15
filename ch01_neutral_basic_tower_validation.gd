extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-neutral-basic-tower-output="
const TowerScene: PackedScene = preload("res://neutral_basic_tower.tscn")
const RuntimeScene: PackedScene = preload("res://ch01_scene_runtime_r4.tscn")
const Adapter: Script = preload("res://ch01_r4_placement_region_adapter.gd")
const ProfileResource: NeutralBasicTowerProfile = preload("res://neutral_basic_tower_profile.tres")
const CombatResource: TowerCombatProfile = preload("res://neutral_basic_tower_combat_profile.tres")
const PlacementResource: TowerPlacementProfile = preload("res://neutral_basic_tower_placement_profile.tres")

const OUTPUT_1536: String = "ch01_hero_card_p0_neutral_tower_runtime_1536x864.png"
const OUTPUT_960: String = "ch01_hero_card_p0_neutral_tower_runtime_960x540.png"
const OUTPUT_REVIEW: String = "ch01_hero_card_p0_neutral_tower_runtime_review.md"

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _adapter: Ch01R4PlacementRegionAdapter


class TestEnemy:
	extends Node2D

	var hit_points: int = 3
	var visual_color: Color = Color("#f3b85b")
	var is_current_target: bool = false

	func take_damage(amount: int) -> void:
		hit_points = maxi(hit_points - amount, 0)
		queue_redraw()

	func is_dead() -> bool:
		return hit_points <= 0

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 18.0, visual_color, true)
		draw_circle(Vector2.ZERO, 18.0, Color("#fff5d5"), false, 2.0, true)
		if is_current_target:
			draw_circle(Vector2.ZERO, 27.0, Color("#63f2ff"), false, 4.0, true)
		draw_circle(Vector2(-5.0, -3.0), 2.0, Color("#3b3358"), true)
		draw_circle(Vector2(5.0, -3.0), 2.0, Color("#3b3358"), true)


class TestNonDamageTarget:
	extends Node2D


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_validation()
	_print_summary()
	get_tree().quit(0 if passed else 1)


func _run_validation() -> bool:
	if not _configure_output():
		return false
	_adapter = Adapter.new() as Ch01R4PlacementRegionAdapter
	_validate_resources_and_contract()
	_validate_combat_selection_and_lifecycle()
	_validate_r4_placement()
	await _export_runtime_viewports()
	_write_review()
	return _all_passed()


func _configure_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()
	if _output_dir.is_empty():
		push_error("Missing neutral basic tower output parameter: %s" % OUTPUT_ARG_PREFIX)
		_assert_result("stable output directory parameter supplied", false)
		return false
	var error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	var ready: bool = error == OK and DirAccess.dir_exists_absolute(_output_dir)
	_assert_result("stable output directory is available", ready, _output_dir)
	return ready


func _validate_resources_and_contract() -> void:
	_assert_result("graybox tower profile reads", ProfileResource != null and CombatResource != null and PlacementResource != null)
	_assert_result("tower remains non-final production WIP graybox", ProfileResource.asset_status == "production_wip" and ProfileResource.visual_state == "graybox" and ProfileResource.not_final)
	_assert_result("temporary economy records build cost 40", ProfileResource.build_cost == 40)
	_assert_result("RANGED combat profile reads locked P0 values", CombatResource.attack_type == TowerCombatProfile.AttackType.RANGED and is_equal_approx(CombatResource.attack_range, 220.0) and CombatResource.damage == 1 and is_equal_approx(CombatResource.cooldown, 0.8) and CombatResource.targeting_mode == TowerCombatProfile.TargetingMode.FIRST)
	_assert_result("runtime profile records instant ranged feedback without projectile data", not FileAccess.get_file_as_string("res://neutral_basic_tower_profile.gd").contains("projectile_speed") and not FileAccess.get_file_as_string("res://neutral_basic_tower_profile.tres").contains("projectile_speed"))
	_assert_result("placement proxy radius is 22.32px", is_equal_approx(ProfileResource.footprint_radius_px, 22.32))
	_assert_result("placement visual bounds remain explicit", PlacementResource.get_visual_bounds_from_anchor() == Rect2(-64.0, -102.4, 128.0, 102.4))
	var source_files: PackedStringArray = [
		"res://neutral_basic_tower.gd", "res://neutral_basic_tower.tscn", "res://neutral_basic_tower_profile.gd",
		"res://neutral_basic_tower_profile.tres", "res://neutral_basic_tower_combat_profile.tres", "res://neutral_basic_tower_placement_profile.tres"
	]
	var unwanted_dependency: bool = false
	for source_path: String in source_files:
		var content: String = FileAccess.get_file_as_string(source_path).to_lower()
		unwanted_dependency = unwanted_dependency or content.contains("macrophage") or content.contains("warrior") or content.contains("hero_")
	_assert_result("new tower runtime has no legacy player-tower dependency", not unwanted_dependency)


func _validate_combat_selection_and_lifecycle() -> void:
	var tower: NeutralGrayboxBasicTower = _make_tower(Vector2.ZERO)
	var low_progress: TestEnemy = _make_enemy(Vector2(100, 0), Color("#e99f6d"))
	var high_progress: TestEnemy = _make_enemy(Vector2(180, 0), Color("#f6c358"))
	var middle_progress: TestEnemy = _make_enemy(Vector2(140, 0), Color("#ca96d9"))
	var candidates: Array[Dictionary] = [
		{"node": low_progress, "path_progress": 100.0, "spawn_order": 2},
		{"node": high_progress, "path_progress": 300.0, "spawn_order": 3},
		{"node": middle_progress, "path_progress": 200.0, "spawn_order": 1},
	]
	var non_damage_target: TestNonDamageTarget = TestNonDamageTarget.new()
	add_child(non_damage_target)
	non_damage_target.global_position = Vector2(40, 0)
	var invalid_first_candidates: Array[Dictionary] = []
	invalid_first_candidates.append({"node": non_damage_target, "path_progress": 999.0, "spawn_order": 0})
	invalid_first_candidates.append_array(candidates)
	_assert_result("219px range boundary independent distance basis", Vector2.ZERO.distance_to(Vector2(219, 0)) <= CombatResource.attack_range)
	_assert_result("220px range boundary independent distance basis", Vector2.ZERO.distance_to(Vector2(220, 0)) <= CombatResource.attack_range)
	_assert_result("221px range boundary independent distance basis", Vector2.ZERO.distance_to(Vector2(221, 0)) > CombatResource.attack_range)
	var edge_enemy_219: TestEnemy = _make_enemy(Vector2(219, 0), Color.WHITE)
	var edge_enemy_220: TestEnemy = _make_enemy(Vector2(220, 0), Color.WHITE)
	var edge_enemy_221: TestEnemy = _make_enemy(Vector2(221, 0), Color.WHITE)
	_assert_result("tower accepts 219px target", tower.is_target_in_range(edge_enemy_219))
	_assert_result("tower accepts 220px target", tower.is_target_in_range(edge_enemy_220))
	_assert_result("tower rejects 221px target", not tower.is_target_in_range(edge_enemy_221))
	var independently_expected: Node2D = _expected_first_target(candidates, tower.global_position, CombatResource.attack_range)
	_assert_result("independent FIRST ordering expects high-progress target", independently_expected == high_progress)
	var selected: Node2D = tower.select_first_target(candidates)
	_assert_result("tower FIRST selection matches independent ordering", selected == independently_expected)
	var independently_expected_after_contract: Node2D = _expected_first_target(invalid_first_candidates, tower.global_position, CombatResource.attack_range)
	_assert_result("independent candidate contract skips high-progress node without damage method", independently_expected_after_contract == high_progress)
	_assert_result("tower skips non-damage candidate without a false hit", tower.select_first_target(invalid_first_candidates) == independently_expected_after_contract)
	var distance_near: TestEnemy = _make_enemy(Vector2(80, 0), Color.WHITE)
	var distance_far: TestEnemy = _make_enemy(Vector2(190, 0), Color.WHITE)
	var distance_tie: Array[Dictionary] = [{"node": distance_far, "path_progress": 400.0, "spawn_order": 1}, {"node": distance_near, "path_progress": 400.0, "spawn_order": 2}]
	_assert_result("independent FIRST distance tie-break selects nearer", _expected_first_target(distance_tie, tower.global_position, CombatResource.attack_range) == distance_near)
	_assert_result("tower FIRST distance tie-break selects nearer", tower.select_first_target(distance_tie) == distance_near)
	var stable_a: TestEnemy = _make_enemy(Vector2(120, 20), Color.WHITE)
	var stable_b: TestEnemy = _make_enemy(Vector2(120, 20), Color.WHITE)
	var order_tie: Array[Dictionary] = [{"node": stable_a, "path_progress": 500.0, "spawn_order": 9}, {"node": stable_b, "path_progress": 500.0, "spawn_order": 4}]
	_assert_result("independent FIRST spawn-order tie-break selects lower order", _expected_first_target(order_tie, tower.global_position, CombatResource.attack_range) == stable_b)
	_assert_result("tower FIRST spawn-order tie-break selects lower order", tower.select_first_target(order_tie) == stable_b)
	var hp_before: Array[int] = [low_progress.hit_points, high_progress.hit_points, middle_progress.hit_points]
	var fired: bool = tower.update_combat(0.0, invalid_first_candidates)
	_assert_result("RANGED update fires and does not enter melee mode", fired and tower.get_last_attack_mode() == &"ranged")
	_assert_result("one ranged shot damages only selected target", high_progress.hit_points == hp_before[1] - 1 and low_progress.hit_points == hp_before[0] and middle_progress.hit_points == hp_before[2])
	var attacks_after_first: int = 3 - high_progress.hit_points
	tower.update_combat(0.79, candidates)
	_assert_result("cooldown prevents an early second shot", 3 - high_progress.hit_points == attacks_after_first and tower.get_cooldown_remaining() > 0.0)
	tower.update_combat(0.011, candidates)
	_assert_result("cooldown enables next shot after observable 0.8 seconds", high_progress.hit_points == hp_before[1] - 2 and is_equal_approx(tower.get_cooldown_remaining(), CombatResource.cooldown))
	high_progress.hit_points = 0
	tower.update_combat(0.8, candidates)
	_assert_result("dead target is cleared and FIRST reselects valid target", tower.get_current_target() == middle_progress and middle_progress.hit_points == hp_before[2] - 1)
	var disabled_hp: int = middle_progress.hit_points
	tower.set_enabled(false)
	var disabled_fired: bool = tower.update_combat(1.0, candidates)
	_assert_result("disabled tower stops attacks and clears active target", not disabled_fired and middle_progress.hit_points == disabled_hp and tower.get_current_target() == null)
	_cleanup_children([tower, low_progress, high_progress, middle_progress, non_damage_target, edge_enemy_219, edge_enemy_220, edge_enemy_221, distance_near, distance_far, stable_a, stable_b])


func _validate_r4_placement() -> void:
	_assert_result("R4 adapter remains project-contained and valid", _adapter != null and _adapter.is_valid())
	if _adapter == null or not _adapter.is_valid():
		return
	var validator: TowerPlacementValidator = _adapter.create_validator()
	var radius: float = ProfileResource.footprint_radius_px
	var visual_bounds: Rect2 = PlacementResource.get_visual_bounds_from_anchor()
	var legal_point: Vector2 = Vector2(228, 660)
	var road_point: Vector2 = Vector2(500, 230)
	var blocker_point: Vector2 = Vector2(75, 600)
	_assert_result("R4 legal point has independent base-alpha inclusion", bool(_adapter.get_base_placeable_probe().call(legal_point, radius)))
	_assert_result("R4 legal point accepts neutral tower profile", validator.get_rejection_reason(legal_point, radius, visual_bounds) == TowerPlacementValidator.REASON_ALLOWED)
	_assert_result("R4 road point independently lies on centerline core", _distance_to_centerline(road_point, _adapter.get_centerline()) <= 0.01)
	_assert_result("R4 road point rejects neutral tower profile", validator.get_rejection_reason(road_point, radius, visual_bounds) == TowerPlacementValidator.REASON_ROAD)
	_assert_result("R4 blocker point independently intersects manifest edge rect", _intersects_rects(blocker_point, radius, _adapter.get_edge_corner_blockers()))
	_assert_result("R4 edge blocker rejects neutral tower profile", validator.get_rejection_reason(blocker_point, radius, visual_bounds) == TowerPlacementValidator.REASON_DECOR)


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


func _make_tower(position_value: Vector2) -> NeutralGrayboxBasicTower:
	var tower: NeutralGrayboxBasicTower = TowerScene.instantiate() as NeutralGrayboxBasicTower
	add_child(tower)
	tower.global_position = position_value
	tower.configure_profile(ProfileResource)
	return tower


func _make_enemy(position_value: Vector2, color: Color) -> TestEnemy:
	var enemy: TestEnemy = TestEnemy.new()
	add_child(enemy)
	enemy.global_position = position_value
	enemy.visual_color = color
	return enemy


func _cleanup_children(nodes: Array) -> void:
	for node: Node in nodes:
		if node != null and is_instance_valid(node):
			node.queue_free()


func _distance_to_centerline(point: Vector2, centerline: PackedVector2Array) -> float:
	var distance: float = INF
	for index: int in range(centerline.size() - 1):
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, centerline[index], centerline[index + 1])
		distance = minf(distance, point.distance_to(closest))
	return distance


func _intersects_rects(point: Vector2, radius: float, rects: Array[Rect2]) -> bool:
	for rect: Rect2 in rects:
		var closest: Vector2 = Vector2(clampf(point.x, rect.position.x, rect.end.x), clampf(point.y, rect.position.y, rect.end.y))
		if point.distance_squared_to(closest) < radius * radius:
			return true
	return false


func _export_runtime_viewports() -> void:
	var image_1536: Image = await _capture_debug_viewport(Vector2i(1536, 864), 0.8)
	_assert_result("actual 1536 graybox tower viewport captures", not image_1536.is_empty() and image_1536.get_size() == Vector2i(1536, 864))
	if not image_1536.is_empty():
		_assert_result("save actual 1536 graybox tower viewport", image_1536.save_png(_output_dir.path_join(OUTPUT_1536)) == OK)
	var image_960: Image = await _capture_debug_viewport(Vector2i(960, 540), 0.5)
	_assert_result("actual 960 graybox tower viewport captures", not image_960.is_empty() and image_960.get_size() == Vector2i(960, 540))
	if not image_960.is_empty():
		_assert_result("save actual 960 graybox tower viewport", image_960.save_png(_output_dir.path_join(OUTPUT_960)) == OK)


func _capture_debug_viewport(viewport_size: Vector2i, runtime_scale: float) -> Image:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var runtime: Ch01SceneRuntimeR4 = RuntimeScene.instantiate() as Ch01SceneRuntimeR4
	viewport.add_child(runtime)
	runtime.set_runtime_scale(runtime_scale)
	var tower: NeutralGrayboxBasicTower = TowerScene.instantiate() as NeutralGrayboxBasicTower
	runtime.add_child(tower)
	tower.position = Vector2(602, 480)
	tower.z_index = 70
	tower.configure_profile(ProfileResource)
	var enemies: Array[TestEnemy] = []
	for specification: Dictionary in [
		{"position": Vector2(470, 430), "progress": 100.0, "order": 1, "color": Color("#e99f6d")},
		{"position": Vector2(760, 430), "progress": 300.0, "order": 2, "color": Color("#f6c358")},
		{"position": Vector2(620, 650), "progress": 200.0, "order": 3, "color": Color("#ca96d9")},
	]:
		var enemy: TestEnemy = TestEnemy.new()
		runtime.add_child(enemy)
		enemy.position = specification.get("position", Vector2.ZERO) as Vector2
		enemy.z_index = 70
		enemy.visual_color = specification.get("color", Color.WHITE) as Color
		enemies.append(enemy)
	var candidates: Array[Dictionary] = []
	for index: int in enemies.size():
		candidates.append({"node": enemies[index], "path_progress": [100.0, 300.0, 200.0][index], "spawn_order": index + 1})
	tower.update_combat(0.0, candidates)
	for enemy: TestEnemy in enemies:
		enemy.is_current_target = enemy == tower.get_current_target()
	_add_debug_label(runtime, "NON-FINAL GRAYBOX / 非正式灰盒", Vector2(460, 128), Color("#fff8d4"), 30)
	_add_debug_label(runtime, "RANGED 220px / 远程 220像素", Vector2(460, 164), Color("#c9f5ff"), 22)
	_add_debug_label(runtime, "FIRST TARGET / 当前 FIRST 目标", Vector2(460, 194), Color("#fff0ab"), 22)
	_add_debug_label(runtime, "Neutral Basic Tower / 中性基础塔", Vector2(510, 706), Color("#d7fbff"), 20)
	for index: int in enemies.size():
		var target_suffix: String = "  [FIRST]" if enemies[index].is_current_target else ""
		_add_debug_label(runtime, "Test %d / 测试敌人%s" % [index + 1, target_suffix], enemies[index].position + Vector2(-42, 28), Color("#fff4dd"), 16)
	await get_tree().process_frame
	await get_tree().process_frame
	var texture: Texture2D = viewport.get_texture()
	var image: Image = texture.get_image() if texture != null else Image.new()
	viewport.queue_free()
	return image


func _add_debug_label(parent: Node, value: String, position_value: Vector2, color: Color, font_size: int) -> void:
	var label: Label = Label.new()
	label.text = value
	label.position = position_value
	label.z_index = 100
	label.modulate = color
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color("#3b3358"))
	label.add_theme_constant_override("outline_size", 4)
	parent.add_child(label)


func _write_review() -> void:
	var review: String = "# Ch01 P0 Neutral Graybox Basic Tower Runtime Validation\n\n"
	review += "- Renderer: Godot actual SubViewport / Compatibility non-dummy path.\n"
	review += "- Graybox only: no final art, card system, Demo integration, or economy implementation.\n"
	review += "- Combat feedback is an instant ranged hit. This validation does not create, simulate, or validate a projectile.\n\n"
	review += "## Acceptance Evidence Gate\n\n"
	review += "| 验收目标 | 独立判定依据 | 输出证据 | 未覆盖项 |\n|---|---|---|---|\n"
	review += "| FIRST targeting | Validation independently sorts progress descending, distance ascending, spawn order ascending before comparing tower result | Godot PASS log | Does not validate player-facing priority UI |\n"
	review += "| 219/220/221 range | Direct Euclidean distance checks are compared with runtime range results | Godot PASS log | Does not validate line-of-sight |\n"
	review += "| cooldown and single instant hit | Separate hit-point counts before/after 0.79s and >0.8s updates | Godot PASS log | Does not balance final cadence or validate projectile travel |\n"
	review += "| candidate damage contract | Independent sorter skips a high-progress Node2D without take_damage(), then compares tower selection | Godot PASS log | Does not define future enemy interface beyond this narrow contract |\n"
	review += "| R4 placement | Adapter manifest geometry, base alpha, road centerline and edge Rect2 probes cross-check Validator results | Godot PASS log | Does not add a placement mask |\n"
	review += "| Runtime visuals | Actual R4 runtime scene plus tower/enemy Nodes captured from Godot SubViewport | %s, %s | Non-final graybox only |\n" % [OUTPUT_1536, OUTPUT_960]
	var file: FileAccess = FileAccess.open(_output_dir.path_join(OUTPUT_REVIEW), FileAccess.WRITE)
	_assert_result("write neutral tower evidence review", file != null)
	if file != null:
		file.store_string(review)


func _assert_result(name: String, passed: bool, detail: String = "") -> void:
	_results.append({"name": name, "passed": passed, "detail": detail})


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			return false
	return true


func _print_summary() -> void:
	var passed: int = 0
	for result: Dictionary in _results:
		var ok: bool = bool(result.get("passed", false))
		passed += 1 if ok else 0
		print("%s %s :: %s" % ["PASS" if ok else "FAIL", String(result.get("name", "")), String(result.get("detail", ""))])
	print("CH01_HEROCARD_P0_NEUTRAL_TOWER tests=%d pass=%d fail=%d" % [_results.size(), passed, _results.size() - passed])
	print("CH01_HEROCARD_P0_NEUTRAL_TOWER graybox=true demo_integration=false placement_mask=false")

