extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-c2b-economy-viewport-output="
const DEFEAT_ONLY_ARG: String = "--ch01-c2b-defeat-only"
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const LV2_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv2_profile.tres")
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const SWIFT_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres")
const DENSE_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres")
const BUILD_POINT: Vector2 = Vector2(602.0, 480.0)
const ROAD_POINT: Vector2 = Vector2(850.0, 400.0)
const HERO_POINT: Vector2 = Vector2(850.0, 610.0)

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _shots: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_output_dir = _read_output_dir()
	var writable: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable C2B evidence directory is writable", writable, "The requested stable directory is created outside the tested Demo.", "output=%s" % _output_dir, "This does not prove runtime behavior.")
	if writable:
		if OS.get_cmdline_user_args().has(DEFEAT_ONLY_ARG):
			await _validate_defeat_atomic()
		else:
			await _validate_initial_two_sizes()
			await _validate_build_upgrade_failure_and_prepare_sell()
			await _validate_active_sell_and_pause()
			await _validate_kill_rewards_and_zero_reward()
			await _validate_hero_and_restart_cleanup_contract()
			await _validate_adjacent_wave_path_and_terminal_runtime()
	var reports: bool = _write_reports()
	var passed: bool = writable and reports and _failure_count() == 0
	print("CH01_C2B_ECONOMY_REAL_VIEWPORT tests=%d pass=%d fail=%d screenshots=%d" % [_results.size(), _pass_count(), _failure_count(), _shots.size()])
	get_tree().quit(0 if passed else 1)


func _validate_initial_two_sizes() -> void:
	for size: Vector2i in [Vector2i(1536, 864), Vector2i(960, 540)]:
		var context: Dictionary = await _create_context(size)
		var demo: Node2D = context.get("demo") as Node2D
		var camera: Camera2D = demo.get("_main_camera") as Camera2D if demo != null else null
		var label: Label = demo.get("_energy_label") as Label if demo != null else null
		var snapshots: Array = demo.call("get_economy_transaction_snapshots") as Array if demo != null else []
		var valid: bool = demo != null and camera != null and label != null and label.text == "Energy 100" and int(demo.call("get_economy_balance")) == 100 and snapshots.size() == 1 and camera.position == Vector2(960.0, 540.0)
		await _capture(context, "initial_%dx%d.png" % [size.x, size.y], "Initial 100 / HUD and fixed camera")
		_assert_result("Initial HUD and single ledger at %dx%d" % [size.x, size.y], valid, "Public balance and immutable snapshot are checked separately from the HUD label and camera transform.", "energy=%s snapshots=%d camera=%s" % [label.text if label != null else "missing", snapshots.size(), camera.position if camera != null else Vector2.INF], "This does not prove final UI quality or human readability.")
		await _destroy_context(context)


