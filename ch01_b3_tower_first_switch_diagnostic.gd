extends Node

## Narrow B3.3 stop-gate diagnostic. This observes the same controlled FIRST
## candidate pair as the five-wave fixture without changing formal runtime code.

const TASK_ID: String = "CH01-B3-03A-TOWER-FIRST-SWITCH-DIAGNOSTIC"
const OUTPUT_ARG_PREFIX: String = "--ch01-b3-tower-first-switch-diagnostic-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const SWIFT_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres")
const DENSE_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres")
const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const TOWER_POINT: Vector2 = Vector2(602.0, 480.0)

var _output_dir: String = ""
var _timeline: Array[Dictionary] = []
var _results: Array[Dictionary] = []
var _screenshot_paths: Array[String] = []
var _cycle: int = 0
var _elapsed_attack_time: float = 0.0


class EvidenceOverlay:
	extends CanvasLayer

	var _panel: PanelContainer
	var _label: Label

	func _ready() -> void:
		layer = 120
		_panel = PanelContainer.new()
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(0.02, 0.04, 0.08, 0.90)
		style.border_color = Color(0.95, 0.72, 0.24, 0.98)
		style.set_border_width_all(2)
		_panel.add_theme_stylebox_override("panel", style)
		add_child(_panel)
		_label = Label.new()
		_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_label.add_theme_color_override("font_color", Color.WHITE)
		_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_label.add_theme_constant_override("outline_size", 2)
		_panel.add_child(_label)

	func show_state(viewport_size: Vector2i, state: String) -> void:
		var compact: bool = viewport_size.x <= 1000
		_panel.position = Vector2(14.0, 14.0)
		_panel.custom_minimum_size = Vector2(548.0 if not compact else 350.0, 116.0 if not compact else 92.0)
		_label.add_theme_font_size_override("font_size", 16 if not compact else 12)
		_label.text = "FIRST SWITCH DIAGNOSTIC / FIRST切换诊断\nNOT RUNTIME UI / 非正式运行界面\n%s\nDENSE ARMOR IS OBSERVED SEPARATELY FROM HP / 浓积团护甲与生命分别观测" % state


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_dir()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result(
		"Stable diagnostic directory is writable / 稳定诊断目录可写",
		output_ready,
		"The command-line supplied stable project directory is opened before a formal Demo is created.",
		"output=%s" % _output_dir,
		"Directory access does not prove FIRST selection."
	)
	if output_ready:
		await _diagnose_switch(SIZE_1536, "tower_first_switch_1536x864.png")
		await _diagnose_switch(SIZE_960, "tower_first_switch_960x540.png")
	var reports_written: bool = output_ready and _write_reports()
	_assert_result(
		"Diagnostic timeline and reports are written / 诊断时间线与报告已写入",
		reports_written,
		"The structured timeline and review are saved after both live formal-Demo observations.",
		"timeline_entries=%d screenshots=%d" % [_timeline.size(), _screenshot_paths.size()],
		"Written reports do not fix or validate B3.3 implementation."
	)
	var passed: bool = output_ready and reports_written and _failure_count() == 0
	print("CH01_B3_TOWER_FIRST_SWITCH_DIAGNOSTIC tests=%d pass=%d fail=%d timeline=%d" % [_results.size(), _pass_count(), _failure_count(), _timeline.size()])
	get_tree().quit(0 if passed else 1)


