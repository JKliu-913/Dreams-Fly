class_name HeroSkillWorkflowFeedback
extends Control

## Replaceable workflow-test view. It reads and requests from the skill runtime; it owns no combat state.

signal content_minimum_size_changed(content_minimum_size: Vector2)

class TargetingGuide:
	extends Node2D
	var hero_position: Vector2 = Vector2.ZERO
	var cast_range: float = 0.0
	var effect_radius: float = 0.0
	var target_center: Vector2 = Vector2.INF
	var legal_center: bool = false
	var target_positions: Array[Vector2] = []

	func set_preview(p_hero: Vector2, p_cast_range: float, p_effect_radius: float, p_center: Vector2, p_legal: bool, p_targets: Array[Vector2]) -> void:
		hero_position = p_hero
		cast_range = p_cast_range
		effect_radius = p_effect_radius
		target_center = p_center
		legal_center = p_legal
		target_positions = p_targets.duplicate()
		visible = target_center.is_finite()
		queue_redraw()

	func clear_preview() -> void:
		target_center = Vector2.INF
		target_positions.clear()
		visible = false
		queue_redraw()

	func _draw() -> void:
		if not target_center.is_finite():
			return
		var state_color: Color = Color("55d68c") if legal_center else Color("ef5b5b")
		draw_arc(hero_position, cast_range, 0.0, TAU, 96, Color(state_color.r, state_color.g, state_color.b, 0.42), 2.0, true)
		draw_arc(target_center, effect_radius, 0.0, TAU, 72, Color(0.94, 0.74, 0.29, 0.60), 2.0, true)
		draw_line(hero_position, target_center, state_color, 2.0, true)
		draw_circle(hero_position, 10.0, Color("79c9ff"), true)
		draw_circle(target_center, 8.0, state_color, true)
		for target_position: Vector2 in target_positions:
			draw_circle(target_position, 7.0, Color("fff0a8"), false, 2.0, true)


class SkillResultGuide:
	extends Node2D

	const DISPLAY_SECONDS: float = 0.85

	var origin: Vector2 = Vector2.INF
	var center: Vector2 = Vector2.INF
	var effect_radius: float = 0.0
	var target_positions: Array[Vector2] = []
	var accepted: bool = true
	var remaining_seconds: float = 0.0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_process(false)

	func show_result(p_origin: Vector2, p_center: Vector2, p_effect_radius: float, p_targets: Array[Vector2], p_accepted: bool) -> void:
		origin = p_origin
		center = p_center if p_center.is_finite() else p_origin
		effect_radius = p_effect_radius
		target_positions = p_targets.duplicate()
		accepted = p_accepted
		remaining_seconds = DISPLAY_SECONDS
		visible = origin.is_finite()
		set_process(visible)
		queue_redraw()

	func _process(delta: float) -> void:
		remaining_seconds = maxf(remaining_seconds - maxf(delta, 0.0), 0.0)
		if remaining_seconds <= 0.0:
			visible = false
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		if not origin.is_finite() or not center.is_finite():
			return
		var alpha: float = clampf(remaining_seconds / DISPLAY_SECONDS, 0.0, 1.0)
		var state_color: Color = Color("55d68c") if accepted else Color("ef5b5b")
		state_color.a = alpha
		if effect_radius > 0.0:
			draw_circle(center, effect_radius, Color(state_color.r, state_color.g, state_color.b, alpha * 0.16), true)
			draw_arc(center, effect_radius, 0.0, TAU, 72, state_color, 3.0, true)
		draw_line(origin, center, state_color, 3.0, true)
		draw_circle(center, 9.0, state_color, false, 3.0, true)
		for target_position: Vector2 in target_positions:
			draw_circle(target_position, 12.0, Color(1.0, 0.89, 0.36, alpha), false, 3.0, true)
			draw_line(target_position + Vector2(-7.0, -7.0), target_position + Vector2(7.0, 7.0), Color(1.0, 0.89, 0.36, alpha), 2.0, true)
			draw_line(target_position + Vector2(7.0, -7.0), target_position + Vector2(-7.0, 7.0), Color(1.0, 0.89, 0.36, alpha), 2.0, true)


