extends Node

## Independent root-Window validation for B3.5 terminal cleanup. The fixture
## only invokes formal Demo lifecycle entries and observes their live owners.

const OUTPUT_ARG_PREFIX: String = "--ch01-b3-05c-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const DENSE_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres")
const VIEWPORT_SIZES: Array[Vector2i] = [Vector2i(1536, 864), Vector2i(960, 540)]
const HERO_DEPLOY_PROGRESS: float = 1900.0
const TARGET_PROGRESS: float = 1935.0
const MAX_WAIT_FRAMES: int = 360

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _fatal_error: String = ""


class EvidenceOverlay:
	extends CanvasLayer

	var _label: Label

	func _ready() -> void:
		layer = 120
		process_mode = Node.PROCESS_MODE_ALWAYS
		_label = Label.new()
		_label.position = Vector2(14.0, 14.0)
		_label.add_theme_font_size_override("font_size", 16)
		_label.add_theme_color_override("font_color", Color.WHITE)
		_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_label.add_theme_constant_override("outline_size", 2)
		add_child(_label)

	func set_text(title: String, detail: String) -> void:
		_label.text = "B3.5 TERMINAL CLEANUP / 终局清理验证\n%s\n%s" % [title, detail]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable terminal evidence directory is writable / 终局稳定证据目录可写", output_ready, "The output directory is opened before a Demo instance exists.", "output=%s" % _output_dir, "This does not prove terminal cleanup.")
	if output_ready:
		for viewport_size: Vector2i in VIEWPORT_SIZES:
			for clear_reason: StringName in [TemporaryStatModifier.CLEAR_REASON_VICTORY, TemporaryStatModifier.CLEAR_REASON_DEFEAT, TemporaryStatModifier.CLEAR_REASON_RUN_RESTART, TemporaryStatModifier.CLEAR_REASON_SCENE_UNLOAD]:
				await _validate_terminal_path(viewport_size, clear_reason)
				if not _fatal_error.is_empty():
					break
			if _fatal_error.is_empty():
				await _validate_fresh_run_defaults(viewport_size)
			if not _fatal_error.is_empty():
				break
	var report_written: bool = output_ready and _write_report()
	var passed: bool = output_ready and report_written and _fatal_error.is_empty() and _failure_count() == 0
	print("CH01_B3_05C_TERMINAL_CLEANUP_RUNTIME_VALIDATION tests=%d pass=%d fail=%d fatal=%s" % [_results.size(), _pass_count(), _failure_count(), _fatal_error])
	get_tree().quit(0 if passed else 1)


func _validate_terminal_path(viewport_size: Vector2i, clear_reason: StringName) -> void:
	var context: Dictionary = await _create_demo_context(viewport_size)
	if not _context_ready(context):
		await _cleanup_context(context)
		return
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var overlay: EvidenceOverlay = context.get("overlay") as EvidenceOverlay
	var active: Dictionary = await _create_live_terminal_state(context)
	if not bool(active.get("valid", false)):
		_fail("Live terminal prerequisite failed / 终局活跃前置失败", String(active.get("error", "unknown")))
		await _cleanup_context(context)
		return
	var before: Dictionary = _snapshot_terminal_owners(context)
	if not bool(before.get("valid", false)):
		_fail("Terminal before-snapshot failed / 终局前快照失败", String(before.get("error", "unknown")))
		await _cleanup_context(context)
		return
	if overlay != null:
		overlay.set_text("BEFORE %s / 清理前" % clear_reason, "Live projectile, B2 buff, B3 effect / 活跃投射物、B2增益、B3状态")
	await _capture_root_viewport(viewport_size, "%s_before_%dx%d.png" % [clear_reason, viewport_size.x, viewport_size.y])
	if not _fatal_error.is_empty():
		await _cleanup_context(context)
		return
	var entry_called: bool = _invoke_terminal_entry(demo, clear_reason)
	await _wait_frames(4)
	var after: Dictionary = _snapshot_terminal_owners(context)
	var cleared: bool = entry_called and _terminal_snapshot_cleared(after, clear_reason)
	if clear_reason == TemporaryStatModifier.CLEAR_REASON_SCENE_UNLOAD:
		cleared = entry_called and bool(after.get("demo_released", false)) and int(after.get("registered_effects", -1)) == 0 and not get_tree().paused
	if overlay != null:
		overlay.set_text("AFTER %s / 清理后" % clear_reason, "effects=%d projectiles=%d impact_vfx=%d" % [int(after.get("registered_effects", -1)), int(after.get("projectiles", -1)), int(after.get("impact_vfx", -1))])
	await _capture_root_viewport(viewport_size, "%s_after_%dx%d.png" % [clear_reason, viewport_size.x, viewport_size.y])
	_assert_result("%s clears active terminal runtime / %s清理活跃终局运行态" % [clear_reason, clear_reason], cleared, "Formal Demo terminal entry is invoked only after an independently observed active projectile, B2 modifier, B3 effect, registry target, and bound Hero are present.", "before=%s after=%s" % [before, after], "This does not create a player-facing Restart or Exit control.")
	await _cleanup_context(context)