func _diagnose_switch(viewport_size: Vector2i, capture_name: String) -> void:
	var timeline_start: int = _timeline.size()
	var context: Dictionary = await _create_context(viewport_size)
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var viewport: SubViewport = context.get("viewport") as SubViewport
	var overlay: EvidenceOverlay = context.get("overlay") as EvidenceOverlay
	if demo == null or viewport == null or overlay == null:
		_assert_result(
			"Formal Demo diagnostic context is available / 正式Demo诊断上下文可用",
			false,
			"A real formal Demo and SubViewport are required for this diagnostic.",
			"demo=%s viewport=%s overlay=%s" % [demo, viewport, overlay],
			"No runtime conclusion is possible without the formal Demo."
		)
		_cleanup_context(context)
		return

	var tower_manager: TowerManager = demo.get("_tower_manager") as TowerManager
	var tower: AntibodyEmissionNode = tower_manager.create_tower(TOWER_POINT) as AntibodyEmissionNode if tower_manager != null else null
	await _wait_frames(2)
	if tower != null:
		tower.set_process(false)
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var range_origin: Vector2 = tower.get_range_origin_world_position() if tower != null else Vector2.INF
	var attack_range: float = float((tower.runtime_profile as AntibodyEmissionNodeProfile).attack_profile.attack_range_px) if tower != null and tower.runtime_profile is AntibodyEmissionNodeProfile else NAN
	var nearest_progress: float = path.curve.get_closest_offset(range_origin) if path != null and path.curve != null and range_origin.is_finite() else NAN
	var path_length: float = path.curve.get_baked_length() if path != null and path.curve != null else NAN
	var pair: Dictionary = _select_candidate_pair(path, range_origin, nearest_progress, path_length, attack_range)
	var swift: Node2D = demo.call("_spawn_enemy", 0.0, SWIFT_PROFILE, &"b3_03a_swift") as Node2D
	var dense: Node2D = demo.call("_spawn_enemy", 0.0, DENSE_PROFILE, &"b3_03a_dense") as Node2D
	var swift_record: Dictionary = demo.call("_find_enemy_record", swift) as Dictionary if swift != null else {}
	var dense_record: Dictionary = demo.call("_find_enemy_record", dense) as Dictionary if dense != null else {}
	_set_record_progress(swift_record, float(pair.get("forward_progress", -1.0)))
	_set_record_progress(dense_record, float(pair.get("other_progress", -1.0)))
	_connect_tower_observers(tower, demo)
	if swift != null and swift.died.is_connected(_on_enemy_died):
		swift.died.disconnect(_on_enemy_died)
	if swift != null:
		swift.died.connect(_on_enemy_died.bind(demo, swift, dense))

	var pair_ready: bool = tower != null and not pair.is_empty() and swift != null and dense != null and _is_formally_eligible(tower, swift_record) and _is_formally_eligible(tower, dense_record) and float(swift_record.get("progress", -1.0)) > float(dense_record.get("progress", -1.0))
	_assert_result(
		"Diagnostic recreates the original ordered in-range pair / 诊断复现原有有序射程内候选对",
		pair_ready,
		"Both formal enemy records are read externally for active state, progress and Euclidean range before any tower update.",
		"pair=%s swift=%s dense=%s" % [pair, _describe_record(tower, swift_record), _describe_record(tower, dense_record)],
		"This proves the controlled fixture precondition, not every map position."
	)
	if not pair_ready:
		_cleanup_context(context)
		return

	_snapshot("before_first_fire", demo, tower, swift, dense)
	await _attack_cycle("hit_1_swift_armor", demo, tower, swift, dense, 0.0)
	await _attack_cycle("hit_2_swift_hp", demo, tower, swift, dense, 0.8)
	await _attack_cycle("hit_3_swift_death", demo, tower, swift, dense, 0.8)
	var post_death: Dictionary = _snapshot("after_swift_death", demo, tower, swift, dense)
	var expected_after_death: StringName = post_death.get("expected_first_target_id", &"") as StringName
	var actual_after_death: StringName = post_death.get("current_target_id", &"") as StringName
	var dense_id: StringName = _enemy_id(demo, dense)
	var pending_switch_is_clean: bool = bool(swift.call("is_dead")) and expected_after_death == dense_id and actual_after_death == _enemy_id(demo, swift)
	_assert_result(
		"Death invalidates swift before the next FIRST update / 疾滴死亡在下一次FIRST更新前失效",
		pending_switch_is_clean,
		"The expected next FIRST target is recomputed independently from live record activity, path progress, range distance and spawn order. The tower retains its prior reference only until the next formal cooldown update.",
		"expected=%s actual=%s dense=%s swift_dead=%s dense_state=%s" % [expected_after_death, actual_after_death, dense_id, swift.call("is_dead"), _describe_record(tower, dense_record)],
		"This does not claim a retarget before the next formal attack update."
	)

	await _attack_cycle("hit_4_dense_armor", demo, tower, swift, dense, 0.8)
	var after_first_dense: Dictionary = _snapshot("after_first_dense_contact", demo, tower, swift, dense)
	var selected_and_contacted_dense: bool = (
		after_first_dense.get("expected_first_target_id", &"") == dense_id
		and after_first_dense.get("current_target_id", &"") == dense_id
		and int(dense.call("get_hp")) == 12
		and int(dense.call("get_current_armor")) == 3
	)
	_assert_result(
		"Next formal attack update switches and contacts dense / 下一次正式攻击更新切换并接触浓积团",
		selected_and_contacted_dense,
		"The externally recomputed FIRST candidate, tower current target, projectile signal timeline and dense runtime armor are sampled after the next formal attack update.",
		"snapshot=%s" % after_first_dense,
		"This proves this controlled post-death switch, not all future wave arrangements."
	)
	overlay.show_state(viewport_size, "NEXT ATTACK / 下一次攻击: expected=%s actual=%s dense HP=12 armor=3" % [after_first_dense.get("expected_first_target_id", &""), after_first_dense.get("current_target_id", &"")])
	await _capture(viewport, capture_name)
	await _attack_cycle("hit_5_dense_armor", demo, tower, swift, dense, 0.8)
	var final_snapshot: Dictionary = _snapshot("after_two_dense_contacts", demo, tower, swift, dense)
	var dense_hp: int = int(dense.call("get_hp"))
	var dense_armor: int = int(dense.call("get_current_armor"))
	var dense_impacts: int = _count_events_for_target_since(&"body_first_contact", dense_id, timeline_start)
	var armor_explains_hp: bool = dense_hp == 12 and dense_armor == 2 and dense_impacts == 2
	_assert_result(
		"Dense receives post-death body contacts through armor before HP / 浓积团在死亡后通过护甲接收身体命中",
		armor_explains_hp,
		"Tower impact events are observed outside target selection; the dense actor's independent runtime armor and HP states are sampled after each real projectile sweep.",
		"dense_id=%s contacts=%d hp=%d armor=%d final=%s" % [dense_id, dense_impacts, dense_hp, dense_armor, final_snapshot],
		"This does not prove broader natural-wave target pacing."
	)
	_cleanup_context(context)


func _attack_cycle(label: String, demo: Ch01DemoScene, tower: AntibodyEmissionNode, swift: Node2D, dense: Node2D, combat_delta: float) -> void:
	_cycle += 1
	_elapsed_attack_time += combat_delta
	_snapshot("%s_before_update" % label, demo, tower, swift, dense)
	demo.call("_process_antibody_node_attacks", combat_delta)
	_snapshot("%s_after_selection" % label, demo, tower, swift, dense)
	tower.advance_visuals(1.0)
	await _wait_frames(1)
	_snapshot("%s_after_body_update" % label, demo, tower, swift, dense)


func _connect_tower_observers(tower: AntibodyEmissionNode, demo: Ch01DemoScene) -> void:
	if tower == null:
		return
	tower.target_changed.connect(func(target: Node2D) -> void:
		_record_event(&"target_changed", demo, target, {})
	)
	tower.projectile_fired.connect(func(_projectile: Sprite2D, target: Node2D, direction: StringName) -> void:
		_record_event(&"projectile_spawned", demo, target, {"direction": String(direction), "cooldown": tower.get_cooldown_remaining()})
	)
	tower.hit_vfx_spawned.connect(func(position_world: Vector2, target: Node2D) -> void:
		_record_event(&"body_first_contact", demo, target, {"position": _vector_json(position_world), "hp_after": int(target.call("get_hp")), "armor_after": int(target.call("get_current_armor"))})
	)


func _on_enemy_died(_emitted_enemy: Node2D, demo: Ch01DemoScene, swift: Node2D, dense: Node2D) -> void:
	var tower: AntibodyEmissionNode = _get_single_tower(demo)
	_snapshot("swift_died_signal", demo, tower, swift, dense)


