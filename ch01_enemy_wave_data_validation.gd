extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-enemy-wave-data-output="
const OUTPUT_1536: String = "ch01_enemy_wave_data_profiles_1536x864.png"
const OUTPUT_960: String = "ch01_enemy_wave_data_profiles_960x540.png"
const OUTPUT_JSON: String = "ch01_enemy_wave_data_results.json"
const OUTPUT_REVIEW: String = "ch01_enemy_wave_data_review.md"
const OUTPUT_LOG: String = "ch01_enemy_wave_data.log"
const R4_GEOMETRY: GDScript = preload("res://ch01_r4_path_geometry.gd")
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const SWIFT_DROPLET_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres")
const DENSE_CLUSTER_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres")
const RUNTIME_SCENE_PATH: String = "res://enemy_ch01_bilirubin_slime.tscn"
const STEP_SECONDS: float = 0.01
const TRAVEL_TIME_TOLERANCE_SECONDS: float = STEP_SECONDS + 0.0001
const CANVAS_SIZE: Vector2 = Vector2(1920.0, 1080.0)

const EXPECTED: Dictionary = {
	&"bilirubin_slime": {
		"display_name": "Bilirubin Slime / 胆红素软泥怪", "max_hp": 3, "move_speed_px_s": 140.0,
		"kill_reward": 5, "base_damage": 1, "engaged_attack_damage": 1, "engaged_attack_interval_s": 1.0,
		"visual_state": "existing_visual_proxy",
	},
	&"bilirubin_swift_droplet": {
		"display_name": "Bilirubin Swift Droplet / 胆红素疾滴", "max_hp": 2, "move_speed_px_s": 200.0,
		"kill_reward": 4, "base_damage": 1, "engaged_attack_damage": 1, "engaged_attack_interval_s": 1.0,
		"visual_state": "non_final_graybox",
	},
	&"bilirubin_dense_cluster": {
		"display_name": "Bilirubin Dense Cluster / 胆红素浓积团", "max_hp": 12, "move_speed_px_s": 100.0,
		"kill_reward": 10, "base_damage": 1, "engaged_attack_damage": 1, "engaged_attack_interval_s": 1.0,
		"visual_state": "non_final_graybox",
	},
}


var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _metrics: Dictionary = {}
var _screenshot_records: Dictionary = {}
var _route_length_px: float = 0.0


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_validation()
	_print_summary()
	get_tree().quit(0 if passed else 1)


func _run_validation() -> bool:
	if not _configure_output_directory():
		return false
	_validate_r4_geometry_contract()
	for profile: EnemyProfile in [SLIME_PROFILE, SWIFT_DROPLET_PROFILE, DENSE_CLUSTER_PROFILE]:
		await _validate_profile_runtime(profile)
		_validate_no_defense_travel(profile)
	await _capture_profile_viewport(Vector2i(1536, 864), OUTPUT_1536)
	await _capture_profile_viewport(Vector2i(960, 540), OUTPUT_960)
	_validate_evidence_bundle()
	var evidence_written: bool = _write_evidence_files()
	return _all_passed() and evidence_written


func _configure_output_directory() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var requested: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = requested.simplify_path() if requested.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(requested).simplify_path()
	var ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK and DirAccess.dir_exists_absolute(_output_dir)
	_assert_result(
		"Stable evidence directory is available / 稳定证据目录可写入",
		ready,
		"output=%s" % _output_dir,
		"Directory existence is checked outside the runtime profiles.",
		"It does not prove screenshot or report content yet."
	)
	return ready


