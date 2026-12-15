class_name Ch01SubsystemDebugOverlay
extends CanvasLayer

const PANEL_WIDTH: float = 420.0
const PANEL_MARGIN: float = 16.0
const EFFECT_PANEL_TOP: float = 256.0
const COLLAPSED_EFFECT_PANEL_HEIGHT: float = 46.0

var _tower_manager: Node
var _hero_controller: Node
var _demo: Node
var _panel: PanelContainer
var _content: Label
var _effect_panel: PanelContainer
var _effect_scroll: ScrollContainer
var _effect_rows: VBoxContainer
var _effect_toggle: Button
var _effect_status: Label
var _effect_rows_by_id: Dictionary[StringName, Label] = {}
var _effects_expanded: bool = true


func configure(tower_manager: Node, hero_controller: Node, demo: Node) -> bool:
	_tower_manager = tower_manager
	_hero_controller = hero_controller
	_demo = demo
	_ensure_ui()
	_update_effect_panel_layout()
	_refresh_text()
	return _tower_manager != null and _hero_controller != null and _demo != null


func set_debug_visible(value: bool) -> void:
	visible = value
	if value:
		_update_effect_panel_layout()
		_refresh_text()
		_refresh_effect_rows()


func get_debug_text() -> String:
	return _content.text if _content != null else ""


func _process(_delta: float) -> void:
	if visible:
		_update_effect_panel_layout()
		_refresh_text()
		_refresh_effect_rows()


func _ensure_ui() -> void:
	if _panel != null:
		return
	layer = 21
	_panel = PanelContainer.new()
	_panel.name = "SubsystemDebugPanel"
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT, true)
	_panel.offset_left = -PANEL_WIDTH - PANEL_MARGIN
	_panel.offset_top = PANEL_MARGIN
	_panel.offset_right = -PANEL_MARGIN
	_panel.offset_bottom = 248.0
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	_panel.add_child(margin)
	_content = Label.new()
	_content.name = "SubsystemDebugText"
	_content.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_theme_font_size_override("font_size", 15)
	margin.add_child(_content)

	_effect_panel = PanelContainer.new()
	_effect_panel.name = "StatusEffectDebugPanel"
	_effect_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT, true)
	_effect_panel.offset_left = -PANEL_WIDTH - PANEL_MARGIN
	_effect_panel.offset_top = EFFECT_PANEL_TOP
	_effect_panel.offset_right = -PANEL_MARGIN
	_effect_panel.offset_bottom = EFFECT_PANEL_TOP + COLLAPSED_EFFECT_PANEL_HEIGHT
	_effect_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_effect_panel)
	var effect_margin: MarginContainer = MarginContainer.new()
	effect_margin.add_theme_constant_override("margin_left", 10)
	effect_margin.add_theme_constant_override("margin_top", 8)
	effect_margin.add_theme_constant_override("margin_right", 10)
	effect_margin.add_theme_constant_override("margin_bottom", 8)
	_effect_panel.add_child(effect_margin)
	var effect_container: VBoxContainer = VBoxContainer.new()
	effect_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	effect_margin.add_child(effect_container)
	_effect_toggle = Button.new()
	_effect_toggle.name = "StatusEffectDebugToggle"
	_effect_toggle.pressed.connect(_on_effect_toggle_pressed)
	effect_container.add_child(_effect_toggle)
	_effect_scroll = ScrollContainer.new()
	_effect_scroll.name = "StatusEffectDebugScroll"
	_effect_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_effect_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_effect_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	effect_container.add_child(_effect_scroll)
	_effect_rows = VBoxContainer.new()
	_effect_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_effect_scroll.add_child(_effect_rows)
	_effect_status = Label.new()
	_effect_status.name = "StatusEffectDebugActionStatus"
	_effect_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effect_status.add_theme_font_size_override("font_size", 13)
	_effect_rows.add_child(_effect_status)
	for definition: Dictionary in _get_effect_definitions():
		var button: Button = Button.new()
		var effect_id: StringName = definition.get("effect_id", &"") as StringName
		button.name = "StatusEffect_%s" % effect_id
		button.text = String(definition.get("button_text", ""))
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(_on_effect_pressed.bind(effect_id))
		_effect_rows.add_child(button)
		var row: Label = Label.new()
		row.name = "StatusEffectRow_%s" % effect_id
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_theme_font_size_override("font_size", 13)
		_effect_rows.add_child(row)
		_effect_rows_by_id[effect_id] = row
	var clear_button: Button = Button.new()
	clear_button.name = "ClearAllStatusEffectDebugButton"
	clear_button.text = "清除全部测试效果"
	clear_button.pressed.connect(_on_clear_pressed)
	_effect_rows.add_child(clear_button)
	_refresh_effect_panel_visibility()


func _get_effect_definitions() -> Array[Dictionary]:
	return [
		{"effect_id": &"ch01_b3_debug_tower_attack_damage_plus_one", "button_text": "塔攻击伤害 +1（10 秒）"},
		{"effect_id": &"ch01_b3_debug_tower_attack_interval_plus_30", "button_text": "塔攻击间隔 ×1.30／射速降低（6 秒）"},
		{"effect_id": &"ch01_b3_debug_enemy_move_speed_minus_25", "button_text": "全体敌人移速 ×0.75（8 秒）"},
		{"effect_id": &"ch01_b3_debug_hero_attack_interval_plus_25", "button_text": "英雄攻击间隔 ×1.25／射速降低（6 秒）"},
		{"effect_id": &"ch01_b3_debug_enemy_self_move_speed_plus_25", "button_text": "最前敌人移速 ×1.25（5 秒）"},
	]


