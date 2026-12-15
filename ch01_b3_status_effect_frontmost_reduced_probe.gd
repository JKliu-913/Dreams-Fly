extends Node

const TASK_ID: String = "CH01-B3-STATUS-EFFECT-DEBUG-PANEL-01"
const OUTPUT_ARG_PREFIX: String = "--ch01-b3-frontmost-reduced-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const GLOBAL_SLOW_EFFECT_ID: StringName = &"ch01_b3_debug_enemy_move_speed_minus_25"
const LOCAL_HASTE_EFFECT_ID: StringName = &"ch01_b3_debug_enemy_self_move_speed_plus_25"
const BASE_MOVE_SPEED: float = 140.0

var _output_dir: String = ""
var _results: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run_once_and_exit")


func _run_once_and_exit() -> void:
	_output_dir = _read_output_directory()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result(
		"Stable reduced-probe directory is writable / 缩小探针稳定目录可写",
		output_ready,
		"The task-scoped recovery directory is opened before the single probe run.",
		"output=%s" % _output_dir,
		"Directory access does not prove target selection."
	)
	if not output_ready:
		_finish(false)
		return

	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if demo == null:
		_assert_result("Real Demo instantiates / 真实Demo可实例化", false, "The formal Demo scene must instantiate.", "demo=null", "No selection conclusion is possible.")
		_finish(false)
		return
	add_child(demo)
	demo.set_process(false)
	var registry: GlobalStatusRegistry = demo.get("_run_global_status_registry") as GlobalStatusRegistry
	var runtime_ready: bool = demo.is_node_ready() and registry != null and not demo.is_processing()
	_assert_result(
		"Real Demo ready with movement processing frozen / 真实Demo完成ready且移动进程冻结",
		runtime_ready,
		"The formal scene owns the registry; only its process callback is disabled after ready.",
		"ready=%s registry=%s processing=%s" % [demo.is_node_ready(), registry != null, demo.is_processing()],
		"This does not validate normal running movement."
	)
	if not runtime_ready:
		_finish(false)
		return

	var cleared: bool = demo.clear_debug_status_effects_from_debug_panel()
	var isolated: bool = cleared and registry.get_registered_effect_count() == 0 and registry.get_global_effect_state(GLOBAL_SLOW_EFFECT_ID) == GlobalStatusRegistry.EffectState.NONE
	_assert_result(
		"Probe starts with no status effects / 探针从零状态效果开始",
		isolated,
		"The Demo Debug clear entry and registry global-state query are checked together.",
		"cleared=%s effect_count=%d slow_state=%d" % [cleared, registry.get_registered_effect_count(), registry.get_global_effect_state(GLOBAL_SLOW_EFFECT_ID)],
		"This does not test panel clear-button input."
	)
	if not isolated:
		_finish(false)
		return

	var early_enemy: Node2D = demo.call("_spawn_enemy", 0.0, SLIME_PROFILE, &"frontmost_reduced_early") as Node2D
	var late_enemy: Node2D = demo.call("_spawn_enemy", 0.0, SLIME_PROFILE, &"frontmost_reduced_late") as Node2D
	var early_record: Dictionary = demo.call("_find_enemy_record", early_enemy) as Dictionary
	var late_record: Dictionary = demo.call("_find_enemy_record", late_enemy) as Dictionary
	var early_follow: PathFollow2D = early_record.get("follow") as PathFollow2D
	var late_follow: PathFollow2D = late_record.get("follow") as PathFollow2D
	var early_target_id: StringName = early_record.get("global_status_target_id", &"") as StringName
	var late_target_id: StringName = late_record.get("global_status_target_id", &"") as StringName
	var early_spawn_order: int = int(early_record.get("spawn_order", -1))
	var late_spawn_order: int = int(late_record.get("spawn_order", -1))
	var registered: bool = (
		early_enemy != null
		and late_enemy != null
		and early_follow != null
		and late_follow != null
		and bool(early_record.get("active", false))
		and bool(late_record.get("active", false))
		and not bool(early_record.get("resolved", true))
		and not bool(late_record.get("resolved", true))
		and registry.has_registered_target(early_target_id)
		and registry.has_registered_target(late_target_id)
		and early_spawn_order >= 0
		and late_spawn_order > early_spawn_order
	)
	_assert_result(
		"Two real enemies are active, unresolved, and registered / 两个真实敌人活动未结算且已注册",
		registered,
		"Demo records, real PathFollow2D nodes, target IDs, registry membership, and spawn order are cross-checked.",
		"early={target:%s spawn:%d active:%s resolved:%s} late={target:%s spawn:%d active:%s resolved:%s}" % [early_target_id, early_spawn_order, early_record.get("active", false), early_record.get("resolved", true), late_target_id, late_spawn_order, late_record.get("active", false), late_record.get("resolved", true)],
		"This does not exercise wave spawning."
	)
	if not registered:
		_finish(false)
		return

	early_follow.progress = 100.0
	late_follow.progress = 500.0
	var different_progress_ready: bool = is_equal_approx(early_follow.progress, 100.0) and is_equal_approx(late_follow.progress, 500.0)
	_assert_result(
		"Real PathFollow progress samples are fixed at 100 and 500 / 真实路径进度固定为100与500",
		different_progress_ready,
		"The real PathFollow2D progress values are written and read back while Demo processing is disabled.",
		"early_progress=%.3f late_progress=%.3f" % [early_follow.progress, late_follow.progress],
		"This does not validate movement over time."
	)
	if not different_progress_ready:
		_finish(false)
		return

	var different_triggered: bool = demo.trigger_debug_status_effect(LOCAL_HASTE_EFFECT_ID)
	var early_state_different: GlobalStatusRegistry.EffectState = registry.get_target_effect_state(early_target_id, LOCAL_HASTE_EFFECT_ID)
	var late_state_different: GlobalStatusRegistry.EffectState = registry.get_target_effect_state(late_target_id, LOCAL_HASTE_EFFECT_ID)
	var early_speed_different: float = registry.resolve_target_value(early_target_id, SharedStatDefinition.STAT_MOVE_SPEED)
	var late_speed_different: float = registry.resolve_target_value(late_target_id, SharedStatDefinition.STAT_MOVE_SPEED)
	var different_selection_ok: bool = different_triggered and early_state_different == GlobalStatusRegistry.EffectState.NONE and late_state_different == GlobalStatusRegistry.EffectState.ACTIVE and is_equal_approx(early_speed_different, BASE_MOVE_SPEED) and is_equal_approx(late_speed_different, BASE_MOVE_SPEED * 1.25)
	_assert_result(
		"Higher real path progress receives the unit-local haste / 实时路径进度更高者获得单体加速",
		different_selection_ok,
		"Registry target/effect state and independently resolved movement values identify the selected target without panel text.",
		"triggered=%s early={target:%s spawn:%d progress:%.3f state:%d speed:%.3f} late={target:%s spawn:%d progress:%.3f state:%d speed:%.3f}" % [different_triggered, early_target_id, early_spawn_order, early_follow.progress, early_state_different, early_speed_different, late_target_id, late_spawn_order, late_follow.progress, late_state_different, late_speed_different],
		"This does not validate HUD or viewport feedback."
	)
	if not different_selection_ok:
		_finish(false)
		return

	var cleared_before_tie: bool = demo.clear_debug_status_effects_from_debug_panel()
	early_follow.progress = 300.0
	late_follow.progress = 300.0
	var tie_isolated: bool = cleared_before_tie and registry.get_registered_effect_count() == 0 and registry.get_target_effect_state(early_target_id, LOCAL_HASTE_EFFECT_ID) == GlobalStatusRegistry.EffectState.NONE and registry.get_target_effect_state(late_target_id, LOCAL_HASTE_EFFECT_ID) == GlobalStatusRegistry.EffectState.NONE and is_equal_approx(early_follow.progress, late_follow.progress)
	_assert_result(
		"Tie-break sample starts clear at identical progress / 同进度裁决样本从清洁状态开始",
		tie_isolated,
		"Both target states and the effect count are cleared before equal progress is established.",
		"cleared=%s effect_count=%d early_progress=%.3f late_progress=%.3f" % [cleared_before_tie, registry.get_registered_effect_count(), early_follow.progress, late_follow.progress],
		"This does not test near-equal floating-point progress."
	)
	if not tie_isolated:
		_finish(false)
		return

	var tie_triggered: bool = demo.trigger_debug_status_effect(LOCAL_HASTE_EFFECT_ID)
	var early_state_tie: GlobalStatusRegistry.EffectState = registry.get_target_effect_state(early_target_id, LOCAL_HASTE_EFFECT_ID)
	var late_state_tie: GlobalStatusRegistry.EffectState = registry.get_target_effect_state(late_target_id, LOCAL_HASTE_EFFECT_ID)
	var early_speed_tie: float = registry.resolve_target_value(early_target_id, SharedStatDefinition.STAT_MOVE_SPEED)
	var late_speed_tie: float = registry.resolve_target_value(late_target_id, SharedStatDefinition.STAT_MOVE_SPEED)
	var tie_selection_ok: bool = tie_triggered and early_state_tie == GlobalStatusRegistry.EffectState.ACTIVE and late_state_tie == GlobalStatusRegistry.EffectState.NONE and is_equal_approx(early_speed_tie, BASE_MOVE_SPEED * 1.25) and is_equal_approx(late_speed_tie, BASE_MOVE_SPEED)
	_assert_result(
		"Equal progress selects the earlier spawn order / 同进度选择较早生成顺序",
		tie_selection_ok,
		"Distinct registry states and resolved speeds are compared against the recorded spawn orders.",
		"triggered=%s early={target:%s spawn:%d progress:%.3f state:%d speed:%.3f} late={target:%s spawn:%d progress:%.3f state:%d speed:%.3f}" % [tie_triggered, early_target_id, early_spawn_order, early_follow.progress, early_state_tie, early_speed_tie, late_target_id, late_spawn_order, late_follow.progress, late_state_tie, late_speed_tie],
		"This does not validate the full five-button panel contract."
	)
	_finish(tie_selection_ok)


