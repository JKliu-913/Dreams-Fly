class_name HeroCardGrayboxActor
extends Node2D

signal health_changed(current_hp: int, maximum_hp: int)
signal damage_received(actual_damage: int)
signal attack_performed(target: Node2D, damage: int)
signal died(hero: HeroCardGrayboxActor)
signal deploy_temporary_modifier_changed(state: TemporaryModifierRuntime.EffectState, remaining_seconds: float)

@export var runtime_profile: HeroCardProfile

var _current_hp: int = 0
var _alive: bool = false
var _attack_cooldown_remaining: float = 0.0
var _bound_target: Node2D
var _hit_feedback_remaining: float = 0.0
var _temporary_modifier_runtime: TemporaryModifierRuntime
var _last_deploy_modifier_state: TemporaryModifierRuntime.EffectState = TemporaryModifierRuntime.EffectState.NONE
var _global_status_registry: GlobalStatusRegistry
var _global_status_target_id: StringName = &""


func _ready() -> void:
	if runtime_profile != null:
		initialize(runtime_profile)
	set_process(true)


func _process(delta: float) -> void:
	if _hit_feedback_remaining <= 0.0:
		return
	_hit_feedback_remaining = maxf(_hit_feedback_remaining - delta, 0.0)
	queue_redraw()


func initialize(profile: HeroCardProfile) -> void:
	runtime_profile = profile
	_current_hp = profile.hero_max_hp if profile != null else 0
	_temporary_modifier_runtime = TemporaryModifierRuntime.new()
	var temporary_runtime_ready: bool = profile != null and _temporary_modifier_runtime.configure(profile.shared_stat_block)
	_alive = profile != null and profile.has_valid_runtime_values() and temporary_runtime_ready
	_attack_cooldown_remaining = 0.0
	_bound_target = null
	_last_deploy_modifier_state = TemporaryModifierRuntime.EffectState.NONE
	health_changed.emit(_current_hp, get_max_hp())
	queue_redraw()


func tick_combat(delta: float) -> bool:
	if not _alive or runtime_profile == null or runtime_profile.attack_profile == null or not runtime_profile.attack_profile.is_valid():
		return false
	_attack_cooldown_remaining = maxf(_attack_cooldown_remaining - maxf(delta, 0.0), 0.0)
	if not _is_bound_target_valid() or _attack_cooldown_remaining > 0.0:
		return false
	var target: Node2D = _bound_target
	var effective_interval: float = get_effective_attack_interval_seconds()
	if not is_finite(effective_interval) or effective_interval <= 0.0:
		push_error("HeroCardGrayboxActor requires a valid resolved attack_interval_seconds temporary-modifier contract.")
		return false
	_attack_cooldown_remaining = effective_interval
	_hit_feedback_remaining = 0.18
	attack_performed.emit(target, runtime_profile.attack_profile.damage)
	queue_redraw()
	return true


func activate_deploy_attack_interval_modifier() -> bool:
	if not _alive or runtime_profile == null or runtime_profile.deploy_attack_interval_modifier == null or _temporary_modifier_runtime == null:
		return false
	var triggered: bool = _temporary_modifier_runtime.trigger(runtime_profile.deploy_attack_interval_modifier)
	if triggered:
		_emit_deploy_modifier_state_if_changed(true)
	return triggered


func advance_temporary_modifiers(delta: float) -> bool:
	if not _alive or _temporary_modifier_runtime == null:
		return false
	var advanced: bool = _temporary_modifier_runtime.advance(maxf(delta, 0.0))
	if advanced:
		_emit_deploy_modifier_state_if_changed(false)
	return advanced


func clear_temporary_modifiers(clear_reason: StringName) -> bool:
	if _temporary_modifier_runtime == null:
		return false
	var cleared: bool = _temporary_modifier_runtime.clear_for_reason(clear_reason)
	if cleared:
		_emit_deploy_modifier_state_if_changed(true)
	return cleared


func get_effective_attack_interval_seconds() -> float:
	if _temporary_modifier_runtime == null:
		return NAN
	var global_specs: Array[StatModifierSpec] = []
	if _global_status_registry != null:
		if _global_status_target_id.is_empty() or not _global_status_registry.has_registered_target(_global_status_target_id):
			return NAN
		global_specs = _global_status_registry.get_active_modifier_specs(_global_status_target_id)
	return _temporary_modifier_runtime.resolve_value_with_stat_modifier_specs(SharedStatDefinition.STAT_ATTACK_INTERVAL, global_specs)


