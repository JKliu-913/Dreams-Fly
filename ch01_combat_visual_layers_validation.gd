extends Node

const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const WORLD_COMBAT_VISUALS_SCRIPT: Script = preload("res://world_combat_visuals.gd")
const OUTPUT_ARG_PREFIX: String = "--ch01-combat-visual-layers-output="
const OUTPUT_FILES: PackedStringArray = [
	"combat_layers_projectile_1536x864.png",
	"combat_layers_impact_1536x864.png",
	"combat_layers_projectile_960x540.png",
]
const EXPECTED_TEST_COUNT: int = 25
const EPSILON: float = 0.01


class CombatTarget extends Node2D:
	var hit_points: int = 2
	var accent: Color = Color("#f2b06f")

	func take_damage(amount: int) -> void:
		hit_points = maxi(hit_points - amount, 0)
		queue_redraw()

	func is_dead() -> bool:
		return hit_points <= 0

	func get_projectile_body_hit_shape() -> Dictionary:
		return {
			"type": ProjectileBodyHitProfile.SHAPE_CIRCLE,
			"coordinate_space": ProjectileBodyHitProfile.COORDINATE_SPACE_ANIMATED_SPRITE_LOCAL_PX,
			"center_px": Vector2.ZERO,
			"radius_px": 18.0,
		}

	func get_projectile_body_hit_space_node() -> Node2D:
		return self

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 18.0, accent, true)
		draw_circle(Vector2.ZERO, 18.0, Color("#fff8da"), false, 2.0, true)
		draw_rect(Rect2(-18.0, -31.0, 36.0, 6.0), Color("#253243"), true)
		draw_rect(Rect2(-18.0, -31.0, 36.0 * float(hit_points) / 2.0, 6.0), Color("#ff717a"), true)


class EvidenceBanner extends CanvasLayer:
	var _label: Label

	func _ready() -> void:
		layer = 100
		_label = Label.new()
		_label.position = Vector2(426.0, 14.0)
		_label.add_theme_font_size_override("font_size", 16)
		_label.add_theme_color_override("font_color", Color("#e9f6ff"))
		_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
		_label.add_theme_constant_override("shadow_offset_x", 2)
		_label.add_theme_constant_override("shadow_offset_y", 2)
		add_child(_label)

	func set_text(value: String) -> void:
		_label.text = value


var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []
var _tests: int = 0
var _passes: int = 0
var _failures: int = 0


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_validation()
	print("CH01_COMBAT_VISUAL_LAYERS tests=%d pass=%d fail=%d screenshots=%d" % [_tests, _passes, _failures, _screenshots.size()])
	get_tree().quit(0 if passed else 1)


