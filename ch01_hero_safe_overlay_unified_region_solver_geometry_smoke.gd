extends Node

## Non-interactive geometry evidence for the unified safe-region solver.
## It records each structural predicate separately and never injects player input.

const CH01_SCENE_PATH: String = "res://ch01_demo_scene.tscn"
const READY_FRAME_LIMIT: int = 180
const READY_STABLE_FRAME_COUNT: int = 3
const RELEASE_FRAME_LIMIT: int = 30
const MIN_AUDIO_CLEANUP_FRAME_COUNT: int = 5
const AUDIO_CLEANUP_MARGIN_S: float = 0.12
const WORKFLOW_TEST_HERO_IDS: Array[StringName] = [&"workflow_test_hero_1", &"workflow_test_hero_2", &"workflow_test_hero_3"]
const WORKFLOW_TEST_FRAGMENT_SEED: int = 30
const WORKFLOW_TEST_ACTIVATION_COST: int = 2


func _ready() -> void:
	var exit_code: int = await _run_smoke()
	get_tree().quit(exit_code)


func _run_smoke() -> int:
	var arguments := _parse_user_arguments(OS.get_cmdline_user_args())
	var results_path: String = str(arguments.get("results_path", ""))
	var trace_path: String = str(arguments.get("trace_path", ""))
	if results_path.is_empty() or trace_path.is_empty():
		printerr("Unified region solver geometry smoke requires results and trace paths.")
		return 1

	var results: Array[Dictionary] = []
	var trace: Array[Dictionary] = []
	var completed_viewports: Array[Vector2i] = []
	var requested_viewports: Array[Vector2i] = [Vector2i(1536, 864), Vector2i(960, 540)]
	var fixture_result: Dictionary = _prepare_three_hero_fixture(results, trace)
	var overall_passed: bool = bool(fixture_result.get("passed", false))
	if overall_passed:
		for viewport_size: Vector2i in requested_viewports:
			var case_result: Dictionary = await _run_viewport_case(viewport_size, results, trace)
			if not bool(case_result.get("passed", false)):
				overall_passed = false
				break
			completed_viewports.append(viewport_size)

	var payload := {
		"schema_version": 1,
		"task_id": "CH01-HERO-SAFE-OVERLAY-UNIFIED-REGION-SOLVER-IMPLEMENTATION-01",
		"assertion_count": results.size(),
		"passed_count": _count_passed(results),
		"overall_passed": overall_passed and completed_viewports.size() == requested_viewports.size(),
		"requested_viewports": _serialize_sizes(requested_viewports),
		"completed_viewports": _serialize_sizes(completed_viewports),
		"tuple_identity": {
			"product_hash": str(arguments.get("product_hash", "")),
			"harness_hash": str(arguments.get("harness_hash", "")),
			"environment_fingerprint": str(arguments.get("environment_fingerprint", "")),
		},
		"results": results,
	}
	var results_written := _write_json(results_path, payload)
	var trace_written := _write_json(trace_path, {
		"schema_version": 1,
		"event_count": trace.size(),
		"events": trace,
	})
	var passed := bool(payload.get("overall_passed", false)) and results_written and trace_written
	print("UNIFIED_REGION_SOLVER_GEOMETRY_SMOKE=" + JSON.stringify({
		"assertion_count": results.size(),
		"passed_count": _count_passed(results),
		"overall_passed": passed,
	}))
	return 0 if passed else 1


