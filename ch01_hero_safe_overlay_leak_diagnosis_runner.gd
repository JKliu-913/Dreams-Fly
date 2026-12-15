extends Node

const CONTRACT = preload("res://ch01_hero_safe_overlay_leak_diagnosis_contract.gd")
const PLAYER_PROFILE_SCRIPT_PATH: String = "res://player_profile.gd"
const REPOSITORY_SCRIPT_PATH: String = "res://in_memory_profile_repository.gd"
const CH01_SCENE_PATH: String = "res://ch01_demo_scene.tscn"
const SUCCESS_EXIT_CODE: int = 0
const FAILURE_EXIT_CODE: int = 1
const STABILIZE_FRAME_COUNT: int = 12
const READY_FRAME_LIMIT: int = 180
const READY_STABLE_FRAME_COUNT: int = 3
const RELEASE_FRAME_LIMIT: int = 30
const MIN_AUDIO_CLEANUP_FRAME_COUNT: int = 5
const AUDIO_CLEANUP_MARGIN_S: float = 0.12


func _ready() -> void:
	var exit_code: int = await _run_from_arguments()
	get_tree().quit(exit_code)


func _run_from_arguments() -> int:
	var arguments: Dictionary = _parse_user_arguments(OS.get_cmdline_user_args())
	var case_id: String = str(arguments.get("diagnosis_case", ""))
	var context: CONTRACT.DiagnosisContext = CONTRACT.create_context(case_id, arguments)
	if (
		case_id.is_empty()
		or context.results_path.is_empty()
		or context.trace_path.is_empty()
		or context.lifecycle_path.is_empty()
	):
		printerr("Leak diagnosis requires case, results, trace, and lifecycle paths.")
		return FAILURE_EXIT_CODE

	var tuple_identity: Dictionary = {
		"product_hash": str(arguments.get("product_hash", "")),
		"harness_hash": str(arguments.get("harness_hash", "")),
		"environment_fingerprint": str(arguments.get("environment_fingerprint", "")),
	}
	CONTRACT.record_trace(context, &"before", &"process_started", {
		"process_id": OS.get_process_id(),
		"case_id": case_id,
		"godot_version": Engine.get_version_info().get("string", ""),
		"rendering_method": ProjectSettings.get_setting("rendering/renderer/rendering_method", ""),
		"tuple_identity": tuple_identity,
	})

	var lifecycle: Dictionary = {}
	match case_id:
		"autoload_idle_baseline":
			lifecycle = await _run_autoload_idle_baseline(context)
		"fresh_profile_only":
			lifecycle = await _run_fresh_profile_only(context)
		"ch01_default_profile_load_release":
			lifecycle = await _run_ch01_load_release(context, false)
		"ch01_fresh_profile_load_release":
			lifecycle = await _run_ch01_load_release(context, true)
		"ch01_default_profile_load_release_recovery":
			lifecycle = await _run_ch01_load_release(context, false)
		"ch01_fresh_profile_load_release_recovery":
			lifecycle = await _run_ch01_load_release(context, true)
		_:
			CONTRACT.record_result(context, &"known_case_id", false, {"case_id": case_id})
			lifecycle = {"passed": false, "reason": "unknown_case"}

	CONTRACT.record_trace(context, &"after", &"case_lifecycle_finished", lifecycle)
	var evidence_written: bool = _write_evidence(context, tuple_identity, lifecycle)
	var overall_passed: bool = CONTRACT.all_results_passed(context.results) and bool(lifecycle.get("passed", false)) and evidence_written
	print("LEAK_SOURCE_DIAGNOSIS_CASE=" + JSON.stringify({
		"case_id": case_id,
		"assertion_count": context.results.size(),
		"overall_passed": overall_passed,
	}))
	return SUCCESS_EXIT_CODE if overall_passed else FAILURE_EXIT_CODE


func _run_autoload_idle_baseline(context: CONTRACT.DiagnosisContext) -> Dictionary:
	var profile_service: Node = get_tree().root.get_node_or_null("PlayerProfileService")
	var service_valid: bool = profile_service != null and is_instance_valid(profile_service)
	var service_instance_id: int = profile_service.get_instance_id() if service_valid else 0
	CONTRACT.record_trace(context, &"before", &"autoload_idle_wait", {
		"profile_service_valid": service_valid,
		"profile_service_instance_id": service_instance_id,
	})
	for _frame_index: int in STABILIZE_FRAME_COUNT:
		await get_tree().process_frame
	CONTRACT.record_result(context, &"autoload_idle_baseline_observed", service_valid, {
		"profile_service_valid": service_valid,
		"profile_service_instance_id": service_instance_id,
		"waited_process_frames": STABILIZE_FRAME_COUNT,
		"repository_replaced": false,
		"ch01_loaded": false,
	})
	profile_service = null
	await get_tree().process_frame
	await get_tree().process_frame
	return {
		"passed": service_valid,
		"created_node_ids": [],
		"released_node_ids": [],
		"waited_release_frames": 2,
	}