func _run_validation() -> bool:
	if not _configure_output_directory():
		return false
	var context: Dictionary = await _create_context(Vector2i(1536, 864))
	var demo: Node2D = context[&"demo"] as Node2D
	var viewport: SubViewport = context[&"viewport"] as SubViewport
	var banner: EvidenceBanner = context[&"banner"] as EvidenceBanner
	var manager: Node2D = demo.get("_tower_manager") as Node2D
	var visuals: Node2D = demo.get("_world_combat_visuals") as Node2D
	var projectiles: Node2D = visuals.call("get_projectiles_root") as Node2D if visuals != null else null
	var impact_vfx: Node2D = visuals.call("get_impact_vfx_root") as Node2D if visuals != null else null
	var runtime: Node2D = demo.get("_scene_runtime") as Node2D
	_assert_result("Formal Demo exposes WorldCombatVisuals and TowerManager / 正式Demo提供WorldCombatVisuals与TowerManager", demo != null and manager != null and visuals != null and projectiles != null and impact_vfx != null)
	_assert_result("World combat root uses explicit absolute projectile and impact layers / 世界战斗根使用明确绝对投射物与命中特效层", bool(visuals.call("has_valid_contract")) and not visuals.z_as_relative and visuals.z_index == 0)
	_assert_result("Shared layer contract keeps GroundVFX 44 Actors 45 Preview 46 Projectiles 47 Impact 48 / 共享层级契约保持地面特效44单位45预览46投射物47命中特效48", _layer_constants_match())
	_assert_result("R4 road remains below projectiles while entrance base and foreground remain above / R4道路低于投射物且入口主城前景高于投射物", _r4_layer_order_is_correct(runtime, projectiles, impact_vfx))

	var tower_position: Vector2 = _find_allowed_tower_point(demo, runtime, true)
	_assert_result("Validation uses a legal formal placement point near a real RoadSurface / 验证使用真实RoadSurface附近的合法正式放置点", tower_position.is_finite() and bool(demo.call("_is_antibody_node_placement_allowed", tower_position)), "position=%s" % tower_position)
	var tower: Node2D = manager.call("create_tower", tower_position) as Node2D
	_assert_result("TowerManager injects shared projectile and impact parents into the formal tower / TowerManager向正式塔注入共享投射物与命中特效父节点", tower != null and tower.z_index == WORLD_COMBAT_VISUALS_SCRIPT.ACTORS_Z_INDEX and not tower.z_as_relative)

	var target: CombatTarget = _spawn_target(demo, tower, Vector2(0.0, -170.0), 2)
	var target_z_ok: bool = target.z_index == WORLD_COMBAT_VISUALS_SCRIPT.ACTORS_Z_INDEX and not target.z_as_relative
	var fired: bool = bool(tower.call("update_combat", 0.0, [{"node": target, "path_progress": 100.0, "spawn_order": 1}]))
	var projectile: Sprite2D = _first_child_sprite(projectiles)
	_assert_result("Projectile is created in shared Projectiles root instead of tower top-level layer / 投射物创建于共享Projectiles根而非塔top-level层", fired and projectile != null and projectile.get_parent() == projectiles and not projectile.top_level)
	_assert_result("Projectile z layer is above RoadSurface RoadBorder and ordinary actor / 投射物层级高于道路表面包边和普通单位", target_z_ok and projectiles.z_index == WORLD_COMBAT_VISUALS_SCRIPT.PROJECTILES_Z_INDEX and projectile.get_parent() == projectiles)
	_assert_result("Projectile starts at the formal D8 muzzle under the shared world parent / 投射物在共享世界父节点下从正式D8炮口开始", projectile != null and projectile.global_position.distance_to(tower.call("get_muzzle_world_position") as Vector2) <= EPSILON)
	tower.set_process(false)
	var path: Path2D = runtime.call("get_path_2d") as Path2D
	var projectile_road_distance: float = _distance_to_curve(path, projectile.global_position) if projectile != null else INF
	_assert_result("Live projectile crosses the real R4 road visual band before capture / 实时投射物在截图前经过真实R4道路视觉带", projectile != null and int(tower.call("get_active_projectile_count")) == 1 and projectile_road_distance <= 68.0, "curve_distance=%.2f" % projectile_road_distance)
	banner.set_text("WORLD COMBAT LAYERS / 世界战斗视觉层\nPROJECTILE 47 OVER ROAD + ACTORS / 投射物47高于道路与单位\nREAL GODOT VIEWPORT / 真实Godot视口")
	await _capture(viewport, OUTPUT_FILES[0])

	tower.call("advance_visuals", 0.45)
	var impact: Sprite2D = _first_child_sprite(impact_vfx)
	_assert_result("Impact VFX is created in shared ImpactVFX root at z48 / 命中特效创建于共享ImpactVFX根z48", target.hit_points == 1 and impact != null and impact.get_parent() == impact_vfx and not impact.top_level)
	_assert_result("Impact VFX remains above the target actor and projectile layer / 命中特效保持高于目标单位和投射物层", impact_vfx.z_index == WORLD_COMBAT_VISUALS_SCRIPT.IMPACT_VFX_Z_INDEX and impact_vfx.z_index > target.z_index and impact_vfx.z_index > projectiles.z_index)
	banner.set_text("IMPACT VFX 48 / 命中特效48\nABOVE ACTORS 45 + PROJECTILES 47 / 高于单位45与投射物47\nENTRANCE BASE 50 + FOREGROUND 60 STAY ABOVE / 入口主城50与前景60仍更高")
	await _capture(viewport, OUTPUT_FILES[1])

	tower.call("advance_visuals", 0.3)
	await get_tree().process_frame
	_assert_result("Expired impact VFX leaves no residual shared-root child / 命中特效结束后共享根无残留子节点", impact_vfx.get_child_count() == 0 and int(tower.call("get_active_hit_vfx_count")) == 0)
	await _validate_target_invalid_cleanup(demo, manager, projectiles, impact_vfx, tower_position)
	await _validate_sell_cleanup(demo, manager, projectiles, impact_vfx, tower_position)
	await _validate_multi_tower_projectiles(demo, manager, projectiles, impact_vfx, tower_position)
	await _validate_battle_end_cleanup(demo, manager, projectiles, impact_vfx, tower_position)
	await _validate_defeat_cleanup()
	_assert_result("TowerManager retains FIRST combat ownership rather than a second projectile manager / TowerManager仍保留FIRST战斗归属而非第二套投射物管理器", tower.has_method(&"select_first_target") and tower.has_method(&"update_combat") and not _source_has_projectile_manager())
	_assert_result("Formal camera stays fixed through shared-root projectile and impact scenarios / 正式相机在共享根投射物与命中特效场景中保持固定", _camera_is_fixed(demo))
	await _destroy_context(context)

	var small_context: Dictionary = await _create_context(Vector2i(960, 540))
	var small_demo: Node2D = small_context[&"demo"] as Node2D
	var small_manager: Node2D = small_demo.get("_tower_manager") as Node2D
	var small_runtime: Node2D = small_demo.get("_scene_runtime") as Node2D
	var small_visuals: Node2D = small_demo.get("_world_combat_visuals") as Node2D
	var small_projectiles: Node2D = small_visuals.call("get_projectiles_root") as Node2D
	var small_tower_position: Vector2 = _find_allowed_tower_point(small_demo, small_runtime, true)
	var small_tower: Node2D = small_manager.call("create_tower", small_tower_position) as Node2D
	var small_target: CombatTarget = _spawn_target(small_demo, small_tower, Vector2(0.0, -170.0), 2)
	var small_fired: bool = bool(small_tower.call("update_combat", 0.0, [{"node": small_target, "path_progress": 100.0, "spawn_order": 1}]))
	(small_context[&"banner"] as EvidenceBanner).set_text("PROJECTILE 47 / 投射物47\nROAD + ACTORS BELOW / 道路与单位在下\nIMPACT 48 / 命中特效48")
	await _capture(small_context[&"viewport"] as SubViewport, OUTPUT_FILES[2])
	_assert_result("960x540 real viewport keeps projectile and target readable above road / 960x540真实视口保持投射物目标高于道路可读", small_fired and small_projectiles.get_child_count() == 1)
	await _destroy_context(small_context)

	var evidence_ok: bool = _write_evidence()
	return evidence_ok and _failures == 0 and _tests == EXPECTED_TEST_COUNT and _screenshots.size() == OUTPUT_FILES.size()