class SkillWorkflowProjectile:
	extends Node2D

	const TRAVEL_SECONDS: float = 0.34

	var _start_world: Vector2 = Vector2.ZERO
	var _target_world: Vector2 = Vector2.ZERO
	var _elapsed: float = 0.0
	var _color: Color = Color("45e7ff")
	var _multi: bool = false

	func launch(start_world: Vector2, target_world: Vector2, color: Color, multi: bool) -> void:
		_start_world = start_world
		_target_world = target_world
		_color = color
		_multi = multi
		global_position = start_world
		rotation = (target_world - start_world).angle()
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		_elapsed += maxf(delta, 0.0)
		var progress: float = clampf(_elapsed / TRAVEL_SECONDS, 0.0, 1.0)
		global_position = _start_world.lerp(_target_world, ease(progress, -1.6))
		if progress >= 1.0:
			queue_free()

	func _draw() -> void:
		var radius: float = 5.0 if _multi else 7.0
		draw_line(Vector2(-22.0, 0.0), Vector2(-5.0, 0.0), Color(_color.r, _color.g, _color.b, 0.42), 4.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(radius, 0.0), Vector2(0.0, radius), Vector2(-radius, 0.0), Vector2(0.0, -radius)]), _color)
		draw_circle(Vector2.ZERO, radius * 0.42, Color.WHITE, true)