func _run_fresh_profile_only(context: CONTRACT.DiagnosisContext) -> Dictionary:
	var injection: Dictionary = await _inject_fresh_repository(context)
	var passed: bool = bool(injection.get("passed", false))
	CONTRACT.record_result(context, &"fresh_profile_only_injected", passed, injection)
	for _frame_index: int in STABILIZE_FRAME_COUNT:
		await get_tree().process_frame
	return {
		"passed": passed,
		"created_node_ids": [],
		"released_node_ids": [],
		"repository_instance_id": int(injection.get("repository_instance_id", 0)),
		"repository_service_owned_before_exit": bool(injection.get("repository_service_owned_before_exit", false)),
		"waited_release_frames": 0,
	}


func _run_ch01_load_release(context: CONTRACT.DiagnosisContext, inject_fresh_profile: bool) -> Dictionary:
	var injection: Dictionary = {
		"passed": true,
		"repository_instance_id": 0,
		"repository_service_owned_before_exit": false,
	}
	if inject_fresh_profile:
		injection = await _inject_fresh_repository(context)
		CONTRACT.record_result(
			context,
			&"fresh_repository_before_ch01",
			bool(injection.get("passed", false)),
			injection,
		)
		if not bool(injection.get("passed", false)):
			return {"passed": false, "reason": "fresh_repository_injection_failed"}

	var packed_scene: PackedScene = load(CH01_SCENE_PATH) as PackedScene
	if packed_scene == null:
		CONTRACT.record_result(context, &"ch01_scene_resource_loaded", false, {"path": CH01_SCENE_PATH})
		return {"passed": false, "reason": "scene_resource_missing"}
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "LeakDiagnosisViewport_%s" % context.case_id
	viewport.size = Vector2i(960, 540)
	viewport.gui_disable_input = true
	viewport.handle_input_locally = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var scene: Node = packed_scene.instantiate()
	if scene == null:
		viewport.free()
		CONTRACT.record_result(context, &"ch01_scene_instance_created", false, {"path": CH01_SCENE_PATH})
		return {"passed": false, "reason": "scene_instantiation_failed"}

	var viewport_instance_id: int = viewport.get_instance_id()
	var scene_instance_id: int = scene.get_instance_id()
	var viewport_weak: WeakRef = weakref(viewport)
	var scene_weak: WeakRef = weakref(scene)
	add_child(viewport)
	viewport.add_child(scene)
	var readiness: Dictionary = await _wait_for_public_runtime_ready(
		context,
		scene,
		viewport_weak,
		scene_weak,
	)
	var public_ready: bool = bool(readiness.get("passed", false))
	var ready_snapshot: Dictionary = readiness.get("snapshot", {}) as Dictionary
	var audio_duration_s: float = float(ready_snapshot.get("audio_duration_s", 0.0))
	CONTRACT.record_result(context, &"ch01_public_runtime_ready", public_ready, {
		"ready_frame": int(readiness.get("ready_frame", -1)),
		"consecutive_ready_frames": int(readiness.get("consecutive_ready_frames", 0)),
		"required_consecutive_ready_frames": READY_STABLE_FRAME_COUNT,
		"viewport_instance_id": viewport_instance_id,
		"scene_instance_id": scene_instance_id,
		"fresh_repository_injected": inject_fresh_profile,
		"presentation_snapshot": ready_snapshot.duplicate(true),
		"audio_duration_s": audio_duration_s,
	})
	CONTRACT.record_trace(context, &"action", &"ch01_scene_created", {
		"viewport_instance_id": viewport_instance_id,
		"scene_instance_id": scene_instance_id,
		"fresh_repository_injected": inject_fresh_profile,
		"ready_frame": int(readiness.get("ready_frame", -1)),
		"consecutive_ready_frames": int(readiness.get("consecutive_ready_frames", 0)),
		"audio_duration_s": audio_duration_s,
	})

	viewport.queue_free()
	viewport = null
	scene = null
	var release_frames: int = 0
	while release_frames < RELEASE_FRAME_LIMIT:
		await get_tree().process_frame
		release_frames += 1
		if not is_instance_valid(viewport_weak.get_ref()) and not is_instance_valid(scene_weak.get_ref()):
			break
	var viewport_valid_after: bool = is_instance_valid(viewport_weak.get_ref())
	var scene_valid_after: bool = is_instance_valid(scene_weak.get_ref())
	var release_passed: bool = not viewport_valid_after and not scene_valid_after
	CONTRACT.record_result(context, &"ch01_scene_and_viewport_released", release_passed, {
		"viewport_instance_id": viewport_instance_id,
		"scene_instance_id": scene_instance_id,
		"viewport_valid_after_release": viewport_valid_after,
		"scene_valid_after_release": scene_valid_after,
		"waited_release_frames": release_frames,
		"release_frame_limit": RELEASE_FRAME_LIMIT,
	})

	var cleanup_wait_s: float = maxf(audio_duration_s + AUDIO_CLEANUP_MARGIN_S, AUDIO_CLEANUP_MARGIN_S)
	var cleanup_start_ms: int = Time.get_ticks_msec()
	var cleanup_timer: SceneTreeTimer = get_tree().create_timer(cleanup_wait_s, true, false, true)
	var cleanup_frames: int = 0
	while cleanup_timer.time_left > 0.0 or cleanup_frames < MIN_AUDIO_CLEANUP_FRAME_COUNT:
		await get_tree().process_frame
		cleanup_frames += 1
	var cleanup_waited_ms: int = Time.get_ticks_msec() - cleanup_start_ms
	var cleanup_wait_passed: bool = (
		cleanup_waited_ms >= ceili(cleanup_wait_s * 1000.0)
		and cleanup_frames >= MIN_AUDIO_CLEANUP_FRAME_COUNT
	)
	CONTRACT.record_result(context, &"test_audio_cleanup_window_waited", cleanup_wait_passed, {
		"audio_duration_s": audio_duration_s,
		"cleanup_margin_s": AUDIO_CLEANUP_MARGIN_S,
		"required_cleanup_wait_s": cleanup_wait_s,
		"cleanup_waited_ms": cleanup_waited_ms,
		"cleanup_waited_frames": cleanup_frames,
		"minimum_cleanup_frames": MIN_AUDIO_CLEANUP_FRAME_COUNT,
		"viewport_valid_before_cleanup_wait": viewport_valid_after,
		"scene_valid_before_cleanup_wait": scene_valid_after,
	})
	CONTRACT.record_trace(context, &"after", &"audio_cleanup_window_finished", {
		"required_cleanup_wait_s": cleanup_wait_s,
		"cleanup_waited_ms": cleanup_waited_ms,
		"cleanup_waited_frames": cleanup_frames,
		"viewport_valid": is_instance_valid(viewport_weak.get_ref()),
		"scene_valid": is_instance_valid(scene_weak.get_ref()),
	})
	return {
		"passed": public_ready and release_passed and cleanup_wait_passed,
		"created_node_ids": [viewport_instance_id, scene_instance_id],
		"released_node_ids": [viewport_instance_id, scene_instance_id] if release_passed else [],
		"viewport_valid_after_release": viewport_valid_after,
		"scene_valid_after_release": scene_valid_after,
		"waited_release_frames": release_frames,
		"presentation_snapshot": ready_snapshot.duplicate(true),
		"consecutive_ready_frames": int(readiness.get("consecutive_ready_frames", 0)),
		"audio_duration_s": audio_duration_s,
		"required_cleanup_wait_s": cleanup_wait_s,
		"cleanup_waited_ms": cleanup_waited_ms,
		"cleanup_waited_frames": cleanup_frames,
		"repository_instance_id": int(injection.get("repository_instance_id", 0)),
		"repository_service_owned_before_exit": bool(injection.get("repository_service_owned_before_exit", false)),
	}