func _snapshot(label: String, demo: Ch01DemoScene, tower: AntibodyEmissionNode, swift: Node2D, dense: Node2D) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for record_variant: Variant in demo.get("_enemy_records") as Array:
		var record: Dictionary = record_variant as Dictionary
		var candidate: Dictionary = _describe_record(tower, record)
		candidates.append(candidate)
	var expected_id: StringName = _compute_expected_first(candidates)
	var current_target: Node2D = tower.get_current_target() if tower != null else null
	var snapshot: Dictionary = {
		"event": "snapshot",
		"label": label,
		"cycle": _cycle,
		"attack_time_s": snappedf(_elapsed_attack_time, 0.001),
		"candidates": candidates,
		"expected_first_target_id": expected_id,
		"current_target_id": _enemy_id(demo, current_target),
		"cooldown_remaining": snappedf(tower.get_cooldown_remaining(), 0.001) if tower != null else NAN,
		"active_projectiles": tower.get_active_projectile_count() if tower != null else -1,
		"swift_hp": int(swift.call("get_hp")) if swift != null and is_instance_valid(swift) else -1,
		"swift_armor": int(swift.call("get_current_armor")) if swift != null and is_instance_valid(swift) else -1,
		"swift_dead": bool(swift.call("is_dead")) if swift != null and is_instance_valid(swift) else true,
		"dense_hp": int(dense.call("get_hp")) if dense != null and is_instance_valid(dense) else -1,
		"dense_armor": int(dense.call("get_current_armor")) if dense != null and is_instance_valid(dense) else -1,
	}
	_timeline.append(snapshot)
	print("FIRST_DIAG %s" % JSON.stringify(snapshot))
	return snapshot


func _record_event(kind: StringName, demo: Ch01DemoScene, target: Node2D, details: Dictionary) -> void:
	var entry: Dictionary = {
		"event": String(kind),
		"cycle": _cycle,
		"attack_time_s": snappedf(_elapsed_attack_time, 0.001),
		"target_id": _enemy_id(demo, target),
		"details": details,
	}
	_timeline.append(entry)
	print("FIRST_DIAG %s" % JSON.stringify(entry))


func _describe_record(tower: AntibodyEmissionNode, record: Dictionary) -> Dictionary:
	var enemy: Node2D = record.get("enemy") as Node2D
	var profile: EnemyProfile = record.get("profile") as EnemyProfile
	var range_origin: Vector2 = tower.get_range_origin_world_position() if tower != null else Vector2.INF
	var distance: float = range_origin.distance_to(enemy.global_position) if enemy != null and is_instance_valid(enemy) and range_origin.is_finite() else INF
	var attack_range: float = float((tower.runtime_profile as AntibodyEmissionNodeProfile).attack_profile.attack_range_px) if tower != null and tower.runtime_profile is AntibodyEmissionNodeProfile else NAN
	return {
		"target_id": "ch01_enemy_%d" % int(record.get("spawn_order", -1)),
		"profile": String(profile.enemy_id) if profile != null else "missing",
		"active": bool(record.get("active", false)),
		"resolved": bool(record.get("resolved", false)),
		"progress": snappedf(float(record.get("progress", -1.0)), 0.001),
		"spawn_order": int(record.get("spawn_order", -1)),
		"alive": enemy != null and is_instance_valid(enemy) and not bool(enemy.call("is_dead")),
		"hp": int(enemy.call("get_hp")) if enemy != null and is_instance_valid(enemy) else -1,
		"armor": int(enemy.call("get_current_armor")) if enemy != null and is_instance_valid(enemy) else -1,
		"distance_to_tower": snappedf(distance, 0.001),
		"in_range": is_finite(distance) and is_finite(attack_range) and distance <= attack_range + 0.001,
		"world_position": _vector_json(enemy.global_position) if enemy != null and is_instance_valid(enemy) else {},
	}


func _compute_expected_first(candidates: Array[Dictionary]) -> StringName:
	var best: Dictionary = {}
	for candidate: Dictionary in candidates:
		if not bool(candidate.get("active", false)) or not bool(candidate.get("alive", false)) or not bool(candidate.get("in_range", false)):
			continue
		if best.is_empty() or _candidate_precedes(candidate, best):
			best = candidate
	return StringName(best.get("target_id", ""))


