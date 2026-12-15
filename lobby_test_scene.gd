class_name LobbyTestScene
extends Control

signal lobby_presented
signal navigation_requested(target_id: StringName)
signal lobby_exit_requested

@export var presentation_config: LobbyPresentationConfig

var _presented_count: int = 0
var _home_page: Control
var _level_page: Control
var _tower_page: Control
var _hero_page: Control
var _star_label: Label
var _fragment_label: Label
var _backdrop: TextureRect
var _fallback: ColorRect
var _entry_buttons: Dictionary[StringName, Button] = {}
var _test_level_button: Button
var _quit_game_button: Button
var _quit_confirmation: ConfirmationDialog
var _quit_request_count: int = 0
var _tower_list: VBoxContainer
var _tower_list_group := ButtonGroup.new()
var _tower_details: Label
var _tower_feedback: Label
var _tower_action_row: HBoxContainer
var _tower_level_track: HBoxContainer
var _tower_current_effect: Label
var _tower_next_preview: Label
var _tower_confirmation: ConfirmationDialog
var _pending_tower_action: Callable
var _pending_focus_owner: Control
var _selected_tower_family_id: StringName
var _hero_list: VBoxContainer
var _hero_list_group := ButtonGroup.new()
var _hero_details: Label
var _hero_feedback: Label
var _hero_action_row: HBoxContainer
var _hero_squad_label: Label
var _core_details: Label
var _hero_branch: VBoxContainer
var _core_branch: VBoxContainer
var _hero_branch_button: Button
var _core_branch_button: Button
var _core_upgrade_button: Button
var _selected_hero_id: StringName
var _hero_page_mode: StringName = &"hero"
var _profile_revision: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if presentation_config == null or not presentation_config.has_valid_minimum_contract():
		push_error("LobbyPresentationConfig minimum contract is invalid.")
		return
	_build_layout()
	var profile_service: Node = _profile_service()
	if profile_service == null:
		push_error("Lobby requires PlayerProfileService.")
		return
	if not profile_service.profile_changed.is_connected(_on_profile_changed):
		profile_service.profile_changed.connect(_on_profile_changed)
	_on_profile_changed(profile_service.call("get_profile_snapshot") as Dictionary)
	_presented_count += 1
	lobby_presented.emit()


func get_lobby_snapshot() -> Dictionary:
	return {
		"presented_count": _presented_count,
		"star_text": _star_label.text if _star_label != null else "",
		"home_visible": _home_page.visible if _home_page != null else false,
		"level_visible": _level_page.visible if _level_page != null else false,
		"tower_visible": _tower_page.visible if _tower_page != null else false,
		"hero_visible": _hero_page.visible if _hero_page != null else false,
		"background_mode": &"image" if _backdrop != null and _backdrop.texture != null else &"fallback",
		"entry_enabled": _entry_enabled_snapshot(),
		"settings_disabled": _entry_buttons.get(&"settings") != null and (_entry_buttons[&"settings"] as Button).disabled,
		"test_level_path": _test_level_scene_path(),
		"selected_tower_family_id": _selected_tower_family_id,
		"selected_hero_id": _selected_hero_id,
		"hero_page_mode": _hero_page_mode,
		"hero_branch_visible": _hero_branch != null and _hero_branch.visible,
		"core_branch_visible": _core_branch != null and _core_branch.visible,
		"quit_button_visible": _quit_game_button != null and _quit_game_button.visible,
		"quit_confirmation_visible": _quit_confirmation != null and _quit_confirmation.visible,
		"quit_request_count": _quit_request_count,
	}


func set_test_star_balance(value: int) -> void:
	_apply_star_balance(maxi(0, value))


func show_test_level_page() -> void:
	if _home_page != null and _level_page != null and _tower_page != null and _hero_page != null:
		_home_page.visible = false
		_level_page.visible = true
		_tower_page.visible = false
		_hero_page.visible = false
		navigation_requested.emit(&"level")


func show_tower_page() -> void:
	if _home_page == null or _level_page == null or _tower_page == null or _hero_page == null:
		return
	_home_page.visible = false
	_level_page.visible = false
	_tower_page.visible = true
	_hero_page.visible = false
	_refresh_tower_page()
	navigation_requested.emit(&"tower")


func show_home_page() -> void:
	_home_page.visible = true
	_level_page.visible = false
	_tower_page.visible = false
	_hero_page.visible = false


func request_test_level() -> void:
	var level: LobbyTestLevelDefinition = presentation_config.test_levels[0]
	navigation_requested.emit(level.level_id)
	get_tree().change_scene_to_packed(level.target_scene)


