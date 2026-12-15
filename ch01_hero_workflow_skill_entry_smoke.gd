extends Node

const OUTPUT_ARG_PREFIX: String = "--workflow-skill-entry-output="
const VIEWPORT_ARG_PREFIX: String = "--workflow-skill-entry-viewport="
const CATALOG: HeroSystemCatalog = preload("res://hero_system_catalog.tres")

const TEST_HERO_1: StringName = &"workflow_test_hero_1"
const TEST_HERO_2: StringName = &"workflow_test_hero_2"
const TEST_HERO_3: StringName = &"workflow_test_hero_3"
const FORMAL_HERO: StringName = &"ch01_macrophage_shooter"

const EARLY_CAST_BUTTONS: Dictionary[int, StringName] = {
	HeroSkillDefinition.AbilityKind.SELF_AOE: &"HeroSkillEarlyCastSelfAoeButton",
	HeroSkillDefinition.AbilityKind.SINGLE_TARGET_ATTACK: &"HeroSkillEarlyCastSingleTargetButton",
	HeroSkillDefinition.AbilityKind.MULTI_TARGET_ATTACK: &"HeroSkillEarlyCastMultiTargetButton",
}


class SmokeEnemy:
	extends Node2D

	var hp: int = 20

	func is_alive() -> bool:
		return hp > 0

	func take_damage(amount: int) -> void:
		hp = maxi(hp - maxi(amount, 0), 0)


class SmokeHeroController:
	extends HeroCardDemoController

	var smoke_runtime: HeroSkillRuntimeController
	var smoke_hero: HeroCardGrayboxActor

	func get_skill_runtime() -> HeroSkillRuntimeController:
		return smoke_runtime

	func get_active_hero() -> HeroCardGrayboxActor:
		return smoke_hero


var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _trace: Array[Dictionary] = []
var _runtime_events: Array[Dictionary] = []
var _pressed_counts: Dictionary[StringName, int] = {}
var _reported_skill_minimum_size: Vector2 = Vector2.ZERO


func _ready() -> void:
	call_deferred("_run_smoke")


