extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-b3-status-effect-panel-final-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const TASK_ID: String = "CH01-B3-STATUS-EFFECT-DEBUG-PANEL-01"
const GLOBAL_EFFECT_IDS: Array[StringName] = [
	&"ch01_b3_debug_tower_attack_damage_plus_one",
	&"ch01_b3_debug_tower_attack_interval_plus_30",
	&"ch01_b3_debug_enemy_move_speed_minus_25",
	&"ch01_b3_debug_hero_attack_interval_plus_25",
]
const LOCAL_EFFECT_ID: StringName = &"ch01_b3_debug_enemy_self_move_speed_plus_25"
const ENEMY_SLOW_EFFECT_ID: StringName = &"ch01_b3_debug_enemy_move_speed_minus_25"

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_dir()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result(
		"Stable final implementation evidence directory is writable / 最终实现侧稳定证据目录可写",
		output_ready,
		"The task-scoped final directory is created before live Demo verification.",
		"output=%s" % _output_dir,
		"Directory access alone does not prove runtime behavior."
	)
	if output_ready:
		await _validate_panel_at_viewport(Vector2i(1536, 864))
		await _validate_panel_at_viewport(Vector2i(960, 540))
	_write_reports()
	print("CH01_B3_STATUS_EFFECT_DEBUG_PANEL_FINAL tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if _failure_count() == 0 else 1)


func _validate_panel_at_viewport(viewport_size: Vector2i) -> void:
	var context: Dictionary = await _create_context(viewport_size)
	var viewport: SubViewport = context.get("viewport") as SubViewport
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var registry: GlobalStatusRegistry = context.get("registry") as GlobalStatusRegistry
	var overlay: Ch01SubsystemDebugOverlay = context.get("overlay") as Ch01SubsystemDebugOverlay
	var panel: Control = context.get("panel") as Control
	if viewport == null or demo == null or registry == null or overlay == null or panel == null:
		_assert_result(
			"Live Debug panel context is available / 真实调试面板上下文可用 %dx%d" % [viewport_size.x, viewport_size.y],
			false,
			"A real Demo, registry, overlay, and panel are required.",
			"viewport=%s demo=%s registry=%s overlay=%s panel=%s" % [viewport, demo, registry, overlay, panel],
			"No panel-contract conclusion is possible without the formal owner tree."
		)
		_cleanup_context(context)
		return
	var all_buttons_present: bool = true
	for effect_id: StringName in GLOBAL_EFFECT_IDS + [LOCAL_EFFECT_ID]:
		all_buttons_present = _get_effect_button(panel, effect_id) != null and all_buttons_present
	_assert_result(
		"Five actual Debug buttons are visible and connected / 五个实际调试按钮可见且已连接 %dx%d" % [viewport_size.x, viewport_size.y],
		all_buttons_present and overlay.visible and panel.visible,
		"Live Button nodes are found under the existing D-key Debug overlay.",
		"buttons=%s overlay=%s panel=%s" % [all_buttons_present, overlay.visible, panel.visible],
		"This does not make any control part of the ordinary HUD."
	)
	var untouched_row: Label = _get_effect_row(panel, GLOBAL_EFFECT_IDS[0])
	_assert_result(
		"Untouched and ended row states are distinguishable / 未触发与结束行状态可区分 %dx%d" % [viewport_size.x, viewport_size.y],
		untouched_row != null and untouched_row.text.contains("状态：未触发"),
		"The row text is read from the overlay while the registry contains no corresponding effect.",
		"row=%s" % (untouched_row.text if untouched_row != null else "<missing>"),
		"This does not prove natural expiry; clear state is verified below."
	)
	var globals_applied: bool = true
	var rows_complete: bool = true
	for effect_id: StringName in GLOBAL_EFFECT_IDS:
		var button: Button = _get_effect_button(panel, effect_id)
		if button == null:
			globals_applied = false
			continue
		button.pressed.emit()
		await get_tree().process_frame
		var state: GlobalStatusRegistry.EffectState = registry.get_global_effect_state(effect_id)
		var row: Label = _get_effect_row(panel, effect_id)
		globals_applied = state == GlobalStatusRegistry.EffectState.ACTIVE and globals_applied
		rows_complete = row != null and row.text.contains("目标：") and row.text.contains("状态：") and row.text.contains("剩余：") and row.text.contains("受影响：") and rows_complete
	_assert_result(
		"Global button presses create only their matching effects / 全局按钮按下仅创建对应效果 %dx%d" % [viewport_size.x, viewport_size.y],
		globals_applied and rows_complete,
		"Actual Button.pressed signals are emitted; registry state and rendered row fields are inspected separately.",
		"effects=%d rows_complete=%s" % [registry.get_registered_effect_count(), rows_complete],
		"This does not prove future class inheritance; the existing B3 regression covers live owners."
	)
	var slow_button: Button = _get_effect_button(panel, ENEMY_SLOW_EFFECT_ID)
	var before_advance: float = registry.get_global_effect_remaining_seconds(ENEMY_SLOW_EFFECT_ID)
	registry.advance(1.0)
	var after_advance: float = registry.get_global_effect_remaining_seconds(ENEMY_SLOW_EFFECT_ID)
	if slow_button != null:
		slow_button.pressed.emit()
	await get_tree().process_frame
	var after_replace: float = registry.get_global_effect_remaining_seconds(ENEMY_SLOW_EFFECT_ID)
	_assert_result(
		"Repeated same button replaces duration without stacking / 重复同一按钮替换时长且不叠层 %dx%d" % [viewport_size.x, viewport_size.y],
		slow_button != null and after_advance < before_advance and after_replace > after_advance and after_replace <= 8.0 and registry.get_registered_effect_count() == 4,
		"The registry remaining time decreases under an explicit clock advance, then the same pressed signal resets the sole global record.",
		"remaining=%.3f->%.3f->%.3f effect_count=%d" % [before_advance, after_advance, after_replace, registry.get_registered_effect_count()],
		"This does not test an unsupported stack-limited profile."
	)
	var local_button: Button = _get_effect_button(panel, LOCAL_EFFECT_ID)
	var effects_before_reject: int = registry.get_registered_effect_count()
	if local_button != null:
		local_button.pressed.emit()
	await get_tree().process_frame
	var local_row_without_enemy: Label = _get_effect_row(panel, LOCAL_EFFECT_ID)
	var action_status: Label = panel.find_child("StatusEffectDebugActionStatus", true, false) as Label
	_assert_result(
		"No-enemy unit-local button fails closed / 无敌人单体按钮失败关闭 %dx%d" % [viewport_size.x, viewport_size.y],
		local_button != null and registry.get_registered_effect_count() == effects_before_reject and local_row_without_enemy != null and local_row_without_enemy.text.contains("场上无可用敌人") and action_status != null and action_status.text.contains("场上无可用敌人"),
		"The button signal is observed against the registry count and the real overlay feedback text.",
		"effects=%d row=%s action=%s" % [registry.get_registered_effect_count(), local_row_without_enemy.text if local_row_without_enemy != null else "<missing>", action_status.text if action_status != null else "<missing>"],
		"This does not test a non-Debug player feedback path."
	)
	var first_enemy: Node2D = demo.call("_spawn_enemy", 0.0, SLIME_PROFILE, &"b3_panel_first") as Node2D
	var second_enemy: Node2D = demo.call("_spawn_enemy", 0.0, SLIME_PROFILE, &"b3_panel_second") as Node2D
	await _wait_frames(2)
	demo.set_process(false)
	var first_record: Dictionary = demo.call("_find_enemy_record", first_enemy) as Dictionary
	var second_record: Dictionary = demo.call("_find_enemy_record", second_enemy) as Dictionary
	var first_follow: PathFollow2D = first_record.get("follow") as PathFollow2D
	var second_follow: PathFollow2D = second_record.get("follow") as PathFollow2D
	if first_follow != null:
		first_follow.progress = 100.0
	if second_follow != null:
		second_follow.progress = 500.0
	if local_button != null:
		local_button.pressed.emit()
	await get_tree().process_frame
	var first_id: StringName = demo.get_enemy_global_status_target_id(first_enemy)
	var second_id: StringName = demo.get_enemy_global_status_target_id(second_enemy)
	var first_speed: float = registry.resolve_target_value(first_id, SharedStatDefinition.STAT_MOVE_SPEED)
	var second_speed: float = registry.resolve_target_value(second_id, SharedStatDefinition.STAT_MOVE_SPEED)
	var local_row_with_target: Label = _get_effect_row(panel, LOCAL_EFFECT_ID)
	var local_snapshot_target_id: StringName = _find_panel_row_target_id(demo.get_debug_status_effect_panel_rows(), LOCAL_EFFECT_ID)
	demo.call("_refresh_debug_enemy_status_markers")
	await get_tree().process_frame
	var marker: Label = second_enemy.get_node_or_null("DebugStatusEffectMarker") as Label if second_enemy != null else null
	_assert_result(
		"Enemy slow plus frontmost haste resolves as net x1.00 with live marker / 敌人减速加最前加速真实结算为净x1.00并显示标记 %dx%d" % [viewport_size.x, viewport_size.y],
		first_id != StringName() and second_id != StringName() and registry.get_target_effect_state(first_id, LOCAL_EFFECT_ID) == GlobalStatusRegistry.EffectState.NONE and registry.get_target_effect_state(second_id, LOCAL_EFFECT_ID) == GlobalStatusRegistry.EffectState.ACTIVE and is_equal_approx(first_speed, 105.0) and is_equal_approx(second_speed, 140.0) and marker != null and marker.visible and marker.text.contains("↓") and marker.text.contains("↑") and marker.text.contains("×1.00"),
		"Registry target states and resolved speeds are compared to the enemy's actual Debug marker after a real Button signal.",
		"first=%.3f second=%.3f marker=%s" % [first_speed, second_speed, marker.text if marker != null else "<missing>"],
		"This does not replace the isolated frontmost/tie-break probe."
	)
	_assert_result(
		"Frontmost haste row displays the live registry target identity / 最前敌人加速行显示真实注册表目标身份 %dx%d" % [viewport_size.x, viewport_size.y],
		second_id != StringName() and registry.get_target_effect_state(second_id, LOCAL_EFFECT_ID) == GlobalStatusRegistry.EffectState.ACTIVE and local_snapshot_target_id == second_id and local_row_with_target != null and local_row_with_target.text.contains(String(second_id)),
		"The registry ACTIVE target, Demo snapshot target_id, and rendered row text are compared after the real Button signal.",
		"registry=%s snapshot=%s row=%s" % [second_id, local_snapshot_target_id, local_row_with_target.text if local_row_with_target != null else "<missing>"],
		"This does not replace independent semantic review of player-facing Debug wording."
	)
	var panel_inside_viewport: bool = panel.get_global_rect().position.x >= 0.0 and panel.get_global_rect().position.y >= 0.0 and panel.get_global_rect().end.x <= float(viewport_size.x) and panel.get_global_rect().end.y <= float(viewport_size.y)
	var scroll: ScrollContainer = panel.find_child("StatusEffectDebugScroll", true, false) as ScrollContainer
	var scrollable: bool = scroll != null and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO and scroll.get_v_scroll_bar().max_value > 0.0
	var expanded_capture: bool = await _capture_viewport(viewport, viewport_size, "debug_panel_expanded_marker_%dx%d.png" % [viewport_size.x, viewport_size.y])
	_assert_result(
		"Expanded panel stays in the visible safe area and scrolls / 展开面板处于可见安全区且可滚动 %dx%d" % [viewport_size.x, viewport_size.y],
		panel_inside_viewport and scrollable and expanded_capture,
		"Live Control rectangles, ScrollContainer range, and a reread runtime PNG are checked together.",
		"rect=%s scrollable=%s capture=%s" % [panel.get_global_rect(), scrollable, expanded_capture],
		"This does not judge final visual art quality."
	)
	if scroll != null:
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await get_tree().process_frame
	var identity_row_visible: bool = local_row_with_target != null and scroll != null and scroll.get_global_rect().intersects(local_row_with_target.get_global_rect())
	var toggle: Button = panel.find_child("StatusEffectDebugToggle", true, false) as Button
	var fixed_toggle_visible: bool = toggle != null and toggle.visible and panel.get_global_rect().encloses(toggle.get_global_rect()) and toggle.get_global_rect().position.y >= 0.0 and toggle.get_global_rect().end.y <= float(viewport_size.y)
	var identity_capture: bool = await _capture_viewport(viewport, viewport_size, "debug_panel_identity_target_%dx%d.png" % [viewport_size.x, viewport_size.y])
	_assert_result(
		"Scrolled panel visibly shows the live target identity / 滚动面板可见真实目标身份 %dx%d" % [viewport_size.x, viewport_size.y],
		identity_row_visible and identity_capture and local_row_with_target != null and local_row_with_target.text.contains(String(second_id)),
		"The live row rectangle is checked against the ScrollContainer before a reread raw viewport PNG is saved.",
		"visible=%s capture=%s row=%s" % [identity_row_visible, identity_capture, local_row_with_target.text if local_row_with_target != null else "<missing>"],
		"This is Debug-only implementation evidence, not a final UI readability judgment."
	)
	_assert_result(
		"Scrolled content keeps the fixed collapse control visible / 滚动内容时固定折叠入口仍可见 %dx%d" % [viewport_size.x, viewport_size.y],
		identity_row_visible and fixed_toggle_visible and identity_capture,
		"The live identity row remains inside the ScrollContainer while the separate toggle rectangle remains inside the live panel and viewport in the same raw PNG state.",
		"identity_visible=%s toggle_rect=%s panel_rect=%s capture=%s" % [identity_row_visible, toggle.get_global_rect() if toggle != null else Rect2(), panel.get_global_rect(), identity_capture],
		"This checks the Debug panel's responsive control reachability, not final UI aesthetics."
	)
	if toggle != null:
		toggle.pressed.emit()
	await get_tree().process_frame
	var collapsed_inside_viewport: bool = panel.get_global_rect().position.y >= 0.0 and panel.get_global_rect().end.y <= float(viewport_size.y)
	var collapsed_capture: bool = await _capture_viewport(viewport, viewport_size, "debug_panel_collapsed_%dx%d.png" % [viewport_size.x, viewport_size.y])
	demo.call("_set_debug_visible", false)
	await get_tree().process_frame
	var marker_hidden: bool = marker == null or not marker.visible
	var effects_persist: bool = registry.get_registered_effect_count() == 5
	_assert_result(
		"Collapse and D-close stay visible-safe while D only hides Debug feedback / 折叠和D关闭保持安全且D仅隐藏调试反馈 %dx%d" % [viewport_size.x, viewport_size.y],
		toggle != null and toggle.visible and scroll != null and not scroll.visible and collapsed_inside_viewport and collapsed_capture and not overlay.visible and marker_hidden and effects_persist,
		"The collapse control, live panel bounds, overlay visibility, marker visibility, and registry lifetime are inspected separately.",
		"collapsed_rect=%s capture=%s overlay=%s marker_hidden=%s effects=%d" % [panel.get_global_rect(), collapsed_capture, overlay.visible, marker_hidden, registry.get_registered_effect_count()],
		"This does not claim D-close clears a lifecycle-owned effect."
	)
	demo.call("_set_debug_visible", true)
	demo.clear_debug_status_effects_from_debug_panel()
	await get_tree().process_frame
	var ended_row: Label = _get_effect_row(panel, ENEMY_SLOW_EFFECT_ID)
	var ended_local_row: Label = _get_effect_row(panel, LOCAL_EFFECT_ID)
	_assert_result(
		"Debug clear ends effects without resetting trigger history / 调试清除结束效果但不抹除触发历史 %dx%d" % [viewport_size.x, viewport_size.y],
		registry.get_registered_effect_count() == 0 and ended_row != null and ended_row.text.contains("状态：结束"),
		"Registry count and the independently rendered row are read after the dedicated Debug clear entry.",
		"effects=%d row=%s" % [registry.get_registered_effect_count(), ended_row.text if ended_row != null else "<missing>"],
		"This does not substitute for victory, defeat, restart, or scene-unload cleanup."
	)
	_assert_result(
		"Ended local effect no longer displays a stale target identity / 结束的单体效果不显示失效目标身份 %dx%d" % [viewport_size.x, viewport_size.y],
		registry.get_target_effect_state(second_id, LOCAL_EFFECT_ID) == GlobalStatusRegistry.EffectState.NONE and ended_local_row != null and not ended_local_row.text.contains(String(second_id)),
		"The cleared registry state is checked independently from the refreshed rendered row text.",
		"registry=%s row=%s" % [registry.get_target_effect_state(second_id, LOCAL_EFFECT_ID), ended_local_row.text if ended_local_row != null else "<missing>"],
		"This checks the common NONE-state snapshot path; it does not separately animate target death."
	)
	_cleanup_context(context)


func _create_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "B3StatusEffectPanelFinalViewport"
	viewport.size = viewport_size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if demo == null:
		viewport.queue_free()
		return {}
	viewport.add_child(demo)
	await _wait_frames(8)
	demo.call("_set_debug_visible", true)
	await _wait_frames(2)
	var overlay: Ch01SubsystemDebugOverlay = demo.get_node_or_null("Ch01SubsystemDebugOverlay") as Ch01SubsystemDebugOverlay
	var panel: Control = overlay.get_node_or_null("StatusEffectDebugPanel") as Control if overlay != null else null
	return {
		"viewport": viewport,
		"demo": demo,
		"registry": demo.get_run_global_status_registry(),
		"overlay": overlay,
		"panel": panel,
	}


func _get_effect_button(panel: Control, effect_id: StringName) -> Button:
	return panel.find_child("StatusEffect_%s" % effect_id, true, false) as Button if panel != null else null


func _get_effect_row(panel: Control, effect_id: StringName) -> Label:
	return panel.find_child("StatusEffectRow_%s" % effect_id, true, false) as Label if panel != null else null


func _find_panel_row_target_id(rows: Array[Dictionary], effect_id: StringName) -> StringName:
	for row_data: Dictionary in rows:
		if row_data.get("effect_id", &"") as StringName == effect_id:
			return row_data.get("target_id", &"") as StringName
	return &""


func _capture_viewport(viewport: SubViewport, viewport_size: Vector2i, filename: String) -> bool:
	if viewport == null or OS.has_feature("headless") or DisplayServer.get_name().to_lower() == "headless" or RenderingServer.get_video_adapter_name().to_lower().contains("dummy"):
		return false
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image() if viewport.get_texture() != null else Image.new()
	var output_path: String = _output_dir.path_join(filename)
	if image == null or image.is_empty() or image.get_size() != viewport_size or image.save_png(output_path) != OK:
		return false
	var reread: Image = Image.load_from_file(output_path)
	var byte_count: int = FileAccess.get_file_as_bytes(output_path).size()
	var valid: bool = reread != null and not reread.is_empty() and reread.get_size() == viewport_size and byte_count > 1000
	if valid:
		_screenshots.append({"filename": filename, "absolute_path": output_path, "size_px": [viewport_size.x, viewport_size.y], "runtime_viewport": true})
	return valid


func _cleanup_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
		await _wait_frames(2)


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _assert_result(name: String, passed: bool, independent_basis: String, evidence: String, does_not_prove: String) -> void:
	_results.append({"name": name, "passed": passed, "independent_basis": independent_basis, "evidence": evidence, "does_not_prove": does_not_prove})
	print("[%s] %s :: %s" % ["PASS" if passed else "FAIL", name, evidence])


func _write_reports() -> void:
	var payload: Dictionary = {"task_id": TASK_ID, "tests": _results, "pass_count": _pass_count(), "failure_count": _failure_count(), "screenshots": _screenshots}
	var results_file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	if results_file != null:
		results_file.store_string(JSON.stringify(payload, "\t"))
		results_file.close()
	var review_file: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	if review_file != null:
		review_file.store_string("# B3 status-effect Debug panel final implementation validation\n\nTests: %d/%d PASS.\n\nThis is implementation-side evidence only; independent validation, semantic review, and user acceptance remain separate.\n" % [_pass_count(), _results.size()])
		review_file.close()


func _read_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX)
	return "user://ch01_b3_status_effect_debug_panel_final_validation"


func _pass_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("passed", false)):
			count += 1
	return count


func _failure_count() -> int:
	return _results.size() - _pass_count()

