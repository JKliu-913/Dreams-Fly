extends Node

const TASK_ID: String = "CH01-P0-MINIMUM-VISUAL-FEEDBACK-COMPLETION-01"
const OUTPUT_ARG_PREFIX: String = "--ch01-p0-minimum-visual-feedback-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const VIEWPORT_SIZES: Array[Vector2i] = [Vector2i(1536, 864), Vector2i(960, 540)]
const EXPECTED_TEST_COUNT: int = 23

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _screenshots: Dictionary[String, Dictionary] = {}


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var writable: bool = _configure_output()
	_assert_result("Stable visual-feedback evidence directory is writable / 稳定视觉反馈证据目录可写", writable, "The validation fixture owns a task-scoped output location.", "output=%s" % _output_dir)
	if writable:
		_prepare_output()
		for viewport_size: Vector2i in VIEWPORT_SIZES:
			await _validate_size(viewport_size)
		_assert_result("Six required real viewports are present / 六张必需真实视口原图齐全", _screenshots.size() == 6, "Each live Godot SubViewport image is saved and reopened at its requested size.", "screenshots=%s" % _screenshots)
	_assert_result("Fixed acceptance count prevents partial pass / 固定验收计数防止部分通过", _results.size() + 1 == EXPECTED_TEST_COUNT, "The count gate is independent from individual outcomes.", "actual_before_gate=%d expected=%d" % [_results.size(), EXPECTED_TEST_COUNT])
	var outputs_written: bool = _write_outputs()
	var passed: bool = outputs_written and _results.size() == EXPECTED_TEST_COUNT and _all_passed()
	print("%s %s tests=%d/%d" % [TASK_ID, "PASS" if passed else "FAIL-CLOSED", _pass_count(), _results.size()])
	get_tree().quit(0 if passed else 1)


