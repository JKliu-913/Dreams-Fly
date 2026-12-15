extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-enemy-record-freed-follow-guard-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _fatal_error: String = ""


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result(
		"Stable evidence directory is writable / 稳定证据目录可写",
		output_ready,
		"The supplied project-stable output directory is opened before the live Demo is instantiated.",
		"output=%s" % _output_dir,
		"Directory access alone does not validate enemy cleanup."
	)
	if output_ready:
		var context: Dictionary = await _create_demo_context()
		var demo: Node = context.get("demo") as Node
		var registry: GlobalStatusRegistry = context.get("registry") as GlobalStatusRegistry
		_assert_result(
			"Live Demo and run registry are available / 真实Demo与单局注册表可用",
			demo != null and is_instance_valid(demo) and registry != null,
			"The formal Demo scene is instantiated and its public run-scoped registry is observed independently.",
			"demo=%s registry=%s" % [demo != null, registry != null],
			"Context availability alone does not prove cleanup safety."
		)
		if demo != null and registry != null:
			await _validate_live_and_repeat_resolution(demo, registry)
			await _validate_freed_and_queued_follow_resolution(demo, registry)
			await _validate_missing_and_wrong_follow_resolution(demo, registry)
			await _validate_victory_delayed_death_resolution(demo, registry)
		await _cleanup_context(context)
	var reports_written: bool = _write_reports()
	var passed: bool = output_ready and reports_written and _failure_count() == 0 and _fatal_error.is_empty()
	print("CH01_ENEMY_RECORD_FREED_FOLLOW_GUARD tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_live_and_repeat_resolution(demo: Node, registry: GlobalStatusRegistry) -> void:
	var enemy: Node2D = _spawn_enemy(demo, &"guard_live")
	var record: Dictionary = demo.call("_find_enemy_record", enemy) as Dictionary if enemy != null else {}
	var follow_variant: Variant = record.get("follow")
	var follow: PathFollow2D = follow_variant as PathFollow2D if follow_variant is PathFollow2D else null
	var target_id: StringName = record.get("global_status_target_id", &"") as StringName
	demo.call("_resolve_enemy_record", record)
	var records_after_first: int = _record_count(demo)
	var removed_once: bool = not _has_record(demo, record) and not target_id.is_empty() and not registry.has_registered_target(target_id) and follow != null and is_instance_valid(follow) and follow.is_queued_for_deletion()
	demo.call("_resolve_enemy_record", record)
	var removed_twice: bool = _record_count(demo) == records_after_first and not _has_record(demo, record)
	_assert_result(
		"Live follow resolves once and repeat resolution is idempotent / 存活路径跟随节点仅释放一次且重复解析幂等",
		removed_once and removed_twice,
		"A real spawned enemy supplies the formal record, registry target, and PathFollow2D; record membership and registry state are sampled outside _resolve_enemy_record.",
		"target=%s records=%d follow_queued=%s repeat_records=%d" % [target_id, records_after_first, follow != null and is_instance_valid(follow) and follow.is_queued_for_deletion(), _record_count(demo)],
		"This does not prove delayed timer cleanup after terminal state."
	)
	await _wait_frames(2)


func _validate_freed_and_queued_follow_resolution(demo: Node, registry: GlobalStatusRegistry) -> void:
	var queued_enemy: Node2D = _spawn_enemy(demo, &"guard_queued")
	var queued_record: Dictionary = demo.call("_find_enemy_record", queued_enemy) as Dictionary if queued_enemy != null else {}
	var queued_follow: PathFollow2D = queued_record.get("follow") as PathFollow2D
	var queued_target: StringName = queued_record.get("global_status_target_id", &"") as StringName
	if queued_follow != null and is_instance_valid(queued_follow):
		queued_follow.queue_free()
	demo.call("_resolve_enemy_record", queued_record)
	var queued_safe: bool = queued_follow != null and is_instance_valid(queued_follow) and queued_follow.is_queued_for_deletion() and not _has_record(demo, queued_record) and not registry.has_registered_target(queued_target)
	_assert_result(
		"Queued-for-deletion follow resolves safely / 已排队释放的路径跟随节点安全解析",
		queued_safe,
		"A real registered enemy follow is queued before calling the formal resolver; record and registry removal are read externally.",
		"target=%s queued=%s records=%d registered=%s" % [queued_target, queued_follow != null and is_instance_valid(queued_follow) and queued_follow.is_queued_for_deletion(), _record_count(demo), registry.has_registered_target(queued_target)],
		"This does not prove that a previously freed object is safe."
	)
	await _wait_frames(2)

	var freed_enemy: Node2D = _spawn_enemy(demo, &"guard_freed")
	var freed_record: Dictionary = demo.call("_find_enemy_record", freed_enemy) as Dictionary if freed_enemy != null else {}
	var freed_follow_variant: Variant = freed_record.get("follow")
	var freed_target: StringName = freed_record.get("global_status_target_id", &"") as StringName
	var freed_follow: PathFollow2D = freed_follow_variant as PathFollow2D if freed_follow_variant is PathFollow2D else null
	if freed_follow != null and is_instance_valid(freed_follow):
		freed_follow.queue_free()
	await _wait_frames(2)
	demo.call("_resolve_enemy_record", freed_record)
	demo.call("_resolve_enemy_record", freed_record)
	var freed_safe: bool = not is_instance_valid(freed_follow_variant) and not _has_record(demo, freed_record) and not registry.has_registered_target(freed_target)
	_assert_result(
		"Already-freed follow resolves safely and remains idempotent / 已释放路径跟随节点安全解析且保持幂等",
		freed_safe,
		"The real follow is allowed to leave the SceneTree before two formal resolver calls; record and registry state are checked after both calls.",
		"target=%s follow_valid=%s records=%d registered=%s" % [freed_target, freed_follow != null and is_instance_valid(freed_follow), _record_count(demo), registry.has_registered_target(freed_target)],
		"This does not prove the terminal timer path."
	)


func _validate_missing_and_wrong_follow_resolution(demo: Node, registry: GlobalStatusRegistry) -> void:
	var records: Array = demo.get("_enemy_records") as Array
	var null_record: Dictionary = {"follow": null, "global_status_target_id": &""}
	var missing_record: Dictionary = {"global_status_target_id": &""}
	var wrong_node: Node2D = Node2D.new()
	demo.add_child(wrong_node)
	var wrong_record: Dictionary = {"follow": wrong_node, "global_status_target_id": &""}
	records.append(null_record)
	records.append(missing_record)
	records.append(wrong_record)
	demo.call("_resolve_enemy_record", null_record)
	demo.call("_resolve_enemy_record", missing_record)
	demo.call("_resolve_enemy_record", wrong_record)
	var safe: bool = not _has_record(demo, null_record) and not _has_record(demo, missing_record) and not _has_record(demo, wrong_record) and is_instance_valid(wrong_node) and not wrong_node.is_queued_for_deletion() and registry.get_registered_target_count() >= 0
	_assert_result(
		"Missing, null, and wrong-type follow values are ignored safely / 缺失、空值与错误类型路径跟随值均被安全忽略",
		safe,
		"Three synthetic malformed records are inserted into the real Demo record collection; their removal is observed without treating a wrong Node2D as a PathFollow2D.",
		"records=%d wrong_node_valid=%s wrong_node_queued=%s registry_count=%d" % [_record_count(demo), is_instance_valid(wrong_node), wrong_node.is_queued_for_deletion(), registry.get_registered_target_count()],
		"This does not validate unrelated malformed enemy/profile data."
	)
	wrong_node.queue_free()
	await _wait_frames(2)


func _validate_victory_delayed_death_resolution(demo: Node, registry: GlobalStatusRegistry) -> void:
	var enemy: Node2D = _spawn_enemy(demo, &"guard_victory_timer")
	var record: Dictionary = demo.call("_find_enemy_record", enemy) as Dictionary if enemy != null else {}
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	var target_id: StringName = record.get("global_status_target_id", &"") as StringName
	demo.call("_on_enemy_died", enemy)
	demo.call("_trigger_victory")
	await get_tree().create_timer(1.1).timeout
	await _wait_frames(2)
	var terminal_safe: bool = not is_instance_valid(follow) and _record_count(demo) == 0 and not registry.has_registered_target(target_id) and bool(demo.get("_is_victorious")) and not bool(demo.get("_is_failed"))
	_assert_result(
		"Victory delayed death timer re-resolves freed follow without residual state / 胜利后延迟死亡计时器再次解析已释放路径跟随节点且无残留",
		terminal_safe,
		"The formal death entry schedules its 0.9-second removal timer; the formal Victory entry clears the active follow first; terminal and registry state are observed after the timer expires.",
		"victory=%s defeat=%s follow_valid=%s records=%d registered=%s" % [bool(demo.get("_is_victorious")), bool(demo.get("_is_failed")), follow != null and is_instance_valid(follow), _record_count(demo), registry.has_registered_target(target_id)],
		"This does not replace the full five-wave Victory regression."
	)


func _spawn_enemy(demo: Node, wave_key: StringName) -> Node2D:
	return demo.call("_spawn_enemy", 0.0, SLIME_PROFILE, wave_key) as Node2D


func _record_count(demo: Node) -> int:
	var records: Array = demo.get("_enemy_records") as Array
	return records.size()


func _has_record(demo: Node, record: Dictionary) -> bool:
	var records: Array = demo.get("_enemy_records") as Array
	return records.has(record)


func _create_demo_context() -> Dictionary:
	get_tree().paused = false
	var host: Node = Node.new()
	host.name = "EnemyRecordFreedFollowGuardHost"
	add_child(host)
	var demo: Node = DEMO_SCENE.instantiate() as Node
	if demo == null:
		host.queue_free()
		return {}
	host.add_child(demo)
	await _wait_frames(3)
	demo.set_process(false)
	return {"host": host, "demo": demo, "registry": demo.call("get_run_global_status_registry") as GlobalStatusRegistry}


func _cleanup_context(context: Dictionary) -> void:
	var host: Node = context.get("host") as Node
	if host != null and is_instance_valid(host):
		host.queue_free()
	await _wait_frames(3)


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX)
	return ""


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _assert_result(target: String, passed: bool, independent_basis: String, output_evidence: String, does_not_prove: String) -> void:
	_results.append({"acceptance_target": target, "passed": passed, "independent_basis": independent_basis, "output_evidence": output_evidence, "does_not_prove": does_not_prove})
	print("%s: %s :: %s" % ["PASS" if passed else "FAIL", target, output_evidence])


func _pass_count() -> int:
	var passed: int = 0
	for result: Dictionary in _results:
		if bool(result.get("passed", false)):
			passed += 1
	return passed


func _failure_count() -> int:
	return _results.size() - _pass_count()


func _write_reports() -> bool:
	if _output_dir.is_empty():
		return false
	var report: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	if report == null:
		return false
	report.store_string(JSON.stringify({"results": _results, "fatal_error": _fatal_error}, "\t"))
	report.close()
	return true