func _validate_fresh_run_defaults(viewport_size: Vector2i) -> void:
	var context: Dictionary = await _create_demo_context(viewport_size)
	if not _context_ready(context):
		await _cleanup_context(context)
		return
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var controller: HeroCardDemoController = context.get("controller") as HeroCardDemoController
	var registry: GlobalStatusRegistry = context.get("registry") as GlobalStatusRegistry
	var clean: bool = demo != null and controller != null and registry != null and int(demo.get("_energy")) == 100 and int(demo.get("_base_hp")) == 10 and int(demo.get_base_current_armor()) == 3 and int(demo.get("_current_wave_index")) == -1 and not bool(demo.get("_wave_in_progress")) and registry.get_registered_effect_count() == 0 and controller.get_manager_state_name() == &"ready" and _world_child_count(context, &"projectiles") == 0 and _world_child_count(context, &"impact_vfx") == 0
	_assert_result("Fresh scene starts without prior-run terminal residue / 新场景不继承上一局终局残留", clean, "A separately instantiated formal Demo supplies its own energy, core, wave, Hero-card, world-visual, and run-registry owners.", "energy=%d hp=%d armor=%d wave=%d effects=%d hero=%s projectiles=%d vfx=%d" % [int(demo.get("_energy")) if demo != null else -1, int(demo.get("_base_hp")) if demo != null else -1, demo.get_base_current_armor() if demo != null else -1, int(demo.get("_current_wave_index")) if demo != null else -2, registry.get_registered_effect_count() if registry != null else -1, controller.get_manager_state_name() if controller != null else &"missing", _world_child_count(context, &"projectiles"), _world_child_count(context, &"impact_vfx")], "This does not prove a player-facing Restart button exists.")
	await _cleanup_context(context)


func _create_live_terminal_state(context: Dictionary) -> Dictionary:
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var controller: HeroCardDemoController = context.get("controller") as HeroCardDemoController
	var path: Path2D = context.get("path") as Path2D
	var tower_manager: TowerManager = context.get("tower_manager") as TowerManager
	if demo == null or controller == null or path == null or path.curve == null or tower_manager == null:
		return {"valid": false, "error": "Demo owners are unavailable."}
	var target: EnemyCh01BilirubinSlime = demo.call("_spawn_enemy", TARGET_PROGRESS / path.curve.get_baked_length(), DENSE_PROFILE, &"b3_05c_terminal_target") as EnemyCh01BilirubinSlime
	var deploy_result: HeroCardPlacementResult = controller.preview_deploy(path.curve.sample_baked(HERO_DEPLOY_PROGRESS))
	var hero_deployed: bool = controller.begin_deploy() and deploy_result != null and deploy_result.allowed and controller.confirm_deploy(deploy_result)
	var tower: AntibodyEmissionNode = tower_manager.create_tower(target.global_position + Vector2(-110.0, 0.0)) if target != null else null
	var b3_applied: bool = demo.apply_debug_tower_attack_damage_effect()
	var ready: bool = await _wait_until(func() -> bool:
		return target != null and is_instance_valid(target) and hero_deployed and tower != null and is_instance_valid(tower) and controller.get_bound_enemy() == target and controller.get_deploy_temporary_modifier_state() == TemporaryModifierRuntime.EffectState.ACTIVE and int(context.get("registry").get_registered_effect_count()) > 0 and _world_child_count(context, &"projectiles") > 0
	, MAX_WAIT_FRAMES)
	return {"valid": ready, "error": "target=%s hero=%s tower=%s bound=%s b2=%s effects=%d projectiles=%d" % [target != null, hero_deployed, tower != null, controller.get_bound_enemy() == target, controller.get_deploy_temporary_modifier_state(), int(context.get("registry").get_registered_effect_count()), _world_child_count(context, &"projectiles")]}