func _prepare_three_hero_fixture(results: Array[Dictionary], trace: Array[Dictionary]) -> Dictionary:
	## This fixture finishes before any SubViewport or Ch01 scene is created.
	var profile_service: PlayerProfileService = get_node_or_null("/root/PlayerProfileService") as PlayerProfileService
	var seed_profile := PlayerProfile.new()
	seed_profile.universal_fragment_balance = WORKFLOW_TEST_FRAGMENT_SEED
	var repository := InMemoryProfileRepository.new(seed_profile)
	var configured: bool = profile_service != null and is_instance_valid(profile_service) and profile_service.configure_repository(repository)
	var configured_snapshot: Dictionary = profile_service.get_profile_snapshot() if configured else {}
	var configured_passed: bool = configured and int(configured_snapshot.get("universal_fragment_balance", -1)) == WORKFLOW_TEST_FRAGMENT_SEED and int(configured_snapshot.get("profile_revision", -1)) == 0
	_record_result(results, "three_hero_fixture_repository_configured", configured_passed, {
		"repository_class": repository.get_class(),
		"profile_revision": int(configured_snapshot.get("profile_revision", -1)),
		"universal_fragment_balance": int(configured_snapshot.get("universal_fragment_balance", -1)),
	})
	trace.append({"phase": "three_hero_fixture", "action": "configure_repository", "passed": configured_passed, "snapshot": configured_snapshot})
	if not configured_passed:
		return {"passed": false, "reason": "three_hero_fixture_repository_unavailable"}

	for hero_id: StringName in WORKFLOW_TEST_HERO_IDS:
		var before_snapshot: Dictionary = profile_service.get_profile_snapshot()
		var before_state: Dictionary = _hero_fixture_state(before_snapshot, hero_id)
		var expected_revision: int = int(before_snapshot.get("profile_revision", -1))
		var operation: HeroProfileOperationResult = profile_service.request_hero_activation(hero_id, expected_revision)
		var after_snapshot: Dictionary = profile_service.get_profile_snapshot()
		var after_state: Dictionary = _hero_fixture_state(after_snapshot, hero_id)
		var activation_passed: bool = operation != null and operation.success and operation.previous_revision == expected_revision and operation.current_revision == expected_revision + 1 and bool(after_state.get("activated", false)) and int(before_state.get("exclusive_fragments", -1)) == WORKFLOW_TEST_FRAGMENT_SEED and int(after_state.get("exclusive_fragments", -1)) == WORKFLOW_TEST_FRAGMENT_SEED - WORKFLOW_TEST_ACTIVATION_COST and int(before_snapshot.get("universal_fragment_balance", -1)) == WORKFLOW_TEST_FRAGMENT_SEED and int(after_snapshot.get("universal_fragment_balance", -1)) == WORKFLOW_TEST_FRAGMENT_SEED
		_record_result(results, "three_hero_fixture_activation_%s" % hero_id, activation_passed, {
			"hero_id": hero_id,
			"before_revision": expected_revision,
			"after_revision": int(after_snapshot.get("profile_revision", -1)),
			"before_state": before_state,
			"after_state": after_state,
			"before_universal_fragment_balance": int(before_snapshot.get("universal_fragment_balance", -1)),
			"after_universal_fragment_balance": int(after_snapshot.get("universal_fragment_balance", -1)),
			"operation": operation.as_dictionary() if operation != null else {},
		})
		trace.append({"phase": "three_hero_fixture", "action": "activate", "hero_id": hero_id, "before_snapshot": before_snapshot, "after_snapshot": after_snapshot, "operation": operation.as_dictionary() if operation != null else {}})
		if not activation_passed:
			return {"passed": false, "reason": "three_hero_activation_failed", "hero_id": hero_id}

	var squad_before: Dictionary = profile_service.get_profile_snapshot()
	var squad_revision: int = int(squad_before.get("profile_revision", -1))
	var squad_operation: HeroProfileOperationResult = profile_service.request_hero_squad(WORKFLOW_TEST_HERO_IDS, squad_revision)
	var squad_after: Dictionary = profile_service.get_profile_snapshot()
	var actual_squad: Array = squad_after.get("squad_hero_ids", []) as Array
	var squad_matches: bool = actual_squad.size() == WORKFLOW_TEST_HERO_IDS.size()
	for squad_index: int in WORKFLOW_TEST_HERO_IDS.size():
		squad_matches = squad_matches and StringName(actual_squad[squad_index]) == WORKFLOW_TEST_HERO_IDS[squad_index]
	var all_activated: bool = true
	for hero_id: StringName in WORKFLOW_TEST_HERO_IDS:
		all_activated = all_activated and bool(_hero_fixture_state(squad_after, hero_id).get("activated", false))
	var squad_passed: bool = squad_operation != null and squad_operation.success and squad_operation.previous_revision == squad_revision and squad_operation.current_revision == squad_revision + 1 and squad_matches and all_activated and actual_squad.size() == 3
	_record_result(results, "three_hero_fixture_ordered_squad", squad_passed, {
		"before_revision": squad_revision,
		"after_revision": int(squad_after.get("profile_revision", -1)),
		"expected_squad_hero_ids": WORKFLOW_TEST_HERO_IDS,
		"actual_squad_hero_ids": actual_squad,
		"all_activated": all_activated,
		"operation": squad_operation.as_dictionary() if squad_operation != null else {},
	})
	trace.append({"phase": "three_hero_fixture", "action": "request_hero_squad", "before_snapshot": squad_before, "after_snapshot": squad_after, "operation": squad_operation.as_dictionary() if squad_operation != null else {}})
	return {"passed": squad_passed, "reason": "" if squad_passed else "three_hero_ordered_squad_failed", "final_snapshot": squad_after}