var _controller: HeroCardDemoController
var _world_parent: Node2D
var _panel: PanelContainer
var _skill_rows: VBoxContainer
var _early_cast_controls: HBoxContainer
var _early_cast_buttons: Dictionary[int, Button] = {}
var _selection_status: Label
var _event_status: Label
var _begin_button: Button
var _cancel_button: Button
var _guide: TargetingGuide
var _result_guide: SkillResultGuide
var _connected_runtime: HeroSkillRuntimeController
var _targeted_skill_index: int = -1
var _test_center: Vector2 = Vector2.INF
var _last_skill_rows_signature: String = ""
var _last_early_cast_signature: String = ""
var _content_minimum_report_pending: bool = false
var _last_reported_content_minimum_size: Vector2 = Vector2(-1.0, -1.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func configure(controller: HeroCardDemoController, world_parent: Node2D) -> bool:
	if controller == null or world_parent == null or not is_instance_valid(controller) or not is_instance_valid(world_parent):
		return false
	_controller = controller
	_world_parent = world_parent
	_guide = TargetingGuide.new()
	_guide.name = "HeroSkillTargetingWorkflowGuide"
	_guide.z_as_relative = false
	_guide.z_index = 56
	_guide.visible = false
	_world_parent.add_child(_guide)
	_result_guide = SkillResultGuide.new()
	_result_guide.name = "HeroSkillResultWorkflowGuide"
	_result_guide.z_as_relative = false
	_result_guide.z_index = 57
	_result_guide.visible = false
	_world_parent.add_child(_result_guide)
	_connect_runtime_signals(_runtime())
	_refresh()
	return true


func _process(_delta: float) -> void:
	_refresh()


func get_workflow_snapshot() -> Dictionary:
	var runtime: HeroSkillRuntimeController = _runtime()
	var rows: Array[Dictionary] = []
	var early_cast_buttons: Array[Dictionary] = []
	if runtime != null:
		for index: int in runtime.get_skill_count():
			var skill: HeroSkillDefinition = runtime.get_skill_snapshot(index)
			rows.append({"skill_id": skill.skill_id if skill != null else &"", "state": runtime.get_skill_state(index), "cast_range_px": skill.cast_range_px if skill != null else -1.0, "effect_radius_px": skill.effect_radius_px if skill != null else -1.0, "target_count": skill.target_count if skill != null else -1})
			var early_cast_button: Button = _early_cast_buttons.get(index) as Button
			if early_cast_button != null and is_instance_valid(early_cast_button):
				early_cast_buttons.append({
					"skill_index": index,
					"skill_id": skill.skill_id if skill != null else &"",
					"ability_kind": skill.ability_kind if skill != null else -1,
					"node_name": early_cast_button.name,
					"visible": early_cast_button.visible,
					"disabled": early_cast_button.disabled,
				})
	return {"rows": rows, "early_cast_buttons": early_cast_buttons, "targeted_skill_index": _targeted_skill_index, "selection_active": runtime.is_manual_selection_active(_targeted_skill_index) if runtime != null and _targeted_skill_index >= 0 else false, "guide_visible": _guide != null and _guide.visible, "real_world_point_input": true, "event_status": _event_status.text if _event_status != null else ""}


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "HeroSkillWorkflowTestPanel"
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.04, 0.055, 0.88)
	style.border_color = Color("79c9ff")
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	_panel.minimum_size_changed.connect(_queue_content_minimum_size_report)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 8)
	_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	margin.add_child(column)
	var title := Label.new()
	title.text = "英雄技能｜流程测试（待正式内容替换）"
	title.add_theme_font_size_override("font_size", 15)
	column.add_child(title)
	_skill_rows = VBoxContainer.new()
	_skill_rows.name = "HeroSkillParameterRows"
	column.add_child(_skill_rows)
	_early_cast_controls = HBoxContainer.new()
	_early_cast_controls.name = "HeroSkillEarlyCastControls"
	_early_cast_controls.add_theme_constant_override("separation", 5)
	column.add_child(_early_cast_controls)
	_selection_status = Label.new()
	_selection_status.name = "HeroSkillTargetSelectionStatus"
	_selection_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_selection_status)
	_event_status = Label.new()
	_event_status.name = "HeroSkillCastEventStatus"
	_event_status.text = "释放反馈：等待技能触发"
	_event_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_event_status)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 5)
	column.add_child(controls)
	_begin_button = _add_action_button(controls, "选择释放位置", _begin_targeting)
	_begin_button.name = "HeroSkillBeginTargetingButton"
	_cancel_button = _add_action_button(controls, "取消选点", _cancel_targeting)
	_cancel_button.name = "HeroSkillCancelTargetingButton"
	_queue_content_minimum_size_report()


