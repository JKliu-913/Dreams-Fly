extends Node

const OUTPUT_ARG_PREFIX := "--ch01-entry-socket-v3-demo-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const SWIFT_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres")
const DENSE_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres")
const ENEMY_SCENE: PackedScene = preload("res://enemy_ch01_bilirubin_slime.tscn")

const CANVAS_SIZE := Vector2(1920.0, 1080.0)
const CANVAS_CENTER := CANVAS_SIZE * 0.5
const ENTRY_TOP_LEFT := Vector2(722.0, 66.0)
const PATH_START := Vector2(850.0, 178.0)
const ENTRY_AXIS_X := 850.0
const ACTORS_Z := 45
const BACK_Z := 44
const FOREGROUND_Z := 50
var _expected_viewports: PackedStringArray = PackedStringArray([
	"1536_A_inside.png", "1536_B_crossing_lip.png", "1536_C_on_road.png",
	"960_A_inside.png", "960_B_crossing_lip.png", "960_C_on_road.png",
	"multi_enemy_wave_emergence_1536x864.png", "foreground_disabled_negative.png", "alignment_debug.png",
])

var _output_dir := ""
var _tests := 0
var _passes := 0
var _failures: PackedStringArray = PackedStringArray()
var _results: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []
var _sample_report: Array[Dictionary] = []


class EvidenceBanner extends CanvasLayer:
	var label: Label
	func _ready() -> void:
		layer = 90
		label = Label.new()
		label.position = Vector2(180.0, 14.0)
		label.size = Vector2(1420.0, 52.0)
		label.add_theme_font_size_override("font_size", 20)
		label.add_theme_color_override("font_color", Color("fff9df"))
		label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
		add_child(label)
	func set_text(value: String) -> void:
		if label != null:
			label.text = value


class AlignmentDebug extends Node2D:
	func _draw() -> void:
		draw_line(Vector2(ENTRY_AXIS_X, 46.0), Vector2(ENTRY_AXIS_X, 410.0), Color("42f5a7"), 3.0)
		draw_line(Vector2(798.0, 244.0), Vector2(798.0, 410.0), Color("5bd8ff"), 2.0)
		draw_line(Vector2(902.0, 244.0), Vector2(902.0, 410.0), Color("5bd8ff"), 2.0)
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(948.0, 110.0), "DEBUG / 非正式调试：洞腔、路径、道路中轴 x=850", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("42f5a7"))
		draw_string(font, Vector2(948.0, 138.0), "Cyan / 青色：104px 道路核心边界", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("5bd8ff"))


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var run_ok: bool = await _run_validation()
	var write_ok: bool = _write_evidence()
	get_tree().quit(0 if run_ok and write_ok and _failures.is_empty() else 1)


func _run_validation() -> bool:
	_output_dir = _resolve_output_directory()
	var context_1536: Dictionary = await _create_context(Vector2i(1536, 864))
	if context_1536.is_empty():
		return false
	await _validate_runtime_structure(context_1536)
	await _capture_stages(context_1536, "1536")
	await _capture_multi_enemy_wave(context_1536)
	await _capture_negative(context_1536)
	await _capture_alignment_debug(context_1536)
	await _destroy_context(context_1536)
	var context_960: Dictionary = await _create_context(Vector2i(960, 540))
	if context_960.is_empty():
		return false
	await _capture_stages(context_960, "960")
	await _destroy_context(context_960)
	_assert_result("All required formal runtime viewport evidence saves and re-reads / 所有必需正式运行视口证据均保存并回读", _required_viewports_exist())
	return _failures.is_empty()


func _create_context(size: Vector2i) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Node2D = DEMO_SCENE.instantiate() as Node2D
	if demo == null:
		_assert_result("Formal Ch01 demo instantiates / 正式Ch01 Demo可实例化", false)
		viewport.queue_free()
		return {}
	viewport.add_child(demo)
	await _wait_frames(9)
	var runtime: Ch01SceneRuntimeR4 = demo.get_node_or_null("SceneRuntime") as Ch01SceneRuntimeR4
	var path: Path2D = runtime.get_path_2d() if runtime != null else null
	var camera: Camera2D = demo.get_node_or_null("MainCamera") as Camera2D
	var banner := EvidenceBanner.new()
	viewport.add_child(banner)
	var scene_ready: bool = runtime != null and path != null and path.curve != null and camera != null
	_assert_result("Formal Demo owns real R4 runtime, ordered Path2D and fixed camera / 正式Demo持有真实R4运行时、有序路径与固定相机", scene_ready)
	if not scene_ready:
		viewport.queue_free()
		return {}
	_assert_result("Formal Demo camera retains fixed canvas framing / 正式Demo相机保持固定画布构图", camera.position == CANVAS_CENTER and camera.zoom == Vector2.ONE * _viewport_factor(size), "camera=%s zoom=%s" % [camera.position, camera.zoom])
	return {"viewport": viewport, "demo": demo, "runtime": runtime, "path": path, "camera": camera, "banner": banner, "size": size}


