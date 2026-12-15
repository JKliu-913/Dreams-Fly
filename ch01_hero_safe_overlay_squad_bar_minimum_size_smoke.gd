extends Node

const CH01_SCENE_PATH: String = "res://ch01_demo_scene.tscn"
const READY_FRAME_LIMIT: int = 180
const READY_STABLE_FRAME_COUNT: int = 3
const POST_READY_LAYOUT_FRAMES: int = 5
const RELEASE_FRAME_LIMIT: int = 30
const MIN_AUDIO_CLEANUP_FRAME_COUNT: int = 5
const AUDIO_CLEANUP_MARGIN_S: float = 0.12
const SQUAD_REGION_EMPTY_FLOOR: float = 88.0


func _ready() -> void:
	var exit_code: int = await _run_smoke()
	get_tree().quit(exit_code)


func _run_smoke() -> int:
	var arguments: Dictionary = _parse_user_arguments(OS.get_cmdline_user_args())
	var results_path: String = str(arguments.get("results_path", ""))
	var trace_path: String = str(arguments.get("trace_path", ""))
	if results_path.is_empty() or trace_path.is_empty():
		printerr("Squad bar minimum-size smoke requires results and trace paths.")
		return 1

	var results: Array[Dictionary] = []
	var trace: Array[Dictionary] = []
	var viewport_sizes: Array[Vector2i] = [Vector2i(1536, 864), Vector2i(960, 540)]
	var completed_sizes: Array[Vector2i] = []
	var overall_passed: bool = true
	for viewport_size: Vector2i in viewport_sizes:
		var profile_setup: Dictionary = _prepare_three_card_profile()
		_record_result(
			results,
			"profile_prepared_%dx%d" % [viewport_size.x, viewport_size.y],
			bool(profile_setup.get("passed", false)),
			profile_setup,
		)
		if not bool(profile_setup.get("passed", false)):
			overall_passed = false
			break
		var case_summary: Dictionary = await _run_viewport_case(viewport_size, results, trace)
		if not bool(case_summary.get("passed", false)):
			overall_passed = false
			break
		completed_sizes.append(viewport_size)

	var tuple_identity: Dictionary = {
		"product_hash": str(arguments.get("product_hash", "")),
		"harness_hash": str(arguments.get("harness_hash", "")),
		"environment_fingerprint": str(arguments.get("environment_fingerprint", "")),
	}
	var payload: Dictionary = {
		"schema_version": 1,
		"task_id": "CH01-HERO-SAFE-OVERLAY-SQUAD-BAR-MINIMUM-SIZE-FIX-01",
		"assertion_count": results.size(),
		"passed_count": _count_passed(results),
		"overall_passed": overall_passed and completed_sizes.size() == viewport_sizes.size(),
		"completed_viewport_sizes": _serialize_sizes(completed_sizes),
		"requested_viewport_sizes": _serialize_sizes(viewport_sizes),
		"tuple_identity": tuple_identity,
		"results": results,
	}
	var results_written: bool = _write_json(results_path, payload)
	var trace_written: bool = _write_json(trace_path, {
		"schema_version": 1,
		"event_count": trace.size(),
		"events": trace,
	})
	var passed: bool = bool(payload.get("overall_passed", false)) and results_written and trace_written
	print("SQUAD_BAR_MINIMUM_SIZE_SMOKE=" + JSON.stringify({
		"assertion_count": results.size(),
		"passed_count": _count_passed(results),
		"overall_passed": passed,
	}))
	return 0 if passed else 1


