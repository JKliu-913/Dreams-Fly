extends Node

## Independent B3.3 validation. It observes formal owner lifecycles through the
## run-owned registry and real Demo entry points; it never applies a status effect.

const TASK_ID: String = "CH01-B3-03-REAL-OWNER-REGISTRATION"
const OUTPUT_ARG_PREFIX: String = "--ch01-b3-owner-registration-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const SWIFT_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres")
const DENSE_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres")
const TOWER_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv1_profile.tres")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const CORE_PROFILE: CoreProfile = preload("res://ch01_lotus_core_profile.tres")
const VIEWPORT_SIZES: Array[Vector2i] = [Vector2i(1536, 864), Vector2i(960, 540)]
const HERO_PROGRESS: float = 1900.0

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
		style.border_color = Color(0.23, 0.9, 0.64, 0.96)
		style.set_border_width_all(2)
		_panel.add_theme_stylebox_override("panel", style)
		add_child(_panel)
		_label = Label.new()
		_label.add_theme_color_override("font_color", Color.WHITE)
		_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_label.add_theme_constant_override("outline_size", 2)
		_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_panel.add_child(_label)

	func show_owner_state(viewport_size: Vector2i, state: String) -> void:
		var large: bool = viewport_size.x >= 1200
		_panel.position = Vector2(14.0, 14.0)
		_panel.custom_minimum_size = Vector2(514.0 if large else 340.0, 110.0 if large else 82.0)
		_label.add_theme_font_size_override("font_size", 16 if large else 12)
		_label.text = "B3.3 VALIDATION / B3.3验证\nNOT RUNTIME UI / 非正式运行界面\n%s\nCORE + TOWER + HERO + ENEMY REGISTERED / 四类所有者已注册" % state


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result(
		"Stable B3.3 validation directory is writable / 稳定B3.3验证目录可写",
		output_ready,
		"The evidence directory is opened before formal Demo instances are created.",
		"output=%s" % _output_dir,
		"Directory access does not prove gameplay behavior."
	)
	if output_ready:
		_validate_profile_contracts()
		await _validate_real_owner_registration()
		await _validate_armor_resolution()
		for viewport_size: Vector2i in VIEWPORT_SIZES:
			await _capture_real_owner_viewport(viewport_size)
	var reports_written: bool = output_ready and _write_reports()
	var passed: bool = output_ready and reports_written and _failure_count() == 0
	print("CH01_B3_REAL_OWNER_REGISTRATION tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_profile_contracts() -> void:
	var exact_values: bool = (
		SLIME_PROFILE.get_effective_armor_max() == 0
		and SWIFT_PROFILE.get_effective_armor_max() == 1
		and DENSE_PROFILE.get_effective_armor_max() == 4
		and CORE_PROFILE.get_effective_armor_max() == 3
		and _resolve_armor(TOWER_PROFILE.shared_stat_block) == 0
		and _resolve_armor(HERO_PROFILE.shared_stat_block) == 0
	)
	_assert_result(
		"Six approved armor test values are explicit / 六项已确认护甲测试值明确",
		exact_values,
		"The six formal Profile stat blocks are read directly, not inferred from missing fields.",
		"slime=%d swift=%d dense=%d core=%d tower=%d hero=%d" % [SLIME_PROFILE.get_effective_armor_max(), SWIFT_PROFILE.get_effective_armor_max(), DENSE_PROFILE.get_effective_armor_max(), CORE_PROFILE.get_effective_armor_max(), _resolve_armor(TOWER_PROFILE.shared_stat_block), _resolve_armor(HERO_PROFILE.shared_stat_block)],
		"It does not prove future balance values."
	)
	var valid_subsets: bool = (
		SLIME_PROFILE.shared_stat_block != null and SLIME_PROFILE.shared_stat_block.is_valid()
		and CORE_PROFILE.shared_stat_block != null and CORE_PROFILE.shared_stat_block.is_valid()
		and TOWER_PROFILE.shared_stat_block != null and TOWER_PROFILE.shared_stat_block.is_valid()
		and HERO_PROFILE.shared_stat_block != null and HERO_PROFILE.shared_stat_block.is_valid()
	)
	_assert_result(
		"Actual nonempty owner stat subsets remain valid / 真实非空所有者属性子集保持有效",
		valid_subsets,
		"Formal Profile blocks are independently inspected after UnitStatBlock subset validation changed.",
		"enemy_defs=%d core_defs=%d tower_defs=%d hero_defs=%d" % [SLIME_PROFILE.shared_stat_block.stat_definitions.size() if SLIME_PROFILE.shared_stat_block != null else -1, CORE_PROFILE.shared_stat_block.stat_definitions.size() if CORE_PROFILE.shared_stat_block != null else -1, TOWER_PROFILE.shared_stat_block.stat_definitions.size() if TOWER_PROFILE.shared_stat_block != null else -1, HERO_PROFILE.shared_stat_block.stat_definitions.size() if HERO_PROFILE.shared_stat_block != null else -1],
		"It does not prove status effects are applied."
	)
	var invalid_block: UnitStatBlock = UnitStatBlock.new()
	invalid_block.unit_id = &"invalid_empty"
	_assert_result(
		"Missing UnitStatBlock definitions fail closed / 缺失单位属性定义失败关闭",
		not invalid_block.is_valid() and is_nan(invalid_block.resolve_value(SharedStatDefinition.STAT_ARMOR_MAX)),
		"An independent empty block is queried through the public validation contract.",
		"valid=%s resolved=%s" % [invalid_block.is_valid(), invalid_block.resolve_value(SharedStatDefinition.STAT_ARMOR_MAX)],
		"It does not mutate formal runtime Profiles."
	)


func _validate_real_owner_registration() -> void:
	var context: Dictionary = await _create_demo_context(Vector2i(960, 540))
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var registry: GlobalStatusRegistry = demo.get_run_global_status_registry() if demo != null else null
	if demo == null or registry == null:
		_assert_result("Formal Demo registry context is available / 正式Demo注册表上下文可用", false, "A live Demo must own the non-Autoload registry.", "demo=%s registry=%s" % [demo, registry], "No lifecycle conclusion is possible.")
		_cleanup_context(context)
		return
	var core_id: StringName = &"ch01_lotus_core"
	_assert_result(
		"Core registers at run initialization / 主城在单局初始化时注册",
		registry.has_registered_target(core_id) and registry.get_registered_target_category(core_id) == StatusEffectProfile.TARGET_CATEGORY_CORE,
		"The formal Demo initialization owns the registry; category is read back through a narrow registry query.",
		"id=%s category=%s count=%d" % [core_id, registry.get_registered_target_category(core_id), registry.get_registered_target_count()],
		"It does not apply a run-global effect."
	)

	var tower_manager: TowerManager = demo.get("_tower_manager") as TowerManager
	var tower: Node2D = tower_manager.create_tower(Vector2(520.0, 520.0)) if tower_manager != null else null
	await _wait_frames(1)
	var tower_id: StringName = tower_manager.get_global_status_target_id(tower) if tower_manager != null else &""
	var tower_registered: bool = not tower_id.is_empty() and registry.has_registered_target(tower_id) and registry.get_registered_target_category(tower_id) == StatusEffectProfile.TARGET_CATEGORY_TOWER
	var tower_removed: bool = tower_manager.remove_tower(tower) if tower_manager != null and tower != null else false
	await _wait_frames(2)
	_assert_result(
		"Tower creation registers and removal unregisters / 建塔注册且移除注销",
		tower_registered and tower_removed and not registry.has_registered_target(tower_id),
		"The real TowerManager create_tower/remove_tower path is used, then the registry is queried externally.",
		"registered=%s removed=%s id=%s after=%s" % [tower_registered, tower_removed, tower_id, registry.has_registered_target(tower_id)],
		"It does not validate placement affordability or sell refund."
	)

	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var anchor: Vector2 = path.curve.sample_baked(HERO_PROGRESS) if path != null and path.curve != null and path.curve.get_baked_length() > HERO_PROGRESS else Vector2.INF
	var preview: HeroCardPlacementResult = controller.preview_deploy(anchor) if controller != null else null
	var deployed: bool = controller != null and controller.begin_deploy() and preview != null and preview.allowed and controller.confirm_deploy(preview)
	var hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if deployed and controller != null else null
	var hero_id: StringName = controller.get_global_status_target_id() if controller != null else &""
	var hero_registered: bool = hero != null and not hero_id.is_empty() and registry.has_registered_target(hero_id) and registry.get_registered_target_category(hero_id) == StatusEffectProfile.TARGET_CATEGORY_HERO
	if hero != null:
		hero.take_damage(hero.get_hp())
	await _wait_frames(2)
	_assert_result(
		"Hero deployment registers and death unregisters / 英雄部署注册且死亡注销",
		deployed and hero_registered and not registry.has_registered_target(hero_id) and controller.get_manager().get_hero() == null,
		"The formal HeroCard controller deploy path and actor death signal drive registration cleanup.",
		"deployed=%s id=%s registered=%s after=%s hero=%s" % [deployed, hero_id, hero_registered, registry.has_registered_target(hero_id), controller.get_manager().get_hero()],
		"It does not verify the later redeploy cooldown duration."
	)

	var all_enemy_categories_match: bool = true
	var all_enemy_unregistered: bool = true
	for profile: EnemyProfile in [SLIME_PROFILE, SWIFT_PROFILE, DENSE_PROFILE]:
		var enemy: Node2D = demo.call("_spawn_enemy", 0.1, profile, StringName("b3_owner_%s" % profile.enemy_id)) as Node2D
		var enemy_id: StringName = demo.get_enemy_global_status_target_id(enemy)
		all_enemy_categories_match = all_enemy_categories_match and enemy != null and not enemy_id.is_empty() and registry.has_registered_target(enemy_id) and registry.get_registered_target_category(enemy_id) == StatusEffectProfile.TARGET_CATEGORY_ENEMY
		if enemy != null:
			enemy.call("take_damage", int(enemy.call("get_hp")) + int(enemy.call("get_current_armor")))
		await _wait_frames(1)
		all_enemy_unregistered = all_enemy_unregistered and not registry.has_registered_target(enemy_id)
	_assert_result(
		"All three real enemy Profiles register and death unregisters / 三类真实敌人注册且死亡注销",
		all_enemy_categories_match and all_enemy_unregistered,
		"Formal Demo spawning and each enemy died signal are observed across the three formal EnemyProfiles.",
		"category_match=%s unregistered=%s" % [all_enemy_categories_match, all_enemy_unregistered],
		"It does not prove wave pacing or visual death polish."
	)

	var leaked_enemy: Node2D = demo.call("_spawn_enemy", 0.2, SLIME_PROFILE, &"b3_absorption") as Node2D
	var leaked_id: StringName = demo.get_enemy_global_status_target_id(leaked_enemy)
	var leaked_record: Dictionary = demo.call("_find_enemy_record", leaked_enemy) as Dictionary if leaked_enemy != null else {}
	var leaked_follow: PathFollow2D = leaked_record.get("follow") as PathFollow2D
	if leaked_follow != null:
		leaked_follow.progress = float(demo.call("_get_goal_absorption_progress"))
		demo.call("_update_enemy_movement", 0.0)
	await _wait_frames(2)
	_assert_result(
		"Leak absorption unregisters enemy owner / 漏怪吸收注销敌人所有者",
		not leaked_id.is_empty() and not registry.has_registered_target(leaked_id),
		"The real PathFollow absorption threshold is reached through the formal Demo movement update.",
		"id=%s registered_after=%s" % [leaked_id, registry.has_registered_target(leaked_id)],
		"It does not validate user-facing absorption art."
	)

	var cleanup_enemy: Node2D = demo.call("_spawn_enemy", 0.25, SLIME_PROFILE, &"b3_record_cleanup") as Node2D
	var cleanup_id: StringName = demo.get_enemy_global_status_target_id(cleanup_enemy)
	var cleanup_record: Dictionary = demo.call("_find_enemy_record", cleanup_enemy) as Dictionary if cleanup_enemy != null else {}
	demo.call("_resolve_enemy_record", cleanup_record)
	await _wait_frames(2)
	_assert_result(
		"Record cleanup unregisters enemy owner / 记录清理注销敌人所有者",
		not cleanup_id.is_empty() and not registry.has_registered_target(cleanup_id),
		"The formal record-resolution cleanup entry point is called with a live spawned record.",
		"id=%s registered_after=%s" % [cleanup_id, registry.has_registered_target(cleanup_id)],
		"It does not validate a future registry-wide teardown policy."
	)

	var duplicate_rejected: bool = not registry.register_target(core_id, StatusEffectProfile.TARGET_CATEGORY_CORE, CORE_PROFILE.shared_stat_block)
	var invalid_category_rejected: bool = not registry.register_target(&"b3_invalid_category", &"unknown", CORE_PROFILE.shared_stat_block)
	_assert_result(
		"Duplicate target identity and illegal category fail closed / 重复目标身份与非法类别失败关闭",
		duplicate_rejected and invalid_category_rejected,
		"The live registry rejects a duplicate core identity and an explicit unknown category without node discovery.",
		"duplicate=%s invalid_category=%s" % [duplicate_rejected, invalid_category_rejected],
		"It does not exercise run-global effect application."
	)
	_cleanup_context(context)


func _validate_armor_resolution() -> void:
	var context: Dictionary = await _create_demo_context(Vector2i(960, 540))
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		_assert_result("Armor validation Demo context is available / 护甲验证Demo上下文可用", false, "A live formal Demo is required.", "demo=%s" % demo, "No armor conclusion is possible.")
		_cleanup_context(context)
		return
	var swift: Node2D = demo.call("_spawn_enemy", 0.1, SWIFT_PROFILE, &"b3_swift_armor") as Node2D
	var swift_start_hp: int = int(swift.call("get_hp")) if swift != null else -1
	var swift_start_armor: int = int(swift.call("get_current_armor")) if swift != null else -1
	if swift != null:
		swift.call("take_damage", 1)
	var swift_armor_only: bool = swift != null and int(swift.call("get_hp")) == swift_start_hp and int(swift.call("get_current_armor")) == 0
	if swift != null:
		swift.call("take_damage", 3)
	var swift_overflow: bool = swift != null and int(swift.call("get_hp")) == 0 and int(swift.call("get_current_armor")) == 0 and bool(swift.call("is_dead"))
	_assert_result(
		"Enemy armor absorbs then overflows into HP once / 敌人护甲先吸收且同击一次溢出生命",
		swift_start_hp == 2 and swift_start_armor == 1 and swift_armor_only and swift_overflow,
		"A live formal swift-droplet actor receives two explicit damage calls through its runtime take_damage method.",
		"start_hp=%d start_armor=%d armor_only=%s overflow=%s" % [swift_start_hp, swift_start_armor, swift_armor_only, swift_overflow],
		"It does not prove an armor bar or armor regeneration."
	)

	var dense: Node2D = demo.call("_spawn_enemy", 0.15, DENSE_PROFILE, &"b3_dense_armor") as Node2D
	if dense != null:
		dense.call("take_damage", 4)
	var dense_exhausted: bool = dense != null and int(dense.call("get_hp")) == 12 and int(dense.call("get_current_armor")) == 0
	if dense != null:
		dense.call("take_damage", 1)
	var dense_direct_after_exhaustion: bool = dense != null and int(dense.call("get_hp")) == 11 and int(dense.call("get_current_armor")) == 0
	_assert_result(
		"Exhausted enemy armor routes later damage directly to HP / 敌人护甲耗尽后后续伤害直达生命",
		dense_exhausted and dense_direct_after_exhaustion,
		"A live formal dense-cluster actor is observed before and after armor exhaustion.",
		"exhausted=%s direct_after=%s" % [dense_exhausted, dense_direct_after_exhaustion],
		"It does not prove percentage damage reduction."
	)

	var slime: Node2D = demo.call("_spawn_enemy", 0.2, SLIME_PROFILE, &"b3_slime_no_armor") as Node2D
	var slime_hp: int = int(slime.call("get_hp")) if slime != null else -1
	if slime != null:
		slime.call("take_damage", 1)
	var slime_direct: bool = slime != null and int(slime.call("get_current_armor")) == 0 and int(slime.call("get_hp")) == slime_hp - 1
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var anchor: Vector2 = path.curve.sample_baked(HERO_PROGRESS) if path != null and path.curve != null and path.curve.get_baked_length() > HERO_PROGRESS else Vector2.INF
	var preview: HeroCardPlacementResult = controller.preview_deploy(anchor) if controller != null else null
	var deployed: bool = controller != null and controller.begin_deploy() and preview != null and preview.allowed and controller.confirm_deploy(preview)
	var hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if deployed and controller != null else null
	var hero_hp: int = hero.get_hp() if hero != null else -1
	if hero != null:
		hero.take_damage(1)
	var hero_direct: bool = hero != null and hero.get_hp() == hero_hp - 1 and _resolve_armor(HERO_PROFILE.shared_stat_block) == 0
	_assert_result(
		"Zero-armor slime and hero use direct HP paths / 零护甲软泥怪与英雄直接结算生命",
		slime_direct and hero_direct,
		"Live formal slime and hero actors receive damage; both Profiles explicitly resolve armor_max to zero.",
		"slime_direct=%s hero_direct=%s tower_armor=%d" % [slime_direct, hero_direct, _resolve_armor(TOWER_PROFILE.shared_stat_block)],
		"The antibody node is not an attackable unit in the current rules, so its explicit zero armor is configuration-only here."
	)

	var base_hp: int = int(demo.get("_base_hp"))
	var base_armor: int = demo.get_base_current_armor()
	demo.call("_apply_base_damage", 2)
	var core_armor_only: bool = demo.get_base_current_armor() == 1 and int(demo.get("_base_hp")) == base_hp
	demo.call("_apply_base_damage", 3)
	var core_overflow: bool = demo.get_base_current_armor() == 0 and int(demo.get("_base_hp")) == base_hp - 2
	demo.call("_apply_base_damage", 1)
	var core_direct_after: bool = demo.get_base_current_armor() == 0 and int(demo.get("_base_hp")) == base_hp - 3
	_assert_result(
		"Core armor absorbs, overflows, then allows direct HP damage / 主城护甲吸收、溢出后直达生命",
		base_hp == 10 and base_armor == 3 and core_armor_only and core_overflow and core_direct_after,
		"The live formal Demo base damage handler is invoked and its private runtime armor is observed through a public read-only query.",
		"hp=%d armor=%d armor_only=%s overflow=%s direct_after=%s" % [base_hp, base_armor, core_armor_only, core_overflow, core_direct_after],
		"It does not prove the deferred armor UI."
	)
	_cleanup_context(context)


func _capture_real_owner_viewport(viewport_size: Vector2i) -> void:
	var context: Dictionary = await _create_demo_context(viewport_size)
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var registry: GlobalStatusRegistry = demo.get_run_global_status_registry() if demo != null else null
	var overlay: EvidenceOverlay = context.get("overlay") as EvidenceOverlay
	var tower_manager: TowerManager = demo.get("_tower_manager") as TowerManager if demo != null else null
	var tower: Node2D = tower_manager.create_tower(Vector2(520.0, 520.0)) if tower_manager != null else null
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController if demo != null else null
	var path: Path2D = demo.call("_build_enemy_path") as Path2D if demo != null else null
	var anchor: Vector2 = path.curve.sample_baked(HERO_PROGRESS) if path != null and path.curve != null and path.curve.get_baked_length() > HERO_PROGRESS else Vector2.INF
	var preview: HeroCardPlacementResult = controller.preview_deploy(anchor) if controller != null else null
	var deployed: bool = controller != null and controller.begin_deploy() and preview != null and preview.allowed and controller.confirm_deploy(preview)
	var enemy: Node2D = demo.call("_spawn_enemy", 0.15, SWIFT_PROFILE, &"b3_viewport") as Node2D if demo != null else null
	await _wait_frames(3)
	if overlay != null:
		overlay.show_owner_state(viewport_size, "REGISTERED / 已注册")
	var all_visible_owners_registered: bool = registry != null and tower != null and deployed and enemy != null and registry.get_registered_target_count() >= 4
	await _capture_viewport(context.get("viewport") as SubViewport, viewport_size, "b3_real_owners_%dx%d.png" % [viewport_size.x, viewport_size.y], all_visible_owners_registered)
	_cleanup_context(context)


func _create_demo_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "B3RealOwnerRegistrationViewport"
	viewport.size = viewport_size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	var overlay: EvidenceOverlay = EvidenceOverlay.new()
	demo.add_child(overlay)
	await _wait_frames(8)
	return {"viewport": viewport, "demo": demo, "overlay": overlay}


func _capture_viewport(viewport: SubViewport, viewport_size: Vector2i, filename: String, owners_registered: bool) -> void:
	var display_name: String = DisplayServer.get_name().to_lower()
	var adapter: String = RenderingServer.get_video_adapter_name().to_lower()
	if OS.has_feature("headless") or display_name == "headless" or adapter.contains("dummy"):
		_assert_result("Real owner viewport %s / 真实所有者视口%s" % [filename, filename], false, "A GUI Compatibility renderer is required.", "display=%s adapter=%s" % [display_name, adapter], "Headless output cannot substitute for runtime viewport evidence.")
		return
	await _wait_frames(2)
	var image: Image = viewport.get_texture().get_image() if viewport != null and viewport.get_texture() != null else Image.new()
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport_size and image.save_png(path) == OK
	var reread: Image = Image.load_from_file(path) if saved else Image.new()
	var valid: bool = owners_registered and saved and not reread.is_empty() and reread.get_size() == viewport_size and FileAccess.get_file_as_bytes(path).size() > 1000
	_assert_result("Real owner viewport %s / 真实所有者视口%s" % [filename, filename], valid, "A GUI Compatibility SubViewport contains real Demo owners created through their formal paths.", "owners_registered=%s saved=%s size=%s" % [owners_registered, saved, reread.get_size() if reread != null else Vector2i.ZERO], "A viewport does not prove final art or player acceptance.")
	if valid:
		_screenshots.append({"filename": filename, "absolute_path": path, "size_px": [viewport_size.x, viewport_size.y], "runtime_viewport": true})


func _resolve_armor(stat_block: UnitStatBlock) -> int:
	if stat_block == null:
		return -1
	var value: float = stat_block.resolve_value(SharedStatDefinition.STAT_ARMOR_MAX)
	return int(value) if is_finite(value) and is_equal_approx(value, roundf(value)) else -1


func _cleanup_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(2)


func _wait_frames(count: int) -> void:
	for _index: int in range(count):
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
	results_file.store_string(JSON.stringify({"task": TASK_ID, "kind": "independent_real_owner_registration", "results": _results, "screenshots": _screenshots}, "\t"))
	review_file.store_string("# Ch01 B3.3 Real Owner Registration / Ch01 B3.3真实所有者注册\n\n- Result / 结果: %d/%d PASS.\n- Runtime changes / 运行修改: B3.3 owner registration and armor only. / 仅B3.3所有者注册与护甲。\n- Screenshots / 真实视口: %s\n- Does not prove / 不证明: B3.4 effect application, B3.5 armor UI, balance, final art, semantic review, or user acceptance.\n" % [_pass_count(), _results.size(), JSON.stringify(_screenshots)])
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