func _run_smoke() -> void:
	_output_dir = _read_output_directory()
	_assert_result(
		&"evidence_output_ready",
		not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK,
		{"output_dir": _output_dir},
	)
	if not _last_passed():
		_finish(1)
		return

	var hero_one: HeroDefinition = CATALOG.get_hero(TEST_HERO_1)
	var hero_two: HeroDefinition = CATALOG.get_hero(TEST_HERO_2)
	var hero_three: HeroDefinition = CATALOG.get_hero(TEST_HERO_3)
	var formal_hero: HeroDefinition = CATALOG.get_hero(FORMAL_HERO)
	var expected_kinds: Array[int] = [
		HeroSkillDefinition.AbilityKind.SELF_AOE,
		HeroSkillDefinition.AbilityKind.SINGLE_TARGET_ATTACK,
		HeroSkillDefinition.AbilityKind.MULTI_TARGET_ATTACK,
		HeroSkillDefinition.AbilityKind.TARGETED_AOE,
	]
	var actual_kinds: Array[int] = []
	if hero_one != null:
		for skill: HeroSkillDefinition in hero_one.skills:
			actual_kinds.append(skill.ability_kind if skill != null else -1)
	actual_kinds.sort()
	expected_kinds.sort()
	_assert_result(
		&"workflow_test_hero_1_has_exact_four_existing_skills",
		hero_one != null and hero_one.skills.size() == expected_kinds.size() and actual_kinds == expected_kinds,
		{"hero_id": TEST_HERO_1, "skill_count": hero_one.skills.size() if hero_one != null else -1, "ability_kinds": actual_kinds},
	)
	var formal_kinds: Array[int] = []
	if formal_hero != null:
		for skill: HeroSkillDefinition in formal_hero.skills:
			formal_kinds.append(skill.ability_kind if skill != null else -1)
	formal_kinds.sort()
	_assert_result(
		&"formal_hero_retains_original_four_skills",
		formal_hero != null and formal_hero.skills.size() == expected_kinds.size() and formal_kinds == expected_kinds,
		{"hero_id": FORMAL_HERO, "skill_count": formal_hero.skills.size() if formal_hero != null else -1, "ability_kinds": formal_kinds},
	)
	_assert_result(
		&"workflow_test_hero_2_has_no_skills",
		hero_two != null and hero_two.skills.is_empty(),
		{"hero_id": TEST_HERO_2, "skill_count": hero_two.skills.size() if hero_two != null else -1},
	)
	_assert_result(
		&"workflow_test_hero_3_has_no_skills",
		hero_three != null and hero_three.skills.is_empty(),
		{"hero_id": TEST_HERO_3, "skill_count": hero_three.skills.size() if hero_three != null else -1},
	)
	if not _all_passed() or hero_one == null:
		_finish(1)
		return

	var viewport_size: Vector2i = _read_viewport_size()
	var viewport := SubViewport.new()
	viewport.name = "WorkflowSkillEntrySmokeViewport"
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var viewport_weak: WeakRef = weakref(viewport)

	var world := Node2D.new()
	world.name = "WorkflowSkillEntrySmokeWorld"
	viewport.add_child(world)
	var hero := HeroCardGrayboxActor.new()
	hero.name = "WorkflowTestHeroOne"
	hero.runtime_profile = hero_one.runtime_profile
	hero.position = Vector2(300.0, 240.0)
	world.add_child(hero)
	var snapshot := HeroRunSnapshot.new(
		hero_one.hero_id,
		hero_one.display_name,
		1,
		1,
		hero_one.dispatch_cost,
		hero_one.runtime_profile,
		hero_one.skills,
		0,
		&"workflow_test_ch01",
	)
	var runtime := HeroSkillRuntimeController.new()
	runtime.name = "WorkflowSkillEntrySmokeRuntime"
	world.add_child(runtime)
	var adapters: Array[HeroCardEnemyAdapter] = _build_enemy_adapters(world, hero.position)
	var runtime_configured: bool = runtime.configure(snapshot, func() -> Node2D: return hero, func() -> Array[HeroCardEnemyAdapter]: return adapters)
	runtime.skill_cast_started.connect(_on_skill_cast_started)
	runtime.skill_resolved.connect(_on_skill_resolved)
	runtime.skill_rejected.connect(_on_skill_rejected)
	_assert_result(
		&"runtime_uses_test_hero_1_snapshot",
		runtime_configured and snapshot.is_valid() and snapshot.get_hero_id() == TEST_HERO_1 and runtime.get_skill_count() == 4,
		{"configured": runtime_configured, "snapshot_hero_id": snapshot.get_hero_id(), "skill_count": runtime.get_skill_count()},
	)

	var controller := SmokeHeroController.new()
	controller.name = "WorkflowSkillEntrySmokeController"
	controller.smoke_runtime = runtime
	controller.smoke_hero = hero
	world.add_child(controller)

	var layout_root := HeroOverlaySafeLayoutRoot.new()
	layout_root.name = "WorkflowSkillEntrySmokeSafeLayout"
	viewport.add_child(layout_root)
	await get_tree().process_frame
	layout_root.report_hud_content_minimum_size(Vector2(353.0, 252.0))
	layout_root.report_detail_content_minimum_size(Vector2(320.0, 120.0))
	layout_root.report_squad_content_minimum_size(Vector2(700.0, 97.0))

	var feedback := HeroSkillWorkflowFeedback.new()
	feedback.name = "WorkflowSkillEntryFeedback"
	feedback.content_minimum_size_changed.connect(_on_content_minimum_size_changed.bind(layout_root))
	layout_root.get_skill_region().add_child(feedback)
	var feedback_configured: bool = feedback.configure(controller, world)
	await get_tree().process_frame
	runtime.tick(0.25)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_result(
		&"workflow_feedback_configured",
		feedback_configured,
		{"configured": feedback_configured},
	)

	var workflow_snapshot: Dictionary = feedback.get_workflow_snapshot()
	var button_snapshots: Array = workflow_snapshot.get("early_cast_buttons", []) as Array
	_assert_result(
		&"three_deterministic_early_cast_buttons_exist",
		button_snapshots.size() == EARLY_CAST_BUTTONS.size() and _all_early_cast_buttons_exist(feedback),
		{"buttons": button_snapshots},
	)
	_assert_result(
		&"targeted_aoe_real_world_input_controls_exist",
		int(workflow_snapshot.get("targeted_skill_index", -1)) >= 0
			and feedback.find_child("HeroSkillBeginTargetingButton", true, false) is Button
			and feedback.find_child("HeroSkillCancelTargetingButton", true, false) is Button
			and bool(workflow_snapshot.get("real_world_point_input", false)),
		{"targeted_skill_index": workflow_snapshot.get("targeted_skill_index", -1), "real_world_point_input": workflow_snapshot.get("real_world_point_input", false)},
	)

	var targeted_skill_index: int = int(workflow_snapshot.get("targeted_skill_index", -1))
	var begin_targeting_button: Button = feedback.find_child("HeroSkillBeginTargetingButton", true, false) as Button
	var targeted_state_before: StringName = runtime.get_skill_state(targeted_skill_index)
	var targeted_remaining_before: float = runtime.get_remaining_seconds(targeted_skill_index)
	if begin_targeting_button != null:
		begin_targeting_button.pressed.emit()
	await get_tree().process_frame
	var cancel_click := InputEventMouseButton.new()
	cancel_click.position = Vector2(340.0, 240.0)
	cancel_click.button_index = MOUSE_BUTTON_RIGHT
	cancel_click.pressed = true
	viewport.push_input(cancel_click)
	await get_tree().process_frame
	_assert_result(
		&"targeted_aoe_right_click_cancel_restores_timer",
		runtime.get_skill_state(targeted_skill_index) == targeted_state_before
			and is_equal_approx(runtime.get_remaining_seconds(targeted_skill_index), targeted_remaining_before)
			and not runtime.is_manual_selection_active(targeted_skill_index),
		{
			"state_before": targeted_state_before,
			"state_after": runtime.get_skill_state(targeted_skill_index),
			"remaining_before": targeted_remaining_before,
			"remaining_after": runtime.get_remaining_seconds(targeted_skill_index),
		},
	)

	var rejected_before: int = _count_runtime_events(&"rejected", targeted_skill_index)
	if begin_targeting_button != null:
		begin_targeting_button.pressed.emit()
	await get_tree().process_frame
	var invalid_motion := InputEventMouseMotion.new()
	invalid_motion.position = Vector2(700.0, 240.0)
	viewport.push_input(invalid_motion)
	var invalid_click := InputEventMouseButton.new()
	invalid_click.position = invalid_motion.position
	invalid_click.button_index = MOUSE_BUTTON_LEFT
	invalid_click.pressed = true
	viewport.push_input(invalid_click)
	await get_tree().process_frame
	_assert_result(
		&"targeted_aoe_invalid_click_keeps_selection",
		_count_runtime_events(&"rejected", targeted_skill_index) == rejected_before + 1
			and runtime.is_manual_selection_active(targeted_skill_index)
			and runtime.get_skill_state(targeted_skill_index) == &"targeting",
		{
			"rejected_count": _count_runtime_events(&"rejected", targeted_skill_index),
			"selection_active": runtime.is_manual_selection_active(targeted_skill_index),
			"runtime_state": runtime.get_skill_state(targeted_skill_index),
			"event_status": feedback.get_workflow_snapshot().get("event_status", ""),
		},
	)

	var targeted_started_before: int = _count_runtime_events(&"cast_started", targeted_skill_index)
	var targeted_resolved_before: int = _count_runtime_events(&"resolved", targeted_skill_index)
	var target_motion := InputEventMouseMotion.new()
	target_motion.position = Vector2(340.0, 240.0)
	viewport.push_input(target_motion)
	var target_click := InputEventMouseButton.new()
	target_click.position = target_motion.position
	target_click.button_index = MOUSE_BUTTON_LEFT
	target_click.pressed = true
	viewport.push_input(target_click)
	await get_tree().process_frame
	var targeted_feedback: Dictionary = runtime.get_last_cast_feedback(targeted_skill_index)
	var targeted_positions: Array = targeted_feedback.get("target_positions", []) as Array
	_assert_result(
		&"targeted_aoe_real_world_click_resolves",
		_count_runtime_events(&"cast_started", targeted_skill_index) == targeted_started_before + 1
			and _count_runtime_events(&"resolved", targeted_skill_index) == targeted_resolved_before + 1
			and runtime.get_skill_state(targeted_skill_index) == &"cooldown"
			and not targeted_positions.is_empty(),
		{
			"targeted_skill_index": targeted_skill_index,
			"runtime_state": runtime.get_skill_state(targeted_skill_index),
			"target_positions": targeted_positions,
			"event_status": feedback.get_workflow_snapshot().get("event_status", ""),
		},
	)

	for skill_index: int in runtime.get_skill_count():
		var skill: HeroSkillDefinition = runtime.get_skill_snapshot(skill_index)
		if skill == null or not EARLY_CAST_BUTTONS.has(skill.ability_kind):
			continue
		var button_name: StringName = EARLY_CAST_BUTTONS[skill.ability_kind]
		var button: Button = feedback.find_child(String(button_name), true, false) as Button
		if button != null:
			button.pressed.connect(_on_early_cast_button_pressed.bind(button_name))
		var button_enabled_before: bool = button != null and not button.disabled
		var started_before: int = _count_runtime_events(&"cast_started", skill_index)
		var resolved_before: int = _count_runtime_events(&"resolved", skill_index)
		if button != null:
			button.pressed.emit()
		await get_tree().process_frame
		_assert_result(
			StringName("pressed_path_%s" % skill.skill_id),
			button != null
				and button_enabled_before
				and _pressed_counts.get(button_name, 0) == 1
				and _count_runtime_events(&"cast_started", skill_index) == started_before + 1
				and _count_runtime_events(&"resolved", skill_index) == resolved_before + 1
				and runtime.get_skill_state(skill_index) == &"cooldown",
			{
				"skill_index": skill_index,
				"skill_id": skill.skill_id,
				"ability_kind": skill.ability_kind,
				"button_name": button_name,
				"button_enabled_before": button_enabled_before,
				"button_disabled_after": button.disabled if button != null else true,
				"pressed_count": _pressed_counts.get(button_name, 0),
				"runtime_state": runtime.get_skill_state(skill_index),
				"runtime_events": _runtime_events.duplicate(true),
			},
		)

	await get_tree().process_frame
	await get_tree().process_frame
	var layout_snapshot: Dictionary = layout_root.get_layout_contract_snapshot()
	var content_minimum_sizes: Dictionary = layout_snapshot.get("content_minimum_sizes", {}) as Dictionary
	var layout_skill_minimum: Vector2 = content_minimum_sizes.get(&"skill", Vector2.ZERO) as Vector2
	_assert_result(
		&"skill_content_minimum_size_reaches_safe_layout_owner",
		_reported_skill_minimum_size.x > 0.0
			and _reported_skill_minimum_size.y > 0.0
			and layout_skill_minimum.is_equal_approx(_reported_skill_minimum_size)
			and bool(layout_snapshot.get("layout_contract_ready", false)),
		{
			"reported_skill_minimum_size": _vector_to_array(_reported_skill_minimum_size),
			"layout_skill_minimum_size": _vector_to_array(layout_skill_minimum),
			"layout_contract_ready": layout_snapshot.get("layout_contract_ready", false),
			"layout_failure_reason": layout_snapshot.get("failure_reason", &""),
		},
	)

	_trace.append({
		"phase": "cleanup",
		"viewport_instance_id": viewport.get_instance_id(),
		"result_count_before_cleanup": _results.size(),
	})
	viewport.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_result(
		&"isolated_smoke_viewport_released",
		viewport_weak.get_ref() == null,
		{"viewport_valid_after_two_frames": viewport_weak.get_ref() != null},
	)
	_finish(0 if _all_passed() else 1)


