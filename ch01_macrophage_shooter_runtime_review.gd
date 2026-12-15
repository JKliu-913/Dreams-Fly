extends Node

const ACTOR_SCENE: PackedScene = preload("res://macrophage_shooter_runtime_actor.tscn")
const HERO_ATTACK: AttackProfile = preload("res://ch01_a6_hero_attack_profile.tres")
const ASSET_BASE: String = MacrophageShooterRuntimeActor.ASSET_BASE
const MANIFEST_PATH: String = MacrophageShooterRuntimeActor.MANIFEST_PATH
const OUTPUT_ARG: String = "--ch01-macrophage-shooter-output="
const DIRECTIONS: Array[StringName] = [&"north", &"south", &"east", &"west"]
const ACTIONS: Array[StringName] = [&"idle", &"attack", &"death"]
const FRAME_CANVAS: Vector2i = Vector2i(256, 256)
const FOOT_ANCHOR: Vector2 = Vector2(128.0, 232.0)
const COLOR_BG: Color = Color("#132028")
const COLOR_PANEL: Color = Color("#20333c")
const COLOR_ACCENT: Color = Color("#6ee7c4")
const COLOR_WARNING: Color = Color("#ffbe55")
const COLOR_ERROR: Color = Color("#ff6b6b")
const COLOR_TEXT: Color = Color("#f4fbff")
const COLOR_MUTED: Color = Color("#a9c1cb")

var _manifest: Dictionary = {}
var _output_dir: String = ""
var _tests: int = 0
var _passes: int = 0
var _failures: int = 0
var _results: Array[Dictionary] = []
var _screenshots: Array[String] = []
var _metrics: Dictionary = {}
var _observed_actor: MacrophageShooterRuntimeActor
var _body_events: Array[Dictionary] = []
var _projectile_events: Array[Dictionary] = []
var _fade_events: Array[Dictionary] = []
var _phase_started_usec: int = 0


func _ready() -> void:
	var exit_code: int = await _run_validation()
	get_tree().quit(exit_code)


func _run_validation() -> int:
	_output_dir = _parse_output_dir()
	if _output_dir.is_empty():
		printerr("ERROR: required argument missing: %s<directory>" % OUTPUT_ARG)
		return 2
	if DirAccess.make_dir_recursive_absolute(_output_dir) != OK:
		printerr("ERROR: cannot create output directory: %s" % _output_dir)
		return 3
	if not _load_manifest():
		printerr("ERROR: runtime manifest cannot be parsed: %s" % MANIFEST_PATH)
		return 4
	_validate_manifest_and_resources()
	await _validate_runtime_sequences()
	await _validate_concurrent_hit_vfx()
	await _capture_all_evidence()
	_write_json_log()
	_print_summary()
	return 0 if _failures == 0 else 1


func _load_manifest() -> bool:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if not parsed is Dictionary:
		return false
	_manifest = parsed as Dictionary
	return true


func _validate_manifest_and_resources() -> void:
	_assert_result("Manifest status remains production_wip", String(_manifest.get("asset_status", "")) == "production_wip")
	_assert_result("Manifest is explicitly non-final", bool(_manifest.get("not_final", false)) and not bool(_manifest.get("import_candidate", true)))
	_assert_result("Manifest forbids authoritative placement mask", not bool(_manifest.get("authoritative_placement_mask", true)))
	_assert_result("Body frame canvas is 256x256", _vector2i_from_array(_manifest.get("frame_canvas_px", [])) == FRAME_CANVAS)
	_assert_result("Foot anchor is [128,232]", _vector2_from_array(_manifest.get("foot_anchor_px", [])) == FOOT_ANCHOR)
	var validation: Dictionary = _manifest.get("validation", {}) as Dictionary
	_assert_result("Manifest records 36 body frames", int(validation.get("body_frame_count", -1)) == 36)
	_assert_result("Manifest records 27 authored frames", int(validation.get("authored_body_frame_count", -1)) == 27)
	_assert_result("Manifest records 9 derived west frames", int(validation.get("derived_west_body_frame_count", -1)) == 9)
	_assert_result("Hero body hit frame count is zero", int(validation.get("hit_body_frame_count", -1)) == 0)
	_assert_result("Independent hit VFX frame count is two", int(validation.get("hit_vfx_frame_count", -1)) == 2)
	_assert_result("Superseded old frame plan is absent from project runtime assets", not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(ASSET_BASE + "_superseded_old_frame_plan")))

	var referenced_body_count: int = 0
	var authored_count: int = 0
	var derived_count: int = 0
	var max_foot_deviation: float = 0.0
	for direction: StringName in DIRECTIONS:
		for action: StringName in ACTIONS:
			var frames: Array = _manifest_frames(direction, action)
			_assert_result("%s %s has exactly 3 frames" % [direction, action], frames.size() == 3)
			for raw_frame: Variant in frames:
				var frame: Dictionary = raw_frame as Dictionary
				referenced_body_count += 1
				if direction == &"west":
					derived_count += 1
				else:
					authored_count += 1
				var relative_path: String = String(frame.get("file", ""))
				var image: Image = _load_image(relative_path)
				var image_ok: bool = image != null
				_assert_result("Body frame exists: %s" % relative_path, image_ok)
				if not image_ok:
					continue
				_assert_result("Body frame size is 256x256: %s" % relative_path, image.get_size() == FRAME_CANVAS)
				_assert_result("Body frame decodes RGBA8: %s" % relative_path, image.get_format() == Image.FORMAT_RGBA8)
				var frame_foot: Vector2 = _vector2_from_array(frame.get("foot_anchor_px", []))
				max_foot_deviation = maxf(max_foot_deviation, frame_foot.distance_to(FOOT_ANCHOR))
				_assert_result("Body frame foot anchor is stable: %s" % relative_path, frame_foot == FOOT_ANCHOR)
	_assert_result("Referenced body frame count closes at 36", referenced_body_count == 36)
	_assert_result("Authored/derived frame split closes at 27/9", authored_count == 27 and derived_count == 9)
	_metrics["manifest_max_foot_anchor_deviation_px"] = max_foot_deviation

	var mirror_failures: Array[String] = []
	for action: StringName in ACTIONS:
		var east_frames: Array = _manifest_frames(&"east", action)
		var west_frames: Array = _manifest_frames(&"west", action)
		for index: int in range(mini(east_frames.size(), west_frames.size())):
			var east_image: Image = _load_image(String((east_frames[index] as Dictionary).get("file", "")))
			var west_image: Image = _load_image(String((west_frames[index] as Dictionary).get("file", "")))
			if east_image == null or west_image == null:
				mirror_failures.append("%s_f%02d_missing" % [action, index + 1])
				continue
			var mirrored: Image = east_image.duplicate()
			mirrored.flip_x()
			if mirrored.get_data() != west_image.get_data():
				mirror_failures.append("%s_f%02d" % [action, index + 1])
	_assert_result("East to west mirror pixel difference is zero", mirror_failures.is_empty(), str(mirror_failures))
	_metrics["east_west_mirror_failures"] = mirror_failures

	var projectile: Dictionary = _manifest.get("projectile", {}) as Dictionary
	var projectile_image: Image = _load_image(String(projectile.get("file", "")))
	_assert_result("Projectile PNG exists and decodes", projectile_image != null)
	if projectile_image != null:
		_assert_result("Projectile canvas is 64x64 RGBA", projectile_image.get_size() == Vector2i(64, 64) and projectile_image.get_format() == Image.FORMAT_RGBA8)
		var projectile_bounds: Rect2i = _alpha_bounds(projectile_image)
		_assert_result("Projectile visible body height is 24px", projectile_bounds.size.y == 24, str(projectile_bounds))
		_metrics["projectile_alpha_bounds_px"] = [projectile_bounds.position.x, projectile_bounds.position.y, projectile_bounds.end.x, projectile_bounds.end.y]

	var hit_data: Dictionary = _manifest.get("hit_vfx", {}) as Dictionary
	var hit_frames: Array = hit_data.get("frames", []) as Array
	_assert_result("Hit VFX has two independent PNG frames", hit_frames.size() == 2)
	var hit_alpha_bounds: Array[Array] = []
	for raw_hit: Variant in hit_frames:
		var hit_frame: Dictionary = raw_hit as Dictionary
		var hit_image: Image = _load_image(String(hit_frame.get("file", "")))
		_assert_result("Hit VFX frame is 128x128 RGBA: %s" % hit_frame.get("file", ""), hit_image != null and hit_image.get_size() == Vector2i(128, 128) and hit_image.get_format() == Image.FORMAT_RGBA8)
		var hit_bounds: Rect2i = _alpha_bounds(hit_image) if hit_image != null else Rect2i()
		_assert_result("Hit VFX frame has independently measured visible alpha: %s" % hit_frame.get("file", ""), hit_bounds.has_area(), str(hit_bounds))
		hit_alpha_bounds.append([hit_bounds.position.x, hit_bounds.position.y, hit_bounds.end.x, hit_bounds.end.y])
	_metrics["hit_vfx_alpha_bounds_px"] = hit_alpha_bounds

	var icon: Dictionary = _manifest.get("icon", {}) as Dictionary
	var icon_relative: String = String(icon.get("file", ""))
	var icon_hash: String = _sha256_for_res_file(icon_relative)
	_assert_result("Icon SHA-256 matches manifest", icon_hash == String(icon.get("sha256_output", "")), icon_hash)
	_assert_result("Icon manifest records unchanged pixels", bool(icon.get("pixel_unchanged", false)))
	_metrics["icon_sha256"] = icon_hash


