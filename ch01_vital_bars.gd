class_name Ch01VitalBars
extends Node2D

## Presentation-only world bars. The owning runtime supplies current HP and
## armor values; this node never resolves damage or owns combat state.

const HEALTH_TRACK_COLOR: Color = Color(0.07, 0.08, 0.12, 0.90)
const HEALTH_FILL_COLOR: Color = Color(0.36, 0.92, 0.49, 0.96)
const ARMOR_TRACK_COLOR: Color = Color(0.05, 0.10, 0.17, 0.92)
const ARMOR_FILL_COLOR: Color = Color(0.27, 0.68, 0.98, 0.96)
const OUTLINE_COLOR: Color = Color(0.01, 0.02, 0.04, 0.92)
const BAR_HEIGHT_PX: float = 6.0
const ARMOR_HEIGHT_PX: float = 5.0
const BAR_GAP_PX: float = 2.0

var _max_health: int = 0
var _current_health: int = 0
var _armor_max: int = 0
var _current_armor: int = 0
var _width_px: float = 64.0


func configure(max_health: int, armor_max: int, width_px: float = 64.0) -> bool:
	if max_health <= 0 or armor_max < 0 or not is_finite(width_px) or width_px <= 0.0:
		visible = false
		return false
	_max_health = max_health
	_current_health = max_health
	_armor_max = armor_max
	_current_armor = armor_max
	_width_px = width_px
	visible = true
	queue_redraw()
	return true


func set_values(current_health: int, current_armor: int) -> bool:
	if _max_health <= 0 or _armor_max < 0:
		visible = false
		return false
	_current_health = clampi(current_health, 0, _max_health)
	_current_armor = clampi(current_armor, 0, _armor_max)
	queue_redraw()
	return true


func has_armor_bar() -> bool:
	return _armor_max > 0


func get_health_ratio() -> float:
	return float(_current_health) / float(_max_health) if _max_health > 0 else 0.0


func get_armor_ratio() -> float:
	return float(_current_armor) / float(_armor_max) if _armor_max > 0 else 0.0


func _draw() -> void:
	if not visible or _max_health <= 0:
		return
	var left: float = -_width_px * 0.5
	var health_y: float = 0.0
	if has_armor_bar():
		var armor_rect: Rect2 = Rect2(left, -(ARMOR_HEIGHT_PX + BAR_GAP_PX), _width_px, ARMOR_HEIGHT_PX)
		draw_rect(armor_rect.grow(1.0), OUTLINE_COLOR, true)
		draw_rect(armor_rect, ARMOR_TRACK_COLOR, true)
		draw_rect(Rect2(armor_rect.position, Vector2(armor_rect.size.x * get_armor_ratio(), armor_rect.size.y)), ARMOR_FILL_COLOR, true)
	var health_rect: Rect2 = Rect2(left, health_y, _width_px, BAR_HEIGHT_PX)
	draw_rect(health_rect.grow(1.0), OUTLINE_COLOR, true)
	draw_rect(health_rect, HEALTH_TRACK_COLOR, true)
	draw_rect(Rect2(health_rect.position, Vector2(health_rect.size.x * get_health_ratio(), health_rect.size.y)), HEALTH_FILL_COLOR, true)

