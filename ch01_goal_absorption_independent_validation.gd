extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-goal-absorption-independent-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const SLIME_PROFILE: Resource = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const SWIFT_PROFILE: Resource = preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres")
const DENSE_PROFILE: Resource = preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres")
const MANIFEST_PATH: String = "res://art/scenes/ch01_bilirubin_r4_p0/scene_ch01_r4_runtime_manifest.json"
const CANVAS_SIZE: Vector2 = Vector2(1920.0, 1080.0)
const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const ALPHA_THRESHOLD: float = 0.01
const PATH_TOLERANCE_PX: float = 1.0

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []
var _metrics: Dictionary = {}
var _log_lines: PackedStringArray = PackedStringArray()


class EvidenceBanner extends CanvasLayer:
	var _label: Label

	func _ready() -> void:
		layer = 90
		_label = Label.new()
		_label.position = Vector2(18.0, 16.0)
		_label.size = Vector2(760.0, 72.0)
		_label.add_theme_font_size_override("font_size", 17)
		_label.add_theme_color_override("font_color", Color("fff9df"))
		_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
		_label.add_theme_constant_override("shadow_offset_x", 2)
		_label.add_theme_constant_override("shadow_offset_y", 2)
		add_child(_label)

	func set_stage(stage: String) -> void:
		if _label != null:
			_label.text = "INDEPENDENT VERIFY / 独立验证\n%s" % stage


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var directory_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable evidence directory is writable / 稳定证据目录可写", directory_ready, "The command line supplied a project-stable output path.", "output=%s" % _output_dir, "Directory access does not prove gameplay.")
	if directory_ready:
		await _validate_geometry_contract()
		await _validate_single_enemy_lifecycle_and_viewports(SIZE_1536, true)
		await _validate_single_enemy_lifecycle_and_viewports(SIZE_960, false)
		await _validate_adjacent_wave_leaks()
		await _validate_profile_reuse()
	var reports_written: bool = _write_reports()
	var passed: bool = directory_ready and reports_written and _failure_count() == 0
	print("CH01_GOAL_ABSORPTION_INDEPENDENT tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_geometry_contract() -> void:
	var context: Dictionary = await _create_context(SIZE_1536)
	if context.is_empty():
		return
	var manifest: Dictionary = _read_manifest()
	var anchors: Dictionary = manifest.get("anchors", {}) as Dictionary
	var anchor: Vector2 = _vector_from_array(anchors.get("goal_absorption", []) as Array)
	var path_goal: Vector2 = _vector_from_array(anchors.get("path_goal", []) as Array)
	var runtime: Node = context.get("runtime") as Node
	var path: Path2D = context.get("path") as Path2D
	var base: Sprite2D = runtime.get_node_or_null("BaseState") as Sprite2D if runtime != null else null
	var absorption_progress: float = path.curve.get_closest_offset(path.to_local(anchor)) if path != null and path.curve != null else -1.0
	var goal_progress: float = path.curve.get_closest_offset(path.to_local(path_goal)) if path != null and path.curve != null else -1.0
	var mapped: Vector2 = path.to_global(path.curve.sample_baked(absorption_progress)) if path != null and path.curve != null and absorption_progress >= 0.0 else Vector2.INF
	var alpha: float = _base_alpha_at_world(base, anchor)
	var base_blocker_contains_anchor: bool = _base_blocker_contains(manifest, anchor)
	_assert_result("Manifest goal_absorption anchor maps to ordered Path2D within 1px / 吸收锚点映射到有序路径误差不超过1px", anchor != Vector2.INF and mapped.distance_to(anchor) <= PATH_TOLERANCE_PX, "The manifest is parsed directly and the live Curve2D is sampled independently.", "anchor=%s mapped=%s error=%.3f" % [anchor, mapped, mapped.distance_to(anchor)], "This does not prove leak resolution.")
	_assert_result("Absorption progress is strictly before geometric path_goal / 吸收进度严格早于几何终点", absorption_progress >= 0.0 and goal_progress > absorption_progress, "Both anchors are projected onto the same live Curve2D.", "absorption=%.3f path_goal=%.3f delta=%.3f" % [absorption_progress, goal_progress, goal_progress - absorption_progress], "This does not change the route geometry.")
	_assert_result("Absorption anchor lies in visible BaseState alpha / 吸收锚点位于主城可见alpha主体内", alpha > ALPHA_THRESHOLD, "The live BaseState Sprite2D transform maps the world anchor to its actual texture pixel.", "alpha=%.3f threshold=%.2f" % [alpha, ALPHA_THRESHOLD], "This does not approve final base art.")
	_assert_result("Absorption anchor lies in approved base blocker / 吸收锚点位于已批准主城阻挡器内", base_blocker_contains_anchor, "The manifest base blocker is parsed separately from the runtime absorption check.", "anchor=%s" % anchor, "This does not make the blocker a combat collision rule.")
	_metrics["geometry"] = {"anchor": [anchor.x, anchor.y], "path_goal": [path_goal.x, path_goal.y], "absorption_progress": absorption_progress, "path_goal_progress": goal_progress, "remaining_progress": goal_progress - absorption_progress, "mapping_error_px": mapped.distance_to(anchor), "base_alpha": alpha}
	await _destroy_context(context)


func _validate_single_enemy_lifecycle_and_viewports(size: Vector2i, capture_all_stages: bool) -> void:
	var context: Dictionary = await _create_context(size)
	if context.is_empty():
		return
	var demo: Node = context.get("demo") as Node
	var runtime: Node = context.get("runtime") as Node
	var path: Path2D = context.get("path") as Path2D
	var camera: Camera2D = context.get("camera") as Camera2D
	var banner: EvidenceBanner = context.get("banner") as EvidenceBanner
	var absorption: float = path.curve.get_closest_offset(path.to_local((runtime.get_node_or_null("GoalAbsorptionAnchor") as Marker2D).global_position))
	var camera_before: Dictionary = _camera_signature(camera)
	demo.call("_start_next_wave")
	await _wait_frames(2)
	var records: Array = demo.get("_enemy_records") as Array
	var record_count_before: int = records.size()
	var record: Dictionary = records[0] as Dictionary if not records.is_empty() else {}
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	var adapter_before: Variant = record.get("hero_card_adapter")
	var hero_controller: Node = demo.get("_hero_card_controller") as Node
	var registered_before: int = int(hero_controller.call("get_registered_enemy_count")) if hero_controller != null else -1
	_assert_result("Real Wave 1 creates an active enemy record and HeroCard registration / 真实第一波生成活动敌人与英雄卡注册", follow != null and bool(record.get("active", false)) and adapter_before != null and registered_before >= 1, "The actual Demo starts Wave 1 and the spawned record, node tree, and HeroCard controller are observed.", "records=%d registered=%d" % [records.size(), registered_before], "This does not prove later leak cleanup.")
	if follow == null:
		await _destroy_context(context)
		return
	follow.progress = absorption - 48.0
	record["progress"] = follow.progress
	if capture_all_stages:
		banner.set_stage("APPROACH / 接近主城：敌人仍在吸收点之前")
		await _capture(context, "approach_1536x864.png")
	var hp_before: int = int(demo.get("_base_hp"))
	var resolved_before: int = int(demo.get("_resolved_enemy_count"))
	var path_follow_count_before: int = _path_follow_count(path)
	follow.progress = absorption - 0.5
	record["progress"] = follow.progress
	if capture_all_stages:
		banner.set_stage("INSIDE OCCLUDED / 进入主城并受主体遮挡")
		await _capture(context, "inside_occluded_1536x864.png")
	demo.call("_update_enemy_movement", 0.02)
	await _wait_frames(3)
	var records_after: Array = demo.get("_enemy_records") as Array
	var registered_after: int = int(hero_controller.call("get_registered_enemy_count")) if hero_controller != null else -1
	var path_follow_count_after: int = _path_follow_count(path)
	var resolved_once: bool = bool(record.get("resolved", false)) and not bool(record.get("active", true)) and int(demo.get("_base_hp")) == hp_before - 1 and int(demo.get("_resolved_enemy_count")) == resolved_before + 1 and records_after.size() == record_count_before - 1 and path_follow_count_after == path_follow_count_before - 1 and record.get("hero_card_adapter") == null and registered_after == registered_before - 1
	_assert_result("Crossing absorption resolves once and removes active PathFollow / 越过吸收点仅结算一次并清理活动路径节点", resolved_once, "Base HP, wave resolved count, active record array, Path2D children, and HeroCard registration are sampled after actual Demo movement.", "hp=%d->%d resolved=%d->%d records=%d->%d follows=%d->%d registered=%d->%d" % [hp_before, int(demo.get("_base_hp")), resolved_before, int(demo.get("_resolved_enemy_count")), record_count_before, records_after.size(), path_follow_count_before, path_follow_count_after, registered_before, registered_after], "This does not measure normal-speed player pacing.")
	demo.call("_update_enemy_movement", 0.5)
	await _wait_frames(2)
	_assert_result("The same leaked record cannot deduct base HP twice / 同一漏怪记录不能二次扣血", int(demo.get("_base_hp")) == hp_before - 1 and int(demo.get("_resolved_enemy_count")) == resolved_before + 1, "The Demo movement loop is invoked again after the record has left the active array.", "hp=%d resolved=%d" % [int(demo.get("_base_hp")), int(demo.get("_resolved_enemy_count"))], "This does not cover separate enemy instances.")
	banner.set_stage("RESOLVED GONE / 已消失：HP与已结算数已更新")
	await _capture(context, "resolved_gone_1536x864.png" if capture_all_stages else "resolved_gone_960x540.png")
	_assert_result("Fixed camera remains unchanged through approach, absorption and cleanup / 固定相机在接近、吸收、清理期间不移动", _camera_signature(camera) == camera_before, "The live MainCamera position, zoom and offset are sampled before and after the lifecycle.", "before=%s after=%s" % [camera_before, _camera_signature(camera)], "This does not evaluate final camera aesthetics.")
	await _destroy_context(context)


func _validate_adjacent_wave_leaks() -> void:
	var context: Dictionary = await _create_context(SIZE_1536)
	if context.is_empty():
		return
	var demo: Node = context.get("demo") as Node
	var runtime: Node = context.get("runtime") as Node
	var path: Path2D = context.get("path") as Path2D
	var absorption: float = path.curve.get_closest_offset(path.to_local((runtime.get_node_or_null("GoalAbsorptionAnchor") as Marker2D).global_position))
	demo.call("_start_next_wave")
	demo.call("_process_wave_spawning", 10.0)
	await _wait_frames(2)
	var records: Array = demo.get("_enemy_records") as Array
	var selected: Array[Dictionary] = []
	for candidate: Variant in records:
		if selected.size() >= 2:
			break
		var record: Dictionary = candidate as Dictionary
		var follow: PathFollow2D = record.get("follow") as PathFollow2D
		if follow != null:
			follow.progress = absorption - 0.5
			record["progress"] = follow.progress
			selected.append(record)
	var hp_before: int = int(demo.get("_base_hp"))
	var resolved_before: int = int(demo.get("_resolved_enemy_count"))
	demo.call("_update_enemy_movement", 0.02)
	await _wait_frames(3)
	var both_resolved: bool = selected.size() == 2
	for selected_record: Dictionary in selected:
		both_resolved = both_resolved and bool(selected_record.get("resolved", false)) and not bool(selected_record.get("active", true))
	_assert_result("Two adjacent real wave leaks resolve independently once each / 两个紧邻真实漏怪各自只结算一次", both_resolved and int(demo.get("_base_hp")) == hp_before - 2 and int(demo.get("_resolved_enemy_count")) == resolved_before + 2, "Two separate Wave 1 instances share the formal generator and reach the same absorption progress in one real movement update.", "hp=%d->%d resolved=%d->%d" % [hp_before, int(demo.get("_base_hp")), resolved_before, int(demo.get("_resolved_enemy_count"))], "This does not test every possible multi-enemy spacing.")
	await _destroy_context(context)


func _validate_profile_reuse() -> void:
	var context: Dictionary = await _create_context(SIZE_1536)
	if context.is_empty():
		return
	var demo: Node = context.get("demo") as Node
	var runtime: Node = context.get("runtime") as Node
	var path: Path2D = context.get("path") as Path2D
	var absorption: float = path.curve.get_closest_offset(path.to_local((runtime.get_node_or_null("GoalAbsorptionAnchor") as Marker2D).global_position))
	var profile_ids: Array[String] = []
	var all_shared: bool = true
	for profile: Resource in [SLIME_PROFILE, SWIFT_PROFILE, DENSE_PROFILE]:
		var enemy: Node2D = demo.call("_spawn_enemy", 0.0, profile) as Node2D
		var records: Array = demo.get("_enemy_records") as Array
		var record: Dictionary = records[-1] as Dictionary if not records.is_empty() else {}
		var follow: PathFollow2D = record.get("follow") as PathFollow2D
		var hp_before: int = int(demo.get("_base_hp"))
		var enemy_id: String = String(profile.get("enemy_id"))
		profile_ids.append(enemy_id)
		if follow == null:
			all_shared = false
			continue
		follow.progress = absorption
		record["progress"] = absorption
		demo.call("_update_enemy_movement", 0.0)
		await _wait_frames(2)
		all_shared = all_shared and bool(record.get("resolved", false)) and not bool(record.get("active", true)) and int(demo.get("_base_hp")) == hp_before - int(profile.get("base_damage"))
	_assert_result("All three EnemyProfiles use the same absorption progress without type branches / 三类敌人不分类型共用同一吸收进度", all_shared and profile_ids == ["bilirubin_slime", "bilirubin_swift_droplet", "bilirubin_dense_cluster"], "Each real profile enters the formal Demo spawn path at the independently projected absorption progress; only profile base_damage varies.", "profiles=%s absorption=%.3f" % [profile_ids, absorption], "This does not prove final enemy balance.")
	await _destroy_context(context)


func _create_context(size: Vector2i) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = true
	viewport.world_2d = World2D.new()
	add_child(viewport)
	var demo: Node = DEMO_SCENE.instantiate() as Node
	if demo == null:
		_assert_result("Formal Demo instantiates / 正式Demo可实例化", false, "The committed scene is instantiated directly.", "scene=null", "No runtime evidence is available.")
		viewport.queue_free()
		return {}
	viewport.add_child(demo)
	var banner := EvidenceBanner.new()
	viewport.add_child(banner)
	await _wait_frames(8)
	demo.set_process(false)
	demo.call("_refresh_camera_for_viewport")
	demo.call("_refresh_result_label_layout")
	await _wait_frames(3)
	var runtime: Node = demo.get_node_or_null("SceneRuntime") as Node
	var path: Path2D = runtime.call("get_path_2d") as Path2D if runtime != null and runtime.has_method("get_path_2d") else null
	var camera: Camera2D = demo.get_node_or_null("MainCamera") as Camera2D
	_assert_result("Formal Demo context owns live R4 runtime, Path2D and MainCamera / 正式Demo上下文拥有真实R4运行时、路径与主相机", runtime != null and path != null and path.curve != null and camera != null, "Nodes are located in the instantiated committed Demo scene, not supplied by the validator.", "runtime=%s path=%s camera=%s" % [runtime != null, path != null, camera != null], "This does not validate gameplay by itself.")
	if runtime == null or path == null or path.curve == null or camera == null:
		viewport.queue_free()
		return {}
	return {"viewport": viewport, "demo": demo, "runtime": runtime, "path": path, "camera": camera, "banner": banner}


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(3)


func _capture(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport == null or OS.has_feature("headless") or DisplayServer.get_name().to_lower() == "headless":
		_assert_result("Real Godot viewport capture %s / 真实Godot视口截图%s" % [filename, filename], false, "A GUI renderer is required.", "display=%s" % DisplayServer.get_name(), "No screenshot was accepted.")
		return
	await _wait_frames(7)
	var texture: ViewportTexture = viewport.get_texture()
	var image: Image = texture.get_image() if texture != null else null
	var path: String = _output_dir.path_join(filename)
	var save_error: Error = image.save_png(path) if image != null and not image.is_empty() else ERR_CANT_CREATE
	var saved: Image = Image.load_from_file(path) if save_error == OK else null
	var valid: bool = saved != null and not saved.is_empty() and saved.get_size() == viewport.size and saved.get_used_rect().size.x > 16 and saved.get_used_rect().size.y > 16
	if valid:
		_screenshots.append({"filename": filename, "path": path, "size": [viewport.size.x, viewport.size.y], "sha256": FileAccess.get_sha256(path), "real_godot_viewport": true})
	_assert_result("Real Godot viewport capture %s / 真实Godot视口截图%s" % [filename, filename], valid, "The running GUI Compatibility SubViewport texture is saved and re-read at its requested dimensions.", "path=%s size=%s save=%s" % [path, viewport.size, error_string(save_error)], "A screenshot proves only this captured frame.")


func _read_manifest() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	return parsed as Dictionary if parsed is Dictionary else {}


func _base_alpha_at_world(base: Sprite2D, world_point: Vector2) -> float:
	if base == null or base.texture == null:
		return 0.0
	var image: Image = base.texture.get_image()
	if image == null or image.is_empty():
		return 0.0
	var local: Vector2 = base.to_local(world_point)
	var pixel: Vector2i = Vector2i((local - base.offset + base.texture.get_size() * 0.5).floor())
	if pixel.x < 0 or pixel.y < 0 or pixel.x >= image.get_width() or pixel.y >= image.get_height():
		return 0.0
	return image.get_pixelv(pixel).a


func _base_blocker_contains(manifest: Dictionary, point: Vector2) -> bool:
	var contract: Dictionary = manifest.get("placement_contract", {}) as Dictionary
	for blocker_variant: Variant in contract.get("base_blockers", []) as Array:
		var blocker: Dictionary = blocker_variant as Dictionary
		var center: Vector2 = _vector_from_array(blocker.get("center_px", []) as Array)
		if center != Vector2.INF and point.distance_to(center) <= float(blocker.get("radius_px", 0.0)):
			return true
	return false


func _vector_from_array(value: Array) -> Vector2:
	if value.size() != 2:
		return Vector2.INF
	return Vector2(float(value[0]), float(value[1]))


func _path_follow_count(path: Path2D) -> int:
	var count: int = 0
	for child: Node in path.get_children():
		if child is PathFollow2D:
			count += 1
	return count


func _camera_signature(camera: Camera2D) -> Dictionary:
	return {"position": camera.position, "zoom": camera.zoom, "offset": camera.offset} if camera != null else {}


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX)
	return ""


func _assert_result(target: String, passed: bool, independent_basis: String, evidence: String, not_proven: String) -> void:
	_results.append({"target": target, "passed": passed, "independent_basis": independent_basis, "evidence": evidence, "not_proven": not_proven})
	_log_lines.append("%s | %s | %s" % ["PASS" if passed else "FAIL", target, evidence])
	print("%s %s | %s" % ["PASS" if passed else "FAIL", target, evidence])


func _pass_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("passed", false)):
			count += 1
	return count