func _validate_runtime_sequences() -> void:
	var actor: MacrophageShooterRuntimeActor = ACTOR_SCENE.instantiate() as MacrophageShooterRuntimeActor
	actor.name = "RuntimeSequenceSubject"
	add_child(actor)
	actor.set_projectile_profile(HERO_ATTACK.projectile_profile)
	actor.global_position = Vector2(640.0, 480.0)
	_observed_actor = actor
	actor.body_frame_changed.connect(_on_body_frame_changed)
	actor.projectile_spawned.connect(_on_projectile_spawned)
	actor.death_fade_changed.connect(_on_death_fade_changed)
	await get_tree().process_frame
	_assert_result("Runtime actor loads imported project textures", actor.is_ready_for_review())
	var max_runtime_foot_error: float = 0.0
	var attack_timing_errors: Array[float] = []
	var projectile_muzzle_errors: Array[float] = []
	var projectile_spawn_count: int = 0

	for direction: StringName in DIRECTIONS:
		actor.reset_runtime_state()
		actor.set_direction(direction)
		_body_events.clear()
		_phase_started_usec = Time.get_ticks_usec()
		actor.play_idle()
		await get_tree().create_timer(0.64).timeout
		var idle_events: Array[Dictionary] = _events_for_action(&"idle", direction)
		var idle_indices: Array[int] = _frame_indices(idle_events)
		_assert_result("%s idle plays 3-frame loop" % direction, idle_indices.size() >= 4 and idle_indices.slice(0, 4) == [1, 2, 3, 1], str(idle_indices))
		max_runtime_foot_error = maxf(max_runtime_foot_error, _max_foot_error(idle_events))

		actor.reset_runtime_state()
		actor.set_direction(direction)
		_body_events.clear()
		_projectile_events.clear()
		_phase_started_usec = Time.get_ticks_usec()
		actor.play_attack()
		await get_tree().create_timer(0.35).timeout
		var attack_events: Array[Dictionary] = _events_for_action(&"attack", direction)
		var attack_indices: Array[int] = _frame_indices(attack_events)
		_assert_result("%s attack plays F01/F02/F03" % direction, attack_indices == [1, 2, 3], str(attack_indices))
		var expected_attack_times: Array[float] = [0.0, 130.0, 200.0]
		for event_index: int in range(mini(attack_events.size(), expected_attack_times.size())):
			attack_timing_errors.append(absf(float(attack_events[event_index].get("elapsed_ms", 0.0)) - expected_attack_times[event_index]))
		var direction_projectiles: Array[Dictionary] = _projectiles_for_direction(direction)
		projectile_spawn_count += direction_projectiles.size()
		_assert_result("%s attack spawns one projectile on F02" % direction, direction_projectiles.size() == 1 and int(direction_projectiles[0].get("frame_index", 0)) == 2)
		if not direction_projectiles.is_empty():
			var event: Dictionary = direction_projectiles[0]
			var expected_muzzle: Vector2 = _independent_anchor_world(actor, direction, &"attack", 2, "muzzle_anchor_px")
			var muzzle_error: float = expected_muzzle.distance_to(event.get("muzzle_world", Vector2.INF) as Vector2)
			projectile_muzzle_errors.append(muzzle_error)
			_assert_result("%s projectile muzzle transform error <= 0.01px" % direction, muzzle_error <= 0.01, "%.4fpx" % muzzle_error)
			var expected_vector: Vector2 = _direction_vector(direction)
			var observed_vector: Vector2 = event.get("direction_vector", Vector2.ZERO) as Vector2
			_assert_result("%s projectile travels in D4 direction" % direction, observed_vector.is_equal_approx(expected_vector), str(observed_vector))
		max_runtime_foot_error = maxf(max_runtime_foot_error, _max_foot_error(attack_events))

		actor.reset_runtime_state()
		actor.set_direction(direction)
		_body_events.clear()
		_fade_events.clear()
		_phase_started_usec = Time.get_ticks_usec()
		actor.play_death()
		var death_hit_rejected: bool = actor.spawn_self_hit_feedback(&"during_death") == null
		await get_tree().create_timer(1.05).timeout
		var death_events: Array[Dictionary] = _events_for_action(&"death", direction)
		_assert_result("%s death plays standing/forward/prone F01/F02/F03" % direction, _frame_indices(death_events) == [1, 2, 3], str(_frame_indices(death_events)))
		_assert_result("%s death rejects hit VFX playback" % direction, death_hit_rejected)
		var fade_started_after_hold: bool = _fade_started_after_f03_hold(death_events, _fade_events)
		_assert_result("%s death holds F03 before visual fade" % direction, fade_started_after_hold)
		_assert_result("%s death fade reaches hidden visual" % direction, not actor.get_body_sprite().visible and actor.get_body_sprite().modulate.a <= 0.001)
		max_runtime_foot_error = maxf(max_runtime_foot_error, _max_foot_error(death_events))

	var max_attack_timing_error: float = _max_float(attack_timing_errors)
	var max_muzzle_error: float = _max_float(projectile_muzzle_errors)
	_assert_result("Attack 130/70/120ms timing error stays within 35ms", max_attack_timing_error <= 35.0, "%.3fms" % max_attack_timing_error)
	_assert_result("D4 projectile spawn count closes at four", projectile_spawn_count == 4, str(projectile_spawn_count))
	_assert_result("D4 maximum muzzle anchor error stays <= 0.01px", max_muzzle_error <= 0.01, "%.4fpx" % max_muzzle_error)
	_assert_result("Direction/action switching preserves foot world position", max_runtime_foot_error <= 0.01, "%.4fpx" % max_runtime_foot_error)
	_metrics["runtime_max_foot_anchor_error_px"] = max_runtime_foot_error
	_metrics["attack_max_timing_error_ms"] = max_attack_timing_error
	_metrics["projectile_spawn_count_d4"] = projectile_spawn_count
	_metrics["projectile_max_muzzle_error_px"] = max_muzzle_error
	actor.queue_free()
	_observed_actor = null
	await get_tree().process_frame