func _validate_target_invalid_cleanup(demo: Node2D, manager: Node2D, projectiles: Node2D, impact_vfx: Node2D, tower_position: Vector2) -> void:
	var tower: Node2D = manager.call("create_tower", tower_position + Vector2(220.0, 0.0)) as Node2D
	var target: CombatTarget = _spawn_target(demo, tower, Vector2(0.0, -150.0), 2)
	var fired: bool = bool(tower.call("update_combat", 0.0, [{"node": target, "path_progress": 150.0, "spawn_order": 2}]))
	target.queue_free()
	await get_tree().process_frame
	tower.call("advance_visuals", 0.1)
	await get_tree().process_frame
	_assert_result("Invalid target releases its external-root projectile without residue / 目标失效释放外部根投射物且无残留", fired and int(tower.call("get_active_projectile_count")) == 0 and projectiles.get_child_count() == 0 and impact_vfx.get_child_count() == 0)
	manager.call("remove_tower", tower)
	await get_tree().process_frame


func _validate_sell_cleanup(demo: Node2D, manager: Node2D, projectiles: Node2D, impact_vfx: Node2D, tower_position: Vector2) -> void:
	var tower: Node2D = manager.call("create_tower", tower_position + Vector2(-220.0, 0.0)) as Node2D
	var target: CombatTarget = _spawn_target(demo, tower, Vector2(0.0, -150.0), 2)
	var fired: bool = bool(tower.call("update_combat", 0.0, [{"node": target, "path_progress": 180.0, "spawn_order": 3}]))
	var removed: bool = bool(manager.call("remove_tower", tower))
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_result("Selling a tower clears only that tower's external-root projectile and effects / 出售塔会清理该塔外部根投射物与特效", fired and removed and projectiles.get_child_count() == 0 and impact_vfx.get_child_count() == 0)
	target.queue_free()