func _build_layout() -> void:
	var root: Control = Control.new()
	root.name = "LobbyRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_fallback = ColorRect.new()
	_fallback.name = "LobbyFallbackBackdrop"
	_fallback.color = Color("27344d")
	_fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_fallback)
	_backdrop = TextureRect.new()
	_backdrop.name = "LobbyBackdrop"
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.texture = presentation_config.backdrop
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_backdrop)
	var tint: ColorRect = ColorRect.new()
	tint.name = "LobbyReadabilityTint"
	tint.color = Color(0.04, 0.08, 0.16, 0.34)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(tint)
	_build_header(root)
	_build_home(root)
	_build_level_page(root)
	_build_tower_page(root)
	_build_hero_page(root)
	_build_quit_confirmation()


func _build_header(root: Control) -> void:
	var header: MarginContainer = MarginContainer.new()
	header.name = "LobbyHeader"
	header.anchor_left = presentation_config.horizontal_margin_ratio
	header.anchor_right = 1.0 - presentation_config.horizontal_margin_ratio
	header.anchor_top = presentation_config.top_margin_ratio
	header.anchor_bottom = presentation_config.top_margin_ratio + 0.09
	root.add_child(header)
	var row: HBoxContainer = HBoxContainer.new()
	header.add_child(row)
	_star_label = Label.new()
	_star_label.name = "StarBalanceLabel"
	_star_label.add_theme_font_size_override("font_size", 28)
	_star_label.add_theme_color_override("font_color", Color("fff0a8"))
	row.add_child(_star_label)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var settings: Button = Button.new()
	settings.name = "settings"
	settings.text = presentation_config.settings_entry.label
	settings.disabled = true
	settings.tooltip_text = presentation_config.settings_entry.test_note
	row.add_child(settings)
	_entry_buttons[&"settings"] = settings


func _build_home(root: Control) -> void:
	_home_page = Control.new()
	_home_page.name = "LobbyHomePage"
	_home_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_home_page)
	var title: Label = Label.new()
	title.name = "LobbyTestNotice"
	title.text = "大厅测试呈现｜待正式美术替换"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = -210.0
	title.offset_right = 210.0
	title.offset_top = 84.0
	title.offset_bottom = 122.0
	_home_page.add_child(title)
	var entries: HBoxContainer = HBoxContainer.new()
	entries.name = "LobbyBottomEntries"
	entries.alignment = BoxContainer.ALIGNMENT_CENTER
	entries.add_theme_constant_override("separation", int(presentation_config.entry_gap))
	entries.anchor_left = presentation_config.horizontal_margin_ratio
	entries.anchor_right = 1.0 - presentation_config.horizontal_margin_ratio
	entries.anchor_top = 1.0 - presentation_config.bottom_margin_ratio - 0.08
	entries.anchor_bottom = 1.0 - presentation_config.bottom_margin_ratio
	_home_page.add_child(entries)
	for definition: LobbyEntryDefinition in presentation_config.entries:
		var button: Button = Button.new()
		button.name = String(definition.entry_id)
		button.text = definition.label
		button.custom_minimum_size = Vector2(presentation_config.entry_minimum_width, 56.0)
		button.disabled = not definition.enabled
		button.tooltip_text = definition.test_note
		if definition.entry_id == &"level" and definition.enabled:
			button.pressed.connect(show_test_level_page)
		elif definition.entry_id == &"tower" and definition.enabled:
			button.pressed.connect(show_tower_page)
		elif definition.entry_id == &"hero" and definition.enabled:
			button.pressed.connect(show_hero_page)
		entries.add_child(button)
		_entry_buttons[definition.entry_id] = button
	_quit_game_button = Button.new()
	_quit_game_button.name = "LobbyQuitGameButton"
	_quit_game_button.text = "退出游戏"
	_quit_game_button.custom_minimum_size = Vector2(presentation_config.entry_minimum_width, 56.0)
	_quit_game_button.pressed.connect(_on_quit_game_pressed)
	entries.add_child(_quit_game_button)


func _build_quit_confirmation() -> void:
	_quit_confirmation = ConfirmationDialog.new()
	_quit_confirmation.name = "LobbyQuitConfirmation"
	_quit_confirmation.title = "确认退出游戏"
	_quit_confirmation.dialog_text = "确认退出游戏？当前内存测试档案退出后不会保留。"
	_quit_confirmation.ok_button_text = "确认退出"
	_quit_confirmation.cancel_button_text = "取消"
	_quit_confirmation.confirmed.connect(_on_quit_game_confirmed)
	add_child(_quit_confirmation)


