extends Node

## Isolated B3.4 validation. It drives live Ch01 Demo instances through their
## formal owner APIs and observes resolved values outside the registry itself.

const TASK_ID: String = "CH01-B3-04-MINIMAL-STATUS-DEBUG-TRIGGERS"
const OUTPUT_ARG_PREFIX: String = "--ch01-b3-status-debug-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const SWIFT_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const DAMAGE_EFFECT: StatusEffectProfile = preload("res://ch01_b3_debug_tower_attack_damage_status_effect.tres")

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
		_label.text = "DEBUG ISOLATED VALIDATION / 调试隔离验证\n%s\n%s" % [title, detail]


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result(
		"Stable B3.4 evidence directory is writable / B3.4稳定证据目录可写",
		output_ready,
		"The stable output directory is opened before live Demo validation begins.",
		"output=%s" % _output_dir,
		"Directory access does not prove runtime behavior."
	)
	if output_ready:
		await _validate_global_effects_and_viewports(Vector2i(1536, 864))
		await _validate_global_effects_and_viewports(Vector2i(960, 540))
		await _validate_local_effect_and_expiry()
		await _validate_integer_damage_and_armor_overflow()
		await _validate_lifecycle_and_pause_contracts()
	var reports_written: bool = output_ready and _write_reports()
	var passed: bool = output_ready and reports_written and _failure_count() == 0
	print("CH01_B3_MINIMAL_STATUS_DEBUG_TRIGGERS tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_global_effects_and_viewports(viewport_size: Vector2i) -> void:
	var context: Dictionary = await _create_demo_context(viewport_size)
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var registry: GlobalStatusRegistry = context.get("registry") as GlobalStatusRegistry
	var manager: TowerManager = context.get("tower_manager") as TowerManager
	var controller: HeroCardDemoController = context.get("controller") as HeroCardDemoController
	var path: Path2D = context.get("path") as Path2D
	var overlay: EvidenceOverlay = context.get("overlay") as EvidenceOverlay
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if demo == null or registry == null or manager == null or controller == null or path == null:
		_assert_result("Live B3.4 Demo context is available / B3.4真实Demo上下文可用", false, "A live formal Demo and registered owners are required.", "demo=%s registry=%s tower_manager=%s controller=%s path=%s" % [demo, registry, manager, controller, path], "No status-effect conclusion is possible.")
		_cleanup_context(context)
		return

	var anchor: Vector2 = _hero_anchor(path)
	var hero_deployed: bool = _deploy_hero(controller, anchor)
	var hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if hero_deployed else null
	var enemy: Node2D = _spawn_enemy_at_progress(demo, SLIME_PROFILE, 500.0, &"b3_global_enemy")
	var tower: AntibodyEmissionNode = manager.create_tower(anchor + Vector2(-140.0, 0.0)) as AntibodyEmissionNode
	await _wait_frames(2)
	var enemy_id: StringName = demo.get_enemy_global_status_target_id(enemy)
	var tower_id: StringName = manager.get_global_status_target_id(tower)
	var hero_id: StringName = controller.get_manager().get_global_status_target_id()
	var core_id: StringName = &"ch01_lotus_core"
	var registrations_ready: bool = hero != null and enemy != null and tower != null and not enemy_id.is_empty() and not tower_id.is_empty() and not hero_id.is_empty() and registry.has_registered_target(core_id)
	var applied: bool = demo.apply_debug_tower_attack_damage_effect() and demo.apply_debug_enemy_move_speed_effect() and demo.apply_debug_tower_attack_interval_effect() and demo.apply_debug_hero_attack_interval_effect()
	await _tick_demo(demo, 1.0)
	var baseline_enemy_speed: float = SLIME_PROFILE.get_effective_move_speed_px_s()
	var resolved_enemy_speed: float = registry.resolve_target_value(enemy_id, SharedStatDefinition.STAT_MOVE_SPEED)
	var current_ok: bool = registrations_ready and applied and tower.get_effective_attack_damage() == 2 and is_equal_approx(tower.get_effective_attack_interval_seconds(), 1.04) and is_equal_approx(resolved_enemy_speed, baseline_enemy_speed * 0.75) and is_equal_approx(hero.get_effective_attack_interval_seconds(), 0.6) and registry.get_active_modifier_specs(core_id).is_empty()
	_assert_result(
		"Current real owners receive only matching global effects / 当前真实所有者仅获得匹配全局效果",
		current_ok,
		"Formal TowerManager, HeroCardManager, enemy spawn record, and core registration provide target IDs; live tower and hero getters observe the resolved values outside the registry.",
		"registered=[tower:%s hero:%s enemy:%s core:%s] applied=%s tower_damage=%d tower_interval=%.3f hero_interval=%.3f enemy_speed=%.3f base_speed=%.3f core_specs=%d" % [not tower_id.is_empty(), not hero_id.is_empty(), not enemy_id.is_empty(), registry.has_registered_target(core_id), applied, tower.get_effective_attack_damage(), tower.get_effective_attack_interval_seconds(), hero.get_effective_attack_interval_seconds() if hero != null else NAN, resolved_enemy_speed, baseline_enemy_speed, registry.get_active_modifier_specs(core_id).size()],
		"This does not make Debug effects part of normal player gameplay."
	)

	var future_enemy: Node2D = _spawn_enemy_at_progress(demo, SLIME_PROFILE, 620.0, &"b3_future_enemy")
	var future_tower: AntibodyEmissionNode = manager.create_tower(anchor + Vector2(120.0, 0.0)) as AntibodyEmissionNode
	var future_hero_id: StringName = &"b3_future_hero_contract_target"
	var future_hero_registered: bool = registry.register_target(future_hero_id, StatusEffectProfile.TARGET_CATEGORY_HERO, HERO_PROFILE.shared_stat_block)
	var future_enemy_id: StringName = demo.get_enemy_global_status_target_id(future_enemy)
	var future_ok: bool = future_enemy != null and future_tower != null and future_hero_registered and is_equal_approx(registry.resolve_target_value(future_enemy_id, SharedStatDefinition.STAT_MOVE_SPEED), baseline_enemy_speed * 0.75) and future_tower.get_effective_attack_damage() == 2 and is_equal_approx(future_tower.get_effective_attack_interval_seconds(), 1.04) and is_equal_approx(registry.resolve_target_value(future_hero_id, SharedStatDefinition.STAT_ATTACK_INTERVAL), 1.0)
	_assert_result(
		"Future matching owners inherit only remaining global time / 后续匹配所有者仅继承全局剩余时间",
		future_ok,
		"A real later enemy spawn and TowerManager tower creation are observed alongside a separate future hero registration using the formal Hero profile block.",
		"future_enemy=%s future_tower=%s future_hero=%s enemy_speed=%.3f tower_damage=%d tower_interval=%.3f hero_interval=%.3f remaining_damage=%.3f" % [future_enemy != null, future_tower != null, future_hero_registered, registry.resolve_target_value(future_enemy_id, SharedStatDefinition.STAT_MOVE_SPEED), future_tower.get_effective_attack_damage() if future_tower != null else -1, future_tower.get_effective_attack_interval_seconds() if future_tower != null else NAN, registry.resolve_target_value(future_hero_id, SharedStatDefinition.STAT_ATTACK_INTERVAL), registry.get_target_effect_remaining_seconds(tower_id, DAMAGE_EFFECT.effect_id)],
		"This does not claim a second real Hero can be redeployed before its formal ten-second cooldown."
	)
	if overlay != null:
		overlay.show_state("B3.4 GLOBAL ACTIVE / B3.4全局生效", "Tower damage 1 -> 2; enemy speed -25% / 塔伤害1到2；敌速-25%")
		await _capture_viewport(viewport, viewport_size, "b3_global_active_%dx%d.png" % [viewport_size.x, viewport_size.y])
	registry.unregister_target(future_hero_id)
	_cleanup_context(context)


func _validate_local_effect_and_expiry() -> void:
	var context: Dictionary = await _create_demo_context(Vector2i(960, 540))
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var registry: GlobalStatusRegistry = context.get("registry") as GlobalStatusRegistry
	var enemy_one: Node2D = _spawn_enemy_at_progress(demo, SLIME_PROFILE, 420.0, &"b3_local_one")
	var enemy_two: Node2D = _spawn_enemy_at_progress(demo, SLIME_PROFILE, 520.0, &"b3_local_two")
	var id_one: StringName = demo.get_enemy_global_status_target_id(enemy_one)
	var id_two: StringName = demo.get_enemy_global_status_target_id(enemy_two)
	var base_speed: float = SLIME_PROFILE.get_effective_move_speed_px_s()
	var local_applied: bool = demo.apply_debug_enemy_self_move_speed_effect(enemy_one)
	var local_ok: bool = local_applied and is_equal_approx(registry.resolve_target_value(id_one, SharedStatDefinition.STAT_MOVE_SPEED), base_speed * 1.25) and is_equal_approx(registry.resolve_target_value(id_two, SharedStatDefinition.STAT_MOVE_SPEED), base_speed)
	_assert_result(
		"Unit-local enemy acceleration affects only the selected enemy / 单位局部敌人加速仅影响指定敌人",
		local_ok,
		"Two real spawned enemies have distinct runtime target IDs; their resolved movement values are read after the formal Demo applies the local Debug profile.",
		"applied=%s selected=%.3f other=%.3f base=%.3f selected_identity=%s" % [local_applied, registry.resolve_target_value(id_one, SharedStatDefinition.STAT_MOVE_SPEED), registry.resolve_target_value(id_two, SharedStatDefinition.STAT_MOVE_SPEED), base_speed, registry.get_target_effect_identity(id_one, &"ch01_b3_debug_enemy_self_move_speed_plus_25")],
		"This does not add a player-facing trigger."
	)
	await _tick_demo(demo, 5.0)
	var local_expired: bool = is_equal_approx(registry.resolve_target_value(id_one, SharedStatDefinition.STAT_MOVE_SPEED), base_speed) and registry.get_target_effect_state(id_one, &"ch01_b3_debug_enemy_self_move_speed_plus_25") == GlobalStatusRegistry.EffectState.NONE
	_assert_result(
		"Unit-local effect expires at five seconds / 单位局部效果在五秒时过期",
		local_expired,
		"The live Demo process advances the run registry by an exact five-second sample, then the real enemy target is resolved again.",
		"speed_after=%.3f base=%.3f state=%d" % [registry.resolve_target_value(id_one, SharedStatDefinition.STAT_MOVE_SPEED), base_speed, registry.get_target_effect_state(id_one, &"ch01_b3_debug_enemy_self_move_speed_plus_25")],
		"This does not validate pause UI."
	)
	_cleanup_context(context)


func _validate_integer_damage_and_armor_overflow() -> void:
	var context: Dictionary = await _create_demo_context(Vector2i(960, 540))
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var manager: TowerManager = context.get("tower_manager") as TowerManager
	var baseline_target: Node2D = _spawn_enemy_at_progress(demo, SWIFT_PROFILE, 600.0, &"b3_baseline_armor")
	await _wait_frames(1)
	var tower: AntibodyEmissionNode = manager.create_tower(baseline_target.global_position + Vector2(-100.0, 0.0)) as AntibodyEmissionNode if baseline_target != null else null
	var baseline_hp: int = int(baseline_target.call("get_hp")) if baseline_target != null else -1
	var baseline_armor: int = int(baseline_target.call("get_current_armor")) if baseline_target != null else -1
	await _wait_for_hit(demo, tower, baseline_target, 30, 0.1)
	var baseline_vfx_count: int = tower.get_active_hit_vfx_count() if tower != null else -1
	var baseline_ok: bool = tower != null and tower.get_effective_attack_damage() == 1 and baseline_vfx_count == 1 and baseline_target != null and int(baseline_target.call("get_current_armor")) == 0 and int(baseline_target.call("get_hp")) == baseline_hp
	_assert_result(
		"Baseline integer damage consumes armor before HP / 基线整数伤害先消耗护甲后生命不变",
		baseline_ok,
		"A live tower projectile and target hit-VFX signal are observed; target armor and HP are read from the real enemy runtime after body contact.",
		"damage=%d active_vfx=%d armor=%d->%d hp=%d->%d" % [tower.get_effective_attack_damage() if tower != null else -1, baseline_vfx_count, baseline_armor, int(baseline_target.call("get_current_armor")) if baseline_target != null else -1, baseline_hp, int(baseline_target.call("get_hp")) if baseline_target != null else -1],
		"This does not test armor UI, which is outside B3.4."
	)
	if baseline_target != null:
		demo.call("_resolve_enemy_record", demo.call("_find_enemy_record", baseline_target))
	await _wait_frames(2)
	var applied: bool = demo.apply_debug_tower_attack_damage_effect()
	await _tick_demo(demo, 0.8)
	if tower != null:
		tower.advance_visuals(0.2)
	var overflow_target: Node2D = _spawn_enemy_at_progress(demo, SWIFT_PROFILE, 600.0, &"b3_buffed_overflow")
	var overflow_hp: int = int(overflow_target.call("get_hp")) if overflow_target != null else -1
	await _wait_for_hit(demo, tower, overflow_target, 30, 0.1)
	var overflow_vfx_count: int = tower.get_active_hit_vfx_count() if tower != null else -1
	var buffed_ok: bool = applied and tower != null and tower.get_effective_attack_damage() == 2 and overflow_target != null and overflow_vfx_count == 1 and int(overflow_target.call("get_current_armor")) == 0 and int(overflow_target.call("get_hp")) == overflow_hp - 1
	_assert_result(
		"Tower +1 buff settles integer damage 2 with same-hit armor overflow / 塔加1增益结算整数伤害2并同击溢出护甲",
		buffed_ok,
		"The formal tower's live resolved damage, body-contact VFX signal, and real Swift armor/HP are observed separately.",
		"applied=%s damage=%d active_vfx=%d armor_after=%d hp=%d->%d" % [applied, tower.get_effective_attack_damage() if tower != null else -1, overflow_vfx_count, int(overflow_target.call("get_current_armor")) if overflow_target != null else -1, overflow_hp, int(overflow_target.call("get_hp")) if overflow_target != null else -1],
		"This does not add floating damage, rounding, or new armor behavior."
	)
	await _tick_demo(demo, 10.0)
	var expired_damage: bool = tower != null and tower.get_effective_attack_damage() == 1
	_assert_result(
		"Tower +1 damage expires back to integer baseline 1 / 塔加1伤害到期恢复整数基线1",
		expired_damage,
		"The formal Demo process advances past the ten-second duration and the live tower getter is sampled again.",
		"damage_after_10s=%d" % [tower.get_effective_attack_damage() if tower != null else -1],
		"This does not assess final game balance."
	)
	_cleanup_context(context)


func _validate_lifecycle_and_pause_contracts() -> void:
	for reason: StringName in [TemporaryStatModifier.CLEAR_REASON_VICTORY, TemporaryStatModifier.CLEAR_REASON_DEFEAT, TemporaryStatModifier.CLEAR_REASON_RUN_RESTART]:
		var context: Dictionary = await _create_demo_context(Vector2i(960, 540))
		var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
		var registry: GlobalStatusRegistry = context.get("registry") as GlobalStatusRegistry
		var applied: bool = demo != null and demo.apply_debug_tower_attack_damage_effect()
		var cleared: bool = false
		if demo != null:
			if reason == TemporaryStatModifier.CLEAR_REASON_VICTORY:
				demo.call("_trigger_victory")
			elif reason == TemporaryStatModifier.CLEAR_REASON_DEFEAT:
				demo.call("_trigger_defeat")
			else:
				cleared = demo.clear_debug_status_effects_for_lifecycle(reason)
		await _wait_frames(1)
		if reason != TemporaryStatModifier.CLEAR_REASON_RUN_RESTART:
			cleared = registry != null and registry.get_registered_effect_count() == 0
		_assert_result(
			"%s clears B3.4 Debug effects / %s清除B3.4调试效果" % [reason, reason],
			applied and cleared and registry != null and registry.get_registered_effect_count() == 0,
			"The formal Demo terminal entry is called for Victory/Defeat; the existing callable run_restart clear contract is used without adding a Restart feature.",
			"applied=%s cleared=%s effects=%d" % [applied, cleared, registry.get_registered_effect_count() if registry != null else -1],
			"This does not introduce player-facing lifecycle controls."
		)
		_cleanup_context(context)

	var pause_context: Dictionary = await _create_demo_context(Vector2i(960, 540))
	var pause_demo: Ch01DemoScene = pause_context.get("demo") as Ch01DemoScene
	var pause_registry: GlobalStatusRegistry = pause_context.get("registry") as GlobalStatusRegistry
	var pause_applied: bool = pause_demo != null and pause_demo.apply_debug_tower_attack_damage_effect()
	var elapsed_before: float = pause_registry.get_elapsed_seconds() if pause_registry != null else NAN
	await _wait_frames(3)
	var elapsed_after: float = pause_registry.get_elapsed_seconds() if pause_registry != null else NAN
	_assert_result(
		"Paused Demo processing freezes B3.4 elapsed time / 暂停Demo处理冻结B3.4经过时间",
		pause_applied and is_equal_approx(elapsed_before, elapsed_after),
		"The live Demo context disables its normal process callback, then real rendered frames pass while the run-scoped registry elapsed time is observed externally.",
		"applied=%s elapsed=%.6f->%.6f" % [pause_applied, elapsed_before, elapsed_after],
		"This proves processing-gated clock freezing, not a new player Pause UI."
	)
	_cleanup_context(pause_context)

	var hero_context: Dictionary = await _create_demo_context(Vector2i(960, 540))
	var hero_demo: Ch01DemoScene = hero_context.get("demo") as Ch01DemoScene
	var hero_registry: GlobalStatusRegistry = hero_context.get("registry") as GlobalStatusRegistry
	var hero_controller: HeroCardDemoController = hero_context.get("controller") as HeroCardDemoController
	var hero_path: Path2D = hero_context.get("path") as Path2D
	var hero_deployed: bool = hero_controller != null and _deploy_hero(hero_controller, _hero_anchor(hero_path))
	var old_hero: HeroCardGrayboxActor = hero_controller.get_manager().get_hero() if hero_deployed else null
	var old_hero_id: StringName = hero_controller.get_manager().get_global_status_target_id() if hero_controller != null else &""
	var hero_effect_applied: bool = hero_demo != null and hero_demo.apply_debug_hero_attack_interval_effect()
	await _tick_demo(hero_demo, 0.1)
	if old_hero != null:
		old_hero.take_damage(old_hero.get_hp())
	await _wait_frames(2)
	var old_unregistered: bool = hero_registry != null and not old_hero_id.is_empty() and not hero_registry.has_registered_target(old_hero_id)
	await _tick_demo(hero_demo, 10.0)
	var redeployed: bool = hero_controller != null and _deploy_hero(hero_controller, _hero_anchor(hero_path))
	var new_hero: HeroCardGrayboxActor = hero_controller.get_manager().get_hero() if redeployed else null
	var new_hero_id: StringName = hero_controller.get_manager().get_global_status_target_id() if hero_controller != null else &""
	var redeploy_remaining_only: bool = new_hero != null and new_hero_id != old_hero_id and hero_registry != null and hero_registry.get_target_effect_state(new_hero_id, &"ch01_b3_debug_hero_attack_interval_plus_25") == GlobalStatusRegistry.EffectState.NONE and is_equal_approx(new_hero.get_effective_attack_interval_seconds(), 0.8)
	_assert_result(
		"Hero death unregisters its instance and redeploy receives only remaining global time / 英雄死亡注销实例且重部署仅继承全局剩余时间",
		hero_deployed and hero_effect_applied and old_unregistered and redeployed and redeploy_remaining_only,
		"The formal Hero death signal, Manager cooldown, registry registration, and formal redeploy API are observed. The six-second effect has expired during the established ten-second cooldown.",
		"deployed=%s applied=%s old_unregistered=%s redeployed=%s ids=%s->%s state=%d interval=%.3f" % [hero_deployed, hero_effect_applied, old_unregistered, redeployed, old_hero_id, new_hero_id, hero_registry.get_target_effect_state(new_hero_id, &"ch01_b3_debug_hero_attack_interval_plus_25") if hero_registry != null else -1, new_hero.get_effective_attack_interval_seconds() if new_hero != null else NAN],
		"This does not add a second Hero or shorten the established redeploy cooldown."
	)
	_cleanup_context(hero_context)

	var unload_context: Dictionary = await _create_demo_context(Vector2i(960, 540))
	var unload_demo: Ch01DemoScene = unload_context.get("demo") as Ch01DemoScene
	var unload_registry: GlobalStatusRegistry = unload_context.get("registry") as GlobalStatusRegistry
	var unload_applied: bool = unload_demo != null and unload_demo.apply_debug_tower_attack_damage_effect()
	var unload_viewport: SubViewport = unload_context.get("viewport") as SubViewport
	if unload_viewport != null:
		unload_viewport.queue_free()
	await _wait_frames(2)
	_assert_result(
		"Scene unload clears B3.4 effects / 场景卸载清除B3.4效果",
		unload_applied and unload_registry != null and unload_registry.get_registered_effect_count() == 0,
		"A retained run registry is observed after its formal Demo SubViewport exits the SceneTree.",
		"applied=%s effects_after_unload=%d" % [unload_applied, unload_registry.get_registered_effect_count() if unload_registry != null else -1],
		"This does not alter scene ownership."
	)


func _create_demo_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "B3MinimalStatusViewport"
	viewport.size = viewport_size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	var overlay: EvidenceOverlay = EvidenceOverlay.new()
	demo.add_child(overlay)
	await _wait_frames(8)
	demo.set_process(false)
	return {
		"viewport": viewport,
		"demo": demo,
		"registry": demo.get_run_global_status_registry(),
		"tower_manager": demo.get("_tower_manager") as TowerManager,
		"controller": demo.get("_hero_card_controller") as HeroCardDemoController,
		"path": demo.call("_build_enemy_path") as Path2D,
		"overlay": overlay,
	}


func _tick_demo(demo: Ch01DemoScene, delta: float) -> void:
	if demo != null:
		demo.call("_process", delta)
	await _wait_frames(1)


func _spawn_enemy_at_progress(demo: Ch01DemoScene, profile: EnemyProfile, progress: float, key: StringName) -> Node2D:
	if demo == null:
		return null
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	if path == null or path.curve == null:
		return null
	return demo.call("_spawn_enemy", progress / path.curve.get_baked_length(), profile, key) as Node2D


func _wait_for_hit(demo: Ch01DemoScene, tower: AntibodyEmissionNode, target: Node2D, max_steps: int, step_delta: float) -> void:
	for _index: int in max_steps:
		if target == null or not is_instance_valid(target) or int(target.call("get_current_armor")) == 0:
			break
		await _tick_demo(demo, step_delta)
		if tower != null and is_instance_valid(tower):
			tower.advance_visuals(step_delta)


func _deploy_hero(controller: HeroCardDemoController, anchor: Vector2) -> bool:
	if controller == null or not anchor.is_finite():
		return false
	var preview: HeroCardPlacementResult = controller.preview_deploy(anchor)
	return controller.begin_deploy() and preview != null and preview.allowed and controller.confirm_deploy(preview)


func _hero_anchor(path: Path2D) -> Vector2:
	const HERO_PROGRESS: float = 1900.0
	if path == null or path.curve == null or path.curve.get_baked_length() <= HERO_PROGRESS:
		return Vector2.INF
	return path.curve.sample_baked(HERO_PROGRESS)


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
	var byte_count: int = FileAccess.get_file_as_bytes(path).size() if saved else 0
	var valid: bool = saved and not reread.is_empty() and reread.get_size() == viewport_size and byte_count > 1000
	_assert_result("Real Compatibility viewport %s / 真实Compatibility视口%s" % [filename, filename], valid, "A live formal Demo SubViewport is read back with GUI Compatibility and its original PNG is reopened.", "saved=%s size=%s bytes=%d" % [saved, reread.get_size() if reread != null else Vector2i.ZERO, byte_count], "A viewport does not prove final art or player acceptance.")
	if valid:
		_screenshots.append({"filename": filename, "absolute_path": path, "size_px": [viewport_size.x, viewport_size.y], "runtime_viewport": true})


func _cleanup_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _assert_result(name: String, passed: bool, basis: String, evidence: String, does_not_prove: String) -> void:
	_results.append({"name": name, "passed": passed, "independent_basis": basis, "evidence": evidence, "does_not_prove": does_not_prove})
	print("[%s] %s :: %s" % ["PASS" if passed else "FAIL", name, evidence])


func _pass_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("passed", false)):
			count += 1
	return count