func _validate_r4_geometry_contract() -> void:
	var manifest: Dictionary = R4_GEOMETRY.load_manifest()
	var route: Dictionary = manifest.get("route", {}) as Dictionary
	var road: Dictionary = manifest.get("road", {}) as Dictionary
	var curve: Curve2D = R4_GEOMETRY.build_curve(manifest)
	_route_length_px = curve.get_baked_length()
	var route_valid: bool = String(manifest.get("asset_status", "")) == "production_wip" \
		and bool(route.get("ordered_path", false)) \
		and int(route.get("branches", -1)) == 0 \
		and int(route.get("intersections", -1)) == 0 \
		and int(route.get("readable_return_loops", -1)) == 2 \
		and is_equal_approx(float(road.get("core_width_px", 0.0)), 104.0) \
		and _route_length_px > 0.0
	_assert_result(
		"R4 path geometry remains the independent no-defense travel basis / R4路径保持无防守行进独立依据",
		route_valid,
		"length_px=%.3f ordered=%s branches=%s intersections=%s loops=%s" % [_route_length_px, route.get("ordered_path", false), route.get("branches", -1), route.get("intersections", -1), route.get("readable_return_loops", -1)],
		"Project-contained R4 geometry manifest and Curve2D baked length, not a profile field.",
		"It does not prove the future five-wave composition."
	)
	_assert_result(
		"R4 core width remains 104px for unchanged Demo context / R4核心宽度保持104px",
		is_equal_approx(float(road.get("core_width_px", 0.0)), 104.0),
		"road.core_width_px=%s" % road.get("core_width_px", "missing"),
		"Runtime geometry manifest is read independently from enemy assets.",
		"It does not add a placement rule for enemies."
	)