func _validate_concurrent_hit_vfx() -> void:
	var actor: MacrophageShooterRuntimeActor = ACTOR_SCENE.instantiate() as MacrophageShooterRuntimeActor
	actor.name = "ConcurrentHitSubject"
	add_child(actor)
	actor.set_projectile_profile(HERO_ATTACK.projectile_profile)
	actor.global_position = Vector2(800.0, 500.0)
	await get_tree().process_frame
	actor.set_direction(&"east")
	actor.play_attack()
	await get_tree().create_timer(0.02).timeout
	var action_before: StringName = actor.get_current_action()
	var frame_before: int = actor.get_current_frame_index()
	var spawned: Array[MacrophageShooterHitVfx] = [
		actor.spawn_self_hit_feedback(&"source_a"),
		actor.spawn_self_hit_feedback(&"source_b"),
		actor.spawn_self_hit_feedback(&"source_c"),
	]
	var all_spawned: bool = true
	for instance: MacrophageShooterHitVfx in spawned:
		all_spawned = all_spawned and instance != null
	_assert_result("Three concurrent hit VFX instances spawn independently", all_spawned and actor.get_active_hit_vfx_count() == 3)
	await get_tree().create_timer(0.08).timeout
	var body_not_restarted: bool = actor.get_current_action() == action_before and actor.get_current_frame_index() >= frame_before
	_assert_result("Concurrent hit VFX does not restart or interrupt body attack", body_not_restarted, "%s F%d" % [actor.get_current_action(), actor.get_current_frame_index()])
	await get_tree().create_timer(0.10).timeout
	await get_tree().process_frame
	_assert_result("Hit VFX instances self-release with zero residual nodes", actor.get_active_hit_vfx_count() == 0, str(actor.get_active_hit_vfx_count()))
	_metrics["hit_vfx_peak_concurrency"] = 3
	_metrics["hit_vfx_residual_nodes"] = actor.get_active_hit_vfx_count()
	_metrics["hit_vfx_density_risk"] = "Three same-anchor effects visibly stack; report only, no throttling rule added."
	actor.queue_free()
	await get_tree().process_frame


func _capture_all_evidence() -> void:
	var captures: Array[Dictionary] = [
		{"mode": &"d4_overview", "size": Vector2i(1920, 1080), "file": "ch01_macrophage_shooter_d4_overview_1920x1080.png"},
		{"mode": &"combat_scale", "size": Vector2i(1536, 864), "file": "ch01_macrophage_shooter_combat_scale_1536x864.png"},
		{"mode": &"readability", "size": Vector2i(960, 540), "file": "ch01_macrophage_shooter_readability_960x540.png"},
		{"mode": &"idle_sequence", "size": Vector2i(1920, 1080), "file": "ch01_macrophage_shooter_idle_foot_sequence_1920x1080.png"},
		{"mode": &"attack_sequence", "size": Vector2i(1920, 1080), "file": "ch01_macrophage_shooter_attack_projectile_sequence_1920x1080.png"},
		{"mode": &"hit_concurrency", "size": Vector2i(1920, 1080), "file": "ch01_macrophage_shooter_hit_vfx_concurrency_1920x1080.png"},
		{"mode": &"death_sequence", "size": Vector2i(1920, 1080), "file": "ch01_macrophage_shooter_death_sequence_1920x1080.png"},
		{"mode": &"death_fade", "size": Vector2i(1920, 1080), "file": "ch01_macrophage_shooter_death_fade_1920x1080.png"},
		{"mode": &"contact_sheet", "size": Vector2i(1920, 1080), "file": "ch01_macrophage_shooter_runtime_contact_sheet_1920x1080.png"},
	]
	for capture: Dictionary in captures:
		var ok: bool = await _capture_runtime_viewport(capture.get("size", Vector2i.ZERO) as Vector2i, StringName(capture.get("mode", "")), String(capture.get("file", "")))
		_assert_result("Real Godot viewport saves %s" % capture.get("file", ""), ok)