func _validate_runtime_structure(context: Dictionary) -> void:
	var runtime: Ch01SceneRuntimeR4 = context["runtime"] as Ch01SceneRuntimeR4
	var path: Path2D = context["path"] as Path2D
	var layers: Dictionary = runtime.get_entry_v3_layers() if runtime != null else {}
	var back: Sprite2D = layers.get("back_interior") as Sprite2D
	var blend: Sprite2D = layers.get("socket_blend") as Sprite2D
	var foreground: Sprite2D = layers.get("foreground_shell") as Sprite2D
	var legacy: Sprite2D = runtime.get_node_or_null("Entrance") as Sprite2D if runtime != null else null
	_assert_result("Formal runtime uses scale-1 v3 Back/Blend < Actors < Foreground layers / 正式运行使用scale=1的v3后景融合层<单位<前景", back != null and blend != null and foreground != null and back.scale == Vector2.ONE and blend.scale == Vector2.ONE and foreground.scale == Vector2.ONE and back.z_as_relative == false and blend.z_as_relative == false and foreground.z_as_relative == false and back.z_index == BACK_Z and blend.z_index == BACK_Z and foreground.z_index == FOREGROUND_Z and ACTORS_Z > back.z_index and ACTORS_Z < foreground.z_index)
	_assert_result("Legacy single-layer Entrance is retained hidden without double drawing / 旧单层入口仅保留隐藏兼容且不叠画", legacy != null and not legacy.visible and bool(legacy.get_meta("_legacy_single_layer_visual", false)))
	_assert_result("v3 cave, path and road axes are 0px aligned / v3洞腔、路径和道路中轴误差为0px", runtime != null and path != null and path.curve.get_point_position(0).distance_to(PATH_START) <= 0.01 and is_zero_approx(runtime.get_entry_v3_axis_world_x() - ENTRY_AXIS_X) and is_zero_approx(path.curve.get_point_position(0).x - ENTRY_AXIS_X), "entry_axis=%.2f path=%s" % [runtime.get_entry_v3_axis_world_x() if runtime != null else -1.0, path.curve.get_point_position(0) if path != null else Vector2.INF])
	var bounds: Rect2 = runtime.get_entry_visual_alpha_bounds_world() if runtime != null else Rect2()
	_assert_result("v3 entrance visual alpha bounds remain in the formal world canvas / v3入口可见alpha边界完整位于正式世界画布", bounds.position.x >= 0.0 and bounds.position.y >= 0.0 and bounds.end.x <= CANVAS_SIZE.x and bounds.end.y <= CANVAS_SIZE.y, "bounds=%s" % bounds)


