class_name HeroCardHUDInputController
extends CanvasLayer

signal deployment_selection_started()
signal deployment_selection_finished(deployed: bool)

const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const HERO_ICON: Texture2D = preload("res://art/heroes/ch01_macrophage_shooter/runtime_asset_pack_v0_1/ui/hero_card_ch01_macrophage_shooter_icon_256_v0_1.png")
const TEMPORARY_MODIFIER_ICON: Texture2D = preload("res://art/heroes/ch01_macrophage_shooter/runtime_asset_pack_v0_1/ui/hero_card_ch01_macrophage_shooter_temp_fire_rate_status_icon_48_v0_1.png")
const WorldCombatVisualsScript: Script = preload("res://world_combat_visuals.gd")
const HeroOverlaySafeLayoutRootScript: Script = preload("res://hero_overlay_safe_layout_root.gd")
const PROBE_ARG_PREFIX: String = "--ch01-hero-hud-probe="
const PROBE_POINT_ARG_PREFIX: String = "--ch01-hero-hud-probe-at="
const SELF_TEST_ARG: String = "--ch01-hero-hud-self-test"
const DEFAULT_PROBE_POINT: Vector2 = Vector2(602.0, 610.0)
const INVALID_PROBE_POINT: Vector2 = Vector2(960.0, 540.0)
const READY_COLOR: Color = Color(0.25, 0.92, 0.58, 1.0)
const DEPLOYING_COLOR: Color = Color(0.25, 0.95, 0.42, 1.0)
const DEPLOYED_COLOR: Color = Color(0.24, 0.78, 1.0, 1.0)
const COOLDOWN_COLOR: Color = Color(1.0, 0.62, 0.2, 1.0)
const LOCKED_COLOR: Color = Color(0.62, 0.66, 0.72, 1.0)
const INVALID_COLOR: Color = Color(1.0, 0.22, 0.18, 1.0)
const ATTACK_RANGE_FILL_COLOR: Color = Color(0.16, 0.58, 0.96, 0.10)
const ATTACK_RANGE_OUTLINE_COLOR: Color = Color(0.38, 0.78, 1.0, 0.78)
const ATTACK_RANGE_SEGMENTS: int = 96
const COOLDOWN_TRACK_COLOR: Color = Color(0.08, 0.1, 0.13, 0.95)
const COOLDOWN_FILL_COLOR: Color = Color(1.0, 0.52, 0.12, 0.92)


class HeroPlacementPreview:
	extends Node2D

	var _result: HeroCardPlacementResult
	var _attack_range_px: float = 0.0
	var _attack_range_fill: Polygon2D
	var _attack_range_outline: Line2D

	func configure_attack_range(attack_range_px: float) -> void:
		_attack_range_px = maxf(attack_range_px, 0.0)
		var points: PackedVector2Array = _make_circle_points(_attack_range_px)
		_attack_range_fill = Polygon2D.new()
		_attack_range_fill.name = "AttackRangeFill"
		_attack_range_fill.polygon = points
		_attack_range_fill.color = ATTACK_RANGE_FILL_COLOR
		_attack_range_fill.z_index = -2
		add_child(_attack_range_fill)
		_attack_range_outline = Line2D.new()
		_attack_range_outline.name = "AttackRangeOutline"
		_attack_range_outline.points = points
		_attack_range_outline.width = 3.0
		_attack_range_outline.closed = true
		_attack_range_outline.default_color = ATTACK_RANGE_OUTLINE_COLOR
		_attack_range_outline.z_index = -1
		add_child(_attack_range_outline)

	func get_attack_range_px() -> float:
		return _attack_range_px

	func get_visual_state_color() -> Color:
		return DEPLOYING_COLOR if _result != null and _result.allowed else INVALID_COLOR

	func set_result(result: HeroCardPlacementResult) -> void:
		_result = result
		if _result == null:
			visible = false
			return
		visible = true
		global_position = _result.anchor_world_position if _result.allowed else _result.requested_world_position
		queue_redraw()

	func clear() -> void:
		_result = null
		visible = false
		queue_redraw()

	func _draw() -> void:
		if _result == null:
			return
		var color: Color = DEPLOYING_COLOR if _result.allowed else INVALID_COLOR
		var anchor_local: Vector2 = to_local(_result.anchor_world_position)
		var request_local: Vector2 = to_local(_result.requested_world_position)
		draw_circle(Vector2(0.0, -38.0), 25.0, Color(color.r, color.g, color.b, 0.42), true)
		draw_rect(Rect2(-15.0, -55.0, 30.0, 38.0), Color(color.r, color.g, color.b, 0.62), true)
		draw_circle(Vector2.ZERO, 5.0, Color.WHITE, true)
		if request_local.distance_to(anchor_local) > 1.0:
			draw_line(request_local, anchor_local, color, 3.0, true)
			draw_circle(request_local, 7.0, color, false, 3.0, true)

	func _make_circle_points(radius: float) -> PackedVector2Array:
		var points: PackedVector2Array = PackedVector2Array()
		for index: int in ATTACK_RANGE_SEGMENTS:
			var angle: float = TAU * float(index) / float(ATTACK_RANGE_SEGMENTS)
			points.append(Vector2(cos(angle), sin(angle)) * radius)
		return points