func _validate_build_upgrade_failure_and_prepare_sell() -> void:
	var context: Dictionary = await _create_context(Vector2i(1536, 864))
	var demo: Node2D = context.get("demo") as Node2D
	if demo == null:
		_assert_result("Build/upgrade context exists", false, "Demo instantiation", "missing", "No action was run.")
		return
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	var camera_before: Dictionary = {"position": camera.position, "zoom": camera.zoom} if camera != null else {}
	demo.call("_set_debug_visible", true)
	demo.call("_set_build_mode", true)
	var invalid: bool = bool(demo.call("_confirm_antibody_node_placement", ROAD_POINT))
	var after_invalid: Array = demo.call("get_economy_transaction_snapshots") as Array
	var invalid_status: Label = demo.get("_status_label") as Label
	var invalid_ok: bool = not invalid and (demo.call("_get_managed_towers") as Array).is_empty() and int(demo.call("get_economy_balance")) == 100 and after_invalid.size() == 1 and invalid_status != null and invalid_status.text.contains("success=false preview cancelled") and camera != null and camera.position == camera_before["position"] and camera.zoom == camera_before["zoom"]
	await _capture(context, "invalid_road_placement_feedback_1536x864.png", "Existing failed placement status after road rejection")
	_assert_result("Invalid road placement visibly fails without gameplay or ledger write", invalid_ok, "The formal placement call, TowerManager collection, public balance, immutable snapshot, existing visible status text, and fixed camera are cross-checked.", "placed=%s towers=%d balance=%d transactions=%d status=%s" % [invalid, (demo.call("_get_managed_towers") as Array).size(), int(demo.call("get_economy_balance")), after_invalid.size(), invalid_status.text if invalid_status != null else "missing"], "This does not invent a new player feedback style.")
	demo.call("_set_debug_visible", false)
	demo.call("_set_build_mode", true)
	var cancel: InputEventMouseButton = InputEventMouseButton.new()
	cancel.button_index = MOUSE_BUTTON_RIGHT
	cancel.pressed = true
	demo.call("_unhandled_input", cancel)
	var after_cancel: Array = demo.call("get_economy_transaction_snapshots") as Array
	var cancel_ok: bool = not bool(demo.call("_is_placement_preview_active")) and (demo.call("_get_managed_towers") as Array).is_empty() and int(demo.call("get_economy_balance")) == 100 and after_cancel.size() == 1 and camera != null and camera.position == camera_before["position"] and camera.zoom == camera_before["zoom"]
	await _capture(context, "right_click_cancel_preview_closed_1536x864.png", "Right-click cancellation with preview closed and HUD unchanged")
	_assert_result("Right-click cancellation visibly closes preview without gameplay or ledger write", cancel_ok, "The real input handler, preview state, TowerManager collection, public balance, immutable snapshot, HUD, and fixed camera are cross-checked.", "preview=%s towers=%d balance=%d transactions=%d" % [bool(demo.call("_is_placement_preview_active")), (demo.call("_get_managed_towers") as Array).size(), int(demo.call("get_economy_balance")), after_cancel.size()], "Cancellation has no dedicated message in the current Demo; this does not invent one.")
	demo.call("_set_build_mode", true)
	var built: bool = bool(demo.call("_confirm_antibody_node_placement", BUILD_POINT))
	var towers: Array = demo.call("_get_managed_towers") as Array
	var tower: Node2D = towers[0] as Node2D if not towers.is_empty() else null
	await _capture(context, "build_100_to_60.png", "Legal build 100 to 60")
	var build_ok: bool = invalid_ok and cancel_ok and built and tower != null and int(demo.call("get_economy_balance")) == 60 and _hud_matches(demo) and (demo.call("get_economy_transaction_snapshots") as Array).size() == 2
	demo.set("_selected_tower", tower)
	demo.call("_on_tower_upgrade_pressed")
	var interval: float = float(tower.call("get_effective_attack_interval_seconds")) if tower != null else NAN
	var profile: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile if tower != null else null
	await _capture(context, "upgrade_60_to_10_lv2.png", "Upgrade Lv2 0.6 seconds")
	var upgrade_ok: bool = build_ok and profile == LV2_PROFILE and is_equal_approx(interval, 0.6) and int(demo.call("get_economy_balance")) == 10 and _hud_matches(demo) and (demo.call("get_economy_transaction_snapshots") as Array).size() == 3
	demo.call("_set_build_mode", true)
	var insufficient: bool = bool(demo.call("_confirm_antibody_node_placement", Vector2(720.0, 520.0)))
	var insufficient_ok: bool = not insufficient and (demo.call("_get_managed_towers") as Array).size() == 1 and int(demo.call("get_economy_balance")) == 10 and (demo.call("get_economy_transaction_snapshots") as Array).size() == 3
	await _capture(context, "insufficient_energy_no_second_tower.png", "Need Energy no second tower")
	demo.call("_on_tower_sell_pressed")
	var sell_ok: bool = (demo.call("_get_managed_towers") as Array).is_empty() and int(demo.call("get_economy_balance")) == 100 and _hud_matches(demo) and (demo.call("get_economy_transaction_snapshots") as Array).size() == 4 and (camera == null or (camera.position == camera_before["position"] and camera.zoom == camera_before["zoom"]))
	await _capture(context, "prepare_sell_refund_100.png", "Prepare sell refund 100 percent")
	_assert_result("Build, failure closure, Lv2 runtime, and prepare sell are visible", build_ok and upgrade_ok and insufficient_ok and sell_ok, "Tower collection, runtime getter, immutable ledger count, HUD label, and fixed camera are sampled independently of screenshots.", "build=%s interval=%.2f insufficient=%s sell_balance=%d" % [build_ok, interval, insufficient_ok, int(demo.call("get_economy_balance"))], "This does not prove input feel or final button art.")
	await _destroy_context(context)