func _validate_size(viewport_size: Vector2i) -> void:
	var suffix: String = "%dx%d" % [viewport_size.x, viewport_size.y]
	var context: Dictionary = _create_context(viewport_size)
	var demo: Node = context.get("demo") as Node
	await _wait_until_loading_finished(demo)
	var camera_state_before: Dictionary = _camera_state(demo)
	var feedback_root: Control = demo.get_node_or_null("Ch01GameplayHUD/MinimumVisualFeedbackRoot") as Control
	var feedback_nodes_in_bounds: bool = _feedback_nodes_fit_viewport(feedback_root, viewport_size)
	_assert_result("%s graybox feedback container fits the HUD without input capture / %s 灰盒反馈容器位于HUD内且不拦截输入" % [suffix, suffix], feedback_root != null and feedback_root.mouse_filter == Control.MOUSE_FILTER_IGNORE and feedback_nodes_in_bounds, "The live Control layout is sampled from the real Demo after Loading has faded.", "root=%s in_bounds=%s size=%s" % [feedback_root != null, feedback_nodes_in_bounds, viewport_size])

	var balance_before_build: int = int(demo.call("get_economy_balance"))
	var built: bool = bool(demo.call("_try_place_antibody_node", Vector2(602.0, 480.0), true))
	await _wait_frames(1)
	var build_snapshot: Dictionary = demo.call("get_minimum_visual_feedback_snapshot") as Dictionary
	var build_transaction: Dictionary = _latest_transaction(demo)
	var build_event_count: int = _feedback_event_count(build_snapshot, &"economy_transaction")
	_assert_result("%s actual build shows one settled negative EconomyService feedback / %s 真实建塔显示一次已结算EconomyService负数反馈" % [suffix, suffix], built and int(demo.call("get_economy_balance")) == balance_before_build + int(build_transaction.get("balance_delta", 0)) and build_transaction.get("transaction_type") == &"build_spend" and int(build_transaction.get("balance_delta", 0)) < 0 and build_event_count == 1 and String(build_snapshot.get("economy_text", "")).contains("-"), "The real placement entry commits its Transaction Log record before the HUD feedback snapshot is read.", "built=%s balance=%d transaction=%s feedback=%s" % [built, demo.call("get_economy_balance"), build_transaction, build_snapshot])
	await _capture_context(context, "economy_%s.png" % suffix)

	var balance_before_rejected: int = int(demo.call("get_economy_balance"))
	var feedback_before_rejected: int = _feedback_event_count(build_snapshot, &"economy_transaction")
	var rejected: bool = not bool(demo.call("_try_place_antibody_node", Vector2(850.0, 400.0), true))
	await _wait_frames(1)
	var rejected_snapshot: Dictionary = demo.call("get_minimum_visual_feedback_snapshot") as Dictionary
	_assert_result("%s illegal placement preserves balance and adds no deduction feedback / %s 非法放置不扣费且不产生扣费反馈" % [suffix, suffix], rejected and int(demo.call("get_economy_balance")) == balance_before_rejected and _feedback_event_count(rejected_snapshot, &"economy_transaction") == feedback_before_rejected, "The blocked placement is sampled through the production placement entry and its settled-ledger feedback history.", "rejected=%s balance=%d/%d economy_events=%d/%d" % [rejected, balance_before_rejected, demo.call("get_economy_balance"), feedback_before_rejected, _feedback_event_count(rejected_snapshot, &"economy_transaction")])

	var placed_tower: Node2D = _first_managed_tower(demo)
	demo.call("_select_tower_at", placed_tower.global_position if placed_tower != null else Vector2.ZERO)
	demo.call("_on_tower_upgrade_pressed")
	await _wait_frames(1)
	var upgrade_snapshot: Dictionary = demo.call("get_minimum_visual_feedback_snapshot") as Dictionary
	var upgrade_transaction: Dictionary = _latest_transaction(demo)
	_assert_result("%s actual upgrade shows one settled negative feedback / %s 真实升级显示一次已结算负数反馈" % [suffix, suffix], placed_tower != null and upgrade_transaction.get("transaction_type") == &"upgrade_spend" and int(upgrade_transaction.get("balance_delta", 0)) < 0 and _feedback_event_count(upgrade_snapshot, &"economy_transaction") == 2 and String(upgrade_snapshot.get("economy_text", "")).contains("升级"), "The selected production tower is upgraded before reading the ledger transaction and the feedback history.", "tower=%s transaction=%s feedback=%s" % [placed_tower, upgrade_transaction, upgrade_snapshot])

	demo.call("_on_tower_sell_pressed")
	await _wait_frames(1)
	var sell_snapshot: Dictionary = demo.call("get_minimum_visual_feedback_snapshot") as Dictionary
	var sell_transaction: Dictionary = _latest_transaction(demo)
	_assert_result("%s actual sell shows one settled positive feedback / %s 真实出售显示一次已结算正数反馈" % [suffix, suffix], sell_transaction.get("transaction_type") == &"sell_refund" and int(sell_transaction.get("balance_delta", 0)) > 0 and _feedback_event_count(sell_snapshot, &"economy_transaction") == 3 and String(sell_snapshot.get("economy_text", "")).contains("+"), "The production sell entry removes the selected tower and commits its refund before the feedback is observed.", "transaction=%s feedback=%s" % [sell_transaction, sell_snapshot])

	demo.call("_start_next_wave")
	var enemy: Node2D = await _wait_for_enemy(demo)
	if enemy != null:
		demo.call("_on_enemy_died", enemy)
	await _wait_frames(1)
	var reward_snapshot: Dictionary = demo.call("get_minimum_visual_feedback_snapshot") as Dictionary
	var reward_transaction: Dictionary = _latest_transaction(demo)
	_assert_result("%s real kill reward shows one settled positive feedback / %s 真实击杀奖励显示一次已结算正数反馈" % [suffix, suffix], enemy != null and reward_transaction.get("transaction_type") == &"kill_reward" and int(reward_transaction.get("balance_delta", 0)) > 0 and _feedback_event_count(reward_snapshot, &"economy_transaction") == 4 and String(reward_snapshot.get("economy_text", "")).contains("击杀奖励"), "A real spawned production enemy is resolved through its death entry before the Transaction Log and HUD feedback are cross-checked.", "enemy=%s transaction=%s feedback=%s" % [enemy, reward_transaction, reward_snapshot])

	var hp_before: int = int(demo.get("_base_hp"))
	var armor_before: int = int(demo.call("get_base_current_armor"))
	demo.call("_apply_base_damage", armor_before + 1)
	await _wait_frames(1)
	var base_snapshot: Dictionary = demo.call("get_minimum_visual_feedback_snapshot") as Dictionary
	var base_events: Array = _feedback_events(base_snapshot, &"base_damage")
	var latest_base_facts: Dictionary = base_events[-1].get("facts", {}) as Dictionary if not base_events.is_empty() else {}
	_assert_result("%s base-hit feedback reports settled armor absorption and HP loss / %s 主城受击反馈报告已结算护甲吸收与生命变化" % [suffix, suffix], base_events.size() == 1 and armor_before - int(demo.call("get_base_current_armor")) == int(latest_base_facts.get("armor_absorbed", -1)) and hp_before - int(demo.get("_base_hp")) == int(latest_base_facts.get("hp_lost", -1)) and String(base_snapshot.get("base_damage_text", "")).contains("护甲"), "The formal armor-first base-damage entry is called once, then its before/after runtime values are compared with presentation-only facts.", "hp=%d/%s armor=%d/%s facts=%s feedback=%s" % [hp_before, demo.get("_base_hp"), armor_before, demo.call("get_base_current_armor"), latest_base_facts, base_snapshot])
	await _capture_context(context, "base_damage_%s.png" % suffix)

	var hero_input: Node = demo.get("_hero_card_hud_input") as Node
	var hero_deployed: bool = hero_input != null and bool(hero_input.call("begin_deploy")) and bool(hero_input.call("confirm_deploy_at", Vector2(602.0, 610.0)))
	var hero_controller: Node = demo.get("_hero_card_controller") as Node
	var hero: Node = hero_controller.call("get_manager").get_hero() if hero_controller != null and hero_controller.call("get_manager") != null else null
	if hero != null:
		hero.call("take_damage", 999)
	if hero_controller != null:
		hero_controller.call("tick", 10.0)
	demo.call("_observe_hero_redeploy_ready")
	await _wait_frames(1)
	var hero_snapshot: Dictionary = demo.call("get_minimum_visual_feedback_snapshot") as Dictionary
	_assert_result("%s cooldown crossing zero shows one redeploy-ready feedback / %s 冷却跨零显示一次可重新部署反馈" % [suffix, suffix], hero_deployed and hero_controller != null and hero_controller.call("get_manager_state_name") == &"ready" and _feedback_event_count(hero_snapshot, &"hero_redeploy_ready") == 1 and String(hero_snapshot.get("hero_redeploy_text", "")).contains("重新部署"), "A real deployed Hero is damaged into its production cooldown, ticked to zero, and only then the cross-zero feedback is sampled.", "deployed=%s state=%s cooldown=%s feedback=%s" % [hero_deployed, hero_controller.call("get_manager_state_name") if hero_controller != null else &"missing", hero_controller.call("get_cooldown_remaining") if hero_controller != null else -1.0, hero_snapshot])
	await _capture_context(context, "hero_ready_%s.png" % suffix)

	var captured: bool = _screenshots.has("economy_%s.png" % suffix) and _screenshots.has("base_damage_%s.png" % suffix) and _screenshots.has("hero_ready_%s.png" % suffix)
	_assert_result("%s required real graybox feedback viewports are saved and re-read / %s 必需灰盒反馈真实视口已保存并回读" % [suffix, suffix], captured, "All three states come from the same live Godot SubViewport and each PNG is reopened after saving.", "economy=%s base=%s hero=%s" % [_screenshots.get("economy_%s.png" % suffix, {}), _screenshots.get("base_damage_%s.png" % suffix, {}), _screenshots.get("hero_ready_%s.png" % suffix, {})])
	_assert_result("%s fixed camera is unchanged by feedback-only actions / %s 仅反馈操作不改变固定相机" % [suffix, suffix], _camera_state(demo) == camera_state_before, "The real Camera2D state before feedback actions is compared after all transaction, damage, and cooldown paths.", "before=%s after=%s" % [camera_state_before, _camera_state(demo)])
	await _destroy_context(context)