func _failure_count() -> int:
	return _results.size() - _pass_count()


func _write_reports() -> bool:
	var json_path: String = _output_dir.path_join("results.json")
	var review_path: String = _output_dir.path_join("review.md")
	var command_path: String = _output_dir.path_join("command_log.txt")
	var json_file: FileAccess = FileAccess.open(json_path, FileAccess.WRITE)
	var review_file: FileAccess = FileAccess.open(review_path, FileAccess.WRITE)
	var command_file: FileAccess = FileAccess.open(command_path, FileAccess.WRITE)
	if json_file == null or review_file == null or command_file == null:
		return false
	json_file.store_string(JSON.stringify({"task_id": TASK_ID, "tests": _results, "screenshots": _screenshots, "pass_count": _pass_count(), "failure_count": _failure_count()}, "\t") + "\n")
	review_file.store_string("# %s\n\nResult: %d/%d PASS.\n\n" % [TASK_ID, _pass_count(), _results.size()])
	for result: Dictionary in _results:
		review_file.store_string("- %s: %s\n  - Basis: %s\n  - Evidence: %s\n  - Does not prove: %s\n" % ["PASS" if bool(result.get("passed", false)) else "FAIL", String(result.get("name", "")), String(result.get("independent_basis", "")), String(result.get("evidence", "")), String(result.get("does_not_prove", ""))])
	command_file.store_string("Run with GUI Compatibility and --ch01-b3-status-debug-output=<absolute stable directory>.\n")
	return true


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var requested: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			return requested.simplify_path() if requested.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(requested).simplify_path()
	return ""