func _on_quit_game_pressed() -> void:
	if _quit_confirmation != null:
		_quit_confirmation.popup_centered(Vector2i(440, 180))


func _on_quit_game_confirmed() -> void:
	_quit_request_count += 1
	lobby_exit_requested.emit()
	if get_tree() != null:
		get_tree().quit()


func _build_level_page(root: Control) -> void:
	_level_page = VBoxContainer.new()
	_level_page.name = "LobbyTestLevelPage"
	_level_page.alignment = BoxContainer.ALIGNMENT_CENTER
	_level_page.set_anchors_preset(Control.PRESET_CENTER)
	_level_page.offset_left = -180.0
	_level_page.offset_right = 180.0
	_level_page.offset_top = -95.0
	_level_page.offset_bottom = 95.0
	_level_page.visible = false
	root.add_child(_level_page)
	var label: Label = Label.new()
	label.text = "关卡｜测试入口"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 30)
	_level_page.add_child(label)
	_test_level_button = Button.new()
	_test_level_button.name = "ch01_test_level"
	_test_level_button.text = presentation_config.test_levels[0].label
	_test_level_button.custom_minimum_size = Vector2(260.0, 66.0)
	_test_level_button.pressed.connect(request_test_level)
	_level_page.add_child(_test_level_button)
	var back: Button = Button.new()
	back.text = "返回大厅"
	back.pressed.connect(show_home_page)
	_level_page.add_child(back)


func _build_tower_page(root: Control) -> void:
	_tower_page = MarginContainer.new()
	_tower_page.name = "LobbyTowerPage"
	_tower_page.anchor_left = presentation_config.horizontal_margin_ratio
	_tower_page.anchor_right = 1.0 - presentation_config.horizontal_margin_ratio
	_tower_page.anchor_top = 0.13
	_tower_page.anchor_bottom = 0.96
	_tower_page.visible = false
	root.add_child(_tower_page)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	_tower_page.add_child(columns)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(240, 0)
	columns.add_child(left)
	var title := Label.new()
	title.text = "塔系统｜流程测试"
	title.add_theme_font_size_override("font_size", 25)
	left.add_child(title)
	_fragment_label = Label.new()
	left.add_child(_fragment_label)
	_tower_list = VBoxContainer.new()
	left.add_child(_tower_list)
	var back := Button.new()
	back.text = "返回大厅"
	back.pressed.connect(show_home_page)
	left.add_child(back)
	var right_scroll := ScrollContainer.new()
	right_scroll.name = "TowerDetailsScroll"
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	columns.add_child(right_scroll)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.add_child(right)
	var summary_title := Label.new()
	summary_title.name = "TowerSelectionSectionTitle"
	summary_title.text = "1｜已选塔与局外成长"
	summary_title.add_theme_font_size_override("font_size", 22)
	right.add_child(summary_title)
	_tower_details = Label.new()
	_tower_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tower_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tower_details.add_theme_font_size_override("font_size", 20)
	right.add_child(_tower_details)
	var progression_title := Label.new()
	progression_title.name = "TowerProgressionSectionTitle"
	progression_title.text = "2｜局内等级节点（由局外上限决定）"
	progression_title.add_theme_font_size_override("font_size", 20)
	right.add_child(progression_title)
	_tower_level_track = HBoxContainer.new()
	_tower_level_track.name = "TowerMetaLevelTrack"
	_tower_level_track.add_theme_constant_override("separation", 7)
	right.add_child(_tower_level_track)
	var effects_title := Label.new()
	effects_title.name = "TowerEffectsSectionTitle"
	effects_title.text = "3｜当前效果与下一节点预览"
	effects_title.add_theme_font_size_override("font_size", 20)
	right.add_child(effects_title)
	var preview_columns := HBoxContainer.new()
	preview_columns.add_theme_constant_override("separation", 16)
	right.add_child(preview_columns)
	_tower_current_effect = Label.new()
	_tower_current_effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tower_current_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_columns.add_child(_tower_current_effect)
	_tower_next_preview = Label.new()
	_tower_next_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tower_next_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_columns.add_child(_tower_next_preview)
	var action_title := Label.new()
	action_title.name = "TowerActionSectionTitle"
	action_title.text = "4｜局外操作与消耗"
	action_title.add_theme_font_size_override("font_size", 20)
	right.add_child(action_title)
	_tower_action_row = HBoxContainer.new()
	_tower_action_row.add_theme_constant_override("separation", 10)
	right.add_child(_tower_action_row)
	_tower_feedback = Label.new()
	_tower_feedback.name = "TowerFeedbackRegion"
	_tower_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_tower_feedback)
	_tower_confirmation = ConfirmationDialog.new()
	_tower_confirmation.title = "确认塔系统操作"
	_tower_confirmation.confirmed.connect(_on_tower_action_confirmed)
	_tower_confirmation.canceled.connect(_on_tower_action_canceled)
	add_child(_tower_confirmation)