func _capture_runtime_viewport(size: Vector2i, mode: StringName, filename: String) -> bool:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "RuntimeEvidenceViewport"
	viewport.size = size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.disable_3d = true
	add_child(viewport)
	var stage: Node2D = Node2D.new()
	stage.name = "EvidenceStage"
	stage.scale = Vector2(float(size.x) / 1920.0, float(size.y) / 1080.0)
	viewport.add_child(stage)
	_build_background(stage)
	await _build_capture_mode(stage, mode)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var output_path: String = _output_dir.path_join(filename)
	var save_error: Error = image.save_png(output_path)
	var dimensions_ok: bool = image.get_size() == size
	if save_error == OK and dimensions_ok:
		_screenshots.append(output_path)
	viewport.queue_free()
	await get_tree().process_frame
	return save_error == OK and dimensions_ok and FileAccess.file_exists(output_path)


func _build_capture_mode(stage: Node2D, mode: StringName) -> void:
	match mode:
		&"d4_overview":
			_build_d4_overview(stage)
		&"combat_scale":
			await _build_combat_scale(stage)
		&"readability":
			await _build_readability(stage)
		&"idle_sequence":
			_build_idle_sequence(stage)
		&"attack_sequence":
			await _build_attack_sequence(stage)
		&"hit_concurrency":
			await _build_hit_concurrency(stage)
		&"death_sequence":
			_build_death_sequence(stage)
		&"death_fade":
			_build_death_fade(stage)
		&"contact_sheet":
			_build_contact_sheet(stage)


func _build_background(stage: Node2D) -> void:
	var background: ColorRect = ColorRect.new()
	background.color = COLOR_BG
	background.position = Vector2.ZERO
	background.size = Vector2(1920.0, 1080.0)
	stage.add_child(background)


func _build_d4_overview(stage: Node2D) -> void:
	_add_title(stage, "D4 ACTION OVERVIEW / 四方向动作总览", "NON-FINAL RUNTIME REVIEW / 非最终运行验证")
	var row_actions: Array[StringName] = [&"idle", &"attack", &"death"]
	var row_frames: Array[int] = [2, 2, 3]
	for column: int in range(DIRECTIONS.size()):
		var direction: StringName = DIRECTIONS[column]
		_add_label(stage, "%s / %s" % [String(direction).to_upper(), _direction_zh(direction)], Vector2(175.0 + column * 440.0, 170.0), 28, COLOR_ACCENT)
		for row: int in range(row_actions.size()):
			var position: Vector2 = Vector2(310.0 + column * 440.0, 400.0 + row * 280.0)
			_add_panel(stage, Rect2(position.x - 150.0, position.y - 210.0, 300.0, 245.0))
			var actor: MacrophageShooterRuntimeActor = _add_pose_actor(stage, position, row_actions[row], direction, row_frames[row])
			_add_foot_marker(stage, actor.position)
			_add_label(stage, "%s / %s F%02d" % [String(row_actions[row]).to_upper(), _action_zh(row_actions[row]), row_frames[row]], position + Vector2(-120.0, 16.0), 20, COLOR_TEXT)


func _build_combat_scale(stage: Node2D) -> void:
	_add_title(stage, "1536 COMBAT SCALE / 1536战斗比例", "Original body 102.4px + labeled inset / 原比例主体与标注插图")
	_add_panel(stage, Rect2(1030.0, 205.0, 650.0, 620.0))
	var actor: MacrophageShooterRuntimeActor = _add_pose_actor(stage, Vector2(610.0, 700.0), &"idle", &"east", 1)
	var inset_actor: MacrophageShooterRuntimeActor = _add_pose_actor(stage, Vector2(1360.0, 735.0), &"idle", &"east", 1)
	inset_actor.scale = Vector2.ONE * 2.5
	for runtime_actor: MacrophageShooterRuntimeActor in [actor, inset_actor]:
		runtime_actor.reset_runtime_state()
		runtime_actor.set_direction(&"east")
		runtime_actor.play_attack()
	await get_tree().create_timer(0.145).timeout
	var original_hits: Array[MacrophageShooterHitVfx] = _spawn_three_hit_vfx(actor, "combat_original")
	var inset_hits: Array[MacrophageShooterHitVfx] = _spawn_three_hit_vfx(inset_actor, "combat_inset")
	_add_foot_marker(stage, actor.position)
	_add_foot_marker(stage, inset_actor.position)
	_add_hit_instance_outlines(stage, stage.to_local(_independent_anchor_world(inset_actor, &"east", &"attack", 2, "hit_anchor_px")), 2.5)
	_add_label(stage, "ORIGINAL SCALE / 原比例", Vector2(450.0, 790.0), 24, COLOR_TEXT)
	_add_label(stage, "2.5x EVIDENCE INSET / 2.5倍证据插图", Vector2(1130.0, 255.0), 24, COLOR_WARNING)
	_add_label(stage, "F02 projectile + actual hit VFX / F02投射物与实际受击特效", Vector2(1080.0, 810.0), 21, COLOR_ACCENT)
	_add_label(stage, "Gameplay damage/range unchanged / 不改变伤害与射程", Vector2(610.0, 930.0), 22, COLOR_MUTED)
	var combat_evidence_ok: bool = _projectile_visual_is_present(actor) and _hit_instances_visible_and_coincident(original_hits) and _hit_instances_visible_and_coincident(inset_hits)
	_assert_result("1536 evidence captures original-scale projectile and three visible same-anchor hit instances", combat_evidence_ok)
	_metrics["combat_evidence_original_hit_instances"] = actor.get_active_hit_vfx_count()
	_metrics["combat_evidence_inset_hit_instances"] = inset_actor.get_active_hit_vfx_count()