func _inject_fresh_repository(context: CONTRACT.DiagnosisContext) -> Dictionary:
	var profile_service: Node = get_tree().root.get_node_or_null("PlayerProfileService")
	var player_profile_script: Script = load(PLAYER_PROFILE_SCRIPT_PATH) as Script
	var repository_script: Script = load(REPOSITORY_SCRIPT_PATH) as Script
	if profile_service == null or not is_instance_valid(profile_service) or player_profile_script == null or repository_script == null:
		return {
			"passed": false,
			"profile_service_valid": profile_service != null and is_instance_valid(profile_service),
			"player_profile_script_present": player_profile_script != null,
			"repository_script_present": repository_script != null,
		}
	var seed_profile: RefCounted = player_profile_script.new() as RefCounted
	var repository: RefCounted = repository_script.new(seed_profile) as RefCounted
	var configured: bool = repository != null and bool(profile_service.call("configure_repository", repository))
	var snapshot: Dictionary = profile_service.call("get_profile_snapshot") as Dictionary if configured else {}
	var repository_instance_id: int = repository.get_instance_id() if repository != null else 0
	var repository_weak: WeakRef = weakref(repository) if repository != null else null
	var passed: bool = configured and int(snapshot.get("profile_revision", -1)) == 0
	CONTRACT.record_trace(context, &"action", &"fresh_repository_injected", {
		"configured_through_public_interface": configured,
		"repository_instance_id": repository_instance_id,
		"profile_revision": int(snapshot.get("profile_revision", -1)),
	})
	seed_profile = null
	repository = null
	await get_tree().process_frame
	var service_owned: bool = repository_weak != null and is_instance_valid(repository_weak.get_ref())
	return {
		"passed": passed,
		"configured_through_public_interface": configured,
		"repository_instance_id": repository_instance_id,
		"profile_revision": int(snapshot.get("profile_revision", -1)),
		"repository_service_owned_before_exit": service_owned,
		"profile_service_instance_id": profile_service.get_instance_id(),
	}


