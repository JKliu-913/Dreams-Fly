extends Node

## Narrow B3.5 Pause/Resume evidence fixture. It intentionally excludes armor,
## cooldown recovery, terminal cleanup, Exit, projectile impact, and regressions.

const TASK_ID: String = "CH01-B3-05B-PAUSE-ROOT-FIXTURE-IMPLEMENTATION-01"
const OUTPUT_ARGUMENT_PREFIX: String = "--ch01-b3-05b-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const DENSE_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres")
const VIEWPORT_SIZES: Array[Vector2i] = [Vector2i(1536, 864), Vector2i(960, 540)]
const HERO_DEPLOY_PROGRESS_PX: float = 1900.0
const TARGET_PROGRESS_PX: float = 2200.0
const MAX_WAIT_FRAMES: int = 240
const HERO_B2_SOURCE_ID: StringName = &"ch01_b2_hero_deploy_attack_interval"
const TOWER_SEARCH_RADII_PX: Array[float] = [72.0, 96.0, 128.0, 160.0, 184.0]
const TOWER_SEARCH_SEGMENTS: int = 24

var _fatal_harness_error: bool = false
var _results: Array[Dictionary] = []
var _output_directory: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_output_directory = _read_output_directory()
	await get_tree().process_frame
	await _run_and_exit()


func _run_and_exit() -> void:
	if _output_directory.is_empty():
		_fail_harness("Missing pause evidence directory / 缺少暂停证据目录", "The authorized GUI task must provide a stable output directory.", "argument=%s" % OUTPUT_ARGUMENT_PREFIX)
		_finish()
		return
	for viewport_size: Vector2i in VIEWPORT_SIZES:
		await _validate_pause_case(viewport_size)
		if _fatal_harness_error:
			break
	_finish()