func _build_readability(stage: Node2D) -> void:
	_add_title(stage, "960 READABILITY / 960可读性", "Original body 64px; inset is evidence only / 原比例64px，插图仅作证据")
	var d4_actors: Array[MacrophageShooterRuntimeActor] = []
	for index: int in range(DIRECTIONS.size()):
		var direction: StringName = DIRECTIONS[index]
		var actor: MacrophageShooterRuntimeActor = _add_pose_actor(stage, Vector2(260.0 + index * 360.0, 390.0), &"idle", direction, 2)
		d4_actors.append(actor)
		_add_foot_marker(stage, actor.position)
		_add_label(stage, "%s / %s" % [String(direction).to_upper(), _direction_zh(direction)], actor.position + Vector2(-80.0, 22.0), 20, COLOR_TEXT)
	var attack_actor: MacrophageShooterRuntimeActor = _add_pose_actor(stage, Vector2(320.0, 850.0), &"idle", &"east", 1)
	var death_actor: MacrophageShooterRuntimeActor = _add_pose_actor(stage, Vector2(760.0, 850.0), &"death", &"south", 3)
	var hit_actor: MacrophageShooterRuntimeActor = _add_pose_actor(stage, Vector2(1190.0, 850.0), &"idle", &"east", 1)
	var hit_inset: MacrophageShooterRuntimeActor = _add_pose_actor(stage, Vector2(1660.0, 940.0), &"idle", &"east", 1)
	hit_inset.scale = Vector2.ONE * 2.0
	for runtime_actor: MacrophageShooterRuntimeActor in [attack_actor, hit_actor, hit_inset]:
		runtime_actor.reset_runtime_state()
		runtime_actor.set_direction(&"east")
		runtime_actor.play_attack()
	await get_tree().create_timer(0.145).timeout
	var original_hits: Array[MacrophageShooterHitVfx] = _spawn_three_hit_vfx(hit_actor, "readability_original")
	var inset_hits: Array[MacrophageShooterHitVfx] = _spawn_three_hit_vfx(hit_inset, "readability_inset")
	for actor: MacrophageShooterRuntimeActor in [attack_actor, death_actor, hit_actor, hit_inset]:
		_add_foot_marker(stage, actor.position)
	_add_hit_instance_outlines(stage, stage.to_local(_independent_anchor_world(hit_inset, &"east", &"attack", 2, "hit_anchor_px")), 2.0)
	_add_label(stage, "D4 ORIGINAL SCALE / 四方向原比例", Vector2(600.0, 180.0), 23, COLOR_ACCENT)
	_add_label(stage, "ATTACK F02 + 24px PROJECTILE / 攻击F02与24px投射物", Vector2(110.0, 940.0), 18, COLOR_WARNING)
	_add_label(stage, "DEATH F03 / 死亡F03", Vector2(650.0, 940.0), 18, COLOR_TEXT)
	_add_label(stage, "HIT VFX ORIGINAL / 受击特效原比例", Vector2(1040.0, 940.0), 18, COLOR_ERROR)
	_add_label(stage, "2x INSET / 2倍插图", Vector2(1540.0, 1020.0), 18, COLOR_WARNING)
	var readability_ok: bool = d4_actors.size() == 4 and attack_actor.get_current_action() == &"attack" and attack_actor.get_current_frame_index() == 2 and _projectile_visual_is_present(attack_actor) and death_actor.get_current_action() == &"death" and death_actor.get_current_frame_index() == 3 and _hit_instances_visible_and_coincident(original_hits) and _hit_instances_visible_and_coincident(inset_hits)
	_assert_result("960 evidence contains D4, attack F02 projectile, death F03, and visible hit VFX at original scale plus labeled inset", readability_ok)
	_metrics["readability_evidence_original_hit_instances"] = hit_actor.get_active_hit_vfx_count()


func _build_idle_sequence(stage: Node2D) -> void:
	_add_title(stage, "IDLE 3-FRAME FOOT ANCHOR / 待机三帧脚底锚点", "200 / 200 / 200ms test loop / 测试循环")
	_add_horizontal_line(stage, 760.0, 310.0, 1610.0, COLOR_WARNING, 3.0)
	for index: int in range(3):
		var position: Vector2 = Vector2(500.0 + index * 470.0, 760.0)
		var actor: MacrophageShooterRuntimeActor = _add_pose_actor(stage, position, &"idle", &"south", index + 1)
		_add_foot_marker(stage, actor.position)
		_add_label(stage, "F%02d  foot=[128,232] / 脚底锚点" % (index + 1), position + Vector2(-145.0, 34.0), 22, COLOR_TEXT)
	_add_label(stage, "World anchor deviation <= 0.01px / 世界锚点偏差", Vector2(610.0, 920.0), 24, COLOR_ACCENT)


func _build_attack_sequence(stage: Node2D) -> void:
	_add_title(stage, "ATTACK + PROJECTILE / 攻击与投射物", "130 / 70 / 120ms, spawn on F02 / 第2帧发射")
	var first: MacrophageShooterRuntimeActor = _add_pose_actor(stage, Vector2(470.0, 720.0), &"attack", &"east", 1)
	var middle: MacrophageShooterRuntimeActor = _add_pose_actor(stage, Vector2(960.0, 720.0), &"idle", &"east", 1)
	var last: MacrophageShooterRuntimeActor = _add_pose_actor(stage, Vector2(1450.0, 720.0), &"attack", &"east", 3)
	middle.reset_runtime_state()
	middle.set_direction(&"east")
	middle.play_attack()
	await get_tree().create_timer(0.145).timeout
	for actor: MacrophageShooterRuntimeActor in [first, middle, last]:
		_add_foot_marker(stage, actor.position)
	_add_label(stage, "F01 AIM / 举枪", Vector2(365.0, 780.0), 24, COLOR_TEXT)
	_add_label(stage, "F02 RECOIL + SPAWN / 后坐与发射", Vector2(790.0, 780.0), 24, COLOR_WARNING)
	_add_label(stage, "F03 RECOVER / 恢复", Vector2(1340.0, 780.0), 24, COLOR_TEXT)
	_add_label(stage, "Projectile visible body 24px / 投射物可见主体24px", Vector2(720.0, 900.0), 24, COLOR_ACCENT)


func _build_hit_concurrency(stage: Node2D) -> void:
	_add_title(stage, "3-SOURCE HIT VFX CONCURRENCY / 三来源并发受击特效", "Body attack is not restarted / 身体攻击不中断")
	_add_panel(stage, Rect2(1050.0, 190.0, 680.0, 650.0))
	var actor: MacrophageShooterRuntimeActor = _add_pose_actor(stage, Vector2(570.0, 700.0), &"idle", &"east", 1)
	var inset_actor: MacrophageShooterRuntimeActor = _add_pose_actor(stage, Vector2(1390.0, 760.0), &"idle", &"east", 1)
	inset_actor.scale = Vector2.ONE * 3.0
	for runtime_actor: MacrophageShooterRuntimeActor in [actor, inset_actor]:
		runtime_actor.reset_runtime_state()
		runtime_actor.set_direction(&"east")
		runtime_actor.play_attack()
	await get_tree().create_timer(0.145).timeout
	var original_hits: Array[MacrophageShooterHitVfx] = _spawn_three_hit_vfx(actor, "original")
	var inset_hits: Array[MacrophageShooterHitVfx] = _spawn_three_hit_vfx(inset_actor, "inset")
	_add_foot_marker(stage, actor.position)
	_add_foot_marker(stage, inset_actor.position)
	var hit_anchor: Vector2 = stage.to_local(_independent_anchor_world(actor, &"east", &"attack", 2, "hit_anchor_px"))
	var source_positions: Array[Vector2] = [Vector2(220.0, 360.0), Vector2(570.0, 250.0), Vector2(900.0, 360.0)]
	for index: int in range(source_positions.size()):
		_add_line(stage, source_positions[index], hit_anchor, [Color("#ff6b6b"), Color("#ffbe55"), Color("#75d6ff")][index], 4.0)
		_add_label(stage, "SOURCE %d / 来源%d" % [index + 1, index + 1], source_positions[index] - Vector2(90.0, 35.0), 22, COLOR_TEXT)
	var inset_anchor: Vector2 = stage.to_local(_independent_anchor_world(inset_actor, &"east", &"attack", 2, "hit_anchor_px"))
	_add_hit_instance_outlines(stage, inset_anchor, 3.0)
	_add_label(stage, "ORIGINAL 1x / 原比例", Vector2(430.0, 790.0), 24, COLOR_TEXT)
	_add_label(stage, "3x EVIDENCE INSET / 3倍证据插图", Vector2(1170.0, 235.0), 24, COLOR_WARNING)
	_add_label(stage, "OUTLINES = 3 INSTANCES / 轮廓=3个实例", Vector2(1180.0, 825.0), 18, COLOR_MUTED)
	_add_label(stage, "Effect pixels overlap / 特效像素重合", Vector2(1215.0, 858.0), 18, COLOR_MUTED)
	_add_label(stage, "active=3, body uninterrupted, residual=0 / 并发3、身体不中断、残留0", Vector2(580.0, 915.0), 24, COLOR_ACCENT)
	_add_label(stage, "Overlap density risk only / 仅报告重合密度风险", Vector2(720.0, 965.0), 22, COLOR_WARNING)
	var capture_ok: bool = _hit_instances_visible_and_coincident(original_hits) and _hit_instances_visible_and_coincident(inset_hits)
	_assert_result("Concurrency evidence captures three visible same-anchor instances at original scale and labeled inset", capture_ok)
	_metrics["concurrency_evidence_original_active"] = actor.get_active_hit_vfx_count()
	_metrics["concurrency_evidence_inset_active"] = inset_actor.get_active_hit_vfx_count()


func _build_death_sequence(stage: Node2D) -> void:
	_add_title(stage, "DEATH F01/F02/F03 / 死亡三帧", "standing → forward → prone / 站立→前倾→倒地")
	_add_horizontal_line(stage, 780.0, 290.0, 1630.0, COLOR_WARNING, 3.0)
	for index: int in range(3):
		var position: Vector2 = Vector2(500.0 + index * 470.0, 780.0)
		var actor: MacrophageShooterRuntimeActor = _add_pose_actor(stage, position, &"death", &"south", index + 1)
		_add_foot_marker(stage, actor.position)
		_add_label(stage, "F%02d / %s" % [index + 1, ["站立", "前倾", "倒地"][index]], position + Vector2(-90.0, 35.0), 24, COLOR_TEXT)
	_add_label(stage, "F03 is fade source frame / F03为渐隐源帧", Vector2(700.0, 930.0), 24, COLOR_ACCENT)


func _build_death_fade(stage: Node2D) -> void:
	_add_title(stage, "DEATH VISUAL FADE / 死亡视觉渐隐", "Visual node only; no extra art frames / 仅视觉节点，无额外美术帧")
	var alphas: Array[float] = [1.0, 0.7, 0.4, 0.0]
	for index: int in range(alphas.size()):
		var position: Vector2 = Vector2(340.0 + index * 420.0, 700.0)
		var actor: MacrophageShooterRuntimeActor = _add_pose_actor(stage, position, &"death", &"east", 3, alphas[index])
		_add_foot_marker(stage, actor.position)
		_add_label(stage, "%d%% / 透明度%d%%" % [roundi(alphas[index] * 100.0), roundi(alphas[index] * 100.0)], position + Vector2(-110.0, 45.0), 24, COLOR_TEXT)
	_add_label(stage, "Fade completes hidden / 渐隐完成后隐藏", Vector2(720.0, 910.0), 24, COLOR_ACCENT)


func _build_contact_sheet(stage: Node2D) -> void:
	_add_title(stage, "MACROPHAGE SHOOTER R1 RUNTIME CONTACT / 巨噬细胞射手R1运行汇总", "production_wip · NOT DEMO INTEGRATION / 未接Demo")
	for index: int in range(DIRECTIONS.size()):
		var position: Vector2 = Vector2(270.0 + index * 390.0, 410.0)
		var actor: MacrophageShooterRuntimeActor = _add_pose_actor(stage, position, &"idle", DIRECTIONS[index], 2)
		_add_foot_marker(stage, actor.position)
		_add_label(stage, "%s / %s" % [String(DIRECTIONS[index]).to_upper(), _direction_zh(DIRECTIONS[index])], position + Vector2(-80.0, 25.0), 20, COLOR_TEXT)
	for index: int in range(3):
		var position: Vector2 = Vector2(430.0 + index * 420.0, 820.0)
		var actor: MacrophageShooterRuntimeActor = _add_pose_actor(stage, position, [&"attack", &"attack", &"death"][index], &"east", [1, 2, 3][index])
		_add_foot_marker(stage, actor.position)
	_add_label(stage, "IDLE D4 / 待机四方向", Vector2(760.0, 185.0), 26, COLOR_ACCENT)
	_add_label(stage, "ATTACK F01/F02 + DEATH F03 / 攻击与死亡关键帧", Vector2(580.0, 950.0), 24, COLOR_ACCENT)
	var icon_texture: Texture2D = load(ASSET_BASE + String((_manifest.get("icon", {}) as Dictionary).get("file", ""))) as Texture2D
	if icon_texture != null:
		var icon_sprite: Sprite2D = Sprite2D.new()
		icon_sprite.texture = icon_texture
		icon_sprite.position = Vector2(1730.0, 250.0)
		icon_sprite.scale = Vector2.ONE * 0.42
		stage.add_child(icon_sprite)


func _spawn_three_hit_vfx(actor: MacrophageShooterRuntimeActor, prefix: String) -> Array[MacrophageShooterHitVfx]:
	var instances: Array[MacrophageShooterHitVfx] = []
	for index: int in range(3):
		var instance: MacrophageShooterHitVfx = actor.spawn_self_hit_feedback(StringName("%s_%d" % [prefix, index + 1]))
		if instance != null:
			instances.append(instance)
	return instances


func _hit_instances_visible_and_coincident(instances: Array[MacrophageShooterHitVfx]) -> bool:
	if instances.size() != 3:
		return false
	var expected_anchor: Vector2 = instances[0].global_position
	for instance: MacrophageShooterHitVfx in instances:
		if instance == null or not is_instance_valid(instance) or not instance.visible:
			return false
		if instance.global_position.distance_to(expected_anchor) > 0.01:
			return false
		var visual: Sprite2D = instance.get_node_or_null("HitVfxVisual") as Sprite2D
		if visual == null or not visual.visible or visual.texture == null:
			return false
	return true