func _validate_active_sell_and_pause() -> void:
	var context: Dictionary = await _create_context(Vector2i(1536, 864))
	var demo: Node2D = context.get("demo") as Node2D
	if demo == null:
		_assert_result("Active sell context exists", false, "Demo instantiation", "missing", "No action was run.")
		return
	demo.call("_set_build_mode", true)
	var built: bool = bool(demo.call("_confirm_antibody_node_placement", BUILD_POINT))
	var tower: Node2D = (demo.call("_get_managed_towers") as Array)[0] as Node2D
	demo.set("_selected_tower", tower)
	demo.call("_on_tower_upgrade_pressed")
	demo.call("_start_next_wave")
	var wave_started: bool = bool(demo.get("_wave_in_progress"))
	demo.call("_on_tower_sell_pressed")
	var active_sell: bool = built and wave_started and (demo.call("_get_managed_towers") as Array).is_empty() and int(demo.call("get_economy_balance")) == 73 and _hud_matches(demo)
	await _capture(context, "active_wave_sell_refund_70_floor.png", "Active wave sell 70 percent floor")
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	var pos: Vector2 = camera.position if camera != null else Vector2.INF
	var zoom: Vector2 = camera.zoom if camera != null else Vector2.INF
	demo.call("_set_game_paused", true)
	demo.call("_set_game_paused", false)
	var pause_ok: bool = camera != null and camera.position == pos and camera.zoom == zoom and not bool(demo.get("_is_game_paused"))
	_assert_result("Active sell floors 70 percent and Pause Resume preserve camera", active_sell and pause_ok, "Live wave state, tower collection, public balance, HUD, and camera are separate observations.", "active_sell=%s balance=%d pause=%s" % [active_sell, int(demo.call("get_economy_balance")), pause_ok], "This does not prove all five-wave pacing.")
	await _destroy_context(context)


func _validate_kill_rewards_and_zero_reward() -> void:
	var context: Dictionary = await _create_context(Vector2i(1536, 864))
	var demo: Node2D = context.get("demo") as Node2D
	var rewards_ok: bool = demo != null
	var profiles: Array[EnemyProfile] = [SLIME_PROFILE, SWIFT_PROFILE, DENSE_PROFILE]
	var expected: Array[int] = [5, 4, 10]
	if demo != null:
		for index: int in profiles.size():
			var before: int = int(demo.call("get_economy_balance"))
			var enemy: Node2D = demo.call("_spawn_enemy", 0.0, profiles[index], &"") as Node2D
			if enemy != null:
				enemy.call("take_damage", 999)
			await get_tree().process_frame
			rewards_ok = rewards_ok and int(demo.call("get_economy_balance")) == before + expected[index]
			await _capture(context, "kill_reward_%d.png" % expected[index], "Real enemy kill reward +%d" % expected[index])
	var zero_profile: EnemyProfile = SLIME_PROFILE.duplicate_deep() as EnemyProfile
	zero_profile.enemy_id = &"viewport_zero_reward"
	zero_profile.kill_reward = 0
	var before_zero: int = int(demo.call("get_economy_balance")) if demo != null else -1
	var zero: Node2D = demo.call("_spawn_enemy", 0.0, zero_profile, &"") as Node2D if demo != null else null
	if zero != null:
		zero.call("take_damage", 999)
		await get_tree().create_timer(1.0).timeout
	var zero_ok: bool = demo != null and int(demo.call("get_economy_balance")) == before_zero
	await _capture(context, "zero_reward_death_cleanup.png", "Zero reward death cleanup")
	_assert_result("Three real enemy rewards and zero-reward cleanup are visible", rewards_ok and zero_ok, "Each live enemy death is compared with public balance; zero reward is separately checked after deferred cleanup.", "rewards=%s zero_balance=%d" % [rewards_ok, int(demo.call("get_economy_balance")) if demo != null else -1], "This does not prove full-wave visual pacing or reward VFX.")
	await _destroy_context(context)


func _validate_hero_and_restart_cleanup_contract() -> void:
	var context: Dictionary = await _create_context(Vector2i(960, 540))
	var demo: Node2D = context.get("demo") as Node2D
	var controller: Node = demo.get("_hero_card_controller") as Node if demo != null else null
	var before: Array = demo.call("get_economy_transaction_snapshots") as Array if demo != null else []
	var started: bool = controller != null and bool(controller.call("begin_deploy"))
	var preview: Variant = controller.call("preview_deploy", HERO_POINT) if started else null
	var deployed: bool = controller != null and preview != null and bool(controller.call("confirm_deploy", preview))
	await _capture(context, "hero_free_deploy_960x540.png", "Hero free deploy")
	var manager: Node = controller.call("get_manager") as Node if controller != null else null
	var hero: Node = manager.call("get_hero") as Node if manager != null else null
	if hero != null:
		hero.call("take_damage", hero.call("get_hp"))
	if controller != null:
		controller.call("tick", 10.0)
	var restarted: bool = demo != null and bool(demo.call("clear_runtime_state_for_restart"))
	var after: Array = demo.call("get_economy_transaction_snapshots") as Array if demo != null else []
	var free: bool = deployed and int(demo.call("get_economy_balance")) == 100 and _arrays_same_transactions(before, after)
	var cleanup: bool = restarted and (demo.get("_enemy_records") as Array).is_empty() and not bool(demo.get("_wave_in_progress"))
	await _capture(context, "hero_cooldown_and_restart_cleanup_960x540.png", "Hero cooldown and runtime cleanup (not Restart UI)")
	_assert_result("Hero remains free and existing restart cleanup contract remains callable", free and cleanup, "Hero manager/action state and complete public ledger snapshots are compared; cleanup is an existing nonvisual method, not a UI entry.", "deployed=%s free=%s cleanup=%s transactions=%d" % [deployed, free, cleanup, after.size()], "This does not prove a player-facing Restart UI, which remains unimplemented.")
	await _destroy_context(context)


func _validate_adjacent_wave_path_and_terminal_runtime() -> void:
	var context: Dictionary = await _create_context(Vector2i(1536, 864))
	var demo: Node2D = context.get("demo") as Node2D
	var path: Path2D = demo.call("_build_enemy_path") as Path2D if demo != null else null
	var five_wave_ok: bool = demo != null and path != null and path.curve != null
	if demo != null:
		for wave_index: int in 5:
			demo.call("_start_next_wave")
			demo.call("_process_wave_spawning", 100.0)
			var records: Array = demo.get("_enemy_records") as Array
			for record: Dictionary in records.duplicate():
				var enemy: Node2D = record.get("enemy") as Node2D
				if enemy != null and is_instance_valid(enemy):
					demo.call("_on_enemy_died", enemy)
				demo.call("_resolve_enemy_record", record)
			demo.call("_check_wave_completion")
			await get_tree().process_frame
			five_wave_ok = five_wave_ok and int(demo.get("_current_wave_index")) == wave_index and not bool(demo.get("_wave_in_progress"))
		five_wave_ok = five_wave_ok and bool(demo.get("_is_victorious")) and not bool(demo.get("_is_failed"))
	await _capture(context, "five_wave_victory_1536x864.png", "Five wave victory with fixed camera")
	_assert_result("Five-wave victory remains reachable through current runtime", five_wave_ok, "Five real WaveDefinition spawns, enemy record resolution, terminal flags, and rendered formal Demo are sampled together.", "victory=%s wave=%d" % [bool(demo.get("_is_victorious")) if demo != null else false, int(demo.get("_current_wave_index")) if demo != null else -1], "This does not replace normal-speed human playthrough.")
	await _destroy_context(context)
	var defeat_context: Dictionary = await _create_context(Vector2i(1536, 864))
	var defeat_demo: Node2D = defeat_context.get("demo") as Node2D
	var defeat_ok: bool = defeat_demo != null
	if defeat_demo != null:
		defeat_demo.set("_base_hp", 1)
		defeat_demo.set("_base_current_armor", 0)
		defeat_demo.call("_start_next_wave")
		var records: Array = defeat_demo.get("_enemy_records") as Array
		var record: Dictionary = records[0] as Dictionary if not records.is_empty() else {}
		defeat_demo.call("_on_enemy_reached_base", record)
		defeat_ok = bool(record.get("resolved", false)) and not bool(record.get("active", true)) and bool(defeat_demo.get("_is_failed")) and not bool(defeat_demo.get("_is_victorious")) and int(defeat_demo.get("_base_hp")) == 0 and not (defeat_demo.get("_enemies") as Array).has(record.get("enemy"))
	await _capture(defeat_context, "base_leak_defeat_1536x864.png", "Profile leak causes defeat")
	_assert_result("Base leak and Defeat remain reachable through current runtime", defeat_ok, "A live EnemyProfile record reaches the formal base handler; base HP and terminal flags are checked apart from the screenshot.", "failed=%s hp=%d" % [bool(defeat_demo.get("_is_failed")) if defeat_demo != null else false, int(defeat_demo.get("_base_hp")) if defeat_demo != null else -1], "This does not prove a full player-paced defeat sequence.")
	await _destroy_context(defeat_context)


func _validate_defeat_atomic() -> void:
	var context: Dictionary = await _create_context(Vector2i(1536, 864))
	var demo: Node2D = context.get("demo") as Node2D
	var camera: Camera2D = demo.get("_main_camera") as Camera2D if demo != null else null
	var camera_position: Vector2 = camera.position if camera != null else Vector2.INF
	var camera_zoom: Vector2 = camera.zoom if camera != null else Vector2.INF
	var valid: bool = demo != null
	if demo != null:
		demo.set("_base_hp", 1)
		demo.set("_base_current_armor", 0)
		demo.call("_start_next_wave")
		var records: Array = demo.get("_enemy_records") as Array
		var record: Dictionary = records[0] as Dictionary if not records.is_empty() else {}
		var enemy: Node2D = record.get("enemy") as Node2D
		var hp_before: int = int(demo.get("_base_hp"))
		demo.call("_on_enemy_reached_base", record)
		valid = hp_before == 1 and int(demo.get("_base_hp")) == 0 and bool(record.get("resolved", false)) and not bool(record.get("active", true)) and bool(demo.get("_is_failed")) and not bool(demo.get("_is_victorious")) and not (demo.get("_enemies") as Array).has(enemy) and camera != null and camera.position == camera_position and camera.zoom == camera_zoom
	await _capture(context, "defeat_atomic_1536x864.png", "Armor-zero profile leak reaches formal Defeat")
	_assert_result("Atomic profile leak settles once into Defeat with armor zero", valid, "A real WaveDefinition record enters the formal base handler after the fixture explicitly applies the existing armor-first contract; HP, record state, terminal flags, enemy collection, camera, and raw viewport are cross-checked.", "hp=%d armor=%d failed=%s victory=%s" % [int(demo.get("_base_hp")) if demo != null else -1, int(demo.get("_base_current_armor")) if demo != null else -1, bool(demo.get("_is_failed")) if demo != null else false, bool(demo.get("_is_victorious")) if demo != null else false], "This does not create or prove a Restart UI.")
	await _destroy_context(context)