func _refresh_effect_panel_visibility() -> void:
	_effect_toggle.text = ("▼" if _effects_expanded else "▶") + " 状态效果测试（DEBUG ONLY / 仅调试）"
	if _effect_scroll != null:
		_effect_scroll.visible = _effects_expanded
	_update_effect_panel_layout()


func _update_effect_panel_layout() -> void:
	if _effect_panel == null:
		return
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var viewport_height: float = viewport.get_visible_rect().size.y
	if viewport_height <= 0.0:
		return
	var maximum_bottom: float = maxf(EFFECT_PANEL_TOP + COLLAPSED_EFFECT_PANEL_HEIGHT, viewport_height - PANEL_MARGIN)
	_effect_panel.offset_bottom = maximum_bottom if _effects_expanded else EFFECT_PANEL_TOP + COLLAPSED_EFFECT_PANEL_HEIGHT


func _on_effect_toggle_pressed() -> void:
	_effects_expanded = not _effects_expanded
	_refresh_effect_panel_visibility()


func _on_effect_pressed(effect_id: StringName) -> void:
	if _demo == null or not _demo.has_method("trigger_debug_status_effect"):
		return
	var applied: bool = bool(_demo.call("trigger_debug_status_effect", effect_id))
	_effect_status.text = "已触发并替换时长" if applied else "场上无可用敌人（单体效果未创建记录）"
	_refresh_effect_rows()


func _on_clear_pressed() -> void:
	if _demo != null and _demo.has_method("clear_debug_status_effects_from_debug_panel"):
		_demo.call("clear_debug_status_effects_from_debug_panel")
	_effect_status.text = "已清除全部测试效果（Debug 清除入口）"
	_refresh_effect_rows()


func _refresh_effect_rows() -> void:
	if _demo == null or not _demo.has_method("get_debug_status_effect_panel_rows"):
		return
	var rows: Array = _demo.call("get_debug_status_effect_panel_rows") as Array
	for row_data: Dictionary in rows:
		var effect_id: StringName = row_data.get("effect_id", &"") as StringName
		var row: Label = _effect_rows_by_id.get(effect_id, null) as Label
		if row != null:
			var target_id: StringName = row_data.get("target_id", &"") as StringName
			row.text = "目标：%s｜状态：%s｜剩余：%.1f 秒｜受影响：%d" % [_get_effect_target_text(effect_id, target_id), String(row_data.get("state", "未触发")), float(row_data.get("remaining_seconds", 0.0)), int(row_data.get("affected_count", 0))]


func _get_effect_target_text(effect_id: StringName, target_id: StringName = &"") -> String:
	match effect_id:
		&"ch01_b3_debug_tower_attack_damage_plus_one", &"ch01_b3_debug_tower_attack_interval_plus_30": return "塔"
		&"ch01_b3_debug_enemy_move_speed_minus_25": return "全体敌人／未来敌人"
		&"ch01_b3_debug_hero_attack_interval_plus_25": return "英雄／未来英雄"
		&"ch01_b3_debug_enemy_self_move_speed_plus_25": return "最前存活敌人（%s）" % target_id if not target_id.is_empty() else "最前存活敌人"
		_: return "未知"


func _refresh_text() -> void:
	if _content == null:
		return
	var tower_count: int = (_tower_manager.call("get_towers") as Array).size() if _tower_manager != null else 0
	var tower_enabled: bool = bool(_tower_manager.call("is_enabled")) if _tower_manager != null else false
	var hero_enabled: bool = bool(_hero_controller.call("is_enabled")) if _hero_controller != null else false
	var manager_state: String = String(_hero_controller.call("get_manager_state_name")) if _hero_controller != null else "unavailable"
	var hero_hp: int = int(_hero_controller.call("get_hero_hp")) if _hero_controller != null else 0
	var hero_max_hp: int = _get_hero_max_hp()
	var engaged: bool = bool(_hero_controller.call("is_engaged")) if _hero_controller != null else false
	var registered_enemy_count: int = int(_hero_controller.call("get_registered_enemy_count")) if _hero_controller != null else 0
	var cooldown_remaining: float = float(_hero_controller.call("get_cooldown_remaining")) if _hero_controller != null else 0.0
	_content.text = "DEBUG ONLY / 仅调试\nTower System / 塔系统: %s\nTowers / 当前塔数量: %d\nHero Card / 英雄卡: %s\nManager State / 管理器状态: %s\nHP / 生命: %d/%d\nEngagement / 交战: %s\nRegistered Enemies / 注册敌人: %d\nCooldown / 冷却: %.1fs\nF6 Tower ON/OFF / F6 切换塔系统\nF7 Hero ON/OFF / F7 切换英雄卡" % ["ON / 开" if tower_enabled else "OFF / 关", tower_count, "ON / 开" if hero_enabled else "OFF / 关", manager_state.to_upper(), hero_hp, hero_max_hp, "ENGAGED / 交战中" if engaged else "WAITING / 等待目标", registered_enemy_count, cooldown_remaining]


func _get_hero_max_hp() -> int:
	if _hero_controller == null:
		return 0
	var manager: Node = _hero_controller.call("get_manager") as Node
	var profile: Resource = manager.get("profile") as Resource if manager != null else null
	return int(profile.get("hero_max_hp")) if profile != null else 0