func _create_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Node = DEMO_SCENE.instantiate()
	viewport.add_child(demo)
	return {"viewport": viewport, "demo": demo}


func _wait_until_loading_finished(demo: Node) -> void:
	for _frame: int in 120:
		var presentation: Dictionary = demo.call("get_test_presentation_snapshot") as Dictionary
		if not bool(presentation.get("loading_visible", true)):
			return
		await _wait_frames(1)


func _wait_for_enemy(demo: Node) -> Node2D:
	for _frame: int in 48:
		var enemies: Array = demo.get("_enemies") as Array
		for candidate: Variant in enemies:
			if candidate is Node2D and is_instance_valid(candidate):
				return candidate as Node2D
		await _wait_frames(1)
	return null


func _first_managed_tower(demo: Node) -> Node2D:
	var towers: Array = demo.get("_managed_towers") as Array
	for candidate: Variant in towers:
		if candidate is Node2D and is_instance_valid(candidate):
			return candidate as Node2D
	return null


func _latest_transaction(demo: Node) -> Dictionary:
	var snapshots: Array = demo.call("get_economy_transaction_snapshots") as Array
	if snapshots.is_empty():
		return {}
	var transaction: EconomyTransaction = snapshots[-1] as EconomyTransaction
	return {
		"sequence": transaction.sequence if transaction != null else -1,
		"transaction_type": transaction.transaction_type if transaction != null else &"missing",
		"balance_delta": transaction.balance_delta if transaction != null else 0,
		"balance_after": transaction.balance_after if transaction != null else 0,
	}