func _projectile_visual_is_present(actor: MacrophageShooterRuntimeActor) -> bool:
	var layer: Node = actor.get_node_or_null("ProjectileLayer")
	if layer == null or layer.get_child_count() != 1:
		return false
	var projectile: Node = layer.get_child(0)
	var visual: Sprite2D = projectile.get_node_or_null("ProjectileVisual") as Sprite2D
	return visual != null and visual.visible and visual.texture != null


func _add_hit_instance_outlines(parent: Node2D, center: Vector2, scale_factor: float) -> void:
	var colors: Array[Color] = [Color("#ff6b6b"), Color("#ffbe55"), Color("#75d6ff")]
	for index: int in range(3):
		var radius: float = (34.0 + float(index) * 8.0) * scale_factor
		var points: PackedVector2Array = PackedVector2Array()
		for point_index: int in range(33):
			var angle: float = TAU * float(point_index) / 32.0
			points.append(center + Vector2(cos(angle), sin(angle)) * radius)
		var outline: Line2D = Line2D.new()
		outline.points = points
		outline.default_color = colors[index]
		outline.width = 2.0
		outline.z_index = 30
		parent.add_child(outline)


func _add_pose_actor(
	parent: Node,
	position: Vector2,
	action: StringName,
	direction: StringName,
	frame_number: int,
	alpha: float = 1.0
) -> MacrophageShooterRuntimeActor:
	var actor: MacrophageShooterRuntimeActor = ACTOR_SCENE.instantiate() as MacrophageShooterRuntimeActor
	actor.name = "PoseActor_%d" % parent.get_child_count()
	parent.add_child(actor)
	actor.set_projectile_profile(HERO_ATTACK.projectile_profile)
	actor.position = position
	actor.show_review_frame(action, direction, frame_number, alpha)
	return actor


func _add_title(parent: Node, title: String, subtitle: String) -> void:
	_add_label(parent, title, Vector2(70.0, 48.0), 38, COLOR_TEXT)
	_add_label(parent, subtitle, Vector2(72.0, 102.0), 23, COLOR_MUTED)
	_add_label(parent, "REAL GODOT VIEWPORT / 真实Godot视口", Vector2(1440.0, 58.0), 22, COLOR_ACCENT)


