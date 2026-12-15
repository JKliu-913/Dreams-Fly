extends Node

## Implementation smoke only. Independent acceptance remains a separate B2 task.

const TASK_ID: String = "CH01-B2-02-HERO-TEMP-BUFF-RUNTIME-INTEGRATION"
const OUTPUT_ARG_PREFIX: String = "--ch01-b2-hero-temp-buff-smoke-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const LEGAL_POINT: Vector2 = Vector2(602.0, 610.0)
const VIEWPORT_SIZES: Array[Vector2i] = [Vector2i(1536, 864), Vector2i(960, 540)]

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable smoke evidence directory is writable / 稳定烟雾证据目录可写", output_ready, "The implementation smoke writes named output outside the Resources under test.", "output=%s" % _output_dir, "Directory access does not prove runtime behavior.")
	if output_ready:
		for viewport_size: Vector2i in VIEWPORT_SIZES:
			await _run_deploy_timeline_and_capture(viewport_size)
		await _run_lifecycle_clear_smoke()
		await _run_scene_unload_smoke()
	var reports_written: bool = output_ready and _write_reports()
	var passed: bool = output_ready and reports_written and _failure_count() == 0
	print("CH01_B2_HERO_TEMP_BUFF_RUNTIME_SMOKE tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _run_deploy_timeline_and_capture(viewport_size: Vector2i) -> void:
	var context: Dictionary = await _create_demo_context(viewport_size)
	var controller: HeroCardDemoController = context.get("controller") as HeroCardDemoController
	var hud: HeroCardHUDInputController = context.get("hud") as HeroCardHUDInputController
	if controller == null or hud == null:
		_assert_result("Formal Demo context configures the Hero deployment runtime / 正式Demo上下文配置英雄部署运行时", false, "A live formal Demo scene is instantiated under a Godot SubViewport.", "controller=%s hud=%s" % [controller, hud], "This smoke cannot continue without the real runtime owners.")
		_cleanup_context(context)
		return
	var began: bool = controller.begin_deploy()
	var result: HeroCardPlacementResult = controller.preview_deploy(LEGAL_POINT)
	var deployed: bool = began and result != null and result.allowed and controller.confirm_deploy(result)
	var hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if deployed else null
	var pending: bool = hero != null and hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.PENDING and is_equal_approx(hero.get_effective_attack_interval_seconds(), 0.8) and not _hud_status_visible(hud)
	_assert_result("Successful deploy alone starts the pending B2 effect without changing interval / 成功部署仅启动待生效B2效果且不改变间隔", deployed and pending, "Real HeroCardManager confirmation creates the formal Hero actor; the shared-stat resolver and live HUD status node are observed separately.", "size=%s deployed=%s state=%s interval=%.3f hud_visible=%s" % [viewport_size, deployed, hero.get_deploy_modifier_state() if hero != null else -1, hero.get_effective_attack_interval_seconds() if hero != null else NAN, _hud_status_visible(hud)], "This does not test invalid placement input.")
	if hero == null:
		_cleanup_context(context)
		return
	controller.tick(0.999)
	var before_boundary: bool = hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.PENDING and is_equal_approx(hero.get_effective_attack_interval_seconds(), 0.8) and not _hud_status_visible(hud)
	controller.tick(0.001)
	await _wait_frames(2)
	var visual: MacrophageShooterRuntimeActor = controller.get_visual_binder().get_visual_actor()
	var active: bool = hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.ACTIVE and is_equal_approx(hero.get_effective_attack_interval_seconds(), 0.4) and _hud_status_visible(hud) and visual != null and visual.is_temporary_modifier_feedback_active()
	_assert_result("One-second boundary activates only the Hero's resolved half interval and visible feedback / 1秒边界仅激活英雄已结算半间隔与可见反馈", before_boundary and active, "The live Hero instance is clocked through 0.999 and 1.000 seconds; the mechanism, HUD, and independent visual actor are sampled.", "before=%s active=%s interval=%.3f remaining=%.3f icon=%s" % [before_boundary, active, hero.get_effective_attack_interval_seconds(), hero.get_deploy_modifier_remaining_seconds(), visual.is_temporary_modifier_feedback_active() if visual != null else false], "This does not independently evaluate final UI art quality.")
	await _capture_active_viewport(context, "hero_temp_buff_active_%dx%d.png" % [viewport_size.x, viewport_size.y])
	var target: SmokeTarget = SmokeTarget.new()
	add_child(target)
	target.global_position = hero.global_position + Vector2(120.0, 0.0)
	hero.set_bound_target(target)
	var attack_events: Array[int] = []
	var muzzle_glow_visible_on_spawn: Array[bool] = []
	hero.attack_performed.connect(func(_target: Node2D, _damage: int) -> void: attack_events.append(1))
	if visual != null:
		visual.projectile_spawned.connect(func(_projectile: MacrophageShooterProjectilePreview, _direction: StringName, _frame_index: int, _muzzle_world: Vector2) -> void:
			var muzzle_glow: Polygon2D = visual.get_node_or_null("TemporaryModifierMuzzleGlow") as Polygon2D
			muzzle_glow_visible_on_spawn.append(muzzle_glow != null and muzzle_glow.visible)
		)
	var first_fired: bool = hero.tick_combat(0.0)
	await _wait_frames(10)
	var early_fired: bool = hero.tick_combat(0.399)
	var events_before_boundary: int = attack_events.size()
	var boundary_fired: bool = hero.tick_combat(0.002)
	_assert_result("Active B2 interval drives the real Hero combat cooldown / 激活B2间隔驱动真实英雄战斗冷却", first_fired and not early_fired and boundary_fired and events_before_boundary == 1 and attack_events.size() == 2, "A deployed real HeroCardGrayboxActor attacks an external smoke target through its normal cooldown path before and just after the resolved 0.4-second boundary.", "first=%s early=%s boundary=%s events_0.399=%d events_0.401=%d" % [first_fired, early_fired, boundary_fired, events_before_boundary, attack_events.size()], "This does not prove projectile body-impact settlement.")
	_assert_result("Active B2 fire uses the formal muzzle feedback / 激活B2开火使用正式枪口反馈", muzzle_glow_visible_on_spawn.size() >= 1 and muzzle_glow_visible_on_spawn[0], "The real visual actor's projectile-spawn signal is observed independently from the Hero cooldown resolver.", "projectile_spawns=%d first_glow_visible=%s" % [muzzle_glow_visible_on_spawn.size(), muzzle_glow_visible_on_spawn[0] if muzzle_glow_visible_on_spawn.size() >= 1 else false], "This verifies a lightweight runtime cue, not final VFX art quality.")
	target.queue_free()
	controller.tick(5.0)
	await _wait_frames(1)
	var expired: bool = hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.NONE and is_equal_approx(hero.get_effective_attack_interval_seconds(), 0.8) and not _hud_status_visible(hud) and (visual == null or not visual.is_temporary_modifier_feedback_active())
	_assert_result("Five active seconds expire to the B1 baseline and hide active-only feedback / 5秒生效期结束后恢复B1基线并隐藏仅激活反馈", expired, "The same formal Hero runtime advances across the Resource-owned active duration and its resolved stat, HUD, and visual state are sampled.", "state=%s interval=%.3f hud_visible=%s" % [hero.get_deploy_modifier_state(), hero.get_effective_attack_interval_seconds(), _hud_status_visible(hud)], "This does not test another temporary effect type.")
	_cleanup_context(context)


func _run_lifecycle_clear_smoke() -> void:
	for reason: StringName in [TemporaryStatModifier.CLEAR_REASON_HERO_DEATH, TemporaryStatModifier.CLEAR_REASON_VICTORY, TemporaryStatModifier.CLEAR_REASON_DEFEAT]:
		var context: Dictionary = await _create_demo_context(Vector2i(960, 540))
		var controller: HeroCardDemoController = context.get("controller") as HeroCardDemoController
		var deployed: bool = controller != null and _deploy_hero(controller)
		var hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if deployed else null
		if controller != null:
			controller.tick(1.0)
		var active_before_clear: bool = hero != null and hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.ACTIVE
		if reason == TemporaryStatModifier.CLEAR_REASON_HERO_DEATH and hero != null:
			hero.take_damage(hero.get_hp())
		elif controller != null:
			controller.end_battle(reason)
		var runtime: TemporaryModifierRuntime = hero.get_temporary_modifier_runtime() if hero != null else null
		var cleared: bool = runtime != null and runtime.get_effect_count() == 0
		_assert_result("%s clears the deployed temporary effect / %s清除已部署临时效果" % [reason, reason], deployed and active_before_clear and cleared, "The actual Hero death signal or formal HeroCardDemoController battle-ending owner clears the live effect before visual/runtime teardown.", "deployed=%s active_before=%s cleared=%s" % [deployed, active_before_clear, cleared], "This does not claim a separate Restart button exists in the current Demo.")
		if reason == TemporaryStatModifier.CLEAR_REASON_HERO_DEATH and controller != null:
			controller.tick(10.0)
			var redeployed: bool = _deploy_hero(controller)
			var replacement_hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if redeployed else null
			var redeploy_reacquires: bool = replacement_hero != null and replacement_hero != hero and replacement_hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.PENDING and replacement_hero.get_temporary_modifier_runtime().get_effect_count() == 1
			_assert_result("Redeploy reacquires one pending B2 effect / 重新部署重新获得一个待生效B2效果", redeploy_reacquires, "The formal manager completes its existing cooldown and constructs a new Hero instance; the new local modifier runtime is observed separately from the cleared prior runtime.", "redeployed=%s replacement=%s pending=%s new_count=%d old_count=%d" % [redeployed, replacement_hero != null and replacement_hero != hero, replacement_hero.get_deploy_modifier_state() if replacement_hero != null else -1, replacement_hero.get_temporary_modifier_runtime().get_effect_count() if replacement_hero != null else -1, runtime.get_effect_count() if runtime != null else -1], "This does not add a separate in-scene Restart control.")
		_cleanup_context(context)


func _run_scene_unload_smoke() -> void:
	var context: Dictionary = await _create_demo_context(Vector2i(960, 540))
	var controller: HeroCardDemoController = context.get("controller") as HeroCardDemoController
	var deployed: bool = controller != null and _deploy_hero(controller)
	var hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if deployed else null
	if controller != null:
		controller.tick(1.0)
	var state_events: Array[TemporaryModifierRuntime.EffectState] = []
	var runtime: TemporaryModifierRuntime = hero.get_temporary_modifier_runtime() if hero != null else null
	if hero != null:
		hero.deploy_temporary_modifier_changed.connect(func(state: TemporaryModifierRuntime.EffectState, _remaining: float) -> void:
			state_events.append(state)
	)
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(2)
	var cleared_on_unload: bool = runtime != null and runtime.get_effect_count() == 0 and state_events.has(TemporaryModifierRuntime.EffectState.NONE)
	_assert_result("Scene unload clears the live temporary effect / 场景卸载清除活动临时效果", deployed and cleared_on_unload, "The formal Demo SubViewport is released while its deployed Hero effect is active; the retained runtime state and Hero signal are observed before teardown completes.", "deployed=%s states=%s count=%d" % [deployed, state_events, runtime.get_effect_count() if runtime != null else -1], "This does not add a separate in-scene Restart control; current restart follows scene unload.")


func _deploy_hero(controller: HeroCardDemoController) -> bool:
	var preview: HeroCardPlacementResult = controller.preview_deploy(LEGAL_POINT)
	return controller.begin_deploy() and preview != null and preview.allowed and controller.confirm_deploy(preview)


func _create_demo_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "B2RuntimeSmokeViewport"
	viewport.size = viewport_size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	await _wait_frames(8)
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	var hud: HeroCardHUDInputController = demo.get("_hero_card_hud_input") as HeroCardHUDInputController
	return {"viewport": viewport, "demo": demo, "controller": controller, "hud": hud}


func _capture_active_viewport(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport == null or not is_instance_valid(viewport):
		_assert_result("Real active B2 viewport %s / 真实激活B2视口%s" % [filename, filename], false, "A live GUI Godot viewport is required.", "viewport_invalid=true", "No image was accepted.")
		return
	var display_server: String = DisplayServer.get_name().to_lower()
	var adapter: String = RenderingServer.get_video_adapter_name().to_lower()
	if OS.has_feature("headless") or display_server == "headless" or adapter.contains("dummy"):
		_assert_result("Real active B2 viewport %s / 真实激活B2视口%s" % [filename, filename], false, "Headless or dummy renderers cannot substitute for a real viewport.", "display=%s adapter=%s" % [display_server, adapter], "No image was accepted.")
		return
	await _wait_frames(6)
	var image: Image = viewport.get_texture().get_image() if viewport.get_texture() != null else Image.new()
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size and image.save_png(path) == OK
	var reread: Image = Image.load_from_file(path) if saved else Image.new()
	var valid: bool = saved and not reread.is_empty() and reread.get_size() == viewport.size and FileAccess.get_file_as_bytes(path).size() > 1000
	_assert_result("Real active B2 viewport %s / 真实激活B2视口%s" % [filename, filename], valid, "The active formal Demo, hero HUD, and visual actor are read back from a live GUI SubViewport.", "saved=%s size=%s" % [saved, reread.get_size() if reread != null else Vector2i.ZERO], "A screenshot does not replace later independent acceptance.")
	if valid:
		_screenshots.append({"filename": filename, "absolute_path": path, "size_px": [viewport.size.x, viewport.size.y], "runtime_viewport": true})


func _hud_status_visible(hud: HeroCardHUDInputController) -> bool:
	var status: HBoxContainer = hud.find_child("HeroCardTemporaryModifierStatus", true, false) as HBoxContainer if hud != null else null
	return status != null and status.visible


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
	results_file.store_string(JSON.stringify({"task": TASK_ID, "kind": "implementation_smoke_only", "results": _results, "screenshots": _screenshots}, "\t"))
	review_file.store_string("# Ch01 B2 Hero Temporary Buff Runtime Smoke / Ch01 B2英雄临时增益运行烟雾\n\n- Result / 结果: %d/%d PASS.\n- Scope / 范围: implementation smoke only, not independent verification. / 仅实现烟雾，不是独立验证。\n- Real viewport / 真实视口: %s\n- Does not prove / 不证明: semantic review, player acceptance, final art approval, or a separate restart UI.\n" % [_pass_count(), _results.size(), JSON.stringify(_screenshots)])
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


class SmokeTarget:
	extends Node2D

	func take_damage(_amount: int) -> void:
		pass

	func is_dead() -> bool:
		return false


	func get_projectile_body_hit_space_node() -> Node2D:
		return self


	func get_projectile_body_hit_shape() -> Dictionary:
		return {
			"type": ProjectileBodyHitProfile.SHAPE_CIRCLE,
			"coordinate_space": ProjectileBodyHitProfile.COORDINATE_SPACE_ANIMATED_SPRITE_LOCAL_PX,
			"center_px": Vector2.ZERO,
			"radius_px": 18.0,
		}