func _build_enemy_adapters(world: Node2D, hero_position: Vector2) -> Array[HeroCardEnemyAdapter]:
	var adapters: Array[HeroCardEnemyAdapter] = []
	for index: int in 4:
		var path := Path2D.new()
		path.name = "WorkflowSkillEntryPath%d" % index
		path.curve = Curve2D.new()
		path.curve.add_point(Vector2.ZERO)
		path.curve.add_point(Vector2(1000.0, 0.0))
		world.add_child(path)
		var follow := PathFollow2D.new()
		follow.progress = float(index + 1) * 20.0
		path.add_child(follow)
		var enemy := SmokeEnemy.new()
		enemy.name = "WorkflowSkillEntryEnemy%d" % index
		enemy.position = hero_position + Vector2(float(index + 1) * 20.0, 0.0)
		enemy.set_meta(&"test_enemy_level", index + 1)
		world.add_child(enemy)
		adapters.append(HeroCardEnemyAdapter.new(enemy, follow, index + 1))
	return adapters


func _all_early_cast_buttons_exist(feedback: HeroSkillWorkflowFeedback) -> bool:
	for button_name: StringName in EARLY_CAST_BUTTONS.values():
		var button: Button = feedback.find_child(String(button_name), true, false) as Button
		if button == null or not is_instance_valid(button) or not button.visible:
			return false
	return true


