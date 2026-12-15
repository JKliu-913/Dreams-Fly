extends Node

## Independent narrow validation for B2-02. It never sets a Hero target directly.

const TASK_ID: String = "CH01-B2-03-COORDINATOR-BOUND-MUZZLE-VALIDATION"
const OUTPUT_ARG_PREFIX: String = "--ch01-b2-coordinator-muzzle-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const ENEMY_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const VIEWPORT_SIZES: Array[Vector2i] = [Vector2i(1536, 864), Vector2i(960, 540)]
const HERO_PROGRESS: float = 1900.0
const TARGET_PROGRESS_OFFSET: float = 170.0
const F02_WAIT_FRAME_LIMIT: int = 90
const PRIOR_LIFECYCLE_LOG: String = "/Users/liu0913/Documents/new game/docs/screenshots/ch01_b2_02_hero_temp_buff_runtime_integration/gui_smoke_r3.log"

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []


class EvidenceOverlay:
	extends CanvasLayer

	var _panel: PanelContainer
	var _label: Label

	func _ready() -> void:
		layer = 120
		_panel = PanelContainer.new()
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(0.02, 0.04, 0.08, 0.9)
		style.border_color = Color(0.18, 0.88, 1.0, 0.95)
		style.set_border_width_all(2)
		_panel.add_theme_stylebox_override("panel", style)
		add_child(_panel)
		_label = Label.new()
		_label.add_theme_color_override("font_color", Color.WHITE)
		_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_label.add_theme_constant_override("outline_size", 2)
		_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_panel.add_child(_label)

	func show_f02(viewport_size: Vector2i) -> void:
		var large_view: bool = viewport_size.x >= 1200
		_panel.position = Vector2(float(viewport_size.x) - (518.0 if large_view else 352.0), 14.0)
		_panel.custom_minimum_size = Vector2(504.0 if large_view else 338.0, 114.0 if large_view else 88.0)
		_label.add_theme_font_size_override("font_size", 16 if large_view else 12)
		_label.text = "VALIDATION OVERLAY / 验证叠层\nNOT RUNTIME UI / 非正式运行界面\nB2 ACTIVE / B2已生效  |  BOUND / 目标已绑定\nF02 PROJECTILE + MUZZLE / F02投射物与枪口反馈"


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result(
		"Stable Coordinator validation directory is writable / 稳定Coordinator验证目录可写",
		output_ready,
		"The requested stable output location is created and read independently from the Demo.",
		"output=%s" % _output_dir,
		"Directory access does not prove runtime behavior."
	)
	if output_ready:
		_validate_prior_lifecycle_evidence()
		for viewport_size: Vector2i in VIEWPORT_SIZES:
			await _validate_coordinator_bound_f02(viewport_size)
	var reports_written: bool = output_ready and _write_reports()
	var passed: bool = output_ready and reports_written and _failure_count() == 0
	print("CH01_B2_COORDINATOR_BOUND_MUZZLE_VALIDATION tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_prior_lifecycle_evidence() -> void:
	var prior_log: String = FileAccess.get_file_as_string(PRIOR_LIFECYCLE_LOG)
	var reusable: bool = (
		prior_log.contains("hero_death clears the deployed temporary effect")
		and prior_log.contains("victory clears the deployed temporary effect")
		and prior_log.contains("defeat clears the deployed temporary effect")
		and prior_log.contains("Scene unload clears the live temporary effect")
	)
	_assert_result(
		"B2-02 lifecycle clear smoke remains citable / B2-02生命周期清除烟雾证据仍可引用",
		reusable,
		"The existing stable B2-02 GUI log is read as a separate evidence source; this narrow task does not rerun or modify that fixture.",
		"path=%s death=%s victory=%s defeat=%s unload=%s" % [PRIOR_LIFECYCLE_LOG, prior_log.contains("hero_death clears"), prior_log.contains("victory clears"), prior_log.contains("defeat clears"), prior_log.contains("Scene unload clears")],
		"This check only establishes that the prior lifecycle evidence exists; it does not replace a future full independent B2 lifecycle review."
	)


func _validate_coordinator_bound_f02(viewport_size: Vector2i) -> void:
	var context: Dictionary = await _create_demo_context(viewport_size)
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var controller: HeroCardDemoController = context.get("controller") as HeroCardDemoController
	var viewport: SubViewport = context.get("viewport") as SubViewport
	var overlay: EvidenceOverlay = context.get("overlay") as EvidenceOverlay
	if demo == null or controller == null or viewport == null or overlay == null:
		_assert_result(
			"Formal Demo validation context is available / 正式Demo验证上下文可用",
			false,
			"A live formal Demo scene, HeroCard controller, SubViewport, and evidence-only overlay must all exist.",
			"demo=%s controller=%s viewport=%s overlay=%s" % [demo, controller, viewport, overlay],
			"No F02 conclusion is possible without the formal owners."
		)
		_cleanup_context(context)
		return

	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var path_length: float = path.curve.get_baked_length() if path != null and path.curve != null else 0.0
	var hero_anchor: Vector2 = path.curve.sample_baked(HERO_PROGRESS) if path_length > HERO_PROGRESS else Vector2.INF
	var preview: HeroCardPlacementResult = controller.preview_deploy(hero_anchor)
	var deployed: bool = controller.begin_deploy() and preview != null and preview.allowed and controller.confirm_deploy(preview)
	var hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if deployed else null
	var target_progress: float = HERO_PROGRESS + TARGET_PROGRESS_OFFSET
	var enemy: Node2D = demo.call("_spawn_enemy", target_progress / path_length, ENEMY_PROFILE, &"b2_coordinator_muzzle") as Node2D if path_length > target_progress else null
	var record: Dictionary = demo.call("_find_enemy_record", enemy) as Dictionary if enemy != null else {}
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	var adapter: HeroCardEnemyAdapter = record.get("hero_card_adapter") as HeroCardEnemyAdapter
	if follow != null:
		follow.progress = target_progress
		record["progress"] = target_progress
	controller.tick(0.0)
	var bound_before_activation: bool = controller.get_bound_enemy() == enemy and adapter != null and controller.get_enemy_adapter(enemy) == adapter
	controller.tick(1.0)
	await _wait_frames(1)
	var active: bool = hero != null and hero.get_deploy_modifier_state() == TemporaryModifierRuntime.EffectState.ACTIVE and is_equal_approx(hero.get_effective_attack_interval_seconds(), 0.4)
	_assert_result(
		"Successful deployment activates B2 at the resolved 0.4-second interval / 成功部署在已结算0.4秒间隔下激活B2",
		deployed and active,
		"The formal Hero manager deployment and the Hero's resolved local shared stat are observed after the 1-second B2 delay.",
		"size=%s deployed=%s state=%s interval=%.3f" % [viewport_size, deployed, hero.get_deploy_modifier_state() if hero != null else -1, hero.get_effective_attack_interval_seconds() if hero != null else NAN],
		"This does not assess balance or any other temporary effect."
	)
	_assert_result(
		"Real spawned enemy is registered and Coordinator-bound / 真实生成敌人已注册并由Coordinator绑定",
		bound_before_activation and controller.get_bound_enemy() == enemy and controller.get_registered_enemy_count() >= 1,
		"The formal Demo spawn route creates the PathFollow record and registers its actual adapter; Coordinator public state is compared with that record.",
		"enemy=%s adapter=%s bound=%s registered=%d progress=%.3f" % [enemy != null, adapter != null, controller.get_bound_enemy() == enemy, controller.get_registered_enemy_count(), follow.progress if follow != null else NAN],
		"This does not cover target tie-breaks among multiple legal enemies."
	)

	var binder: HeroCardShooterVisualBinder = controller.get_visual_binder()
	var visual: MacrophageShooterRuntimeActor = binder.get_visual_actor() if binder != null else null
	var attack_started: Array[Dictionary] = []
	var binder_aimed: Array[Dictionary] = []
	var actor_f02: Array[Dictionary] = []
	if binder != null:
		binder.visual_attack_started.connect(func(target: Node2D, direction: StringName) -> void:
			attack_started.append({"target": target, "direction": direction})
		)
		binder.visual_projectile_aimed.connect(func(projectile: MacrophageShooterProjectilePreview, muzzle_world: Vector2, target_world: Vector2, direction_error: float) -> void:
			binder_aimed.append({"projectile": projectile, "muzzle_world": muzzle_world, "target_world": target_world, "direction_error": direction_error})
		)
	if visual != null:
		visual.projectile_spawned.connect(func(projectile: MacrophageShooterProjectilePreview, direction: StringName, frame_index: int, muzzle_world: Vector2) -> void:
			var glow: Polygon2D = visual.get_node_or_null("TemporaryModifierMuzzleGlow") as Polygon2D
			actor_f02.append({"projectile": projectile, "direction": direction, "frame_index": frame_index, "muzzle_world": muzzle_world, "muzzle_glow_visible": glow != null and glow.visible, "active_feedback": visual.is_temporary_modifier_feedback_active()})
			overlay.show_f02(viewport_size)
		)
	var wait_frames: int = 0
	while actor_f02.is_empty() and wait_frames < F02_WAIT_FRAME_LIMIT:
		await _wait_frames(1)
		wait_frames += 1
	var f02: Dictionary = actor_f02[0] if not actor_f02.is_empty() else {}
	var projectile: MacrophageShooterProjectilePreview = f02.get("projectile") as MacrophageShooterProjectilePreview
	var f02_valid: bool = (
		bound_before_activation
		and binder_aimed.size() == 1
		and actor_f02.size() == 1
		and int(f02.get("frame_index", 0)) == 2
		and bool(f02.get("active_feedback", false))
		and bool(f02.get("muzzle_glow_visible", false))
		and projectile != null
		and is_instance_valid(projectile)
	)
	_assert_result(
		"Coordinator-authorized Binder reaches F02 with one projectile and muzzle feedback / Coordinator授权的Binder在F02产生一枚投射物与枪口反馈",
		f02_valid,
		"Coordinator bound state, Binder's aimed signal, and the formal visual actor's F02 spawn signal are independent observations of the same live path.",
		"wait_frames=%d attack_observed_after_listener=%d aimed=%d f02=%d frame=%d active=%s glow=%s projectile=%s" % [wait_frames, attack_started.size(), binder_aimed.size(), actor_f02.size(), int(f02.get("frame_index", 0)), bool(f02.get("active_feedback", false)), bool(f02.get("muzzle_glow_visible", false)), projectile != null and is_instance_valid(projectile)],
		"This proves the spawn feedback path, not projectile impact or final VFX art quality."
	)
	if f02_valid:
		await _capture_f02_viewport(viewport, viewport_size, "hero_temp_buff_coordinator_bound_f02_%dx%d.png" % [viewport_size.x, viewport_size.y])
	_cleanup_context(context)


func _create_demo_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "B2CoordinatorBoundMuzzleViewport"
	viewport.size = viewport_size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	var overlay: EvidenceOverlay = EvidenceOverlay.new()
	demo.add_child(overlay)
	await _wait_frames(8)
	return {
		"viewport": viewport,
		"demo": demo,
		"overlay": overlay,
		"controller": demo.get("_hero_card_controller") as HeroCardDemoController,
	}


func _capture_f02_viewport(viewport: SubViewport, viewport_size: Vector2i, filename: String) -> void:
	var display_name: String = DisplayServer.get_name().to_lower()
	var adapter: String = RenderingServer.get_video_adapter_name().to_lower()
	if OS.has_feature("headless") or display_name == "headless" or adapter.contains("dummy"):
		_assert_result(
			"Real F02 viewport %s / 真实F02视口%s" % [filename, filename],
			false,
			"A GUI Compatibility renderer is required for runtime viewport evidence.",
			"display=%s adapter=%s" % [display_name, adapter],
			"Headless output cannot substitute for this evidence."
		)
		return
	await _wait_frames(1)
	var image: Image = viewport.get_texture().get_image() if viewport.get_texture() != null else Image.new()
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport_size and image.save_png(path) == OK
	var reread: Image = Image.load_from_file(path) if saved else Image.new()
	var valid: bool = saved and not reread.is_empty() and reread.get_size() == viewport_size and FileAccess.get_file_as_bytes(path).size() > 1000
	_assert_result(
		"Real F02 viewport %s / 真实F02视口%s" % [filename, filename],
		valid,
		"The active formal Demo, real Coordinator-bound enemy, and F02 evidence overlay are read back from a GUI Compatibility SubViewport.",
		"saved=%s size=%s" % [saved, reread.get_size() if reread != null else Vector2i.ZERO],
		"A screenshot does not independently prove body-impact settlement or final art acceptance."
	)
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
	_results.append({
		"acceptance_target": target,
		"passed": passed,
		"independent_basis": basis,
		"output_evidence": evidence,
		"does_not_prove": does_not_prove,
	})
	print("%s: %s :: %s" % ["PASS" if passed else "FAIL", target, evidence])


func _write_reports() -> bool:
	var results_file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	var review_file: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	var command_file: FileAccess = FileAccess.open(_output_dir.path_join("command_log.txt"), FileAccess.WRITE)
	if results_file == null or review_file == null or command_file == null:
		return false
	results_file.store_string(JSON.stringify({"task": TASK_ID, "kind": "independent_coordinator_bound_validation", "results": _results, "screenshots": _screenshots}, "\t"))
	review_file.store_string("# Ch01 B2 Coordinator-Bound Muzzle Validation / Ch01 B2 Coordinator绑定枪口验证\n\n- Result / 结果: %d/%d PASS.\n- Runtime changes / 运行修改: none. / 无。\n- Scope / 范围: real registered enemy -> EngagementCoordinator -> Binder -> F02 projectile/muzzle path. / 真实注册敌人 -> EngagementCoordinator -> Binder -> F02投射物/枪口路径。\n- Real viewport / 真实视口: %s\n- Does not prove / 不证明: body-impact, balance, final VFX art, semantic review, or user acceptance.\n" % [_pass_count(), _results.size(), JSON.stringify(_screenshots)])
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