func _validate_profile_runtime(profile: EnemyProfile) -> void:
	var expected: Dictionary = EXPECTED.get(profile.enemy_id, {}) as Dictionary
	var identity_valid: bool = not expected.is_empty() \
		and profile.is_valid() \
		and profile.display_name == String(expected.get("display_name", "")) \
		and profile.scene != null \
		and profile.scene.resource_path == RUNTIME_SCENE_PATH
	_assert_result(
		"%s profile contract matches locked data / 配置契约匹配锁定数值" % profile.enemy_id,
		identity_valid,
		"scene=%s" % [profile.scene.resource_path if profile.scene != null else ""],
		"Locked task table is compared with the Resource fields and scene path.",
		"It does not declare or promote an art resource status."
	)
	var fields_valid: bool = int(expected.get("max_hp", -1)) == profile.get_effective_max_health() \
		and is_equal_approx(float(expected.get("move_speed_px_s", -1.0)), profile.get_effective_move_speed_px_s()) \
		and int(expected.get("kill_reward", -1)) == profile.kill_reward \
		and int(expected.get("base_damage", -1)) == profile.base_damage \
		and int(expected.get("engaged_attack_damage", -1)) == profile.get_effective_engaged_attack_damage() \
		and is_equal_approx(float(expected.get("engaged_attack_interval_s", -1.0)), profile.get_effective_engaged_attack_interval_s())
	_assert_result(
		"%s locked HP, movement, reward, base and ENGAGED fields match / 锁定字段匹配" % profile.enemy_id,
		fields_valid,
		"hp=%d speed=%.1f reward=%d base=%d engaged=%d/%.2fs" % [profile.get_effective_max_health(), profile.get_effective_move_speed_px_s(), profile.kill_reward, profile.base_damage, profile.get_effective_engaged_attack_damage(), profile.get_effective_engaged_attack_interval_s()],
		"Locked numeric table is an independent oracle; runtime state is checked below.",
		"It does not yet prove Demo wave integration."
	)
	var ordinary_visual_valid: bool = profile.visual_scale_multiplier <= 1.0 \
		and profile.visual_state == String(expected.get("visual_state", "")) \
		and (profile.visual_state != "non_final_graybox" or profile.visual_label.contains("NON-FINAL GRAYBOX"))
	_assert_result(
		"%s stays ordinary-size and labels graybox proxy when required / 普通体量与灰盒标识正确" % profile.enemy_id,
		ordinary_visual_valid,
		"scale_multiplier=%.2f visual_state=%s label=%s" % [profile.visual_scale_multiplier, profile.visual_state, profile.visual_label],
		"Temporary validation visual-source metadata and the required label are checked independently of art status.",
		"It does not approve new enemy art."
	)

	var actor: EnemyCh01BilirubinSlime = profile.scene.instantiate() as EnemyCh01BilirubinSlime
	var configured: bool = actor != null and actor.configure_profile(profile)
	if actor != null:
		add_child(actor)
	await get_tree().process_frame
	var injected: bool = actor != null \
		and actor.get_enemy_profile() == profile \
		and actor.get_hp() == profile.get_effective_max_health() \
		and actor.get_max_hp() == profile.get_effective_max_health() \
		and is_equal_approx(actor.get_move_speed_px_s(), profile.get_effective_move_speed_px_s()) \
		and actor.get_kill_reward() == profile.kill_reward \
		and actor.get_base_damage() == profile.base_damage \
		and actor.get_engaged_attack_damage() == profile.get_effective_engaged_attack_damage() \
		and is_equal_approx(actor.get_engaged_attack_interval_s(), profile.get_effective_engaged_attack_interval_s())
	_assert_result(
		"%s runtime instance receives Profile HP and exposed data fields / 运行实例注入HP与暴露数据字段" % profile.enemy_id,
		configured and injected,
		"configured=%s hp=%d max=%d speed=%.1f reward=%d base=%d engaged=%.2f" % [configured, actor.get_hp() if actor != null else -1, actor.get_max_hp() if actor != null else -1, actor.get_move_speed_px_s() if actor != null else -1.0, actor.get_kill_reward() if actor != null else -1, actor.get_base_damage() if actor != null else -1, actor.get_engaged_attack_interval_s() if actor != null else -1.0],
		"A scene instance exposes injected values; expected data came from the locked table.",
		"This Batch 1 check does not by itself prove formal ENGAGED timing or the later Demo integration."
	)
	var visual_label: Label = actor.get_node_or_null("NonFinalGrayboxLabel") as Label if actor != null else null
	var visual_runtime_valid: bool = actor != null and is_equal_approx(actor.scale.x, EnemyCh01BilirubinSlime.DISPLAY_SCALE.x * profile.visual_scale_multiplier) \
		and (profile.visual_state != "non_final_graybox" or visual_label != null and visual_label.visible and visual_label.text == profile.visual_label)
	_assert_result(
		"%s runtime visual remains ordinary and exposes required provenance / 运行视觉保持普通体量且来源可见" % profile.enemy_id,
		visual_runtime_valid,
		"scale=%s graybox_label=%s" % [actor.scale if actor != null else Vector2.ZERO, visual_label.text if visual_label != null else "none"],
		"Runtime node scale and graybox Label node are inspected after scene instantiation.",
		"It does not validate formal visual assets."
	)

	var hp_before: int = actor.get_hp() if actor != null else 0
	var armor_before: int = actor.get_current_armor() if actor != null else 0
	var partial_damage: int = maxi(hp_before - 1, 1)
	actor.take_damage(partial_damage)
	var expected_armor_after_partial: int = maxi(armor_before - partial_damage, 0)
	var expected_hp_after_partial: int = hp_before - maxi(partial_damage - armor_before, 0)
	var survived_partial_damage: bool = actor.get_hp() == expected_hp_after_partial and actor.get_current_armor() == expected_armor_after_partial and not actor.is_dead()
	actor.take_damage(actor.get_hp() + actor.get_current_armor())
	_assert_result(
		"%s damage resolves through armor before HP / 伤害先结算护甲再结算生命" % profile.enemy_id,
		survived_partial_damage and actor.get_hp() == 0 and actor.is_dead(),
		"hp=%d armor=%d partial=%d expected_hp=%d expected_armor=%d final_hp=%d final_armor=%d dead=%s" % [hp_before, armor_before, partial_damage, expected_hp_after_partial, expected_armor_after_partial, actor.get_hp(), actor.get_current_armor(), actor.is_dead()],
		"Actual take_damage state transition is observed on the instantiated actor with its profile-derived armor.",
		"It does not validate a full enemy death-removal pipeline."
	)
	actor.queue_free()
	await get_tree().process_frame


