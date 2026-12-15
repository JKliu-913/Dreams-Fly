class_name NeutralGrayboxBasicTower
extends Node2D

signal target_changed(target: Node2D)
signal ranged_attack_fired(target: Node2D, damage: int)
signal ranged_attack_hit(target: Node2D, damage: int)

@export var runtime_profile: NeutralBasicTowerProfile
@export var show_debug_range: bool = true

var _enabled: bool = true
var _cooldown_remaining: float = 0.0
var _current_target: Node2D
var _shot_target_position: Vector2 = Vector2.ZERO
var _shot_feedback_remaining: float = 0.0
var _last_attack_mode: StringName = &""


func _ready() -> void:
	queue_redraw()


func _process(delta: float) -> void:
	if _shot_feedback_remaining <= 0.0:
		return
	_shot_feedback_remaining = maxf(_shot_feedback_remaining - delta, 0.0)
	queue_redraw()


func configure_profile(profile: NeutralBasicTowerProfile) -> void:
	runtime_profile = profile
	queue_redraw()


func set_enabled(value: bool) -> void:
	_enabled = value
	if not _enabled:
		set_current_target(null)


func is_enabled() -> bool:
	return _enabled


func get_current_target() -> Node2D:
	return _current_target


func get_cooldown_remaining() -> float:
	return _cooldown_remaining


func get_last_attack_mode() -> StringName:
	return _last_attack_mode


func get_attack_range() -> float:
	return runtime_profile.combat_profile.attack_range if _has_valid_profile() else 0.0


func is_target_in_range(target: Node2D) -> bool:
	return target != null and is_instance_valid(target) and global_position.distance_to(target.global_position) <= get_attack_range() + 0.001


func update_combat(delta: float, candidates: Array[Dictionary]) -> bool:
	if not _enabled or not _has_valid_profile():
		return false
	if runtime_profile.combat_profile.attack_type != TowerCombatProfile.AttackType.RANGED:
		_last_attack_mode = &"unsupported"
		return false
	_last_attack_mode = &"ranged"
	_cooldown_remaining = maxf(_cooldown_remaining - maxf(delta, 0.0), 0.0)
	var target: Node2D = select_first_target(candidates)
	set_current_target(target)
	if target == null or _cooldown_remaining > 0.0:
		return false
	return _fire_ranged(target)


func select_first_target(candidates: Array[Dictionary]) -> Node2D:
	var best_record: Dictionary = {}
	var best_distance: float = INF
	for record: Dictionary in candidates:
		var target: Node2D = record.get("node", null) as Node2D
		if not _is_candidate_valid(target) or not is_target_in_range(target):
			continue
		var candidate_distance: float = global_position.distance_to(target.global_position)
		if best_record.is_empty() or _is_better_first(record, candidate_distance, best_record, best_distance):
			best_record = record
			best_distance = candidate_distance
	return best_record.get("node", null) as Node2D


func _is_better_first(candidate: Dictionary, candidate_distance: float, current: Dictionary, current_distance: float) -> bool:
	var candidate_progress: float = float(candidate.get("path_progress", 0.0))
	var current_progress: float = float(current.get("path_progress", 0.0))
	if not is_equal_approx(candidate_progress, current_progress):
		return candidate_progress > current_progress
	if not is_equal_approx(candidate_distance, current_distance):
		return candidate_distance < current_distance
	return int(candidate.get("spawn_order", 0)) < int(current.get("spawn_order", 0))


func _fire_ranged(target: Node2D) -> bool:
	if not _is_candidate_valid(target):
		return false
	var damage: int = runtime_profile.combat_profile.damage
	_shot_target_position = target.global_position
	_shot_feedback_remaining = 0.50
	_cooldown_remaining = runtime_profile.combat_profile.cooldown
	ranged_attack_fired.emit(target, damage)
	target.call("take_damage", damage)
	ranged_attack_hit.emit(target, damage)
	queue_redraw()
	return true


func set_current_target(target: Node2D) -> void:
	if _current_target == target:
		return
	_current_target = target
	target_changed.emit(_current_target)
	queue_redraw()


func _has_valid_profile() -> bool:
	return runtime_profile != null and runtime_profile.combat_profile != null and runtime_profile.placement_profile != null and runtime_profile.combat_profile.has_valid_attack_range()


func _is_candidate_valid(target: Node2D) -> bool:
	if target == null or not is_instance_valid(target) or target.is_queued_for_deletion() or not target.has_method("take_damage"):
		return false
	return not target.has_method("is_dead") or not bool(target.call("is_dead"))


func _draw() -> void:
	if runtime_profile == null:
		return
	var range: float = get_attack_range()
	if show_debug_range and range > 0.0:
		draw_circle(Vector2.ZERO, range, Color(0.28, 0.76, 1.0, 0.07), false, 2.0, true)
	draw_circle(Vector2(0.0, -26.0), 31.0, Color("#6ec7db"), true)
	draw_circle(Vector2(0.0, -26.0), 31.0, Color("#e4fbff"), false, 3.0, true)
	draw_rect(Rect2(-16.0, -48.0, 32.0, 42.0), Color("#315f75"), true)
	draw_circle(Vector2.ZERO, runtime_profile.footprint_radius_px, Color("#75f1d0"), false, 2.0, true)
	if _shot_feedback_remaining > 0.0:
		var local_hit: Vector2 = to_local(_shot_target_position)
		draw_line(Vector2.ZERO, local_hit, Color("#ff4db8"), 6.0, true)
		draw_circle(local_hit, 15.0, Color("#ff4db8"), false, 4.0, true)