func _invoke_terminal_entry(demo: Ch01DemoScene, clear_reason: StringName) -> bool:
	if demo == null or not is_instance_valid(demo):
		return false
	match clear_reason:
		TemporaryStatModifier.CLEAR_REASON_VICTORY:
			demo.call("_trigger_victory")
		TemporaryStatModifier.CLEAR_REASON_DEFEAT:
			demo.call("_trigger_defeat")
		TemporaryStatModifier.CLEAR_REASON_RUN_RESTART:
			return demo.clear_runtime_state_for_restart()
		TemporaryStatModifier.CLEAR_REASON_SCENE_UNLOAD:
			demo.queue_free()
			return true
		_:
			return false
	return true


func _snapshot_terminal_owners(context: Dictionary) -> Dictionary:
	var registry: GlobalStatusRegistry = context.get("registry") as GlobalStatusRegistry
	if registry == null:
		return {"valid": false, "error": "Registry is unavailable."}
	var raw_demo: Variant = context.get("demo")
	if not is_instance_valid(raw_demo):
		return {
			"valid": true,
			"demo_released": true,
			"registered_effects": registry.get_registered_effect_count(),
			"projectiles": 0,
			"impact_vfx": 0,
			"bound": false,
			"registered_enemies": 0,
			"tower_enabled": false,
			"hero_enabled": false,
			"build_disabled": true,
			"hero_input_disabled": true,
			"enemy_records": 0,
		}
	var demo: Ch01DemoScene = raw_demo as Ch01DemoScene
	if demo == null:
		return {"valid": false, "error": "Demo owner has the wrong type."}
	var controller: HeroCardDemoController = context.get("controller") as HeroCardDemoController
	var tower_manager: TowerManager = context.get("tower_manager") as TowerManager
	var build_button: Button = context.get("build_button") as Button
	var hero_hud: HeroCardHUDInputController = context.get("hero_hud") as HeroCardHUDInputController
	return {
		"valid": true,
		"demo_released": false,
		"registered_effects": registry.get_registered_effect_count(),
		"projectiles": _world_child_count(context, &"projectiles"),
		"impact_vfx": _world_child_count(context, &"impact_vfx"),
		"bound": controller != null and controller.get_bound_enemy() != null,
		"registered_enemies": controller.get_registered_enemy_count() if controller != null else -1,
		"tower_enabled": tower_manager != null and tower_manager.is_enabled(),
		"hero_enabled": controller != null and controller.is_enabled(),
		"build_disabled": build_button != null and build_button.disabled,
		"hero_input_disabled": hero_hud != null and hero_hud.get_card_button() != null and hero_hud.get_card_button().disabled,
		"tower_preview_active": bool(demo.call("_is_placement_preview_active")),
		"hero_deploy_pending": hero_hud != null and hero_hud.is_deploying(),
		"enemy_records": (demo.get("_enemy_records") as Array).size(),
	}


func _terminal_snapshot_cleared(snapshot: Dictionary, clear_reason: StringName) -> bool:
	var inputs_cleared: bool = not bool(snapshot.get("tower_preview_active", true)) and not bool(snapshot.get("hero_deploy_pending", true)) and bool(snapshot.get("hero_input_disabled", false))
	if clear_reason != TemporaryStatModifier.CLEAR_REASON_RUN_RESTART:
		inputs_cleared = inputs_cleared and bool(snapshot.get("build_disabled", false))
	return bool(snapshot.get("valid", false)) and not bool(snapshot.get("demo_released", false)) and int(snapshot.get("registered_effects", -1)) == 0 and int(snapshot.get("projectiles", -1)) == 0 and int(snapshot.get("impact_vfx", -1)) == 0 and not bool(snapshot.get("bound", true)) and int(snapshot.get("registered_enemies", -1)) == 0 and not bool(snapshot.get("tower_enabled", true)) and not bool(snapshot.get("hero_enabled", true)) and inputs_cleared and int(snapshot.get("enemy_records", -1)) == 0 and not get_tree().paused