func _hero_fixture_state(snapshot: Dictionary, hero_id: StringName) -> Dictionary:
	var hero_states: Dictionary = snapshot.get("hero_states", {}) as Dictionary
	return (hero_states.get(hero_id, {}) as Dictionary).duplicate(true)


func _run_viewport_case(viewport_size: Vector2i, results: Array[Dictionary], trace: Array[Dictionary]) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.name = "UnifiedRegionGeometryViewport_%dx%d" % [viewport_size.x, viewport_size.y]
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var scene_resource := load(CH01_SCENE_PATH) as PackedScene
	if scene_resource == null:
		_record_result(results, "scene_resource_%dx%d" % [viewport_size.x, viewport_size.y], false, {"reason": "scene_resource_unavailable"})
		await _release_viewport(viewport, 0.0, trace, viewport_size)
		return {"passed": false}
	var scene := scene_resource.instantiate() as Node
	if scene == null:
		_record_result(results, "scene_instance_%dx%d" % [viewport_size.x, viewport_size.y], false, {"reason": "scene_instance_unavailable"})
		await _release_viewport(viewport, 0.0, trace, viewport_size)
		return {"passed": false}
	viewport.add_child(scene)
	var ready_result: Dictionary = await _await_presentation_ready(scene, viewport_size, trace)
	_record_result(results, "presentation_ready_%dx%d" % [viewport_size.x, viewport_size.y], bool(ready_result.get("passed", false)), ready_result)
	if not bool(ready_result.get("passed", false)):
		await _release_viewport(viewport, float(ready_result.get("audio_duration_s", 0.0)), trace, viewport_size)
		return {"passed": false}

	var panel_result: Dictionary = _record_panel_geometry(scene, viewport_size, results, trace)
	var audio_duration_s: float = float(ready_result.get("audio_duration_s", 0.0))
	var release_result: Dictionary = await _release_viewport(viewport, audio_duration_s, trace, viewport_size)
	_record_result(results, "release_lifecycle_%dx%d" % [viewport_size.x, viewport_size.y], bool(release_result.get("passed", false)), release_result)
	return {"passed": bool(panel_result.get("passed", false)) and bool(release_result.get("passed", false))}


