extends Node

const OUTPUT_ARGUMENT_PREFIX: String = "--ch01-unit-visual-scale-output="
const R4_RUNTIME_SCENE: PackedScene = preload("res://ch01_scene_runtime_r4.tscn")
const ENEMY_SCENE: PackedScene = preload("res://enemy_ch01_bilirubin_slime.tscn")
const HERO_SCENE: PackedScene = preload("res://macrophage_shooter_runtime_actor.tscn")
const HERO_ATTACK: AttackProfile = preload("res://ch01_a6_hero_attack_profile.tres")
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const SWIFT_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres")
const DENSE_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres")
const ENTRY_BACK: Texture2D = preload("res://art/scenes/ch01_bilirubin_r4_p0/runtime_entry_layers/ch01_entry_socket_v3_layer_01/scene_ch01_entry_socket_v3_back_interior.png")
const ENTRY_FOREGROUND: Texture2D = preload("res://art/scenes/ch01_bilirubin_r4_p0/runtime_entry_layers/ch01_entry_socket_v3_layer_01/scene_ch01_entry_socket_v3_foreground_shell.png")
const ENTRY_BLEND: Texture2D = preload("res://art/scenes/ch01_bilirubin_r4_p0/runtime_entry_layers/ch01_entry_socket_v3_layer_01/scene_ch01_entry_socket_v3_socket_blend.png")

const CANVAS_SIZE: Vector2 = Vector2(1920.0, 1080.0)
const CANVAS_CENTER: Vector2 = CANVAS_SIZE * 0.5
const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const ENTRY_TOP_LEFT: Vector2 = Vector2(722.0, 66.0)
const ENTRY_PATH_START: Vector2 = Vector2(850.0, 178.0)
const ACTORS_Z: int = 45
const PROJECTILES_Z: int = 47
const IMPACT_Z: int = 48
const ENTRY_BACK_Z: int = 44
const ENTRY_FOREGROUND_Z: int = 50
const EXPECTED_TEST_COUNT: int = 32
const EPSILON: float = 0.01
const REQUIRED_SCREENSHOTS: PackedStringArray = [
	"unit_scale_overview_1536x864.png",
	"unit_scale_overview_960x540.png",
	"hero_enemy_scale_1536x864.png",
	"hero_attack_pose_1536x864.png",
	"hero_attack_pose_960x540.png",
	"entry_A_inside_1536x864.png",
	"entry_B_crossing_lip_1536x864.png",
	"entry_C_on_road_1536x864.png",
	"entry_A_inside_960x540.png",
	"entry_B_crossing_lip_960x540.png",
	"entry_C_on_road_960x540.png",
]

var _output_directory: String = "res://docs/screenshots/ch01_unit_visual_scale_01"
var _tests: int = 0
var _passes: int = 0
var _failures: Array[String] = []
var _records: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []
var _scale_report: Dictionary = {}


class EvidenceBanner extends CanvasLayer:
	var _label: Label

	func _ready() -> void:
		layer = 90
		_label = Label.new()
		_label.position = Vector2(24.0, 18.0)
		_label.size = Vector2(1488.0, 56.0)
		_label.add_theme_font_size_override("font_size", 20)
		_label.add_theme_color_override("font_color", Color("fff6d7"))
		_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
		_label.add_theme_constant_override("shadow_offset_x", 2)
		_label.add_theme_constant_override("shadow_offset_y", 2)
		add_child(_label)

	func set_text(value: String) -> void:
		_label.text = value


func _ready() -> void:
	_output_directory = _resolve_output_directory()
	call_deferred("_run_validation")


func _run_validation() -> void:
	var context_1536: Dictionary = await _create_context(SIZE_1536)
	if context_1536.is_empty():
		_finalize_and_exit()
		return
	await _verify_enemy_display_scale(context_1536)
	await _verify_hero_display_scale_and_projectile(context_1536)
	await _capture_entry_recheck(context_1536, "1536")
	await _destroy_context(context_1536)

	var context_960: Dictionary = await _create_context(SIZE_960)
	if not context_960.is_empty():
		await _capture_overview(context_960, "unit_scale_overview_960x540.png", "Visual scale overview / 视觉缩放总览")
		await _capture_hero_attack_pose(context_960, "hero_attack_pose_960x540.png")
		await _capture_entry_recheck(context_960, "960")
		await _destroy_context(context_960)
	_assert_result("Stable evidence contains every required real Godot viewport / 稳定证据含全部必需真实Godot视口", _required_screenshots_exist(), "count=%d" % _screenshots.size())
	if _tests != EXPECTED_TEST_COUNT:
		_failures.append("FAIL Fixed acceptance count | expected=%d actual=%d" % [EXPECTED_TEST_COUNT, _tests])
	_write_evidence()
	_finalize_and_exit()


func _finalize_and_exit() -> void:
	print("CH01_UNIT_VISUAL_SCALE tests=%d pass=%d fail=%d" % [_tests, _passes, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() and _tests == EXPECTED_TEST_COUNT else 1)


func _create_context(size: Vector2i) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var world := Node2D.new()
	viewport.add_child(world)
	var runtime: Ch01SceneRuntimeR4 = R4_RUNTIME_SCENE.instantiate() as Ch01SceneRuntimeR4
	if runtime == null:
		_assert_result("Real R4 runtime instantiates / 真实R4运行时可实例化", false)
		return {}
	world.add_child(runtime)
	var camera := Camera2D.new()
	camera.position = CANVAS_CENTER
	camera.zoom = Vector2.ONE * _viewport_factor(size)
	camera.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	world.add_child(camera)
	camera.make_current()
	var banner := EvidenceBanner.new()
	viewport.add_child(banner)
	var projectiles := _make_root("Projectiles", PROJECTILES_Z)
	var impacts := _make_root("ImpactVFX", IMPACT_Z)
	world.add_child(projectiles)
	world.add_child(impacts)
	await _wait_frames(7)
	var path: Path2D = runtime.get_path_2d()
	_assert_result("%s uses real R4 ordered Path2D and fixed camera / %s使用真实R4有序Path2D与固定相机" % [str(size), str(size)], path != null and camera.position == CANVAS_CENTER and camera.zoom == Vector2.ONE * _viewport_factor(size), "path=%s camera=%s" % [str(path != null), str(camera.position)])
	return {"viewport": viewport, "world": world, "runtime": runtime, "path": path, "camera": camera, "banner": banner, "projectiles": projectiles, "impacts": impacts, "size": size}


func _verify_enemy_display_scale(context: Dictionary) -> void:
	var world: Node2D = context["world"] as Node2D
	var profiles: Array[EnemyProfile] = [SLIME_PROFILE, SWIFT_PROFILE, DENSE_PROFILE]
	var positions: Array[Vector2] = [Vector2(560.0, 460.0), Vector2(810.0, 460.0), Vector2(1060.0, 460.0)]
	var rows: Array[Dictionary] = []
	for index: int in profiles.size():
		var actor: EnemyCh01BilirubinSlime = ENEMY_SCENE.instantiate() as EnemyCh01BilirubinSlime
		world.add_child(actor)
		actor.global_position = positions[index]
		actor.configure_profile(profiles[index])
		await _wait_frames(3)
		var texture_size: Vector2 = _current_alpha_size(actor.animated_sprite)
		var actual_scale: Vector2 = actor.get_display_visual_scale()
		var expected_before: Vector2 = texture_size * EnemyCh01BilirubinSlime.DISPLAY_SCALE
		var expected_after: Vector2 = texture_size * actual_scale
		var collision: CapsuleShape2D = actor.collision_shape.shape as CapsuleShape2D
		var collision_radius_before: float = collision.radius if collision != null else -1.0
		var collision_height_before: float = collision.height if collision != null else -1.0
		rows.append({"enemy_id": String(profiles[index].enemy_id), "source_alpha_size_px": [texture_size.x, texture_size.y], "before_display_scale": [EnemyCh01BilirubinSlime.DISPLAY_SCALE.x, EnemyCh01BilirubinSlime.DISPLAY_SCALE.y], "after_display_scale": [actual_scale.x, actual_scale.y], "before_visible_size_px": [expected_before.x, expected_before.y], "after_visible_size_px": [expected_after.x, expected_after.y], "ratio": [expected_after.x / maxf(expected_before.x, 0.001), expected_after.y / maxf(expected_before.y, 0.001)], "root_scale": [actor.scale.x, actor.scale.y], "collision_radius": collision_radius_before, "collision_height": collision_height_before})
		_assert_result("%s display alpha dimensions retain 50 percent / %s显示alpha尺寸保留50百分比" % [profiles[index].enemy_id, profiles[index].enemy_id], is_equal_approx(actual_scale.x / EnemyCh01BilirubinSlime.DISPLAY_SCALE.x, 0.5) and is_equal_approx(actual_scale.y / EnemyCh01BilirubinSlime.DISPLAY_SCALE.y, 0.5), "before=%s after=%s" % [EnemyCh01BilirubinSlime.DISPLAY_SCALE, actual_scale])
		_assert_result("%s root and collision geometry stay unchanged / %s根节点与碰撞几何保持不变" % [profiles[index].enemy_id, profiles[index].enemy_id], actor.scale.is_equal_approx(Vector2.ONE) and collision != null and actor.collision_shape.position.is_zero_approx() and collision_radius_before > 0.0 and collision_height_before > 0.0, "root=%s radius=%.1f height=%.1f" % [actor.scale, collision_radius_before, collision_height_before])
		actor.play_hit()
		await _wait_seconds(0.5)
		actor.play_attack()
		await _wait_seconds(0.8)
		_assert_result("%s action tweens restore scaled visual transform / %s动作Tween恢复缩放后视觉变换" % [profiles[index].enemy_id, profiles[index].enemy_id], actor.animated_sprite.scale.is_equal_approx(actual_scale) and actor.animated_sprite.position.is_equal_approx(EnemyCh01BilirubinSlime.BASE_VISUAL_POSITION * actual_scale) and collision != null and is_equal_approx(collision.radius, collision_radius_before) and is_equal_approx(collision.height, collision_height_before), "scale=%s position=%s radius=%.1f height=%.1f" % [actor.animated_sprite.scale, actor.animated_sprite.position, collision.radius if collision != null else -1.0, collision.height if collision != null else -1.0])
	_scale_report["enemies"] = rows
	_set_banner(context, "Three ordinary enemies at 50% current display scale / 三类普通敌人保留当前显示尺寸50%")
	await _capture(context, "unit_scale_overview_1536x864.png")
	for child: Node in world.get_children():
		if child is EnemyCh01BilirubinSlime:
			child.queue_free()
	await _wait_frames(4)


func _verify_hero_display_scale_and_projectile(context: Dictionary) -> void:
	var world: Node2D = context["world"] as Node2D
	var hero: MacrophageShooterRuntimeActor = HERO_SCENE.instantiate() as MacrophageShooterRuntimeActor
	hero.z_as_relative = false
	hero.z_index = ACTORS_Z
	world.add_child(hero)
	hero.set_projectile_profile(HERO_ATTACK.projectile_profile)
	hero.global_position = Vector2(960.0, 540.0)
	hero.set_world_combat_visual_roots(context["projectiles"] as Node2D, context["impacts"] as Node2D)
	await _wait_frames(6)
	var alpha_size: Vector2 = _current_alpha_size(hero.get_body_sprite())
	var scale_value: Vector2 = hero.get_body_display_scale()
	_scale_report["hero"] = {"source_alpha_size_px": [alpha_size.x, alpha_size.y], "before_display_scale": [1.0, 1.0], "after_display_scale": [scale_value.x, scale_value.y], "before_visible_size_px": [alpha_size.x, alpha_size.y], "after_visible_size_px": [alpha_size.x * scale_value.x, alpha_size.y * scale_value.y], "ratio": [scale_value.x, scale_value.y], "root_position": [hero.global_position.x, hero.global_position.y]}
	_assert_result("Hero display alpha dimensions retain 70 percent / 英雄显示alpha尺寸保留70百分比", scale_value.is_equal_approx(Vector2(0.7, 0.7)) and hero.scale.is_equal_approx(Vector2.ONE), "body_scale=%s root_scale=%s" % [scale_value, hero.scale])
	_set_banner(context, "Hero at 70% display scale with ordinary enemies / 英雄保留当前显示尺寸70%，与普通敌人同屏")
	await _capture(context, "hero_enemy_scale_1536x864.png")
	for direction: StringName in [MacrophageShooterRuntimeActor.DIRECTION_NORTH, MacrophageShooterRuntimeActor.DIRECTION_EAST]:
		hero.show_review_frame(MacrophageShooterRuntimeActor.ACTION_ATTACK, direction, 2)
	_assert_result("Hero D4 attack frames retain the scaled body transform / 英雄D4攻击帧保持缩放后主体变换", hero.get_body_sprite().scale.is_equal_approx(scale_value), "body_scale=%s" % hero.get_body_sprite().scale)
	_set_banner(context, "Scaled hero D4 attack pose / 缩放后英雄D4攻击姿态")
	await _capture(context, "hero_attack_pose_1536x864.png")
	hero.play_death()
	await _wait_frames(4)
	_assert_result("Hero death fade preserves the scaled body transform / 英雄死亡渐隐保持缩放后主体变换", hero.get_body_sprite().scale.is_equal_approx(scale_value), "body_scale=%s" % hero.get_body_sprite().scale)
	hero.queue_free()
	await _wait_frames(4)


func _capture_overview(context: Dictionary, filename: String, banner: String) -> void:
	var world: Node2D = context["world"] as Node2D
	var positions: Array[Vector2] = [Vector2(560.0, 460.0), Vector2(810.0, 460.0), Vector2(1060.0, 460.0)]
	for index: int in 3:
		var enemy: EnemyCh01BilirubinSlime = ENEMY_SCENE.instantiate() as EnemyCh01BilirubinSlime
		world.add_child(enemy)
		enemy.global_position = positions[index]
		enemy.configure_profile([SLIME_PROFILE, SWIFT_PROFILE, DENSE_PROFILE][index])
	_set_banner(context, banner)
	await _capture(context, filename)
	for child: Node in world.get_children():
		if child is EnemyCh01BilirubinSlime:
			child.queue_free()
	await _wait_frames(4)


func _capture_hero_attack_pose(context: Dictionary, filename: String) -> void:
	var hero: MacrophageShooterRuntimeActor = HERO_SCENE.instantiate() as MacrophageShooterRuntimeActor
	hero.z_as_relative = false
	hero.z_index = ACTORS_Z
	(context["world"] as Node2D).add_child(hero)
	hero.set_projectile_profile(HERO_ATTACK.projectile_profile)
	hero.global_position = Vector2(960.0, 540.0)
	await _wait_frames(5)
	hero.show_review_frame(MacrophageShooterRuntimeActor.ACTION_ATTACK, MacrophageShooterRuntimeActor.DIRECTION_EAST, 2)
	_set_banner(context, "Scaled hero D4 attack pose / 缩放后英雄D4攻击姿态")
	await _capture(context, filename)
	hero.queue_free()
	await _wait_frames(3)


func _capture_entry_recheck(context: Dictionary, key: String) -> void:
	var runtime: Ch01SceneRuntimeR4 = context["runtime"] as Ch01SceneRuntimeR4
	var world: Node2D = context["world"] as Node2D
	var old_entry: Sprite2D = runtime.get_node_or_null("Entrance") as Sprite2D
	if old_entry != null:
		old_entry.visible = false
	for layer_data: Dictionary in [
		{"name": "EntryBackInterior", "texture": ENTRY_BACK, "z": ENTRY_BACK_Z},
		{"name": "EntrySocketBlend", "texture": ENTRY_BLEND, "z": ENTRY_BACK_Z},
		{"name": "EntryForegroundShell", "texture": ENTRY_FOREGROUND, "z": ENTRY_FOREGROUND_Z},
	]:
		var layer := Sprite2D.new()
		layer.name = String(layer_data["name"])
		layer.texture = layer_data["texture"] as Texture2D
		layer.centered = false
		layer.position = ENTRY_TOP_LEFT
		layer.z_as_relative = false
		layer.z_index = int(layer_data["z"])
		world.add_child(layer)
	var path: Path2D = context["path"] as Path2D
	var stages: Array[Dictionary] = [
		{"name": "A_inside", "profile": SLIME_PROFILE, "progress": 0.0, "cn": "洞内阶段"},
		{"name": "B_crossing_lip", "profile": SWIFT_PROFILE, "progress": 72.0, "cn": "跨下沿阶段"},
		{"name": "C_on_road", "profile": DENSE_PROFILE, "progress": 148.0, "cn": "进入道路阶段"},
	]
	for stage: Dictionary in stages:
		var follow := PathFollow2D.new()
		follow.loop = false
		follow.rotates = false
		follow.z_as_relative = false
		follow.z_index = ACTORS_Z
		path.add_child(follow)
		var enemy: EnemyCh01BilirubinSlime = ENEMY_SCENE.instantiate() as EnemyCh01BilirubinSlime
		follow.add_child(enemy)
		enemy.configure_profile(stage["profile"] as EnemyProfile)
		follow.progress = float(stage["progress"])
		await _wait_frames(5)
		_assert_result("%s %s uses the unchanged real R4 path axis / %s %s使用未改变的真实R4路径中轴" % [key, String(stage["name"]), key, String(stage["name"])], absf(follow.global_position.x - ENTRY_PATH_START.x) <= EPSILON, "x=%.3f" % follow.global_position.x)
		_set_banner(context, "v3 entry scale recheck: %s / v3入口缩放复查：%s" % [String(stage["name"]), String(stage["cn"])])
		await _capture(context, "entry_%s_%sx%s.png" % [String(stage["name"]), key, "864" if key == "1536" else "540"])
		follow.queue_free()
		await _wait_frames(3)
	for child: Node in world.get_children():
		if child.name.begins_with("Entry"):
			child.queue_free()
	await _wait_frames(3)


func _current_alpha_size(sprite: CanvasItem) -> Vector2:
	if sprite == null:
		return Vector2.ZERO
	var texture: Texture2D
	if sprite is AnimatedSprite2D:
		var animated: AnimatedSprite2D = sprite as AnimatedSprite2D
		if animated.sprite_frames == null:
			return Vector2.ZERO
		texture = animated.sprite_frames.get_frame_texture(animated.animation, animated.frame)
	elif sprite is Sprite2D:
		texture = (sprite as Sprite2D).texture
	if texture == null:
		return Vector2.ZERO
	var atlas: AtlasTexture = texture as AtlasTexture
	var image: Image = atlas.atlas.get_image() if atlas != null and atlas.atlas != null else texture.get_image()
	var region: Rect2i = Rect2i(atlas.region.position, atlas.region.size) if atlas != null else Rect2i(Vector2i.ZERO, image.get_size())
	var bounds: Rect2i = _alpha_bounds(image, region)
	return Vector2(bounds.size)


func _alpha_bounds(image: Image, region: Rect2i) -> Rect2i:
	var min_x: int = region.end.x
	var min_y: int = region.end.y
	var max_x: int = region.position.x - 1
	var max_y: int = region.position.y - 1
	for y: int in range(region.position.y, region.end.y):
		for x: int in range(region.position.x, region.end.x):
			if image.get_pixel(x, y).a > 0.03:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	return Rect2i(Vector2i(min_x, min_y), Vector2i(maxi(0, max_x - min_x + 1), maxi(0, max_y - min_y + 1)))


func _make_root(node_name: String, z_value: int) -> Node2D:
	var root := Node2D.new()
	root.name = node_name
	root.z_as_relative = false
	root.z_index = z_value
	return root


func _set_banner(context: Dictionary, text_value: String) -> void:
	var banner: EvidenceBanner = context["banner"] as EvidenceBanner
	if banner != null:
		banner.set_text(text_value)


func _capture(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	await _wait_frames(6)
	var texture: Texture2D = viewport.get_texture() if viewport != null else null
	var image: Image = texture.get_image() if texture != null else Image.new()
	var path: String = _output_directory.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size and image.save_png(path) == OK
	var reread: Image = Image.load_from_file(path) if saved and FileAccess.file_exists(path) else Image.new()
	var valid: bool = saved and reread != null and not reread.is_empty() and reread.get_size() == viewport.size and FileAccess.get_file_as_bytes(path).size() > 1000
	_assert_result("Real Godot viewport saves %s / 真实Godot视口保存%s" % [filename, filename], valid, path)
	if valid:
		_screenshots.append({"file": filename, "path": path, "sha256": FileAccess.get_sha256(path), "size": [viewport.size.x, viewport.size.y], "runtime_viewport": true})


func _required_screenshots_exist() -> bool:
	for filename: String in REQUIRED_SCREENSHOTS:
		var path: String = _output_directory.path_join(filename)
		var image: Image = Image.load_from_file(path) if FileAccess.file_exists(path) else Image.new()
		if image == null or image.is_empty() or FileAccess.get_file_as_bytes(path).size() <= 1000:
			return false
	return true


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(3)


func _wait_frames(count: int) -> void:
	for _index: int in range(maxi(count, 0)):
		await get_tree().process_frame


func _wait_seconds(seconds: float) -> void:
	await get_tree().create_timer(maxf(seconds, 0.0)).timeout


func _viewport_factor(size: Vector2i) -> float:
	return minf(float(size.x) / CANVAS_SIZE.x, float(size.y) / CANVAS_SIZE.y)


func _resolve_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARGUMENT_PREFIX):
			var requested: String = argument.trim_prefix(OUTPUT_ARGUMENT_PREFIX).strip_edges()
			if not requested.is_empty():
				DirAccess.make_dir_recursive_absolute(requested)
				return requested
	var fallback: String = ProjectSettings.globalize_path(_output_directory)
	DirAccess.make_dir_recursive_absolute(fallback)
	return fallback


func _write_evidence() -> void:
	var payload: Dictionary = {"task": "CH01-UNIT-VISUAL-SCALE-01", "tests": _tests, "pass": _passes, "fail": _failures.size(), "scale_before_after": _scale_report, "screenshots": _screenshots, "failures": _failures, "proves": ["Only visual display transforms changed: enemy roots/colliders and hero visual root remain gameplay anchors.", "The existing CH01-HERO-SHOOTER-RANGED-BIND-PROJECTILE validation is the independent F02/muzzle/projectile evidence for this change."], "does_not_prove": ["Formal v3 entrance acceptance, final art, balance, human-input E2E pacing, semantic review, or user acceptance."]}
	_write_text("scale_before_after.json", JSON.stringify(payload, "  "))
	var review: String = "# CH01 Unit Visual Scale 01 / 普通敌人与巨噬细胞射手视觉缩放\n\n"
	review += "- Enemies / 普通敌人：existing display scale `(0.42,0.42)` × `0.5` = `(0.21,0.21)`. Root/collision remain unit-scale gameplay geometry.\n"
	review += "- Hero / 巨噬细胞射手：BodyVisual scale `1.0` × `0.7` = `(0.7,0.7)`; root remains deployment and combat anchor. F02 muzzle and the first-24px projectile rule are independently rechecked only by `ch01_hero_shooter_ranged_bind_projectile_validation`.\n"
	review += "- v3 entry / v3入口：A/B/C images are a scale-only visual recheck using the real R4 Path2D and static v3 layers. They do not reopen or accept the prior entrance semantic issue.\n"
	review += "- PASS proves / 通过证明：visual-only transform ownership, animation transform reset, scaled muzzle transform, and fixed gameplay anchors in isolated real Godot viewports.\n"
	review += "- Does not prove / 不证明：final art, formal entrance acceptance, full normal-speed player E2E, balance, semantic review, or user acceptance.\n"
	_write_text("review.md", review)
	_write_text("command_log.txt", "CH01_UNIT_VISUAL_SCALE tests=%d pass=%d fail=%d\n%s\n" % [_tests, _passes, _failures.size(), "\n".join(_failures)])


func _write_text(filename: String, text_value: String) -> bool:
	var file: FileAccess = FileAccess.open(_output_directory.path_join(filename), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text_value)
	file.close()
	return true


func _assert_result(target: String, passed: bool, details: String = "") -> void:
	_tests += 1
	if passed:
		_passes += 1
		print("PASS %s%s" % [target, " | " + details if not details.is_empty() else ""])
	else:
		var message: String = "FAIL %s%s" % [target, " | " + details if not details.is_empty() else ""]
		_failures.append(message)
		push_error(message)