func _create_context(size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.world_2d = World2D.new()
	add_child(viewport)
	var demo: Node2D = DEMO_SCENE.instantiate() as Node2D
	if demo == null:
		viewport.queue_free()
		return {}
	viewport.add_child(demo)
	await _frames(8)
	return {"viewport": viewport, "demo": demo}


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await get_tree().process_frame


func _capture(context: Dictionary, filename: String, caption: String) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport == null or OS.has_feature("headless") or DisplayServer.get_name().to_lower() == "headless":
		_assert_result("Real viewport capture %s" % filename, false, "Renderer availability", "display=%s" % DisplayServer.get_name(), "Headless capture is not accepted.")
		return
	await _frames(6)
	var image: Image = viewport.get_texture().get_image()
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size and image.save_png(path) == OK
	var reread: Image = Image.load_from_file(path) if saved else null
	var valid: bool = saved and reread != null and not reread.is_empty() and reread.get_size() == viewport.size
	if valid:
		_shots.append({"file": filename, "path": path, "caption": caption, "size_px": [viewport.size.x, viewport.size.y], "sha256": FileAccess.get_sha256(path), "runtime_viewport": true})
	_assert_result("Real viewport capture %s" % filename, valid, "Godot renders the real Demo inside a non-headless SubViewport and the PNG is reread at exact size.", "caption=%s size=%s" % [caption, viewport.size], "A screenshot does not replace runtime state or ledger checks.")


func _hud_matches(demo: Node2D) -> bool:
	var label: Label = demo.get("_energy_label") as Label if demo != null else null
	return demo != null and label != null and label.text == "Energy %d" % int(demo.call("get_economy_balance"))


func _arrays_same_transactions(first: Array, second: Array) -> bool:
	if first.size() != second.size():
		return false
	for index: int in first.size():
		var left: EconomyTransaction = first[index] as EconomyTransaction
		var right: EconomyTransaction = second[index] as EconomyTransaction
		if left == null or right == null or left.sequence != right.sequence or left.transaction_type != right.transaction_type or left.amount != right.amount or left.balance_after != right.balance_after or left.source_id != right.source_id:
			return false
	return true


func _assert_result(target: String, passed: bool, basis: String, evidence: String, does_not_prove: String) -> void:
	_results.append({"target": target, "passed": passed, "independent_basis": basis, "evidence": evidence, "does_not_prove": does_not_prove})
	print("%s | %s | %s" % ["PASS" if passed else "FAIL", target, evidence])


func _pass_count() -> int:
	var total: int = 0
	for result: Dictionary in _results:
		total += 1 if bool(result.get("passed", false)) else 0
	return total


func _failure_count() -> int:
	return _results.size() - _pass_count()


func _write_reports() -> bool:
	var payload: Dictionary = {"task_id": "CH01-C2B-ECONOMY-REAL-VIEWPORT-VALIDATION-01", "tests": _results.size(), "pass": _pass_count(), "fail": _failure_count(), "results": _results, "screenshots": _shots, "restart_ui": "N/A: not implemented; only existing nonvisual cleanup contract checked."}
	var json_path: String = _output_dir.path_join("results.json")
	var log_path: String = _output_dir.path_join("command_log.txt")
	var review_path: String = _output_dir.path_join("review.md")
	var json_file: FileAccess = FileAccess.open(json_path, FileAccess.WRITE)
	var log_file: FileAccess = FileAccess.open(log_path, FileAccess.WRITE)
	var review_file: FileAccess = FileAccess.open(review_path, FileAccess.WRITE)
	if json_file == null or log_file == null or review_file == null:
		return false
	json_file.store_string(JSON.stringify(payload, "\t"))
	json_file.close()
	var log: String = ""
	for result: Dictionary in _results:
		log += "[%s] %s :: %s\n" % ["PASS" if bool(result.get("passed", false)) else "FAIL", String(result.get("target", "")), String(result.get("evidence", ""))]
	log_file.store_string(log)
	log_file.close()
	review_file.store_string("# CH01 C2B Economy Real Viewport Validation\n\nResult: %d/%d PASS. Original full Godot viewport PNGs are listed in `results.json`. Restart UI is N/A because it remains unimplemented; only its existing cleanup contract is checked nonvisually.\n" % [_pass_count(), _results.size()])
	review_file.close()
	return FileAccess.file_exists(json_path) and FileAccess.file_exists(log_path) and FileAccess.file_exists(review_path)


func _read_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			return raw.simplify_path() if raw.is_absolute_path() else ProjectSettings.globalize_path(raw).simplify_path()
	return ""


func _frames(count: int) -> void:
	for index: int in count:
		await get_tree().process_frame