func _validate_pause_case(viewport_size: Vector2i) -> void:
	var context: Dictionary = await _create_context(viewport_size)
	if not _is_context_valid(context):
		await _cleanup_context(context)
		return
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var path: Path2D = context["path"] as Path2D
	var tower_manager: TowerManager = context["tower_manager"] as TowerManager
	var controller: HeroCardDemoController = context["controller"] as HeroCardDemoController
	var hero_hud: HeroCardHUDInputController = context["hero_hud"] as HeroCardHUDInputController
	var registry: GlobalStatusRegistry = context["registry"] as GlobalStatusRegistry
	var pause_button: Button = context["pause_button"] as Button
	var build_button: Button = context["build_button"] as Button
	var wave_button: Button = context["wave_button"] as Button
	if demo == null or path == null or path.curve == null or tower_manager == null or controller == null or hero_hud == null or registry == null or pause_button == null or build_button == null or wave_button == null:
		_fail_harness("Pause case typed context failed / 暂停用例类型上下文失败", "All formal owners and HUD controls must be typed before setup.", "size=%s" % viewport_size)
		await _cleanup_context(context)
		return
	var target: EnemyCh01BilirubinSlime = await _spawn_enemy(demo, DENSE_PROFILE, TARGET_PROGRESS_PX, &"b3_05b_pause_target")
	if target == null:
		await _cleanup_context(context)
		return
	var tower_search: Dictionary = _find_legal_tower_position_near_target(demo, target)
	if not bool(tower_search.get("valid", false)):
		await _cleanup_context(context)
		return
	var tower_position: Vector2 = tower_search.get("point", Vector2.ZERO) as Vector2
	var validator_allowed: bool = bool(demo.call("_is_antibody_node_placement_allowed", tower_position))
	if not validator_allowed:
		_fail_harness("Pause tower placement was not allowed / 暂停塔放置未获允许", "The selected tower point must pass the formal Demo placement query before creation.", "position=%s" % tower_position)
		await _cleanup_context(context)
		return
	var tower: AntibodyEmissionNode = tower_manager.create_tower(tower_position) as AntibodyEmissionNode
	if tower == null:
		_fail_harness("Pause tower setup failed / 暂停塔装配失败", "The formal TowerManager must create a live tower after formal placement validation.", "position=%s" % tower_position)
		await _cleanup_context(context)
		return
	if not tower.is_target_in_range(target):
		_fail_harness("Pause tower range preflight failed / 暂停塔射程预检失败", "The actual created Tower must place the Dense target inside its formal attack range before live prerequisites begin.", "position=%s origin=%s target=%s distance=%.3f" % [tower_position, tower.get_range_origin_world_position(), target.global_position, tower.get_range_origin_world_position().distance_to(target.global_position)])
		await _cleanup_context(context)
		return
	print("Pause tower placement selected / 暂停塔放置已选定 position=%s target_distance=%.3f" % [tower_position, tower.get_range_origin_world_position().distance_to(target.global_position)])
	var deployed: bool = _deploy_hero(controller, path.curve.sample_baked(HERO_DEPLOY_PROGRESS_PX))
	var manager: HeroCardManager = context["manager"] as HeroCardManager
	var hero: HeroCardGrayboxActor = manager.get_hero() if manager != null else null
	var hero_button: Button = hero_hud.get_card_button()
	if not deployed or manager == null or hero == null or hero_button == null:
		_fail_harness("Pause hero setup failed / 暂停英雄装配失败", "A formal successfully deployed Hero and card control are required.", "deployed=%s manager=%s hero=%s button=%s" % [deployed, manager != null, hero != null, hero_button != null])
		await _cleanup_context(context)
		return
	if not _preflight_live_pause_interfaces(demo, target, tower, controller, manager, hero, hero_hud, registry, pause_button, build_button, wave_button, hero_button):
		await _cleanup_context(context)
		return
	wave_button.pressed.emit()
	var live_ready: bool = await _wait_until(func() -> bool:
		return _live_pause_prerequisites(demo, target, tower, controller, hero, registry)
	, MAX_WAIT_FRAMES)
	if not live_ready:
		_fail_harness("Pause live prerequisites failed / 暂停实时前置失败", "Wave, enemy, Tower, Hero, B2, B3, and live projectile evidence must exist before the real Pause input.", "size=%s" % viewport_size)
		await _cleanup_context(context)
		return
	var before: Dictionary = _capture_snapshot(demo, target, tower, controller, hero, registry)
	if not _snapshot_is_valid(before):
		await _cleanup_context(context)
		return
	await _wait_frames(6)
	var advanced: Dictionary = _capture_snapshot(demo, target, tower, controller, hero, registry)
	if not _snapshot_is_valid(advanced) or not _all_channels(_snapshot_advanced(before, advanced)):
		_fail_harness("Pause matrix did not advance / 暂停矩阵未先推进", "Every observed game-time channel must advance before Pause, while the fixed camera remains stable.", "size=%s" % viewport_size)
		await _cleanup_context(context)
		return
	pause_button.pressed.emit()
	await get_tree().process_frame
	if not demo.is_game_paused() or not get_tree().paused or not pause_button.text.contains("Resume") or not build_button.disabled or not wave_button.disabled or not hero_button.disabled or not hero_hud.is_gameplay_paused():
		_fail_harness("Pause HUD state failed / 暂停HUD状态失败", "The formal Pause button must make gameplay input unavailable while HUD remains responsive.", "paused=%s tree=%s pause_text=%s build_disabled=%s wave_disabled=%s hero_disabled=%s hero_hud=%s" % [demo.is_game_paused(), get_tree().paused, pause_button.text, build_button.disabled, wave_button.disabled, hero_button.disabled, hero_hud.is_gameplay_paused()])
		await _cleanup_context(context)
		return
	var frozen: Dictionary = _capture_snapshot(demo, target, tower, controller, hero, registry)
	if not _snapshot_is_valid(frozen) or not _all_channels(_snapshot_frozen(advanced, frozen)):
		_fail_harness("Pause matrix did not freeze / 暂停矩阵未冻结", "The same non-empty live channels must remain unchanged after real time passes while paused.", "size=%s" % viewport_size)
		await _cleanup_context(context)
		return
	if not await _capture_root_window(viewport_size, "pause_root_%dx%d.png" % [viewport_size.x, viewport_size.y]):
		await _cleanup_context(context)
		return
	pause_button.pressed.emit()
	await get_tree().process_frame
	if demo.is_game_paused() or get_tree().paused or not pause_button.text.contains("Pause") or hero_hud.is_gameplay_paused():
		_fail_harness("Resume HUD state failed / 继续HUD状态失败", "The same formal button must restore the normal Pause label and running state.", "paused=%s tree=%s text=%s hero_hud=%s" % [demo.is_game_paused(), get_tree().paused, pause_button.text, hero_hud.is_gameplay_paused()])
		await _cleanup_context(context)
		return
	await _wait_frames(6)
	var resumed: Dictionary = _capture_snapshot(demo, target, tower, controller, hero, registry)
	if not _snapshot_is_valid(resumed) or not _all_channels(_snapshot_advanced(frozen, resumed)):
		_fail_harness("Resume matrix did not advance / 继续矩阵未推进", "The same remaining game-time channels must resume without a pause-time side effect.", "size=%s" % viewport_size)
		await _cleanup_context(context)
		return
	if not await _capture_root_window(viewport_size, "resume_root_%dx%d.png" % [viewport_size.x, viewport_size.y]):
		await _cleanup_context(context)
		return
	_write_snapshot_ledger(viewport_size, before, advanced, frozen, resumed)
	_assert_result("Pause/Resume root matrix / 暂停继续根窗口矩阵", true, "Formal HUD button, real Demo state, live owner clocks, projectile positions, and fixed camera are compared in structured snapshots.", "size=%s" % viewport_size, "This does not cover armor, terminal cleanup, Exit, projectile impact, or external regressions.")
	await _cleanup_context(context)


func _create_context(viewport_size: Vector2i) -> Dictionary:
	var window: Window = get_window()
	if window == null:
		_fail_harness("Root Window is missing / 根窗口缺失", "This fixture only accepts the actual root Window.", "size=%s" % viewport_size)
		return _invalid_context("missing root Window")
	window.size = viewport_size
	await RenderingServer.frame_post_draw
	if Vector2i(get_viewport().get_visible_rect().size.round()) != viewport_size or window.size != viewport_size:
		_fail_harness("Root Window size mismatch / 根窗口尺寸不匹配", "Each evidence size requires an actual root Window.", "window=%s expected=%s" % [window.size, viewport_size])
		return _invalid_context("root size mismatch")
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if demo == null:
		_fail_harness("Demo instantiation failed / Demo实例化失败", "The fixture requires the formal Demo scene.", "scene=res://ch01_demo_scene.tscn")
		return _invalid_context("demo instantiation failed")
	var demo_host: Node = Node.new()
	demo_host.name = "PauseValidationDemoHost"
	demo_host.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(demo_host)
	demo_host.add_child(demo)
	if not _audit_demo_process_mode_host(demo_host, demo):
		demo_host.queue_free()
		return _invalid_context("Demo process mode host failed")
	await _wait_frames(8)
	var context: Dictionary = _preflight_context(demo, viewport_size)
	if bool(context.get("valid", false)):
		context["demo_host"] = demo_host
	else:
		demo_host.queue_free()
	return context


