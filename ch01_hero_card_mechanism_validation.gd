extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-hero-card-mechanism-output="
const GEOMETRY: Script = preload("res://ch01_r4_path_geometry.gd")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const ENGAGED_ENEMY_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const HERO_SCENE: PackedScene = preload("res://hero_card_graybox_actor.tscn")
const RUNTIME_SCENE: PackedScene = preload("res://ch01_scene_runtime_r4.tscn")

const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const EPSILON: float = 0.01
const IMPLEMENTATION_FILES: PackedStringArray = [
	"res://hero_card_profile.gd",
	"res://hero_card_p0_graybox_profile.tres",
	"res://hero_card_placement_result.gd",
	"res://hero_card_placement_validator.gd",
	"res://hero_card_enemy_adapter.gd",
	"res://engagement_coordinator.gd",
	"res://hero_card_manager.gd",
	"res://hero_card_graybox_actor.gd",
	"res://hero_card_graybox_actor.tscn",
	"res://ch01_hero_card_mechanism_smoke.gd",
	"res://ch01_hero_card_mechanism_smoke.tscn",
]
const SCREENSHOT_SCENARIOS: PackedStringArray = [
	"placement_boundary",
	"mid_incoming_gap",
	"entry_goal_fallback",
	"multi_enemy_pause",
	"mutual_combat_hp",
	"hero_cooldown",
	"redeployed",
]

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _distance_records: Array[Dictionary] = []
var _implementation_hashes_before: Dictionary = {}


class ValidationEnemy:
	extends Node2D

	var hit_points: int = 5
	var maximum_hit_points: int = 5
	var attack_count: int = 0
	var display_id: String = "enemy"
	var display_color: Color = Color("#f2b453")
	var bound_visual: bool = false
	var enemy_profile: EnemyProfile = ENGAGED_ENEMY_PROFILE

	func take_damage(amount: int) -> void:
		hit_points = maxi(hit_points - maxi(amount, 0), 0)
		queue_redraw()

	func is_alive() -> bool:
		return hit_points > 0

	func is_dead() -> bool:
		return hit_points <= 0

	func play_attack() -> void:
		attack_count += 1

	func get_enemy_profile() -> EnemyProfile:
		return enemy_profile

	func _draw() -> void:
		var hp_ratio: float = float(hit_points) / float(maxi(maximum_hit_points, 1))
		draw_circle(Vector2.ZERO, 19.0, display_color, true)
		draw_circle(Vector2.ZERO, 19.0, Color("#fff5d7"), false, 2.5, true)
		if bound_visual:
			draw_circle(Vector2.ZERO, 27.0, Color("#ff5ca8"), false, 4.0, true)
		draw_rect(Rect2(-22.0, -31.0, 44.0, 5.0), Color(0.12, 0.08, 0.15, 0.9), true)
		draw_rect(Rect2(-21.0, -30.0, 42.0 * hp_ratio, 3.0), Color("#f37d68"), true)


class IncompleteEnemy:
	extends Node2D

	func is_alive() -> bool:
		return true


