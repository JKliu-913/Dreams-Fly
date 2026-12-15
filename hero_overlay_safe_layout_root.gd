class_name HeroOverlaySafeLayoutRoot
extends Control

## Geometry-only owner for the Hero workflow-test overlay. Content owners report
## their combined minimum sizes; runtime state remains outside this layout tree.

const OUTER_MARGIN: int = 12
const REGION_GAP: int = 8
const SQUAD_EMPTY_HEIGHT_FLOOR: float = 88.0

var _hud_region: Control
var _skill_region: Control
var _detail_region: Control
var _squad_region: Control
var _content_minimum_sizes: Dictionary[StringName, Vector2] = {}
var _layout_update_pending: bool = false
var _layout_snapshot_pending: bool = false
var _layout_contract_ready: bool = false
var _layout_contract_failure_reason: StringName = &"awaiting_content_reports"
var _layout_generation: int = 0
var _required_top_width: float = 0.0
var _required_height: float = 0.0
var _available_size: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_regions()
	resized.connect(_queue_layout_contract_snapshot)


func get_hud_region() -> Control:
	return _hud_region


func get_outer_margin() -> int:
	return OUTER_MARGIN


func get_skill_region() -> Control:
	return _skill_region


func get_detail_region() -> Control:
	return _detail_region


func get_squad_region() -> Control:
	return _squad_region


func report_hud_content_minimum_size(content_minimum_size: Vector2) -> void:
	_report_content_minimum_size(&"hud", content_minimum_size)


func report_skill_content_minimum_size(content_minimum_size: Vector2) -> void:
	_report_content_minimum_size(&"skill", content_minimum_size)


func report_detail_content_minimum_size(content_minimum_size: Vector2) -> void:
	_report_content_minimum_size(&"detail", content_minimum_size)


func report_squad_content_minimum_size(content_minimum_size: Vector2) -> void:
	_report_content_minimum_size(&"squad", content_minimum_size)


func get_squad_content_minimum_size() -> Vector2:
	return _content_minimum_sizes.get(&"squad", Vector2.ZERO) as Vector2


func get_layout_contract_snapshot() -> Dictionary:
	return {
		"layout_contract_ready": _layout_contract_ready,
		"failure_reason": _layout_contract_failure_reason,
		"generation": _layout_generation,
		"content_minimum_sizes": _content_minimum_sizes.duplicate(),
		"available_size": _available_size,
		"required_top_width": _required_top_width,
		"required_height": _required_height,
		"regions": {
			"hud": _get_control_rect_snapshot(_hud_region),
			"skill": _get_control_rect_snapshot(_skill_region),
			"detail": _get_control_rect_snapshot(_detail_region),
			"squad": _get_control_rect_snapshot(_squad_region),
		},
	}


func _report_content_minimum_size(region_id: StringName, content_minimum_size: Vector2) -> void:
	var sanitized_minimum := _sanitize_minimum_size(content_minimum_size)
	if sanitized_minimum == Vector2.INF:
		_layout_contract_ready = false
		_layout_contract_failure_reason = &"invalid_content_minimum_size"
		return
	var previous_minimum: Vector2 = _content_minimum_sizes.get(region_id, Vector2.ZERO) as Vector2
	if sanitized_minimum.is_equal_approx(previous_minimum):
		return
	_content_minimum_sizes[region_id] = sanitized_minimum
	_queue_layout_minimum_update()


func _sanitize_minimum_size(value: Vector2) -> Vector2:
	if not value.is_finite():
		return Vector2.INF
	return Vector2(ceilf(maxf(value.x, 0.0)), ceilf(maxf(value.y, 0.0)))