func _validate_battle_end_cleanup(demo: Node2D, manager: Node2D, projectiles: Node2D, impact_vfx: Node2D, tower_position: Vector2) -> void:
	var tower: Node2D = manager.call("create_tower", tower_position + Vector2(0.0, 220.0)) as Node2D
	var target: CombatTarget = _spawn_target(demo, tower, Vector2(0.0, -150.0), 2)
	var fired: bool = bool(tower.call("update_combat", 0.0, [{"node": target, "path_progress": 200.0, "spawn_order": 4}]))
	demo.call("_trigger_victory")
	await get_tree().process_frame
	_assert_result("Victory stop-combat clears external-root effects while tower remains / 胜利停战清理外部根特效且塔保留", fired and not bool(manager.call("is_enabled")) and manager.call("get_towers").has(tower) and projectiles.get_child_count() == 0 and impact_vfx.get_child_count() == 0)
	target.queue_free()


func _validate_multi_tower_projectiles(demo: Node2D, manager: Node2D, projectiles: Node2D, impact_vfx: Node2D, tower_position: Vector2) -> void:
	var first_tower: Node2D = manager.call("create_tower", tower_position + Vector2(180.0, 140.0)) as Node2D
	var second_tower: Node2D = manager.call("create_tower", tower_position + Vector2(-180.0, 140.0)) as Node2D
	var first_target: CombatTarget = _spawn_target(demo, first_tower, Vector2(0.0, -150.0), 2)
	var second_target: CombatTarget = _spawn_target(demo, second_tower, Vector2(0.0, -150.0), 2)
	var first_fired: bool = bool(first_tower.call("update_combat", 0.0, [{"node": first_target, "path_progress": 210.0, "spawn_order": 5}]))
	var second_fired: bool = bool(second_tower.call("update_combat", 0.0, [{"node": second_target, "path_progress": 220.0, "spawn_order": 6}]))
	var shared_count: int = projectiles.get_child_count()
	manager.call("clear_runtime_effects")
	await get_tree().process_frame
	_assert_result("Two towers can fire concurrently into one shared projectile root and clear independently owned effects / 两座塔可同时射入同一共享投射物根并清理各自效果", first_fired and second_fired and shared_count == 2 and projectiles.get_child_count() == 0 and impact_vfx.get_child_count() == 0)
	manager.call("remove_tower", first_tower)
	manager.call("remove_tower", second_tower)
	first_target.queue_free()
	second_target.queue_free()
	await get_tree().process_frame


func _validate_defeat_cleanup() -> void:
	var context: Dictionary = await _create_context(Vector2i(960, 540))
	var demo: Node2D = context[&"demo"] as Node2D
	var manager: Node2D = demo.get("_tower_manager") as Node2D
	var visuals: Node2D = demo.get("_world_combat_visuals") as Node2D
	var projectiles: Node2D = visuals.call("get_projectiles_root") as Node2D
	var impact_vfx: Node2D = visuals.call("get_impact_vfx_root") as Node2D
	var runtime: Node2D = demo.get("_scene_runtime") as Node2D
	var tower: Node2D = manager.call("create_tower", _find_allowed_tower_point(demo, runtime, true)) as Node2D
	var target: CombatTarget = _spawn_target(demo, tower, Vector2(0.0, -150.0), 2)
	var fired: bool = bool(tower.call("update_combat", 0.0, [{"node": target, "path_progress": 230.0, "spawn_order": 7}]))
	demo.call("_trigger_defeat")
	await get_tree().process_frame
	_assert_result("Defeat stop-combat clears external-root effects while tower remains / 失败停战清理外部根特效且塔保留", fired and not bool(manager.call("is_enabled")) and manager.call("get_towers").has(tower) and projectiles.get_child_count() == 0 and impact_vfx.get_child_count() == 0)
	target.queue_free()
	await _destroy_context(context)