class MechanismOverlay:
	extends Node2D

	var curve: Curve2D
	var scenario: String = ""
	var markers: Array[Dictionary] = []
	var detail_lines: PackedStringArray = []
	var debug_font: SystemFont

	func _init() -> void:
		debug_font = SystemFont.new()
		debug_font.font_names = PackedStringArray(["PingFang SC", "Arial Unicode MS", "Noto Sans CJK SC"])

	func _draw() -> void:
		if curve != null:
			var points: PackedVector2Array = curve.get_baked_points()
			draw_polyline(points, Color(0.95, 0.18, 0.18, 0.13), GEOMETRY.ROAD_CORE_WIDTH, true)
			draw_polyline(points, Color("#ffd64a"), 3.0, true)
		for marker: Dictionary in markers:
			var position_value: Vector2 = marker.get("position", Vector2.ZERO) as Vector2
			var color_value: Color = marker.get("color", Color.WHITE) as Color
			var radius: float = float(marker.get("radius", 10.0))
			var label: String = String(marker.get("label", ""))
			draw_circle(position_value, radius, Color(color_value, 0.28), true)
			draw_circle(position_value, radius, color_value, false, 3.0, true)
			if not label.is_empty():
				draw_string(debug_font, position_value + Vector2(radius + 7.0, -radius - 2.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, color_value)
		var y: float = 118.0
		for detail: String in detail_lines:
			draw_string(debug_font, Vector2(1040.0, y), detail, HORIZONTAL_ALIGNMENT_LEFT, 820.0, 22, Color("#f7f4df"))
			y += 30.0


class ValidationBanner:
	extends CanvasLayer

	var title: Label

	func _ready() -> void:
		layer = 200
		title = Label.new()
		var font: SystemFont = SystemFont.new()
		font.font_names = PackedStringArray(["PingFang SC", "Arial Unicode MS", "Noto Sans CJK SC"])
		title.add_theme_font_override("font", font)
		title.add_theme_font_size_override("font_size", 18)
		title.add_theme_color_override("font_color", Color.WHITE)
		title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
		title.add_theme_constant_override("shadow_offset_x", 2)
		title.add_theme_constant_override("shadow_offset_y", 2)
		add_child(title)

	func configure(scenario_label: String, viewport_size: Vector2i) -> void:
		title.text = "NON-FINAL GRAYBOX / 非正式灰盒\nREAL GODOT VIEWPORT / 真实 Godot 视口\n%s" % scenario_label
		title.position = Vector2(18.0, 14.0)
		title.size = Vector2(maxf(float(viewport_size.x) - 36.0, 240.0), 90.0)


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	if not _configure_output():
		get_tree().quit(1)
		return
	_implementation_hashes_before = _implementation_hashes()
	var passed: bool = await _run_validation()
	_assert_result(
		"Implementation files remain byte-identical during independent validation",
		_implementation_hashes_before == _implementation_hashes()
	)
	_write_review()
	_print_summary()
	get_tree().quit(0 if passed and _all_passed() else 1)


func _configure_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()
	if _output_dir.is_empty():
		push_error("Missing validation output argument: %s" % OUTPUT_ARG_PREFIX)
		return false
	var error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	var ready: bool = error == OK and DirAccess.dir_exists_absolute(_output_dir)
	_assert_result("Stable validation output directory is available", ready, _output_dir)
	return ready


func _run_validation() -> bool:
	_validate_static_contracts()
	_validate_placement_boundaries()
	await _validate_manager_deploy_lifecycle()
	await _validate_immediate_engagement_and_gaps()
	await _validate_target_selection()
	await _validate_engaged_lifecycle_and_combat()
	await _validate_cooldown_and_redeploy()
	await _export_real_viewports()
	return _all_passed()


func _validate_static_contracts() -> void:
	var manifest: Dictionary = GEOMETRY.load_manifest()
	var route: Dictionary = manifest.get("route", {}) as Dictionary
	var road: Dictionary = manifest.get("road", {}) as Dictionary
	_assert_result("Profile is explicit non-final production WIP graybox", HERO_PROFILE.asset_status == "production_wip" and HERO_PROFILE.visual_state == "graybox" and HERO_PROFILE.not_final)
	_assert_result(
		"Profile contains the locked mechanism test values",
		HERO_PROFILE.first_deploy_cost == 0
		and HERO_PROFILE.redeploy_cost == 0
		and HERO_PROFILE.max_active_heroes == 1
		and HERO_PROFILE.interception_limit == 1
		and is_equal_approx(HERO_PROFILE.interception_radius_px, 72.0)
		and is_equal_approx(HERO_PROFILE.engaged_stop_gap_px, 54.0)
		and HERO_PROFILE.hero_max_hp == 6
		and HERO_PROFILE.attack_profile != null
		and HERO_PROFILE.attack_profile.is_valid()
		and HERO_PROFILE.attack_profile.damage == 1
		and is_equal_approx(HERO_PROFILE.attack_profile.attack_interval_seconds, 0.8)
		and is_equal_approx(HERO_PROFILE.get_effective_redeploy_cooldown_seconds(), 10.0)
	)
	_assert_result("R4 manifest remains one ordered path with no branch or intersection", bool(route.get("ordered_path", false)) and int(route.get("branches", -1)) == 0 and int(route.get("intersections", -1)) == 0)
	_assert_result("R4 manifest still records two readable return-loops", int(route.get("readable_return_loops", -1)) == 2)
	_assert_result("Hero deployment road core remains 104px", is_equal_approx(float(road.get("core_width_px", 0.0)), 104.0) and is_equal_approx(GEOMETRY.ROAD_CORE_WIDTH, 104.0))
	var source_without_comments: String = _source_without_comments("res://hero_card_placement_validator.gd")
	_assert_result("Hero placement validator has no TowerPlacementValidator runtime dependency", not source_without_comments.contains("TowerPlacementValidator") and not source_without_comments.contains("tower_placement_validator"))
	var combined_source: String = ""
	for source_path: String in IMPLEMENTATION_FILES:
		combined_source += FileAccess.get_file_as_string(source_path)
	_assert_result("Hero mechanism does not use NavigationAgent2D or path replacement", not combined_source.contains("NavigationAgent2D") and not combined_source.contains("authoritative placement mask") and not combined_source.contains("authoritative_placement_mask"))


func _validate_placement_boundaries() -> void:
	var context: Dictionary = _create_context()
	var path: Path2D = context["path"] as Path2D
	var validator: HeroCardPlacementValidator = context["validator"] as HeroCardPlacementValidator
	var curve: Curve2D = path.curve
	var straight_progress: float = 180.0
	var anchor: Vector2 = path.to_global(curve.sample_baked(straight_progress))
	var tangent: Vector2 = curve.sample_baked(straight_progress + 1.0) - curve.sample_baked(straight_progress - 1.0)
	var normal: Vector2 = Vector2(-tangent.y, tangent.x).normalized()
	var center_result: HeroCardPlacementResult = validator.validate_world_position(anchor)
	var edge_request: Vector2 = anchor + normal * 52.0
	var edge_result: HeroCardPlacementResult = validator.validate_world_position(edge_request)
	var outside_request: Vector2 = anchor + normal * 52.1
	var outside_result: HeroCardPlacementResult = validator.validate_world_position(outside_request)
	_assert_result("Road centerline deployment is allowed", center_result.allowed and center_result.reason == HeroCardPlacementValidator.REASON_ALLOWED)
	_assert_result("Exactly 52px from centerline is allowed", edge_result.allowed and absf(edge_result.distance_to_path_px - 52.0) <= 0.01, "distance=%.4f" % edge_result.distance_to_path_px)
	_assert_result("52.1px from centerline is rejected", not outside_result.allowed and outside_result.reason == HeroCardPlacementValidator.REASON_OUTSIDE_ROAD_CORE and outside_result.distance_to_path_px > 52.0, "distance=%.4f" % outside_result.distance_to_path_px)
	_assert_result("Placement result preserves requested position", edge_result.requested_world_position.distance_to(edge_request) <= EPSILON)
	_assert_result("Placement result returns independent nearest anchor and progress", edge_result.anchor_world_position.distance_to(anchor) <= 0.1 and absf(edge_result.path_progress - straight_progress) <= 0.2)
	var entry: Vector2 = path.to_global(curve.sample_baked(0.0))
	var goal: Vector2 = path.to_global(curve.sample_baked(curve.get_baked_length()))
	var entry_result: HeroCardPlacementResult = validator.validate_world_position(entry)
	var goal_result: HeroCardPlacementResult = validator.validate_world_position(goal)
	_assert_result("Entry progress zero has no extra deployment exclusion", entry_result.allowed and absf(entry_result.path_progress) <= 0.01)
	_assert_result("Goal progress path_length has no extra deployment exclusion", goal_result.allowed and absf(goal_result.path_progress - curve.get_baked_length()) <= 0.1)
	context["container"].queue_free()


func _validate_manager_deploy_lifecycle() -> void:
	var context: Dictionary = _create_context()
	var manager: HeroCardManager = context["manager"] as HeroCardManager
	var validator: HeroCardPlacementValidator = context["validator"] as HeroCardPlacementValidator
	var path: Path2D = context["path"] as Path2D
	var anchor: Vector2 = path.to_global(path.curve.sample_baked(300.0))
	var valid: HeroCardPlacementResult = validator.validate_world_position(anchor)
	_assert_result("begin_deploy enters DEPLOYING", manager.begin_deploy() and manager.get_state() == HeroCardManager.State.DEPLOYING)
	_assert_result("cancel before confirmation returns READY without hero", manager.cancel_pending() and manager.get_state() == HeroCardManager.State.READY and manager.get_active_hero_count() == 0)
	var tangent: Vector2 = path.to_global(path.curve.sample_baked(301.0)) - path.to_global(path.curve.sample_baked(299.0))
	var invalid_request: Vector2 = anchor + Vector2(-tangent.y, tangent.x).normalized() * 52.1
	var invalid: HeroCardPlacementResult = validator.validate_world_position(invalid_request)
	var began_invalid: bool = manager.begin_deploy()
	var confirmed_invalid: bool = manager.confirm_deploy(invalid)
	_assert_result("Path-derived illegal confirmation is equivalent to cancel and creates no hero", not invalid.allowed and invalid.reason == HeroCardPlacementValidator.REASON_OUTSIDE_ROAD_CORE and began_invalid and not confirmed_invalid and manager.get_state() == HeroCardManager.State.READY and manager.get_active_hero_count() == 0)
	var began_valid: bool = manager.begin_deploy()
	var confirmed_valid: bool = manager.confirm_deploy(valid)
	_assert_result("Valid confirmation creates exactly one zero-cost hero", began_valid and confirmed_valid and manager.get_state() == HeroCardManager.State.DEPLOYED and manager.get_active_hero_count() == 1 and manager.get_current_deploy_cost() == 0)
	_assert_result("A second simultaneous hero deployment cannot begin", not manager.begin_deploy() and manager.get_active_hero_count() == 1)
	_assert_result("Deployed hero exposes no withdraw or recall success path", not manager.can_withdraw_deployed_hero() and not manager.has_method("withdraw") and not manager.has_method("recall"))
	await _destroy_context(context)


func _validate_immediate_engagement_and_gaps() -> void:
	var manifest: Dictionary = GEOMETRY.load_manifest()
	var reference_curve: Curve2D = GEOMETRY.build_curve(manifest)
	var path_length: float = reference_curve.get_baked_length()
	var turn_progress: float = _first_standard_turn_mid_progress(manifest, reference_curve)
	await _validate_gap_case("mid", 300.0, EngagementCoordinator.STOP_DIRECTION_INCOMING, 300.0 - HERO_PROFILE.engaged_stop_gap_px)
	await _validate_gap_case("entry", 0.0, EngagementCoordinator.STOP_DIRECTION_GOAL, HERO_PROFILE.engaged_stop_gap_px)
	await _validate_gap_case("turn", turn_progress, EngagementCoordinator.STOP_DIRECTION_INCOMING, turn_progress - HERO_PROFILE.engaged_stop_gap_px)
	await _validate_gap_case("goal", path_length, EngagementCoordinator.STOP_DIRECTION_INCOMING, path_length - HERO_PROFILE.engaged_stop_gap_px)


func _validate_gap_case(case_name: String, hero_progress: float, expected_direction: StringName, expected_enemy_progress: float) -> void:
	var context: Dictionary = _create_context()
	var path: Path2D = context["path"] as Path2D
	var manager: HeroCardManager = context["manager"] as HeroCardManager
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var validator: HeroCardPlacementValidator = context["validator"] as HeroCardPlacementValidator
	var enemy_record: Dictionary = _add_enemy(context, hero_progress, 1, 5)
	var adapter: HeroCardEnemyAdapter = enemy_record["adapter"] as HeroCardEnemyAdapter
	var registered: bool = coordinator.register_enemy(adapter)
	var hero_anchor: Vector2 = path.to_global(path.curve.sample_baked(hero_progress))
	var placement: HeroCardPlacementResult = validator.validate_world_position(hero_anchor)
	var deployed: bool = manager.begin_deploy() and manager.confirm_deploy(placement)
	# Deployment binds the target; the formal coordinator enters ENGAGED on its next tick.
	manager.tick(0.0)
	var enemy_progress: float = adapter.get_path_progress()
	var enemy_world: Vector2 = adapter.get_world_position()
	var world_distance: float = hero_anchor.distance_to(enemy_world)
	var progress_gap: float = absf(hero_progress - enemy_progress)
	_distance_records.append({
		"case": case_name,
		"hero_progress": hero_progress,
		"enemy_progress": enemy_progress,
		"progress_gap": progress_gap,
		"world_distance": world_distance,
		"direction": String(coordinator.get_last_stop_direction()),
	})
	_assert_result("%s enemy is registered before deploy" % case_name, registered)
	_assert_result("%s deploy immediately establishes ENGAGED" % case_name, deployed and coordinator.get_engaged_enemy() == adapter and adapter.is_movement_paused())
	_assert_result("%s stop direction follows locked rule" % case_name, coordinator.get_last_stop_direction() == expected_direction, String(coordinator.get_last_stop_direction()))
	_assert_result("%s PathFollow stop progress preserves profile gap" % case_name, absf(enemy_progress - expected_enemy_progress) <= 0.1 and absf(progress_gap - HERO_PROFILE.engaged_stop_gap_px) <= 0.1, "hero=%.3f enemy=%.3f gap=%.3f" % [hero_progress, enemy_progress, progress_gap])
	_assert_result("%s actual world separation is measured and non-overlapping" % case_name, world_distance > 0.0 and world_distance <= HERO_PROFILE.engaged_stop_gap_px + 0.5, "world_distance=%.3fpx" % world_distance)
	if case_name == "turn":
		_assert_result("turn visual distance remains within 5px of the 54px progress gap", world_distance >= HERO_PROFILE.engaged_stop_gap_px - 5.0, "world_distance=%.3fpx" % world_distance)
	if case_name == "goal":
		_assert_result("goal stop never exceeds path_length", enemy_progress <= path.curve.get_baked_length() + 0.01)
	await _destroy_context(context)


func _validate_target_selection() -> void:
	await _validate_selection_nearest_distance()
	await _validate_selection_progress_tie_break()
	await _validate_selection_spawn_order_tie_break()
	await _validate_selection_candidate_filters()
	await _validate_selection_after_death_and_waiting()


func _validate_selection_nearest_distance() -> void:
	var context: Dictionary = _create_direct_hero_context(900.0)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var hero: HeroCardGrayboxActor = context["hero"] as HeroCardGrayboxActor
	var near_record: Dictionary = _add_enemy(context, 700.0, 9, 5, true, hero.global_position + Vector2(25.0, 0.0))
	var far_record: Dictionary = _add_enemy(context, 1100.0, 1, 5, true, hero.global_position + Vector2(55.0, 0.0))
	coordinator.register_enemy(near_record["adapter"] as HeroCardEnemyAdapter)
	coordinator.register_enemy(far_record["adapter"] as HeroCardEnemyAdapter)
	var expected: HeroCardEnemyAdapter = near_record["adapter"] as HeroCardEnemyAdapter
	var nearest_geometry: bool = hero.global_position.distance_to((near_record["enemy"] as Node2D).global_position) < hero.global_position.distance_to((far_record["enemy"] as Node2D).global_position)
	coordinator.try_acquire_target()
	coordinator.tick(0.0)
	_assert_result("Independent geometry expects nearest world-distance candidate", nearest_geometry)
	_assert_result("Coordinator selects nearest world-distance candidate before progress", coordinator.get_engaged_enemy() == expected)
	await _destroy_context(context)


func _validate_selection_progress_tie_break() -> void:
	var context: Dictionary = _create_direct_hero_context(900.0)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var hero: HeroCardGrayboxActor = context["hero"] as HeroCardGrayboxActor
	var low: Dictionary = _add_enemy(context, 800.0, 1, 5, true, hero.global_position + Vector2(-40.0, 0.0))
	var high: Dictionary = _add_enemy(context, 1000.0, 9, 5, true, hero.global_position + Vector2(40.0, 0.0))
	coordinator.register_enemy(low["adapter"] as HeroCardEnemyAdapter)
	coordinator.register_enemy(high["adapter"] as HeroCardEnemyAdapter)
	var equal_distance_different_progress: bool = is_equal_approx(hero.global_position.distance_to((low["enemy"] as Node2D).global_position), hero.global_position.distance_to((high["enemy"] as Node2D).global_position)) and float(high["follow"].progress) > float(low["follow"].progress)
	coordinator.try_acquire_target()
	coordinator.tick(0.0)
	_assert_result("Independent setup gives equal world distance and different progress", equal_distance_different_progress)
	_assert_result("Equal distance selects greater path progress", coordinator.get_engaged_enemy() == high["adapter"])
	await _destroy_context(context)


func _validate_selection_spawn_order_tie_break() -> void:
	var context: Dictionary = _create_direct_hero_context(900.0)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var hero: HeroCardGrayboxActor = context["hero"] as HeroCardGrayboxActor
	var later: Dictionary = _add_enemy(context, 920.0, 8, 5, true, hero.global_position + Vector2(35.0, 0.0))
	var earlier: Dictionary = _add_enemy(context, 920.0, 3, 5, true, hero.global_position + Vector2(-35.0, 0.0))
	coordinator.register_enemy(later["adapter"] as HeroCardEnemyAdapter)
	coordinator.register_enemy(earlier["adapter"] as HeroCardEnemyAdapter)
	var equal_distance_equal_progress: bool = is_equal_approx(hero.global_position.distance_to((later["enemy"] as Node2D).global_position), hero.global_position.distance_to((earlier["enemy"] as Node2D).global_position)) and is_equal_approx((later["follow"] as PathFollow2D).progress, (earlier["follow"] as PathFollow2D).progress)
	coordinator.try_acquire_target()
	coordinator.tick(0.0)
	_assert_result("Independent setup gives equal distance and progress with stable orders 8 and 3", equal_distance_equal_progress)
	_assert_result("Equal distance and progress selects lower stable spawn_order", coordinator.get_engaged_enemy() == earlier["adapter"])
	await _destroy_context(context)


func _validate_selection_candidate_filters() -> void:
	var context: Dictionary = _create_direct_hero_context(900.0)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var hero: HeroCardGrayboxActor = context["hero"] as HeroCardGrayboxActor
	var claimed: Dictionary = _add_enemy(context, 900.0, 1, 5, true, hero.global_position + Vector2(10.0, 0.0))
	var dead: Dictionary = _add_enemy(context, 900.0, 2, 0, true, hero.global_position + Vector2(15.0, 0.0))
	var outside: Dictionary = _add_enemy(context, 900.0, 3, 5, true, hero.global_position + Vector2(HERO_PROFILE.interception_radius_px + 1.0, 0.0))
	var valid: Dictionary = _add_enemy(context, 900.0, 4, 5, true, hero.global_position + Vector2(50.0, 0.0))
	(claimed["adapter"] as HeroCardEnemyAdapter).pause_movement(999_999, (claimed["follow"] as PathFollow2D).progress)
	for record: Dictionary in [claimed, dead, outside, valid]:
		coordinator.register_enemy(record["adapter"] as HeroCardEnemyAdapter)
	var incomplete_follow: PathFollow2D = PathFollow2D.new()
	(context["path"] as Path2D).add_child(incomplete_follow)
	incomplete_follow.progress = 900.0
	var incomplete: IncompleteEnemy = IncompleteEnemy.new()
	incomplete_follow.add_child(incomplete)
	incomplete.global_position = hero.global_position + Vector2(5.0, 0.0)
	var incomplete_adapter: HeroCardEnemyAdapter = HeroCardEnemyAdapter.new(incomplete, incomplete_follow, 0)
	_assert_result("Incomplete enemy contract is rejected at registration", not coordinator.register_enemy(incomplete_adapter))
	coordinator.try_acquire_target()
	coordinator.tick(0.0)
	_assert_result("Claimed dead incomplete and out-of-radius enemies are filtered", coordinator.get_engaged_enemy() == valid["adapter"])
	await _destroy_context(context)


func _validate_selection_after_death_and_waiting() -> void:
	var context: Dictionary = _create_direct_hero_context(900.0)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var hero: HeroCardGrayboxActor = context["hero"] as HeroCardGrayboxActor
	var first: Dictionary = _add_enemy(context, 900.0, 1, 1, true, hero.global_position + Vector2(24.0, 0.0))
	var second: Dictionary = _add_enemy(context, 920.0, 2, 5, true, hero.global_position + Vector2(44.0, 0.0))
	coordinator.register_enemy(first["adapter"] as HeroCardEnemyAdapter)
	coordinator.register_enemy(second["adapter"] as HeroCardEnemyAdapter)
	coordinator.try_acquire_target()
	var first_adapter: HeroCardEnemyAdapter = first["adapter"] as HeroCardEnemyAdapter
	(first["enemy"] as ValidationEnemy).take_damage(1)
	coordinator.tick(0.0)
	_assert_result("Dead bound target is released and nearest legal target is selected", coordinator.get_engaged_enemy() == second["adapter"] and not first_adapter.is_movement_paused())
	(second["enemy"] as ValidationEnemy).take_damage(99)
	coordinator.tick(0.0)
	_assert_result("No legal candidate leaves coordinator unbound and waiting", coordinator.get_engaged_enemy() == null)
	var later: Dictionary = _add_enemy(context, 940.0, 3, 5, true, hero.global_position + Vector2(35.0, 0.0))
	coordinator.register_enemy(later["adapter"] as HeroCardEnemyAdapter)
	coordinator.tick(0.0)
	_assert_result("A later in-range enemy can establish a new engagement", coordinator.get_engaged_enemy() == later["adapter"])
	await _destroy_context(context)


func _validate_engaged_lifecycle_and_combat() -> void:
	await _validate_single_pause_and_combat_cooldowns()
	await _validate_unregister_cleanup()
	await _validate_enemy_tree_exit_cleanup()
	await _validate_hero_tree_exit_cleanup()
	await _validate_manager_external_hero_exit_cleanup()


func _validate_single_pause_and_combat_cooldowns() -> void:
	var context: Dictionary = _create_direct_hero_context(900.0)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var hero: HeroCardGrayboxActor = context["hero"] as HeroCardGrayboxActor
	var bound: Dictionary = _add_enemy(context, 900.0, 1, 6)
	var moving: Dictionary = _add_enemy(context, 950.0, 2, 6)
	coordinator.register_enemy(bound["adapter"] as HeroCardEnemyAdapter)
	coordinator.register_enemy(moving["adapter"] as HeroCardEnemyAdapter)
	coordinator.try_acquire_target()
	var bound_adapter: HeroCardEnemyAdapter = bound["adapter"] as HeroCardEnemyAdapter
	var moving_adapter: HeroCardEnemyAdapter = moving["adapter"] as HeroCardEnemyAdapter
	var moving_start: float = moving_adapter.get_path_progress()
	var bound_enemy: ValidationEnemy = bound["enemy"] as ValidationEnemy
	var moving_enemy: ValidationEnemy = moving["enemy"] as ValidationEnemy
	var hero_hp_before: int = hero.get_hp()
	var bound_hp_before: int = bound_enemy.hit_points
	var moving_hp_before: int = moving_enemy.hit_points
	var hero_attack_events: Array[Dictionary] = []
	hero.attack_performed.connect(func(target: Node2D, damage: int) -> void:
		hero_attack_events.append({"target": target, "damage": damage})
	)
	coordinator.tick(0.0)
	var held_progress: float = bound_adapter.get_path_progress()
	(bound["follow"] as PathFollow2D).progress += 30.0
	(moving["follow"] as PathFollow2D).progress += 10.0
	coordinator.tick(0.0)
	_assert_result("Only bound enemy progress is forcibly held", absf(bound_adapter.get_path_progress() - held_progress) <= 0.01 and absf(moving_adapter.get_path_progress() - moving_start - 10.0) <= 0.01)
	_assert_result("One hero and one interception slot are active", coordinator.get_engaged_enemy() == bound_adapter and not moving_adapter.is_movement_paused())
	_assert_result("Hero first attack is immediately authorized only for the bound target", hero_attack_events.size() == 1 and hero_attack_events[0].get("target", null) == bound_enemy and int(hero_attack_events[0].get("damage", 0)) == HERO_PROFILE.attack_profile.damage and bound_enemy.hit_points == bound_hp_before and moving_enemy.hit_points == moving_hp_before, "attack_events=%d target_bound=%s damage=%d hp_bound=%d hp_moving=%d" % [hero_attack_events.size(), str(hero_attack_events[0].get("target", null) == bound_enemy) if not hero_attack_events.is_empty() else "false", int(hero_attack_events[0].get("damage", 0)) if not hero_attack_events.is_empty() else 0, bound_enemy.hit_points, moving_enemy.hit_points])
	_assert_result("Enemy first strike is delayed by its 1.0 second cooldown", hero.get_hp() == hero_hp_before and bound_enemy.attack_count == 0)
	coordinator.tick(0.79)
	_assert_result("Hero cooldown blocks a second attack authorization at 0.79 seconds", hero_attack_events.size() == 1 and bound_enemy.hit_points == bound_hp_before)
	coordinator.tick(0.011)
	_assert_result("Hero authorizes a second bound-target attack when elapsed time crosses 0.80 seconds", hero_attack_events.size() == 2 and hero_attack_events[1].get("target", null) == bound_enemy and int(hero_attack_events[1].get("damage", 0)) == HERO_PROFILE.attack_profile.damage and bound_enemy.hit_points == bound_hp_before, "elapsed=0.801s events=%d" % hero_attack_events.size())
	coordinator.tick(0.199)
	_assert_result("Enemy attacks once at cumulative 1.00 seconds", hero.get_hp() == hero_hp_before - ENGAGED_ENEMY_PROFILE.get_effective_engaged_attack_damage() and bound_enemy.attack_count == 1)
	_assert_result("Observable HP and damage remain Resource-driven", hero.get_max_hp() == 6 and HERO_PROFILE.attack_profile.damage == 1 and ENGAGED_ENEMY_PROFILE.get_effective_engaged_attack_damage() == 1)
	bound_enemy.take_damage(99)
	coordinator.tick(0.0)
	_assert_result("Old dead target resumes and receives no later attack after switch", not bound_adapter.is_movement_paused() and coordinator.get_engaged_enemy() == moving_adapter)
	await _destroy_context(context)


func _validate_unregister_cleanup() -> void:
	var context: Dictionary = _create_direct_hero_context(700.0)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var record: Dictionary = _add_enemy(context, 700.0, 1, 5)
	var adapter: HeroCardEnemyAdapter = record["adapter"] as HeroCardEnemyAdapter
	coordinator.register_enemy(adapter)
	coordinator.try_acquire_target()
	coordinator.unregister_enemy(adapter)
	_assert_result("enemy unregister clears binding and resumes surviving enemy", coordinator.get_engaged_enemy() == null and not adapter.is_movement_paused() and coordinator.get_registered_enemy_count() == 0)
	await _destroy_context(context)


func _validate_enemy_tree_exit_cleanup() -> void:
	var context: Dictionary = _create_direct_hero_context(700.0)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var record: Dictionary = _add_enemy(context, 700.0, 1, 5)
	var adapter: HeroCardEnemyAdapter = record["adapter"] as HeroCardEnemyAdapter
	coordinator.register_enemy(adapter)
	coordinator.try_acquire_target()
	(record["enemy"] as ValidationEnemy).queue_free()
	await get_tree().process_frame
	_assert_result("enemy tree exit clears coordinator binding and registration", coordinator.get_engaged_enemy() == null and coordinator.get_registered_enemy_count() == 0)
	await _destroy_context(context)


func _validate_hero_tree_exit_cleanup() -> void:
	var context: Dictionary = _create_direct_hero_context(700.0)
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var record: Dictionary = _add_enemy(context, 700.0, 1, 5)
	var adapter: HeroCardEnemyAdapter = record["adapter"] as HeroCardEnemyAdapter
	coordinator.register_enemy(adapter)
	coordinator.try_acquire_target()
	(context["hero"] as HeroCardGrayboxActor).queue_free()
	await get_tree().process_frame
	_assert_result("hero tree exit clears coordinator hero reference and resumes surviving enemy", coordinator.get_engaged_enemy() == null and coordinator.get("_hero") == null and not adapter.is_movement_paused())
	await _destroy_context(context)


func _validate_manager_external_hero_exit_cleanup() -> void:
	var context: Dictionary = _create_context()
	var path: Path2D = context["path"] as Path2D
	var manager: HeroCardManager = context["manager"] as HeroCardManager
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var validator: HeroCardPlacementValidator = context["validator"] as HeroCardPlacementValidator
	var progress: float = 700.0
	var record: Dictionary = _add_enemy(context, progress, 1, 5)
	var adapter: HeroCardEnemyAdapter = record["adapter"] as HeroCardEnemyAdapter
	coordinator.register_enemy(adapter)
	var placement: HeroCardPlacementResult = validator.validate_world_position(path.to_global(path.curve.sample_baked(progress)))
	manager.begin_deploy()
	manager.confirm_deploy(placement)
	var hero: HeroCardGrayboxActor = manager.get_hero()
	hero.queue_free()
	await get_tree().process_frame
	_assert_result("External hero tree exit releases the engaged enemy", coordinator.get_engaged_enemy() == null and not adapter.is_movement_paused())
	_assert_result(
		"External hero tree exit clears manager reference and stale DEPLOYED state",
		manager.get("_hero") == null and manager.get_hero() == null and manager.get_state() != HeroCardManager.State.DEPLOYED,
		"state=%s raw_reference=%s" % [manager.get_state_name(), str(manager.get("_hero"))]
	)
	await _destroy_context(context)


func _validate_cooldown_and_redeploy() -> void:
	var context: Dictionary = _create_context()
	var path: Path2D = context["path"] as Path2D
	var manager: HeroCardManager = context["manager"] as HeroCardManager
	var validator: HeroCardPlacementValidator = context["validator"] as HeroCardPlacementValidator
	var first_result: HeroCardPlacementResult = validator.validate_world_position(path.to_global(path.curve.sample_baked(500.0)))
	manager.begin_deploy()
	manager.confirm_deploy(first_result)
	var hero: HeroCardGrayboxActor = manager.get_hero()
	hero.take_damage(HERO_PROFILE.hero_max_hp)
	_assert_result("Hero death enters COOLDOWN and removes active hero", manager.get_state() == HeroCardManager.State.COOLDOWN and manager.get_active_hero_count() == 0)
	_assert_result("begin_deploy is rejected during cooldown", not manager.begin_deploy())
	manager.cooldown_tick(9.99)
	_assert_result("9.99 seconds remains in COOLDOWN", manager.get_state() == HeroCardManager.State.COOLDOWN and not manager.begin_deploy() and manager.get_cooldown_remaining() > 0.0)
	manager.cooldown_tick(0.01)
	_assert_result("10.00 seconds returns manager to READY", manager.get_state() == HeroCardManager.State.READY and manager.get_cooldown_remaining() <= 0.001)
	var second_result: HeroCardPlacementResult = validator.validate_world_position(path.to_global(path.curve.sample_baked(1600.0)))
	var redeployed: bool = manager.begin_deploy() and manager.confirm_deploy(second_result)
	_assert_result("Redeploy is free and still creates exactly one hero", redeployed and manager.get_current_deploy_cost() == 0 and manager.get_active_hero_count() == 1)
	_assert_result("Redeployed hero still cannot be actively withdrawn", not manager.can_withdraw_deployed_hero())
	await _destroy_context(context)


func _create_context() -> Dictionary:
	var container: Node2D = Node2D.new()
	add_child(container)
	var manifest: Dictionary = GEOMETRY.load_manifest()
	var path: Path2D = Path2D.new()
	path.curve = GEOMETRY.build_curve(manifest)
	container.add_child(path)
	var validator: HeroCardPlacementValidator = HeroCardPlacementValidator.new(path, GEOMETRY.ROAD_CORE_WIDTH)
	var coordinator: EngagementCoordinator = EngagementCoordinator.new()
	container.add_child(coordinator)
	var manager: HeroCardManager = HeroCardManager.new()
	container.add_child(manager)
	manager.configure(HERO_PROFILE, HERO_SCENE, validator, coordinator, container)
	return {
		"container": container,
		"path": path,
		"validator": validator,
		"coordinator": coordinator,
		"manager": manager,
	}


func _create_direct_hero_context(progress: float) -> Dictionary:
	var context: Dictionary = _create_context()
	var path: Path2D = context["path"] as Path2D
	var coordinator: EngagementCoordinator = context["coordinator"] as EngagementCoordinator
	var hero: HeroCardGrayboxActor = HERO_SCENE.instantiate() as HeroCardGrayboxActor
	(context["container"] as Node2D).add_child(hero)
	hero.global_position = path.to_global(path.curve.sample_baked(progress))
	hero.initialize(HERO_PROFILE)
	coordinator.configure(HERO_PROFILE)
	coordinator.set_deployed_hero(hero, hero.global_position, progress)
	context["hero"] = hero
	return context


func _add_enemy(
	context: Dictionary,
	progress: float,
	spawn_order: int,
	hit_points: int,
	use_world_override: bool = false,
	world_override: Vector2 = Vector2.ZERO
) -> Dictionary:
	var path: Path2D = context["path"] as Path2D
	var follow: PathFollow2D = PathFollow2D.new()
	follow.rotates = false
	path.add_child(follow)
	follow.progress = progress
	var enemy: ValidationEnemy = ValidationEnemy.new()
	enemy.hit_points = hit_points
	enemy.maximum_hit_points = maxi(hit_points, 5)
	enemy.display_id = "E%d" % spawn_order
	follow.add_child(enemy)
	if use_world_override:
		enemy.global_position = world_override
	var adapter: HeroCardEnemyAdapter = HeroCardEnemyAdapter.new(enemy, follow, spawn_order)
	return {"follow": follow, "enemy": enemy, "adapter": adapter}


func _destroy_context(context: Dictionary) -> void:
	var container: Node = context.get("container", null) as Node
	if container != null and is_instance_valid(container):
		container.queue_free()
	await get_tree().process_frame


func _first_standard_turn_mid_progress(manifest: Dictionary, curve: Curve2D) -> float:
	for raw_instance: Variant in manifest.get("assembly_instances", []) as Array:
		var instance: Dictionary = raw_instance as Dictionary
		if String(instance.get("kind", "")) != "turn" or not String(instance.get("module_id", "")).contains("r104"):
			continue
		var start: Vector2 = GEOMETRY.vector_from_array(instance.get("start_socket_world_px", []) as Array)
		var end: Vector2 = GEOMETRY.vector_from_array(instance.get("end_socket_world_px", []) as Array)
		var pivot: Vector2 = GEOMETRY.vector_from_array(instance.get("pivot_world_px", []) as Array)
		var start_angle: float = (start - pivot).angle()
		var signed_angle: float = wrapf((end - pivot).angle() - start_angle, -PI, PI)
		var midpoint: Vector2 = pivot + Vector2.from_angle(start_angle + signed_angle * 0.5) * start.distance_to(pivot)
		return curve.get_closest_offset(midpoint)
	return curve.get_baked_length() * 0.25


func _export_real_viewports() -> void:
	for size: Vector2i in [SIZE_1536, SIZE_960]:
		var scale_value: float = float(size.x) / 1920.0
		for scenario: String in SCREENSHOT_SCENARIOS:
			var image: Image = await _capture_scenario_viewport(size, scale_value, scenario)
			var filename: String = "ch01_hero_card_mechanism_%s_%dx%d.png" % [scenario, size.x, size.y]
			_assert_result("Real viewport captures %s %dx%d" % [scenario, size.x, size.y], not image.is_empty() and image.get_size() == size)
			if not image.is_empty():
				_assert_result("Real viewport saves %s" % filename, image.save_png(_output_dir.path_join(filename)) == OK, filename)


func _capture_scenario_viewport(size: Vector2i, runtime_scale: float, scenario: String) -> Image:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var runtime: Ch01SceneRuntimeR4 = RUNTIME_SCENE.instantiate() as Ch01SceneRuntimeR4
	viewport.add_child(runtime)
	runtime.set_runtime_scale(runtime_scale)
	var manifest: Dictionary = GEOMETRY.load_manifest()
	var curve: Curve2D = GEOMETRY.build_curve(manifest)
	var overlay: MechanismOverlay = MechanismOverlay.new()
	overlay.curve = curve
	overlay.scenario = scenario
	overlay.z_index = 90
	runtime.add_child(overlay)
	_configure_visual_scenario(runtime, overlay, curve, scenario)
	var banner: ValidationBanner = ValidationBanner.new()
	viewport.add_child(banner)
	await get_tree().process_frame
	banner.configure(_scenario_title(scenario), size)
	await get_tree().process_frame
	await get_tree().process_frame
	var texture: Texture2D = viewport.get_texture()
	var image: Image = texture.get_image() if texture != null else Image.new()
	viewport.queue_free()
	return image


func _configure_visual_scenario(runtime: Node2D, overlay: MechanismOverlay, curve: Curve2D, scenario: String) -> void:
	match scenario:
		"placement_boundary":
			var anchor: Vector2 = curve.sample_baked(180.0)
			overlay.markers = [
				{"position": anchor, "color": Color("#66f0a6"), "radius": 10.0},
				{"position": anchor + Vector2(0, 52), "color": Color("#66f0a6"), "radius": 13.0},
				{"position": anchor + Vector2(0, 52.1), "color": Color("#ff5b67"), "radius": 18.0},
				{"position": curve.sample_baked(0.0), "color": Color("#78d9ff"), "radius": 14.0},
				{"position": curve.sample_baked(curve.get_baked_length()), "color": Color("#efb5ff"), "radius": 14.0},
			]
			overlay.detail_lines = PackedStringArray([
				"CENTER ALLOWED / 中心允许",
				"52px ALLOWED / 52像素允许",
				"52.1px REJECT / 52.1像素拒绝",
				"ENTRY + GOAL ALLOWED / 入口与终点允许",
				"No Tower Validator / 不调用塔放置验证器",
			])
		"mid_incoming_gap":
			_add_visual_hero(runtime, curve.sample_baked(300.0), null)
			_add_visual_enemy(runtime, curve.sample_baked(246.0), "BOUND / 已绑定", true, 5)
			overlay.markers = _gap_markers(curve, 300.0, 246.0, "INCOMING / 来路方向")
			overlay.detail_lines = PackedStringArray(["Progress gap 54px / 进度间距54像素", "Enemy paused / 仅绑定敌人暂停"])
		"entry_goal_fallback":
			_add_visual_hero(runtime, curve.sample_baked(0.0), null)
			_add_visual_enemy(runtime, curve.sample_baked(54.0), "BOUND / 已绑定", true, 5)
			overlay.markers = _gap_markers(curve, 0.0, 54.0, "GOAL FALLBACK / 朝主城回退")
			overlay.detail_lines = PackedStringArray(["Entry progress 0 / 入口进度0", "Fallback stop 54px / 向前停靠54像素"])
		"multi_enemy_pause":
			var hero_position: Vector2 = curve.sample_baked(1200.0)
			var bound_enemy: ValidationEnemy = _add_visual_enemy(runtime, curve.sample_baked(1146.0), "PAUSED / 已暂停", true, 4)
			_add_visual_enemy(runtime, curve.sample_baked(1270.0), "MOVING / 继续移动", false, 5)
			_add_visual_enemy(runtime, curve.sample_baked(1320.0), "MOVING / 继续移动", false, 5)
			_add_visual_hero(runtime, hero_position, bound_enemy)
			overlay.detail_lines = PackedStringArray(["1 bound target / 1个绑定目标", "Other enemies continue / 其他敌人继续"])
		"mutual_combat_hp":
			var target: ValidationEnemy = _add_visual_enemy(runtime, curve.sample_baked(1446.0), "HP 4/6", true, 4)
			var hero: HeroCardGrayboxActor = _add_visual_hero(runtime, curve.sample_baked(1500.0), target)
			hero.take_damage(1)
			overlay.detail_lines = PackedStringArray(["Hero HP 5/6 / 英雄生命5/6", "Enemy HP 4/6 / 敌人生命4/6", "Mutual attack / 双方互攻"])
		"hero_cooldown":
			overlay.markers = [{"position": curve.sample_baked(1700.0), "color": Color("#8f93a8"), "radius": 40.0, "label": "HERO DEAD / 英雄死亡"}]
			overlay.detail_lines = PackedStringArray(["COOLDOWN 10.00s / 冷却10.00秒", "begin_deploy blocked / 禁止重新部署", "No active hero / 场上无英雄"])
		"redeployed":
			_add_visual_hero(runtime, curve.sample_baked(2200.0), null)
			overlay.markers = [{"position": curve.sample_baked(2200.0), "color": Color("#66f0a6"), "radius": 36.0, "label": "REDEPLOYED FREE / 免费重新部署"}]
			overlay.detail_lines = PackedStringArray(["READY -> DEPLOYED / 就绪到已部署", "Cost 0 / 费用0", "Active hero 1/1 / 场上英雄1/1"])
	overlay.queue_redraw()


func _add_visual_hero(runtime: Node2D, position_value: Vector2, target: Node2D) -> HeroCardGrayboxActor:
	var hero: HeroCardGrayboxActor = HERO_SCENE.instantiate() as HeroCardGrayboxActor
	runtime.add_child(hero)
	hero.position = position_value
	hero.z_index = 80
	hero.initialize(HERO_PROFILE)
	if target != null:
		hero.set_bound_target(target)
	return hero


func _add_visual_enemy(runtime: Node2D, position_value: Vector2, label: String, bound: bool, hp: int) -> ValidationEnemy:
	var enemy: ValidationEnemy = ValidationEnemy.new()
	runtime.add_child(enemy)
	enemy.position = position_value
	enemy.z_index = 80
	enemy.hit_points = hp
	enemy.maximum_hit_points = 6
	enemy.display_id = label
	enemy.bound_visual = bound
	enemy.queue_redraw()
	return enemy


func _gap_markers(curve: Curve2D, hero_progress: float, enemy_progress: float, _label: String) -> Array[Dictionary]:
	return [
		{"position": curve.sample_baked(hero_progress), "color": Color("#67e0ff"), "radius": 34.0},
		{"position": curve.sample_baked(enemy_progress), "color": Color("#ff5ca8"), "radius": 28.0},
	]


func _scenario_title(scenario: String) -> String:
	var labels: Dictionary = {
		"placement_boundary": "PLACEMENT BOUNDARY / 部署边界",
		"mid_incoming_gap": "MID INCOMING GAP / 中段来路停距",
		"entry_goal_fallback": "ENTRY GOAL FALLBACK / 入口朝主城停距",
		"multi_enemy_pause": "ONE PAUSED, OTHERS MOVE / 单目标暂停、其他继续",
		"mutual_combat_hp": "MUTUAL COMBAT + HP / 双方互攻与生命",
		"hero_cooldown": "HERO DEATH + COOLDOWN / 英雄死亡与冷却",
		"redeployed": "COOLDOWN ENDED + REDEPLOY / 冷却结束重新部署",
	}
	return String(labels.get(scenario, scenario))


func _implementation_hashes() -> Dictionary:
	var hashes: Dictionary = {}
	for path: String in IMPLEMENTATION_FILES:
		hashes[path] = FileAccess.get_sha256(path)
	return hashes


func _source_without_comments(path: String) -> String:
	var result: PackedStringArray = []
	for line: String in FileAccess.get_file_as_string(path).split("\n"):
		result.append(line.get_slice("#", 0))
	return "\n".join(result)


func _assert_result(label: String, passed: bool, evidence: String = "") -> void:
	_results.append({"label": label, "passed": passed, "evidence": evidence})
	print("%s independent validation: %s%s" % ["PASS" if passed else "FAIL", label, " | " + evidence if not evidence.is_empty() else ""])


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			return false
	return true


func _print_summary() -> void:
	var failures: int = 0
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			failures += 1
	print("CH01_HERO_CARD_MECHANISM_INDEPENDENT_VALIDATION tests=%d pass=%d fail=%d" % [_results.size(), _results.size() - failures, failures])
	for record: Dictionary in _distance_records:
		print("HERO_CARD_GAP case=%s direction=%s hero_progress=%.3f enemy_progress=%.3f progress_gap=%.3f world_distance=%.3f" % [record.get("case", ""), record.get("direction", ""), record.get("hero_progress", 0.0), record.get("enemy_progress", 0.0), record.get("progress_gap", 0.0), record.get("world_distance", 0.0)])


func _write_review() -> void:
	var lines: PackedStringArray = PackedStringArray([
		"# Ch01 Hero Card P0 Mechanism Independent Validation",
		"",
		"- NON-FINAL GRAYBOX / 非正式灰盒",
		"- This is independent mechanism validation, not Demo integration or formal balance approval.",
		"- 本记录是独立机制验证，不代表 Demo 接入、正式平衡或正式美术通过。",
		"- Renderer evidence: real Godot Compatibility SubViewport captures.",
		"",
		"## Distance evidence / 停距证据",
	])
	for record: Dictionary in _distance_records:
		lines.append("- `%s`: direction=`%s`, hero_progress=`%.3f`, enemy_progress=`%.3f`, progress_gap=`%.3fpx`, world_distance=`%.3fpx`." % [record.get("case", ""), record.get("direction", ""), record.get("hero_progress", 0.0), record.get("enemy_progress", 0.0), record.get("progress_gap", 0.0), record.get("world_distance", 0.0)])
	lines.append("")
	lines.append("## Test results / 测试结果")
	for result: Dictionary in _results:
		lines.append("- [%s] %s%s" % ["x" if bool(result.get("passed", false)) else " ", result.get("label", ""), " — " + String(result.get("evidence", "")) if not String(result.get("evidence", "")).is_empty() else ""])
	lines.append("")
	lines.append("## Limits / 未覆盖")
	lines.append("- Does not connect the hero-card mechanism to the formal Demo or HUD.")
	lines.append("- Does not validate formal Macrophage Shooter art, balance, skills, navigation, or economy tradeoffs.")
	lines.append("- Visual captures are graybox runtime evidence only.")
	var file: FileAccess = FileAccess.open(_output_dir.path_join("ch01_hero_card_p0_mechanism_verify_01_review.md"), FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(lines) + "\n")