func _preflight_context(demo: Ch01DemoScene, viewport_size: Vector2i) -> Dictionary:
	if demo == null or not is_instance_valid(demo):
		_fail_harness("Demo context invalid / Demo上下文无效", "The formal Demo must exist before dynamic access.", "size=%s" % viewport_size)
		return _invalid_context("invalid demo")
	var property_specs: Array[Dictionary] = [
		{"name": &"_runtime_initialized", "type": TYPE_BOOL},
		{"name": &"_tower_manager", "type": TYPE_OBJECT},
		{"name": &"_world_combat_visuals", "type": TYPE_OBJECT},
		{"name": &"_hero_card_controller", "type": TYPE_OBJECT},
		{"name": &"_hero_card_hud_input", "type": TYPE_OBJECT},
		{"name": &"_main_camera", "type": TYPE_OBJECT},
		{"name": &"_wave_elapsed_s", "type": TYPE_FLOAT},
		{"name": &"_spawned_enemy_count", "type": TYPE_INT},
		{"name": &"_wave_in_progress", "type": TYPE_BOOL},
	]
	for spec: Dictionary in property_specs:
		if not _has_property_type(demo, spec["name"], int(spec["type"])):
			_fail_harness("Pause property preflight failed / 暂停属性预检失败", "Every dynamic Demo property is reflected before it is read.", "property=%s" % spec["name"])
			return _invalid_context("missing property")
	var method_specs: Array[Dictionary] = [
		{"name": &"_build_enemy_path", "arguments": 0},
		{"name": &"_spawn_enemy", "arguments": 3},
		{"name": &"_start_next_wave", "arguments": 0},
		{"name": &"_find_enemy_record", "arguments": 1},
		{"name": &"_is_antibody_node_placement_allowed", "arguments": 1},
		{"name": &"get_run_global_status_registry", "arguments": 0},
		{"name": &"is_game_paused", "arguments": 0},
	]
	for spec: Dictionary in method_specs:
		if not _has_method_arity(demo, spec["name"], int(spec["arguments"])):
			_fail_harness("Pause method preflight failed / 暂停方法预检失败", "Every dynamic Demo method is reflected before it is called.", "method=%s" % spec["name"])
			return _invalid_context("missing method")
	if not bool(demo.get("_runtime_initialized")):
		_fail_harness("Demo runtime did not initialize / Demo运行时未初始化", "Pause evidence requires configured formal owners.", "size=%s" % viewport_size)
		return _invalid_context("runtime not initialized")
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var tower_manager: TowerManager = demo.get("_tower_manager") as TowerManager
	var world: WorldCombatVisuals = demo.get("_world_combat_visuals") as WorldCombatVisuals
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	var hero_hud: HeroCardHUDInputController = demo.get("_hero_card_hud_input") as HeroCardHUDInputController
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	var registry: GlobalStatusRegistry = demo.get_run_global_status_registry()
	if path == null or path.curve == null or path.curve.get_baked_length() <= TARGET_PROGRESS_PX or tower_manager == null or world == null or controller == null or hero_hud == null or camera == null or registry == null or not _is_finite_vector2(camera.position) or not _is_finite_vector2(camera.zoom):
		_fail_harness("Pause owner preflight failed / 暂停所有者预检失败", "Path, real owners, registry, and fixed camera must be concrete before setup.", "path=%s tower=%s world=%s controller=%s hero_hud=%s camera=%s registry=%s" % [path != null, tower_manager != null, world != null, controller != null, hero_hud != null, camera != null, registry != null])
		return _invalid_context("typed owner mismatch")
	if not _has_method_arity(tower_manager, &"create_tower", 1) or not _has_method_arity(world, &"get_projectiles_root", 0) or not _has_method_arity(controller, &"get_manager", 0) or not _has_method_arity(controller, &"preview_deploy", 1) or not _has_method_arity(controller, &"begin_deploy", 0) or not _has_method_arity(controller, &"confirm_deploy", 1) or not _has_method_arity(hero_hud, &"get_card_button", 0) or not _has_method_arity(registry, &"get_elapsed_seconds", 0):
		_fail_harness("Pause owner interface failed / 暂停所有者接口失败", "All future dynamic owner calls are reflected before setup.", "typed owner methods")
		return _invalid_context("owner method mismatch")
	var manager: HeroCardManager = controller.get_manager()
	if manager == null or not _has_method_arity(manager, &"get_hero", 0):
		_fail_harness("Pause Hero manager interface failed / 暂停英雄管理器接口失败", "The deployed Hero query must be reflected before it is read.", "manager=%s get_hero=%s" % [manager != null, manager != null and _has_method_arity(manager, &"get_hero", 0)])
		return _invalid_context("Hero manager interface mismatch")
	var gameplay_hud: Node = _find_unique_named_child(demo, &"Ch01GameplayHUD")
	var pause_button: Button = _find_unique_named_child(gameplay_hud, &"PauseResumeButton") as Button
	var build_button: Button = _find_unique_named_child(gameplay_hud, &"BuildAntibodyEmissionNodeButton") as Button
	var wave_button: Button = _find_unique_named_child(gameplay_hud, &"StartWaveButton") as Button
	if gameplay_hud == null or pause_button == null or build_button == null or wave_button == null:
		_fail_harness("Pause HUD node preflight failed / 暂停HUD节点预检失败", "Exactly one formal gameplay HUD and each named button are required.", "hud=%s pause=%s build=%s wave=%s" % [gameplay_hud != null, pause_button != null, build_button != null, wave_button != null])
		return _invalid_context("HUD lookup failed")
	if not _has_property_type(pause_button, &"text", TYPE_STRING) or not _has_property_type(pause_button, &"disabled", TYPE_BOOL) or not _has_property_type(build_button, &"disabled", TYPE_BOOL) or not _has_property_type(wave_button, &"disabled", TYPE_BOOL):
		_fail_harness("Pause HUD property preflight failed / 暂停HUD属性预检失败", "Every later HUD state read must have a concrete reflected type.", "pause_text=%s pause_disabled=%s build_disabled=%s wave_disabled=%s" % [_has_property_type(pause_button, &"text", TYPE_STRING), _has_property_type(pause_button, &"disabled", TYPE_BOOL), _has_property_type(build_button, &"disabled", TYPE_BOOL), _has_property_type(wave_button, &"disabled", TYPE_BOOL)])
		return _invalid_context("HUD property mismatch")
	var handler: Callable = Callable(demo, &"_on_pause_button_pressed")
	var wave_handler: Callable = Callable(demo, &"_on_wave_button_pressed")
	if not _has_signal_arity(pause_button, &"pressed", 0) or handler.get_argument_count() != 0 or not pause_button.pressed.is_connected(handler) or not _has_signal_arity(wave_button, &"pressed", 0) or wave_handler.get_argument_count() != 0 or not wave_button.pressed.is_connected(wave_handler):
		_fail_harness("Pause signal preflight failed / 暂停信号预检失败", "The exact zero-argument formal button handler must be connected before use.", "signal=pressed handler=%s" % handler)
		return _invalid_context("pause signal mismatch")
	return {"valid": true, "error": "", "demo": demo, "path": path, "tower_manager": tower_manager, "world": world, "controller": controller, "manager": manager, "hero_hud": hero_hud, "camera": camera, "registry": registry, "pause_button": pause_button, "build_button": build_button, "wave_button": wave_button}