func _apply_star_balance(value: int) -> void:
	if _star_label != null:
		_star_label.text = "★  %d" % value


func _profile_service() -> Node:
	return get_node_or_null("/root/PlayerProfileService")


func _on_profile_changed(snapshot: Dictionary) -> void:
	_profile_revision = int(snapshot.get("profile_revision", -1))
	_apply_star_balance(int(snapshot.get("star_balance", 0)))
	if _fragment_label != null:
		_fragment_label.text = "通用碎片：%d" % int(snapshot.get("universal_fragment_balance", 0))
	if _tower_page != null and _tower_page.visible:
		_refresh_tower_page()
	if _hero_page != null and _hero_page.visible:
		_refresh_hero_page()


func _refresh_tower_page() -> void:
	var service: Node = _profile_service()
	if service == null:
		return
	var catalog: TowerMetaCatalog = service.call("get_catalog") as TowerMetaCatalog
	if catalog == null:
		return
	for child: Node in _tower_list.get_children():
		child.queue_free()
	if _selected_tower_family_id.is_empty() and not catalog.families.is_empty():
		_selected_tower_family_id = catalog.families[0].tower_family_id
	for family: TowerMetaFamilyDefinition in catalog.families:
		var state: Dictionary = service.call("get_tower_state", family.tower_family_id) as Dictionary
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = _tower_list_group
		button.set_meta("tower_family_id", family.tower_family_id)
		button.text = "%s  %s" % ["✓" if bool(state.get("unlocked", false)) else "🔒", family.display_name]
		button.button_pressed = family.tower_family_id == _selected_tower_family_id
		button.pressed.connect(_select_tower_family.bind(family.tower_family_id))
		_tower_list.add_child(button)
	_refresh_selected_tower()


func _select_tower_family(family_id: StringName) -> void:
	_selected_tower_family_id = family_id
	var service: Node = _profile_service()
	var catalog: TowerMetaCatalog = service.call("get_catalog") as TowerMetaCatalog if service != null else null
	var family: TowerMetaFamilyDefinition = catalog.get_family(family_id) if catalog != null else null
	_tower_feedback.text = "已选择：%s" % (family.display_name if family != null else family_id)
	for child: Node in _tower_list.get_children():
		if child is Button:
			(child as Button).button_pressed = child.get_meta("tower_family_id", StringName()) == family_id
	_refresh_selected_tower()


func _refresh_selected_tower() -> void:
	var service: Node = _profile_service()
	var catalog: TowerMetaCatalog = service.call("get_catalog") as TowerMetaCatalog
	var family: TowerMetaFamilyDefinition = catalog.get_family(_selected_tower_family_id) if catalog != null else null
	if family == null:
		return
	var snapshot: Dictionary = service.call("get_profile_snapshot") as Dictionary
	var state: Dictionary = service.call("get_tower_state", family.tower_family_id) as Dictionary
	var form_id: StringName = state.get("current_form_id", family.base_form_id) as StringName
	var level: int = int((state.get("meta_levels", {}) as Dictionary).get(form_id, 1))
	var form: TowerMetaFormDefinition = family.get_form(form_id)
	var unlock_label: String = "通用碎片" if family.unlock_type == "FRAGMENT" else "默认激活"
	var maximum_level: int = form.levels.size() if form != null else 0
	_tower_details.text = "%s\n当前形态：%s\n局外等级：Lv%d / %d\n局内等级上限：Lv%d\n解锁方式：%s\n测试资源｜星星：%d｜通用碎片：%d\n\n%s" % [
		family.display_name, form.display_name if form != null else form_id, level, maximum_level, level, unlock_label,
		int(snapshot.get("star_balance", 0)), int(snapshot.get("universal_fragment_balance", 0)),
		_progression_summary(form),
	]
	_refresh_level_track(form, level)
	_tower_current_effect.text = "当前已解锁\n%s" % (_level_effect_summary(form.levels[level - 1]) if form != null and level > 0 and level <= form.levels.size() else "内容待设计")
	_tower_next_preview.text = "下一节点\n%s" % ("%s\n%s\n局外消耗：星星 %d｜局内消耗：免疫 %d" % [form.levels[level].display_name, _level_effect_summary(form.levels[level]), form.levels[level].star_cost, form.levels[level].battle_immunity_cost] if form != null and level < form.levels.size() else "已达当前形态最高等级")
	for child: Node in _tower_action_row.get_children():
		child.queue_free()
	if not bool(state.get("unlocked", false)):
		_add_tower_action("解锁（碎片 %d）" % family.fragment_cost, _request_unlock)
		return
	if form != null and level < form.levels.size():
		_add_tower_action("升级到 Lv%d（星星 %d）" % [level + 1, form.levels[level].star_cost], _request_upgrade)
	if form_id == family.base_form_id and level >= family.promotion_unlock_level:
		for promotion_form: TowerMetaFormDefinition in family.forms:
			if promotion_form != null and promotion_form.promotion_target:
				_add_tower_action("转职 %s（星星 %d）" % [promotion_form.display_name, family.promotion_cost], _request_promotion.bind(promotion_form.form_id))
	elif form_id != family.base_form_id:
		_add_tower_action("重置转职（星星 %d）" % family.promotion_reset_cost, _request_promotion_reset)