func _prepare_three_card_profile() -> Dictionary:
	var profile_service: Node = get_tree().root.get_node_or_null("PlayerProfileService")
	if profile_service == null or not is_instance_valid(profile_service):
		return {"passed": false, "reason": "profile_service_missing"}
	if not bool(profile_service.call("reset_workflow_test_profile")):
		return {"passed": false, "reason": "workflow_test_profile_reset_failed"}
	var initial_snapshot: Dictionary = profile_service.call("get_profile_snapshot") as Dictionary
	var initial_squad: Array = initial_snapshot.get("squad_hero_ids", []) as Array
	if initial_squad.size() != 1:
		return {"passed": false, "reason": "initial_squad_not_single", "initial_squad": initial_squad}

	var squad_ids: Array[StringName] = [StringName(initial_squad[0])]
	var activated_test_ids: Array[StringName] = []
	var catalog: Object = profile_service.call("get_hero_catalog") as Object
	var heroes: Array = []
	if catalog != null:
		heroes = catalog.get("heroes") as Array
	for hero_value: Variant in heroes:
		var hero: Object = hero_value as Object
		if hero == null or not bool(hero.get("workflow_test")) or activated_test_ids.size() >= 2:
			continue
		var hero_id: StringName = StringName(hero.get("hero_id"))
		var before: Dictionary = profile_service.call("get_profile_snapshot") as Dictionary
		var operation: Object = profile_service.call("request_hero_activation", hero_id, int(before.get("profile_revision", -1))) as Object
		var operation_snapshot: Dictionary = operation.call("as_dictionary") as Dictionary if operation != null else {}
		if not bool(operation_snapshot.get("success", false)):
			return {
				"passed": false,
				"reason": "test_hero_activation_failed",
				"hero_id": hero_id,
				"operation": operation_snapshot,
			}
		activated_test_ids.append(hero_id)
		squad_ids.append(hero_id)
	if activated_test_ids.size() != 2:
		return {
			"passed": false,
			"reason": "two_workflow_test_heroes_not_found",
			"activated_test_ids": activated_test_ids,
		}

	var before_squad: Dictionary = profile_service.call("get_profile_snapshot") as Dictionary
	var squad_operation: Object = profile_service.call("request_hero_squad", squad_ids, int(before_squad.get("profile_revision", -1))) as Object
	var squad_operation_snapshot: Dictionary = squad_operation.call("as_dictionary") as Dictionary if squad_operation != null else {}
	var final_snapshot: Dictionary = profile_service.call("get_profile_snapshot") as Dictionary
	var final_squad: Array = final_snapshot.get("squad_hero_ids", []) as Array
	return {
		"passed": bool(squad_operation_snapshot.get("success", false)) and final_squad.size() == 3,
		"squad_operation": squad_operation_snapshot,
		"squad_hero_ids": final_squad,
		"profile_revision": int(final_snapshot.get("profile_revision", -1)),
	}


func _run_viewport_case(
	viewport_size: Vector2i,
	results: Array[Dictionary],
	trace: Array[Dictionary],
) -> Dictionary:
	var packed_scene: PackedScene = load(CH01_SCENE_PATH) as PackedScene
	if packed_scene == null:
		_record_result(results, _case_id(viewport_size, "scene_resource_loaded"), false, {"path": CH01_SCENE_PATH})
		return {"passed": false, "reason": "scene_resource_missing"}
	var viewport := SubViewport.new()
	viewport.name = "SquadBarMinimumSizeSmoke_%dx%d" % [viewport_size.x, viewport_size.y]
	viewport.size = viewport_size
	viewport.gui_disable_input = true
	viewport.handle_input_locally = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var scene: Node = packed_scene.instantiate()
	if scene == null:
		viewport.free()
		_record_result(results, _case_id(viewport_size, "scene_instantiated"), false, {"path": CH01_SCENE_PATH})
		return {"passed": false, "reason": "scene_instantiation_failed"}

	var viewport_id: int = viewport.get_instance_id()
	var scene_id: int = scene.get_instance_id()
	var viewport_weak: WeakRef = weakref(viewport)
	var scene_weak: WeakRef = weakref(scene)
	add_child(viewport)
	viewport.add_child(scene)
	var readiness: Dictionary = await _wait_for_public_runtime_ready(scene, viewport_weak, scene_weak, trace, viewport_size)
	_record_result(results, _case_id(viewport_size, "public_runtime_ready"), bool(readiness.get("passed", false)), readiness)
	var case_passed: bool = bool(readiness.get("passed", false))
	if case_passed:
		for _frame_index: int in POST_READY_LAYOUT_FRAMES:
			await get_tree().process_frame
		var geometry: Dictionary = _inspect_geometry(scene, viewport_size)
		_record_result(results, _case_id(viewport_size, "content_minimum_drives_region"), bool(geometry.get("content_minimum_drives_region", false)), geometry.get("minimum_size", {}) as Dictionary)
		_record_result(results, _case_id(viewport_size, "three_cards_inside_clip_chain"), bool(geometry.get("three_cards_inside_clip_chain", false)), geometry.get("cards", {}) as Dictionary)
		_record_result(results, _case_id(viewport_size, "four_safe_regions_non_overlapping"), bool(geometry.get("four_safe_regions_non_overlapping", false)), geometry.get("regions", {}) as Dictionary)
		case_passed = (
			bool(geometry.get("content_minimum_drives_region", false))
			and bool(geometry.get("three_cards_inside_clip_chain", false))
			and bool(geometry.get("four_safe_regions_non_overlapping", false))
		)

	var audio_duration_s: float = float((readiness.get("snapshot", {}) as Dictionary).get("audio_duration_s", 0.0))
	var lifecycle: Dictionary = await _release_scene_and_wait(viewport, scene, viewport_weak, scene_weak, audio_duration_s)
	_record_result(results, _case_id(viewport_size, "scene_viewport_released"), bool(lifecycle.get("released", false)), lifecycle)
	_record_result(results, _case_id(viewport_size, "audio_cleanup_window_waited"), bool(lifecycle.get("cleanup_waited", false)), lifecycle)
	trace.append({
		"phase": "after",
		"event": "viewport_case_released",
		"viewport_size": _serialize_size(viewport_size),
		"viewport_instance_id": viewport_id,
		"scene_instance_id": scene_id,
		"lifecycle": lifecycle,
	})
	return {
		"passed": case_passed and bool(lifecycle.get("released", false)) and bool(lifecycle.get("cleanup_waited", false)),
		"viewport_instance_id": viewport_id,
		"scene_instance_id": scene_id,
	}