func _audit_demo_process_mode_host(demo_host: Node, demo: Ch01DemoScene) -> bool:
	if demo_host == null or demo == null or demo.get_parent() != demo_host or process_mode != Node.PROCESS_MODE_ALWAYS or demo_host.process_mode != Node.PROCESS_MODE_PAUSABLE:
		_fail_harness("Pause process mode host audit failed / 暂停处理模式宿主审计失败", "The Always supervisor must observe a direct Pausable host whose Demo child does not inherit Always.", "supervisor=%s host=%s demo_parent=%s" % [process_mode, demo_host.process_mode if demo_host != null else -1, demo.get_parent().name if demo != null and demo.get_parent() != null else "<none>"])
		return false
	var effective_mode: Node.ProcessMode = _resolve_effective_process_mode(demo)
	if effective_mode != Node.PROCESS_MODE_PAUSABLE:
		_fail_harness("Pause Demo inherited Always / 暂停Demo继承了Always", "The tested Demo must resolve to PROCESS_MODE_PAUSABLE before any live setup can begin.", "effective_mode=%s host_mode=%s demo_mode=%s" % [effective_mode, demo_host.process_mode, demo.process_mode])
		return false
	return true


func _resolve_effective_process_mode(node: Node) -> Node.ProcessMode:
	var current: Node = node
	while current != null:
		if current.process_mode != Node.PROCESS_MODE_INHERIT:
			return current.process_mode
		current = current.get_parent()
	return Node.PROCESS_MODE_PAUSABLE


func _spawn_enemy(demo: Ch01DemoScene, profile: EnemyProfile, progress_px: float, key: StringName) -> EnemyCh01BilirubinSlime:
	if demo == null or profile == null or not profile.is_valid() or progress_px < 0.0 or key.is_empty():
		_fail_harness("Pause enemy spawn input failed / 暂停敌人生成输入失败", "The live target requires a valid formal profile and key.", "profile=%s progress=%.3f key=%s" % [profile != null, progress_px, key])
		return null
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	if path == null or path.curve == null or path.curve.get_baked_length() <= progress_px:
		_fail_harness("Pause enemy spawn path failed / 暂停敌人生成路径失败", "The live target progress must lie on the formal ordered path.", "progress=%.3f" % progress_px)
		return null
	var enemy: EnemyCh01BilirubinSlime = demo.call("_spawn_enemy", progress_px / path.curve.get_baked_length(), profile, key) as EnemyCh01BilirubinSlime
	await get_tree().process_frame
	if enemy == null or not is_instance_valid(enemy):
		_fail_harness("Pause enemy spawn failed / 暂停敌人生成失败", "The formal Demo spawn path must return a live target.", "key=%s" % key)
		return null
	return enemy