func _feedback_events(snapshot: Dictionary, event_id: StringName) -> Array:
	var matched: Array = []
	for candidate: Variant in snapshot.get("events", []) as Array:
		var record: Dictionary = candidate as Dictionary
		if record.get("event_id", &"") == event_id:
			matched.append(record)
	return matched


func _feedback_event_count(snapshot: Dictionary, event_id: StringName) -> int:
	return _feedback_events(snapshot, event_id).size()


func _feedback_nodes_fit_viewport(root: Control, viewport_size: Vector2i) -> bool:
	if root == null:
		return false
	for child: Node in root.get_children():
		var control: Control = child as Control
		if control == null:
			return false
		var rect: Rect2 = control.get_global_rect()
		if rect.position.x < -0.1 or rect.position.y < -0.1 or rect.end.x > float(viewport_size.x) + 0.1 or rect.end.y > float(viewport_size.y) + 0.1:
			return false
	return true


func _camera_state(demo: Node) -> Dictionary:
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	return {"position": camera.position if camera != null else Vector2.ZERO, "zoom": camera.zoom if camera != null else Vector2.ZERO}


func _capture_context(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport == null or OS.has_feature("headless"):
		return
	await _wait_frames(4)
	var path: String = _output_dir.path_join(filename)
	var image: Image = viewport.get_texture().get_image()
	var save_error: Error = image.save_png(path) if image != null and not image.is_empty() else ERR_FILE_CANT_WRITE
	var saved: Image = Image.load_from_file(path) if save_error == OK else null
	if saved != null and not saved.is_empty() and saved.get_size() == viewport.size and FileAccess.get_file_as_bytes(path).size() > 1000:
		_screenshots[filename] = {"path": path, "size": [saved.get_width(), saved.get_height()], "real_godot_viewport": true}


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(2)


func _wait_frames(frame_count: int) -> void:
	for _frame: int in frame_count:
		await get_tree().process_frame


func _configure_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			_output_dir = argument.trim_prefix(OUTPUT_ARG_PREFIX)
			break
	if _output_dir.is_empty():
		printerr("%s requires %s<stable-output-dir>" % [TASK_ID, OUTPUT_ARG_PREFIX])
		return false
	return DirAccess.make_dir_recursive_absolute(_output_dir) == OK


func _prepare_output() -> void:
	for filename: String in ["economy_1536x864.png", "base_damage_1536x864.png", "hero_ready_1536x864.png", "economy_960x540.png", "base_damage_960x540.png", "hero_ready_960x540.png", "results.json", "review.md"]:
		var path: String = _output_dir.path_join(filename)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _write_outputs() -> bool:
	if _output_dir.is_empty():
		return false
	var payload: Dictionary = {
		"task_id": TASK_ID,
		"expected_test_count": EXPECTED_TEST_COUNT,
		"tests": _results,
		"pass_count": _pass_count(),
		"screenshots": _screenshots,
		"scope": "graybox debug/test feedback only; no formal art or audio acceptance",
	}
	var file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload, "\t") + "\n")
	file.close()
	var review: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	if review == null:
		return false
	review.store_string("# P0 Minimum Visual Feedback / 第一版最低视觉反馈\n\n- Result / 结果: %d/%d PASS.\n- Independent basis / 独立依据: settled EconomyService transactions, armor-first base values, actual Hero cooldown state, fixed Camera2D state, and saved Godot viewport readback.\n- PASS proves / 通过证明: this graybox presentation reads real settled runtime facts once per covered event.\n- Does not prove / 不证明: final UI art, formal audio assets, balance, independent review, or user acceptance.\n" % [_pass_count(), _results.size()])
	review.close()
	return FileAccess.file_exists(_output_dir.path_join("results.json")) and FileAccess.file_exists(_output_dir.path_join("review.md"))


func _assert_result(label: String, passed: bool, independent_basis: String, evidence: String) -> void:
	_results.append({"acceptance_target": label, "passed": passed, "independent_basis": independent_basis, "output_evidence": evidence, "does_not_prove": "Formal art, audio acceptance, balance, or user acceptance."})
	print("%s %s" % ["PASS" if passed else "FAIL", label])


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			return false
	return true


func _pass_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("passed", false)):
			count += 1
	return count