func _build_regions() -> void:
	var outer := MarginContainer.new()
	outer.name = "HeroOverlaySafeMargin"
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_theme_constant_override("margin_left", OUTER_MARGIN)
	outer.add_theme_constant_override("margin_top", OUTER_MARGIN)
	outer.add_theme_constant_override("margin_right", OUTER_MARGIN)
	outer.add_theme_constant_override("margin_bottom", OUTER_MARGIN)
	add_child(outer)

	var stack := VBoxContainer.new()
	stack.name = "HeroOverlaySafeStack"
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", REGION_GAP)
	outer.add_child(stack)

	var top_row := HBoxContainer.new()
	top_row.name = "HeroOverlayTopSafeRow"
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", REGION_GAP)
	stack.add_child(top_row)

	_hud_region = Control.new()
	_hud_region.name = "HeroOverlayHudReservation"
	_hud_region.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(_hud_region)

	var map_flexible := Control.new()
	map_flexible.name = "HeroOverlayMapInputFlexibleRegion"
	map_flexible.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_flexible.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(map_flexible)

	_skill_region = Control.new()
	_skill_region.name = "HeroSkillWorkflowRegion"
	_skill_region.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(_skill_region)

	var map_vertical_flexible := Control.new()
	map_vertical_flexible.name = "HeroOverlayMapInputFlexibleRegionVertical"
	map_vertical_flexible.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_vertical_flexible.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(map_vertical_flexible)

	var detail_row := HBoxContainer.new()
	detail_row.name = "HeroOverlayDetailRow"
	detail_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_row.add_theme_constant_override("separation", REGION_GAP)
	stack.add_child(detail_row)

	var detail_left_flexible := Control.new()
	detail_left_flexible.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_left_flexible.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_row.add_child(detail_left_flexible)

	_detail_region = Control.new()
	_detail_region.name = "HeroRunDetailRegion"
	_detail_region.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_row.add_child(_detail_region)

	var detail_right_flexible := Control.new()
	detail_right_flexible.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_right_flexible.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_row.add_child(detail_right_flexible)

	_squad_region = Control.new()
	_squad_region.name = "HeroSquadSelectionRegion"
	_squad_region.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_squad_region)

	for region: Control in [_hud_region, _skill_region, _detail_region, _squad_region]:
		region.resized.connect(_queue_layout_contract_snapshot)


func _queue_layout_minimum_update() -> void:
	if _layout_update_pending:
		return
	_layout_update_pending = true
	call_deferred("_apply_layout_minimum_update")


func _apply_layout_minimum_update() -> void:
	_layout_update_pending = false
	if not _has_complete_content_reports():
		_layout_contract_ready = false
		_layout_contract_failure_reason = &"awaiting_content_reports"
		return
	if not _regions_are_valid():
		_layout_contract_ready = false
		_layout_contract_failure_reason = &"layout_regions_unavailable"
		return

	var hud_minimum := _content_minimum_sizes[&"hud"] as Vector2
	var skill_minimum := _content_minimum_sizes[&"skill"] as Vector2
	var detail_minimum := _content_minimum_sizes[&"detail"] as Vector2
	var squad_content_minimum := _content_minimum_sizes[&"squad"] as Vector2
	var squad_minimum := Vector2(squad_content_minimum.x, maxf(SQUAD_EMPTY_HEIGHT_FLOOR, squad_content_minimum.y))

	_hud_region.custom_minimum_size = hud_minimum
	_skill_region.custom_minimum_size = skill_minimum
	_detail_region.custom_minimum_size = detail_minimum
	_squad_region.custom_minimum_size = squad_minimum
	_layout_generation += 1
	_queue_layout_contract_snapshot()


func _has_complete_content_reports() -> bool:
	for region_id: StringName in [&"hud", &"skill", &"detail", &"squad"]:
		if not _content_minimum_sizes.has(region_id):
			return false
		var minimum_size: Vector2 = _content_minimum_sizes[region_id] as Vector2
		if not minimum_size.is_finite() or minimum_size.x < 0.0 or minimum_size.y < 0.0:
			return false
	return true


func _regions_are_valid() -> bool:
	return _hud_region != null and _skill_region != null and _detail_region != null and _squad_region != null and is_instance_valid(_hud_region) and is_instance_valid(_skill_region) and is_instance_valid(_detail_region) and is_instance_valid(_squad_region)