var _hero_controller: HeroCardDemoController
var _world_parent: Node2D
var _preview: HeroPlacementPreview
var _root: HeroOverlaySafeLayoutRoot
var _panel: PanelContainer
var _icon_texture: TextureRect
var _title_label: Label
var _non_final_label: Label
var _card_button: Button
var _status_label: Label
var _cooldown_bar: ProgressBar
var _temporary_modifier_status: HBoxContainer
var _temporary_modifier_icon: TextureRect
var _temporary_modifier_label: Label
var _squad_bar: PanelContainer
var _squad_cards: HBoxContainer
var _squad_status_label: Label
var _profile_service: PlayerProfileService
var _run_selection_request: Callable
var _squad_card_buttons: Dictionary[StringName, Button] = {}
var _selected_run_hero_id: StringName = &""
var _preview_result: HeroCardPlacementResult
var _probe_world_position: Vector2 = Vector2.ZERO
var _probe_position_active: bool = false
var _configured: bool = false
var _gameplay_paused: bool = false
var _smoke_tests: int = 0
var _smoke_passes: int = 0
var _last_layout_viewport_size: Vector2 = Vector2.ZERO
var _squad_minimum_report_pending: bool = false
var _detail_minimum_report_pending: bool = false


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_refresh_responsive_layout()
	set_process(true)
	call_deferred("_apply_cli_action")


func configure(hero_controller: Node2D, world_parent: Node2D) -> bool:
	if hero_controller == null or world_parent == null:
		return false
	if not is_instance_valid(hero_controller) or not is_instance_valid(world_parent):
		return false
	_hero_controller = hero_controller as HeroCardDemoController
	if _hero_controller == null:
		return false
	_world_parent = world_parent
	_preview = HeroPlacementPreview.new()
	_preview.name = "HeroCardPlacementPreview"
	_preview.z_as_relative = false
	_preview.z_index = WorldCombatVisualsScript.PLACEMENT_PREVIEW_Z_INDEX
	var profile: HeroCardProfile = _get_runtime_profile()
	var attack_profile: AttackProfile = profile.attack_profile if profile != null else null
	if attack_profile == null or not attack_profile.is_valid():
		return false
	_preview.configure_attack_range(attack_profile.attack_range_px)
	_preview.visible = false
	_world_parent.add_child(_preview)
	_configured = true
	_refresh_ui()
	return true


func configure_run_selection(profile_service: PlayerProfileService, selection_request: Callable, initial_snapshot: HeroRunSnapshot) -> bool:
	if profile_service == null or not is_instance_valid(profile_service) or not selection_request.is_valid() or initial_snapshot == null or not initial_snapshot.is_valid():
		return false
	_profile_service = profile_service
	_run_selection_request = selection_request
	_selected_run_hero_id = initial_snapshot.get_hero_id()
	_rebuild_squad_cards()
	_refresh_ui()
	return not _squad_card_buttons.is_empty()


func get_squad_card_button(hero_id: StringName) -> Button:
	return _squad_card_buttons.get(hero_id) as Button


func get_squad_selection_snapshot() -> Dictionary:
	var cards: Array[Dictionary] = []
	for hero_id: StringName in _squad_card_buttons:
		var button: Button = _squad_card_buttons[hero_id]
		cards.append({"hero_id": hero_id, "rect": button.get_global_rect(), "visible": button.visible, "disabled": button.disabled})
	return {"selected_hero_id": _selected_run_hero_id, "locked": _run_selection_locked(), "cards": cards}