func _wait_for_public_runtime_ready(
	context: CONTRACT.DiagnosisContext,
	scene: Node,
	viewport_weak: WeakRef,
	scene_weak: WeakRef,
) -> Dictionary:
	if scene == null or not is_instance_valid(scene) or not scene.has_method("get_test_presentation_snapshot"):
		return {
			"passed": false,
			"ready_frame": -1,
			"consecutive_ready_frames": 0,
			"snapshot": {},
			"reason": "presentation_snapshot_unavailable",
		}
	var consecutive_ready_frames: int = 0
	var last_snapshot: Dictionary = {}
	for frame_index: int in READY_FRAME_LIMIT:
		var viewport_valid: bool = is_instance_valid(viewport_weak.get_ref())
		var scene_valid: bool = is_instance_valid(scene_weak.get_ref())
		last_snapshot = scene.call("get_test_presentation_snapshot") as Dictionary
		var loading_history: Array = last_snapshot.get("loading_history", []) as Array
		var history_complete: bool = not loading_history.is_empty() and is_equal_approx(float(loading_history.back()), 6.0)
		var snapshot_ready: bool = (
			viewport_valid
			and scene_valid
			and not bool(last_snapshot.get("loading_visible", true))
			and is_equal_approx(float(last_snapshot.get("loading_progress", -1.0)), 6.0)
			and history_complete
			and StringName(last_snapshot.get("music_state", &"")) == &"prepare"
		)
		consecutive_ready_frames = consecutive_ready_frames + 1 if snapshot_ready else 0
		CONTRACT.record_trace(context, &"action", &"presentation_readiness_sample", {
			"sample_index": frame_index,
			"viewport_valid": viewport_valid,
			"scene_valid": scene_valid,
			"loading_visible": bool(last_snapshot.get("loading_visible", true)),
			"loading_progress": float(last_snapshot.get("loading_progress", -1.0)),
			"loading_history_last": float(loading_history.back()) if not loading_history.is_empty() else -1.0,
			"music_state": str(last_snapshot.get("music_state", &"")),
			"audio_duration_s": float(last_snapshot.get("audio_duration_s", 0.0)),
			"snapshot_ready": snapshot_ready,
			"consecutive_ready_frames": consecutive_ready_frames,
		})
		if consecutive_ready_frames >= READY_STABLE_FRAME_COUNT:
			return {
				"passed": true,
				"ready_frame": Engine.get_process_frames(),
				"consecutive_ready_frames": consecutive_ready_frames,
				"snapshot": last_snapshot.duplicate(true),
			}
		await get_tree().process_frame
	return {
		"passed": false,
		"ready_frame": -1,
		"consecutive_ready_frames": consecutive_ready_frames,
		"snapshot": last_snapshot.duplicate(true),
		"reason": "presentation_snapshot_not_stable",
	}


func _write_evidence(
	context: CONTRACT.DiagnosisContext,
	tuple_identity: Dictionary,
	lifecycle: Dictionary,
) -> bool:
	var results_payload: Dictionary = CONTRACT.make_results_payload(context, tuple_identity, lifecycle)
	var trace_payload: Dictionary = CONTRACT.make_trace_payload(context)
	var results_written: bool = _write_json(context.results_path, results_payload)
	var trace_written: bool = _write_json(context.trace_path, trace_payload)
	var lifecycle_written: bool = _write_json(context.lifecycle_path, lifecycle)
	return results_written and trace_written and lifecycle_written


func _write_json(path: String, payload: Dictionary) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("Unable to write leak diagnosis evidence: " + path)
		return false
	file.store_string(JSON.stringify(payload, "\t") + "\n")
	file.close()
	return true


func _parse_user_arguments(arguments: PackedStringArray) -> Dictionary:
	var parsed: Dictionary = {}
	for argument: String in arguments:
		if not argument.begins_with("--") or not argument.contains("="):
			continue
		var parts: PackedStringArray = argument.substr(2).split("=", true, 1)
		if parts.size() != 2:
			continue
		parsed[parts[0].replace("-", "_")] = parts[1]
	return parsed