func _add_action_button(parent: HBoxContainer, label_text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label_text
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _runtime() -> HeroSkillRuntimeController:
	return _controller.get_skill_runtime() if _controller != null and is_instance_valid(_controller) else null


func _refresh() -> void:
	var runtime: HeroSkillRuntimeController = _runtime()
	if runtime == null or _skill_rows == null:
		return
	var next_skill_rows: Array[String] = []
	var next_early_cast_signature: String = ""
	_targeted_skill_index = -1
	for index: int in runtime.get_skill_count():
		var skill: HeroSkillDefinition = runtime.get_skill_snapshot(index)
		if skill == null:
			continue
		if skill.ability_kind == HeroSkillDefinition.AbilityKind.TARGETED_AOE:
			_targeted_skill_index = index
		elif _supports_early_cast_button(skill.ability_kind):
			next_early_cast_signature += "\n%d:%s:%d" % [index, skill.skill_id, skill.ability_kind]
		next_skill_rows.append("%s｜%s｜施法 %.0f｜范围 %.0f｜目标 %d" % [skill.display_name, runtime.get_skill_state(index), skill.cast_range_px, skill.effect_radius_px, skill.target_count])
	if next_early_cast_signature != _last_early_cast_signature:
		_last_early_cast_signature = next_early_cast_signature
		_rebuild_early_cast_buttons(runtime)
	var next_signature := ""
	for row_text: String in next_skill_rows:
		next_signature += "\n%s" % row_text
	if next_signature != _last_skill_rows_signature:
		_last_skill_rows_signature = next_signature
		for child: Node in _skill_rows.get_children():
			child.queue_free()
		for row_text: String in next_skill_rows:
			var row := Label.new()
			row.text = row_text
			row.add_theme_font_size_override("font_size", 12)
			_skill_rows.add_child(row)
	var hero: HeroCardGrayboxActor = _controller.get_active_hero() if _controller != null else null
	var can_target: bool = hero != null and is_instance_valid(hero) and _targeted_skill_index >= 0
	for skill_index: int in _early_cast_buttons:
		var early_cast_button: Button = _early_cast_buttons[skill_index]
		var skill_state: StringName = runtime.get_skill_state(skill_index)
		var skill: HeroSkillDefinition = runtime.get_skill_snapshot(skill_index)
		var can_cast_now: bool = runtime.can_manual_cast_now(skill_index)
		early_cast_button.disabled = not can_cast_now
		early_cast_button.modulate = Color("fff3a6") if can_cast_now else Color(0.52, 0.57, 0.63, 0.72)
		if skill != null:
			if skill_state == &"cooldown":
				early_cast_button.text = "%s｜冷却 %.1fs" % [_early_cast_button_label(skill.ability_kind), runtime.get_remaining_seconds(skill_index)]
			elif can_cast_now:
				early_cast_button.text = "%s｜可手动 %.1fs" % [_early_cast_button_label(skill.ability_kind), runtime.get_remaining_seconds(skill_index)]
			else:
				early_cast_button.text = "%s｜等待目标" % _early_cast_button_label(skill.ability_kind)
	if not can_target:
		_selection_status.text = "选点：先合法派遣英雄；此面板只读显示技能参数。"
		_clear_guide()
	else:
		var skill: HeroSkillDefinition = runtime.get_skill_snapshot(_targeted_skill_index)
		var active: bool = runtime.is_manual_selection_active(_targeted_skill_index)
		if active:
			_selection_status.text = "选点进行中：移动鼠标预览；左键释放；右键或 Esc 取消｜中心%s｜作用圆可越过施法圆" % ("合法" if _is_current_center_legal(skill, hero) else "非法")
		else:
			_selection_status.text = "选点：点击“选择释放位置”后，用战场鼠标位置决定实际中心。"
		if active:
			_update_guide(skill, hero)
	var targeted_ready: bool = can_target and runtime.can_manual_cast_now(_targeted_skill_index)
	_begin_button.disabled = not targeted_ready or runtime.is_manual_selection_active(_targeted_skill_index)
	_begin_button.modulate = Color("fff3a6") if targeted_ready else Color(0.52, 0.57, 0.63, 0.72)
	if targeted_ready:
		_begin_button.text = "指定位置范围｜可手动 %.1fs" % runtime.get_remaining_seconds(_targeted_skill_index)
	else:
		var targeted_state: StringName = runtime.get_skill_state(_targeted_skill_index)
		_begin_button.text = "指定位置范围｜冷却中" if targeted_state == &"cooldown" else "指定位置范围｜等待目标"
	_cancel_button.disabled = not can_target or not runtime.is_manual_selection_active(_targeted_skill_index)


func _supports_early_cast_button(ability_kind: HeroSkillDefinition.AbilityKind) -> bool:
	return ability_kind in [
		HeroSkillDefinition.AbilityKind.SELF_AOE,
		HeroSkillDefinition.AbilityKind.SINGLE_TARGET_ATTACK,
		HeroSkillDefinition.AbilityKind.MULTI_TARGET_ATTACK,
	]


func _rebuild_early_cast_buttons(runtime: HeroSkillRuntimeController) -> void:
	if _early_cast_controls == null or not is_instance_valid(_early_cast_controls):
		return
	for child: Node in _early_cast_controls.get_children():
		child.queue_free()
	_early_cast_buttons.clear()
	for index: int in runtime.get_skill_count():
		var skill: HeroSkillDefinition = runtime.get_skill_snapshot(index)
		if skill == null or not _supports_early_cast_button(skill.ability_kind):
			continue
		var button := Button.new()
		button.name = _early_cast_button_name(skill.ability_kind)
		button.text = "%s｜提前释放" % _early_cast_button_label(skill.ability_kind)
		button.pressed.connect(_on_early_cast_pressed.bind(index))
		_early_cast_controls.add_child(button)
		_early_cast_buttons[index] = button
	_queue_content_minimum_size_report()


func _early_cast_button_name(ability_kind: HeroSkillDefinition.AbilityKind) -> StringName:
	match ability_kind:
		HeroSkillDefinition.AbilityKind.SELF_AOE:
			return &"HeroSkillEarlyCastSelfAoeButton"
		HeroSkillDefinition.AbilityKind.SINGLE_TARGET_ATTACK:
			return &"HeroSkillEarlyCastSingleTargetButton"
		HeroSkillDefinition.AbilityKind.MULTI_TARGET_ATTACK:
			return &"HeroSkillEarlyCastMultiTargetButton"
	return &""


func _early_cast_button_label(ability_kind: HeroSkillDefinition.AbilityKind) -> String:
	match ability_kind:
		HeroSkillDefinition.AbilityKind.SELF_AOE:
			return "自身范围"
		HeroSkillDefinition.AbilityKind.SINGLE_TARGET_ATTACK:
			return "单体攻击"
		HeroSkillDefinition.AbilityKind.MULTI_TARGET_ATTACK:
			return "多目标"
	return "技能"


func _on_early_cast_pressed(skill_index: int) -> void:
	var runtime: HeroSkillRuntimeController = _runtime()
	if runtime == null:
		return
	runtime.try_cast(skill_index)


func _unhandled_input(event: InputEvent) -> void:
	var runtime: HeroSkillRuntimeController = _runtime()
	if runtime == null or _targeted_skill_index < 0 or not runtime.is_manual_selection_active(_targeted_skill_index):
		return
	if event is InputEventMouseMotion:
		_test_center = _viewport_to_world((event as InputEventMouseMotion).position)
		_refresh_targeting_guide()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT:
			_test_center = _viewport_to_world(mouse_event.position)
			_confirm_current_target()
			get_viewport().set_input_as_handled()
		elif mouse_event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel_targeting()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		_cancel_targeting()
		get_viewport().set_input_as_handled()


func _queue_content_minimum_size_report() -> void:
	if _content_minimum_report_pending:
		return
	_content_minimum_report_pending = true
	call_deferred("_report_content_minimum_size")


func _report_content_minimum_size() -> void:
	_content_minimum_report_pending = false
	if _panel == null or not is_instance_valid(_panel):
		return
	var content_minimum_size := _panel.get_combined_minimum_size()
	if content_minimum_size.is_equal_approx(_last_reported_content_minimum_size):
		return
	_last_reported_content_minimum_size = content_minimum_size
	content_minimum_size_changed.emit(content_minimum_size)


func _begin_targeting() -> void:
	var runtime: HeroSkillRuntimeController = _runtime()
	var hero: HeroCardGrayboxActor = _controller.get_active_hero() if _controller != null else null
	if runtime == null or hero == null or _targeted_skill_index < 0:
		return
	var skill: HeroSkillDefinition = runtime.get_skill_snapshot(_targeted_skill_index)
	_test_center = hero.global_position
	if runtime.begin_manual_targeting(_targeted_skill_index):
		_set_event_status("选点已开始｜请在战场移动鼠标并左键释放", Color("79c9ff"))
		_update_guide(skill, hero)


func _cancel_targeting() -> void:
	var runtime: HeroSkillRuntimeController = _runtime()
	if runtime != null and _targeted_skill_index >= 0:
		runtime.cancel_manual_targeting(_targeted_skill_index)
	_set_event_status("已取消选点｜冷却计时保持原状态", Color("b8c7d9"))
	_clear_guide()


func _confirm_current_target() -> void:
	var runtime: HeroSkillRuntimeController = _runtime()
	if runtime != null and _targeted_skill_index >= 0:
		if runtime.confirm_manual_target(_targeted_skill_index, _test_center):
			_clear_guide()
		else:
			_refresh_targeting_guide()


func _is_current_center_legal(skill: HeroSkillDefinition, hero: HeroCardGrayboxActor) -> bool:
	return skill != null and hero != null and _test_center.is_finite() and hero.global_position.distance_to(_test_center) <= skill.cast_range_px


func _update_guide(skill: HeroSkillDefinition, hero: HeroCardGrayboxActor) -> void:
	if _guide == null or skill == null or hero == null:
		return
	var runtime: HeroSkillRuntimeController = _runtime()
	var positions: Array[Vector2] = []
	if runtime != null:
		for target: HeroCardEnemyAdapter in runtime.preview_manual_targets(_targeted_skill_index, _test_center):
			if target != null:
				positions.append(target.get_world_position())
	_guide.set_preview(hero.global_position, skill.cast_range_px, skill.effect_radius_px, _test_center, _is_current_center_legal(skill, hero), positions)


func _clear_guide() -> void:
	if _guide != null:
		_guide.clear_preview()


func _refresh_targeting_guide() -> void:
	var runtime: HeroSkillRuntimeController = _runtime()
	var hero: HeroCardGrayboxActor = _controller.get_active_hero() if _controller != null else null
	if runtime == null or hero == null or _targeted_skill_index < 0:
		return
	_update_guide(runtime.get_skill_snapshot(_targeted_skill_index), hero)


func _viewport_to_world(viewport_position: Vector2) -> Vector2:
	var viewport: Viewport = get_viewport()
	return viewport.get_canvas_transform().affine_inverse() * viewport_position if viewport != null else Vector2.INF


func _connect_runtime_signals(runtime: HeroSkillRuntimeController) -> void:
	if runtime == null or runtime == _connected_runtime:
		return
	if _connected_runtime != null and is_instance_valid(_connected_runtime):
		if _connected_runtime.skill_cast_started.is_connected(_on_skill_cast_started):
			_connected_runtime.skill_cast_started.disconnect(_on_skill_cast_started)
		if _connected_runtime.skill_resolved.is_connected(_on_skill_resolved):
			_connected_runtime.skill_resolved.disconnect(_on_skill_resolved)
		if _connected_runtime.skill_rejected.is_connected(_on_skill_rejected):
			_connected_runtime.skill_rejected.disconnect(_on_skill_rejected)
	_connected_runtime = runtime
	_connected_runtime.skill_cast_started.connect(_on_skill_cast_started)
	_connected_runtime.skill_resolved.connect(_on_skill_resolved)
	_connected_runtime.skill_rejected.connect(_on_skill_rejected)


func _on_skill_cast_started(skill_index: int, ability_kind: HeroSkillDefinition.AbilityKind) -> void:
	var runtime: HeroSkillRuntimeController = _runtime()
	var skill: HeroSkillDefinition = runtime.get_skill_snapshot(skill_index) if runtime != null else null
	var feedback: Dictionary = runtime.get_last_cast_feedback(skill_index) if runtime != null else {}
	_spawn_skill_projectiles(ability_kind, feedback)
	_set_event_status("释放中｜%s" % (skill.display_name if skill != null else "技能"), Color("f7d774"))


func _spawn_skill_projectiles(ability_kind: HeroSkillDefinition.AbilityKind, feedback: Dictionary) -> void:
	if _world_parent == null or not is_instance_valid(_world_parent):
		return
	if ability_kind not in [HeroSkillDefinition.AbilityKind.SINGLE_TARGET_ATTACK, HeroSkillDefinition.AbilityKind.MULTI_TARGET_ATTACK]:
		return
	var origin: Vector2 = feedback.get("origin", Vector2.INF) as Vector2
	if not origin.is_finite():
		return
	var target_positions: Array[Vector2] = []
	for value: Variant in feedback.get("target_positions", []):
		if value is Vector2 and (value as Vector2).is_finite():
			target_positions.append(value as Vector2)
	var is_multi: bool = ability_kind == HeroSkillDefinition.AbilityKind.MULTI_TARGET_ATTACK
	for target_position: Vector2 in target_positions:
		var projectile := SkillWorkflowProjectile.new()
		projectile.name = "HeroSkillMultiWorkflowProjectile" if is_multi else "HeroSkillSingleWorkflowProjectile"
		projectile.z_as_relative = false
		projectile.z_index = 58
		_world_parent.add_child(projectile)
		projectile.launch(origin, target_position, Color("ff72d5") if is_multi else Color("45e7ff"), is_multi)


func _on_skill_resolved(skill_index: int, target_count: int) -> void:
	var runtime: HeroSkillRuntimeController = _runtime()
	var skill: HeroSkillDefinition = runtime.get_skill_snapshot(skill_index) if runtime != null else null
	var feedback: Dictionary = runtime.get_last_cast_feedback(skill_index) if runtime != null else {}
	var positions: Array[Vector2] = []
	for value: Variant in feedback.get("target_positions", []):
		if value is Vector2:
			positions.append(value as Vector2)
	if _result_guide != null:
		_result_guide.show_result(
			feedback.get("origin", Vector2.INF) as Vector2,
			feedback.get("center", Vector2.INF) as Vector2,
			float(feedback.get("effect_radius", 0.0)),
			positions,
			true,
		)
	_set_event_status("释放完成｜%s｜命中 %d 个目标" % [skill.display_name if skill != null else "技能", target_count], Color("55d68c"))


func _on_skill_rejected(skill_index: int, reason: StringName) -> void:
	var runtime: HeroSkillRuntimeController = _runtime()
	var hero: HeroCardGrayboxActor = _controller.get_active_hero() if _controller != null else null
	var skill: HeroSkillDefinition = runtime.get_skill_snapshot(skill_index) if runtime != null else null
	if _result_guide != null and hero != null and skill != null:
		var center: Vector2 = _test_center if _test_center.is_finite() else hero.global_position
		_result_guide.show_result(hero.global_position, center, skill.effect_radius_px, [], false)
	_set_event_status("释放失败｜%s" % _rejection_text(reason), Color("ef5b5b"))


func _rejection_text(reason: StringName) -> String:
	match reason:
		&"invalid_target_point":
			return "目标中心超出施法范围，请重新选择"
		&"no_valid_target":
			return "当前没有有效目标，未进入冷却"
		&"skill_not_ready":
			return "技能仍在冷却或释放中"
		&"manual_target_required":
			return "需要先选择战场位置"
		&"manual_targeting_inactive":
			return "选点尚未开始"
	return "运行条件未满足（%s）" % reason


func _set_event_status(text_value: String, color: Color) -> void:
	if _event_status == null:
		return
	_event_status.text = text_value
	_event_status.modulate = color
	_queue_content_minimum_size_report()


func _exit_tree() -> void:
	if _connected_runtime != null and is_instance_valid(_connected_runtime):
		if _connected_runtime.skill_cast_started.is_connected(_on_skill_cast_started):
			_connected_runtime.skill_cast_started.disconnect(_on_skill_cast_started)
		if _connected_runtime.skill_resolved.is_connected(_on_skill_resolved):
			_connected_runtime.skill_resolved.disconnect(_on_skill_resolved)
		if _connected_runtime.skill_rejected.is_connected(_on_skill_rejected):
			_connected_runtime.skill_rejected.disconnect(_on_skill_rejected)
	if _guide != null and is_instance_valid(_guide):
		_guide.queue_free()
	if _result_guide != null and is_instance_valid(_result_guide):
		_result_guide.queue_free()