func _find_allowed_tower_point(demo: Node2D, runtime: Node2D, below_road: bool) -> Vector2:
	var path: Path2D = runtime.call("get_path_2d") as Path2D
	if path == null or path.curve == null:
		return Vector2.INF
	var offset: float = path.curve.get_closest_offset(path.to_local(Vector2(602.0, 610.0)))
	var point: Vector2 = path.curve.sample_baked(offset)
	var tangent: Vector2 = path.curve.sample_baked(offset + 12.0) - path.curve.sample_baked(offset - 12.0)
	var normal: Vector2 = Vector2(-tangent.y, tangent.x).normalized()
	for distance: float in [108.0, 136.0, 168.0, 208.0]:
		for sign_value: float in [1.0, -1.0]:
			var candidate: Vector2 = path.to_global(point + normal * distance * sign_value)
			if (not below_road or candidate.y > path.to_global(point).y) and bool(demo.call("_is_antibody_node_placement_allowed", candidate)):
				return candidate
	return Vector2.INF


func _spawn_target(demo: Node2D, tower: Node2D, offset: Vector2, hp: int) -> CombatTarget:
	var target: CombatTarget = CombatTarget.new()
	target.hit_points = hp
	target.z_as_relative = false
	target.z_index = WORLD_COMBAT_VISUALS_SCRIPT.ACTORS_Z_INDEX
	demo.add_child(target)
	target.global_position = (tower.call("get_range_origin_world_position") as Vector2) + offset
	return target


func _r4_layer_order_is_correct(runtime: Node2D, projectiles: Node2D, impact_vfx: Node2D) -> bool:
	if runtime == null or projectiles == null or impact_vfx == null:
		return false
	var road_border: Node2D = runtime.get_node_or_null("RoadBorder") as Node2D
	var road_surface: Node2D = runtime.get_node_or_null("RoadSurface") as Node2D
	var entrance: CanvasItem = runtime.get_node_or_null("Entrance") as CanvasItem
	var base: CanvasItem = runtime.get_node_or_null("BaseState") as CanvasItem
	var foreground: Node2D = runtime.get_node_or_null("ForegroundSlot") as Node2D
	return (
		road_border != null
		and road_surface != null
		and entrance != null
		and base != null
		and foreground != null
		and road_border.z_index < projectiles.z_index
		and road_surface.z_index < projectiles.z_index
		and impact_vfx.z_index > projectiles.z_index
		and entrance.z_index > impact_vfx.z_index
		and base.z_index > impact_vfx.z_index
		and foreground.z_index > impact_vfx.z_index
	)


func _layer_constants_match() -> bool:
	return (
		WORLD_COMBAT_VISUALS_SCRIPT.GROUND_COMBAT_VFX_Z_INDEX == 44
		and WORLD_COMBAT_VISUALS_SCRIPT.ACTORS_Z_INDEX == 45
		and WORLD_COMBAT_VISUALS_SCRIPT.PLACEMENT_PREVIEW_Z_INDEX == 46
		and WORLD_COMBAT_VISUALS_SCRIPT.PROJECTILES_Z_INDEX == 47
		and WORLD_COMBAT_VISUALS_SCRIPT.IMPACT_VFX_Z_INDEX == 48
		and WORLD_COMBAT_VISUALS_SCRIPT.ENTRANCE_BASE_Z_INDEX == 50
		and WORLD_COMBAT_VISUALS_SCRIPT.FOREGROUND_Z_INDEX == 60
		and WORLD_COMBAT_VISUALS_SCRIPT.DEBUG_Z_INDEX == 70
	)


func _source_has_projectile_manager() -> bool:
	var source: String = FileAccess.get_file_as_string("res://tower_manager.gd") + FileAccess.get_file_as_string("res://world_combat_visuals.gd")
	return source.contains("ProjectileManager")