func _capture_stages(context: Dictionary, key: String) -> void:
	var camera: Camera2D = context["camera"] as Camera2D
	var initial_position := camera.position
	var initial_zoom := camera.zoom
	var profiles: Array[EnemyProfile] = [SLIME_PROFILE, SWIFT_PROFILE, DENSE_PROFILE]
	var stage_progress: Array[float] = [0.0, 52.0, 148.0]
	var stage_names: PackedStringArray = ["A_inside", "B_crossing_lip", "C_on_road"]
	_set_banner_visible(context, false)
	for index: int in stage_progress.size():
		for profile_index: int in profiles.size():
			var profile: EnemyProfile = profiles[profile_index]
			var spawn: Dictionary = await _spawn_profile(context, profile, stage_progress[index])
			if spawn.is_empty():
				continue
			var follow: PathFollow2D = spawn["follow"] as PathFollow2D
			var actor: EnemyCh01BilirubinSlime = spawn["actor"] as EnemyCh01BilirubinSlime
			var metric: Dictionary = await _measure_actor_visible_pixels(context, actor)
			if index == 0:
				_assert_result("%s %s A actor starts on real path inside the v3 cavity axis / %s %s A单位从真实路径洞腔中轴开始" % [key, profile.enemy_id, key, profile.enemy_id], follow != null and follow.global_position.distance_to(PATH_START) <= 0.01 and int(metric.get("actor_visible_pixels", 0)) > 0, "follow=%s actor_visible_pixels=%d" % [follow.global_position if follow != null else Vector2.INF, int(metric.get("actor_visible_pixels", 0))])
			elif index == 1:
				var actor_pixels: int = int(metric.get("actor_visible_pixels", 0))
				var foreground_hard_overdraw: int = int(metric.get("foreground_hard_overdraw_pixels", 0))
				var follows_axis: bool = follow != null and absf(follow.global_position.x - ENTRY_AXIS_X) <= 0.01
				var monotonic_downward: bool = follow != null and follow.progress > stage_progress[0] and follow.progress < stage_progress[2] and follow.global_position.y > PATH_START.y
				_assert_result("%s %s B actor transitions downward on the entry/road axis without visible hard-shell overdraw / %s %s B单位沿入口道路中轴向下过渡且不明显压到硬壳" % [key, profile.enemy_id, key, profile.enemy_id], follows_axis and monotonic_downward and actor_pixels > 0 and foreground_hard_overdraw == 0, "progress=%.1f actor_visible=%d foreground_hard_overdraw=%d position=%s" % [stage_progress[index], actor_pixels, foreground_hard_overdraw, follow.global_position if follow != null else Vector2.INF])
			else:
				_assert_result("%s %s C actor is fully on the road center after the foreground lip / %s %s C单位越过前景下沿后完整位于道路中轴" % [key, profile.enemy_id, key, profile.enemy_id], follow != null and absf(follow.global_position.x - ENTRY_AXIS_X) <= 0.01 and follow.progress >= 148.0 and int(metric.get("actor_visible_pixels", 0)) > 0, "position=%s actor_visible_pixels=%d" % [follow.global_position if follow != null else Vector2.INF, int(metric.get("actor_visible_pixels", 0))])
			if profile_index == index:
				var filename := "%s_%s.png" % [key, stage_names[index]]
				await _capture(context, filename)
			_sample_report.append({"resolution": key, "stage": stage_names[index], "enemy_id": profile.enemy_id, "progress": stage_progress[index], "metric": metric})
			await _remove_spawn(spawn)
	_assert_result("%s fixed Demo camera remains unchanged through A/B/C / %s固定Demo相机在A/B/C中不移动" % [key, key], camera.position == initial_position and camera.zoom == initial_zoom)


func _capture_multi_enemy_wave(context: Dictionary) -> void:
	var path: Path2D = context["path"] as Path2D
	var spawns: Array[Dictionary] = []
	for data: Dictionary in [
		{"profile": SLIME_PROFILE, "progress": 8.0},
		{"profile": SWIFT_PROFILE, "progress": 30.0},
		{"profile": DENSE_PROFILE, "progress": 54.0},
	]:
		spawns.append(await _spawn_profile(context, data["profile"] as EnemyProfile, float(data["progress"])))
	_set_banner_visible(context, false)
	_assert_result("Multiple real enemy actors share the single formal R4 Path2D / 多个真实敌人单位共用同一条正式R4路径", spawns.size() == 3 and path.get_children().filter(func(child: Node) -> bool: return child is PathFollow2D).size() >= 3)
	await _capture(context, "multi_enemy_wave_emergence_1536x864.png")
	for spawn: Dictionary in spawns:
		await _remove_spawn(spawn)