func _on_content_minimum_size_changed(content_minimum_size: Vector2, layout_root: HeroOverlaySafeLayoutRoot) -> void:
	_reported_skill_minimum_size = content_minimum_size
	layout_root.report_skill_content_minimum_size(content_minimum_size)
	_trace.append({"phase": "content_minimum_size_report", "value": _vector_to_array(content_minimum_size)})


func _on_early_cast_button_pressed(button_name: StringName) -> void:
	_pressed_counts[button_name] = _pressed_counts.get(button_name, 0) + 1
	_trace.append({"phase": "button_pressed", "button_name": button_name, "count": _pressed_counts[button_name]})


func _on_skill_cast_started(skill_index: int, ability_kind: HeroSkillDefinition.AbilityKind) -> void:
	_runtime_events.append({"event": &"cast_started", "skill_index": skill_index, "ability_kind": ability_kind})


func _on_skill_resolved(skill_index: int, target_count: int) -> void:
	_runtime_events.append({"event": &"resolved", "skill_index": skill_index, "target_count": target_count})


func _on_skill_rejected(skill_index: int, reason: StringName) -> void:
	_runtime_events.append({"event": &"rejected", "skill_index": skill_index, "reason": reason})


func _count_runtime_events(event_name: StringName, skill_index: int) -> int:
	var count: int = 0
	for event: Dictionary in _runtime_events:
		if event.get("event", &"") == event_name and int(event.get("skill_index", -1)) == skill_index:
			count += 1
	return count


