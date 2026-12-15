extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-demo-herocard-bridge-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const GEOMETRY: GDScript = preload("res://ch01_r4_path_geometry.gd")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const ANTIBODY_NODE_PROFILE: Resource = preload("res://antibody_emission_node_lv1_profile.tres")

const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const ENEMY_SPEED: float = 140.0
const EPSILON: float = 0.05
const HERO_PROGRESS: float = 1900.0
const BOUND_ENEMY_PROGRESS: float = HERO_PROGRESS + 50.0
const MOVING_A_PROGRESS: float = HERO_PROGRESS + 170.0
const MOVING_B_PROGRESS: float = HERO_PROGRESS - 190.0
const IMPLEMENTATION_PATHS: PackedStringArray = [
	"res://hero_card_demo_controller.gd",
	"res://ch01_demo_scene.gd",
	"res://ch01_demo_scene.tscn",
]

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _metrics: Dictionary = {}
var _implementation_hashes_before: Dictionary = {}
var _implementation_hashes_after: Dictionary = {}


class EvidenceBanner:
	extends CanvasLayer

	var _panel: PanelContainer
	var _label: Label
	var exclusion_rect: Rect2 = Rect2()

	func _ready() -> void:
		layer = 120
		_panel = PanelContainer.new()
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(0.018, 0.035, 0.05, 0.9)
		style.border_color = Color(0.25, 0.92, 0.96, 0.95)
		style.set_border_width_all(2)
		_panel.add_theme_stylebox_override("panel", style)
		add_child(_panel)
		_label = Label.new()
		_label.add_theme_font_size_override("font_size", 17)
		_label.add_theme_color_override("font_color", Color.WHITE)
		_label.add_theme_color_override("font_shadow_color", Color.BLACK)
		_label.add_theme_constant_override("shadow_offset_x", 2)
		_label.add_theme_constant_override("shadow_offset_y", 2)
		_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		_panel.add_child(_label)

	func configure(viewport_size: Vector2i, title: String, details: String) -> void:
		var large_view: bool = viewport_size.x >= 1200
		var width: float = 600.0 if large_view else 426.0
		_label.add_theme_font_size_override("font_size", 17 if large_view else 13)
		_panel.position = Vector2(float(viewport_size.x) - width - 14.0, 14.0)
		_panel.custom_minimum_size = Vector2(width, 144.0 if large_view else 104.0)
		exclusion_rect = Rect2(_panel.position, _panel.custom_minimum_size)
		_label.text = "NON-FINAL GRAYBOX / 非正式灰盒\n%s\n%s" % [title, details]


class ScreenEvidenceOverlay:
	extends CanvasLayer

	const MARGIN: float = 10.0
	const HUD_EXCLUSION_1536: Rect2 = Rect2(10.0, 10.0, 300.0, 220.0)
	const HUD_EXCLUSION_960: Rect2 = Rect2(10.0, 10.0, 300.0, 220.0)

	var _draw_layer: Node2D
	var _labels: Array[Label] = []

	func _ready() -> void:
		layer = 115
		_draw_layer = Node2D.new()
		add_child(_draw_layer)

	func configure(viewport: SubViewport, demo: Node2D, world_overlay: WorldEvidenceOverlay, banner_rect: Rect2) -> void:
		for label: Label in _labels:
			label.queue_free()
		_labels.clear()
		for child: Node in _draw_layer.get_children():
			child.queue_free()
		var viewport_size: Vector2 = viewport.get_visible_rect().size
		var entries: Array[Dictionary] = _entries_from_world_overlay(world_overlay)
		var occupied: Array[Rect2] = [banner_rect, HUD_EXCLUSION_1536 if viewport_size.x >= 1200.0 else HUD_EXCLUSION_960]
		var canvas_transform: Transform2D = demo.get_global_transform_with_canvas()
		for entry: Dictionary in entries:
			var screen_position: Vector2 = canvas_transform * (entry["world"] as Vector2)
			var label: Label = _make_label(str(entry["text"]), entry["color"] as Color, viewport_size.x >= 1200.0)
			add_child(label)
			_labels.append(label)
			var label_rect: Rect2 = _choose_label_rect(screen_position, label.size, viewport_size, occupied)
			label.position = label_rect.position
			occupied.append(label_rect)
			_draw_connector(screen_position, label_rect, entry["color"] as Color)

	func _entries_from_world_overlay(world_overlay: WorldEvidenceOverlay) -> Array[Dictionary]:
		var entries: Array[Dictionary] = [
			{"world": world_overlay.hero_position, "text": "Hero / 英雄", "color": Color(0.15, 0.95, 1.0, 0.96)},
		]
		if world_overlay.bound_position != Vector2.INF:
			entries.append({"world": world_overlay.bound_position, "text": "Engaged / 已交战", "color": Color(1.0, 0.24, 0.32, 0.96)})
		if world_overlay.moving_positions.size() > 0:
			entries.append({"world": world_overlay.moving_positions[0], "text": "Moving A / 移动敌人A", "color": Color(1.0, 0.86, 0.22, 0.96)})
		if world_overlay.moving_positions.size() > 1:
			entries.append({"world": world_overlay.moving_positions[1], "text": "Moving B / 移动敌人B", "color": Color(1.0, 0.86, 0.22, 0.96)})
		if world_overlay.tower_position != Vector2.INF:
			entries.append({"world": world_overlay.tower_position, "text": "Tower / 防御塔", "color": Color(0.3, 1.0, 0.55, 0.96)})
		return entries

	func _make_label(text_value: String, color: Color, large_view: bool) -> Label:
		var label: Label = Label.new()
		var font_size: int = 16 if large_view else 12
		label.text = text_value
		label.custom_minimum_size = Vector2(208.0 if large_view else 176.0, 28.0)
		label.add_theme_font_size_override("font_size", font_size)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_constant_override("outline_size", 2)
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(0.02, 0.03, 0.05, 0.9)
		style.border_color = color
		style.set_border_width_all(2)
		style.content_margin_left = 7.0
		style.content_margin_right = 7.0
		style.content_margin_top = 3.0
		style.content_margin_bottom = 3.0
		label.add_theme_stylebox_override("normal", style)
		return label

	func _choose_label_rect(origin: Vector2, label_size: Vector2, viewport_size: Vector2, occupied: Array[Rect2]) -> Rect2:
		var preferred_size: Vector2 = Vector2(maxf(label_size.x, 176.0), maxf(label_size.y, 28.0))
		var offsets: Array[Vector2] = [
			Vector2(20.0, -preferred_size.y - 16.0), Vector2(20.0, 16.0),
			Vector2(-preferred_size.x - 20.0, -preferred_size.y - 16.0), Vector2(-preferred_size.x - 20.0, 16.0),
			Vector2(20.0, -preferred_size.y * 0.5), Vector2(-preferred_size.x - 20.0, -preferred_size.y * 0.5),
		]
		for offset: Vector2 in offsets:
			var candidate: Rect2 = Rect2(origin + offset, preferred_size)
			candidate.position = candidate.position.clamp(Vector2(MARGIN, MARGIN), viewport_size - candidate.size - Vector2(MARGIN, MARGIN))
			if not _intersects_any(candidate, occupied):
				return candidate
		var fallback: Rect2 = Rect2(origin + offsets[0], preferred_size)
		fallback.position = fallback.position.clamp(Vector2(MARGIN, MARGIN), viewport_size - fallback.size - Vector2(MARGIN, MARGIN))
		return fallback

	func _intersects_any(candidate: Rect2, occupied: Array[Rect2]) -> bool:
		for reserved: Rect2 in occupied:
			if candidate.intersects(reserved.grow(6.0)):
				return true
		return false

	func _draw_connector(origin: Vector2, label_rect: Rect2, color: Color) -> void:
		var connector: Line2D = Line2D.new()
		connector.points = PackedVector2Array([origin, label_rect.get_center()])
		connector.width = 2.0
		connector.default_color = color
		_draw_layer.add_child(connector)