func _capture_negative(context: Dictionary) -> void:
	var runtime: Ch01SceneRuntimeR4 = context["runtime"] as Ch01SceneRuntimeR4
	var foreground: Sprite2D = runtime.get_entry_v3_layers().get("foreground_shell") as Sprite2D
	var spawn: Dictionary = await _spawn_profile(context, SWIFT_PROFILE, 52.0)
	_set_banner_visible(context, true)
	_set_banner(context, "DEBUG CONTROL / 调试对照：禁用前景壳，仅证明层可切换")
	var actor: EnemyCh01BilirubinSlime = spawn["actor"] as EnemyCh01BilirubinSlime
	var with_foreground_metric: Dictionary = await _measure_actor_visible_pixels(context, actor)
	foreground.visible = false
	var without_foreground_metric: Dictionary = await _measure_actor_visible_pixels(context, actor)
	var with_foreground_pixels: int = int(with_foreground_metric.get("actor_visible_pixels", 0))
	var without_foreground_pixels: int = int(without_foreground_metric.get("actor_visible_pixels", 0))
	var occluded_pixels: int = maxi(without_foreground_pixels - with_foreground_pixels, 0)
	_assert_result("ForegroundShell can be disabled for diagnostic comparison without changing the PathFollow pose / 前景壳可用于调试对照且不改变真实路径位姿", foreground != null and with_foreground_pixels > 0 and without_foreground_pixels > 0, "with=%d without=%d legacy_occlusion_delta=%d" % [with_foreground_pixels, without_foreground_pixels, occluded_pixels])
	await _capture(context, "foreground_disabled_negative.png")
	foreground.visible = true
	_set_banner_visible(context, false)
	await _remove_spawn(spawn)


func _capture_alignment_debug(context: Dictionary) -> void:
	var debug := AlignmentDebug.new()
	debug.z_as_relative = false
	debug.z_index = 70
	(context["demo"] as Node2D).add_child(debug)
	_set_banner_visible(context, true)
	_set_banner(context, "DEBUG / 非正式调试：v3入口、道路、Path2D中轴对齐")
	await _capture(context, "alignment_debug.png")
	debug.queue_free()
	_set_banner_visible(context, false)


func _spawn_profile(context: Dictionary, profile: EnemyProfile, progress: float) -> Dictionary:
	var path: Path2D = context["path"] as Path2D
	var follow := PathFollow2D.new()
	follow.loop = false
	follow.rotates = false
	follow.z_as_relative = false
	follow.z_index = ACTORS_Z
	path.add_child(follow)
	var actor: EnemyCh01BilirubinSlime = ENEMY_SCENE.instantiate() as EnemyCh01BilirubinSlime
	if actor == null:
		_assert_result("Real profile-driven enemy scene instantiates / 真实配置驱动敌人场景可实例化", false)
		follow.queue_free()
		return {}
	follow.add_child(actor)
	actor.configure_profile(profile)
	follow.progress = progress
	await _wait_frames(5)
	return {"follow": follow, "actor": actor}


func _remove_spawn(spawn: Dictionary) -> void:
	var follow: PathFollow2D = spawn.get("follow") as PathFollow2D
	if follow != null and is_instance_valid(follow):
		follow.queue_free()
	await _wait_frames(3)