func _add_tower_action(label_text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label_text
	button.disabled = _pending_tower_action.is_valid()
	button.pressed.connect(_queue_tower_action.bind(label_text, action, button))
	_tower_action_row.add_child(button)


func _refresh_level_track(form: TowerMetaFormDefinition, current_level: int) -> void:
	for child: Node in _tower_level_track.get_children():
		child.queue_free()
	if form == null:
		return
	for definition: TowerMetaLevelDefinition in form.levels:
		var node := Button.new()
		node.text = "Lv%d\n%s" % [definition.level, "当前" if definition.level <= current_level else "预览"]
		node.tooltip_text = "%s\n%s\n%s" % ["已解锁" if definition.level <= current_level else "未到达", definition.display_name, _level_effect_summary(definition)]
		node.disabled = true
		node.custom_minimum_size = Vector2(88, 58)
		if definition.level == current_level:
			node.add_theme_color_override("font_disabled_color", Color("ffd35a"))
		_tower_level_track.add_child(node)


func _progression_summary(form: TowerMetaFormDefinition) -> String:
	if form == null:
		return "成长结构待配置"
	var lines: PackedStringArray = []
	for definition: TowerMetaLevelDefinition in form.levels:
		if definition.node_kind == "main_route_choice":
			lines.append("Lv%d：%d 条主路线" % [definition.level, definition.choice_options.size()])
		elif definition.node_kind == "within_route_choice":
			lines.append("Lv%d：路线内选择" % definition.level)
		elif definition.node_kind == "final":
			lines.append("Lv%d：最终强化" % definition.level)
	return "\n".join(lines) if not lines.is_empty() else "成长节点由当前形态配置驱动"


func _level_effect_summary(definition: TowerMetaLevelDefinition) -> String:
	if definition == null:
		return "未配置"
	var labels: PackedStringArray = []
	for effect: TowerMetaEffectDefinition in definition.common_effects:
		labels.append(effect.display_name)
	for effect: TowerMetaEffectDefinition in definition.route_effects:
		labels.append("路线：%s" % effect.display_name)
	for option: TowerMetaChoiceOptionDefinition in definition.choice_options:
		var option_effects: PackedStringArray = []
		for effect: TowerMetaEffectDefinition in option.choice_effects:
			option_effects.append(effect.display_name)
		labels.append("%s%s" % [option.display_name, "（%s）" % "、".join(option_effects) if not option_effects.is_empty() else ""])
	if not definition.promotion_unlocks.is_empty():
		labels.append("解锁转职：%s" % " / ".join(definition.promotion_unlocks))
	return "\n".join(labels) if not labels.is_empty() else "该节点仅推进等级；效果待未来配置"


func _queue_tower_action(label_text: String, action: Callable, trigger: Control) -> void:
	if _pending_tower_action.is_valid() or not action.is_valid():
		return
	_pending_tower_action = action
	_pending_focus_owner = trigger
	_tower_confirmation.dialog_text = "%s\n测试数值；确认后由玩家档案统一事务处理。" % label_text
	_tower_confirmation.popup_centered(Vector2i(420, 170))
	for child: Node in _tower_action_row.get_children():
		if child is Button:
			(child as Button).disabled = true


func _on_tower_action_confirmed() -> void:
	var action: Callable = _pending_tower_action
	_pending_tower_action = Callable()
	_pending_focus_owner = null
	if action.is_valid():
		action.call()
	_refresh_selected_tower()


func _on_tower_action_canceled() -> void:
	_pending_tower_action = Callable()
	if _pending_focus_owner != null and is_instance_valid(_pending_focus_owner):
		_pending_focus_owner.grab_focus()
	_pending_focus_owner = null
	_tower_feedback.text = "操作已取消；未扣除资源"
	_refresh_selected_tower()


func _request_unlock() -> void:
	_show_operation_result(_profile_service().call("request_unlock", _selected_tower_family_id, _profile_revision) as ProfileOperationResult)


func _request_upgrade() -> void:
	_show_operation_result(_profile_service().call("request_meta_upgrade", _selected_tower_family_id, _profile_revision) as ProfileOperationResult)


func _request_promotion(target_form_id: StringName) -> void:
	_show_operation_result(_profile_service().call("request_promotion", _selected_tower_family_id, target_form_id, _profile_revision) as ProfileOperationResult)


func _request_promotion_reset() -> void:
	_show_operation_result(_profile_service().call("request_promotion_reset", _selected_tower_family_id, _profile_revision) as ProfileOperationResult)


func _show_operation_result(result: ProfileOperationResult) -> void:
	if result == null:
		_tower_feedback.text = "操作失败：无结果"
	else:
		_tower_feedback.text = "操作成功" if result.success else "操作失败：%s" % result.reason


func _entry_enabled_snapshot() -> Dictionary:
	var result: Dictionary = {}
	for key: StringName in _entry_buttons:
		if key != &"settings":
			result[key] = not (_entry_buttons[key] as Button).disabled
	return result


func _test_level_scene_path() -> String:
	if presentation_config == null or presentation_config.test_levels.is_empty() or presentation_config.test_levels[0].target_scene == null:
		return ""
	return presentation_config.test_levels[0].target_scene.resource_path

func show_hero_page() -> void:
	if _home_page == null or _level_page == null or _tower_page == null or _hero_page == null:
		return
	_home_page.visible = false
	_level_page.visible = false
	_tower_page.visible = false
	_hero_page.visible = true
	_refresh_hero_page()
	navigation_requested.emit(&"hero")


func _build_hero_page(root: Control) -> void:
	_hero_page = MarginContainer.new()
	_hero_page.name = "LobbyHeroCorePage"
	_hero_page.anchor_left = presentation_config.horizontal_margin_ratio
	_hero_page.anchor_right = 1.0 - presentation_config.horizontal_margin_ratio
	_hero_page.anchor_top = 0.13
	_hero_page.anchor_bottom = 0.96
	_hero_page.visible = false
	root.add_child(_hero_page)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	_hero_page.add_child(columns)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(250.0, 0.0)
	columns.add_child(left)
	var title := Label.new()
	title.text = "英雄／CORE｜流程测试"
	title.add_theme_font_size_override("font_size", 25)
	left.add_child(title)
	_hero_squad_label = Label.new()
	_hero_squad_label.name = "HeroSquadSummary"
	_hero_squad_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_hero_squad_label)
	_hero_list = VBoxContainer.new()
	_hero_list.name = "HeroDefinitionList"
	left.add_child(_hero_list)
	var back := Button.new()
	back.text = "返回大厅"
	back.pressed.connect(show_home_page)
	left.add_child(back)
	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(right_scroll)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.add_child(right)
	var branch_row := HBoxContainer.new()
	branch_row.name = "HeroCoreBranchSelector"
	branch_row.add_theme_constant_override("separation", 9)
	right.add_child(branch_row)
	_hero_branch_button = Button.new()
	_hero_branch_button.name = "HeroBranchButton"
	_hero_branch_button.text = "HERO｜英雄"
	_hero_branch_button.pressed.connect(_show_hero_branch)
	branch_row.add_child(_hero_branch_button)
	_core_branch_button = Button.new()
	_core_branch_button.name = "CoreBranchButton"
	_core_branch_button.text = "CORE｜主城"
	_core_branch_button.pressed.connect(_show_core_branch)
	branch_row.add_child(_core_branch_button)
	_hero_branch = VBoxContainer.new()
	_hero_branch.name = "LobbyHeroBranch"
	_hero_branch.add_theme_constant_override("separation", 8)
	right.add_child(_hero_branch)
	var hero_section := Label.new()
	hero_section.text = "英雄配置、成长与编组"
	hero_section.add_theme_font_size_override("font_size", 22)
	_hero_branch.add_child(hero_section)
	_hero_details = Label.new()
	_hero_details.name = "HeroDetails"
	_hero_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hero_details.add_theme_font_size_override("font_size", 19)
	_hero_branch.add_child(_hero_details)
	_hero_action_row = HBoxContainer.new()
	_hero_action_row.name = "HeroActionRequests"
	_hero_action_row.add_theme_constant_override("separation", 9)
	_hero_branch.add_child(_hero_action_row)
	_core_branch = VBoxContainer.new()
	_core_branch.name = "LobbyCoreBranch"
	_core_branch.add_theme_constant_override("separation", 8)
	right.add_child(_core_branch)
	var core_section := Label.new()
	core_section.text = "CORE（主城）下一次运行投影"
	core_section.add_theme_font_size_override("font_size", 22)
	_core_branch.add_child(core_section)
	_core_details = Label.new()
	_core_details.name = "CoreProjectionDetails"
	_core_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_core_branch.add_child(_core_details)
	_core_upgrade_button = Button.new()
	_core_upgrade_button.name = "CoreUpgradeRequest"
	_core_upgrade_button.text = "CORE 星星升级（流程测试）"
	_core_upgrade_button.pressed.connect(_request_core_upgrade)
	_core_branch.add_child(_core_upgrade_button)
	var deferred := Label.new()
	deferred.text = "碎片转星星／重置交易：参数未定，当前不可执行。"
	deferred.add_theme_color_override("font_color", Color("aab7cc"))
	_core_branch.add_child(deferred)
	_hero_feedback = Label.new()
	_hero_feedback.name = "HeroOperationFeedback"
	_hero_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_hero_feedback)
	_refresh_hero_core_branch_visibility()


func _refresh_hero_page() -> void:
	var service: Node = _profile_service()
	var catalog: HeroSystemCatalog = service.call("get_hero_catalog") as HeroSystemCatalog if service != null else null
	if catalog == null:
		return
	for child: Node in _hero_list.get_children():
		child.queue_free()
	if _selected_hero_id.is_empty() and not catalog.heroes.is_empty():
		_selected_hero_id = catalog.heroes[0].hero_id
	for hero: HeroDefinition in catalog.heroes:
		var state: Dictionary = service.call("get_hero_state", hero.hero_id) as Dictionary
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = _hero_list_group
		button.button_pressed = hero.hero_id == _selected_hero_id
		button.text = "%s %s%s" % ["✓" if bool(state.get("activated", false)) else "🔒", hero.display_name, "（流程测试）" if hero.workflow_test else ""]
		button.pressed.connect(_select_hero.bind(hero.hero_id))
		_hero_list.add_child(button)
	_refresh_selected_hero()
	_refresh_core_branch()


func _select_hero(hero_id: StringName) -> void:
	_selected_hero_id = hero_id
	_refresh_selected_hero()


func _refresh_selected_hero() -> void:
	var service: Node = _profile_service()
	var catalog: HeroSystemCatalog = service.call("get_hero_catalog") as HeroSystemCatalog if service != null else null
	var hero: HeroDefinition = catalog.get_hero(_selected_hero_id) if catalog != null else null
	if hero == null:
		return
	var snapshot: Dictionary = service.call("get_profile_snapshot") as Dictionary
	var state: Dictionary = service.call("get_hero_state", hero.hero_id) as Dictionary
	var level: int = int(state.get("level", 1))
	var level_definition: HeroLevelDefinition = hero.get_level_definition(level)
	var squad: Array[StringName] = service.call("get_squad_hero_ids") as Array[StringName]
	var squad_labels: PackedStringArray = []
	for squad_hero_id: StringName in squad:
		var squad_hero: HeroDefinition = catalog.get_hero(squad_hero_id)
		squad_labels.append(squad_hero.display_name if squad_hero != null else String(squad_hero_id))
	_hero_squad_label.text = "五槽编组（顺序即运行候选顺序）\n%s" % (" → ".join(squad_labels) if not squad_labels.is_empty() else "当前无英雄")
	_hero_details.text = "%s%s\n状态：%s｜星级 Lv%d / %d\n专属碎片：%d｜通用碎片：%d｜星星：%d\n派遣费用：免疫 %d（首次与再次相同）\n下一次运行：由不可变 HeroRunSnapshot（英雄单局快照）投影；当前仅允许编组第一位进入单英雄运行。\n%s" % [hero.display_name, "（流程测试配置，非正式英雄）" if hero.workflow_test else "（首批唯一正式英雄）", "已激活" if bool(state.get("activated", false)) else "未激活", level, hero.levels.size(), int(state.get("exclusive_fragments", 0)), int(snapshot.get("universal_fragment_balance", 0)), int(snapshot.get("star_balance", 0)), hero.dispatch_cost, level_definition.display_name if level_definition != null else "等级配置缺失"]
	for child: Node in _hero_action_row.get_children():
		child.queue_free()
	if not bool(state.get("activated", false)):
		_add_hero_action("激活（专属＋通用 1:1）", _request_hero_activation)
	else:
		if hero.get_level_definition(level + 1) != null:
			_add_hero_action("星星升级", _request_hero_upgrade)
		if not squad.has(hero.hero_id):
			_add_hero_action("加入编组", _request_add_selected_hero_to_squad)
		else:
			_add_hero_action("移出编组", _request_remove_selected_hero_from_squad)
			_add_hero_action("前移", _request_move_selected_hero_earlier)
			_add_hero_action("后移", _request_move_selected_hero_later)


func _show_hero_branch() -> void:
	_hero_page_mode = &"hero"
	_refresh_hero_core_branch_visibility()


func _show_core_branch() -> void:
	_hero_page_mode = &"core"
	_refresh_hero_core_branch_visibility()


func _refresh_hero_core_branch_visibility() -> void:
	if _hero_branch != null:
		_hero_branch.visible = _hero_page_mode == &"hero"
	if _core_branch != null:
		_core_branch.visible = _hero_page_mode == &"core"
	if _hero_branch_button != null:
		_hero_branch_button.disabled = _hero_page_mode == &"hero"
	if _core_branch_button != null:
		_core_branch_button.disabled = _hero_page_mode == &"core"


func _refresh_core_branch() -> void:
	var service: Node = _profile_service()
	var catalog: HeroSystemCatalog = service.call("get_hero_catalog") as HeroSystemCatalog if service != null else null
	if service == null or catalog == null or _core_details == null:
		return
	var core_level: int = service.call("get_core_level") as int
	var core: CoreLevelDefinition = catalog.get_core_level(core_level)
	var next_core: CoreLevelDefinition = catalog.get_core_level(core_level + 1)
	var run_profile: Ch01RunProfile = load("res://ch01_run_profile.tres") as Ch01RunProfile
	var appearance_reference: StringName = run_profile.resolve_core_appearance_reference() if run_profile != null else &"missing"
	_core_details.text = "共享等级：Lv%d\n当前 Max HP 投影加成：%d\n当前测试关卡外观区间：%s（流程测试占位，非正式美术）\n%s\n外观由关卡区间自动解析，玩家没有换肤入口。" % [core_level, core.max_hp_bonus if core != null else 0, appearance_reference, "下一等级消耗星星 %d" % next_core.star_cost if next_core != null else "已达当前流程测试等级上限"]
	if _core_upgrade_button != null:
		_core_upgrade_button.disabled = next_core == null


