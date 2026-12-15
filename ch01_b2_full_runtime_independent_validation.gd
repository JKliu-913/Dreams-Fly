extends Node

## Independent B2 acceptance validation. It observes the formal Demo owner chain
## and never writes a Hero target or temporary-effect state directly.

const TASK_ID: String = "CH01-B2-04-FULL-RUNTIME-INDEPENDENT-VALIDATION"
const OUTPUT_ARG_PREFIX: String = "--ch01-b2-full-runtime-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const ENEMY_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const VIEWPORT_SIZES: Array[Vector2i] = [Vector2i(1536, 864), Vector2i(960, 540)]
const HERO_PROGRESS: float = 1900.0
const TARGET_PROGRESS_OFFSET: float = 170.0
const F02_WAIT_FRAME_LIMIT: int = 120

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []


class EvidenceOverlay:
	extends CanvasLayer

	var _label: Label

	func _ready() -> void:
		layer = 120
		_label = Label.new()
		_label.position = Vector2(14.0, 14.0)
		_label.add_theme_font_size_override("font_size", 16)
		_label.add_theme_color_override("font_color", Color.WHITE)
		_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_label.add_theme_constant_override("outline_size", 2)
		add_child(_label)

	func show_state(title: String, detail: String) -> void:
		_label.text = "INDEPENDENT VALIDATION / 独立验证\n%s\n%s" % [title, detail]


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result(
		"Stable independent-validation directory is writable / 稳定独立验证目录可写",
		output_ready,
		"The configured stable evidence directory is opened before formal Demo instances are created.",
		"output=%s" % _output_dir,
		"Directory access does not prove B2 runtime behavior."
	)
	if output_ready:
		await _validate_timeline_and_negative_cases(Vector2i(1536, 864))
		await _validate_timeline_and_negative_cases(Vector2i(960, 540))
		await _validate_redeploy_isolation_and_death()
		await _validate_battle_clear_paths()
		await _validate_scene_unload_and_restart_contract()
		await _validate_coordinator_bound_f02(Vector2i(1536, 864))
		await _validate_coordinator_bound_f02(Vector2i(960, 540))
	var reports_written: bool = output_ready and _write_reports()
	var passed: bool = output_ready and reports_written and _failure_count() == 0
	print("CH01_B2_FULL_RUNTIME_INDEPENDENT_VALIDATION tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_timeline_and_negative_cases(viewport_size: Vector2i) -> void:
	var context: Dictionary = await _create_demo_context(viewport_size)
	var controller: HeroCardDemoController = context.get("controller") as HeroCardDemoController
	var hud: HeroCardHUDInputController = context.get("hud") as HeroCardHUDInputController
	var overlay: EvidenceOverlay = context.get("overlay") as EvidenceOverlay
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if controller == null or viewport == null:
		_assert_result("Formal Demo timeline context is available / 正式Demo时间线上下文可用", false, "A live formal Demo controller and viewport are required.", "controller=%s viewport=%s" % [controller, viewport], "No B2 timing conclusion is possible.")
		_cleanup_context(context)
		return
	var path: Path2D = context.get("path") as Path2D
	var hero_anchor: Vector2 = _hero_anchor(path)
	var invalid_result: HeroCardPlacementResult = controller.preview_deploy(Vector2(-1000.0, -1000.0))
	var invalid_attempt: bool = controller.begin_deploy() and not controller.confirm_deploy(invalid_result)
	var no_effect_after_invalid: bool = controller.get_manager().get_hero() == null and controller.get_manager_state_name() == &"ready" and not _hud_status_visible(hud)
	_assert_result(
		"Invalid deployment never triggers B2 / 非法部署绝不触发B2",
		invalid_attempt and no_effect_after_invalid,
		"Formal placement confirmation is invoked with a rejected result; Manager state, Hero existence, and HUD status are then read separately.",
		"attempt=%s state=%s hero=%s hud=%s" % [invalid_attempt, controller.get_manager_state_name(), controller.get_manager().get_hero() != null, _hud_status_visible(hud)],
		"This does not test every map placement reason."
	)
	var cancelled: bool = controller.begin_deploy() and controller.cancel_pending()
	_assert_result(
		"Cancelled deployment never triggers B2 / 取消部署绝不触发B2",
		cancelled and controller.get_manager().get_hero() == null and controller.get_manager_state_name() == &"ready" and not _hud_status_visible(hud),
		"The formal begin/cancel API owns the pending card state; no Hero or feedback node is manually changed.",
		"cancelled=%s state=%s hero=%s hud=%s" % [cancelled, controller.get_manager_state_name(), controller.get_manager().get_hero() != null, _hud_status_visible(hud)],
		"This does not validate player input bindings."
	)
	var deployed: bool = _deploy_hero(controller, hero_anchor)
	var hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if deployed else null
	var visual: MacrophageShooterRuntimeActor = controller.get_visual_binder().get_visual_actor() if controller.get_visual_binder() != null else null
	var pending: bool = hero != null and hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.PENDING and is_equal_approx(hero.get_effective_attack_interval_seconds(), 0.8) and not _hud_status_visible(hud) and (visual == null or not visual.is_temporary_modifier_feedback_active())
	_assert_result(
		"Successful deployment begins pending at 0.8s with feedback hidden / 成功部署以0.8秒进入等待且反馈隐藏",
		deployed and pending,
		"The formal HeroCardManager deploy path creates the live Hero; resolved stat, HUD, and visual actor are separate observations.",
		"size=%s deployed=%s state=%s interval=%.3f hud=%s visual=%s" % [viewport_size, deployed, hero.get_deploy_modifier_state() if hero != null else -1, hero.get_effective_attack_interval_seconds() if hero != null else NAN, _hud_status_visible(hud), visual.is_temporary_modifier_feedback_active() if visual != null else false],
		"This does not assess final art quality."
	)
	var no_target_f02: int = 0
	if visual != null:
		visual.projectile_spawned.connect(func(_projectile: MacrophageShooterProjectilePreview, _direction: StringName, _frame: int, _muzzle: Vector2) -> void:
			no_target_f02 += 1
		)
	controller.tick(0.999)
	await _wait_frames(2)
	var at_999: bool = hero != null and hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.PENDING and is_equal_approx(hero.get_effective_attack_interval_seconds(), 0.8) and not _hud_status_visible(hud)
	controller.tick(0.001)
	await _wait_frames(2)
	var active: bool = hero != null and hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.ACTIVE and is_equal_approx(hero.get_effective_attack_interval_seconds(), 0.4) and _hud_status_visible(hud) and visual != null and visual.is_temporary_modifier_feedback_active()
	_assert_result(
		"B2 activates exactly at 1.000s with resolved 0.4s interval / B2恰在1.000秒生效为0.4秒间隔",
		at_999 and active,
		"Two independent clock samples straddle the Resource contract boundary; HUD and visual feedback are observed outside the modifier resolver.",
		"at_0.999=%s active=%s interval=%.3f remaining=%.3f" % [at_999, active, hero.get_effective_attack_interval_seconds() if hero != null else NAN, hero.get_deploy_modifier_remaining_seconds() if hero != null else NAN],
		"This does not prove a separate temporary effect type."
	)
	overlay.show_state("B2 ACTIVE / B2已生效", "0.4s interval / 0.4秒间隔")
	await _capture_viewport(viewport, viewport_size, "b2_active_%dx%d.png" % [viewport_size.x, viewport_size.y])
	await _wait_frames(8)
	_assert_result(
		"No bound target produces no F02 projectile / 无绑定目标不产生F02投射物",
		controller.get_bound_enemy() == null and no_target_f02 == 0,
		"Formal Coordinator public bound state is empty while the real visual actor's F02 spawn signal is observed.",
		"bound=%s f02=%d" % [controller.get_bound_enemy() != null, no_target_f02],
		"This does not test a valid target firing path."
	)
	controller.tick(4.999)
	var at_5999: bool = hero != null and hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.ACTIVE and is_equal_approx(hero.get_effective_attack_interval_seconds(), 0.4)
	controller.tick(0.001)
	await _wait_frames(2)
	var expired: bool = hero != null and hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.NONE and is_equal_approx(hero.get_effective_attack_interval_seconds(), 0.8) and not _hud_status_visible(hud) and (visual == null or not visual.is_temporary_modifier_feedback_active())
	_assert_result(
		"B2 remains active for five seconds then expires cleanly / B2生效持续5秒后干净过期",
		at_5999 and expired,
		"The same formal instance is sampled immediately before and at the five-second active-duration boundary, independently observing stat and feedback cleanup.",
		"at_5.999=%s expired=%s interval=%.3f hud=%s visual=%s" % [at_5999, expired, hero.get_effective_attack_interval_seconds() if hero != null else NAN, _hud_status_visible(hud), visual.is_temporary_modifier_feedback_active() if visual != null else false],
		"This does not establish final UI styling."
	)
	overlay.show_state("B2 EXPIRED / B2已过期", "Baseline restored / 基线已恢复")
	await _capture_viewport(viewport, viewport_size, "b2_expired_%dx%d.png" % [viewport_size.x, viewport_size.y])
	_cleanup_context(context)


func _validate_redeploy_isolation_and_death() -> void:
	var context: Dictionary = await _create_demo_context(Vector2i(960, 540))
	var controller: HeroCardDemoController = context.get("controller") as HeroCardDemoController
	var path: Path2D = context.get("path") as Path2D
	var hero_anchor: Vector2 = _hero_anchor(path)
	var deployed: bool = controller != null and _deploy_hero(controller, hero_anchor)
	var old_hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if deployed else null
	if controller != null:
		controller.tick(1.0)
	var old_runtime: TemporaryModifierRuntime = old_hero.get_temporary_modifier_runtime() if old_hero != null else null
	var active_old: bool = old_hero != null and old_runtime != null and old_hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.ACTIVE and old_runtime.get_effect_count() == 1
	if old_hero != null:
		old_hero.take_damage(old_hero.get_hp())
	await _wait_frames(2)
	var death_cleared: bool = old_runtime != null and old_runtime.get_effect_count() == 0 and controller != null and controller.get_manager_state_name() == &"cooldown" and controller.get_manager().get_hero() == null
	if controller != null:
		controller.tick(10.0)
	var redeployed: bool = controller != null and _deploy_hero(controller, hero_anchor)
	var new_hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if redeployed else null
	var new_runtime: TemporaryModifierRuntime = new_hero.get_temporary_modifier_runtime() if new_hero != null else null
	var isolated: bool = new_hero != null and new_hero != old_hero and new_runtime != null and new_runtime != old_runtime and new_hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.PENDING and new_runtime.get_effect_count() == 1 and old_runtime != null and old_runtime.get_effect_count() == 0
	_assert_result(
		"Death clears B2 and redeploy creates one isolated pending effect / 死亡清除B2且重新部署创建一个独立等待效果",
		active_old and death_cleared and redeployed and isolated,
		"The formal Hero death signal, Manager cooldown, retained old local runtime, and a new formal Hero instance are sampled independently.",
		"active_old=%s death_cleared=%s redeployed=%s old_count=%d new_count=%d distinct=[hero:%s runtime:%s]" % [active_old, death_cleared, redeployed, old_runtime.get_effect_count() if old_runtime != null else -1, new_runtime.get_effect_count() if new_runtime != null else -1, new_hero != old_hero, new_runtime != old_runtime],
		"This does not change the established 10-second redeploy balance."
	)
	_cleanup_context(context)


func _validate_battle_clear_paths() -> void:
	for reason: StringName in [TemporaryStatModifier.CLEAR_REASON_VICTORY, TemporaryStatModifier.CLEAR_REASON_DEFEAT]:
		var context: Dictionary = await _create_demo_context(Vector2i(960, 540))
		var controller: HeroCardDemoController = context.get("controller") as HeroCardDemoController
		var path: Path2D = context.get("path") as Path2D
		var deployed: bool = controller != null and _deploy_hero(controller, _hero_anchor(path))
		var hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if deployed else null
		if controller != null:
			controller.tick(1.0)
		var runtime: TemporaryModifierRuntime = hero.get_temporary_modifier_runtime() if hero != null else null
		var visual: MacrophageShooterRuntimeActor = controller.get_visual_binder().get_visual_actor() if controller != null and controller.get_visual_binder() != null else null
		var active_before: bool = hero != null and hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.ACTIVE
		if controller != null:
			controller.end_battle(reason)
		await _wait_frames(1)
		var cleared: bool = runtime != null and runtime.get_effect_count() == 0 and hero != null and hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.NONE and (visual == null or not visual.is_temporary_modifier_feedback_active())
		_assert_result(
			"%s clears B2 state and feedback / %s清除B2状态与反馈" % [reason, reason],
			deployed and active_before and cleared,
			"The formal battle-ending controller entry clears the retained local runtime; visual state is sampled separately.",
			"deployed=%s active_before=%s count=%d state=%d visual=%s" % [deployed, active_before, runtime.get_effect_count() if runtime != null else -1, hero.get_deploy_modifier_state() if hero != null else -1, visual.is_temporary_modifier_feedback_active() if visual != null else false],
			"This does not validate final Victory or Defeat presentation."
		)
		_cleanup_context(context)


func _validate_scene_unload_and_restart_contract() -> void:
	var context: Dictionary = await _create_demo_context(Vector2i(960, 540))
	var controller: HeroCardDemoController = context.get("controller") as HeroCardDemoController
	var path: Path2D = context.get("path") as Path2D
	var deployed: bool = controller != null and _deploy_hero(controller, _hero_anchor(path))
	var hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if deployed else null
	if controller != null:
		controller.tick(1.0)
	var runtime: TemporaryModifierRuntime = hero.get_temporary_modifier_runtime() if hero != null else null
	var restart_callable: bool = runtime != null and runtime.clear_for_reason(TemporaryStatModifier.CLEAR_REASON_RUN_RESTART)
	var restart_cleared: bool = runtime != null and runtime.get_effect_count() == 0
	_assert_result(
		"Existing run_restart clear contract is callable without a new Restart feature / 既有run_restart清除合同可调用而未新增Restart功能",
		deployed and restart_callable and restart_cleared,
		"The existing TemporaryModifierRuntime clear-reason contract is invoked on an already active live Hero runtime; no UI or formal Demo restart entry is added.",
		"deployed=%s callable=%s count=%d" % [deployed, restart_callable, runtime.get_effect_count() if runtime != null else -1],
		"This does not prove a separate in-scene Restart command exists."
	)
	_cleanup_context(context)
	var unload_context: Dictionary = await _create_demo_context(Vector2i(960, 540))
	var unload_controller: HeroCardDemoController = unload_context.get("controller") as HeroCardDemoController
	var unload_path: Path2D = unload_context.get("path") as Path2D
	var unload_deployed: bool = unload_controller != null and _deploy_hero(unload_controller, _hero_anchor(unload_path))
	var unload_hero: HeroCardGrayboxActor = unload_controller.get_manager().get_hero() if unload_deployed else null
	if unload_controller != null:
		unload_controller.tick(1.0)
	var unload_runtime: TemporaryModifierRuntime = unload_hero.get_temporary_modifier_runtime() if unload_hero != null else null
	var active_before_unload: bool = unload_hero != null and unload_hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.ACTIVE
	var viewport: SubViewport = unload_context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(2)
	var unloaded_cleared: bool = unload_runtime != null and unload_runtime.get_effect_count() == 0
	_assert_result(
		"Scene unload clears a live B2 effect / 场景卸载清除活动B2效果",
		unload_deployed and active_before_unload and unloaded_cleared,
		"A retained local runtime is observed before and after the formal Demo SubViewport exits the SceneTree.",
		"deployed=%s active_before=%s count_after=%d" % [unload_deployed, active_before_unload, unload_runtime.get_effect_count() if unload_runtime != null else -1],
		"This does not introduce an explicit Restart UI."
	)


func _validate_coordinator_bound_f02(viewport_size: Vector2i) -> void:
	var context: Dictionary = await _create_demo_context(viewport_size)
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var controller: HeroCardDemoController = context.get("controller") as HeroCardDemoController
	var viewport: SubViewport = context.get("viewport") as SubViewport
	var overlay: EvidenceOverlay = context.get("overlay") as EvidenceOverlay
	var path: Path2D = context.get("path") as Path2D
	if demo == null or controller == null or viewport == null or path == null:
		_assert_result("Formal Coordinator F02 context is available / 正式Coordinator F02上下文可用", false, "A live Demo, formal controller, ordered Path2D, and viewport are required.", "demo=%s controller=%s path=%s viewport=%s" % [demo, controller, path, viewport], "No F02 conclusion is possible.")
		_cleanup_context(context)
		return
	var path_length: float = path.curve.get_baked_length()
	var deployed: bool = _deploy_hero(controller, _hero_anchor(path))
	var hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if deployed else null
	var target_progress: float = HERO_PROGRESS + TARGET_PROGRESS_OFFSET
	var enemy: Node2D = demo.call("_spawn_enemy", target_progress / path_length, ENEMY_PROFILE, &"b2_full_independent") as Node2D if target_progress < path_length else null
	var record: Dictionary = demo.call("_find_enemy_record", enemy) as Dictionary if enemy != null else {}
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	var adapter: HeroCardEnemyAdapter = record.get("hero_card_adapter") as HeroCardEnemyAdapter
	if follow != null:
		follow.progress = target_progress
		record["progress"] = target_progress
	controller.tick(0.0)
	var bound: bool = controller.get_bound_enemy() == enemy and adapter != null and controller.get_enemy_adapter(enemy) == adapter
	controller.tick(1.0)
	await _wait_frames(1)
	var active: bool = hero != null and hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.ACTIVE and is_equal_approx(hero.get_effective_attack_interval_seconds(), 0.4)
	var binder: HeroCardShooterVisualBinder = controller.get_visual_binder()
	var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor() if binder != null else null
	var aimed: Array[Dictionary] = []
	var f02: Array[Dictionary] = []
	if binder != null:
		binder.visual_projectile_aimed.connect(func(projectile: MacrophageShooterProjectilePreview, muzzle: Vector2, target: Vector2, _error: float) -> void:
			aimed.append({"projectile": projectile, "muzzle": muzzle, "target": target})
		)
	if visual != null:
		visual.projectile_spawned.connect(func(projectile: MacrophageShooterProjectilePreview, _direction: StringName, frame_index: int, _muzzle: Vector2) -> void:
			var glow: Polygon2D = visual.get_node_or_null("TemporaryModifierMuzzleGlow") as Polygon2D
			f02.append({"projectile": projectile, "frame": frame_index, "glow": glow != null and glow.visible, "feedback": visual.is_temporary_modifier_feedback_active()})
		)
	var frames: int = 0
	while f02.is_empty() and frames < F02_WAIT_FRAME_LIMIT:
		await _wait_frames(1)
		frames += 1
	var event: Dictionary = f02[0] if not f02.is_empty() else {}
	var projectile: MacrophageShooterProjectilePreview = event.get("projectile") as MacrophageShooterProjectilePreview
	var f02_ok: bool = bound and active and aimed.size() == 1 and f02.size() == 1 and int(event.get("frame", 0)) == 2 and bool(event.get("glow", false)) and bool(event.get("feedback", false)) and projectile != null and is_instance_valid(projectile)
	_assert_result(
		"Coordinator-bound active Hero reaches one F02 projectile with buff muzzle cue / Coordinator绑定的生效英雄在F02生成一枚投射物并有增益枪口反馈",
		f02_ok,
		"Formal Demo spawning registers an actual adapter; public Coordinator binding, Binder aimed event, and visual actor F02 event are independent observations.",
		"size=%s bound=%s active=%s aimed=%d f02=%d frame=%d glow=%s projectile=%s wait_frames=%d" % [viewport_size, bound, active, aimed.size(), f02.size(), int(event.get("frame", 0)), bool(event.get("glow", false)), projectile != null and is_instance_valid(projectile), frames],
		"This does not replace body-impact, balance, or final-art acceptance."
	)
	if f02_ok:
		overlay.show_state("B2 ACTIVE + F02 / B2生效加F02", "Bound target / 已绑定目标")
		await _capture_viewport(viewport, viewport_size, "b2_coordinator_f02_%dx%d.png" % [viewport_size.x, viewport_size.y])
	_cleanup_context(context)


func _create_demo_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "B2FullIndependentViewport"
	viewport.size = viewport_size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	var overlay: EvidenceOverlay = EvidenceOverlay.new()
	demo.add_child(overlay)
	await _wait_frames(8)
	# Timeline assertions advance the formal owner explicitly, so wall-clock frames
	# cannot move a 0.999/1.000 or 5.999/6.000 boundary between samples.
	demo.set_process(false)
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	return {
		"viewport": viewport,
		"demo": demo,
		"controller": demo.get("_hero_card_controller") as HeroCardDemoController,
		"hud": demo.get("_hero_card_hud_input") as HeroCardHUDInputController,
		"overlay": overlay,
		"path": path,
	}


func _deploy_hero(controller: HeroCardDemoController, anchor: Vector2) -> bool:
	if controller == null or not anchor.is_finite():
		return false
	var preview: HeroCardPlacementResult = controller.preview_deploy(anchor)
	return controller.begin_deploy() and preview != null and preview.allowed and controller.confirm_deploy(preview)


func _hero_anchor(path: Path2D) -> Vector2:
	if path == null or path.curve == null or path.curve.get_baked_length() <= HERO_PROGRESS:
		return Vector2.INF
	return path.curve.sample_baked(HERO_PROGRESS)


func _hud_status_visible(hud: HeroCardHUDInputController) -> bool:
	var status: HBoxContainer = hud.find_child("HeroCardTemporaryModifierStatus", true, false) as HBoxContainer if hud != null else null
	return status != null and status.visible


func _capture_viewport(viewport: SubViewport, viewport_size: Vector2i, filename: String) -> void:
	var display_name: String = DisplayServer.get_name().to_lower()
	var adapter: String = RenderingServer.get_video_adapter_name().to_lower()
	if OS.has_feature("headless") or display_name == "headless" or adapter.contains("dummy"):
		_assert_result("Real Compatibility viewport %s / 真实Compatibility视口%s" % [filename, filename], false, "A GUI Compatibility renderer is required.", "display=%s adapter=%s" % [display_name, adapter], "Headless rendering cannot substitute for runtime evidence.")
		return
	await _wait_frames(2)
	var image: Image = viewport.get_texture().get_image() if viewport != null and viewport.get_texture() != null else Image.new()
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport_size and image.save_png(path) == OK
	var reread: Image = Image.load_from_file(path) if saved else Image.new()
	var valid: bool = saved and not reread.is_empty() and reread.get_size() == viewport_size and FileAccess.get_file_as_bytes(path).size() > 1000
	_assert_result("Real Compatibility viewport %s / 真实Compatibility视口%s" % [filename, filename], valid, "A live formal Demo SubViewport is read back with GUI Compatibility and its original PNG is reopened.", "saved=%s size=%s bytes=%d" % [saved, reread.get_size() if reread != null else Vector2i.ZERO, FileAccess.get_file_as_bytes(path).size() if saved else 0], "A viewport does not prove final art or player acceptance.")
	if valid:
		_screenshots.append({"filename": filename, "absolute_path": path, "size_px": [viewport_size.x, viewport_size.y], "runtime_viewport": true})


func _cleanup_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var requested: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			return requested.simplify_path() if requested.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(requested).simplify_path()
	return ""


func _assert_result(target: String, passed: bool, basis: String, evidence: String, does_not_prove: String) -> void:
	_results.append({"acceptance_target": target, "passed": passed, "independent_basis": basis, "output_evidence": evidence, "does_not_prove": does_not_prove})
	print("%s: %s :: %s" % ["PASS" if passed else "FAIL", target, evidence])


func _write_reports() -> bool:
	var results_file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	var review_file: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	var command_file: FileAccess = FileAccess.open(_output_dir.path_join("command_log.txt"), FileAccess.WRITE)
	if results_file == null or review_file == null or command_file == null:
		return false
	results_file.store_string(JSON.stringify({"task": TASK_ID, "kind": "full_runtime_independent_validation", "results": _results, "screenshots": _screenshots}, "\t"))
	review_file.store_string("# Ch01 B2 Full Runtime Independent Validation / Ch01 B2完整运行独立验证\n\n- Result / 结果: %d/%d PASS.\n- Runtime changes / 运行修改: none. / 无。\n- Evidence / 证据: formal Demo lifecycle, Coordinator binding, F02, GUI Compatibility originals. / 正式Demo生命周期、Coordinator绑定、F02与GUI Compatibility原图。\n- Does not prove / 不证明: semantic review, player acceptance, balance, final art, or a new Restart UI.\n" % [_pass_count(), _results.size()])
	command_file.store_string("task=%s\nengine=%s\nrenderer=%s\n" % [TASK_ID, Engine.get_version_info().get("string", "unknown"), RenderingServer.get_video_adapter_name()])
	results_file.close()
	review_file.close()
	command_file.close()
	return true


func _pass_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		count += 1 if bool(result.get("passed", false)) else 0
	return count


func _failure_count() -> int:
	return _results.size() - _pass_count()