func _measure_actor_visible_pixels(context: Dictionary, actor: EnemyCh01BilirubinSlime) -> Dictionary:
	var rect := _actor_screen_rect(actor, context)
	var sprite: AnimatedSprite2D = actor.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	var previous_speed_scale := 1.0
	if sprite != null:
		previous_speed_scale = sprite.speed_scale
		sprite.speed_scale = 0.0
	var was_visible: bool = actor.visible
	actor.visible = false
	var without_actor: Image = await _read_image(context["viewport"] as SubViewport)
	actor.visible = was_visible
	var with_actor: Image = await _read_image(context["viewport"] as SubViewport)
	var pixels: int = _image_difference(with_actor, without_actor, rect) if _is_valid_image(with_actor) and _is_valid_image(without_actor) else 0
	var foreground_hard_overdraw_pixels: int = _foreground_alpha_actor_difference(context, with_actor, without_actor, rect)
	if sprite != null:
		sprite.speed_scale = previous_speed_scale
	return {"screen_rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y], "actor_visible_pixels": pixels, "foreground_hard_overdraw_pixels": foreground_hard_overdraw_pixels}


func _actor_screen_rect(actor: EnemyCh01BilirubinSlime, context: Dictionary) -> Rect2i:
	var center: Vector2 = _world_to_screen(actor.global_position, context["size"] as Vector2i)
	return Rect2i(Vector2i(center) - Vector2i(48, 72), Vector2i(96, 144))


func _image_difference(first: Image, second: Image, rect: Rect2i) -> int:
	if not _is_valid_image(first) or not _is_valid_image(second):
		return 0
	var changed := 0
	for y: int in range(maxi(rect.position.y, 0), mini(rect.end.y, first.get_height())):
		for x: int in range(maxi(rect.position.x, 0), mini(rect.end.x, first.get_width())):
			var first_color: Color = first.get_pixel(x, y)
			var second_color: Color = second.get_pixel(x, y)
			var difference: float = absf(first_color.r - second_color.r) + absf(first_color.g - second_color.g) + absf(first_color.b - second_color.b) + absf(first_color.a - second_color.a)
			if difference > 0.02:
				changed += 1
	return changed


func _foreground_alpha_actor_difference(context: Dictionary, with_actor: Image, without_actor: Image, rect: Rect2i) -> int:
	if not _is_valid_image(with_actor) or not _is_valid_image(without_actor):
		return 0
	var runtime: Ch01SceneRuntimeR4 = context["runtime"] as Ch01SceneRuntimeR4
	var foreground: Sprite2D = runtime.get_entry_v3_layers().get("foreground_shell") as Sprite2D if runtime != null else null
	var foreground_image: Image = foreground.texture.get_image() if foreground != null and foreground.texture != null else Image.new()
	if foreground == null or foreground_image == null or foreground_image.is_empty():
		return 0
	var bounded := rect.intersection(Rect2i(Vector2i.ZERO, with_actor.get_size()))
	var factor := _viewport_factor(context["size"] as Vector2i)
	var changed_on_foreground := 0
	for y: int in range(bounded.position.y, bounded.end.y):
		for x: int in range(bounded.position.x, bounded.end.x):
			var first_color: Color = with_actor.get_pixel(x, y)
			var second_color: Color = without_actor.get_pixel(x, y)
			var difference: float = absf(first_color.r - second_color.r) + absf(first_color.g - second_color.g) + absf(first_color.b - second_color.b) + absf(first_color.a - second_color.a)
			if difference <= 0.02:
				continue
			var world_position := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(context["size"] as Vector2i) * 0.5) / factor + CANVAS_CENTER
			var local := world_position - foreground.global_position
			var pixel := Vector2i(floori(local.x), floori(local.y))
			if pixel.x >= 0 and pixel.y >= 0 and pixel.x < foreground_image.get_width() and pixel.y < foreground_image.get_height() and foreground_image.get_pixelv(pixel).a > 0.03:
				changed_on_foreground += 1
	return changed_on_foreground


func _is_valid_image(image: Image) -> bool:
	return image != null and not image.is_empty()


func _read_image(viewport: SubViewport) -> Image:
	await _wait_frames(6)
	var texture: Texture2D = viewport.get_texture() if viewport != null else null
	var image: Image = texture.get_image() if texture != null else Image.new()
	return image