func get_overlay_safe_layout_root() -> HeroOverlaySafeLayoutRoot:
	return _root


func begin_deploy() -> bool:
	if _gameplay_paused or not _can_begin_deploy():
		return false
	var began: bool = _hero_controller.begin_deploy()
	if began:
		deployment_selection_started.emit()
		_update_preview()
		_refresh_ui()
	return began


func cancel_pending() -> bool:
	if _gameplay_paused or not _configured or _hero_controller.get_manager_state_name() != &"deploying":
		return false
	var cancelled: bool = _hero_controller.cancel_pending()
	if cancelled:
		_clear_preview()
		deployment_selection_finished.emit(false)
		_refresh_ui()
	return cancelled


func confirm_deploy_at(world_position: Vector2) -> bool:
	if _gameplay_paused or not _configured or _hero_controller.get_manager_state_name() != &"deploying":
		return false
	var result: HeroCardPlacementResult = _hero_controller.preview_deploy(world_position)
	if result == null or not result.allowed:
		cancel_pending()
		return false
	var deployed: bool = _hero_controller.confirm_deploy(result)
	_clear_preview()
	deployment_selection_finished.emit(deployed)
	_refresh_ui()
	return deployed


func is_deploying() -> bool:
	return _configured and _hero_controller.get_manager_state_name() == &"deploying"


func get_preview_result() -> HeroCardPlacementResult:
	return _preview_result


func get_card_button() -> Button:
	return _card_button


func get_status_text() -> String:
	return _status_label.text if _status_label != null else ""


func get_card_state_name() -> StringName:
	return _hero_controller.get_manager_state_name() if _configured else &"unconfigured"


func set_gameplay_paused(value: bool) -> void:
	_gameplay_paused = value
	_refresh_ui()


func is_gameplay_paused() -> bool:
	return _gameplay_paused


func set_preview_probe_world_position(world_position: Vector2) -> void:
	_probe_world_position = world_position
	_probe_position_active = true
	_update_preview()


func clear_preview_probe_world_position() -> void:
	_probe_position_active = false


func _process(_delta: float) -> void:
	if not _configured:
		return
	if not _gameplay_paused and is_deploying() and _hero_controller.is_enabled():
		_update_preview()
	else:
		_clear_preview()
	_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if _gameplay_paused or not is_deploying():
		return
	var mouse_event: InputEventMouseButton = event as InputEventMouseButton
	if mouse_event == null or not mouse_event.pressed:
		return
	if mouse_event.button_index != MOUSE_BUTTON_LEFT and mouse_event.button_index != MOUSE_BUTTON_RIGHT:
		return
	_handle_pointer_click(mouse_event.button_index, mouse_event.position)
	get_viewport().set_input_as_handled()


func _handle_pointer_click(button_index: MouseButton, screen_position: Vector2) -> bool:
	if button_index == MOUSE_BUTTON_RIGHT:
		return cancel_pending()
	if button_index != MOUSE_BUTTON_LEFT:
		return false
	var world_position: Vector2 = _probe_world_position if _probe_position_active else _screen_to_world(screen_position)
	return confirm_deploy_at(world_position)


func _on_card_button_pressed() -> void:
	begin_deploy()


func _can_begin_deploy() -> bool:
	return (
		_configured
		and _hero_controller.is_enabled()
		and _hero_controller.get_battle_result().is_empty()
		and _hero_controller.get_manager_state_name() == &"ready"
	)


func _get_run_display_name() -> String:
	if _hero_controller != null and _hero_controller.has_method("get_run_display_name"):
		return "%s / 英雄流程测试" % String(_hero_controller.call("get_run_display_name"))
	return "Macrophage Shooter / 巨噬细胞射手"


func _update_preview() -> void:
	if not is_deploying() or _preview == null:
		return
	var world_position: Vector2 = _probe_world_position if _probe_position_active else _screen_to_world(get_viewport().get_mouse_position())
	_preview_result = _hero_controller.preview_deploy(world_position)
	_preview.set_result(_preview_result)


func _clear_preview() -> void:
	_preview_result = null
	if _preview != null:
		_preview.clear()