func _await_presentation_ready(scene: Node, viewport_size: Vector2i, trace: Array[Dictionary]) -> Dictionary:
	var stable_frames := 0
	var last_snapshot: Dictionary = {}
	for frame_index: int in READY_FRAME_LIMIT:
		await get_tree().process_frame
		if scene == null or not is_instance_valid(scene) or not scene.has_method("get_test_presentation_snapshot"):
			return {"passed": false, "reason": "scene_or_presentation_snapshot_unavailable", "frame": frame_index}
		var snapshot: Dictionary = scene.call("get_test_presentation_snapshot") as Dictionary
		last_snapshot = snapshot
		var history: Array = snapshot.get("loading_history", []) as Array
		var history_complete := not history.is_empty() and int(history.back()) == 6
		var ready: bool = not bool(snapshot.get("loading_visible", true)) and is_equal_approx(float(snapshot.get("loading_progress", -1.0)), 6.0) and history_complete and snapshot.get("music_state", &"") == &"prepare"
		trace.append({
			"phase": "presentation_ready",
			"viewport": _serialize_size(viewport_size),
			"frame": frame_index,
			"ready": ready,
			"loading_visible": snapshot.get("loading_visible", true),
			"loading_progress": snapshot.get("loading_progress", -1.0),
			"loading_history_last": history.back() if not history.is_empty() else -1,
			"music_state": snapshot.get("music_state", &""),
		})
		if ready:
			stable_frames += 1
			if stable_frames >= READY_STABLE_FRAME_COUNT:
				return {"passed": true, "frame": frame_index, "audio_duration_s": float(snapshot.get("audio_duration_s", 0.0)), "snapshot": snapshot}
		else:
			stable_frames = 0
	return {"passed": false, "reason": "presentation_ready_timeout", "snapshot": last_snapshot, "audio_duration_s": float(last_snapshot.get("audio_duration_s", 0.0))}