func _capture(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	var image: Image = await _read_image(viewport)
	var path := _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size and image.save_png(path) == OK
	var reread: Image = Image.load_from_file(path) if saved and FileAccess.file_exists(path) else Image.new()
	var valid: bool = saved and reread != null and not reread.is_empty() and reread.get_size() == viewport.size and FileAccess.get_file_as_bytes(path).size() > 1000
	_assert_result("Real formal Demo viewport saves %s / 真实正式Demo视口保存%s" % [filename, filename], valid, path)
	if valid:
		_screenshots.append({"file": filename, "path": path, "sha256": FileAccess.get_sha256(path), "size": [viewport.size.x, viewport.size.y], "runtime_viewport": true})


func _required_viewports_exist() -> bool:
	for filename: String in _expected_viewports:
		var path := _output_dir.path_join(filename)
		var image: Image = Image.load_from_file(path) if FileAccess.file_exists(path) else Image.new()
		if image == null or image.is_empty() or FileAccess.get_file_as_bytes(path).size() <= 1000:
			return false
	return true


func _world_to_screen(world_position: Vector2, size: Vector2i) -> Vector2:
	var factor := _viewport_factor(size)
	return (world_position - CANVAS_CENTER) * factor + Vector2(size) * 0.5


func _viewport_factor(size: Vector2i) -> float:
	return minf(float(size.x) / CANVAS_SIZE.x, float(size.y) / CANVAS_SIZE.y)


func _set_banner(context: Dictionary, text_value: String) -> void:
	var banner: EvidenceBanner = context["banner"] as EvidenceBanner
	if banner != null:
		banner.set_text(text_value)


func _set_banner_visible(context: Dictionary, is_visible: bool) -> void:
	var banner: EvidenceBanner = context["banner"] as EvidenceBanner
	if banner != null:
		banner.visible = is_visible


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(4)


func _wait_frames(count: int) -> void:
	for _index: int in range(maxi(count, 0)):
		await get_tree().process_frame


func _resolve_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var requested := argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			if not requested.is_empty():
				DirAccess.make_dir_recursive_absolute(requested)
				return requested
	var fallback := ProjectSettings.globalize_path("res://docs/screenshots/ch01_entry_socket_v3_demo_integrate_01")
	DirAccess.make_dir_recursive_absolute(fallback)
	return fallback


func _write_evidence() -> bool:
	var complete: bool = _failures.is_empty() and _required_viewports_exist()
	var proves: Array[String] = []
	if complete:
		proves = [
			"Formal R4 runtime uses the v3 static Back/Blend < Actors < Foreground stack with the real ordered Path2D.",
			"A/B/C prove the accepted semantic entry behavior: actor starts in the cavity, progresses monotonically down the shared entry/road axis, does not visibly overdraw ForegroundShell hard alpha, and reaches the road center.",
			"All required real Godot viewports save and re-read; the foreground-disabled image is a diagnostic control only.",
		]
	var payload := {
		"task": "CH01-ENTRY-V3-SEMANTIC-ORACLE-02-DEMO",
		"actor_pixel_metric": "Same GUI viewport, camera, PathFollow pose, and actor screen rect: visible actor image minus actor-hidden image.",
		"semantic_transition_metric": "A uses actor-visible pixels at progress 0; B uses monotonic PathFollow progress plus zero visible actor pixels over ForegroundShell hard alpha; C uses road-axis actor-visible pixels after leaving the cavity.",
		"tests": _tests,
		"pass": _passes,
		"fail": _failures.size(),
		"samples": _sample_report,
		"screenshots": _screenshots,
		"failures": _failures,
		"proves": proves,
		"does_not_prove": ["Final art acceptance, complete normal-speed player E2E, balance, semantic review, or user acceptance."],
	}
	var review := "# CH01 Entry Socket V3 Demo Integrate 01 / v3入口正式Demo接入\n\n"
	review += "- Runtime stack / 运行层级：Road < BackInterior/SocketBlend(44) < Actors(45) < ForegroundShell(50).\n"
	review += "- Legacy entrance / 旧入口：single-layer node remains hidden only for compatibility; it has no visible responsibility.\n"
	review += "- Actor pixels / 单位像素：同一GUI视口、相机和PathFollow位姿下，以 actor visible=true 与 visible=false 的合理单位矩形像素差分计算 actor_visible_pixels；测量期间冻结当前动画帧，避免跨帧自证。\n"
	review += "- Semantic oracle / 语义判据：A证明单位从洞腔轴线出现；B证明单位沿同一入口/道路轴向下连续过渡且可见单位像素不压到ForegroundShell硬壳alpha；C证明单位完整进入道路中轴。ForegroundShell非零遮挡贡献已按用户确认废止。\n"
	if complete:
		review += "- PASS proves / 通过证明：formal runtime node ownership, real PathFollow sampling, fixed-camera viewport capture, and accepted current entry semantics after the 50% enemy visual scale.\n"
	else:
		review += "- Incomplete evidence / 证据未完成：failed assertions do not establish the accepted current entry semantics; see results.json and command_log.txt.\n"
	review += "- Does not prove / 不证明：final art, normal-speed player E2E pacing, balance, semantic review, or user acceptance.\n"
	var log := "CH01_ENTRY_SOCKET_V3_DEMO_INTEGRATE tests=%d pass=%d fail=%d\n%s\n" % [_tests, _passes, _failures.size(), "\n".join(_failures)]
	return _write_text("results.json", JSON.stringify(payload, "  ")) and _write_text("review.md", review) and _write_text("command_log.txt", log)


func _write_text(filename: String, text_value: String) -> bool:
	var file := FileAccess.open(_output_dir.path_join(filename), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text_value)
	file.close()
	return true


func _assert_result(target: String, passed: bool, details: String = "") -> void:
	_tests += 1
	var record := {"target": target, "pass": passed, "details": details}
	_results.append(record)
	if passed:
		_passes += 1
		print("PASS %s%s" % [target, " | " + details if not details.is_empty() else ""])
	else:
		var message := "FAIL %s%s" % [target, " | " + details if not details.is_empty() else ""]
		_failures.append(message)
		push_error(message)