func _find_legal_tower_position_near_target(demo: Ch01DemoScene, target: EnemyCh01BilirubinSlime) -> Dictionary:
	if demo == null or target == null or not is_instance_valid(target) or not _has_method_arity(demo, &"_is_antibody_node_placement_allowed", 1) or TOWER_SEARCH_SEGMENTS <= 0:
		_fail_harness("Pause tower search preflight failed / 暂停塔搜索预检失败", "The formal placement query and a live Dense target are required before point search.", "demo=%s target=%s segments=%d" % [demo != null, target != null and is_instance_valid(target), TOWER_SEARCH_SEGMENTS])
		return {"valid": false, "error": "search preflight failed"}
	for radius: float in TOWER_SEARCH_RADII_PX:
		if not is_finite(radius) or radius <= 0.0:
			_fail_harness("Pause tower search radius invalid / 暂停塔搜索半径无效", "Every search radius must be finite and positive.", "radius=%s" % radius)
			return {"valid": false, "error": "invalid search radius"}
		for segment_index: int in TOWER_SEARCH_SEGMENTS:
			var angle: float = TAU * float(segment_index) / float(TOWER_SEARCH_SEGMENTS)
			var candidate: Vector2 = target.global_position + Vector2(cos(angle), sin(angle)) * radius
			if bool(demo.call("_is_antibody_node_placement_allowed", candidate)):
				return {"valid": true, "error": "", "point": candidate}
	_fail_harness("Pause tower search found no legal point / 暂停塔搜索未找到合法点", "No point around the Dense target passed the formal TowerPlacementValidator query.", "target=%s radii=%s segments=%d" % [target.global_position, TOWER_SEARCH_RADII_PX, TOWER_SEARCH_SEGMENTS])
	return {"valid": false, "error": "no legal point"}


func _deploy_hero(controller: HeroCardDemoController, anchor: Vector2) -> bool:
	if controller == null or not _is_finite_vector2(anchor):
		_fail_harness("Pause hero deployment preflight failed / 暂停英雄部署预检失败", "A formal controller and finite path anchor are required.", "controller=%s anchor=%s" % [controller != null, anchor])
		return false
	var preview: HeroCardPlacementResult = controller.preview_deploy(anchor)
	if preview == null or not preview.allowed:
		_fail_harness("Pause hero placement failed / 暂停英雄部署失败", "The fixture must use a legal formal placement result.", "anchor=%s" % anchor)
		return false
	return controller.begin_deploy() and controller.confirm_deploy(preview)


func _preflight_live_pause_interfaces(demo: Ch01DemoScene, target: EnemyCh01BilirubinSlime, tower: AntibodyEmissionNode, controller: HeroCardDemoController, manager: HeroCardManager, hero: HeroCardGrayboxActor, hero_hud: HeroCardHUDInputController, registry: GlobalStatusRegistry, pause_button: Button, build_button: Button, wave_button: Button, hero_button: Button) -> bool:
	if demo == null or target == null or tower == null or controller == null or manager == null or hero == null or hero_hud == null or registry == null or pause_button == null or build_button == null or wave_button == null or hero_button == null:
		_fail_harness("Pause live owner preflight failed / 暂停实时所有者预检失败", "Every live owner and HUD button must remain concrete after setup.", "live owner missing")
		return false
	if not _has_property_type(hero_button, &"disabled", TYPE_BOOL):
		_fail_harness("Pause Hero HUD property failed / 暂停英雄HUD属性失败", "The deployed Hero input state must be reflected before it is read.", "hero_disabled=%s" % _has_property_type(hero_button, &"disabled", TYPE_BOOL))
		return false
	if not _has_method_arity(demo, &"_find_enemy_record", 1) or not _has_method_arity(tower, &"get_cooldown_remaining", 0) or not _has_method_arity(tower, &"get_active_projectile_count", 0) or not _has_method_arity(tower, &"get_current_target", 0) or not _has_method_arity(controller, &"get_deploy_temporary_modifier_state", 0) or not _has_method_arity(controller, &"get_deploy_temporary_modifier_remaining_seconds", 0) or not _has_method_arity(controller, &"get_registered_enemy_count", 0) or not _has_method_arity(controller, &"get_bound_enemy", 0) or not _has_method_arity(hero, &"get_attack_cooldown_remaining", 0) or not _has_method_arity(hero_hud, &"is_gameplay_paused", 0) or not _has_method_arity(registry, &"get_elapsed_seconds", 0):
		_fail_harness("Pause live interface failed / 暂停实时接口失败", "Every live state read is reflected before snapshots begin.", "live method mismatch")
		return false
	return true


func _live_pause_prerequisites(demo: Ch01DemoScene, target: EnemyCh01BilirubinSlime, tower: AntibodyEmissionNode, controller: HeroCardDemoController, hero: HeroCardGrayboxActor, registry: GlobalStatusRegistry) -> bool:
	if demo == null or target == null or tower == null or controller == null or hero == null or registry == null:
		return false
	var record: Dictionary = demo.call("_find_enemy_record", target) as Dictionary
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	var projectiles: Dictionary = _read_projectile_samples(demo)
	var b2_remaining: float = controller.get_deploy_temporary_modifier_remaining_seconds()
	return not record.is_empty() and follow != null and bool(record.get("active", false)) and bool(demo.get("_wave_in_progress")) and float(demo.get("_wave_elapsed_s")) > 0.0 and int(demo.get("_spawned_enemy_count")) > 0 and controller.get_registered_enemy_count() > 0 and controller.get_bound_enemy() == target and tower.get_current_target() == target and tower.get_cooldown_remaining() > 0.0 and hero.get_attack_cooldown_remaining() > 0.0 and controller.get_deploy_temporary_modifier_state() == TemporaryModifierRuntime.EffectState.ACTIVE and is_finite(b2_remaining) and b2_remaining > 0.0 and is_finite(registry.get_elapsed_seconds()) and registry.get_elapsed_seconds() > 0.0 and bool(projectiles.get("valid", false))