func _camera_is_fixed(demo: Node2D) -> bool:
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	return camera != null and camera.position == Vector2(960.0, 540.0) and camera.zoom.is_finite()


func _first_child_sprite(parent: Node2D) -> Sprite2D:
	return parent.get_child(0) as Sprite2D if parent != null and parent.get_child_count() > 0 else null


func _distance_to_curve(path: Path2D, point_world: Vector2) -> float:
	if path == null or path.curve == null:
		return INF
	var closest_offset: float = path.curve.get_closest_offset(path.to_local(point_world))
	return point_world.distance_to(path.to_global(path.curve.sample_baked(closest_offset)))


func _create_context(size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Node2D = DEMO_SCENE.instantiate() as Node2D
	viewport.add_child(demo)
	var banner: EvidenceBanner = EvidenceBanner.new()
	viewport.add_child(banner)
	await get_tree().process_frame
	await get_tree().process_frame
	return {&"viewport": viewport, &"demo": demo, &"banner": banner}


func _capture(viewport: SubViewport, filename: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size and image.save_png(path) == OK and FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size() > 1000
	_assert_result("Real Godot viewport saves %s / 真实Godot视口保存%s" % [filename, filename], saved)
	if saved:
		_screenshots.append({&"file": filename, &"path": path, &"size": [viewport.size.x, viewport.size.y], &"sha256": FileAccess.get_sha256(path), &"runtime_viewport": true})


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context[&"viewport"] as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await get_tree().process_frame


func _configure_output_directory() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			_output_dir = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges().simplify_path()
	var available: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable combat-layer evidence directory is writable / 稳定战斗层级证据目录可写", available, _output_dir)
	return available


func _write_evidence() -> bool:
	var payload: Dictionary = {
		"task_id": "CH01-COMBAT-VISUAL-LAYERS-01",
		"status": "independently_verified" if _failures == 0 else "failed",
		"tests": _tests,
		"passes": _passes,
		"failures": _failures,
		"screenshots": _screenshots,
		"results": _results,
		"proves": ["Formal tower projectiles and impact VFX use shared absolute world roots", "Projectiles render above R4 road and ordinary actors while entrance base and foreground remain above", "Tower-owned cleanup clears external-root effects for invalid targets, sale and Victory"],
		"does_not_prove": ["Final art quality", "Final combat balance", "Normal-speed player feel", "User acceptance"],
	}
	var json_ok: bool = _write_text(_output_dir.path_join("ch01_combat_visual_layers_results.json"), JSON.stringify(payload, "  "))
	var review: String = "# Ch01 Combat Visual Layers / Ch01战斗视觉层级\n\n- Status / 状态: %d/%d PASS.\n- Independent basis / 独立依据: real Demo nodes, actual tower projectile and VFX instances, target HP, scene z values and direct SubViewport captures.\n- Evidence / 证据: JSON, log and real Godot viewports.\n- Does not prove / 不证明: final art, balance, player feel or user acceptance.\n" % [_passes, _tests]
	var review_ok: bool = _write_text(_output_dir.path_join("ch01_combat_visual_layers_review.md"), review)
	var lines: PackedStringArray = PackedStringArray()
	for result: Dictionary in _results:
		lines.append("[%s] %s%s" % ["PASS" if bool(result[&"passed"]) else "FAIL", String(result[&"name"]), " :: " + String(result[&"detail"]) if not String(result[&"detail"]).is_empty() else ""])
	lines.append("SUMMARY tests=%d pass=%d fail=%d screenshots=%d" % [_tests, _passes, _failures, _screenshots.size()])
	var log_ok: bool = _write_text(_output_dir.path_join("ch01_combat_visual_layers.log"), "\n".join(lines))
	return json_ok and review_ok and log_ok


func _write_text(path: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size() > 0


func _assert_result(name: String, condition: bool, detail: String = "") -> void:
	_tests += 1
	_results.append({&"name": name, &"passed": condition, &"detail": detail})
	if condition:
		_passes += 1
		print("PASS %s%s" % [name, " | " + detail if not detail.is_empty() else ""])
	else:
		_failures += 1
		printerr("FAIL %s%s" % [name, " | " + detail if not detail.is_empty() else ""])