func _wait_for_public_runtime_ready(
	scene: Node,
	viewport_weak: WeakRef,
	scene_weak: WeakRef,
	trace: Array[Dictionary],
	viewport_size: Vector2i,
) -> Dictionary:
	if not scene.has_method("get_test_presentation_snapshot"):
		return {"passed": false, "reason": "presentation_snapshot_unavailable", "snapshot": {}}
	var consecutive_ready_frames: int = 0
	var last_snapshot: Dictionary = {}
	for sample_index: int in READY_FRAME_LIMIT:
		last_snapshot = scene.call("get_test_presentation_snapshot") as Dictionary
		var history: Array = last_snapshot.get("loading_history", []) as Array
		var ready_now: bool = (
			is_instance_valid(viewport_weak.get_ref())
			and is_instance_valid(scene_weak.get_ref())
			and not bool(last_snapshot.get("loading_visible", true))
			and is_equal_approx(float(last_snapshot.get("loading_progress", -1.0)), 6.0)
			and not history.is_empty()
			and is_equal_approx(float(history.back()), 6.0)
			and StringName(last_snapshot.get("music_state", &"")) == &"prepare"
		)
		consecutive_ready_frames = consecutive_ready_frames + 1 if ready_now else 0
		trace.append({
			"phase": "action",
			"event": "public_readiness_sample",
			"viewport_size": _serialize_size(viewport_size),
			"sample_index": sample_index,
			"ready_now": ready_now,
			"consecutive_ready_frames": consecutive_ready_frames,
			"loading_visible": bool(last_snapshot.get("loading_visible", true)),
			"loading_progress": float(last_snapshot.get("loading_progress", -1.0)),
			"loading_history_last": float(history.back()) if not history.is_empty() else -1.0,
			"music_state": str(last_snapshot.get("music_state", &"")),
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
		"reason": "presentation_snapshot_not_stable",
		"consecutive_ready_frames": consecutive_ready_frames,
		"snapshot": last_snapshot.duplicate(true),
	}


func _inspect_geometry(scene: Node, viewport_size: Vector2i) -> Dictionary:
	var overlay_root: Control = scene.find_child("HeroOverlaySafeLayoutRoot", true, false) as Control
	var hud_panel: Control = scene.find_child("TopLeftPanel", true, false) as Control
	var squad_bar: Control = scene.find_child("HeroSquadSelectionBar", true, false) as Control
	var squad_cards: Control = scene.find_child("HeroSquadSelectionCards", true, false) as Control
	if overlay_root == null or hud_panel == null or squad_bar == null or squad_cards == null:
		return {
			"content_minimum_drives_region": false,
			"three_cards_inside_clip_chain": false,
			"four_safe_regions_non_overlapping": false,
			"minimum_size": {"reason": "required_control_missing"},
			"cards": {"reason": "required_control_missing"},
			"regions": {"reason": "required_control_missing"},
		}
	var squad_region: Control = overlay_root.call("get_squad_region") as Control
	var skill_region: Control = overlay_root.call("get_skill_region") as Control
	var detail_region: Control = overlay_root.call("get_detail_region") as Control
	if squad_region == null or skill_region == null or detail_region == null:
		return {
			"content_minimum_drives_region": false,
			"three_cards_inside_clip_chain": false,
			"four_safe_regions_non_overlapping": false,
			"minimum_size": {"reason": "safe_region_missing"},
			"cards": {"reason": "safe_region_missing"},
			"regions": {"reason": "safe_region_missing"},
		}

	var reported_minimum: Vector2 = overlay_root.call("get_squad_content_minimum_size") as Vector2
	var actual_content_minimum: Vector2 = squad_bar.get_combined_minimum_size()
	var expected_region_height: float = maxf(SQUAD_REGION_EMPTY_FLOOR, actual_content_minimum.y)
	var minimum_passed: bool = (
		reported_minimum.is_equal_approx(actual_content_minimum)
		and is_equal_approx(squad_region.custom_minimum_size.y, expected_region_height)
		and squad_region.size.y + 0.01 >= actual_content_minimum.y
		and squad_bar.clip_contents
	)

	var viewport_rect := Rect2(Vector2.ZERO, Vector2(viewport_size))
	var card_snapshots: Array[Dictionary] = []
	var cards_inside: bool = squad_cards.get_child_count() == 3
	for child: Node in squad_cards.get_children():
		var card: Control = child as Control
		if card == null:
			cards_inside = false
			continue
		var clip_check: Dictionary = _inspect_clip_chain(card, viewport_rect)
		cards_inside = cards_inside and bool(clip_check.get("fully_inside", false))
		card_snapshots.append({
			"name": str(card.name),
			"rect": _serialize_rect(card.get_global_rect()),
			"combined_minimum_size": _serialize_vector(card.get_combined_minimum_size()),
			"clip_chain": clip_check,
		})

	var regions: Array[Control] = [hud_panel, skill_region, detail_region, squad_region]
	var region_snapshots: Array[Dictionary] = []
	var regions_passed: bool = true
	for region: Control in regions:
		var rect: Rect2 = region.get_global_rect()
		var inside_viewport: bool = _rect_encloses_with_tolerance(viewport_rect, rect)
		regions_passed = regions_passed and inside_viewport
		region_snapshots.append({
			"name": str(region.name),
			"rect": _serialize_rect(rect),
			"inside_viewport": inside_viewport,
		})
	for first_index: int in regions.size():
		for second_index: int in range(first_index + 1, regions.size()):
			regions_passed = regions_passed and not regions[first_index].get_global_rect().intersects(regions[second_index].get_global_rect())

	return {
		"content_minimum_drives_region": minimum_passed,
		"three_cards_inside_clip_chain": cards_inside,
		"four_safe_regions_non_overlapping": regions_passed,
		"minimum_size": {
			"reported_content_minimum": _serialize_vector(reported_minimum),
			"actual_content_minimum": _serialize_vector(actual_content_minimum),
			"squad_region_custom_minimum": _serialize_vector(squad_region.custom_minimum_size),
			"squad_region_size": _serialize_vector(squad_region.size),
			"squad_bar_size": _serialize_vector(squad_bar.size),
			"clip_contents": squad_bar.clip_contents,
			"empty_floor": SQUAD_REGION_EMPTY_FLOOR,
		},
		"cards": {
			"actual_count": squad_cards.get_child_count(),
			"expected_from_profile": 3,
			"items": card_snapshots,
		},
		"regions": {
			"items": region_snapshots,
			"pairwise_non_overlapping": regions_passed,
		},
	}


func _inspect_clip_chain(control: Control, viewport_rect: Rect2) -> Dictionary:
	var target_rect: Rect2 = control.get_global_rect()
	var chain: Array[Dictionary] = []
	var fully_inside: bool = _rect_encloses_with_tolerance(viewport_rect, target_rect)
	var ancestor: Node = control.get_parent()
	while ancestor != null and ancestor != get_tree().root:
		var ancestor_control: Control = ancestor as Control
		if ancestor_control != null and ancestor_control.clip_contents:
			var ancestor_rect: Rect2 = ancestor_control.get_global_rect()
			var inside_ancestor: bool = _rect_encloses_with_tolerance(ancestor_rect, target_rect)
			fully_inside = fully_inside and inside_ancestor
			chain.append({
				"name": str(ancestor_control.name),
				"rect": _serialize_rect(ancestor_rect),
				"inside": inside_ancestor,
			})
		ancestor = ancestor.get_parent()
	return {
		"fully_inside": fully_inside,
		"viewport_rect": _serialize_rect(viewport_rect),
		"clip_ancestors": chain,
	}


func _release_scene_and_wait(
	viewport: SubViewport,
	scene: Node,
	viewport_weak: WeakRef,
	scene_weak: WeakRef,
	audio_duration_s: float,
) -> Dictionary:
	viewport.queue_free()
	viewport = null
	scene = null
	var release_frames: int = 0
	while release_frames < RELEASE_FRAME_LIMIT:
		await get_tree().process_frame
		release_frames += 1
		if not is_instance_valid(viewport_weak.get_ref()) and not is_instance_valid(scene_weak.get_ref()):
			break
	var released: bool = not is_instance_valid(viewport_weak.get_ref()) and not is_instance_valid(scene_weak.get_ref())
	var required_cleanup_s: float = maxf(audio_duration_s + AUDIO_CLEANUP_MARGIN_S, AUDIO_CLEANUP_MARGIN_S)
	var cleanup_start_ms: int = Time.get_ticks_msec()
	var cleanup_timer: SceneTreeTimer = get_tree().create_timer(required_cleanup_s, true, false, true)
	var cleanup_frames: int = 0
	while cleanup_timer.time_left > 0.0 or cleanup_frames < MIN_AUDIO_CLEANUP_FRAME_COUNT:
		await get_tree().process_frame
		cleanup_frames += 1
	var cleanup_waited_ms: int = Time.get_ticks_msec() - cleanup_start_ms
	var cleanup_waited: bool = (
		cleanup_waited_ms >= ceili(required_cleanup_s * 1000.0)
		and cleanup_frames >= MIN_AUDIO_CLEANUP_FRAME_COUNT
	)
	return {
		"released": released,
		"release_frames": release_frames,
		"audio_duration_s": audio_duration_s,
		"required_cleanup_s": required_cleanup_s,
		"cleanup_waited_ms": cleanup_waited_ms,
		"cleanup_frames": cleanup_frames,
		"cleanup_waited": cleanup_waited,
	}


func _record_result(results: Array[Dictionary], result_id: String, passed: bool, actual: Dictionary) -> void:
	results.append({"result_id": result_id, "passed": passed, "actual": actual})


func _count_passed(results: Array[Dictionary]) -> int:
	var passed_count: int = 0
	for result: Dictionary in results:
		if bool(result.get("passed", false)):
			passed_count += 1
	return passed_count


func _case_id(viewport_size: Vector2i, suffix: String) -> String:
	return "%dx%d_%s" % [viewport_size.x, viewport_size.y, suffix]


func _rect_encloses_with_tolerance(outer: Rect2, inner: Rect2) -> bool:
	return (
		inner.position.x + 0.01 >= outer.position.x
		and inner.position.y + 0.01 >= outer.position.y
		and inner.end.x <= outer.end.x + 0.01
		and inner.end.y <= outer.end.y + 0.01
	)


func _serialize_rect(rect: Rect2) -> Dictionary:
	return {
		"x": rect.position.x,
		"y": rect.position.y,
		"width": rect.size.x,
		"height": rect.size.y,
		"right": rect.end.x,
		"bottom": rect.end.y,
	}


func _serialize_vector(value: Vector2) -> Dictionary:
	return {"x": value.x, "y": value.y}


func _serialize_size(value: Vector2i) -> Dictionary:
	return {"width": value.x, "height": value.y}


func _serialize_sizes(values: Array[Vector2i]) -> Array[Dictionary]:
	var serialized: Array[Dictionary] = []
	for value: Vector2i in values:
		serialized.append(_serialize_size(value))
	return serialized


func _write_json(path: String, payload: Dictionary) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("Unable to write squad bar minimum-size smoke evidence: " + path)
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
		if parts.size() == 2:
			parsed[parts[0].replace("-", "_")] = parts[1]
	return parsed