class WorldEvidenceOverlay:
	extends Node2D

	var hero_position: Vector2 = Vector2.INF
	var bound_position: Vector2 = Vector2.INF
	var moving_positions: Array[Vector2] = []
	var tower_position: Vector2 = Vector2.INF
	var show_engagement: bool = false

	func configure(hero: Vector2, bound: Vector2, moving: Array[Vector2], tower: Vector2) -> void:
		hero_position = hero
		bound_position = bound
		moving_positions = moving
		tower_position = tower
		show_engagement = true
		queue_redraw()

	func configure_end_state(hero: Vector2, tower: Vector2) -> void:
		hero_position = hero
		bound_position = Vector2.INF
		moving_positions = []
		tower_position = tower
		show_engagement = true
		queue_redraw()

	func clear_markers() -> void:
		show_engagement = false
		queue_redraw()

	func _draw() -> void:
		if not show_engagement:
			return
		draw_arc(hero_position, HERO_PROFILE.interception_radius_px, 0.0, TAU, 72, Color(0.15, 0.95, 1.0, 0.9), 3.0, true)
		draw_circle(hero_position, 8.0, Color(0.15, 0.95, 1.0, 0.95), true)
		if bound_position != Vector2.INF:
			draw_circle(bound_position, 12.0, Color(1.0, 0.24, 0.32, 0.35), true)
			draw_circle(bound_position, 12.0, Color(1.0, 0.24, 0.32, 0.95), false, 3.0, true)
			draw_line(hero_position, bound_position, Color(1.0, 0.42, 0.52, 0.92), 3.0, true)
		for moving_position: Vector2 in moving_positions:
			draw_circle(moving_position, 10.0, Color(1.0, 0.86, 0.22, 0.3), true)
			draw_circle(moving_position, 10.0, Color(1.0, 0.86, 0.22, 0.95), false, 3.0, true)
		if tower_position != Vector2.INF:
			draw_circle(tower_position, 15.0, Color(0.3, 1.0, 0.55, 0.25), true)
			draw_circle(tower_position, 15.0, Color(0.3, 1.0, 0.55, 0.95), false, 3.0, true)


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_implementation_hashes_before = _implementation_hashes()
	var configured: bool = _configure_output()
	if configured:
		_validate_static_contracts()
		await _validate_default_deploy_engagement_and_lifecycle()
		await _validate_end_battle(&"victory")
		await _validate_end_battle(&"defeat")
	_implementation_hashes_after = _implementation_hashes()
	_assert_result(
		"Tested implementation files remain byte-identical",
		_implementation_hashes_before == _implementation_hashes_after,
		"SHA-256 is captured independently before and after all runtime checks and viewport exports.",
		"before=%s after=%s" % [_implementation_hashes_before, _implementation_hashes_after],
		"This does not prove the implementation was unchanged before this validation process started.",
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
		push_error("Missing HeroCard bridge validation output parameter: %s" % OUTPUT_ARG_PREFIX)
		return false
	var error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	_assert_result(
		"Stable evidence directory is available",
		error == OK and DirAccess.dir_exists_absolute(_output_dir),
		"DirAccess independently creates and verifies the requested stable path.",
		"path=%s error=%s" % [_output_dir, error_string(error)],
		"Directory availability does not prove screenshot content.",
		"F"
	)
	return error == OK


func _validate_static_contracts() -> void:
	var manifest: Dictionary = GEOMETRY.load_manifest()
	var route: Dictionary = manifest.get("route", {}) as Dictionary
	var road: Dictionary = manifest.get("road", {}) as Dictionary
	var centerline: PackedVector2Array = GEOMETRY.build_centerline(manifest)
	var vertices: Array = route.get("vertices", []) as Array
	var route_valid: bool = (
		bool(route.get("ordered_path", false))
		and int(route.get("branches", -1)) == 0
		and int(route.get("intersections", -1)) == 0
		and int(route.get("readable_return_loops", -1)) == 2
		and _count_non_adjacent_intersections(centerline) == 0
		and _count_readable_return_loops(vertices) == 2
	)
	_assert_result(
		"R4 remains one ordered path with no intersections and two readable return loops",
		route_valid,
		"Manifest declarations are cross-checked with independent segment intersections and vertex return-loop patterns.",
		"segments=%d intersections=%d loops=%d" % [centerline.size() - 1, _count_non_adjacent_intersections(centerline), _count_readable_return_loops(vertices)],
		"This does not re-approve production_wip road art.",
		"F"
	)
	_assert_result(
		"R4 road contract remains core 104px border 16px visual 136px",
		is_equal_approx(float(road.get("core_width_px", 0.0)), 104.0)
		and is_equal_approx(float(road.get("border_each_side_px", 0.0)), 16.0)
		and is_equal_approx(float(road.get("visual_width_px", 0.0)), 136.0),
		"Project-contained geometry manifest values are compared with the locked task contract.",
		"core=%s border=%s visual=%s" % [road.get("core_width_px"), road.get("border_each_side_px"), road.get("visual_width_px")],
		"This does not prove visual road texture quality.",
		"F"
	)

	var controller_source: String = FileAccess.get_file_as_string("res://hero_card_demo_controller.gd")
	var demo_source: String = FileAccess.get_file_as_string("res://ch01_demo_scene.gd")
	var controller_forbidden: PackedStringArray = [
		"TowerPlacementValidator", "tower_placement_validator", "NavigationAgent2D", "authoritative_placement_mask",
	]
	var controller_hits: Array[String] = []
	for token: String in controller_forbidden:
		if controller_source.contains(token):
			controller_hits.append(token)
	_assert_result(
		"HeroCard bridge does not depend on TowerPlacementValidator or alternate pathing",
		controller_hits.is_empty(),
		"Independent source scan rejects tower placement, mask, and navigation dependencies in the bridge controller.",
		"hits=%s" % str(controller_hits),
		"Token scanning does not prove future dynamic dependencies cannot be introduced.",
		"F"
	)
	var sole_progress_source: bool = (
		demo_source.contains("profile.get_effective_move_speed_px_s()")
		and demo_source.contains("record[\"progress\"] = follow.progress")
		and demo_source.contains("hero_adapter.enforce_movement_pause()")
		and not demo_source.contains("float(record.get(\"progress\", 0.0)) +")
	)
	_assert_result(
		"Demo source uses PathFollow progress as the sole movement truth",
		sole_progress_source,
		"Independent source scan requires PathFollow advancement and one-way cache synchronization while rejecting the old record accumulator.",
		"profile_advance=%s cache_sync=%s" % [demo_source.contains("profile.get_effective_move_speed_px_s()"), demo_source.contains("record[\"progress\"] = follow.progress")],
		"Source structure alone does not prove pause and resume continuity; runtime samples below provide that evidence.",
		"F"
	)
	_assert_result(
		"P0 Hero Card values remain Resource-driven and unchanged",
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
		and is_equal_approx(HERO_PROFILE.get_effective_redeploy_cooldown_seconds(), 10.0),
		"The committed profile Resource is read independently from the Demo bridge.",
		"cost=0 radius=72 gap=54 hp=6 cooldown=10",
		"These production_wip values are not approved as final balance.",
		"F"
	)


func _validate_default_deploy_engagement_and_lifecycle() -> void:
	var context: Dictionary = await _create_demo_context(SIZE_1536)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var controller: Node = demo.get("_hero_card_controller") as Node
	var tower_manager: Node = demo.get("_tower_manager") as Node
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var binder: HeroCardShooterVisualBinder = controller.call("get_visual_binder") as HeroCardShooterVisualBinder
	_assert_result(
		"Demo starts READY without auto-deploying a Hero Card visual",
		StringName(controller.call("get_manager_state_name")) == &"ready" and not binder.has_active_visual(),
		"Manager state and the real visual binder scene-tree state are observed after Demo ready.",
		"state=%s visual=%s" % [controller.call("get_manager_state_name"), binder.has_active_visual()],
		"This does not validate a future player card slot or mouse flow.",
		"A"
	)

	var hero_anchor: Vector2 = path.curve.sample_baked(HERO_PROGRESS)
	var tangent: Vector2 = (path.curve.sample_baked(HERO_PROGRESS + 1.0) - path.curve.sample_baked(HERO_PROGRESS - 1.0)).normalized()
	var illegal_point: Vector2 = hero_anchor + Vector2(-tangent.y, tangent.x) * 53.0
	var legal: HeroCardPlacementResult = controller.call("validate_world_position", hero_anchor) as HeroCardPlacementResult
	var illegal: HeroCardPlacementResult = controller.call("validate_world_position", illegal_point) as HeroCardPlacementResult
	var independent_legal_distance: float = hero_anchor.distance_to(path.curve.get_closest_point(hero_anchor))
	var independent_illegal_distance: float = illegal_point.distance_to(path.curve.get_closest_point(illegal_point))
	_assert_result(
		"Centerline is legal and a 53px off-core request is rejected",
		legal.allowed and not illegal.allowed and independent_legal_distance <= 0.001 and independent_illegal_distance > 52.0,
		"Curve closest-point distance independently establishes the 52px core half-width expectation.",
		"legal_distance=%.3f illegal_distance=%.3f illegal_reason=%s" % [independent_legal_distance, independent_illegal_distance, illegal.reason],
		"This does not validate player cursor rendering.",
		"A"
	)
	var deployed: bool = bool(controller.call("begin_deploy")) and bool(controller.call("confirm_deploy", legal))
	var manager: HeroCardManager = controller.call("get_manager") as HeroCardManager
	var hero: HeroCardGrayboxActor = manager.get_hero()
	var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor()
	_assert_result(
		"One zero-cost Hero Card deploys and cannot be actively withdrawn",
		deployed and manager.get_active_hero_count() == 1 and manager.get_current_deploy_cost() == 0 and not manager.can_withdraw_deployed_hero(),
		"Active scene instance count, Resource-backed deploy cost, and the public withdrawal contract are observed.",
		"state=%s active=%d cost=%d withdraw=%s" % [manager.get_state_name(), manager.get_active_hero_count(), manager.get_current_deploy_cost(), manager.can_withdraw_deployed_hero()],
		"This does not implement or validate player HUD input.",
		"A"
	)
	_assert_result(
		"Shooter visual foot root remains on the ordered Path2D anchor",
		visual != null and visual.global_position.distance_to(hero_anchor) <= EPSILON and visual.get_body_sprite().to_global(visual.get_foot_anchor_px()).distance_to(hero_anchor) <= EPSILON,
		"The independently sampled curve anchor is compared with both visual root and manifest-defined foot anchor world position.",
		"root_error=%.4f foot_error=%.4f" % [visual.global_position.distance_to(hero_anchor), visual.get_body_sprite().to_global(visual.get_foot_anchor_px()).distance_to(hero_anchor)],
		"This does not approve final character scale or art.",
		"A"
	)

	var bound_record: Dictionary = _spawn_enemy_at_progress(demo, path, BOUND_ENEMY_PROGRESS)
	var moving_record: Dictionary = _spawn_enemy_at_progress(demo, path, MOVING_A_PROGRESS)
	var farther_record: Dictionary = _spawn_enemy_at_progress(demo, path, MOVING_B_PROGRESS)
	var bound_enemy: Node2D = bound_record["enemy"] as Node2D
	var moving_enemy: Node2D = moving_record["enemy"] as Node2D
	var farther_enemy: Node2D = farther_record["enemy"] as Node2D
	var bound_follow: PathFollow2D = bound_record["follow"] as PathFollow2D
	var moving_follow: PathFollow2D = moving_record["follow"] as PathFollow2D
	var farther_follow: PathFollow2D = farther_record["follow"] as PathFollow2D
	var hp_bound_before: int = int(bound_enemy.call("get_hp"))
	var hp_moving_before: int = int(moving_enemy.call("get_hp"))
	var hp_farther_before: int = int(farther_enemy.call("get_hp"))
	var projectile_impacts: Array[Dictionary] = []
	var projectile_aims: Array[Dictionary] = []
	var completed_attack_actions: int = 0
	binder.visual_projectile_aimed.connect(func(projectile: MacrophageShooterProjectilePreview, _muzzle: Vector2, _target_world: Vector2, _direction_error: float) -> void:
		projectile_aims.append({"projectile": projectile})
	)
	binder.visual_projectile_impacted.connect(func(target: Node2D, position_world: Vector2, damage: int) -> void:
		projectile_impacts.append({"target": target, "position": position_world, "damage": damage})
	)
	visual.action_completed.connect(func(action: StringName, _direction: StringName) -> void:
		if action == MacrophageShooterRuntimeActor.ACTION_ATTACK:
			completed_attack_actions += 1
	)
	var combat_visuals: WorldCombatVisuals = demo.get("_world_combat_visuals") as WorldCombatVisuals
	var projectiles_root: Node2D = combat_visuals.get_projectiles_root() if combat_visuals != null else null
	# The first controller tick acquires the target and may reposition it into the
	# dynamic visual stop gap. Wait for that authorized F02 attempt to finish, then
	# drive the next real cooldown tick against the settled bound target.
	controller.call("tick", 0.0)
	var settle_wait_frames: int = 0
	while completed_attack_actions < 1 and settle_wait_frames < 60:
		await _wait_frames(1)
		settle_wait_frames += 1
	controller.call("tick", HERO_PROFILE.attack_profile.attack_interval_seconds)
	var hp_after_attack_authorization: int = int(bound_enemy.call("get_hp"))
	var impact_wait_frames: int = 0
	while projectile_impacts.is_empty() and impact_wait_frames < 180:
		await _wait_frames(1)
		impact_wait_frames += 1
	await _wait_frames(1)
	demo.call("_update_enemy_movement", 0.0)
	var held_progress: float = bound_follow.progress
	var held_distance: float = hero_anchor.distance_to(bound_enemy.global_position)
	var bound_adapter: HeroCardEnemyAdapter = bound_record["hero_card_adapter"] as HeroCardEnemyAdapter
	var moving_adapter: HeroCardEnemyAdapter = moving_record["hero_card_adapter"] as HeroCardEnemyAdapter
	var farther_adapter: HeroCardEnemyAdapter = farther_record["hero_card_adapter"] as HeroCardEnemyAdapter
	_assert_result(
		"Nearest enemy inside 72px becomes the single ENGAGED target at a 54px stop gap",
		controller.call("get_engaged_enemy") == bound_enemy
		and bound_adapter.is_movement_paused()
		and not moving_adapter.is_movement_paused()
		and not farther_adapter.is_movement_paused()
		and absf(held_progress - (HERO_PROGRESS - HERO_PROFILE.engaged_stop_gap_px)) <= EPSILON
		and absf(held_distance - 54.0) <= 0.2,
		"Initial world distances independently rank enemies at 50px, 68px, and 60px; actual PathFollow and world positions are sampled after engagement.",
		"held_progress=%.3f expected=%.3f world_gap=%.3f paused=[%s,%s,%s]" % [held_progress, HERO_PROGRESS - HERO_PROFILE.engaged_stop_gap_px, held_distance, bound_adapter.is_movement_paused(), moving_adapter.is_movement_paused(), farther_adapter.is_movement_paused()],
		"This does not judge final interception game feel.",
		"B"
	)
	_assert_result(
		"Hero body-impact settles damage only on the bound target",
		hp_after_attack_authorization == hp_bound_before
		and projectile_aims.size() == 1
		and projectile_impacts.size() == 1
		and projectile_impacts[0].get("target", null) == bound_enemy
		and int(projectile_impacts[0].get("damage", 0)) == HERO_PROFILE.attack_profile.damage
		and int(bound_enemy.call("get_hp")) == hp_bound_before - HERO_PROFILE.attack_profile.damage
		and int(moving_enemy.call("get_hp")) == hp_moving_before
		and int(farther_enemy.call("get_hp")) == hp_farther_before
		and projectiles_root != null and projectiles_root.get_child_count() == 0,
		"The Binder body-impact event, live HP values, and the formal Projectiles root are observed after the F02-driven projectile lifecycle rather than after one coordinator tick.",
		"settle_frames=%d aims=%d impacts=%d target_bound=%s wait_frames=%d hp=%d->%d moving=%d farther=%d projectiles=%d" % [settle_wait_frames, projectile_aims.size(), projectile_impacts.size(), str(projectile_impacts[0].get("target", null) == bound_enemy) if not projectile_impacts.is_empty() else "false", impact_wait_frames, hp_bound_before, int(bound_enemy.call("get_hp")), int(moving_enemy.call("get_hp")), int(farther_enemy.call("get_hp")), projectiles_root.get_child_count() if projectiles_root != null else -1],
		"This does not approve final damage balance.",
		"C"
	)
	_metrics["hero_body_impact_wait_frames"] = impact_wait_frames
	_metrics["hero_body_impact_count"] = projectile_impacts.size()
	_assert_result(
		"Record progress is a synchronized cache of held PathFollow progress",
		absf(float(bound_record.get("progress", -1.0)) - bound_follow.progress) <= EPSILON,
		"The Dictionary cache and actual PathFollow node are read independently after pause enforcement.",
		"record=%.3f follow=%.3f" % [float(bound_record.get("progress", -1.0)), bound_follow.progress],
		"This single sample does not prove resume continuity; the timed samples below do.",
		"B"
	)

	var tower_position: Vector2 = hero_anchor + Vector2(0.0, -180.0)
	var tower: Node2D = tower_manager.call("create_tower", tower_position) as Node2D
	var overlay: WorldEvidenceOverlay = context["overlay"] as WorldEvidenceOverlay
	overlay.configure(hero_anchor, bound_enemy.global_position, [moving_enemy.global_position, farther_enemy.global_position], tower_position)
	var banner: EvidenceBanner = context["banner"] as EvidenceBanner
	banner.configure(SIZE_1536, "ENGAGED + TOWER COOP / 交战与防御塔协同", "Labels identify all five real objects / 标签标识五个真实对象\nCyan=Hero range / 青色=英雄拦截范围  Red=Engaged / 红色=已交战")
	await get_tree().create_timer(0.145).timeout
	await _capture_context(context, SIZE_1536, "ch01_demo_herocard_bridge_verify_01_1536x864.png")
	banner.configure(SIZE_960, "ENGAGED / 已交战", "Five labels / 五个标签\nFixed camera / 固定相机\nHero, Tower, A/B, Engaged / 英雄、防御塔、A/B、已交战")
	await _capture_context(context, SIZE_960, "ch01_demo_herocard_bridge_verify_01_960x540.png")

	var moving_before: float = moving_follow.progress
	var farther_before: float = farther_follow.progress
	demo.call("_update_enemy_movement", 0.5)
	var unbound_half_second_delta: float = moving_follow.progress - moving_before
	_assert_result(
		"Only the bound enemy is held while other enemies advance at 140px/s",
		absf(bound_follow.progress - held_progress) <= EPSILON
		and absf(moving_follow.progress - moving_before - 70.0) <= EPSILON
		and absf(farther_follow.progress - farther_before - 70.0) <= EPSILON,
		"Three actual PathFollow progress values are sampled across an independently supplied 0.5 second interval.",
		"bound_delta=%.3f moving_delta=%.3f farther_delta=%.3f" % [bound_follow.progress - held_progress, moving_follow.progress - moving_before, farther_follow.progress - farther_before],
		"This does not validate frame pacing under load.",
		"B"
	)
	demo.call("_update_enemy_movement", 1.0)
	_assert_result(
		"One-second engagement pause creates no hidden record accumulation",
		absf(bound_follow.progress - held_progress) <= EPSILON and absf(float(bound_record.get("progress", -1.0)) - held_progress) <= EPSILON,
		"Actual PathFollow and record cache are sampled after one second of requested Demo movement.",
		"follow=%.3f record=%.3f" % [bound_follow.progress, float(bound_record.get("progress", -1.0))],
		"This does not measure wall-clock jitter; it validates deterministic delta semantics.",
		"B"
	)
	_set_record_progress(moving_record, HERO_PROGRESS + 220.0)
	_set_record_progress(farther_record, HERO_PROGRESS - 220.0)
	await _wait_frames(1)
	controller.call("set_enabled", false)
	var resume_start: float = bound_follow.progress
	demo.call("_update_enemy_movement", 0.1)
	var resume_delta: float = bound_follow.progress - resume_start
	_assert_result(
		"Release resumes from held progress with no catch-up jump",
		absf(resume_delta - ENEMY_SPEED * 0.1) <= EPSILON and absf(float(bound_record.get("progress")) - bound_follow.progress) <= EPSILON,
		"Actual PathFollow delta is compared with 140px/s × 0.1s, and the cache is cross-checked afterward.",
		"resume_delta=%.3f expected=14.000 record=%.3f" % [resume_delta, float(bound_record.get("progress"))],
		"This does not validate network synchronization, which is out of scope.",
		"B"
	)
	_assert_result(
		"TowerManager and HeroCard controller can be disabled independently",
		bool(tower_manager.call("is_enabled")) and not bool(controller.call("is_enabled")),
		"Both independent manager states are read after disabling only the HeroCard controller.",
		"tower_enabled=%s hero_enabled=%s" % [tower_manager.call("is_enabled"), controller.call("is_enabled")],
		"This does not provide a player-facing toggle UI.",
		"C"
	)
	controller.call("set_enabled", true)
	controller.call("tick", 0.0)
	demo.call("_update_enemy_movement", 0.0)
	_assert_result(
		"Re-enabled controller restores the deployed hero engagement",
		controller.call("get_engaged_enemy") == bound_enemy and bound_adapter.is_movement_paused(),
		"Bound object identity and adapter pause state are observed after re-enable.",
		"enemy_id=%d held=%.3f" % [bound_enemy.get_instance_id(), bound_follow.progress],
		"This does not promise a future pause-menu design.",
		"C"
	)

	_set_record_progress(moving_record, HERO_PROGRESS + 52.0)
	_set_record_progress(farther_record, HERO_PROGRESS + 66.0)
	await _wait_frames(1)
	var expected_switch: Node2D = moving_enemy if hero_anchor.distance_to(moving_enemy.global_position) < hero_anchor.distance_to(farther_enemy.global_position) else farther_enemy
	bound_enemy.call("take_damage", 99)
	controller.call("tick", 0.0)
	await _wait_frames(1)
	_assert_result(
		"Dead bound target switches to the independently nearest legal enemy",
		controller.call("get_engaged_enemy") == expected_switch and not bound_adapter.is_movement_paused(),
		"World distances to two live candidates independently select the expected object before the old target is killed.",
		"expected_id=%d actual_id=%d distances=[%.3f,%.3f]" % [expected_switch.get_instance_id(), (controller.call("get_engaged_enemy") as Node2D).get_instance_id(), hero_anchor.distance_to(moving_enemy.global_position), hero_anchor.distance_to(farther_enemy.global_position)],
		"This does not exhaust every targeting tie-break; the P0 regression covers them.",
		"C"
	)

	hero = manager.get_hero()
	var switched_enemy: Node2D = controller.call("get_engaged_enemy") as Node2D
	var switched_record: Dictionary = demo.call("_find_enemy_record", switched_enemy) as Dictionary
	var switched_adapter: HeroCardEnemyAdapter = switched_record.get("hero_card_adapter") as HeroCardEnemyAdapter
	hero.take_damage(99)
	await _wait_frames(1)
	_assert_result(
		"Hero death releases the enemy and enters configured cooldown",
		StringName(controller.call("get_manager_state_name")) == &"cooldown" and switched_adapter != null and not switched_adapter.is_movement_paused(),
		"Manager state and the surviving enemy adapter pause state are independently observed after lethal damage.",
		"state=%s paused=%s cooldown=%.3f" % [controller.call("get_manager_state_name"), switched_adapter.is_movement_paused(), float(controller.call("get_cooldown_remaining"))],
		"This does not validate final cooldown HUD presentation.",
		"D"
	)
	controller.call("tick", 9.99)
	var state_at_999: StringName = controller.call("get_manager_state_name") as StringName
	var remaining_at_999: float = float(controller.call("get_cooldown_remaining"))
	controller.call("tick", 0.01)
	_assert_result(
		"Cooldown remains active at 9.99s and returns READY at 10.00s",
		state_at_999 == &"cooldown" and remaining_at_999 > 0.0 and StringName(controller.call("get_manager_state_name")) == &"ready" and absf(float(controller.call("get_cooldown_remaining"))) <= EPSILON,
		"Manager state and remaining seconds are sampled on both sides of the Resource-defined boundary.",
		"state_9.99=%s remaining=%.3f state_10=%s" % [state_at_999, remaining_at_999, controller.call("get_manager_state_name")],
		"This does not approve 10 seconds as final balance.",
		"D"
	)

	_metrics["engaged_stop_progress"] = held_progress
	_metrics["engaged_world_gap_px"] = held_distance
	_metrics["unbound_half_second_delta_px"] = unbound_half_second_delta
	_metrics["resume_0_1_second_delta_px"] = resume_delta
	await _destroy_context(context)


func _validate_end_battle(result: StringName) -> void:
	var context: Dictionary = await _create_demo_context(SIZE_1536)
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var controller: Node = demo.get("_hero_card_controller") as Node
	var tower_manager: Node = demo.get("_tower_manager") as Node
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var placement: HeroCardPlacementResult = controller.call("validate_world_position", path.curve.sample_baked(HERO_PROGRESS)) as HeroCardPlacementResult
	controller.call("begin_deploy")
	controller.call("confirm_deploy", placement)
	var manager: HeroCardManager = controller.call("get_manager") as HeroCardManager
	var binder: HeroCardShooterVisualBinder = controller.call("get_visual_binder") as HeroCardShooterVisualBinder
	var hero_before: HeroCardGrayboxActor = manager.get_hero()
	var visual_before: MacrophageShooterRuntimeActor = binder.get_visual_actor()
	var enemy_record: Dictionary = _spawn_enemy_at_progress(demo, path, BOUND_ENEMY_PROGRESS)
	var enemy: Node2D = enemy_record["enemy"] as Node2D
	var adapter: HeroCardEnemyAdapter = enemy_record["hero_card_adapter"] as HeroCardEnemyAdapter
	controller.call("tick", 0.0)
	var tower_position: Vector2 = placement.anchor_world_position + Vector2(0.0, -180.0)
	var tower: Node2D = tower_manager.call("create_tower", tower_position) as Node2D
	var hp_before: int = int(enemy.call("get_hp"))
	var hero_id: int = hero_before.get_instance_id()
	var visual_id: int = visual_before.get_instance_id()
	var enemy_id: int = enemy.get_instance_id()
	var registered_before: int = int(controller.call("get_registered_enemy_count"))
	if result == &"victory":
		demo.call("_trigger_victory")
	else:
		demo.call("_apply_base_damage", 10)
	demo.call("_process_neutral_tower_attacks", ANTIBODY_NODE_PROFILE.attack_profile.attack_interval_seconds * 2.0)
	controller.call("tick", 2.0)
	var hero_after: HeroCardGrayboxActor = manager.get_hero()
	var visual_after: MacrophageShooterRuntimeActor = binder.get_visual_actor()
	var ended_cleanly: bool = (
		not bool(controller.call("is_engaged"))
		and int(controller.call("get_registered_enemy_count")) == 0
		and not adapter.is_movement_paused()
		and not bool(controller.call("is_enabled"))
		and not bool(tower_manager.call("is_enabled"))
		and int(enemy.call("get_hp")) == hp_before
	)
	_assert_result(
		"%s clears engagement and registrations and stops both combat managers" % result.capitalize(),
		ended_cleanly,
		"Binding, registry count, adapter pause, both enabled states, and enemy HP are independently compared across the real Demo result entry.",
		"registered=%d->%d enemy_id=%d hp=%d tower=%s hero=%s" % [registered_before, int(controller.call("get_registered_enemy_count")), enemy_id, int(enemy.call("get_hp")), tower_manager.call("is_enabled"), controller.call("is_enabled")],
		"Direct result-entry validation does not by itself prove the full five-wave or leak route; the Demo regression covers those flows.",
		"E"
	)
	_assert_result(
		"%s preserves the same living hero mechanism and visual without cooldown" % result.capitalize(),
		hero_after == hero_before
		and visual_after == visual_before
		and is_instance_valid(hero_after)
		and is_instance_valid(visual_after)
		and hero_after.get_instance_id() == hero_id
		and visual_after.get_instance_id() == visual_id
		and manager.get_state_name() == &"deployed"
		and absf(manager.get_cooldown_remaining()) <= EPSILON,
		"Mechanism and visual instance IDs, Manager state, and cooldown are independently captured before and after result entry.",
		"hero_id=%d visual_id=%d state=%s cooldown=%.3f" % [hero_id, visual_id, manager.get_state_name(), manager.get_cooldown_remaining()],
		"This does not approve final Victory or Defeat UI art.",
		"E"
	)
	var banner: EvidenceBanner = context["banner"] as EvidenceBanner
	var overlay: WorldEvidenceOverlay = context["overlay"] as WorldEvidenceOverlay
	overlay.configure_end_state(placement.anchor_world_position, tower_position)
	var title: String = "VICTORY: COMBAT STOPPED / 胜利：战斗已停止" if result == &"victory" else "DEFEAT: COMBAT STOPPED / 失败：战斗已停止"
	banner.configure(SIZE_1536, title, "Hero retained / 英雄保留  Engagement cleared / 交战解除\nHero state DEPLOYED / 英雄状态已部署  Cooldown 0 / 冷却0")
	await get_tree().create_timer(0.1).timeout
	var filename: String = "ch01_demo_herocard_bridge_victory_1536x864.png" if result == &"victory" else "ch01_demo_herocard_bridge_defeat_1536x864.png"
	await _capture_context(context, SIZE_1536, filename)
	_metrics["%s_hero_instance_id" % result] = hero_id
	_metrics["%s_visual_instance_id" % result] = visual_id
	_metrics["%s_registered_before" % result] = registered_before
	_metrics["%s_registered_after" % result] = int(controller.call("get_registered_enemy_count"))
	await _destroy_context(context)


func _create_demo_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	var overlay: WorldEvidenceOverlay = WorldEvidenceOverlay.new()
	overlay.name = "IndependentWorldEvidenceOverlay"
	overlay.z_as_relative = false
	overlay.z_index = 110
	demo.add_child(overlay)
	var screen_overlay: ScreenEvidenceOverlay = ScreenEvidenceOverlay.new()
	screen_overlay.name = "IndependentScreenEvidenceOverlay"
	viewport.add_child(screen_overlay)
	var banner: EvidenceBanner = EvidenceBanner.new()
	viewport.add_child(banner)
	await _wait_frames(6)
	demo.set_process(false)
	return {"viewport": viewport, "demo": demo, "overlay": overlay, "screen_overlay": screen_overlay, "banner": banner}


func _capture_context(context: Dictionary, viewport_size: Vector2i, filename: String) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	viewport.size = viewport_size
	demo.call("_refresh_camera_for_viewport")
	var overlay: WorldEvidenceOverlay = context["overlay"] as WorldEvidenceOverlay
	var screen_overlay: ScreenEvidenceOverlay = context["screen_overlay"] as ScreenEvidenceOverlay
	var banner: EvidenceBanner = context["banner"] as EvidenceBanner
	demo.call("_refresh_result_label_layout")
	await _wait_frames(1)
	screen_overlay.configure(viewport, demo, overlay, banner.exclusion_rect)
	await _wait_frames(6)
	var image: Image = viewport.get_texture().get_image()
	var save_error: Error = image.save_png(_output_dir.path_join(filename)) if not image.is_empty() else ERR_CANT_CREATE
	_assert_result(
		"Real Godot viewport saves %s" % filename,
		not image.is_empty() and image.get_size() == viewport_size and save_error == OK,
		"The live SubViewport texture is read after the real Demo scene renders with the Compatibility renderer.",
		"size=%s error=%s" % [image.get_size(), error_string(save_error)],
		"A screenshot alone does not prove hidden state without the paired numeric assertions.",
		"F"
	)
func _spawn_enemy_at_progress(demo: Ch01DemoScene, path: Path2D, progress: float) -> Dictionary:
	var enemy: Node2D = demo.call("_spawn_enemy", progress / path.curve.get_baked_length()) as Node2D
	var record: Dictionary = demo.call("_find_enemy_record", enemy) as Dictionary
	_set_record_progress(record, progress)
	return record


func _set_record_progress(record: Dictionary, progress: float) -> void:
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	if follow != null:
		follow.progress = progress
		record["progress"] = follow.progress


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(3)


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


func _assert_result(target: String, passed: bool, basis: String, evidence: String, not_prove: String, category: String) -> void:
	_results.append({
		"category": category,
		"target": target,
		"passed": passed,
		"independent_basis": basis,
		"output_evidence": evidence,
		"does_not_prove": not_prove,
	})
	print("%s [%s] %s | %s" % ["PASS" if passed else "FAIL", category, target, evidence])


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			return false
	return true


func _write_json() -> void:
	if _output_dir.is_empty():
		return
	var payload: Dictionary = {
		"task": "CH01-DEMO-HEROCARD-BRIDGE-VERIFY-01",
		"stage": "production_wip",
		"status": "NON-FINAL GRAYBOX / 非正式灰盒",
		"godot_version": Engine.get_version_info().get("string", "unknown"),
		"renderer": RenderingServer.get_current_rendering_method(),
		"implementation_hashes_before": _implementation_hashes_before,
		"implementation_hashes_after": _implementation_hashes_after,
		"metrics": _metrics,
		"authoritative_placement_mask": false,
		"results": _results,
		"limits": [
			"Does not validate player Hero Card HUD, card slot, or mouse input.",
			"Does not approve final balance, final art, or asset_status promotion.",
			"Direct result-entry checks are paired with existing Demo full-loop regressions.",
			"Existing enemy Image.load_from_file warning is recorded and not fixed.",
		],
	}
	var file: FileAccess = FileAccess.open(_output_dir.path_join("ch01_demo_herocard_bridge_verify_01.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload, "\t"))


func _write_review() -> void:
	if _output_dir.is_empty():
		return
	var review: String = "# Ch01 Demo HeroCard Bridge Independent Validation\n\n"
	review += "- NON-FINAL GRAYBOX / 非正式灰盒\n"
	review += "- Runtime screenshots are real Godot SubViewport output.\n"
	review += "- The tested implementation files are SHA-256 checked before and after validation.\n"
	review += "- This does not validate player HUD/input, final balance, final art, or asset status promotion.\n\n"
	for result: Dictionary in _results:
		review += "## [%s] %s\n\n" % [result.get("category", ""), result.get("target", "")]
		review += "- Result: %s\n" % ["PASS" if bool(result.get("passed", false)) else "FAIL"]
		review += "- Independent basis: %s\n" % result.get("independent_basis", "")
		review += "- Output evidence: %s\n" % result.get("output_evidence", "")
		review += "- Does not prove: %s\n\n" % result.get("does_not_prove", "")
	var file: FileAccess = FileAccess.open(_output_dir.path_join("ch01_demo_herocard_bridge_verify_01_review.md"), FileAccess.WRITE)
	if file != null:
		file.store_string(review)


func _print_summary() -> void:
	var passed: int = 0
	for result: Dictionary in _results:
		passed += 1 if bool(result.get("passed", false)) else 0
	print("CH01_DEMO_HEROCARD_BRIDGE_VALIDATION tests=%d pass=%d fail=%d" % [_results.size(), passed, _results.size() - passed])

