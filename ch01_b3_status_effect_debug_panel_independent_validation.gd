extends Node

const TASK_ID: String = "CH01-B3-STATUS-EFFECT-DEBUG-PANEL-VALIDATION-01"
const OUTPUT_ARG_PREFIX: String = "--ch01-b3-status-effect-panel-independent-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const TOWER_DAMAGE_PROFILE: StatusEffectProfile = preload("res://ch01_b3_debug_tower_attack_damage_status_effect.tres")
const TOWER_INTERVAL_PROFILE: StatusEffectProfile = preload("res://ch01_b3_debug_tower_attack_interval_status_effect.tres")
const ENEMY_SLOW_PROFILE: StatusEffectProfile = preload("res://ch01_b3_debug_enemy_move_speed_status_effect.tres")
const HERO_INTERVAL_PROFILE: StatusEffectProfile = preload("res://ch01_b3_debug_hero_attack_interval_status_effect.tres")
const ENEMY_HASTE_PROFILE: StatusEffectProfile = preload("res://ch01_b3_debug_enemy_self_move_speed_status_effect.tres")
const BUILD_POINT: Vector2 = Vector2(602.0, 480.0)
const HERO_POINT: Vector2 = Vector2(850.0, 610.0)
const EXPECTED_PROFILE_HASHES: Dictionary[String, String] = {
	"res://ch01_b3_debug_tower_attack_damage_status_effect.tres": "002fe1a702480e1584d8c279565ab7e8ae127de01d15d20822e80af632b3eaa1",
	"res://ch01_b3_debug_tower_attack_interval_status_effect.tres": "5908f09e2df583c0488c7da94d290214c8923ad617ce64abc9bba7ae7e4e6602",
	"res://ch01_b3_debug_enemy_move_speed_status_effect.tres": "3a28dc79a6c028c01d6ac621be08c2c079a3d8e838eb0cf650f31519e0042efd",
	"res://ch01_b3_debug_hero_attack_interval_status_effect.tres": "42c59d8694d13d11e1add813d9966849b5214d75488b9fe4ec4d4b1b474bd760",
	"res://ch01_b3_debug_enemy_self_move_speed_status_effect.tres": "091c7aa0019493e335da331dde3d170d77b1b0aaa7b3539eabaeb0c487201503",
}

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_dir()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_record(
		"Independent evidence directory is writable / 独立证据目录可写",
		output_ready,
		"The independent validator creates its own task-scoped directory before loading the production Demo.",
		"output=%s" % _output_dir,
		"Directory access does not prove a gameplay or viewport contract."
	)
	if output_ready:
		_validate_profile_contracts()
		await _validate_interactive_viewport(Vector2i(1536, 864))
		await _validate_interactive_viewport(Vector2i(960, 540))
		await _validate_lifecycle_contracts()
	_write_reports()
	print("CH01_B3_STATUS_EFFECT_DEBUG_PANEL_INDEPENDENT tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if output_ready and _failure_count() == 0 else 1)


func _validate_profile_contracts() -> void:
	var hash_matches: bool = true
	var hash_evidence: Array[String] = []
	for path: String in EXPECTED_PROFILE_HASHES:
		var actual_hash: String = FileAccess.get_sha256(path)
		hash_matches = hash_matches and actual_hash == EXPECTED_PROFILE_HASHES[path]
		hash_evidence.append("%s=%s" % [path.get_file(), actual_hash])
	_record(
		"Five B3 profiles match the opening baseline / 五份B3配置匹配起始基线",
		hash_matches,
		"The validator hashes the five Resource files and compares them with hashes locked from the canonical opening baseline.",
		"; ".join(hash_evidence),
		"Hash equality does not prove runtime target ownership."
	)
	var damage_spec: StatModifierSpec = TOWER_DAMAGE_PROFILE.modifier_specs[0]
	var tower_interval_spec: StatModifierSpec = TOWER_INTERVAL_PROFILE.modifier_specs[0]
	var slow_spec: StatModifierSpec = ENEMY_SLOW_PROFILE.modifier_specs[0]
	var hero_interval_spec: StatModifierSpec = HERO_INTERVAL_PROFILE.modifier_specs[0]
	var haste_spec: StatModifierSpec = ENEMY_HASTE_PROFILE.modifier_specs[0]
	var profiles_valid: bool = (
		TOWER_DAMAGE_PROFILE.is_valid()
		and TOWER_INTERVAL_PROFILE.is_valid()
		and ENEMY_SLOW_PROFILE.is_valid()
		and HERO_INTERVAL_PROFILE.is_valid()
		and ENEMY_HASTE_PROFILE.is_valid()
		and TOWER_DAMAGE_PROFILE.numeric_status == "test_value"
		and TOWER_INTERVAL_PROFILE.numeric_status == "test_value"
		and ENEMY_SLOW_PROFILE.numeric_status == "test_value"
		and HERO_INTERVAL_PROFILE.numeric_status == "test_value"
		and ENEMY_HASTE_PROFILE.numeric_status == "test_value"
		and is_equal_approx(TOWER_DAMAGE_PROFILE.active_duration_seconds, 10.0)
		and is_equal_approx(TOWER_INTERVAL_PROFILE.active_duration_seconds, 6.0)
		and is_equal_approx(ENEMY_SLOW_PROFILE.active_duration_seconds, 8.0)
		and is_equal_approx(HERO_INTERVAL_PROFILE.active_duration_seconds, 6.0)
		and is_equal_approx(ENEMY_HASTE_PROFILE.active_duration_seconds, 5.0)
		and is_equal_approx(damage_spec.additive_value, 1.0)
		and is_equal_approx(tower_interval_spec.percentage_delta, 0.30)
		and is_equal_approx(slow_spec.percentage_delta, -0.25)
		and is_equal_approx(hero_interval_spec.percentage_delta, 0.25)
		and is_equal_approx(haste_spec.percentage_delta, 0.25)
		and StringName(TOWER_DAMAGE_PROFILE.stacking_policy) == StatusEffectProfile.STACKING_POLICY_REPLACE
		and StringName(TOWER_INTERVAL_PROFILE.stacking_policy) == StatusEffectProfile.STACKING_POLICY_REPLACE
		and StringName(ENEMY_SLOW_PROFILE.stacking_policy) == StatusEffectProfile.STACKING_POLICY_REPLACE
		and StringName(HERO_INTERVAL_PROFILE.stacking_policy) == StatusEffectProfile.STACKING_POLICY_REPLACE
		and StringName(ENEMY_HASTE_PROFILE.stacking_policy) == StatusEffectProfile.STACKING_POLICY_REPLACE
	)
	_record(
		"Profile values, durations, scopes, and replace policy remain exact / 配置数值时长与替换策略精确",
		profiles_valid,
		"Typed StatusEffectProfile and StatModifierSpec fields are read directly from the five Resources.",
		"damage=+%.2f/%.1fs tower_interval=%+.2f/%.1fs slow=%+.2f/%.1fs hero_interval=%+.2f/%.1fs haste=%+.2f/%.1fs" % [damage_spec.additive_value, TOWER_DAMAGE_PROFILE.active_duration_seconds, tower_interval_spec.percentage_delta, TOWER_INTERVAL_PROFILE.active_duration_seconds, slow_spec.percentage_delta, ENEMY_SLOW_PROFILE.active_duration_seconds, hero_interval_spec.percentage_delta, HERO_INTERVAL_PROFILE.active_duration_seconds, haste_spec.percentage_delta, ENEMY_HASTE_PROFILE.active_duration_seconds],
		"Resource inspection alone does not prove the Demo buttons invoke these profiles."
	)


func _validate_interactive_viewport(viewport_size: Vector2i) -> void:
	var context: Dictionary = await _create_viewport_context(viewport_size)
	var viewport: SubViewport = context.get("viewport") as SubViewport
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var registry: GlobalStatusRegistry = context.get("registry") as GlobalStatusRegistry
	var overlay: Ch01SubsystemDebugOverlay = context.get("overlay") as Ch01SubsystemDebugOverlay
	var panel: Control = context.get("panel") as Control
	if viewport == null or demo == null or registry == null or overlay == null or panel == null:
		_record("Real Demo viewport context exists / 真实Demo视口上下文存在 %dx%d" % [viewport_size.x, viewport_size.y], false, "A production Demo, registry, overlay, and panel are required.", "viewport=%s demo=%s registry=%s overlay=%s panel=%s" % [viewport, demo, registry, overlay, panel], "No runtime conclusion is possible.")
		await _destroy_viewport_context(context)
		return
	var camera: Camera2D = viewport.get_camera_2d()
	var camera_position_before: Vector2 = camera.position if camera != null else Vector2.INF
	var camera_zoom_before: Vector2 = camera.zoom if camera != null else Vector2.INF
	var initially_hidden: bool = not overlay.visible and not bool(demo.get("_debug_enabled"))
	await _send_d_key(viewport)
	var opened_by_input: bool = overlay.visible and bool(demo.get("_debug_enabled"))
	_record(
		"Real D input opens a Debug-only panel from a clean ordinary state / 真实D键从普通状态打开仅调试面板 %dx%d" % [viewport_size.x, viewport_size.y],
		initially_hidden and opened_by_input,
		"A real InputEventKey is pushed through the SubViewport; overlay visibility and Demo debug state are read separately.",
		"initial_hidden=%s opened=%s" % [initially_hidden, opened_by_input],
		"This does not make the Debug controls part of the ordinary HUD."
	)
	var expected_button_texts: Dictionary[StringName, String] = {
		TOWER_DAMAGE_PROFILE.effect_id: "塔攻击伤害 +1（10 秒）",
		TOWER_INTERVAL_PROFILE.effect_id: "塔攻击间隔 ×1.30／射速降低（6 秒）",
		ENEMY_SLOW_PROFILE.effect_id: "全体敌人移速 ×0.75（8 秒）",
		HERO_INTERVAL_PROFILE.effect_id: "英雄攻击间隔 ×1.25／射速降低（6 秒）",
		ENEMY_HASTE_PROFILE.effect_id: "最前敌人移速 ×1.25（5 秒）",
	}
	var expected_initial_row_texts: Dictionary[StringName, String] = {
		TOWER_DAMAGE_PROFILE.effect_id: "目标：塔｜状态：未触发｜剩余：0.0 秒｜受影响：0",
		TOWER_INTERVAL_PROFILE.effect_id: "目标：塔｜状态：未触发｜剩余：0.0 秒｜受影响：0",
		ENEMY_SLOW_PROFILE.effect_id: "目标：全体敌人／未来敌人｜状态：未触发｜剩余：0.0 秒｜受影响：0",
		HERO_INTERVAL_PROFILE.effect_id: "目标：英雄／未来英雄｜状态：未触发｜剩余：0.0 秒｜受影响：0",
		ENEMY_HASTE_PROFILE.effect_id: "目标：最前存活敌人｜状态：场上无可用敌人｜剩余：0.0 秒｜受影响：0",
	}
	var button_contract: bool = true
	var initial_rows_contract: bool = true
	for effect_id: StringName in expected_button_texts:
		var button: Button = _effect_button(panel, effect_id)
		var row: Label = _effect_row(panel, effect_id)
		button_contract = button_contract and button != null and button.visible and button.text == expected_button_texts[effect_id]
		initial_rows_contract = initial_rows_contract and row != null and row.text == expected_initial_row_texts[effect_id]
	_record(
		"Five live buttons and untouched rows match the profile contract / 五个真实按钮及未触发行匹配配置 %dx%d" % [viewport_size.x, viewport_size.y],
		button_contract and initial_rows_contract,
		"Live Button and Label nodes are compared with separately loaded typed Resources and untouched registry state.",
		"buttons=%s initial_rows=%s" % [button_contract, initial_rows_contract],
		"Button wording does not by itself prove runtime stat resolution."
	)
	var global_profiles: Array[StatusEffectProfile] = [TOWER_DAMAGE_PROFILE, TOWER_INTERVAL_PROFILE, ENEMY_SLOW_PROFILE, HERO_INTERVAL_PROFILE]
	var all_pressed: bool = true
	for profile: StatusEffectProfile in global_profiles:
		var button: Button = _effect_button(panel, profile.effect_id)
		if button == null:
			all_pressed = false
			continue
		button.pressed.emit()
		await get_tree().process_frame
		all_pressed = all_pressed and registry.get_global_effect_state(profile.effect_id) == GlobalStatusRegistry.EffectState.ACTIVE
	var waiting_rows: int = 0
	for row_data: Dictionary in demo.get_debug_status_effect_panel_rows():
		if row_data.get("effect_id", &"") as StringName in [TOWER_DAMAGE_PROFILE.effect_id, TOWER_INTERVAL_PROFILE.effect_id, ENEMY_SLOW_PROFILE.effect_id, HERO_INTERVAL_PROFILE.effect_id] and String(row_data.get("state", "")) == "等待目标":
			waiting_rows += 1
	var local_count_before_reject: int = registry.get_registered_effect_count()
	var local_button: Button = _effect_button(panel, ENEMY_HASTE_PROFILE.effect_id)
	if local_button != null:
		local_button.pressed.emit()
	await get_tree().process_frame
	var action_status: Label = panel.find_child("StatusEffectDebugActionStatus", true, false) as Label
	var local_rejected: bool = registry.get_registered_effect_count() == local_count_before_reject and action_status != null and action_status.text.contains("场上无可用敌人")
	_record(
		"Global effects wait for future owners while local haste fails closed / 全局效果等待未来目标且单体无敌拒绝 %dx%d" % [viewport_size.x, viewport_size.y],
		all_pressed and waiting_rows == 4 and local_rejected,
		"Registry states/counts, Demo snapshots, and rejection feedback are sampled after real button signals while no matching runtime unit exists.",
		"global_effects=%d waiting_rows=%d local_count=%d status=%s" % [registry.get_registered_effect_count(), waiting_rows, local_count_before_reject, action_status.text if action_status != null else "<missing>"],
		"This does not yet prove future units inherit only remaining time."
	)
	var slow_remaining_before_advance: float = registry.get_global_effect_remaining_seconds(ENEMY_SLOW_PROFILE.effect_id)
	registry.advance(1.0)
	var slow_remaining_after_advance: float = registry.get_global_effect_remaining_seconds(ENEMY_SLOW_PROFILE.effect_id)
	var effects_before_replace: int = registry.get_registered_effect_count()
	var slow_button: Button = _effect_button(panel, ENEMY_SLOW_PROFILE.effect_id)
	if slow_button != null:
		slow_button.pressed.emit()
	await get_tree().process_frame
	var slow_remaining_after_replace: float = registry.get_global_effect_remaining_seconds(ENEMY_SLOW_PROFILE.effect_id)
	_record(
		"Repeated press replaces duration without adding a stack / 重复触发重置时长且不叠层 %dx%d" % [viewport_size.x, viewport_size.y],
		slow_remaining_after_advance < slow_remaining_before_advance and slow_remaining_after_replace > slow_remaining_after_advance and slow_remaining_after_replace <= ENEMY_SLOW_PROFILE.active_duration_seconds and registry.get_registered_effect_count() == effects_before_replace,
		"The independent validator advances the registry clock, re-emits the live button signal, then compares remaining time, effect count, and the resolved multiplier later.",
		"remaining=%.3f->%.3f->%.3f effects=%d" % [slow_remaining_before_advance, slow_remaining_after_advance, slow_remaining_after_replace, registry.get_registered_effect_count()],
		"This does not test unsupported stack-limited effects."
	)
	var tower_remaining_before: float = registry.get_global_effect_remaining_seconds(TOWER_DAMAGE_PROFILE.effect_id)
	demo.call("_set_build_mode", true)
	var tower_built: bool = bool(demo.call("_confirm_antibody_node_placement", BUILD_POINT))
	var tower_manager: TowerManager = demo.get("_tower_manager") as TowerManager
	var towers: Array[Node2D] = tower_manager.get_towers() if tower_manager != null else []
	var tower: Node2D = towers[0] if not towers.is_empty() else null
	var tower_target_id: StringName = tower_manager.get_global_status_target_id(tower) if tower_manager != null and tower != null else &""
	var tower_profile: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile if tower != null else null
	var base_tower_damage: float = tower_profile.shared_stat_block.resolve_value(SharedStatDefinition.STAT_ATTACK_DAMAGE) if tower_profile != null else NAN
	var base_tower_interval: float = tower_profile.shared_stat_block.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL) if tower_profile != null else NAN
	var resolved_tower_damage: int = int(tower.call("get_effective_attack_damage")) if tower != null else 0
	var resolved_tower_interval: float = float(tower.call("get_effective_attack_interval_seconds")) if tower != null else NAN
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	var hero_started: bool = controller != null and controller.begin_deploy()
	var hero_preview: HeroCardPlacementResult = controller.preview_deploy(HERO_POINT) if controller != null and hero_started else null
	var hero_deployed: bool = controller != null and hero_preview != null and controller.confirm_deploy(hero_preview)
	var hero_manager: HeroCardManager = controller.get_manager() if controller != null else null
	var hero: HeroCardGrayboxActor = hero_manager.get_hero() if hero_manager != null else null
	var hero_target_id: StringName = controller.get_global_status_target_id() if controller != null else &""
	var base_hero_interval: float = hero.runtime_profile.shared_stat_block.resolve_value(SharedStatDefinition.STAT_ATTACK_INTERVAL) if hero != null and hero.runtime_profile != null else NAN
	var resolved_hero_interval: float = hero.get_effective_attack_interval_seconds() if hero != null else NAN
	var first_enemy: Node2D = demo.call("_spawn_enemy", 0.0, SLIME_PROFILE, &"independent_first") as Node2D
	await _wait_frames(2)
	var first_id: StringName = demo.get_enemy_global_status_target_id(first_enemy)
	var base_enemy_speed: float = float(first_enemy.call("get_move_speed_px_s")) if first_enemy != null else NAN
	var resolved_enemy_speed: float = registry.resolve_target_value(first_id, SharedStatDefinition.STAT_MOVE_SPEED)
	var future_remaining: float = registry.get_global_effect_remaining_seconds(TOWER_DAMAGE_PROFILE.effect_id)
	var category_isolation: bool = (
		registry.get_target_effect_state(tower_target_id, ENEMY_SLOW_PROFILE.effect_id) == GlobalStatusRegistry.EffectState.NONE
		and registry.get_target_effect_state(hero_target_id, TOWER_DAMAGE_PROFILE.effect_id) == GlobalStatusRegistry.EffectState.NONE
		and registry.get_target_effect_state(first_id, HERO_INTERVAL_PROFILE.effect_id) == GlobalStatusRegistry.EffectState.NONE
	)
	_record(
		"Future real tower, hero, and enemy inherit only their matching remaining effects / 未来真实塔英雄敌人仅继承匹配剩余效果 %dx%d" % [viewport_size.x, viewport_size.y],
		tower_built and tower != null and hero_deployed and hero != null and first_enemy != null and tower_remaining_before > future_remaining and future_remaining > 0.0 and resolved_tower_damage == roundi(base_tower_damage + 1.0) and is_equal_approx(resolved_tower_interval, base_tower_interval * 1.30) and is_equal_approx(resolved_hero_interval, base_hero_interval * 1.25) and is_equal_approx(resolved_enemy_speed, base_enemy_speed * 0.75) and category_isolation,
		"Actual Tower and Hero getters, enemy registry resolution, target categories, and pre/post remaining times are cross-checked after the units are created.",
		"tower=%s damage=%.1f->%d interval=%.3f->%.3f hero=%s interval=%.3f->%.3f enemy=%.3f->%.3f remaining=%.3f->%.3f isolation=%s" % [tower_target_id, base_tower_damage, resolved_tower_damage, base_tower_interval, resolved_tower_interval, hero_target_id, base_hero_interval, resolved_hero_interval, base_enemy_speed, resolved_enemy_speed, tower_remaining_before, future_remaining, category_isolation],
		"This does not re-validate final tower or hero art quality."
	)
	demo.set_process(false)
	demo.clear_debug_status_effects_from_debug_panel()
	var second_enemy: Node2D = demo.call("_spawn_enemy", 0.0, SLIME_PROFILE, &"independent_second") as Node2D
	await _wait_frames(2)
	var first_record: Dictionary = demo.call("_find_enemy_record", first_enemy) as Dictionary
	var second_record: Dictionary = demo.call("_find_enemy_record", second_enemy) as Dictionary
	var first_follow: PathFollow2D = first_record.get("follow") as PathFollow2D
	var second_follow: PathFollow2D = second_record.get("follow") as PathFollow2D
	if first_follow != null:
		first_follow.progress = 100.0
	if second_follow != null:
		second_follow.progress = 500.0
	var second_id: StringName = demo.get_enemy_global_status_target_id(second_enemy)
	if local_button != null:
		local_button.pressed.emit()
	await get_tree().process_frame
	demo.call("_refresh_debug_enemy_status_markers")
	await get_tree().process_frame
	var first_marker: Label = first_enemy.get_node_or_null("DebugStatusEffectMarker") as Label if first_enemy != null else null
	var second_marker: Label = second_enemy.get_node_or_null("DebugStatusEffectMarker") as Label if second_enemy != null else null
	var local_only_speed: float = registry.resolve_target_value(second_id, SharedStatDefinition.STAT_MOVE_SPEED)
	var orange: Color = second_marker.get_theme_color("font_color") if second_marker != null else Color.TRANSPARENT
	_record(
		"Frontmost live enemy receives the local haste and orange marker / 最前存活敌人获得单体加速与橙色标记 %dx%d" % [viewport_size.x, viewport_size.y],
		registry.get_target_effect_state(first_id, ENEMY_HASTE_PROFILE.effect_id) == GlobalStatusRegistry.EffectState.NONE and registry.get_target_effect_state(second_id, ENEMY_HASTE_PROFILE.effect_id) == GlobalStatusRegistry.EffectState.ACTIVE and is_equal_approx(local_only_speed, base_enemy_speed * 1.25) and second_marker != null and second_marker.visible and second_marker.text.contains("↑") and second_marker.text.contains("×1.25") and orange.is_equal_approx(Color(1.0, 0.67, 0.28, 1.0)),
		"Real PathFollow progress, target-specific registry state/value, and the enemy-owned marker node/color are sampled independently from the panel.",
		"progress=%.1f/%.1f targets=%s/%s speed=%.3f marker=%s color=%s" % [first_follow.progress if first_follow != null else -1.0, second_follow.progress if second_follow != null else -1.0, first_id, second_id, local_only_speed, second_marker.text if second_marker != null else "<missing>", orange],
		"This does not test same-progress tie-breaking, which is checked separately below."
	)
	if slow_button != null:
		slow_button.pressed.emit()
	await get_tree().process_frame
	demo.call("_refresh_debug_enemy_status_markers")
	await get_tree().process_frame
	first_marker = first_enemy.get_node_or_null("DebugStatusEffectMarker") as Label if first_enemy != null else null
	second_marker = second_enemy.get_node_or_null("DebugStatusEffectMarker") as Label if second_enemy != null else null
	var first_resolved_speed: float = registry.resolve_target_value(first_id, SharedStatDefinition.STAT_MOVE_SPEED)
	var second_resolved_speed: float = registry.resolve_target_value(second_id, SharedStatDefinition.STAT_MOVE_SPEED)
	var blue: Color = first_marker.get_theme_color("font_color") if first_marker != null else Color.TRANSPARENT
	_record(
		"Enemy slow and local haste preserve additive percentage resolution and source markers / 敌人减速与单体加速保持百分比加和及来源标记 %dx%d" % [viewport_size.x, viewport_size.y],
		is_equal_approx(first_resolved_speed, base_enemy_speed * 0.75) and is_equal_approx(second_resolved_speed, base_enemy_speed) and first_marker != null and first_marker.visible and first_marker.text.contains("↓") and first_marker.text.contains("×0.75") and blue.is_equal_approx(Color(0.55, 0.82, 1.0, 1.0)) and second_marker != null and second_marker.visible and second_marker.text.contains("↓") and second_marker.text.contains("↑") and second_marker.text.contains("×1.00"),
		"Registry-resolved values are compared with both enemy-owned marker nodes, arrows, multiplier text, and theme colors.",
		"back=%.3f marker=%s color=%s front=%.3f marker=%s" % [first_resolved_speed, first_marker.text if first_marker != null else "<missing>", blue, second_resolved_speed, second_marker.text if second_marker != null else "<missing>"],
		"This validates Debug markers, not formal art or VFX."
	)
	demo.clear_debug_status_effects_from_debug_panel()
	if first_follow != null:
		first_follow.progress = 300.0
	if second_follow != null:
		second_follow.progress = 300.0
	if local_button != null:
		local_button.pressed.emit()
	await get_tree().process_frame
	var first_order: int = int(first_record.get("spawn_order", -1))
	var second_order: int = int(second_record.get("spawn_order", -1))
	_record(
		"Equal progress selects the earlier stable spawn order / 同进度选择较早稳定生成顺序 %dx%d" % [viewport_size.x, viewport_size.y],
		first_order < second_order and registry.get_target_effect_state(first_id, ENEMY_HASTE_PROFILE.effect_id) == GlobalStatusRegistry.EffectState.ACTIVE and registry.get_target_effect_state(second_id, ENEMY_HASTE_PROFILE.effect_id) == GlobalStatusRegistry.EffectState.NONE,
		"Two real active enemy records are held at exactly equal PathFollow progress; registry local state is compared with their recorded spawn orders.",
		"progress=%.1f/%.1f order=%d/%d state=%d/%d" % [first_follow.progress if first_follow != null else -1.0, second_follow.progress if second_follow != null else -1.0, first_order, second_order, registry.get_target_effect_state(first_id, ENEMY_HASTE_PROFILE.effect_id), registry.get_target_effect_state(second_id, ENEMY_HASTE_PROFILE.effect_id)],
		"This does not alter or independently benchmark path geometry."
	)
	var active_target_row: Dictionary = _snapshot_row(demo, ENEMY_HASTE_PROFILE.effect_id)
	var local_row: Label = _effect_row(panel, ENEMY_HASTE_PROFILE.effect_id)
	_record(
		"Panel identity equals the live local registry target / 面板身份等于真实局部注册表目标 %dx%d" % [viewport_size.x, viewport_size.y],
		active_target_row.get("target_id", &"") as StringName == first_id and registry.get_target_effect_state(first_id, ENEMY_HASTE_PROFILE.effect_id) == GlobalStatusRegistry.EffectState.ACTIVE and local_row != null and local_row.text.contains(String(first_id)),
		"The Demo snapshot and visible row text are each compared with the independently selected ACTIVE registry target.",
		"target=%s snapshot=%s row=%s" % [first_id, active_target_row.get("target_id", &""), local_row.text if local_row != null else "<missing>"],
		"This does not grant semantic review of the target ID wording."
	)
	var lethal_damage: int = int(first_enemy.call("get_hp")) + int(first_enemy.call("get_current_armor")) if first_enemy != null else 0
	if first_enemy != null:
		first_enemy.call("take_damage", lethal_damage)
	await _wait_frames(2)
	demo.call("_refresh_debug_enemy_status_markers")
	var after_death_row: Dictionary = _snapshot_row(demo, ENEMY_HASTE_PROFILE.effect_id)
	var death_record_resolved: bool = bool(first_record.get("resolved", false)) and not bool(first_record.get("active", true))
	_record(
		"Target death removes local effect identity and marker authority / 目标死亡移除局部效果身份及标记权威 %dx%d" % [viewport_size.x, viewport_size.y],
		death_record_resolved and not registry.has_registered_target(first_id) and registry.get_target_effect_state(first_id, ENEMY_HASTE_PROFILE.effect_id) == GlobalStatusRegistry.EffectState.NONE and (after_death_row.get("target_id", &"") as StringName).is_empty(),
		"The real death signal path is cross-checked against the mutable enemy record, registry target ownership, local effect state, and Demo snapshot.",
		"resolved=%s registered=%s state=%d snapshot_target=%s" % [death_record_resolved, registry.has_registered_target(first_id), registry.get_target_effect_state(first_id, ENEMY_HASTE_PROFILE.effect_id), after_death_row.get("target_id", &"")],
		"The delayed death animation cleanup is covered by the five-wave regression, not this immediate authority check."
	)
	demo.clear_debug_status_effects_from_debug_panel()
	if local_button != null:
		local_button.pressed.emit()
	registry.advance(ENEMY_HASTE_PROFILE.active_duration_seconds + 0.1)
	await get_tree().process_frame
	var expired_row: Dictionary = _snapshot_row(demo, ENEMY_HASTE_PROFILE.effect_id)
	var expired_label: Label = _effect_row(panel, ENEMY_HASTE_PROFILE.effect_id)
	_record(
		"Natural expiry ends the row and removes stale target identity / 自然到期结束状态行并移除失效身份 %dx%d" % [viewport_size.x, viewport_size.y],
		registry.get_target_effect_state(second_id, ENEMY_HASTE_PROFILE.effect_id) == GlobalStatusRegistry.EffectState.NONE and (expired_row.get("target_id", &"") as StringName).is_empty() and String(expired_row.get("state", "")) == "结束" and expired_label != null and not expired_label.text.contains(String(second_id)),
		"The registry clock is advanced beyond the Resource duration, then registry state, Demo snapshot, and visible row are sampled.",
		"state=%d snapshot=%s row=%s" % [registry.get_target_effect_state(second_id, ENEMY_HASTE_PROFILE.effect_id), expired_row, expired_label.text if expired_label != null else "<missing>"],
		"This does not visually grade the transition animation."
	)
	demo.set_process(true)
	if slow_button != null:
		slow_button.pressed.emit()
	await get_tree().process_frame
	var remaining_before_pause: float = registry.get_global_effect_remaining_seconds(ENEMY_SLOW_PROFILE.effect_id)
	demo.call("_set_game_paused", true)
	await get_tree().create_timer(0.20).timeout
	var remaining_during_pause: float = registry.get_global_effect_remaining_seconds(ENEMY_SLOW_PROFILE.effect_id)
	demo.call("_set_game_paused", false)
	await get_tree().create_timer(0.20).timeout
	var remaining_after_resume: float = registry.get_global_effect_remaining_seconds(ENEMY_SLOW_PROFILE.effect_id)
	_record(
		"Pause freezes the registry-backed row clock and resume advances it / 暂停冻结注册表倒计时且继续恢复 %dx%d" % [viewport_size.x, viewport_size.y],
		is_equal_approx(remaining_before_pause, remaining_during_pause) and remaining_after_resume < remaining_during_pause,
		"Wall-clock waits are placed on both sides of the real Demo pause function while registry remaining time is sampled directly.",
		"remaining=%.4f pause=%.4f resume=%.4f" % [remaining_before_pause, remaining_during_pause, remaining_after_resume],
		"This does not evaluate pause-menu art or sound."
	)
	demo.set_process(false)
	demo.clear_debug_status_effects_from_debug_panel()
	if local_button != null:
		local_button.pressed.emit()
	if slow_button != null:
		slow_button.pressed.emit()
	await get_tree().process_frame
	demo.call("_refresh_debug_enemy_status_markers")
	await get_tree().process_frame
	var expanded_ok: bool = await _capture_viewport(viewport, viewport_size, "expanded_marker_%dx%d.png" % [viewport_size.x, viewport_size.y])
	var scroll: ScrollContainer = panel.find_child("StatusEffectDebugScroll", true, false) as ScrollContainer
	if scroll != null:
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await get_tree().process_frame
	local_row = _effect_row(panel, ENEMY_HASTE_PROFILE.effect_id)
	var toggle: Button = panel.find_child("StatusEffectDebugToggle", true, false) as Button
	var identity_visible: bool = scroll != null and local_row != null and scroll.get_global_rect().intersects(local_row.get_global_rect()) and local_row.text.contains(String(second_id))
	var toggle_fixed: bool = toggle != null and toggle.visible and panel.get_global_rect().encloses(toggle.get_global_rect()) and toggle.get_global_rect().end.y <= float(viewport_size.y)
	var bottom_ok: bool = await _capture_viewport(viewport, viewport_size, "scrolled_identity_fixed_toggle_%dx%d.png" % [viewport_size.x, viewport_size.y])
	if toggle != null:
		toggle.pressed.emit()
	await get_tree().process_frame
	var collapsed_ok: bool = await _capture_viewport(viewport, viewport_size, "collapsed_%dx%d.png" % [viewport_size.x, viewport_size.y])
	var actual_collapse: bool = toggle != null and toggle.visible and scroll != null and not scroll.visible and panel.get_global_rect().end.y <= float(viewport_size.y)
	if toggle != null:
		toggle.pressed.emit()
	await get_tree().process_frame
	var effects_before_d_close: int = registry.get_registered_effect_count()
	await _send_d_key(viewport)
	var marker_after_d_close: Label = second_enemy.get_node_or_null("DebugStatusEffectMarker") as Label if second_enemy != null and is_instance_valid(second_enemy) else null
	var closed_ok: bool = await _capture_viewport(viewport, viewport_size, "d_closed_%dx%d.png" % [viewport_size.x, viewport_size.y])
	var d_close_contract: bool = not overlay.visible and not bool(demo.get("_debug_enabled")) and registry.get_registered_effect_count() == effects_before_d_close and (marker_after_d_close == null or not marker_after_d_close.visible)
	_record(
		"Responsive viewport keeps the fixed toggle reachable through scroll, collapse, and D close / 响应式视口在滚动折叠及D关闭中保持固定入口可达 %dx%d" % [viewport_size.x, viewport_size.y],
		expanded_ok and identity_visible and toggle_fixed and bottom_ok and actual_collapse and collapsed_ok and d_close_contract and closed_ok,
		"Raw viewport captures are combined with live Control rectangles, scroll state, actual toggle signal, real D input, registry lifetime, and marker visibility.",
		"expanded=%s identity=%s toggle=%s bottom=%s collapsed=%s d_close=%s effects=%d" % [expanded_ok, identity_visible, toggle_fixed, bottom_ok, actual_collapse and collapsed_ok, d_close_contract and closed_ok, registry.get_registered_effect_count()],
		"This is independent runtime evidence; final UI aesthetics and user acceptance remain separate."
	)
	var camera_stable: bool = camera != null and camera.position.is_equal_approx(camera_position_before) and camera.zoom.is_equal_approx(camera_zoom_before)
	_record(
		"Formal camera remains fixed through Debug interactions / 正式相机在调试交互中保持固定 %dx%d" % [viewport_size.x, viewport_size.y],
		camera_stable,
		"The same live Camera2D position and zoom are sampled before and after units, effects, scrolling, collapse, and D close.",
		"position=%s->%s zoom=%s->%s" % [camera_position_before, camera.position if camera != null else Vector2.INF, camera_zoom_before, camera.zoom if camera != null else Vector2.INF],
		"This does not judge scene composition subjectively."
	)
	await _send_d_key(viewport)
	var clear_button: Button = panel.find_child("ClearAllStatusEffectDebugButton", true, false) as Button
	if clear_button != null:
		clear_button.pressed.emit()
	await get_tree().process_frame
	var clear_status: Label = panel.find_child("StatusEffectDebugActionStatus", true, false) as Label
	_record(
		"Dedicated Debug clear removes effects without a terminal reason / 独立调试清除不伪造终局原因 %dx%d" % [viewport_size.x, viewport_size.y],
		clear_button != null and registry.get_registered_effect_count() == 0 and clear_status != null and clear_status.text.contains("Debug 清除入口") and not bool(demo.get("_is_victorious")) and not bool(demo.get("_is_failed")),
		"The real clear Button is pressed; registry count, status text, and terminal flags are read independently.",
		"effects=%d status=%s victory=%s defeat=%s" % [registry.get_registered_effect_count(), clear_status.text if clear_status != null else "<missing>", demo.get("_is_victorious"), demo.get("_is_failed")],
		"This does not substitute for terminal cleanup, which is validated in isolated contexts."
	)
	await _destroy_viewport_context(context)