func set_global_status_runtime_context(registry: GlobalStatusRegistry, target_id: StringName) -> bool:
	if registry == null:
		_global_status_registry = null
		_global_status_target_id = &""
		return true
	if target_id.is_empty() or not registry.has_registered_target(target_id):
		return false
	_global_status_registry = registry
	_global_status_target_id = target_id
	return true


func get_deploy_modifier_state() -> TemporaryModifierRuntime.EffectState:
	if runtime_profile == null or runtime_profile.deploy_attack_interval_modifier == null or _temporary_modifier_runtime == null:
		return TemporaryModifierRuntime.EffectState.NONE
	return _temporary_modifier_runtime.get_effect_state(runtime_profile.deploy_attack_interval_modifier.source_id)


func get_deploy_modifier_remaining_seconds() -> float:
	if runtime_profile == null or runtime_profile.deploy_attack_interval_modifier == null or _temporary_modifier_runtime == null:
		return 0.0
	return _temporary_modifier_runtime.get_effect_remaining_seconds(runtime_profile.deploy_attack_interval_modifier.source_id)


func get_temporary_modifier_runtime() -> TemporaryModifierRuntime:
	return _temporary_modifier_runtime


func apply_projectile_damage(target: Node2D, damage: int) -> bool:
	if not _alive or target == null or not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	if damage <= 0 or not target.has_method("take_damage"):
		return false
	if target.has_method("is_dead") and bool(target.call("is_dead")):
		return false
	if target.has_method("is_alive") and not bool(target.call("is_alive")):
		return false
	target.call("take_damage", damage)
	return true


func set_bound_target(target: Node2D) -> void:
	_bound_target = target
	queue_redraw()


func clear_bound_target() -> void:
	set_bound_target(null)


func get_bound_target() -> Node2D:
	return _bound_target if _bound_target != null and is_instance_valid(_bound_target) else null


func take_damage(amount: int) -> void:
	if not _alive or amount <= 0:
		return
	var actual_damage: int = mini(amount, _current_hp)
	if actual_damage <= 0:
		return
	_current_hp -= actual_damage
	damage_received.emit(actual_damage)
	health_changed.emit(_current_hp, get_max_hp())
	if _current_hp <= 0:
		_alive = false
		clear_bound_target()
		clear_temporary_modifiers(TemporaryStatModifier.CLEAR_REASON_HERO_DEATH)
		died.emit(self)
	queue_redraw()


func is_alive() -> bool:
	return _alive


func is_dead() -> bool:
	return not _alive


func get_hp() -> int:
	return _current_hp


func get_max_hp() -> int:
	return runtime_profile.hero_max_hp if runtime_profile != null else 0


func get_attack_cooldown_remaining() -> float:
	return _attack_cooldown_remaining


func _is_bound_target_valid() -> bool:
	if _bound_target == null or not is_instance_valid(_bound_target) or _bound_target.is_queued_for_deletion():
		return false
	if not _bound_target.has_method("take_damage"):
		return false
	return not _bound_target.has_method("is_dead") or not bool(_bound_target.call("is_dead"))


func _emit_deploy_modifier_state_if_changed(force: bool) -> void:
	var state: TemporaryModifierRuntime.EffectState = get_deploy_modifier_state()
	if not force and state == _last_deploy_modifier_state:
		return
	_last_deploy_modifier_state = state
	deploy_temporary_modifier_changed.emit(state, get_deploy_modifier_remaining_seconds())


func _draw() -> void:
	var hp_ratio: float = float(_current_hp) / float(maxi(get_max_hp(), 1))
	draw_circle(Vector2(0.0, -30.0), 28.0, Color("#65c5d8"), true)
	draw_circle(Vector2(0.0, -30.0), 28.0, Color("#e6fbff"), false, 3.0, true)
	draw_rect(Rect2(-15.0, -48.0, 30.0, 38.0), Color("#355f73"), true)
	draw_line(Vector2(-9.0, -30.0), Vector2(9.0, -30.0), Color.WHITE, 4.0, true)
	draw_line(Vector2(0.0, -39.0), Vector2(0.0, -21.0), Color.WHITE, 4.0, true)
	draw_rect(Rect2(-32.0, -70.0, 64.0, 7.0), Color(0.18, 0.12, 0.18, 0.9), true)
	draw_rect(Rect2(-31.0, -69.0, 62.0 * hp_ratio, 5.0), Color("#76ef9a"), true)
	if _bound_target != null and is_instance_valid(_bound_target):
		var local_target: Vector2 = to_local(_bound_target.global_position)
		draw_line(Vector2.ZERO, local_target, Color(1.0, 0.35, 0.68, 0.55 if _hit_feedback_remaining <= 0.0 else 1.0), 3.0, true)