func _queue_layout_contract_snapshot() -> void:
	if _layout_snapshot_pending:
		return
	_layout_snapshot_pending = true
	call_deferred("_capture_layout_contract_snapshot")


func _capture_layout_contract_snapshot() -> void:
	_layout_snapshot_pending = false
	if not _has_complete_content_reports() or not _regions_are_valid():
		_layout_contract_ready = false
		_layout_contract_failure_reason = &"awaiting_content_reports"
		return

	var viewport_size := get_viewport_rect().size
	_available_size = viewport_size - Vector2(float(OUTER_MARGIN * 2), float(OUTER_MARGIN * 2))
	var hud_minimum := _content_minimum_sizes[&"hud"] as Vector2
	var skill_minimum := _content_minimum_sizes[&"skill"] as Vector2
	var detail_minimum := _content_minimum_sizes[&"detail"] as Vector2
	var squad_minimum := _squad_region.custom_minimum_size
	_required_top_width = hud_minimum.x + skill_minimum.x + float(REGION_GAP * 2)
	var top_height: float = maxf(hud_minimum.y, skill_minimum.y)
	_required_height = top_height + detail_minimum.y + squad_minimum.y + float(REGION_GAP * 3)

	if _available_size.x < 0.0 or _available_size.y < 0.0:
		_set_layout_contract_failure(&"negative_available_size")
		return
	if _required_top_width > _available_size.x or _required_height > _available_size.y:
		_set_layout_contract_failure(&"minimum_budget_exceeds_safe_viewport")
		return

	var viewport_rect := Rect2(Vector2.ZERO, viewport_size)
	var safe_rect := Rect2(Vector2(float(OUTER_MARGIN), float(OUTER_MARGIN)), _available_size)
	var hud_rect := _hud_region.get_global_rect()
	var skill_rect := _skill_region.get_global_rect()
	var detail_rect := _detail_region.get_global_rect()
	var squad_rect := _squad_region.get_global_rect()
	if not viewport_rect.encloses(hud_rect) or not viewport_rect.encloses(skill_rect) or not viewport_rect.encloses(detail_rect) or not viewport_rect.encloses(squad_rect):
		_set_layout_contract_failure(&"region_outside_viewport")
		return
	if not safe_rect.encloses(hud_rect) or not safe_rect.encloses(skill_rect) or not safe_rect.encloses(detail_rect) or not safe_rect.encloses(squad_rect):
		_set_layout_contract_failure(&"region_outside_safe_margin")
		return
	if skill_rect.end.x > viewport_rect.end.x - float(OUTER_MARGIN):
		_set_layout_contract_failure(&"skill_right_boundary_exceeded")
		return
	if detail_rect.end.y > squad_rect.position.y - float(REGION_GAP):
		_set_layout_contract_failure(&"detail_squad_gap_exceeded")
		return
	if _rects_overlap(hud_rect, skill_rect) or _rects_overlap(hud_rect, detail_rect) or _rects_overlap(hud_rect, squad_rect) or _rects_overlap(skill_rect, detail_rect) or _rects_overlap(skill_rect, squad_rect) or _rects_overlap(detail_rect, squad_rect):
		_set_layout_contract_failure(&"safe_regions_overlap")
		return
	_layout_contract_ready = true
	_layout_contract_failure_reason = &""


func _set_layout_contract_failure(reason: StringName) -> void:
	_layout_contract_ready = false
	_layout_contract_failure_reason = reason


func _rects_overlap(left: Rect2, right: Rect2) -> bool:
	return left.intersection(right).has_area()


func _get_control_rect_snapshot(control: Control) -> Dictionary:
	if control == null or not is_instance_valid(control):
		return {"valid": false}
	return {
		"valid": true,
		"rect": control.get_global_rect(),
		"minimum_size": control.custom_minimum_size,
	}

