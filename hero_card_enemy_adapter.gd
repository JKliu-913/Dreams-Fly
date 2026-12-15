class_name HeroCardEnemyAdapter
extends RefCounted

## Narrow injectable contract between EngagementCoordinator and a path enemy.
## It does not add hero-card state to the enemy implementation.

var _enemy: Node2D
var _path_follow: PathFollow2D
var _spawn_order: int = 0
var _engagement_owner_id: int = 0
var _movement_paused: bool = false
var _held_progress: float = 0.0


func _init(enemy: Node2D = null, path_follow: PathFollow2D = null, spawn_order: int = 0) -> void:
	configure(enemy, path_follow, spawn_order)


func configure(enemy: Node2D, path_follow: PathFollow2D, spawn_order: int) -> void:
	_enemy = enemy
	_path_follow = path_follow
	_spawn_order = spawn_order
	_engagement_owner_id = 0
	_movement_paused = false
	_held_progress = get_path_progress()


func has_required_contract() -> bool:
	if _enemy == null or not is_instance_valid(_enemy) or _enemy.is_queued_for_deletion():
		return false
	if _path_follow == null or not is_instance_valid(_path_follow) or _path_follow.is_queued_for_deletion():
		return false
	return _enemy.has_method("take_damage") and (_enemy.has_method("is_alive") or _enemy.has_method("is_dead"))


func is_alive() -> bool:
	if not has_required_contract():
		return false
	if _enemy.has_method("is_alive"):
		return bool(_enemy.call("is_alive"))
	return not bool(_enemy.call("is_dead"))


func get_enemy() -> Node2D:
	return _enemy if _enemy != null and is_instance_valid(_enemy) else null


func get_path_follow() -> PathFollow2D:
	return _path_follow if _path_follow != null and is_instance_valid(_path_follow) else null


func get_spawn_order() -> int:
	return _spawn_order


func get_world_position() -> Vector2:
	return _enemy.global_position if _enemy != null and is_instance_valid(_enemy) else Vector2(INF, INF)


func get_path_progress() -> float:
	return _path_follow.progress if _path_follow != null and is_instance_valid(_path_follow) else 0.0


func get_path_length() -> float:
	var path: Path2D = get_path_2d()
	return path.curve.get_baked_length() if path != null and path.curve != null else 0.0


func get_path_2d() -> Path2D:
	return _path_follow.get_parent() as Path2D if _path_follow != null and is_instance_valid(_path_follow) else null


func get_world_position_at_progress(progress: float) -> Vector2:
	var path: Path2D = get_path_2d()
	if path == null or path.curve == null:
		return Vector2(INF, INF)
	return path.to_global(path.curve.sample_baked(clampf(progress, 0.0, path.curve.get_baked_length())))


func set_path_progress(value: float) -> void:
	if _path_follow == null or not is_instance_valid(_path_follow):
		return
	var maximum_progress: float = get_path_length()
	if maximum_progress <= 0.0:
		maximum_progress = maxf(value, 0.0)
	_path_follow.progress = clampf(value, 0.0, maximum_progress)
	if _movement_paused:
		_held_progress = _path_follow.progress


func is_claimed_by_other(owner_id: int) -> bool:
	return _engagement_owner_id != 0 and _engagement_owner_id != owner_id


func claim_target(owner_id: int) -> bool:
	if owner_id == 0 or is_claimed_by_other(owner_id) or not has_required_contract():
		return false
	_engagement_owner_id = owner_id
	return true


func release_target(owner_id: int) -> void:
	if _engagement_owner_id != owner_id:
		return
	_engagement_owner_id = 0
	_movement_paused = false


func pause_movement(owner_id: int, held_progress: float) -> bool:
	if not claim_target(owner_id):
		return false
	_movement_paused = true
	_held_progress = held_progress
	set_path_progress(_held_progress)
	return true


func enforce_movement_pause() -> void:
	if _movement_paused:
		set_path_progress(_held_progress)


func resume_movement(owner_id: int, release_target_claim: bool = true) -> void:
	if _engagement_owner_id != owner_id:
		return
	_movement_paused = false
	if release_target_claim:
		_engagement_owner_id = 0


func is_movement_paused() -> bool:
	return _movement_paused


func take_damage(amount: int) -> bool:
	if not is_alive():
		return false
	_enemy.call("take_damage", amount)
	return true


## The engaged attack is owned by the actual enemy's injected EnemyProfile.
## This adapter deliberately provides no numeric fallback for missing profiles.
func get_engaged_attack_contract() -> Dictionary:
	if not has_required_contract() or not _enemy.has_method("get_enemy_profile"):
		return {}
	var profile: EnemyProfile = _enemy.call("get_enemy_profile") as EnemyProfile
	if profile == null or not profile.is_valid():
		return {}
	return {
		"profile": profile,
		"damage": profile.get_effective_engaged_attack_damage(),
		"interval_seconds": profile.get_effective_engaged_attack_interval_s(),
	}


func is_engaged_attack_contract_valid(locked_contract: Dictionary) -> bool:
	if locked_contract.is_empty():
		return false
	var current: Dictionary = get_engaged_attack_contract()
	var locked_profile: EnemyProfile = locked_contract.get("profile") as EnemyProfile
	return not current.is_empty() \
		and locked_profile != null \
		and current.get("profile", null) == locked_profile \
		and int(locked_contract.get("damage", 0)) > 0 \
		and float(locked_contract.get("interval_seconds", 0.0)) > 0.0


func perform_engaged_attack(hero: Node2D, damage: int) -> bool:
	if not is_alive() or hero == null or not is_instance_valid(hero) or not hero.has_method("take_damage"):
		return false
	if _enemy.has_method("play_attack"):
		_enemy.call("play_attack")
	hero.call("take_damage", damage)
	return true