func _record_panel_geometry(scene: Node, viewport_size: Vector2i, results: Array[Dictionary], trace: Array[Dictionary]) -> Dictionary:
	var panel_names: Array[StringName] = [&"TopLeftPanel", &"HeroSkillWorkflowTestPanel", &"HeroCardSlotPanel", &"HeroSquadSelectionBar"]
	var controls: Dictionary[StringName, Control] = {}
	for panel_name: StringName in panel_names:
		var control := scene.find_child(panel_name, true, false) as Control
		var valid := control != null and is_instance_valid(control)
		_record_result(results, "panel_exists_%s_%dx%d" % [panel_name, viewport_size.x, viewport_size.y], valid, {"node_name": panel_name})
		if not valid:
			return {"passed": false, "reason": "required_panel_missing", "node_name": panel_name}
		controls[panel_name] = control

	var viewport_rect := Rect2(Vector2.ZERO, Vector2(viewport_size))
	for panel_name: StringName in panel_names:
		var control: Control = controls[panel_name]
		var rect := control.get_global_rect()
		var in_viewport := control.visible and viewport_rect.encloses(rect)
		_record_result(results, "panel_viewport_%s_%dx%d" % [panel_name, viewport_size.x, viewport_size.y], in_viewport, _control_snapshot(control, viewport_rect))
		trace.append({"phase": "panel_geometry", "viewport": _serialize_size(viewport_size), "node_name": panel_name, "snapshot": _control_snapshot(control, viewport_rect)})
		if not in_viewport:
			return {"passed": false, "reason": "panel_outside_viewport", "node_name": panel_name}

	for first_index: int in panel_names.size():
		for second_index: int in range(first_index + 1, panel_names.size()):
			var first_name: StringName = panel_names[first_index]
			var second_name: StringName = panel_names[second_index]
			var overlap := controls[first_name].get_global_rect().intersection(controls[second_name].get_global_rect()).has_area()
			_record_result(results, "panel_non_overlap_%s_%s_%dx%d" % [first_name, second_name, viewport_size.x, viewport_size.y], not overlap, {"first": _rect_snapshot(controls[first_name].get_global_rect()), "second": _rect_snapshot(controls[second_name].get_global_rect()), "overlap": overlap})
			if overlap:
				return {"passed": false, "reason": "panels_overlap", "first": first_name, "second": second_name}

	var layout_snapshot: Dictionary = scene.call("get_hero_overlay_layout_contract_snapshot") as Dictionary if scene.has_method("get_hero_overlay_layout_contract_snapshot") else {}
	var root_ready := bool(layout_snapshot.get("layout_contract_ready", false))
	_record_result(results, "layout_contract_%dx%d" % [viewport_size.x, viewport_size.y], root_ready, layout_snapshot)
	if not root_ready:
		return {"passed": false, "reason": "layout_contract_not_ready", "layout_snapshot": layout_snapshot}

	var squad_bar: Control = controls[&"HeroSquadSelectionBar"]
	var squad_cards := squad_bar.find_child("HeroSquadSelectionCards", true, false) as Control
	var cards_valid := squad_cards != null and is_instance_valid(squad_cards)
	_record_result(results, "squad_cards_container_%dx%d" % [viewport_size.x, viewport_size.y], cards_valid, {"node_name": "HeroSquadSelectionCards"})
	if not cards_valid:
		return {"passed": false, "reason": "squad_cards_container_missing"}
	var card_buttons: Array[Control] = []
	for child: Node in squad_cards.get_children():
		var card := child as Control
		if card != null and is_instance_valid(card):
			card_buttons.append(card)
	var has_three_cards := card_buttons.size() == 3
	_record_result(results, "squad_card_count_%dx%d" % [viewport_size.x, viewport_size.y], has_three_cards, {"count": card_buttons.size()})
	if not has_three_cards:
		return {"passed": false, "reason": "expected_three_squad_cards", "count": card_buttons.size()}
	var input_controller: HeroCardHUDInputController = scene.find_child("HeroCardHUDInput", true, false) as HeroCardHUDInputController
	var controller_valid: bool = input_controller != null and is_instance_valid(input_controller)
	_record_result(results, "squad_card_public_controller_%dx%d" % [viewport_size.x, viewport_size.y], controller_valid, {"node_name": "HeroCardHUDInput"})
	if not controller_valid:
		return {"passed": false, "reason": "squad_card_public_controller_missing"}
	var selection_snapshot: Dictionary = input_controller.get_squad_selection_snapshot()
	var snapshot_cards: Array = selection_snapshot.get("cards", []) as Array
	var snapshot_ids: Dictionary[StringName, bool] = {}
	for snapshot_card: Dictionary in snapshot_cards:
		snapshot_ids[StringName(snapshot_card.get("hero_id", &""))] = true
	for card_index: int in card_buttons.size():
		var expected_hero_id: StringName = WORKFLOW_TEST_HERO_IDS[card_index]
		var card: Control = card_buttons[card_index]
		var public_button: Button = input_controller.get_squad_card_button(expected_hero_id)
		var identity_matches: bool = card.name == "HeroSquadCard_%s" % expected_hero_id and public_button == card and snapshot_ids.has(expected_hero_id)
		_record_result(results, "squad_card_identity_%s_%dx%d" % [expected_hero_id, viewport_size.x, viewport_size.y], identity_matches, {
			"expected_hero_id": expected_hero_id,
			"actual_node_name": card.name,
			"public_button_matches_child": public_button == card,
			"selection_snapshot_contains_hero_id": snapshot_ids.has(expected_hero_id),
			"selection_snapshot": selection_snapshot,
		})
		if not identity_matches:
			return {"passed": false, "reason": "squad_card_identity_mismatch", "hero_id": expected_hero_id}
	for card_index: int in card_buttons.size():
		var card: Control = card_buttons[card_index]
		var fully_visible := card.visible and card.get_global_rect().size.y >= 64.0 and _is_inside_viewport_and_clip_chain(card, viewport_rect)
		_record_result(results, "squad_card_clip_chain_%d_%dx%d" % [card_index, viewport_size.x, viewport_size.y], fully_visible, _control_snapshot(card, viewport_rect))
		if not fully_visible:
			return {"passed": false, "reason": "squad_card_clipped", "card_index": card_index}
	var squad_height_correct := is_equal_approx(squad_bar.get_global_rect().size.y, 97.0) and squad_bar.clip_contents
	_record_result(results, "squad_height_and_clip_%dx%d" % [viewport_size.x, viewport_size.y], squad_height_correct, {"height": squad_bar.get_global_rect().size.y, "clip_contents": squad_bar.clip_contents})
	return {"passed": squad_height_correct}