func _finish(required_assertions_passed: bool) -> void:
	var reports_written: bool = _write_reports()
	var passed: bool = required_assertions_passed and reports_written and _failure_count() == 0
	print("CH01_B3_FRONTMOST_REDUCED_PROBE tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _assert_result(name: String, passed: bool, independent_basis: String, evidence: String, does_not_prove: String) -> void:
	_results.append({
		"name": name,
		"passed": passed,
		"independent_basis": independent_basis,
		"evidence": evidence,
		"does_not_prove": does_not_prove,
	})
	print("[%s] %s :: %s" % ["PASS" if passed else "FAIL", name, evidence])


func _write_reports() -> bool:
	var payload: Dictionary = {
		"task_id": TASK_ID,
		"probe": "frontmost_reduced_probe",
		"tests": _results,
		"pass_count": _pass_count(),
		"failure_count": _failure_count(),
		"uncovered": [
			"Full seven-item panel validation",
			"Viewport and visual readability",
			"Complete regressions and lifecycle matrix",
			"Independent validation, semantic review, and user acceptance",
		],
	}
	var results_file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	if results_file == null:
		return false
	results_file.store_string(JSON.stringify(payload, "\t") + "\n")
	var review_file: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	if review_file == null:
		return false
	var lines: PackedStringArray = PackedStringArray([
		"# CH01 B3 Frontmost Reduced Probe",
		"",
		"This is a one-run, single-target recovery probe. It does not complete the original panel acceptance.",
		"",
		"- Tests: %d/%d PASS" % [_pass_count(), _results.size()],
		"- Failure count: %d" % _failure_count(),
		"- Production files are verified separately by SHA-256 before/after evidence.",
		"- Uncovered: full panel, viewport, complete regressions, independent validation, semantic review, accepted.",
	])
	review_file.store_string("\n".join(lines) + "\n")
	return true


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX)
	return ""


func _pass_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("passed", false)):
			count += 1
	return count


func _failure_count() -> int:
	return _results.size() - _pass_count()