func _failure_count() -> int:
	return _results.size() - _pass_count()


func _write_reports() -> bool:
	if _output_dir.is_empty():
		return false
	var payload: Dictionary = {"task": "CH01-GOAL-ABSORPTION-INDEPENDENT-VERIFY-01", "head": _read_git_head(), "tests": _results.size(), "pass": _pass_count(), "fail": _failure_count(), "results": _results, "screenshots": _screenshots, "metrics": _metrics, "status": "pass" if _failure_count() == 0 else "fail"}
	var review: String = "# Ch01 Goal Absorption Independent Verification\n\n"
	review += "- Scope: independent runtime verification of commit %s.\n" % _read_git_head()
	review += "- Evidence: manifest, live Curve2D, live BaseState alpha, base blocker, Wave generator state, active SceneTree nodes, and real Godot GUI viewport captures.\n"
	review += "- This verification does not reuse the known flawed implementation self-test fixture.\n\n"
	review += "## Results\n\n"
	for result: Dictionary in _results:
		review += "- [%s] %s: %s\n" % ["PASS" if bool(result.get("passed", false)) else "FAIL", result.get("target", ""), result.get("evidence", "")]
	review += "\n## Scope\n\n"
	review += "- PASS proves the committed runtime resolves leaks at the in-base anchor and cleans the active runtime state once.\n"
	review += "- PASS does not approve final base art, game balance, full normal-speed human E2E, semantic review, or user acceptance.\n"
	return _write_text("results.json", JSON.stringify(payload, "\t")) and _write_text("review.md", review) and _write_text("command_log.txt", "\n".join(_log_lines) + "\n")


func _write_text(filename: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(_output_dir.path_join(filename), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return true


func _read_git_head() -> String:
	var output: Array = []
	var exit_code: int = OS.execute("git", ["rev-parse", "HEAD"], output, true)
	return String(output[0]).strip_edges() if exit_code == 0 and not output.is_empty() else "unavailable"


func _wait_frames(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame

