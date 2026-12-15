extends Node

const OUTPUT_ARG_PREFIX := "--ch01-entry-socket-v3-output="
const R4_RUNTIME_SCENE: PackedScene = preload("res://ch01_scene_runtime_r4.tscn")
const BACK_PATH := "res://art/scenes/ch01_bilirubin_r4_p0/runtime_entry_layers/ch01_entry_socket_v3_layer_01/scene_ch01_entry_socket_v3_back_interior.png"
const FOREGROUND_PATH := "res://art/scenes/ch01_bilirubin_r4_p0/runtime_entry_layers/ch01_entry_socket_v3_layer_01/scene_ch01_entry_socket_v3_foreground_shell.png"
const SOCKET_BLEND_PATH := "res://art/scenes/ch01_bilirubin_r4_p0/runtime_entry_layers/ch01_entry_socket_v3_layer_01/scene_ch01_entry_socket_v3_socket_blend.png"
const MANIFEST_PATH := "res://art/scenes/ch01_bilirubin_r4_p0/runtime_entry_layers/ch01_entry_socket_v3_layer_01/scene_ch01_entry_socket_v3_layer_manifest.json"
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const SWIFT_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres")
const DENSE_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres")

const CANVAS_SIZE := Vector2(1920.0, 1080.0)
const CANVAS_CENTER := CANVAS_SIZE * 0.5
const PATH_START := Vector2(850.0, 178.0)
const ENTRY_TOP_LEFT := Vector2(722.0, 66.0)
const SPAWN_ANCHOR_LOCAL := Vector2(128.0, 112.0)
const SOCKET_AXIS_LOCAL_X := 128.0
const ROAD_CORE_WIDTH := 104.0
const ROAD_VISUAL_WIDTH := 136.0
const BACK_Z := 44
const SOCKET_BLEND_Z := 44
const ACTORS_Z := 45
const FOREGROUND_Z := 50
const ALPHA_THRESHOLD := 0.03
const REQUIRED_SCREENSHOTS: PackedStringArray = [
	"1536_full_frame.png", "960_full_frame.png", "1536_bounds_debug.png", "960_bounds_debug.png",
	"1536_A_inside.png", "1536_B_crossing.png", "1536_C_on_road.png",
	"960_A_inside.png", "960_B_crossing.png", "960_C_on_road.png",
	"negative_foreground_disabled.png", "three_enemy_contact_sheet_debug.png",
]

var _output_dir := ""
var _tests := 0
var _passes := 0
var _failures := 0
var _results: Array[Dictionary] = []
var _log_lines: PackedStringArray = PackedStringArray()
var _screenshots: Array[Dictionary] = []
var _samples: Array[Dictionary] = []
var _contact_images: Array[Image] = []
var _manifest: Dictionary = {}
var _back_image: Image
var _foreground_image: Image
var _socket_blend_image: Image
var _back_texture: Texture2D
var _foreground_texture: Texture2D
var _socket_blend_texture: Texture2D


class EvidenceBanner extends CanvasLayer:
	var _label: Label
	func _ready() -> void:
		layer = 90
		_label = Label.new()
		_label.position = Vector2(196.0, 16.0)
		_label.size = Vector2(1340.0, 52.0)
		_label.add_theme_font_size_override("font_size", 19)
		_label.add_theme_color_override("font_color", Color("fff8d9"))
		_label.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.08, 0.95))
		_label.add_theme_constant_override("shadow_offset_x", 2)
		_label.add_theme_constant_override("shadow_offset_y", 2)
		add_child(_label)
	func set_text(value: String) -> void:
		if _label != null:
			_label.text = value


class BoundsDebugOverlay extends Node2D:
	func _draw() -> void:
		var axis_x := ENTRY_TOP_LEFT.x + SOCKET_AXIS_LOCAL_X
		var core_left := axis_x - ROAD_CORE_WIDTH * 0.5
		var core_right := axis_x + ROAD_CORE_WIDTH * 0.5
		var visual_left := axis_x - ROAD_VISUAL_WIDTH * 0.5
		var visual_right := axis_x + ROAD_VISUAL_WIDTH * 0.5
		draw_line(Vector2(axis_x, 48), Vector2(axis_x, 430), Color("4cff79"), 3.0)
		draw_line(Vector2(core_left, 248), Vector2(core_left, 430), Color("46e0ff"), 2.0)
		draw_line(Vector2(core_right, 248), Vector2(core_right, 430), Color("46e0ff"), 2.0)
		draw_line(Vector2(visual_left, 248), Vector2(visual_left, 430), Color("ffc857"), 2.0)
		draw_line(Vector2(visual_right, 248), Vector2(visual_right, 430), Color("ffc857"), 2.0)
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(946, 126), "Green: spawn/Path/road axis / 绿：出生/路径/道路中轴", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("4cff79"))
		draw_string(font, Vector2(946, 154), "Cyan: core 104px / 青：道路核心104px", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("46e0ff"))
		draw_string(font, Vector2(946, 182), "Yellow: visual 136px / 黄：道路视觉136px", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("ffc857"))
		draw_string(font, Vector2(704, 48), "DEBUG / 非正式视觉：v3入口socket对齐", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("ffe18b"))


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var run_ok: bool = await _run_validation()
	var write_ok: bool = _write_evidence()
	if not write_ok:
		print("FAIL Stable v3 evidence write failed")
	get_tree().quit(0 if run_ok and write_ok and _failures == 0 else 1)


func _run_validation() -> bool:
	if not _configure_output_directory() or not _load_package():
		return false
	_validate_package()
	var context_1536: Dictionary = await _create_context(Vector2i(1536, 864))
	if context_1536.is_empty():
		return false
	await _capture_full_and_debug(context_1536, "1536")
	await _validate_resolution(context_1536, "1536")
	await _destroy_context(context_1536)
	var context_960: Dictionary = await _create_context(Vector2i(960, 540))
	if context_960.is_empty():
		return false
	await _capture_full_and_debug(context_960, "960")
	await _validate_resolution(context_960, "960")
	await _destroy_context(context_960)
	_write_contact_sheet()
	_assert_result("All required v3 real viewports and debug evidence are saved and re-read / 所有必需v3真实视口与调试证据均已保存并回读", _verify_required_screenshots())
	return _failures == 0


func _load_package() -> bool:
	var manifest_file: FileAccess = FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	_manifest = JSON.parse_string(manifest_file.get_as_text()) as Dictionary if manifest_file != null else {}
	_back_image = Image.load_from_file(ProjectSettings.globalize_path(BACK_PATH))
	_foreground_image = Image.load_from_file(ProjectSettings.globalize_path(FOREGROUND_PATH))
	_socket_blend_image = Image.load_from_file(ProjectSettings.globalize_path(SOCKET_BLEND_PATH))
	if _back_image == null or _foreground_image == null or _socket_blend_image == null or _back_image.is_empty() or _foreground_image.is_empty() or _socket_blend_image.is_empty():
		_assert_result("v3 runtime layers read as images / v3运行层可读取为图片", false)
		return false
	_back_texture = ImageTexture.create_from_image(_back_image)
	_foreground_texture = ImageTexture.create_from_image(_foreground_image)
	_socket_blend_texture = ImageTexture.create_from_image(_socket_blend_image)
	return true


func _validate_package() -> void:
	var layers: Array = _manifest.get("layers", []) as Array
	_assert_result("v3 manifest remains production_wip and not import-candidate / v3清单保持production_wip且未晋级", String(_manifest.get("asset_status", "")) == "production_wip" and not bool(_manifest.get("import_candidate", true)))
	_assert_result("v3 layers are same-canvas 256x256 RGBA inputs / v3运行层为同画布256x256 RGBA输入", _back_image.get_size() == Vector2i(256, 256) and _foreground_image.get_size() == Vector2i(256, 256) and _socket_blend_image.get_size() == Vector2i(256, 256) and _back_image.get_format() == Image.FORMAT_RGBA8 and _foreground_image.get_format() == Image.FORMAT_RGBA8 and _socket_blend_image.get_format() == Image.FORMAT_RGBA8)
	_assert_result("v3 copied layer SHA-256 values match manifest / v3复制运行层SHA-256与清单一致", layers.size() == 3 and String((layers[0] as Dictionary).get("sha256", "")) == FileAccess.get_sha256(ProjectSettings.globalize_path(BACK_PATH)) and String((layers[1] as Dictionary).get("sha256", "")) == FileAccess.get_sha256(ProjectSettings.globalize_path(FOREGROUND_PATH)) and String((layers[2] as Dictionary).get("sha256", "")) == FileAccess.get_sha256(ProjectSettings.globalize_path(SOCKET_BLEND_PATH)))
	_assert_result("Spawn anchor aligns Path2D start without using socket bottom / 出生锚点对齐Path2D起点且未误用socket底部", ENTRY_TOP_LEFT + SPAWN_ANCHOR_LOCAL == PATH_START and ENTRY_TOP_LEFT.y + 256.0 > PATH_START.y)
	_assert_result("v3 socket axis equals real Path2D and road axis with 0px error / v3socket中轴与真实路径和道路中轴误差0px", is_zero_approx(ENTRY_TOP_LEFT.x + SOCKET_AXIS_LOCAL_X - PATH_START.x) and is_equal_approx(ROAD_CORE_WIDTH, Ch01R4PathGeometry.ROAD_CORE_WIDTH) and is_equal_approx(ROAD_VISUAL_WIDTH, Ch01R4PathGeometry.ROAD_VISUAL_WIDTH))
	_assert_result("v3 source declares alpha layers mutually exclusive and no gameplay release rule / v3源包声明alpha互斥且不存在玩法解除规则", int((_manifest.get("pixel_validation", {}) as Dictionary).get("layer_alpha_overlap_pixels", -1)) == 0 and not bool((_manifest.get("release_line", {}) as Dictionary).get("authoritative_gameplay_rule", true)))


func _create_context(viewport_size: Vector2i) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var world := Node2D.new()
	viewport.add_child(world)
	var runtime: Ch01SceneRuntimeR4 = R4_RUNTIME_SCENE.instantiate() as Ch01SceneRuntimeR4
	if runtime == null:
		_assert_result("Real R4 runtime instantiates / 真实R4运行时可实例化", false)
		viewport.queue_free()
		return {}
	world.add_child(runtime)
	var camera := Camera2D.new()
	camera.position = CANVAS_CENTER
	camera.zoom = Vector2.ONE * _viewport_factor(viewport_size)
	camera.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	world.add_child(camera)
	camera.make_current()
	var banner := EvidenceBanner.new()
	viewport.add_child(banner)
	await _wait_frames(8)
	var old_entry: Sprite2D = runtime.get_node_or_null("Entrance") as Sprite2D
	if old_entry != null:
		old_entry.visible = false
	var back := _make_layer("BackInterior", _back_texture, BACK_Z)
	var blend := _make_layer("SocketBlend", _socket_blend_texture, SOCKET_BLEND_Z)
	var foreground := _make_layer("ForegroundShell", _foreground_texture, FOREGROUND_Z)
	world.add_child(back)
	world.add_child(blend)
	world.add_child(foreground)
	await _wait_frames(5)
	var path: Path2D = runtime.get_path_2d()
	_assert_result("Fixture uses real R4 ordered Path2D at progress=0 / 夹具使用真实R4有序Path2D的progress=0", path != null and path.curve.get_point_position(0).distance_to(PATH_START) <= 0.01)
	_assert_result("Static v3 stack is Back/Blend below Actors below Foreground / 静态v3层级为后景融合层<单位<前景", back.z_as_relative == false and blend.z_as_relative == false and foreground.z_as_relative == false and back.z_index < ACTORS_Z and blend.z_index < ACTORS_Z and foreground.z_index > ACTORS_Z)
	_assert_result("Old single Entrance is hidden only in isolated v3 fixture / 旧单层入口仅在隔离v3夹具中隐藏", old_entry != null and not old_entry.visible)
	_assert_result("Review camera remains fixed in formal canvas framing / 验证相机保持正式固定画布构图", camera.position == CANVAS_CENTER and camera.zoom == Vector2.ONE * _viewport_factor(viewport_size))
	return {"viewport": viewport, "world": world, "runtime": runtime, "camera": camera, "banner": banner, "back": back, "blend": blend, "foreground": foreground, "size": viewport_size}


func _make_layer(node_name: String, texture: Texture2D, z_value: int) -> Sprite2D:
	var layer := Sprite2D.new()
	layer.name = node_name
	layer.texture = texture
	layer.centered = false
	layer.position = ENTRY_TOP_LEFT
	layer.z_as_relative = false
	layer.z_index = z_value
	return layer


func _capture_full_and_debug(context: Dictionary, key: String) -> void:
	_set_banner(context, "v3 full frame / v3入口静态前后景全景")
	var full: Image = await _read_viewport(context["viewport"] as SubViewport)
	var layer_bounds: Rect2 = _entry_alpha_bounds_world()
	var screen_bounds: Rect2i = _world_rect_to_screen(layer_bounds, context["size"] as Vector2i)
	_assert_result("%s entrance visible alpha bounds stay inside viewport / %s入口可见alpha边界完整位于视口内" % [key, key], screen_bounds.position.x >= 0 and screen_bounds.position.y >= 0 and screen_bounds.end.x <= (context["size"] as Vector2i).x and screen_bounds.end.y <= (context["size"] as Vector2i).y and _has_changed_pixels(full, await _viewport_without_layers(context), screen_bounds), "screen_bounds=%s" % screen_bounds)
	await _capture(context, "%s_full_frame.png" % key)
	var debug := BoundsDebugOverlay.new()
	debug.z_as_relative = false
	debug.z_index = 70
	(context["world"] as Node2D).add_child(debug)
	_set_banner(context, "DEBUG / 非正式视觉：v3 socket、道路与路径轴线")
	await _capture(context, "%s_bounds_debug.png" % key)
	debug.queue_free()


func _viewport_without_layers(context: Dictionary) -> Image:
	var back: Sprite2D = context["back"] as Sprite2D
	var blend: Sprite2D = context["blend"] as Sprite2D
	var foreground: Sprite2D = context["foreground"] as Sprite2D
	back.visible = false
	blend.visible = false
	foreground.visible = false
	var image: Image = await _read_viewport(context["viewport"] as SubViewport)
	back.visible = true
	blend.visible = true
	foreground.visible = true
	await _wait_frames(4)
	return image


func _validate_resolution(context: Dictionary, key: String) -> void:
	var camera: Camera2D = context["camera"] as Camera2D
	var initial_camera_position := camera.position
	var initial_camera_zoom := camera.zoom
	for profile: EnemyProfile in [SLIME_PROFILE, SWIFT_PROFILE, DENSE_PROFILE]:
		await _validate_profile_a_and_c(context, key, profile)
	for profile: EnemyProfile in [SLIME_PROFILE, SWIFT_PROFILE, DENSE_PROFILE]:
		await _validate_crossing(context, key, profile, profile == SLIME_PROFILE)
	_assert_result("%s fixed camera does not move through A/B/C sampling / %s固定相机在A/B/C取样全程不移动" % [key, key], camera.position == initial_camera_position and camera.zoom == initial_camera_zoom)


func _validate_profile_a_and_c(context: Dictionary, key: String, profile: EnemyProfile) -> void:
	_set_banner(context, "%s A: inside cavity / %s A：洞腔内出现" % [profile.enemy_id, profile.enemy_id])
	var a_baseline: Image = await _read_viewport(context["viewport"] as SubViewport)
	var inside: Dictionary = await _spawn(context, profile, 0.0)
	var a_image: Image = await _read_viewport(context["viewport"] as SubViewport)
	var a_bounds: Rect2 = inside.get("bounds", Rect2()) as Rect2
	var outside_back: int = _changed_pixels_outside_source_alpha(a_baseline, a_image, a_bounds, _back_image, context["size"] as Vector2i)
	var visible_pixels: int = _changed_pixels(a_baseline, a_image, _world_rect_to_screen(a_bounds, context["size"] as Vector2i))
	var inside_follow: PathFollow2D = inside.get("follow") as PathFollow2D
	_assert_result("%s %s A: real actor begins inside BackInterior without top/side leak / %s %s A：真实单位在BackInterior内出现且无顶部/侧边泄漏" % [key, profile.enemy_id, key, profile.enemy_id], inside_follow != null and inside_follow.position.distance_to(PATH_START) <= 0.01 and visible_pixels > 0 and outside_back == 0, "visible=%d outside_back=%d" % [visible_pixels, outside_back])
	if key == "1536":
		_contact_images.append(a_image)
	await _capture_alias(context, key, profile.enemy_id, "A_inside", profile == SLIME_PROFILE)
	var c_progress: float = _safe_c_progress(context, inside)
	await _remove_spawn(inside)

	_set_banner(context, "%s C: fully on road / %s C：完整进入道路" % [profile.enemy_id, profile.enemy_id])
	var c_baseline: Image = await _read_viewport(context["viewport"] as SubViewport)
	var c_spawn: Dictionary = await _spawn(context, profile, c_progress)
	var c_image: Image = await _read_viewport(context["viewport"] as SubViewport)
	var c_bounds: Rect2 = c_spawn.get("bounds", Rect2()) as Rect2
	var c_follow: PathFollow2D = c_spawn.get("follow") as PathFollow2D
	var normal_pixels: int = _changed_pixels(c_baseline, c_image, _world_rect_to_screen(c_bounds, context["size"] as Vector2i))
	var foreground: Sprite2D = context["foreground"] as Sprite2D
	foreground.visible = false
	await _wait_frames(4)
	var c_no_foreground: Image = await _read_viewport(context["viewport"] as SubViewport)
	foreground.visible = true
	await _wait_frames(4)
	var full_alpha_delta: int = _changed_pixels(c_image, c_no_foreground, _world_rect_to_screen(c_bounds, context["size"] as Vector2i))
	_assert_result("%s %s C: actor fully clears foreground and remains on road center / %s %s C：单位完整离开前景壳且保持道路中轴" % [key, profile.enemy_id, key, profile.enemy_id], c_follow != null and absf(c_follow.position.x - PATH_START.x) <= 0.01 and c_bounds.position.y > ENTRY_TOP_LEFT.y + 200.0 and normal_pixels > 0 and full_alpha_delta == 0, "progress=%0.2f top=%0.2f alpha_delta=%d" % [c_progress, c_bounds.position.y, full_alpha_delta])
	_samples.append({"enemy_id": String(profile.enemy_id), "resolution": key, "A_progress": 0.0, "C_progress": c_progress, "C_visual_top_world": c_bounds.position.y})
	await _capture_alias(context, key, profile.enemy_id, "C_on_road", profile == DENSE_PROFILE)
	await _remove_spawn(c_spawn)


func _validate_crossing(context: Dictionary, key: String, profile: EnemyProfile, required_alias: bool) -> void:
	var sample: Dictionary = await _spawn(context, profile, 0.0)
	var crossing_progress := _crossing_progress(context, sample)
	var c_progress: float = _safe_c_progress(context, sample)
	await _remove_spawn(sample)
	_set_banner(context, "%s B: semantic transition / %s B：语义过渡" % [profile.enemy_id, profile.enemy_id])
	var normal_baseline: Image = await _read_viewport(context["viewport"] as SubViewport)
	var normal: Dictionary = await _spawn(context, profile, crossing_progress)
	var normal_image: Image = await _read_viewport(context["viewport"] as SubViewport)
	var bounds: Rect2 = normal.get("bounds", Rect2()) as Rect2
	var follow: PathFollow2D = normal.get("follow") as PathFollow2D
	var path: Path2D = (context["runtime"] as Ch01SceneRuntimeR4).get_path_2d()
	var actual_position: Vector2 = follow.position if follow != null else Vector2.INF
	var actual_progress: float = follow.progress if follow != null else -1.0
	var sampled_position: Vector2 = path.curve.sample_baked(crossing_progress) if path != null and path.curve != null else Vector2.INF
	await _capture_alias(context, key, profile.enemy_id, "B_crossing", required_alias)
	await _remove_spawn(normal)
	var foreground: Sprite2D = context["foreground"] as Sprite2D
	foreground.visible = false
	await _wait_frames(4)
	var negative_baseline: Image = await _read_viewport(context["viewport"] as SubViewport)
	var no_foreground: Dictionary = await _spawn(context, profile, crossing_progress)
	var negative_image: Image = await _read_viewport(context["viewport"] as SubViewport)
	var foreground_hard_overdraw: int = _changed_pixels_on_source_alpha(normal_baseline, normal_image, bounds, _foreground_image, context["size"] as Vector2i)
	var normal_actor_pixels: int = _changed_pixels(normal_baseline, normal_image, _world_rect_to_screen(bounds, context["size"] as Vector2i))
	var negative_actor_pixels: int = _changed_pixels(negative_baseline, negative_image, _world_rect_to_screen(bounds, context["size"] as Vector2i))
	var follows_axis: bool = absf(actual_position.x - PATH_START.x) <= 0.01 and actual_position.distance_to(sampled_position) <= 0.01
	var monotonic_transition: bool = actual_progress > 0.0 and actual_progress < c_progress and actual_position.y > PATH_START.y and sampled_position.y > PATH_START.y
	_assert_result("%s %s B: actor transitions downward on the entry/road axis without visible hard-shell overdraw / %s %s B：单位沿入口道路中轴向下过渡且不明显压到硬壳" % [key, profile.enemy_id, key, profile.enemy_id], follows_axis and monotonic_transition and normal_actor_pixels > 0 and foreground_hard_overdraw == 0, "progress=%0.2f actual_progress=%0.2f c_progress=%0.2f position=%s sampled=%s visible=%d foreground_hard_overdraw=%d disabled_visible=%d" % [crossing_progress, actual_progress, c_progress, actual_position, sampled_position, normal_actor_pixels, foreground_hard_overdraw, negative_actor_pixels])
	if key == "1536":
		await _capture(context, "negative_foreground_disabled.png")
	foreground.visible = true
	await _remove_spawn(no_foreground)
	await _wait_frames(4)
	_samples.append({"enemy_id": String(profile.enemy_id), "resolution": key, "B_progress": crossing_progress, "B_visual_pixels": normal_actor_pixels, "B_foreground_hard_overdraw": foreground_hard_overdraw})


func _spawn(context: Dictionary, profile: EnemyProfile, progress: float) -> Dictionary:
	var path: Path2D = (context["runtime"] as Ch01SceneRuntimeR4).get_path_2d()
	var follow := PathFollow2D.new()
	follow.name = "EntrySocketV3_%s" % profile.enemy_id
	follow.loop = false
	follow.rotates = false
	follow.z_as_relative = false
	follow.z_index = ACTORS_Z
	path.add_child(follow)
	var enemy: Node2D = profile.scene.instantiate() as Node2D
	if enemy == null or not enemy.has_method("configure_profile") or not bool(enemy.call("configure_profile", profile)):
		follow.queue_free()
		return {}
	follow.add_child(enemy)
	follow.progress = progress
	await _wait_frames(6)
	if enemy.has_method("play_idle"):
		enemy.call("play_idle")
	var sprite: AnimatedSprite2D = enemy.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	await _wait_frames(4)
	var bounds: Rect2 = _actor_bounds(enemy, sprite)
	_assert_result("%s uses no shader/material clip / %s未使用shader或材质裁切" % [profile.enemy_id, profile.enemy_id], sprite != null and sprite.material == null)
	return {"follow": follow, "enemy": enemy, "sprite": sprite, "bounds": bounds}


func _crossing_progress(context: Dictionary, sample: Dictionary) -> float:
	var path: Path2D = (context["runtime"] as Ch01SceneRuntimeR4).get_path_2d()
	var foreground_bounds := _alpha_bounds(_foreground_image, Rect2i(Vector2i.ZERO, _foreground_image.get_size()))
	var follow: PathFollow2D = sample.get("follow") as PathFollow2D
	var actor_bounds: Rect2 = sample.get("bounds", Rect2()) as Rect2
	var actor_center_offset_y: float = actor_bounds.get_center().y - follow.position.y
	var shell_lower_y: float = ENTRY_TOP_LEFT.y + float(foreground_bounds.end.y - 1)
	var root_y: float = maxf(PATH_START.y, shell_lower_y - actor_center_offset_y)
	return path.curve.get_closest_offset(Vector2(PATH_START.x, root_y))


func _safe_c_progress(context: Dictionary, sample: Dictionary) -> float:
	var follow: PathFollow2D = sample.get("follow") as PathFollow2D
	var bounds: Rect2 = sample.get("bounds", Rect2()) as Rect2
	var path: Path2D = (context["runtime"] as Ch01SceneRuntimeR4).get_path_2d()
	var top_offset: float = bounds.position.y - follow.position.y if follow != null else 0.0
	var first_safe_root_y: float = ENTRY_TOP_LEFT.y + 200.0 - top_offset + 1.0
	return path.curve.get_closest_offset(Vector2(PATH_START.x, first_safe_root_y))


func _actor_bounds(enemy: Node2D, sprite: AnimatedSprite2D) -> Rect2:
	if enemy == null or sprite == null or sprite.sprite_frames == null:
		return Rect2()
	var texture: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var atlas: AtlasTexture = texture as AtlasTexture
	if atlas == null or atlas.atlas == null:
		return Rect2()
	var region := Rect2i(Vector2i(atlas.region.position), Vector2i(atlas.region.size))
	var bounds := _alpha_bounds(atlas.atlas.get_image(), region)
	var scale: Vector2 = enemy.global_transform.get_scale() * sprite.scale
	var frame_origin: Vector2 = Vector2(bounds.position - region.position) - Vector2(region.size) * 0.5
	var world_pos: Vector2 = enemy.global_position + sprite.position * enemy.global_transform.get_scale() + frame_origin * scale
	return Rect2(world_pos, Vector2(bounds.size) * scale.abs())


func _alpha_bounds(image: Image, region: Rect2i) -> Rect2i:
	var min_x := region.end.x
	var min_y := region.end.y
	var max_x := region.position.x - 1
	var max_y := region.position.y - 1
	for y: int in range(region.position.y, region.end.y):
		for x: int in range(region.position.x, region.end.x):
			if image.get_pixel(x, y).a > ALPHA_THRESHOLD:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	return Rect2i(Vector2i(min_x, min_y), Vector2i(maxi(0, max_x - min_x + 1), maxi(0, max_y - min_y + 1)))


func _entry_alpha_bounds_world() -> Rect2:
	var bounds := Rect2()
	for image: Image in [_back_image, _foreground_image, _socket_blend_image]:
		var local := _alpha_bounds(image, Rect2i(Vector2i.ZERO, image.get_size()))
		var world := Rect2(ENTRY_TOP_LEFT + Vector2(local.position), Vector2(local.size))
		bounds = world if bounds.size == Vector2.ZERO else bounds.merge(world)
	return bounds


func _changed_pixels_outside_source_alpha(before: Image, after: Image, world_bounds: Rect2, source: Image, viewport_size: Vector2i) -> int:
	var rect := _world_rect_to_screen(world_bounds.grow(2.0), viewport_size).intersection(Rect2i(Vector2i.ZERO, viewport_size))
	var factor := _viewport_factor(viewport_size)
	var count := 0
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if _pixel_changed(before.get_pixel(x, y), after.get_pixel(x, y)):
				var local := Vector2((float(x) + 0.5) / factor, (float(y) + 0.5) / factor) - ENTRY_TOP_LEFT
				var pixel := Vector2i(floori(local.x), floori(local.y))
				if pixel.x < 0 or pixel.y < 0 or pixel.x >= source.get_width() or pixel.y >= source.get_height() or source.get_pixelv(pixel).a <= 0.0:
					count += 1
	return count


func _changed_pixels_on_source_alpha(left: Image, right: Image, world_bounds: Rect2, source: Image, viewport_size: Vector2i) -> int:
	var rect := _world_rect_to_screen(world_bounds.grow(2.0), viewport_size).intersection(Rect2i(Vector2i.ZERO, viewport_size))
	var factor := _viewport_factor(viewport_size)
	var count := 0
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if not _pixel_changed(left.get_pixel(x, y), right.get_pixel(x, y)):
				continue
			var local := Vector2((float(x) + 0.5) / factor, (float(y) + 0.5) / factor) - ENTRY_TOP_LEFT
			var pixel := Vector2i(floori(local.x), floori(local.y))
			if pixel.x >= 0 and pixel.y >= 0 and pixel.x < source.get_width() and pixel.y < source.get_height() and source.get_pixelv(pixel).a > 0.0:
				count += 1
	return count


func _has_changed_pixels(left: Image, right: Image, rect: Rect2i) -> bool:
	return _changed_pixels(left, right, rect) > 0


func _changed_pixels(left: Image, right: Image, rect: Rect2i) -> int:
	var bounded := rect.intersection(Rect2i(Vector2i.ZERO, left.get_size()))
	var count := 0
	for y: int in range(bounded.position.y, bounded.end.y):
		for x: int in range(bounded.position.x, bounded.end.x):
			if _pixel_changed(left.get_pixel(x, y), right.get_pixel(x, y)):
				count += 1
	return count


func _pixel_changed(left: Color, right: Color) -> bool:
	return absf(left.r - right.r) + absf(left.g - right.g) + absf(left.b - right.b) + absf(left.a - right.a) > 0.14


func _capture_alias(context: Dictionary, key: String, enemy_id: StringName, stage: String, required: bool) -> void:
	var detailed := "%s_%s_%s.png" % [key, enemy_id, stage]
	await _capture(context, detailed)
	if not required:
		return
	var alias := "%s_%s.png" % [key, stage]
	var source_path := _output_dir.path_join(detailed)
	var target_path := _output_dir.path_join(alias)
	var copied := DirAccess.copy_absolute(source_path, target_path) == OK
	var image: Image = Image.load_from_file(target_path) if copied else Image.new()
	_assert_result("Required real viewport %s is saved and re-read / 必需真实视口%s已保存并回读" % [alias, alias], copied and _valid_image(image, context["size"] as Vector2i) and FileAccess.get_file_as_bytes(target_path).size() > 1000)
	if copied:
		_screenshots.append({"file": alias, "path": target_path, "sha256": FileAccess.get_sha256(target_path), "runtime_viewport": true, "size": [image.get_width(), image.get_height()]})


func _capture(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	var image: Image = await _read_viewport(viewport)
	var path := _output_dir.path_join(filename)
	var saved := _valid_image(image, viewport.size) and image.save_png(path) == OK and FileAccess.file_exists(path)
	var reread: Image = Image.load_from_file(path) if saved else Image.new()
	var valid := saved and _valid_image(reread, viewport.size) and FileAccess.get_file_as_bytes(path).size() > 1000
	_assert_result("Real Godot viewport saves %s / 真实Godot视口保存%s" % [filename, filename], valid, path)
	if valid:
		_screenshots.append({"file": filename, "path": path, "sha256": FileAccess.get_sha256(path), "runtime_viewport": true, "size": [viewport.size.x, viewport.size.y]})


func _write_contact_sheet() -> void:
	if _contact_images.size() != 3:
		_assert_result("Three-profile contact sheet has all A-stage real viewports / 三类敌人联系表含全部A阶段真实视口", false)
		return
	var source_size := _contact_images[0].get_size()
	var sheet := Image.create(source_size.x, source_size.y * 3, false, Image.FORMAT_RGBA8)
	for index: int in _contact_images.size():
		sheet.blit_rect(_contact_images[index], Rect2i(Vector2i.ZERO, source_size), Vector2i(0, source_size.y * index))
	var path := _output_dir.path_join("three_enemy_contact_sheet_debug.png")
	var saved := sheet.save_png(path) == OK
	var reread := Image.load_from_file(path) if saved else Image.new()
	_assert_result("NON-FINAL debug contact sheet saves three real viewport captures / 非正式调试联系表保存三张真实视口捕获", saved and not reread.is_empty() and reread.get_size() == Vector2i(source_size.x, source_size.y * 3))


func _remove_spawn(spawn: Dictionary) -> void:
	var follow: PathFollow2D = spawn.get("follow") as PathFollow2D
	if follow != null and is_instance_valid(follow):
		follow.queue_free()
	await _wait_frames(4)


func _set_banner(context: Dictionary, value: String) -> void:
	var banner: EvidenceBanner = context["banner"] as EvidenceBanner
	if banner != null:
		banner.set_text(value)


func _read_viewport(viewport: SubViewport) -> Image:
	await _wait_frames(6)
	var texture: Texture2D = viewport.get_texture() if viewport != null else null
	return texture.get_image() if texture != null else Image.new()


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(3)


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _viewport_factor(size: Vector2i) -> float:
	return minf(float(size.x) / CANVAS_SIZE.x, float(size.y) / CANVAS_SIZE.y)


func _world_rect_to_screen(world_rect: Rect2, size: Vector2i) -> Rect2i:
	var factor := _viewport_factor(size)
	return Rect2i(world_rect.position * factor, world_rect.size * factor)


func _valid_image(image: Image, expected: Vector2i) -> bool:
	return image != null and not image.is_empty() and image.get_size() == expected


func _verify_required_screenshots() -> bool:
	for filename: String in REQUIRED_SCREENSHOTS:
		var path := _output_dir.path_join(filename)
		var image := Image.load_from_file(path)
		if not FileAccess.file_exists(path) or image == null or image.is_empty() or FileAccess.get_file_as_bytes(path).size() <= 1000:
			return false
	return true


func _configure_output_directory() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			_output_dir = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges().simplify_path()
	var available := not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK and DirAccess.dir_exists_absolute(_output_dir)
	_assert_result("Stable v3 evidence directory is writable / 稳定v3证据目录可写", available, _output_dir)
	return available


func _write_evidence() -> bool:
	if _output_dir.is_empty():
		return false
	var payload := {"task_id": "CH01-ENTRY-V3-SEMANTIC-ORACLE-02-ISOLATED", "status": "independently_verified" if _failures == 0 else "failed", "tests": _tests, "passes": _passes, "failures": _failures, "entry_world_transform": {"top_left": [722, 66], "spawn_anchor_local": [128, 112], "spawn_anchor_world": [850, 178], "socket_axis_world_x": 850}, "z_contract": {"back": BACK_Z, "socket_blend": SOCKET_BLEND_Z, "actors": ACTORS_Z, "foreground": FOREGROUND_Z}, "samples": _samples, "screenshots": _screenshots, "results": _results, "proves": ["The isolated v3 scene uses real R4 Path2D and real EnemyProfile actor scenes with static BackInterior < Actors < ForegroundShell z ordering.", "A proves the actor starts on the cavity axis within BackInterior support; B proves a monotonic downward transition on the shared entry/road axis without visible hard-shell overdraw; C proves the actor has left the cavity and is on the road center.", "ForegroundShell still exists in the stack, but non-zero actor occlusion by the shell is no longer a pass requirement."], "does_not_prove": ["Formal art final, blocker semantics, normal-speed player feel, balance, semantic review, or user acceptance."]}
	var json_ok := _write_text(_output_dir.path_join("results.json"), JSON.stringify(payload, "  "))
	var review := "# CH01 Entry Socket v3 Runtime Verify 01 / 入口静态前后景独立运行验证01\n\n"
	review += "- Status / 状态: `%d/%d PASS`; independent isolated runtime evidence only.\n" % [_passes, _tests]
	review += "- Transform / 变换: top-left `(722,66)` + spawn anchor `(128,112)` = real R4 Path2D start `(850,178)`; socket/road/path axis error is `0px`.\n"
	review += "- Static stack / 静态层级: R4 road -> BackInterior z=44 and SocketBlend z=44 -> Actors z=45 -> ForegroundShell z=50. No shader, dynamic release line, dynamic z switch, visibility threshold, second path, or camera motion is used.\n"
	review += "- A / 洞内: actor pixel diffs are constrained to BackInterior alpha support. B / 过渡: the actor moves monotonically down the shared entry/road axis and visible actor pixels do not overdraw ForegroundShell hard alpha support. C / 道路: once actor alpha bounds clear the cavity, the actor is visible on the road center.\n"
	review += "- Oracle update / 判据更新: non-zero ForegroundShell occlusion is intentionally not required after user confirmation for the current 50% enemy scale.\n"
	review += "- PASS proves / 通过证明: current semantic entry behavior with the real R4 path and all three current EnemyProfile visuals in the isolated scene.\n"
	review += "- Does not prove / 不证明: formal Demo integration, final art, final blocker behavior, balance, player feel, semantic review, or user acceptance. Historical enemy Image.load_from_file warning remains outside this task.\n"
	var review_ok := _write_text(_output_dir.path_join("review.md"), review)
	var lines := _log_lines.duplicate()
	lines.append("SUMMARY tests=%d pass=%d fail=%d screenshots=%d" % [_tests, _passes, _failures, _screenshots.size()])
	var log_ok := _write_text(_output_dir.path_join("command_log.txt"), "\n".join(lines))
	return json_ok and review_ok and log_ok


func _write_text(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size() > 0


func _assert_result(name: String, passed: bool, detail: String = "") -> void:
	_tests += 1
	if passed:
		_passes += 1
	else:
		_failures += 1
	_results.append({"name": name, "passed": passed, "detail": detail})
	_log_lines.append("[%s] %s%s" % ["PASS" if passed else "FAIL", name, " :: " + detail if not detail.is_empty() else ""])
	print("%s %s%s" % ["PASS" if passed else "FAIL", name, " :: " + detail if not detail.is_empty() else ""])