func _screen_to_world(screen_position: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen_position


func _world_to_screen(world_position: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * world_position


func _refresh_ui() -> void:
	if _card_button == null or _status_label == null or _title_label == null:
		return
	if not _configured:
		_title_label.text = _get_run_display_name()
		_card_button.text = "UNAVAILABLE / 不可用"
		_card_button.disabled = true
		_status_label.text = "Hero Card runtime unavailable / 英雄卡运行层不可用"
		_set_temporary_modifier_status(false, 0.0)
		return
	var state: StringName = _hero_controller.get_manager_state_name()
	var battle_result: StringName = _hero_controller.get_battle_result()
	var hero_hp: int = _hero_controller.get_hero_hp()
	var profile: HeroCardProfile = _get_runtime_profile()
	var max_hp: int = profile.hero_max_hp if profile != null else 0
	var accent: Color = READY_COLOR
	_set_cooldown_progress(false, 0.0)
	_title_label.text = _get_run_display_name()
	if not battle_result.is_empty():
		accent = LOCKED_COLOR
		_card_button.text = "BATTLE ENDED / 战斗已结束"
		_card_button.disabled = true
		var active_hero: HeroCardGrayboxActor = _hero_controller.get_manager().get_hero()
		if active_hero != null and is_instance_valid(active_hero) and active_hero.is_alive():
			_status_label.text = "HP %d/%d  |  Hero remains on field / 英雄仍在场" % [hero_hp, max_hp]
		else:
			_status_label.text = "No active Hero / 当前无活动英雄"
	else:
		match state:
			&"ready":
				accent = READY_COLOR
				var deploy_cost: int = _hero_controller.get_current_deploy_cost()
				_card_button.text = "DEPLOY FREE / 免费部署" if deploy_cost <= 0 else "DEPLOY · IMMUNITY %d / 派遣 · 免疫 %d" % [deploy_cost, deploy_cost]
				_card_button.disabled = _gameplay_paused or not _hero_controller.is_enabled()
				_status_label.text = "READY / 可部署  |  COST IMMUNITY %d / 消耗免疫 %d  |  HP --/%d" % [deploy_cost, deploy_cost, max_hp]
			&"deploying":
				accent = DEPLOYING_COLOR if _preview_result == null or _preview_result.allowed else INVALID_COLOR
				_card_button.text = "SELECT ROAD / 选择道路"
				_card_button.disabled = true
				var preview_text: String = "LEGAL / 合法" if _preview_result != null and _preview_result.allowed else "INVALID / 非法"
				_status_label.text = "%s\nLMB deploy / 左键部署  |  RMB cancel / 右键取消" % preview_text
			&"deployed":
				accent = DEPLOYED_COLOR
				_card_button.text = "DEPLOYED / 已部署"
				_card_button.disabled = true
				var engagement_text: String = "WAITING / 等待目标"
				if _hero_controller.is_engaged():
					engagement_text = "ENGAGED / 近身交战"
				elif _hero_controller.is_targeting():
					engagement_text = "TARGETING / 远程锁定"
				_status_label.text = "HP %d/%d  |  %s\nNo recall / 不可撤回" % [hero_hp, max_hp, engagement_text]
			&"cooldown":
				accent = COOLDOWN_COLOR
				var remaining: float = _hero_controller.get_cooldown_remaining()
				var cooldown_duration: float = profile.get_effective_redeploy_cooldown_seconds() if profile != null else NAN
				var cooldown_percent: float = clampf(remaining / maxf(cooldown_duration, 0.001), 0.0, 1.0) * 100.0
				_card_button.text = "COOLDOWN %.1fs / 冷却 %.1f秒" % [remaining, remaining]
				_card_button.disabled = true
				_status_label.text = "HP 0/%d  |  Mask %.0f%% / 冷却遮罩 %.0f%%" % [max_hp, cooldown_percent, cooldown_percent]
				_set_cooldown_progress(true, remaining)
			_:
				accent = LOCKED_COLOR
				_card_button.text = "UNAVAILABLE / 不可用"
				_card_button.disabled = true
				_status_label.text = "State %s / 状态 %s" % [state, state]
	_apply_accent(accent)
	var temporary_active: bool = _hero_controller.get_deploy_temporary_modifier_state() == TemporaryModifierRuntime.EffectState.ACTIVE
	var temporary_remaining: float = _hero_controller.get_deploy_temporary_modifier_remaining_seconds()
	_set_temporary_modifier_status(temporary_active and battle_result.is_empty(), temporary_remaining)
	_refresh_squad_selection_state()


func _run_selection_locked() -> bool:
	return _hero_controller == null or not _hero_controller.can_select_run_snapshot()


func _rebuild_squad_cards() -> void:
	if _squad_cards == null or _profile_service == null:
		return
	for child: Node in _squad_cards.get_children():
		child.queue_free()
	_squad_card_buttons.clear()
	var catalog: HeroSystemCatalog = _profile_service.get_hero_catalog()
	var seen: Dictionary[StringName, bool] = {}
	for hero_id: StringName in _profile_service.get_squad_hero_ids():
		var definition: HeroDefinition = catalog.get_hero(hero_id) if catalog != null else null
		var state: Dictionary = _profile_service.get_hero_state(hero_id)
		if definition == null or seen.has(hero_id) or not bool(state.get("activated", false)):
			continue
		seen[hero_id] = true
		var card := Button.new()
		card.name = "HeroSquadCard_%s" % hero_id
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(176.0, 64.0)
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_theme_font_size_override("font_size", 12)
		card.pressed.connect(_on_squad_card_pressed.bind(hero_id))
		_squad_cards.add_child(card)
		_squad_card_buttons[hero_id] = card
	_refresh_squad_selection_state()
	_queue_squad_content_minimum_size_report()


func _refresh_squad_selection_state() -> void:
	if _squad_status_label == null:
		return
	var locked: bool = _run_selection_locked()
	for hero_id: StringName in _squad_card_buttons:
		var button: Button = _squad_card_buttons[hero_id]
		var definition: HeroDefinition = _profile_service.get_hero_catalog().get_hero(hero_id) if _profile_service != null else null
		var display_name: String = definition.display_name if definition != null else "不可用英雄"
		var dispatch_cost: int = definition.dispatch_cost if definition != null else 0
		var state_text: String = "已选" if hero_id == _selected_run_hero_id else "可选"
		if locked:
			state_text = "已部署" if hero_id == _selected_run_hero_id else "已锁定：本局仅运行已派遣英雄"
		button.text = "%s\n免疫 %d｜%s" % [display_name, dispatch_cost, state_text]
		button.tooltip_text = "本局英雄已锁定，不能切换。" if locked else "选择只替换本局唯一英雄快照，不扣免疫、不改档案。"
		button.disabled = locked or _gameplay_paused
	_squad_status_label.text = "本局英雄已锁定；其余卡不可切换。" if locked else "首次合法派遣前可选择；选择无经济或档案副作用。"


func _on_squad_card_pressed(hero_id: StringName) -> void:
	if _run_selection_locked() or not _run_selection_request.is_valid():
		return
	if bool(_run_selection_request.call(hero_id)):
		_selected_run_hero_id = hero_id
		_refresh_ui()


func _apply_accent(color: Color) -> void:
	if _panel == null:
		return
	var style: StyleBoxFlat = _panel.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		style.border_color = color
	_title_label.add_theme_color_override("font_color", color)


func _set_cooldown_progress(is_visible: bool, remaining_seconds: float) -> void:
	if _cooldown_bar == null:
		return
	_cooldown_bar.visible = is_visible
	if is_visible:
		var profile: HeroCardProfile = _get_runtime_profile()
		var cooldown_duration: float = profile.get_effective_redeploy_cooldown_seconds() if profile != null else NAN
		_cooldown_bar.value = clampf(remaining_seconds / maxf(cooldown_duration, 0.001), 0.0, 1.0)


func _set_temporary_modifier_status(active: bool, remaining_seconds: float) -> void:
	if _temporary_modifier_status == null or _temporary_modifier_label == null:
		return
	_temporary_modifier_status.visible = active
	if active:
		_temporary_modifier_label.text = "FIRE RATE x2  %.1fs / 射速 x2  %.1f秒" % [remaining_seconds, remaining_seconds]


func _get_runtime_profile() -> HeroCardProfile:
	if _hero_controller != null and _hero_controller.has_method("get_runtime_profile"):
		var profile: HeroCardProfile = _hero_controller.call("get_runtime_profile") as HeroCardProfile
		if profile != null:
			return profile
	return HERO_PROFILE


func _build_ui() -> void:
	_root = HeroOverlaySafeLayoutRootScript.new() as HeroOverlaySafeLayoutRoot
	_root.name = "HeroOverlaySafeLayoutRoot"
	add_child(_root)

	_panel = PanelContainer.new()
	_panel.name = "HeroCardSlotPanel"
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.025, 0.04, 0.055, 0.92)
	panel_style.border_color = READY_COLOR
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(6)
	_panel.add_theme_stylebox_override("panel", panel_style)
	_root.get_detail_region().add_child(_panel)
	_panel.minimum_size_changed.connect(_queue_detail_content_minimum_size_report)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 7)
	_panel.add_child(margin)

	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 3)
	margin.add_child(rows)

	var header: HBoxContainer = HBoxContainer.new()
	header.name = "HeroCardHeader"
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 6)
	rows.add_child(header)

	_icon_texture = TextureRect.new()
	_icon_texture.name = "HeroCardIcon"
	_icon_texture.texture = HERO_ICON
	_icon_texture.custom_minimum_size = Vector2(24.0, 24.0)
	_icon_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_icon_texture)

	_title_label = Label.new()
	_title_label.name = "HeroCardTitle"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 11)
	var header_text: VBoxContainer = VBoxContainer.new()
	header_text.name = "HeroCardHeaderText"
	header_text.alignment = BoxContainer.ALIGNMENT_CENTER
	header_text.add_theme_constant_override("separation", 0)
	header_text.add_child(_title_label)

	_non_final_label = Label.new()
	_non_final_label.name = "HeroCardNonFinalLabel"
	_non_final_label.text = "HERO CARD PROTOTYPE / 英雄卡功能原型"
	_non_final_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_non_final_label.add_theme_font_size_override("font_size", 9)
	_non_final_label.add_theme_color_override("font_color", Color(0.74, 0.79, 0.86, 1.0))
	header_text.add_child(_non_final_label)
	header.add_child(header_text)

	_card_button = Button.new()
	_card_button.name = "HeroCardDeployButton"
	_card_button.custom_minimum_size = Vector2(296.0, 34.0)
	_card_button.focus_mode = Control.FOCUS_NONE
	_card_button.pressed.connect(_on_card_button_pressed)
	rows.add_child(_card_button)

	_temporary_modifier_status = HBoxContainer.new()
	_temporary_modifier_status.name = "HeroCardTemporaryModifierStatus"
	_temporary_modifier_status.alignment = BoxContainer.ALIGNMENT_CENTER
	_temporary_modifier_status.add_theme_constant_override("separation", 5)
	_temporary_modifier_status.visible = false
	rows.add_child(_temporary_modifier_status)

	_temporary_modifier_icon = TextureRect.new()
	_temporary_modifier_icon.name = "HeroCardTemporaryModifierIcon"
	_temporary_modifier_icon.texture = TEMPORARY_MODIFIER_ICON
	_temporary_modifier_icon.custom_minimum_size = Vector2(24.0, 24.0)
	_temporary_modifier_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_temporary_modifier_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_temporary_modifier_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_temporary_modifier_status.add_child(_temporary_modifier_icon)

	_temporary_modifier_label = Label.new()
	_temporary_modifier_label.name = "HeroCardTemporaryModifierRemaining"
	_temporary_modifier_label.add_theme_font_size_override("font_size", 11)
	_temporary_modifier_label.add_theme_color_override("font_color", Color(0.52, 0.92, 1.0, 1.0))
	_temporary_modifier_status.add_child(_temporary_modifier_label)

	_status_label = Label.new()
	_status_label.name = "HeroCardStatus"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.custom_minimum_size.y = 32.0
	_status_label.add_theme_font_size_override("font_size", 12)
	rows.add_child(_status_label)

	_cooldown_bar = ProgressBar.new()
	_cooldown_bar.name = "HeroCardCooldownMask"
	_cooldown_bar.min_value = 0.0
	_cooldown_bar.max_value = 1.0
	_cooldown_bar.show_percentage = false
	_cooldown_bar.custom_minimum_size = Vector2(0.0, 11.0)
	_cooldown_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cooldown_bar.visible = false
	var cooldown_track: StyleBoxFlat = StyleBoxFlat.new()
	cooldown_track.bg_color = COOLDOWN_TRACK_COLOR
	cooldown_track.set_corner_radius_all(3)
	var cooldown_fill: StyleBoxFlat = StyleBoxFlat.new()
	cooldown_fill.bg_color = COOLDOWN_FILL_COLOR
	cooldown_fill.set_corner_radius_all(3)
	_cooldown_bar.add_theme_stylebox_override("background", cooldown_track)
	_cooldown_bar.add_theme_stylebox_override("fill", cooldown_fill)
	rows.add_child(_cooldown_bar)
	_build_squad_selection_bar()
	_queue_detail_content_minimum_size_report()


func _build_squad_selection_bar() -> void:
	_squad_bar = PanelContainer.new()
	_squad_bar.name = "HeroSquadSelectionBar"
	_squad_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_squad_bar.clip_contents = true
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.04, 0.055, 0.94)
	style.border_color = READY_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	_squad_bar.add_theme_stylebox_override("panel", style)
	_root.get_squad_region().add_child(_squad_bar)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_bottom", 5)
	_squad_bar.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 3)
	margin.add_child(rows)
	_squad_status_label = Label.new()
	_squad_status_label.name = "HeroSquadSelectionStatus"
	_squad_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_squad_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_squad_status_label.add_theme_font_size_override("font_size", 11)
	rows.add_child(_squad_status_label)
	_squad_cards = HBoxContainer.new()
	_squad_cards.name = "HeroSquadSelectionCards"
	_squad_cards.add_theme_constant_override("separation", 8)
	rows.add_child(_squad_cards)
	_squad_bar.minimum_size_changed.connect(_queue_squad_content_minimum_size_report)
	_queue_squad_content_minimum_size_report()


func _queue_squad_content_minimum_size_report() -> void:
	if _squad_minimum_report_pending:
		return
	_squad_minimum_report_pending = true
	call_deferred("_report_squad_content_minimum_size")


func _report_squad_content_minimum_size() -> void:
	_squad_minimum_report_pending = false
	if _root == null or _squad_bar == null:
		return
	if not is_instance_valid(_root) or not is_instance_valid(_squad_bar):
		return
	_root.report_squad_content_minimum_size(_squad_bar.get_combined_minimum_size())


func _queue_detail_content_minimum_size_report() -> void:
	if _detail_minimum_report_pending:
		return
	_detail_minimum_report_pending = true
	call_deferred("_report_detail_content_minimum_size")


func _report_detail_content_minimum_size() -> void:
	_detail_minimum_report_pending = false
	if _root == null or _panel == null:
		return
	if not is_instance_valid(_root) or not is_instance_valid(_panel):
		return
	_root.report_detail_content_minimum_size(_panel.get_combined_minimum_size())


func _refresh_responsive_layout() -> void:
	## Container-owned regions resize automatically. No resolution-specific offset is
	## allowed here because this controller does not own global overlay geometry.
	if _card_button != null:
		_card_button.custom_minimum_size.x = 296.0


func _apply_cli_action() -> void:
	if not _configured:
		await get_tree().process_frame
	if not _configured:
		return
	if OS.get_cmdline_user_args().has(SELF_TEST_ARG):
		_run_implementation_smoke()
		return
	var probe_state: String = _get_user_arg_value(PROBE_ARG_PREFIX)
	if probe_state.is_empty() or probe_state == "ready":
		_refresh_ui()
		return
	var point: Vector2 = _get_probe_point()
	set_preview_probe_world_position(point)
	match probe_state:
		"preview":
			begin_deploy()
		"deployed":
			begin_deploy()
			confirm_deploy_at(point)
		"cooldown":
			begin_deploy()
			confirm_deploy_at(point)
			var hero: HeroCardGrayboxActor = _hero_controller.get_manager().get_hero()
			if hero != null:
				hero.take_damage(99)
		"preview-invalid":
			set_preview_probe_world_position(INVALID_PROBE_POINT)
			begin_deploy()
		"victory":
			begin_deploy()
			confirm_deploy_at(point)
			_world_parent.call("_trigger_victory")
		"defeat":
			begin_deploy()
			confirm_deploy_at(point)
			_world_parent.call("_trigger_defeat")
	await get_tree().process_frame
	_refresh_ui()
	print("CH01_HERO_CARD_HUD_PROBE requested=%s state=%s hp=%d cooldown=%.3f preview_allowed=%s" % [
		probe_state,
		_hero_controller.get_manager_state_name(),
		_hero_controller.get_hero_hp(),
		_hero_controller.get_cooldown_remaining(),
		_preview_result != null and _preview_result.allowed,
	])