func _add_hero_action(label_text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label_text
	button.pressed.connect(action)
	_hero_action_row.add_child(button)


func _show_hero_operation_result(result: HeroProfileOperationResult) -> void:
	_hero_feedback.text = "操作成功" if result != null and result.success else "操作失败：%s" % (result.reason if result != null else "无结果")
	_refresh_hero_page()


func _request_hero_activation() -> void:
	_show_hero_operation_result(_profile_service().call("request_hero_activation", _selected_hero_id, _profile_revision) as HeroProfileOperationResult)


func _request_hero_upgrade() -> void:
	_show_hero_operation_result(_profile_service().call("request_hero_upgrade", _selected_hero_id, _profile_revision) as HeroProfileOperationResult)


func _request_add_selected_hero_to_squad() -> void:
	var squad: Array[StringName] = _profile_service().call("get_squad_hero_ids") as Array[StringName]
	squad.append(_selected_hero_id)
	_request_hero_squad(squad)


func _request_remove_selected_hero_from_squad() -> void:
	var squad: Array[StringName] = _profile_service().call("get_squad_hero_ids") as Array[StringName]
	squad.erase(_selected_hero_id)
	_request_hero_squad(squad)


func _request_move_selected_hero_earlier() -> void:
	var squad: Array[StringName] = _profile_service().call("get_squad_hero_ids") as Array[StringName]
	var index: int = squad.find(_selected_hero_id)
	if index > 0:
		var previous: StringName = squad[index - 1]
		squad[index - 1] = _selected_hero_id
		squad[index] = previous
	_request_hero_squad(squad)


func _request_move_selected_hero_later() -> void:
	var squad: Array[StringName] = _profile_service().call("get_squad_hero_ids") as Array[StringName]
	var index: int = squad.find(_selected_hero_id)
	if index >= 0 and index < squad.size() - 1:
		var following: StringName = squad[index + 1]
		squad[index + 1] = _selected_hero_id
		squad[index] = following
	_request_hero_squad(squad)


func _request_hero_squad(squad: Array[StringName]) -> void:
	_show_hero_operation_result(_profile_service().call("request_hero_squad", squad, _profile_revision) as HeroProfileOperationResult)


func _request_core_upgrade() -> void:
	_show_hero_operation_result(_profile_service().call("request_core_upgrade", _profile_revision) as HeroProfileOperationResult)