func _assert_result(assertion_id: StringName, passed: bool, actual: Dictionary) -> void:
	_results.append({
		"assertion_id": assertion_id,
		"passed": passed,
		"actual": actual,
		"proves": _proof_for(assertion_id),
		"does_not_prove": "This isolated implementation smoke does not prove full Ch01 deployment flow, production art quality, independent end-to-end verification, or user acceptance.",
	})
	_trace.append({"phase": "assertion", "assertion_id": assertion_id, "passed": passed, "actual": actual})


func _proof_for(assertion_id: StringName) -> String:
	match assertion_id:
		&"workflow_test_hero_1_has_exact_four_existing_skills":
			return "The workflow-test hero 1 runtime definition projects exactly the four representative existing ability kinds."
		&"formal_hero_retains_original_four_skills":
			return "The formal hero retains the same four representative skill references and ability-kind projection."
		&"workflow_test_hero_2_has_no_skills", &"workflow_test_hero_3_has_no_skills":
			return "The named workflow-test support hero remains skill-free."
		&"three_deterministic_early_cast_buttons_exist":
			return "Three visible product Button nodes are generated from non-targeted representative ability definitions."
		&"targeted_aoe_real_world_input_controls_exist":
			return "The targeted workflow exposes begin/cancel controls and declares real world-point input instead of fixed confirmation coordinates."
		&"targeted_aoe_real_world_click_resolves":
			return "A real SubViewport mouse-motion plus left-button input reaches the product workflow, resolves the targeted skill, and exposes target positions for visible feedback."
		&"targeted_aoe_right_click_cancel_restores_timer":
			return "A real right-button viewport input cancels targeting and restores the exact pre-selection state and timer."
		&"targeted_aoe_invalid_click_keeps_selection":
			return "An out-of-range real viewport click is rejected without cooldown and leaves selection active for correction."
		&"skill_content_minimum_size_reaches_safe_layout_owner":
			return "The product panel combined minimum size is emitted to the single safe-layout geometry owner."
		_:
			return "The recorded runtime state satisfies this isolated implementation-smoke assertion."


func _last_passed() -> bool:
	return not _results.is_empty() and bool(_results.back().get("passed", false))


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			return false
	return not _results.is_empty()


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX)
	return ""


func _read_viewport_size() -> Vector2i:
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with(VIEWPORT_ARG_PREFIX):
			continue
		var parts: PackedStringArray = argument.trim_prefix(VIEWPORT_ARG_PREFIX).split("x")
		if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
			var parsed := Vector2i(parts[0].to_int(), parts[1].to_int())
			if parsed.x > 0 and parsed.y > 0:
				return parsed
	return Vector2i(1536, 864)


func _vector_to_array(value: Vector2) -> Array[float]:
	return [value.x, value.y]


func _finish(exit_code: int) -> void:
	var summary := {
		"schema_version": 1,
		"status": "PASS" if exit_code == 0 else "FAIL",
		"assertion_count": _results.size(),
		"passed_count": _count_passed_results(),
		"failed_count": _results.size() - _count_passed_results(),
		"results": _results,
		"runtime_events": _runtime_events,
	}
	_write_json(_output_dir.path_join("results.json"), summary)
	_write_json(_output_dir.path_join("trace.json"), {"schema_version": 1, "events": _trace})
	print("CH01_WORKFLOW_SKILL_ENTRY_SMOKE status=%s assertions=%d passed=%d failed=%d" % [summary["status"], summary["assertion_count"], summary["passed_count"], summary["failed_count"]])
	get_tree().quit(exit_code)


func _count_passed_results() -> int:
	var passed_count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("passed", false)):
			passed_count += 1
	return passed_count


func _write_json(path: String, payload: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write workflow skill entry smoke evidence: %s" % path)
		return
	file.store_string(JSON.stringify(payload, "  ") + "\n")