func _is_inside_viewport_and_clip_chain(control: Control, viewport_rect: Rect2) -> bool:
	var target_rect := control.get_global_rect()
	if not viewport_rect.encloses(target_rect):
		return false
	var cursor: Node = control.get_parent()
	while cursor != null:
		var ancestor := cursor as Control
		if ancestor != null and is_instance_valid(ancestor) and ancestor.clip_contents and not ancestor.get_global_rect().encloses(target_rect):
			return false
		cursor = cursor.get_parent()
	return true


func _release_viewport(viewport: SubViewport, audio_duration_s: float, trace: Array[Dictionary], viewport_size: Vector2i) -> Dictionary:
	if viewport == null or not is_instance_valid(viewport):
		return {"passed": true, "reason": "viewport_already_invalid"}
	var viewport_ref: WeakRef = weakref(viewport)
	viewport.queue_free()
	var started_ms := Time.get_ticks_msec()
	var waited_frames := 0
	while waited_frames < RELEASE_FRAME_LIMIT:
		await get_tree().process_frame
		waited_frames += 1
		var elapsed_s := float(Time.get_ticks_msec() - started_ms) / 1000.0
		if waited_frames >= MIN_AUDIO_CLEANUP_FRAME_COUNT and elapsed_s >= audio_duration_s + AUDIO_CLEANUP_MARGIN_S:
			break
	var viewport_released := viewport_ref.get_ref() == null
	trace.append({"phase": "release", "viewport": _serialize_size(viewport_size), "waited_frames": waited_frames, "waited_ms": Time.get_ticks_msec() - started_ms, "required_audio_cleanup_ms": roundi((audio_duration_s + AUDIO_CLEANUP_MARGIN_S) * 1000.0), "viewport_released": viewport_released})
	return {"passed": viewport_released and waited_frames >= MIN_AUDIO_CLEANUP_FRAME_COUNT, "waited_frames": waited_frames, "audio_duration_s": audio_duration_s, "viewport_released": viewport_released}


func _control_snapshot(control: Control, viewport_rect: Rect2) -> Dictionary:
	var button := control as BaseButton
	return {
		"node_path": str(control.get_path()),
		"visible": control.visible,
		"disabled": button.disabled if button != null else false,
		"clip_contents": control.clip_contents,
		"rect": _rect_snapshot(control.get_global_rect()),
		"viewport_rect": _rect_snapshot(viewport_rect),
		"combined_minimum_size": _vector_snapshot(control.get_combined_minimum_size()),
	}


func _record_result(results: Array[Dictionary], assertion_id: String, passed: bool, detail: Dictionary) -> void:
	results.append({"assertion_id": assertion_id, "passed": passed, "detail": detail})


func _count_passed(results: Array[Dictionary]) -> int:
	var count := 0
	for result: Dictionary in results:
		if bool(result.get("passed", false)):
			count += 1
	return count


func _parse_user_arguments(arguments: PackedStringArray) -> Dictionary:
	var parsed := {}
	for argument: String in arguments:
		var separator_index := argument.find("=")
		if separator_index <= 2 or not argument.begins_with("--"):
			continue
		parsed[argument.substr(2, separator_index - 2)] = argument.substr(separator_index + 1)
	return parsed


func _serialize_sizes(sizes: Array[Vector2i]) -> Array[Dictionary]:
	var serialized: Array[Dictionary] = []
	for size: Vector2i in sizes:
		serialized.append(_serialize_size(size))
	return serialized


func _serialize_size(size: Vector2i) -> Dictionary:
	return {"width": size.x, "height": size.y}


func _rect_snapshot(rect: Rect2) -> Dictionary:
	return {"x": rect.position.x, "y": rect.position.y, "width": rect.size.x, "height": rect.size.y}


func _vector_snapshot(value: Vector2) -> Dictionary:
	return {"x": value.x, "y": value.y}


func _write_json(path: String, payload: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload, "\t") + "\n")
	file.close()
	return true