func _create_demo_context(viewport_size: Vector2i) -> Dictionary:
	var window: Window = get_window()
	if window == null:
		return {}
	get_tree().paused = false
	window.size = viewport_size
	var demo_host: Node = Node.new()
	demo_host.name = "TerminalValidationDemoHost"
	demo_host.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(demo_host)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if demo == null:
		demo_host.queue_free()
		return {}
	demo_host.add_child(demo)
	var overlay: EvidenceOverlay = EvidenceOverlay.new()
	overlay.name = "TerminalCleanupEvidenceOverlay"
	add_child(overlay)
	await _wait_frames(3)
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var tower_manager: TowerManager = demo.get("_tower_manager") as TowerManager
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	var hero_hud: HeroCardHUDInputController = demo.get("_hero_card_hud_input") as HeroCardHUDInputController
	var registry: GlobalStatusRegistry = demo.get_run_global_status_registry()
	var build_button: Button = demo.get("_build_button") as Button
	return {"demo_host": demo_host, "demo": demo, "overlay": overlay, "path": path, "tower_manager": tower_manager, "controller": controller, "hero_hud": hero_hud, "registry": registry, "build_button": build_button}


func _context_ready(context: Dictionary) -> bool:
	return context.has("demo") and context.get("demo") is Ch01DemoScene and context.get("path") is Path2D and context.get("tower_manager") is TowerManager and context.get("controller") is HeroCardDemoController and context.get("hero_hud") is HeroCardHUDInputController and context.get("registry") is GlobalStatusRegistry and context.get("build_button") is Button


func _world_child_count(context: Dictionary, layer: StringName) -> int:
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null or not is_instance_valid(demo):
		return 0
	var world: WorldCombatVisuals = demo.get("_world_combat_visuals") as WorldCombatVisuals
	if world == null or not is_instance_valid(world):
		return -1
	var root: Node2D = world.get_projectiles_root() if layer == &"projectiles" else world.get_impact_vfx_root()
	return root.get_child_count() if root != null and is_instance_valid(root) else -1


func _capture_root_viewport(viewport_size: Vector2i, filename: String) -> void:
	if OS.has_feature("headless") or DisplayServer.get_name().to_lower() == "headless" or RenderingServer.get_video_adapter_name().to_lower().contains("dummy"):
		_fail("Real GUI Compatibility root Window is unavailable / 真实GUI Compatibility根窗口不可用", "Headless or dummy rendering cannot supply B3.5 viewport evidence.")
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport_size and image.save_png(path) == OK
	var reread: Image = Image.load_from_file(path) if saved else Image.new()
	if not saved or reread.is_empty() or reread.get_size() != viewport_size:
		_fail("Root Window capture failed / 根窗口截图失败", "filename=%s saved=%s size=%s" % [filename, saved, reread.get_size()])


func _cleanup_context(context: Dictionary) -> void:
	get_tree().paused = false
	var overlay: Node = context.get("overlay") as Node
	if overlay != null and is_instance_valid(overlay):
		overlay.queue_free()
	var demo_host: Node = context.get("demo_host") as Node
	if demo_host != null and is_instance_valid(demo_host):
		demo_host.queue_free()
	await _wait_frames(3)


func _wait_until(predicate: Callable, max_frames: int) -> bool:
	if not predicate.is_valid() or predicate.get_argument_count() != 0:
		return false
	for _index: int in max_frames:
		if bool(predicate.call()):
			return true
		await get_tree().process_frame
	return bool(predicate.call())


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX)
	return ""


func _assert_result(target: String, passed: bool, basis: String, evidence: String, does_not_prove: String) -> void:
	_results.append({"acceptance_target": target, "passed": passed, "independent_basis": basis, "output_evidence": evidence, "does_not_prove": does_not_prove})
	print("%s: %s :: %s" % ["PASS" if passed else "FAIL", target, evidence])


func _fail(target: String, evidence: String) -> void:
	if _fatal_error.is_empty():
		_fatal_error = "%s :: %s" % [target, evidence]
	_assert_result(target, false, "Fail-closed validation harness.", evidence, "No later terminal path is claimed after a fatal setup or viewport error.")


func _pass_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("passed", false)):
			count += 1
	return count


func _failure_count() -> int:
	return _results.size() - _pass_count()


func _write_report() -> bool:
	if _output_dir.is_empty():
		return false
	var file: FileAccess = FileAccess.open(_output_dir.path_join("terminal_cleanup_results.json"), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"results": _results, "fatal_error": _fatal_error}, "\t"))
	file.close()
	return true