func _run_implementation_smoke() -> void:
	var legal_point: Vector2 = DEFAULT_PROBE_POINT
	_smoke_check(_hero_controller.get_manager_state_name() == &"ready", "starts READY")
	_smoke_check(_icon_texture != null and _icon_texture.texture == HERO_ICON, "HUD uses the committed Macrophage Shooter icon")
	_smoke_check(_non_final_label != null and _non_final_label.text == "HERO CARD PROTOTYPE / 英雄卡功能原型", "HUD visibly marks the card as a prototype")
	_smoke_check(begin_deploy(), "card selection enters DEPLOYING")
	_smoke_check(_handle_pointer_click(MOUSE_BUTTON_RIGHT, Vector2.ZERO) and _hero_controller.get_manager_state_name() == &"ready", "right click cancels pending deploy")
	set_preview_probe_world_position(INVALID_PROBE_POINT)
	_smoke_check(begin_deploy(), "invalid-click case enters DEPLOYING")
	_smoke_check(not _handle_pointer_click(MOUSE_BUTTON_LEFT, _world_to_screen(INVALID_PROBE_POINT)) and _hero_controller.get_manager_state_name() == &"ready", "invalid left click cancels without deploy")
	set_preview_probe_world_position(legal_point)
	_smoke_check(begin_deploy(), "legal-click case enters DEPLOYING")
	_smoke_check(_handle_pointer_click(MOUSE_BUTTON_LEFT, _world_to_screen(legal_point)) and _hero_controller.get_manager_state_name() == &"deployed", "legal left click deploys")
	_smoke_check(not _hero_controller.is_engaged() and get_status_text().contains("WAITING / 等待目标"), "deployed hero without a bound target shows WAITING")
	_smoke_check(not begin_deploy(), "DEPLOYED cannot deploy again")
	var hero: HeroCardGrayboxActor = _hero_controller.get_manager().get_hero()
	_smoke_check(hero != null and _hero_controller.get_hero_hp() == hero.get_hp() and hero.get_hp() == HERO_PROFILE.hero_max_hp, "HUD HP source matches active hero")
	if hero != null:
		hero.take_damage(99)
	_refresh_ui()
	_smoke_check(_hero_controller.get_manager_state_name() == &"cooldown" and is_equal_approx(_hero_controller.get_cooldown_remaining(), 10.0), "hero death enters 10 second COOLDOWN")
	_smoke_check(_cooldown_bar.visible and is_equal_approx(_cooldown_bar.value, 1.0) and get_status_text().contains("Mask 100% / 冷却遮罩 100%"), "cooldown mask reads profile duration and current remaining time")
	_hero_controller.tick(9.99)
	_smoke_check(_hero_controller.get_manager_state_name() == &"cooldown", "9.99 seconds remains COOLDOWN")
	_hero_controller.tick(0.01)
	_smoke_check(_hero_controller.get_manager_state_name() == &"ready", "10.00 seconds returns READY")
	_smoke_check(begin_deploy() and confirm_deploy_at(legal_point), "cooldown completion permits free redeploy")
	var retained_hero: HeroCardGrayboxActor = _hero_controller.get_manager().get_hero()
	_hero_controller.end_battle(&"victory")
	_smoke_check(not begin_deploy() and _hero_controller.get_manager().get_hero() == retained_hero and _hero_controller.get_manager_state_name() == &"deployed", "battle end locks input and retains deployed hero")
	print("CH01_HERO_CARD_HUD_IMPLEMENTATION_SMOKE tests=%d pass=%d fail=%d" % [_smoke_tests, _smoke_passes, _smoke_tests - _smoke_passes])
	get_tree().quit(0 if _smoke_tests == _smoke_passes else 1)


func _smoke_check(condition: bool, description: String) -> void:
	_smoke_tests += 1
	if condition:
		_smoke_passes += 1
		print("PASS HeroCard HUD implementation smoke: %s" % description)
	else:
		push_error("FAIL HeroCard HUD implementation smoke: %s" % description)


func _get_probe_point() -> Vector2:
	var point_text: String = _get_user_arg_value(PROBE_POINT_ARG_PREFIX)
	if point_text.is_empty():
		return DEFAULT_PROBE_POINT
	var parts: PackedStringArray = point_text.split(",", false)
	if parts.size() != 2:
		return DEFAULT_PROBE_POINT
	return Vector2(parts[0].to_float(), parts[1].to_float())


func _get_user_arg_value(prefix: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""


func _exit_tree() -> void:
	if _preview != null and is_instance_valid(_preview):
		_preview.queue_free()