func _validate_no_defense_travel(profile: EnemyProfile) -> void:
	var manifest: Dictionary = R4_GEOMETRY.load_manifest()
	var path: Path2D = Path2D.new()
	path.curve = R4_GEOMETRY.build_curve(manifest)
	add_child(path)
	var follow: PathFollow2D = PathFollow2D.new()
	path.add_child(follow)
	var actor: EnemyCh01BilirubinSlime = profile.scene.instantiate() as EnemyCh01BilirubinSlime
	actor.configure_profile(profile)
	follow.add_child(actor)
	var expected_seconds: float = _route_length_px / profile.get_effective_move_speed_px_s()
	var measured_seconds: float = 0.0
	while follow.progress < _route_length_px:
		var delta: float = minf(STEP_SECONDS, (_route_length_px - follow.progress) / profile.get_effective_move_speed_px_s())
		follow.progress = minf(follow.progress + actor.get_move_speed_px_s() * delta, _route_length_px)
		measured_seconds += delta
	var error_seconds: float = absf(measured_seconds - expected_seconds)
	var valid: bool = is_equal_approx(follow.progress, _route_length_px) and error_seconds <= TRAVEL_TIME_TOLERANCE_SECONDS
	_metrics[profile.enemy_id] = {
		"route_length_px": _route_length_px,
		"speed_px_s": profile.get_effective_move_speed_px_s(),
		"expected_seconds": expected_seconds,
		"measured_seconds": measured_seconds,
		"error_seconds": error_seconds,
		"tolerance_seconds": TRAVEL_TIME_TOLERANCE_SECONDS,
	}
	_assert_result(
		"%s no-defense R4 travel time matches independent length/speed calculation / 无防守R4行进时间匹配独立计算" % profile.enemy_id,
		valid,
		"length=%.3f speed=%.1f expected=%.4fs measured=%.4fs error=%.5fs tolerance=%.5fs" % [_route_length_px, profile.get_effective_move_speed_px_s(), expected_seconds, measured_seconds, error_seconds, TRAVEL_TIME_TOLERANCE_SECONDS],
		"R4 Curve2D baked length divided by the locked speed is compared with actual PathFollow progress simulation.",
		"It does not prove live Demo spawning or five-wave pacing."
	)
	path.queue_free()


func _capture_profile_viewport(size: Vector2i, filename: String) -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var background: ColorRect = ColorRect.new()
	background.color = Color("172230")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(background)
	var stage: Node2D = Node2D.new()
	viewport.add_child(stage)
	var canvas: CanvasLayer = CanvasLayer.new()
	viewport.add_child(canvas)
	_add_label(canvas, "Enemy Profile Runtime Validation / 敌人配置运行验证\nNOT DEMO INTEGRATION / 未接Demo；NON-FINAL CONFIG / 非最终配置", Vector2(20.0, 16.0), Vector2(float(size.x) - 40.0, 52.0), 18, Color("fff0b4"), HORIZONTAL_ALIGNMENT_CENTER)
	var actor_row_y: float = float(size.y) * (0.57 if size.x >= 1200 else 0.50)
	var detail_offset_y: float = 145.0 if size.x >= 1200 else 95.0
	var travel_y: float = float(size.y) - (70.0 if size.x >= 1200 else 44.0)
	var positions: Array[Vector2] = [
		Vector2(float(size.x) * 0.19, actor_row_y),
		Vector2(float(size.x) * 0.50, actor_row_y),
		Vector2(float(size.x) * 0.81, actor_row_y),
	]
	var profiles: Array[EnemyProfile] = [SLIME_PROFILE, SWIFT_DROPLET_PROFILE, DENSE_CLUSTER_PROFILE]
	for index: int in range(profiles.size()):
		var profile: EnemyProfile = profiles[index]
		var actor: EnemyCh01BilirubinSlime = profile.scene.instantiate() as EnemyCh01BilirubinSlime
		actor.configure_profile(profile)
		actor.position = positions[index]
		stage.add_child(actor)
		var expected: Dictionary = EXPECTED.get(profile.enemy_id, {}) as Dictionary
		var label_text: String = "%s\nHP %d | %d px/s\nReward +%d | Base -%d\n%s" % [profile.display_name, profile.get_effective_max_health(), int(profile.get_effective_move_speed_px_s()), profile.kill_reward, profile.base_damage, profile.visual_label if not profile.visual_label.is_empty() else "EXISTING VISUAL PROXY / 既有视觉代理"]
		_add_label(canvas, label_text, positions[index] + Vector2(-145.0, detail_offset_y), Vector2(290.0, 112.0), 15 if size.x >= 1200 else 12, Color("eaf3ff"), HORIZONTAL_ALIGNMENT_CENTER)
		_add_label(canvas, "Profile: %s / 配置" % profile.enemy_id, positions[index] + Vector2(-145.0, -192.0), Vector2(290.0, 24.0), 13 if size.x >= 1200 else 10, Color("94d9cf"), HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(canvas, "R4 length %.1fpx | travel: Slime %.2fs, Droplet %.2fs, Cluster %.2fs\nR4长度 %.1f像素 | 无防守行进时间（独立计算与实测见日志）" % [_route_length_px, float((_metrics.get(&"bilirubin_slime", {}) as Dictionary).get("measured_seconds", 0.0)), float((_metrics.get(&"bilirubin_swift_droplet", {}) as Dictionary).get("measured_seconds", 0.0)), float((_metrics.get(&"bilirubin_dense_cluster", {}) as Dictionary).get("measured_seconds", 0.0)), _route_length_px], Vector2(20.0, travel_y), Vector2(float(size.x) - 40.0, 42.0), 15 if size.x >= 1200 else 11, Color("d1dced"), HORIZONTAL_ALIGNMENT_CENTER)
	var transform_before: Transform2D = viewport.canvas_transform
	await _wait_frames(8)
	var can_capture: bool = DisplayServer.get_name().to_lower() != "headless"
	var texture: ViewportTexture = viewport.get_texture() if can_capture else null
	var image: Image = texture.get_image() if texture != null else null
	var output_path: String = _output_dir.path_join(filename)
	var save_error: Error = image.save_png(output_path) if image != null and not image.is_empty() else ERR_CANT_CREATE
	var saved: Image = Image.load_from_file(output_path) if save_error == OK and FileAccess.file_exists(output_path) else null
	var capture_valid: bool = can_capture \
		and saved != null and not saved.is_empty() and saved.get_size() == size and save_error == OK \
		and viewport.canvas_transform == transform_before
	_assert_result(
		"Real Godot viewport saves %s / 真实Godot视口保存%s" % [filename, filename],
		capture_valid,
		"display=%s size=%s save=%s fixed_canvas=%s" % [DisplayServer.get_name(), saved.get_size() if saved != null else Vector2i.ZERO, error_string(save_error), viewport.canvas_transform == transform_before],
		"SubViewport texture is read after actual scene instances render; canvas transform is compared before and after.",
		"It does not prove final art or a formal Demo camera integration."
	)
	if capture_valid:
		_screenshot_records[filename] = {
			"path": output_path,
			"sha256": FileAccess.get_sha256(output_path),
			"size": [saved.get_width(), saved.get_height()],
			"source": "real_godot_subviewport",
			"canvas_transform": str(viewport.canvas_transform),
		}
	viewport.queue_free()
	await get_tree().process_frame


func _add_label(parent: CanvasLayer, text_value: String, position_value: Vector2, size_value: Vector2, font_size: int, color_value: Color, alignment: HorizontalAlignment) -> void:
	var label: Label = Label.new()
	label.text = text_value
	label.position = position_value
	label.size = size_value
	label.horizontal_alignment = alignment
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color_value)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)


func _validate_evidence_bundle() -> void:
	var valid: bool = _screenshot_records.size() == 2
	for filename: String in [OUTPUT_1536, OUTPUT_960]:
		var record: Dictionary = _screenshot_records.get(filename, {}) as Dictionary
		var path: String = _output_dir.path_join(filename)
		valid = valid and FileAccess.file_exists(path) and not String(record.get("sha256", "")).is_empty() and FileAccess.get_sha256(path) == String(record.get("sha256", ""))
	_assert_result(
		"Both real viewport screenshots exist with current-run hashes / 两张真实视口图存在且哈希属于本轮",
		valid,
		"generated=%d required=2" % _screenshot_records.size(),
		"Saved files and SHA-256 values are checked after capture.",
		"It does not substitute for a full Demo playtest."
	)