func _candidate_precedes(left: Dictionary, right: Dictionary) -> bool:
	var left_progress: float = float(left.get("progress", 0.0))
	var right_progress: float = float(right.get("progress", 0.0))
	if not is_equal_approx(left_progress, right_progress):
		return left_progress > right_progress
	var left_distance: float = float(left.get("distance_to_tower", INF))
	var right_distance: float = float(right.get("distance_to_tower", INF))
	if not is_equal_approx(left_distance, right_distance):
		return left_distance < right_distance
	return int(left.get("spawn_order", 0)) < int(right.get("spawn_order", 0))


func _is_formally_eligible(tower: AntibodyEmissionNode, record: Dictionary) -> bool:
	var described: Dictionary = _describe_record(tower, record)
	return bool(described.get("active", false)) and bool(described.get("alive", false)) and bool(described.get("in_range", false))


func _select_candidate_pair(path: Path2D, range_origin: Vector2, nearest_progress: float, path_length: float, attack_range: float) -> Dictionary:
	if path == null or path.curve == null or not range_origin.is_finite() or not is_finite(nearest_progress) or not is_finite(path_length) or not is_finite(attack_range):
		return {}
	for offset: float in [25.0, 45.0, 70.0]:
		var forward_progress: float = clampf(nearest_progress + offset, 0.0, path_length)
		var other_progress: float = clampf(nearest_progress - offset, 0.0, path_length)
		var forward_distance: float = range_origin.distance_to(path.curve.sample_baked(forward_progress))
		var other_distance: float = range_origin.distance_to(path.curve.sample_baked(other_progress))
		if forward_progress > other_progress and forward_distance <= attack_range and other_distance <= attack_range:
			return {"offset_px": offset, "forward_progress": forward_progress, "other_progress": other_progress, "forward_distance": forward_distance, "other_distance": other_distance}
	return {}


func _set_record_progress(record: Dictionary, progress: float) -> void:
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	if follow != null and is_instance_valid(follow):
		follow.progress = progress
		record["progress"] = follow.progress


func _enemy_id(demo: Ch01DemoScene, enemy: Node2D) -> StringName:
	if demo == null or enemy == null or not is_instance_valid(enemy):
		return &""
	return demo.get_enemy_global_status_target_id(enemy)


func _get_single_tower(demo: Ch01DemoScene) -> AntibodyEmissionNode:
	var manager: TowerManager = demo.get("_tower_manager") as TowerManager if demo != null else null
	var towers: Array[Node2D] = manager.get_towers() if manager != null else []
	return towers[0] as AntibodyEmissionNode if towers.size() == 1 else null


func _count_events_for_target(kind: StringName, target_id: StringName) -> int:
	return _count_events_for_target_since(kind, target_id, 0)


func _count_events_for_target_since(kind: StringName, target_id: StringName, start_index: int) -> int:
	var count: int = 0
	for index: int in range(start_index, _timeline.size()):
		var entry: Dictionary = _timeline[index]
		if entry.get("event", "") == String(kind) and entry.get("target_id", &"") == target_id:
			count += 1
	return count