func _add_label(parent: Node, text: String, position: Vector2, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.position = position
	label.size = Vector2(760.0, 52.0)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _add_panel(parent: Node, rect: Rect2) -> void:
	var panel: ColorRect = ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.color = COLOR_PANEL
	parent.add_child(panel)


func _add_foot_marker(parent: Node, position: Vector2) -> void:
	_add_line(parent, position + Vector2(-14.0, 0.0), position + Vector2(14.0, 0.0), COLOR_WARNING, 3.0)
	_add_line(parent, position + Vector2(0.0, -14.0), position + Vector2(0.0, 14.0), COLOR_WARNING, 3.0)


func _add_horizontal_line(parent: Node, y: float, start_x: float, end_x: float, color: Color, width: float) -> void:
	_add_line(parent, Vector2(start_x, y), Vector2(end_x, y), color, width)


func _add_line(parent: Node, from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var line: Line2D = Line2D.new()
	line.points = PackedVector2Array([from, to])
	line.default_color = color
	line.width = width
	parent.add_child(line)


func _manifest_frames(direction: StringName, action: StringName) -> Array:
	var all_frames: Dictionary = _manifest.get("frames", {}) as Dictionary
	var direction_frames: Dictionary = all_frames.get(String(direction), {}) as Dictionary
	return direction_frames.get(String(action), []) as Array


func _load_image(relative_path: String) -> Image:
	if relative_path.is_empty():
		return null
	var image: Image = Image.new()
	var error: Error = image.load(ProjectSettings.globalize_path(ASSET_BASE + relative_path))
	return image if error == OK else null


func _alpha_bounds(image: Image) -> Rect2i:
	var min_x: int = image.get_width()
	var min_y: int = image.get_height()
	var max_x: int = -1
	var max_y: int = -1
	for y: int in range(image.get_height()):
		for x: int in range(image.get_width()):
			if image.get_pixel(x, y).a <= 0.0:
				continue
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	if max_x < min_x or max_y < min_y:
		return Rect2i()
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _sha256_for_res_file(relative_path: String) -> String:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(ASSET_BASE + relative_path)
	var context: HashingContext = HashingContext.new()
	if context.start(HashingContext.HASH_SHA256) != OK:
		return ""
	if context.update(bytes) != OK:
		return ""
	return context.finish().hex_encode()


func _on_body_frame_changed(action: StringName, direction: StringName, frame_index: int, elapsed_ms: float) -> void:
	if _observed_actor == null:
		return
	var sprite: Sprite2D = _observed_actor.get_body_sprite()
	var independently_measured_foot: Vector2 = sprite.to_global(_observed_actor.get_foot_anchor_px())
	_body_events.append({
		"action": String(action),
		"direction": String(direction),
		"frame_index": frame_index,
		"elapsed_ms": elapsed_ms,
		"foot_deviation_px": independently_measured_foot.distance_to(_observed_actor.global_position),
	})


func _on_projectile_spawned(
	projectile: MacrophageShooterProjectilePreview,
	direction: StringName,
	frame_index: int,
	muzzle_world: Vector2
) -> void:
	_projectile_events.append({
		"direction": String(direction),
		"frame_index": frame_index,
		"muzzle_world": muzzle_world,
		"direction_vector": projectile.direction,
		"phase_elapsed_ms": float(Time.get_ticks_usec() - _phase_started_usec) / 1000.0,
	})


func _on_death_fade_changed(alpha: float) -> void:
	_fade_events.append({
		"alpha": alpha,
		"phase_elapsed_ms": float(Time.get_ticks_usec() - _phase_started_usec) / 1000.0,
	})


func _events_for_action(action: StringName, direction: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for event: Dictionary in _body_events:
		if String(event.get("action", "")) == String(action) and String(event.get("direction", "")) == String(direction):
			result.append(event)
	return result


func _projectiles_for_direction(direction: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for event: Dictionary in _projectile_events:
		if String(event.get("direction", "")) == String(direction):
			result.append(event)
	return result


func _frame_indices(events: Array[Dictionary]) -> Array[int]:
	var result: Array[int] = []
	for event: Dictionary in events:
		result.append(int(event.get("frame_index", 0)))
	return result


func _max_foot_error(events: Array[Dictionary]) -> float:
	var result: float = 0.0
	for event: Dictionary in events:
		result = maxf(result, float(event.get("foot_deviation_px", INF)))
	return result


func _fade_started_after_f03_hold(death_events: Array[Dictionary], fade_events: Array[Dictionary]) -> bool:
	if death_events.size() < 3:
		return false
	var f03_elapsed_ms: float = float(death_events[2].get("elapsed_ms", 0.0))
	var first_visible_fade_ms: float = -1.0
	for event: Dictionary in fade_events:
		if float(event.get("alpha", 1.0)) < 0.999:
			first_visible_fade_ms = float(event.get("phase_elapsed_ms", -1.0))
			break
	var expected_minimum_ms: float = f03_elapsed_ms + 160.0 + 120.0 - 40.0
	return first_visible_fade_ms >= expected_minimum_ms


func _independent_anchor_world(
	actor: MacrophageShooterRuntimeActor,
	direction: StringName,
	action: StringName,
	frame_number: int,
	field: String
) -> Vector2:
	var frames: Array = _manifest_frames(direction, action)
	if frame_number < 1 or frame_number > frames.size():
		return Vector2.INF
	var values: Array = (frames[frame_number - 1] as Dictionary).get(field, []) as Array
	if values.size() != 2:
		return Vector2.INF
	return actor.get_body_sprite().to_global(Vector2(float(values[0]), float(values[1])))


func _direction_vector(direction: StringName) -> Vector2:
	match direction:
		&"north":
			return Vector2.UP
		&"south":
			return Vector2.DOWN
		&"east":
			return Vector2.RIGHT
		&"west":
			return Vector2.LEFT
	return Vector2.ZERO


func _direction_zh(direction: StringName) -> String:
	match direction:
		&"north":
			return "北向"
		&"south":
			return "南向"
		&"east":
			return "东向"
		&"west":
			return "西向"
	return "未知"


func _action_zh(action: StringName) -> String:
	match action:
		&"idle":
			return "待机"
		&"attack":
			return "攻击"
		&"death":
			return "死亡"
	return "未知"


func _vector2_from_array(value: Variant) -> Vector2:
	if not value is Array or (value as Array).size() != 2:
		return Vector2.INF
	var values: Array = value as Array
	return Vector2(float(values[0]), float(values[1]))


func _vector2i_from_array(value: Variant) -> Vector2i:
	var vector: Vector2 = _vector2_from_array(value)
	return Vector2i(roundi(vector.x), roundi(vector.y))


func _max_float(values: Array[float]) -> float:
	var result: float = 0.0
	for value: float in values:
		result = maxf(result, value)
	return result


func _assert_result(label: String, condition: bool, detail: String = "") -> void:
	_tests += 1
	var record: Dictionary = {
		"label": label,
		"passed": condition,
		"detail": detail,
	}
	_results.append(record)
	if condition:
		_passes += 1
		print("PASS macrophage shooter runtime review: %s%s" % [label, " | " + detail if not detail.is_empty() else ""])
	else:
		_failures += 1
		printerr("FAIL macrophage shooter runtime review: %s%s" % [label, " | " + detail if not detail.is_empty() else ""])


func _write_json_log() -> void:
	var report: Dictionary = {
		"task_id": "CH01-MACROPHAGE-SHOOTER-RUNTIME-VERIFY-01",
		"asset_status": _manifest.get("asset_status", ""),
		"not_final": true,
		"demo_integration": false,
		"godot_version": Engine.get_version_info().get("string", ""),
		"renderer": RenderingServer.get_current_rendering_method(),
		"tests": _tests,
		"passes": _passes,
		"failures": _failures,
		"metrics": _metrics,
		"screenshots": _screenshots,
		"results": _results,
		"proves": [
			"Project-local imported textures support D4 idle/attack/death runtime playback.",
			"Manifest anchors and independent pixel checks agree with runtime transforms.",
			"Projectile, concurrent hit VFX, and visual-only death fade execute in isolation.",
		],
		"does_not_prove": [
			"Formal gameplay damage, range, targeting, attack speed, or balance.",
			"Formal Demo integration or final visual approval.",
			"Asset status promotion beyond production_wip.",
		],
		"risks": [
			"Three simultaneous hit VFX overlap densely at the same hit anchor; no throttle rule was added.",
			"Three-frame attack may read stiff at high future gameplay rates; timings remain test-only.",
		],
		"acceptance_evidence": {
			"ch01_macrophage_shooter_readability_960x540.png": {
				"proves": "At a real 960x540 Godot viewport, original-scale D4 silhouettes, attack F02 with live 24px projectile, death F03, and actual hit VFX are present; the labeled 2x inset exposes hit detail.",
				"does_not_prove": "The inset is not gameplay scale, and this image does not approve final art or gameplay timing.",
			},
			"ch01_macrophage_shooter_combat_scale_1536x864.png": {
				"proves": "At a real 1536x864 viewport, the 102.4px original-scale body runs F02 projectile and three same-anchor hit instances; the labeled 2.5x inset exposes the actual effect pixels.",
				"does_not_prove": "The inset does not change runtime scale, damage, range, targeting, or attack priority.",
			},
			"ch01_macrophage_shooter_hit_vfx_concurrency_1920x1080.png": {
				"proves": "Three live VFX nodes share one hit anchor and render their overlapping artwork while the body attack continues; outlines identify the three coincident instances and are not effect art.",
				"does_not_prove": "Three separate hit flowers are visually distinguishable because same-anchor instances intentionally overlap; it also does not define throttling or merge rules.",
			},
		},
	}
	var path: String = _output_dir.path_join("ch01_macrophage_shooter_runtime_validation_log.json")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("ERROR: cannot write validation log: %s" % path)
		return
	file.store_string(JSON.stringify(report, "\t"))


func _print_summary() -> void:
	print("CH01_MACROPHAGE_SHOOTER_RUNTIME_REVIEW tests=%d pass=%d fail=%d" % [_tests, _passes, _failures])
	print("MACROPHAGE_SHOOTER_METRIC foot_error_px=%.4f attack_timing_error_ms=%.3f muzzle_error_px=%.4f hit_peak=%d hit_residual=%d" % [
		float(_metrics.get("runtime_max_foot_anchor_error_px", -1.0)),
		float(_metrics.get("attack_max_timing_error_ms", -1.0)),
		float(_metrics.get("projectile_max_muzzle_error_px", -1.0)),
		int(_metrics.get("hit_vfx_peak_concurrency", -1)),
		int(_metrics.get("hit_vfx_residual_nodes", -1)),
	])


func _parse_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG):
			return argument.trim_prefix(OUTPUT_ARG).strip_edges()
	return ""