func _capture_snapshot(demo: Ch01DemoScene, target: EnemyCh01BilirubinSlime, tower: AntibodyEmissionNode, controller: HeroCardDemoController, hero: HeroCardGrayboxActor, registry: GlobalStatusRegistry) -> Dictionary:
	if demo == null or target == null or tower == null or controller == null or hero == null or registry == null:
		return _invalid_snapshot("A required live owner is missing.")
	var record: Dictionary = demo.call("_find_enemy_record", target) as Dictionary
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	var world: WorldCombatVisuals = demo.get("_world_combat_visuals") as WorldCombatVisuals
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	if record.is_empty() or follow == null or world == null or camera == null:
		return _invalid_snapshot("A required formal record, world root, or camera is missing.")
	var projectile_samples: Dictionary = _read_projectile_samples(demo)
	if not bool(projectile_samples.get("valid", false)):
		return _invalid_snapshot(String(projectile_samples.get("error", "Projectile samples invalid.")))
	var values: Dictionary = {
		"enemy_progress": follow.progress,
		"wave_elapsed": demo.get("_wave_elapsed_s"),
		"wave_spawned": demo.get("_spawned_enemy_count"),
		"tower_cooldown": tower.get_cooldown_remaining(),
		"tower_projectiles": tower.get_active_projectile_count(),
		"hero_cooldown": hero.get_attack_cooldown_remaining(),
		"hero_b2_remaining": controller.get_deploy_temporary_modifier_remaining_seconds(),
		"registry_elapsed": registry.get_elapsed_seconds(),
		"projectile_samples": projectile_samples.get("value"),
		"camera_position": camera.position,
		"camera_zoom": camera.zoom,
	}
	var validation_error: String = _validate_snapshot_values(values)
	if not validation_error.is_empty():
		return _invalid_snapshot(validation_error)
	return {"valid": true, "error": "", "values": values}


func _snapshot_advanced(before: Dictionary, after: Dictionary) -> Dictionary:
	if not _snapshot_is_valid(before) or not _snapshot_is_valid(after):
		return {"valid": false, "channels": {}}
	var first: Dictionary = before["values"] as Dictionary
	var second: Dictionary = after["values"] as Dictionary
	return {"valid": true, "channels": {
		"enemy": not is_equal_approx(float(first["enemy_progress"]), float(second["enemy_progress"])),
		"wave": float(second["wave_elapsed"]) > float(first["wave_elapsed"]) and int(second["wave_spawned"]) >= int(first["wave_spawned"]),
		"tower": not is_equal_approx(float(first["tower_cooldown"]), float(second["tower_cooldown"])),
		"hero": not is_equal_approx(float(first["hero_cooldown"]), float(second["hero_cooldown"])),
		"b2": float(second["hero_b2_remaining"]) < float(first["hero_b2_remaining"]),
		"b3": float(second["registry_elapsed"]) > float(first["registry_elapsed"]),
		"projectiles": _projectiles_advanced(first["projectile_samples"] as Array, second["projectile_samples"] as Array, int(first["tower_projectiles"]), int(second["tower_projectiles"])),
		"camera": _camera_unchanged(first, second),
	}}


func _snapshot_frozen(before: Dictionary, frozen: Dictionary) -> Dictionary:
	if not _snapshot_is_valid(before) or not _snapshot_is_valid(frozen):
		return {"valid": false, "channels": {}}
	var first: Dictionary = before["values"] as Dictionary
	var second: Dictionary = frozen["values"] as Dictionary
	return {"valid": true, "channels": {
		"enemy": is_equal_approx(float(first["enemy_progress"]), float(second["enemy_progress"])),
		"wave": is_equal_approx(float(first["wave_elapsed"]), float(second["wave_elapsed"])) and int(first["wave_spawned"]) == int(second["wave_spawned"]),
		"tower": is_equal_approx(float(first["tower_cooldown"]), float(second["tower_cooldown"])) and int(first["tower_projectiles"]) == int(second["tower_projectiles"]),
		"hero": is_equal_approx(float(first["hero_cooldown"]), float(second["hero_cooldown"])),
		"b2": is_equal_approx(float(first["hero_b2_remaining"]), float(second["hero_b2_remaining"])),
		"b3": is_equal_approx(float(first["registry_elapsed"]), float(second["registry_elapsed"])),
		"projectiles": _projectiles_frozen(first["projectile_samples"] as Array, second["projectile_samples"] as Array),
		"camera": _camera_unchanged(first, second),
	}}


func _all_channels(result: Dictionary) -> bool:
	if not bool(result.get("valid", false)):
		return false
	var channels: Dictionary = result.get("channels", {}) as Dictionary
	for name: StringName in [&"enemy", &"wave", &"tower", &"hero", &"b2", &"b3", &"projectiles", &"camera"]:
		if not channels.has(name) or not bool(channels[name]):
			return false
	return true


func _read_projectile_samples(demo: Ch01DemoScene) -> Dictionary:
	if demo == null or not _has_property_type(demo, &"_world_combat_visuals", TYPE_OBJECT):
		return {"valid": false, "error": "WorldCombatVisuals property is unavailable."}
	var world: WorldCombatVisuals = demo.get("_world_combat_visuals") as WorldCombatVisuals
	if world == null or not _has_method_arity(world, &"get_projectiles_root", 0):
		return {"valid": false, "error": "WorldCombatVisuals projectile root interface is unavailable."}
	var root: Node2D = world.get_projectiles_root()
	if root == null:
		return {"valid": false, "error": "Projectiles root is unavailable."}
	var samples: Array[Dictionary] = []
	for child: Node in root.get_children():
		if not child is Node2D:
			return {"valid": false, "error": "Projectiles root contains a non-Node2D child."}
		var projectile: Node2D = child as Node2D
		if projectile.get_instance_id() <= 0 or not _is_finite_vector2(projectile.global_position):
			return {"valid": false, "error": "Projectile sample is invalid."}
		samples.append({"id": projectile.get_instance_id(), "position": projectile.global_position})
	if samples.is_empty():
		return {"valid": false, "error": "No live projectile sample exists for the claimed Pause matrix."}
	return {"valid": true, "error": "", "value": samples}


func _projectiles_advanced(first: Array, second: Array, first_active_count: int, second_active_count: int) -> bool:
	if first.is_empty() or second.is_empty() or first_active_count < 0 or second_active_count < 0:
		return false
	if first_active_count != second_active_count or _projectile_instance_set_changed(first, second):
		return true
	for initial: Dictionary in first:
		for later: Dictionary in second:
			if int(initial["id"]) == int(later["id"]) and initial["position"] != later["position"]:
				return true
	return false


func _projectile_instance_set_changed(first: Array, second: Array) -> bool:
	if first.size() != second.size():
		return true
	var first_ids: Dictionary = {}
	var second_ids: Dictionary = {}
	for sample: Dictionary in first:
		if not sample.has("id") or typeof(sample["id"]) != TYPE_INT or int(sample["id"]) <= 0:
			return false
		first_ids[int(sample["id"])] = true
	for sample: Dictionary in second:
		if not sample.has("id") or typeof(sample["id"]) != TYPE_INT or int(sample["id"]) <= 0:
			return false
		second_ids[int(sample["id"])] = true
	if first_ids.size() != first.size() or second_ids.size() != second.size():
		return false
	return first_ids != second_ids


func _projectiles_frozen(first: Array, second: Array) -> bool:
	if first.is_empty() or first.size() != second.size():
		return false
	for initial: Dictionary in first:
		var matched: bool = false
		for later: Dictionary in second:
			if int(initial["id"]) == int(later["id"]) and initial["position"] == later["position"]:
				matched = true
				break
		if not matched:
			return false
	return true


func _camera_unchanged(first: Dictionary, second: Dictionary) -> bool:
	return first["camera_position"] == second["camera_position"] and first["camera_zoom"] == second["camera_zoom"]


func _validate_snapshot_values(values: Dictionary) -> String:
	for key: StringName in [&"enemy_progress", &"wave_elapsed", &"tower_cooldown", &"hero_cooldown", &"hero_b2_remaining", &"registry_elapsed"]:
		if not values.has(key) or typeof(values[key]) != TYPE_FLOAT or not is_finite(float(values[key])) or float(values[key]) < 0.0:
			return "Invalid finite non-negative float: %s" % key
	for key: StringName in [&"wave_spawned", &"tower_projectiles"]:
		if not values.has(key) or typeof(values[key]) != TYPE_INT or int(values[key]) < 0:
			return "Invalid non-negative integer: %s" % key
	if not values.has("camera_position") or not values["camera_position"] is Vector2 or not _is_finite_vector2(values["camera_position"] as Vector2):
		return "Invalid camera position."
	if not values.has("camera_zoom") or not values["camera_zoom"] is Vector2 or not _is_finite_vector2(values["camera_zoom"] as Vector2):
		return "Invalid camera zoom."
	if not values.has("projectile_samples") or not values["projectile_samples"] is Array or (values["projectile_samples"] as Array).is_empty():
		return "Invalid projectile samples."
	return ""


func _capture_root_window(viewport_size: Vector2i, filename: String) -> bool:
	var window: Window = get_window()
	if window == null or _output_directory.is_empty() or filename.is_empty() or window.size != viewport_size or Vector2i(get_viewport().get_visible_rect().size.round()) != viewport_size:
		_fail_harness("Pause root capture preflight failed / 暂停根窗口捕获预检失败", "Only the actual requested-size root Window may supply evidence.", "window=%s expected=%s output=%s filename=%s" % [window.size if window != null else Vector2i.ZERO, viewport_size, _output_directory, filename])
		return false
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != viewport_size:
		_fail_harness("Pause root capture image failed / 暂停根窗口捕获图像失败", "A non-empty root-Window image at the requested size is required.", "size=%s expected=%s" % [image.get_size() if image != null else Vector2i.ZERO, viewport_size])
		return false
	var output_path: String = _output_directory.path_join(filename)
	if image.save_png(output_path) != OK:
		_fail_harness("Pause root capture save failed / 暂停根窗口捕获保存失败", "The raw root-Window image must be saved to stable evidence storage.", "path=%s" % output_path)
		return false
	var reread: Image = Image.load_from_file(output_path)
	if reread == null or reread.is_empty() or reread.get_size() != viewport_size:
		_fail_harness("Pause root capture read-back failed / 暂停根窗口捕获回读失败", "The saved original must reopen at its requested dimensions.", "path=%s" % output_path)
		return false
	return true


func _write_snapshot_ledger(viewport_size: Vector2i, before: Dictionary, advanced: Dictionary, frozen: Dictionary, resumed: Dictionary) -> void:
	if _output_directory.is_empty():
		_fail_harness("Pause ledger output failed / 暂停快照输出失败", "A stable output directory is required before writing evidence.", "empty output directory")
		return
	var payload: Dictionary = {"task_id": TASK_ID, "viewport_size": viewport_size, "before": before, "advanced": advanced, "frozen": frozen, "resumed": resumed, "results": _results}
	var file: FileAccess = FileAccess.open(_output_directory.path_join("pause_snapshots_%dx%d.json" % [viewport_size.x, viewport_size.y]), FileAccess.WRITE)
	if file == null:
		_fail_harness("Pause ledger write failed / 暂停快照写入失败", "The later GUI run must preserve structured snapshots.", "size=%s" % viewport_size)
		return
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()


func _find_unique_named_child(root: Node, node_name: StringName) -> Node:
	if root == null or node_name.is_empty():
		return null
	var matches: Array[Node] = []
	for node: Node in root.find_children(String(node_name), "", true, false):
		if node.name == node_name:
			matches.append(node)
	return matches[0] if matches.size() == 1 else null


func _has_property_type(object: Object, property_name: StringName, expected_type: int) -> bool:
	if object == null or property_name.is_empty():
		return false
	for property_spec: Dictionary in object.get_property_list():
		if StringName(property_spec.get("name", "")) == property_name:
			return int(property_spec.get("type", TYPE_NIL)) == expected_type
	return false


func _has_method_arity(object: Object, method_name: StringName, expected_arguments: int) -> bool:
	if object == null or method_name.is_empty():
		return false
	for method_spec: Dictionary in object.get_method_list():
		if StringName(method_spec.get("name", "")) == method_name:
			return (method_spec.get("args", []) as Array).size() == expected_arguments
	return false


func _has_signal_arity(object: Object, signal_name: StringName, expected_arguments: int) -> bool:
	if object == null or signal_name.is_empty():
		return false
	for signal_spec: Dictionary in object.get_signal_list():
		if StringName(signal_spec.get("name", "")) == signal_name:
			return (signal_spec.get("args", []) as Array).size() == expected_arguments
	return false


func _is_finite_vector2(value: Vector2) -> bool:
	return is_finite(value.x) and is_finite(value.y)


func _wait_until(predicate: Callable, max_frames: int) -> bool:
	if predicate.is_null() or max_frames <= 0:
		return false
	for _frame: int in max_frames:
		if predicate.call():
			return true
		await get_tree().process_frame
	return false


func _wait_frames(frame_count: int) -> void:
	for _frame: int in frame_count:
		await get_tree().process_frame


func _snapshot_is_valid(snapshot: Dictionary) -> bool:
	return bool(snapshot.get("valid", false)) and snapshot.get("values") is Dictionary and not _fatal_harness_error


func _is_context_valid(context: Dictionary) -> bool:
	return bool(context.get("valid", false)) and not _fatal_harness_error


func _invalid_context(error_text: String) -> Dictionary:
	return {"valid": false, "error": error_text}


func _invalid_snapshot(error_text: String) -> Dictionary:
	_fail_harness("Pause snapshot failed / 暂停快照失败", "A complete typed, finite, non-empty snapshot is mandatory.", error_text)
	return {"valid": false, "error": error_text, "values": {}}


func _cleanup_context(context: Dictionary) -> void:
	var demo_host: Node = context.get("demo_host") as Node
	var demo: Node = context.get("demo") as Node
	var pause_button: Button = context.get("pause_button") as Button
	if demo != null and is_instance_valid(demo) and _has_method_arity(demo, &"is_game_paused", 0) and bool(demo.call("is_game_paused")) and pause_button != null and is_instance_valid(pause_button):
		pause_button.pressed.emit()
		await get_tree().process_frame
	if demo_host != null and is_instance_valid(demo_host):
		demo_host.queue_free()
	elif demo != null and is_instance_valid(demo):
		demo.queue_free()
	await get_tree().process_frame


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARGUMENT_PREFIX):
			var directory: String = argument.trim_prefix(OUTPUT_ARGUMENT_PREFIX)
			if not directory.is_empty() and DirAccess.dir_exists_absolute(directory):
				return directory
	return ""


func _assert_result(title: String, passed: bool, basis: String, detail: String, not_proven: String) -> void:
	_results.append({"title": title, "passed": passed, "basis": basis, "detail": detail, "not_proven": not_proven})
	if not passed:
		_fail_harness(title, basis, detail)


func _fail_harness(title: String, basis: String, detail: String) -> void:
	_fatal_harness_error = true
	push_error("%s | %s | %s" % [title, basis, detail])


func _finish() -> void:
	var failures: int = 0
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			failures += 1
	print("%s results=%d failures=%d fatal=%s" % [TASK_ID, _results.size(), failures, _fatal_harness_error])
	get_tree().quit(1 if _fatal_harness_error or failures > 0 else 0)