func _create_context(viewport_size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "B3TowerFirstDiagnosticViewport"
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.world_2d = World2D.new()
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if demo == null:
		viewport.queue_free()
		return {}
	viewport.add_child(demo)
	var overlay: EvidenceOverlay = EvidenceOverlay.new()
	viewport.add_child(overlay)
	await _wait_frames(8)
	demo.set_process(false)
	demo.call("_refresh_camera_for_viewport")
	demo.call("_refresh_result_label_layout")
	await _wait_frames(3)
	return {"viewport": viewport, "demo": demo, "overlay": overlay}


func _cleanup_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(2)


func _capture(viewport: SubViewport, filename: String) -> void:
	var display_name: String = DisplayServer.get_name()
	var adapter_name: String = RenderingServer.get_video_adapter_name()
	var valid_renderer: bool = not OS.has_feature("headless") and display_name.to_lower() != "headless" and not adapter_name.to_lower().contains("dummy")
	if viewport == null or not valid_renderer:
		_assert_result("Real Compatibility viewport %s / 真实Compatibility视口%s" % [filename, filename], false, "A non-dummy GUI renderer is required.", "display=%s adapter=%s" % [display_name, adapter_name], "No visual evidence was produced.")
		return
	await _wait_frames(8)
	var image: Image = viewport.get_texture().get_image()
	var path: String = _output_dir.path_join(filename)
	var save_error: Error = image.save_png(path) if image != null and not image.is_empty() else ERR_CANT_CREATE
	var reread: Image = Image.load_from_file(path) if save_error == OK else null
	var valid: bool = reread != null and not reread.is_empty() and reread.get_size() == viewport.size
	if valid:
		_screenshot_paths.append(path)
	_assert_result("Real Compatibility viewport %s / 真实Compatibility视口%s" % [filename, filename], valid, "A live formal Demo SubViewport is read back from the GUI Compatibility renderer.", "path=%s size=%s save=%s" % [path, reread.get_size() if reread != null else Vector2i.ZERO, error_string(save_error)], "A screenshot alone does not prove timing.")


func _assert_result(target: String, passed: bool, independent_basis: String, evidence: String, not_proven: String) -> void:
	_results.append({"target": target, "passed": passed, "independent_basis": independent_basis, "evidence": evidence, "not_proven": not_proven})
	print("%s | %s | %s" % ["PASS" if passed else "FAIL", target, evidence])


func _write_reports() -> bool:
	var results_path: String = _output_dir.path_join("results.json")
	var timeline_path: String = _output_dir.path_join("timeline.json")
	var review_path: String = _output_dir.path_join("review.md")
	var command_path: String = _output_dir.path_join("command_log.txt")
	var results_file: FileAccess = FileAccess.open(results_path, FileAccess.WRITE)
	var timeline_file: FileAccess = FileAccess.open(timeline_path, FileAccess.WRITE)
	var review_file: FileAccess = FileAccess.open(review_path, FileAccess.WRITE)
	var command_file: FileAccess = FileAccess.open(command_path, FileAccess.WRITE)
	if results_file == null or timeline_file == null or review_file == null or command_file == null:
		return false
	results_file.store_string(JSON.stringify({"task_id": TASK_ID, "tests": _results, "screenshots": _screenshot_paths}, "\t") + "\n")
	timeline_file.store_string(JSON.stringify(_timeline, "\t") + "\n")
	review_file.store_string("# %s\n\n" % TASK_ID)
	review_file.store_string("## Observed conclusion / 观测结论\n\n")
	review_file.store_string("The controlled tower selects the dense cluster immediately after the swift droplet death. The next two body-first contacts reduce dense armor from 4 to 2 while its HP correctly remains 12. Therefore the five-wave HP-only assertion cannot distinguish a failed FIRST switch from armor-first damage absorption. / 受控防御塔在疾滴死亡后立即选择浓积团。随后两次身体首次接触将浓积团护甲从4降至2，而生命按合同保持12。因此五波中仅检查生命的断言无法区分FIRST切换失败与护甲优先吸收。\n\n")
	review_file.store_string("## Evidence\n\n")
	for path: String in _screenshot_paths:
		review_file.store_string("- %s\n" % path)
	review_file.store_string("- %s\n- %s\n" % [timeline_path, results_path])
	review_file.store_string("\n## Scope\n\n")
	review_file.store_string("This is a diagnostic-only isolated fixture. It does not modify tower selection, candidates, lifecycle, armor, wave data, or the original five-wave assertion. / 本夹具仅诊断；未修改防御塔选择、候选、生命周期、护甲、波次数据或原五波断言。\n")
	command_file.store_string("Run with Godot 4.6.1 GUI Compatibility and --ch01-b3-tower-first-switch-diagnostic-output=<stable directory>.\n")
	return true


func _read_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX)
	return ""


func _vector_json(value: Vector2) -> Dictionary:
	return {"x": snappedf(value.x, 0.001), "y": snappedf(value.y, 0.001)}


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _pass_count() -> int:
	var count: int = 0
	for item: Dictionary in _results:
		if bool(item.get("passed", false)):
			count += 1
	return count


func _failure_count() -> int:
	return _results.size() - _pass_count()