func _write_evidence_files() -> bool:
	var payload: Dictionary = {
		"task": "CH01-ENEMY-WAVE-DATA-01",
		"stage": "production_wip",
		"godot_version": Engine.get_version_info().get("string", "unknown"),
		"renderer": RenderingServer.get_current_rendering_method(),
		"display_server": DisplayServer.get_name(),
		"tests": _results.size(),
		"pass": _passed_count(),
		"fail": _results.size() - _passed_count(),
		"route_length_px": _route_length_px,
		"travel_metrics": _metrics,
		"screenshots": _screenshot_records,
		"results": _results,
		"authoritative_placement_mask": false,
		"limits": [
			"This validates isolated EnemyProfile injection and configuration only.",
			"This Batch 1 evidence does not by itself prove the later five-wave Demo integration.",
			"Formal ENGAGED damage cadence remains owned by EngagementCoordinator and is not migrated to EnemyProfile here.",
			"New droplet and dense-cluster visuals are explicitly non-final graybox validation presentation.",
		],
	}
	var json_ok: bool = _write_text_file(OUTPUT_JSON, JSON.stringify(payload, "\t"))
	var review: String = "# Ch01 Enemy Wave Data Batch 1 Validation\n\n"
	review += "- Stage: production_wip; no Demo wave replacement.\n"
	review += "- Runtime screenshots: real Godot Compatibility SubViewport output.\n"
	review += "- R4 no-defense travel basis: Curve2D baked length %.3fpx.\n\n" % _route_length_px
	for result: Dictionary in _results:
		review += "## %s\n\n" % String(result.get("target", ""))
		review += "- Result: %s\n" % ("PASS" if bool(result.get("passed", false)) else "FAIL")
		review += "- Independent basis: %s\n" % String(result.get("independent_basis", ""))
		review += "- Output evidence: %s\n" % String(result.get("evidence", ""))
		review += "- PASS proves: %s\n" % String(result.get("proves", ""))
		review += "- Does not prove: %s\n\n" % String(result.get("does_not_prove", ""))
	review += "## Scope limits / 范围限制\n\n"
	review += "- PASS proves only isolated profile/runtime configuration.\n"
	review += "- It does not prove five-wave composition, Demo integration, final art, final balance, or asset-status promotion.\n"
	review += "- Formal ENGAGED damage timing remains owned by EngagementCoordinator; this batch proves Profile fields/getters only.\n"
	var review_ok: bool = _write_text_file(OUTPUT_REVIEW, review)
	var log: String = "CH01-ENEMY-WAVE-DATA-01\n"
	for index: int in range(_results.size()):
		var result: Dictionary = _results[index]
		log += "%03d %s | %s | %s\n" % [index + 1, "PASS" if bool(result.get("passed", false)) else "FAIL", result.get("target", ""), result.get("evidence", "")]
	log += "SUMMARY tests=%d pass=%d fail=%d\n" % [_results.size(), _passed_count(), _results.size() - _passed_count()]
	var log_ok: bool = _write_text_file(OUTPUT_LOG, log)
	return json_ok and review_ok and log_ok


func _write_text_file(filename: String, content: String) -> bool:
	var path: String = _output_dir.path_join(filename)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Evidence write failed: %s" % path)
		return false
	file.store_string(content)
	var write_error: Error = file.get_error()
	file.close()
	return write_error == OK and FileAccess.file_exists(path) and not FileAccess.get_file_as_string(path).is_empty()


func _assert_result(target: String, passed: bool, evidence: String, independent_basis: String, does_not_prove: String) -> void:
	_results.append({
		"target": target,
		"passed": passed,
		"independent_basis": independent_basis,
		"evidence": evidence,
		"proves": target if passed else "No acceptance claim; this item failed.",
		"does_not_prove": does_not_prove,
	})
	print("%s %s | %s" % ["PASS" if passed else "FAIL", target, evidence])


func _all_passed() -> bool:
	return not _results.is_empty() and _passed_count() == _results.size()


func _passed_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("passed", false)):
			count += 1
	return count


func _wait_frames(frame_count: int) -> void:
	for frame_index: int in range(frame_count):
		await get_tree().process_frame


func _print_summary() -> void:
	print("CH01-ENEMY-WAVE-DATA-01 tests=%d pass=%d fail=%d" % [_results.size(), _passed_count(), _results.size() - _passed_count()])