func _validate_lifecycle_contracts() -> void:
	await _validate_terminal_cleanup(&"victory")
	await _validate_terminal_cleanup(&"defeat")
	await _validate_terminal_cleanup(&"restart")
	await _validate_scene_unload_cleanup()


func _validate_terminal_cleanup(kind: StringName) -> void:
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	add_child(demo)
	await _wait_frames(3)
	demo.call("_set_debug_visible", true)
	var enemy: Node2D = demo.call("_spawn_enemy", 0.0, SLIME_PROFILE, StringName("independent_%s" % kind)) as Node2D
	await _wait_frames(2)
	var registry: GlobalStatusRegistry = demo.get_run_global_status_registry()
	var target_id: StringName = demo.get_enemy_global_status_target_id(enemy)
	demo.trigger_debug_status_effect(ENEMY_SLOW_PROFILE.effect_id)
	demo.trigger_debug_status_effect(ENEMY_HASTE_PROFILE.effect_id)
	demo.call("_refresh_debug_enemy_status_markers")
	await get_tree().process_frame
	var before_count: int = registry.get_registered_effect_count()
	match kind:
		&"victory":
			demo.call("_trigger_victory")
		&"defeat":
			var lethal: int = int(demo.get("_base_hp")) + demo.get_base_current_armor()
			demo.call("_apply_base_damage", lethal)
		&"restart":
			demo.clear_runtime_state_for_restart()
	await _wait_frames(2)
	var terminal_state_ok: bool = (
		(kind == &"victory" and bool(demo.get("_is_victorious")) and not bool(demo.get("_is_failed")))
		or (kind == &"defeat" and bool(demo.get("_is_failed")) and not bool(demo.get("_is_victorious")))
		or kind == &"restart"
	)
	_record(
		"%s cleanup removes Debug effects, targets, and visible markers / %s清理移除调试效果目标与标记" % [String(kind).capitalize(), String(kind)],
		before_count == 2 and terminal_state_ok and registry.get_registered_effect_count() == 0 and not registry.has_registered_target(target_id) and (enemy == null or not is_instance_valid(enemy) or enemy.get_node_or_null("DebugStatusEffectMarker") == null or not (enemy.get_node_or_null("DebugStatusEffectMarker") as Label).visible),
		"An isolated real Demo applies both enemy effects, enters the named production cleanup path, then registry records, target ownership, terminal flags, and marker visibility are sampled.",
		"kind=%s before=%d after=%d target_registered=%s victory=%s defeat=%s" % [kind, before_count, registry.get_registered_effect_count(), registry.has_registered_target(target_id), demo.get("_is_victorious"), demo.get("_is_failed")],
		"Restart validates the existing cleanup method only; no player-facing Restart UI is claimed."
	)
	demo.queue_free()
	await _wait_frames(2)


func _validate_scene_unload_cleanup() -> void:
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	add_child(demo)
	await _wait_frames(3)
	var enemy: Node2D = demo.call("_spawn_enemy", 0.0, SLIME_PROFILE, &"independent_unload") as Node2D
	await _wait_frames(2)
	var registry: GlobalStatusRegistry = demo.get_run_global_status_registry()
	var target_id: StringName = demo.get_enemy_global_status_target_id(enemy)
	demo.trigger_debug_status_effect(ENEMY_SLOW_PROFILE.effect_id)
	demo.trigger_debug_status_effect(ENEMY_HASTE_PROFILE.effect_id)
	var before_count: int = registry.get_registered_effect_count()
	demo.queue_free()
	await _wait_frames(3)
	_record(
		"Scene unload clears the run-scoped registry / 场景卸载清理单局注册表",
		before_count == 2 and registry.get_registered_effect_count() == 0 and not registry.has_registered_target(target_id),
		"A retained RefCounted registry reference is inspected after the production Demo leaves the scene tree and executes its unload cleanup.",
		"before=%d after=%d target_registered=%s" % [before_count, registry.get_registered_effect_count(), registry.has_registered_target(target_id)],
		"This does not prove a scene-transition UI that is outside this task."
	)


func _create_viewport_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "B3IndependentViewport_%dx%d" % [viewport_size.x, viewport_size.y]
	viewport.size = viewport_size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = true
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if demo == null:
		viewport.queue_free()
		return {}
	viewport.add_child(demo)
	await _wait_frames(8)
	var overlay: Ch01SubsystemDebugOverlay = demo.get_node_or_null("Ch01SubsystemDebugOverlay") as Ch01SubsystemDebugOverlay
	var panel: Control = overlay.get_node_or_null("StatusEffectDebugPanel") as Control if overlay != null else null
	return {"viewport": viewport, "demo": demo, "registry": demo.get_run_global_status_registry(), "overlay": overlay, "panel": panel}


func _destroy_viewport_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
		await _wait_frames(3)


func _send_d_key(viewport: SubViewport) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_D
	event.physical_keycode = KEY_D
	event.pressed = true
	event.echo = false
	viewport.push_input(event, true)
	await _wait_frames(2)


func _effect_button(panel: Control, effect_id: StringName) -> Button:
	return panel.find_child("StatusEffect_%s" % effect_id, true, false) as Button if panel != null else null


func _effect_row(panel: Control, effect_id: StringName) -> Label:
	return panel.find_child("StatusEffectRow_%s" % effect_id, true, false) as Label if panel != null else null


func _snapshot_row(demo: Ch01DemoScene, effect_id: StringName) -> Dictionary:
	for row: Dictionary in demo.get_debug_status_effect_panel_rows():
		if row.get("effect_id", &"") as StringName == effect_id:
			return row
	return {}


func _capture_viewport(viewport: SubViewport, viewport_size: Vector2i, filename: String) -> bool:
	if viewport == null or OS.has_feature("headless") or DisplayServer.get_name().to_lower() == "headless" or RenderingServer.get_video_adapter_name().to_lower().contains("dummy"):
		return false
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image() if viewport.get_texture() != null else Image.new()
	var path: String = _output_dir.path_join(filename)
	if image == null or image.is_empty() or image.get_size() != viewport_size or image.save_png(path) != OK:
		return false
	var reread: Image = Image.load_from_file(path)
	var valid: bool = reread != null and not reread.is_empty() and reread.get_size() == viewport_size and FileAccess.get_file_as_bytes(path).size() > 1000
	if valid:
		_screenshots.append({"filename": filename, "absolute_path": path, "size_px": [viewport_size.x, viewport_size.y], "sha256": FileAccess.get_sha256(path), "runtime_viewport": true})
	return valid


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _record(name: String, passed: bool, basis: String, evidence: String, not_covered: String) -> void:
	_results.append({"acceptance_target": name, "passed": passed, "independent_basis": basis, "output_evidence": evidence, "not_covered": not_covered})
	print("[%s] %s :: %s" % ["PASS" if passed else "FAIL", name, evidence])


func _write_reports() -> void:
	var payload: Dictionary = {"task_id": TASK_ID, "engine": Engine.get_version_info(), "tests": _results, "pass_count": _pass_count(), "failure_count": _failure_count(), "screenshots": _screenshots}
	var result_file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	if result_file != null:
		result_file.store_string(JSON.stringify(payload, "\t"))
		result_file.close()
	var review_file: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	if review_file != null:
		review_file.store_string("# CH01 B3 status-effect Debug panel independent validation\n\nTask: `%s`\n\nResult: %d/%d PASS.\n\nEach structured result contains the acceptance target, an independent decision basis, output evidence, and what remains uncovered. This batch may recommend `independently_verified`; it does not grant semantic review or user acceptance.\n" % [TASK_ID, _pass_count(), _results.size()])
		review_file.close()


func _read_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
	return "user://ch01_b3_status_effect_debug_panel_independent_validation"


func _pass_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("passed", false)):
			count += 1
	return count


func _failure_count() -> int:
	return _results.size() - _pass_count()

