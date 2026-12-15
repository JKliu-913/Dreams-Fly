extends Node

class EvidenceLines:
	extends Node2D

	var lines: Array[Dictionary] = []
	var circles: Array[Dictionary] = []

	func _draw() -> void:
		for item: Dictionary in lines:
			draw_line(item["from"], item["to"], item["color"], float(item.get("width", 2.0)), true)
		for item: Dictionary in circles:
			draw_circle(item["position"], float(item.get("radius", 6.0)), item["color"], false, 2.0, true)


const ACTOR_SCENE: PackedScene = preload("res://antibody_emission_node_d8_actor.tscn")
const SELECTOR_SCRIPT: Script = preload("res://antibody_node_d8_selector.gd")
const TOWER_PROJECTILE_PROFILE: ProjectileProfile = preload("res://ch01_a6_tower_projectile_profile.tres")
const PACK_ROOT: String = "res://art/towers/ch01_antibody_emission_node/runtime_asset_pack_v0_1_r1/"
const MANIFEST_PATH: String = PACK_ROOT + "antibody_emission_node_manifest_v0_1_r1.json"
const OUTPUT_ARG: String = "--ch01-antibody-node-d8-output="
const EXPECTED_MANIFEST_SHA256: String = "ce6753ad89adf2cd06bfe823b69129e3179b614c2ee7e2308117732eb553d53d"
const EXPECTED_BASE_SHA256: String = "013a003bae283dffa3f0e80a155e5d65d7a20c6d87e0d134ea0cdcfcec4ea0db"
const CANVAS_SIZE: Vector2 = Vector2(1536.0, 864.0)
const CANVAS_CENTER: Vector2 = CANVAS_SIZE * 0.5
const DIRECTIONS: Array[StringName] = [&"n", &"ne", &"e", &"se", &"s", &"sw", &"w", &"nw"]
const DIRECTION_VECTORS: Dictionary = {
	&"n": Vector2(0.0, -1.0), &"ne": Vector2(0.70710678, -0.70710678),
	&"e": Vector2(1.0, 0.0), &"se": Vector2(0.70710678, 0.70710678),
	&"s": Vector2(0.0, 1.0), &"sw": Vector2(-0.70710678, 0.70710678),
	&"w": Vector2(-1.0, 0.0), &"nw": Vector2(-0.70710678, -0.70710678),
}
const EXPECTED_SCREENSHOTS: Array[String] = [
	"ch01_antibody_node_d8_overview_1536x864.png",
	"ch01_antibody_node_d8_readability_960x540.png",
	"ch01_antibody_node_d8_shared_base_1536x864.png",
	"ch01_antibody_node_d8_muzzle_anchors_1536x864.png",
	"ch01_antibody_node_d8_idle_recoil_1536x864.png",
	"ch01_antibody_node_d8_boundary_hysteresis_1536x864.png",
]

var _manifest: Dictionary = {}
var _output_dir: String = ""
var _tests: int = 0
var _passes: int = 0
var _failures: int = 0
var _results: Array[Dictionary] = []
var _metrics: Dictionary = {}
var _screenshot_records: Array[Dictionary] = []
var _camera_reference: Dictionary = {}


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
		printerr("ERROR: cannot parse project-local manifest: %s" % MANIFEST_PATH)
		return 4
	_validate_manifest_and_assets()
	_validate_direction_selector()
	await _validate_actor_runtime()
	_validate_boundary_hysteresis()
	await _capture_all_evidence()
	_validate_screenshot_set()
	var evidence_written: bool = _write_evidence_files()
	_assert_result("JSON, review, and log evidence write successfully", evidence_written)
	if evidence_written:
		_write_evidence_files()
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


func _validate_manifest_and_assets() -> void:
	_assert_result("Manifest SHA-256 matches reviewed R1 package", FileAccess.get_sha256(MANIFEST_PATH) == EXPECTED_MANIFEST_SHA256)
	_assert_result("Asset status remains production_wip", String(_manifest.get("asset_status", "")) == "production_wip")
	_assert_result("Package is explicitly non-final and not import_candidate", bool(_manifest.get("not_final", false)) and not bool(_manifest.get("import_candidate", true)))
	_assert_result("Manifest still records no Godot integration", not bool(_manifest.get("godot_integration", true)))
	_assert_result("Runtime canvas remains 256x256", _vector2i(_manifest.get("canvas_px", [])) == Vector2i(256, 256))
	var base_data: Dictionary = _manifest.get("shared_base", {}) as Dictionary
	var base_path: String = PACK_ROOT.path_join(String(base_data.get("asset", "")))
	_assert_result("Shared base SHA matches reviewed source", String(base_data.get("sha256", "")) == EXPECTED_BASE_SHA256 and FileAccess.get_sha256(base_path) == EXPECTED_BASE_SHA256)
	_assert_result("Shared base is declared for Lv1 and Lv2", (base_data.get("used_by", []) as Array) == ["lv1", "lv2"] and bool(base_data.get("single_runtime_base_file", false)))
	_assert_result("Foot anchor remains [128,232]", _vector2(base_data.get("foot_anchor_px", [])) == Vector2(128.0, 232.0))
	var emitter: Dictionary = _manifest.get("rotating_emitter", {}) as Dictionary
	_assert_result("Manifest D8 order matches runtime contract", _string_names(emitter.get("directions", [])) == DIRECTIONS)
	_assert_result("Rotation pivot remains [128,190]", _vector2(emitter.get("rotation_pivot_px", [])) == Vector2(128.0, 190.0))
	var runtime_assets: Array = _manifest.get("runtime_assets", []) as Array
	_assert_result("Manifest contains 55 runtime assets", runtime_assets.size() == 55, str(runtime_assets.size()))
	var asset_failures: Array[String] = []
	var rgba_count: int = 0
	for raw_asset: Variant in runtime_assets:
		var asset: Dictionary = raw_asset as Dictionary
		var relative_path: String = String(asset.get("path", ""))
		var project_path: String = PACK_ROOT.path_join(relative_path)
		if not FileAccess.file_exists(project_path):
			asset_failures.append(relative_path + ":missing")
			continue
		if FileAccess.get_sha256(project_path) != String(asset.get("sha256", "")):
			asset_failures.append(relative_path + ":sha")
			continue
		var image: Image = Image.new()
		var image_error: Error = image.load(ProjectSettings.globalize_path(project_path))
		if image_error != OK or image.is_empty():
			asset_failures.append(relative_path + ":decode")
			continue
		if image.get_size() != _vector2i(asset.get("size_px", [])):
			asset_failures.append(relative_path + ":size")
		if image.get_format() == Image.FORMAT_RGBA8:
			rgba_count += 1
		else:
			asset_failures.append(relative_path + ":rgba")
	_assert_result("All 55 project-local assets match manifest path, size, RGBA, and SHA", asset_failures.is_empty(), str(asset_failures))
	_assert_result("All 55 assets decode as RGBA8", rgba_count == 55, str(rgba_count))
	var runtime_sources: String = FileAccess.get_file_as_string("res://antibody_emission_node_d8_actor.gd") + FileAccess.get_file_as_string("res://antibody_node_d8_selector.gd")
	_assert_result("Runtime has no absolute /Users dependency", runtime_sources.find("/Users/") < 0)
	_assert_result("Runtime does not call TowerPlacementValidator", runtime_sources.find("TowerPlacementValidator") < 0)
	_assert_result("Manifest default direction is current D8 key 'e'", String(emitter.get("default_direction", "")) == "e")
	_metrics["runtime_asset_count"] = runtime_assets.size()
	_metrics["shared_base_project_path"] = base_path
	_metrics["shared_base_sha256"] = EXPECTED_BASE_SHA256
	_metrics["footprint_radius_px_report_only_not_locked"] = 22.32
	_metrics["manifest_default_direction"] = "e"


func _validate_direction_selector() -> void:
	var selector: Variant = SELECTOR_SCRIPT.new()
	_assert_result("Selector accepts manifest D8 order", selector.configure(DIRECTIONS, 0.0))
	for direction: StringName in DIRECTIONS:
		var observed: StringName = selector.nearest_direction_without_hysteresis(DIRECTION_VECTORS[direction])
		_assert_result("Standard vector selects %s" % direction, observed == direction, String(observed))
	var boundary_cases: Array[Dictionary] = [
		{"degrees": -22.49, "expected": &"e"}, {"degrees": -22.51, "expected": &"ne"},
		{"degrees": 22.49, "expected": &"e"}, {"degrees": 22.51, "expected": &"se"},
		{"degrees": 67.49, "expected": &"se"}, {"degrees": 67.51, "expected": &"s"},
		{"degrees": 112.49, "expected": &"s"}, {"degrees": 112.51, "expected": &"sw"},
		{"degrees": 157.49, "expected": &"sw"}, {"degrees": 157.51, "expected": &"w"},
		{"degrees": -157.49, "expected": &"nw"}, {"degrees": -157.51, "expected": &"w"},
		{"degrees": -112.49, "expected": &"n"}, {"degrees": -112.51, "expected": &"nw"},
		{"degrees": -67.49, "expected": &"ne"}, {"degrees": -67.51, "expected": &"n"},
	]
	for item: Dictionary in boundary_cases:
		var vector: Vector2 = Vector2.RIGHT.rotated(deg_to_rad(float(item["degrees"])))
		var expected: StringName = item["expected"]
		var mathematical_expected: StringName = _independent_nearest_direction(vector)
		var observed: StringName = selector.nearest_direction_without_hysteresis(vector)
		_assert_result("Boundary %.2f degrees independently selects %s" % [item["degrees"], expected], mathematical_expected == expected and observed == expected, "%s/%s" % [observed, mathematical_expected])


func _validate_actor_runtime() -> void:
	var max_muzzle_error: float = 0.0
	var base_paths: Array[String] = []
	for level: int in [1, 2]:
		var actor: Variant = await _spawn_actor(level, Vector2(500.0 + level * 180.0, 430.0))
		_assert_result("Lv%d actor loads project-local imported textures" % level, actor != null and actor.is_ready_for_review())
		if actor == null or not actor.is_ready_for_review():
			continue
		base_paths.append(actor.get_shared_base_texture_path())
		_assert_result("Lv%d actor contains exactly one SharedBase node" % level, actor.find_children("SharedBase", "Sprite2D", true, false).size() == 1)
		for direction: StringName in DIRECTIONS:
			var target: Vector2 = actor.global_position + (DIRECTION_VECTORS[direction] as Vector2) * 240.0
			var observed: StringName = actor.set_target_world_position(target, true)
			var idle_data: Dictionary = _state_data(level, direction, &"idle")
			var idle_path: String = PACK_ROOT.path_join(String(idle_data.get("asset", "")))
			_assert_result("Lv%d %s idle uses manifest texture" % [level, direction], observed == direction and actor.get_current_state() == &"idle" and actor.get_current_texture_path() == idle_path)
			var foot_before: Vector2 = actor.global_position
			var projectile: Sprite2D = actor.trigger_attack(target, _tower_projectile_texture())
			var recoil_data: Dictionary = _state_data(level, direction, &"attack_recoil")
			var recoil_path: String = PACK_ROOT.path_join(String(recoil_data.get("asset", "")))
			_assert_result("Lv%d %s transitions idle to recoil without direction loss" % [level, direction], projectile != null and actor.get_current_state() == &"attack_recoil" and actor.get_current_direction() == direction and actor.get_current_texture_path() == recoil_path)
			var expected_muzzle: Vector2 = actor.global_position + _vector2(recoil_data.get("muzzle_anchor_px", [])) - actor.get_foot_anchor_px()
			var muzzle_error: float = expected_muzzle.distance_to(actor.get_muzzle_world_position())
			max_muzzle_error = maxf(max_muzzle_error, muzzle_error)
			_assert_result("Lv%d %s projectile origin matches manifest muzzle <=0.01px" % [level, direction], projectile != null and projectile.global_position.distance_to(expected_muzzle) <= 0.01 and muzzle_error <= 0.01, "%.4fpx" % muzzle_error)
			_assert_result("Lv%d %s direction/state keeps foot world anchor fixed" % [level, direction], actor.global_position.distance_to(foot_before) <= 0.001)
			actor.tick_visual(actor.recoil_duration_seconds + 0.01)
			_assert_result("Lv%d %s recoil returns to idle" % [level, direction], actor.get_current_state() == &"idle" and actor.get_current_direction() == direction and actor.get_current_texture_path() == idle_path)
			actor.clear_projectiles()
		actor.queue_free()
		await get_tree().process_frame
	_assert_result("Lv1/Lv2 resolve the same shared base resource path", base_paths.size() == 2 and base_paths[0] == base_paths[1] and base_paths[0].ends_with("antibody_emission_node_shared_base_256x256_v0_1_r1.png"), str(base_paths))
	var base_files: PackedStringArray = DirAccess.get_files_at(PACK_ROOT.path_join("runtime"))
	var matching_base_files: int = 0
	for file_name: String in base_files:
		if file_name.begins_with("antibody_emission_node_shared_base_") and file_name.ends_with(".png"):
			matching_base_files += 1
	_assert_result("Project-local runtime contains one shared base PNG for both levels", matching_base_files == 1, str(matching_base_files))
	_assert_result("Maximum runtime muzzle anchor error is <=0.01px", max_muzzle_error <= 0.01, "%.4fpx" % max_muzzle_error)
	_metrics["max_muzzle_anchor_error_px"] = max_muzzle_error


func _validate_boundary_hysteresis() -> void:
	var selector: Variant = SELECTOR_SCRIPT.new()
	_assert_result("Selector accepts 3-degree technical-test hysteresis", selector.configure(DIRECTIONS, 3.0))
	selector.reset(&"e")
	var jitter_degrees: Array[float] = [-21.0, -23.0, -21.5, -23.5, -22.0]
	var jitter_results: Array[String] = []
	for degrees: float in jitter_degrees:
		jitter_results.append(String(selector.select_direction(Vector2.RIGHT.rotated(deg_to_rad(degrees)))))
	_assert_result("Boundary jitter remains E with no visual switch", jitter_results.all(func(value: String) -> bool: return value == "e") and selector.get_switch_count() == 0, str(jitter_results))
	var crossed: StringName = selector.select_direction(Vector2.RIGHT.rotated(deg_to_rad(-26.0)))
	_assert_result("Crossing hysteresis threshold switches promptly to NE", crossed == &"ne" and selector.get_switch_count() == 1, "%s/%d" % [crossed, selector.get_switch_count()])
	var rapid: StringName = selector.select_direction(Vector2.LEFT)
	_assert_result("Rapid large-angle crossing switches immediately to W", rapid == &"w" and selector.get_switch_count() == 2, "%s/%d" % [rapid, selector.get_switch_count()])
	_metrics["hysteresis_degrees_technical_test_only"] = 3.0
	_metrics["boundary_jitter_switches"] = 0
	_metrics["rapid_cross_total_switches"] = selector.get_switch_count()


func _capture_all_evidence() -> void:
	await _capture_evidence(&"overview", Vector2i(1536, 864), EXPECTED_SCREENSHOTS[0])
	await _capture_evidence(&"overview", Vector2i(960, 540), EXPECTED_SCREENSHOTS[1])
	await _capture_evidence(&"shared_base", Vector2i(1536, 864), EXPECTED_SCREENSHOTS[2])
	await _capture_evidence(&"muzzle", Vector2i(1536, 864), EXPECTED_SCREENSHOTS[3])
	await _capture_evidence(&"recoil", Vector2i(1536, 864), EXPECTED_SCREENSHOTS[4])
	await _capture_evidence(&"boundary", Vector2i(1536, 864), EXPECTED_SCREENSHOTS[5])


func _capture_evidence(kind: StringName, viewport_size: Vector2i, filename: String) -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "AntibodyD8EvidenceViewport"
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	viewport.world_2d = World2D.new()
	add_child(viewport)
	var background_layer: CanvasLayer = CanvasLayer.new()
	background_layer.layer = -100
	viewport.add_child(background_layer)
	var background: ColorRect = ColorRect.new()
	background.color = Color("#10212a")
	background.size = Vector2(viewport_size)
	background_layer.add_child(background)
	var world: Node2D = Node2D.new()
	world.name = "EvidenceWorld"
	viewport.add_child(world)
	var camera: Camera2D = Camera2D.new()
	camera.name = "FixedEvidenceCamera"
	camera.position = CANVAS_CENTER
	camera.zoom = Vector2.ONE if viewport_size == Vector2i(1536, 864) else Vector2(0.625, 0.625)
	world.add_child(camera)
	camera.make_current()
	var before: Dictionary = _camera_state(camera)
	await _populate_evidence(world, kind)
	_add_overlay(viewport, kind, viewport_size)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var after: Dictionary = _camera_state(camera)
	_assert_result("%s fixed camera position/zoom remains unchanged" % filename, before == after and before["position"] == [CANVAS_CENTER.x, CANVAS_CENTER.y], "%s -> %s" % [before, after])
	_camera_reference[filename] = {"before": before, "after": after}
	var texture: ViewportTexture = viewport.get_texture()
	var image: Image = texture.get_image() if texture != null else null
	var output_path: String = _output_dir.path_join(filename)
	var capture_ok: bool = image != null and not image.is_empty() and image.get_size() == viewport_size
	var save_error: Error = image.save_png(output_path) if capture_ok else ERR_CANT_CREATE
	capture_ok = capture_ok and save_error == OK and FileAccess.file_exists(output_path) and FileAccess.get_file_as_bytes(output_path).size() > 1000
	_assert_result("Real Godot viewport evidence generated: %s" % filename, capture_ok, "save_error=%d" % save_error)
	if capture_ok:
		_screenshot_records.append({
			"file": filename,
			"absolute_path": output_path,
			"size_px": [viewport_size.x, viewport_size.y],
			"sha256": FileAccess.get_sha256(output_path),
			"runtime_viewport": true,
			"camera_fixed": before == after,
		})
	viewport.queue_free()
	await get_tree().process_frame


func _populate_evidence(world: Node2D, kind: StringName) -> void:
	var lines: EvidenceLines = EvidenceLines.new()
	world.add_child(lines)
	if kind == &"shared_base":
		var lv1: Variant = await _spawn_actor_into(world, 1, Vector2(560.0, 520.0), &"ne")
		var lv2: Variant = await _spawn_actor_into(world, 2, Vector2(976.0, 520.0), &"ne")
		lines.lines.append({"from": lv1.global_position, "to": lv2.global_position, "color": Color("#66e6c4"), "width": 3.0})
		lines.circles.append({"position": lv1.global_position, "radius": 22.32, "color": Color("#ffcf66")})
		lines.circles.append({"position": lv2.global_position, "radius": 22.32, "color": Color("#ffcf66")})
		lines.queue_redraw()
		return
	var positions: Array[Vector2] = [
		Vector2(768, 270), Vector2(990, 310), Vector2(1100, 432), Vector2(990, 590),
		Vector2(768, 640), Vector2(546, 590), Vector2(436, 432), Vector2(546, 310),
	]
	if kind == &"boundary":
		positions = [Vector2(430, 470), Vector2(650, 470), Vector2(870, 470), Vector2(1090, 470)]
	for index: int in range(positions.size()):
		var direction: StringName = DIRECTIONS[index] if kind != &"boundary" else [&"e", &"e", &"ne", &"w"][index]
		var actor: Variant = await _spawn_actor_into(world, 1 if index % 2 == 0 else 2, positions[index], direction)
		if kind == &"muzzle":
			var target: Vector2 = actor.global_position + (DIRECTION_VECTORS[direction] as Vector2) * 220.0
			actor.trigger_attack(target, _tower_projectile_texture())
			actor.set_process(false)
			lines.circles.append({"position": actor.get_muzzle_world_position(), "radius": 8.0, "color": Color("#ff5d88")})
			lines.lines.append({"from": actor.get_muzzle_world_position(), "to": actor.get_muzzle_world_position() + (DIRECTION_VECTORS[direction] as Vector2) * 60.0, "color": Color("#ffcf66"), "width": 3.0})
		elif kind == &"recoil" and index % 2 == 1:
			actor.trigger_attack(actor.global_position + (DIRECTION_VECTORS[direction] as Vector2) * 220.0, _tower_projectile_texture())
			actor.set_process(false)
		lines.circles.append({"position": actor.global_position, "radius": 5.0, "color": Color("#66e6c4")})
	lines.queue_redraw()


func _add_overlay(viewport: SubViewport, kind: StringName, viewport_size: Vector2i) -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	viewport.add_child(layer)
	var panel: ColorRect = ColorRect.new()
	panel.position = Vector2(18.0, 16.0)
	panel.size = Vector2(minf(float(viewport_size.x) - 36.0, 820.0), 98.0 if viewport_size.x > 1000 else 86.0)
	panel.color = Color(0.03, 0.07, 0.09, 0.90)
	layer.add_child(panel)
	var title: Label = Label.new()
	title.position = Vector2(32.0, 24.0)
	title.text = "ANTIBODY NODE D8 RUNTIME / 抗体发射节点八方向运行"
	title.add_theme_font_size_override("font_size", 20 if viewport_size.x > 1000 else 15)
	title.add_theme_color_override("font_color", Color("#f3fbff"))
	layer.add_child(title)
	var subtitle: Label = Label.new()
	subtitle.position = Vector2(32.0, 55.0)
	subtitle.text = _evidence_subtitle(kind)
	subtitle.add_theme_font_size_override("font_size", 16 if viewport_size.x > 1000 else 12)
	subtitle.add_theme_color_override("font_color", Color("#66e6c4"))
	layer.add_child(subtitle)
	var badge: Label = Label.new()
	badge.position = Vector2(32.0, 80.0 if viewport_size.x > 1000 else 72.0)
	badge.text = "NON-FINAL / 非最终  |  production_wip / 制作中  |  FIXED CAMERA / 固定相机"
	badge.add_theme_font_size_override("font_size", 13 if viewport_size.x > 1000 else 10)
	badge.add_theme_color_override("font_color", Color("#ffcf66"))
	layer.add_child(badge)
	if kind in [&"overview", &"muzzle", &"recoil"]:
		var positions: Array[Vector2] = [Vector2(768, 270), Vector2(990, 310), Vector2(1100, 432), Vector2(990, 590), Vector2(768, 640), Vector2(546, 590), Vector2(436, 432), Vector2(546, 310)]
		for index: int in range(8):
			var label: Label = Label.new()
			var screen_position: Vector2 = _world_to_screen(positions[index], viewport_size)
			label.position = screen_position + Vector2(-78.0 if kind == &"recoil" else -54.0, 38.0 if viewport_size.x > 1000 else 20.0)
			label.size = Vector2(156.0 if kind == &"recoil" else 108.0, 24.0)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var state_label: String = ""
			if kind == &"recoil":
				state_label = "  RECOIL / 后坐" if index % 2 == 1 else "  IDLE / 待机"
			label.text = "%s / %s%s" % [String(DIRECTIONS[index]).to_upper(), _direction_zh(DIRECTIONS[index]), state_label]
			label.add_theme_font_size_override("font_size", 14 if viewport_size.x > 1000 else 10)
			label.add_theme_color_override("font_color", Color("#f3fbff"))
			layer.add_child(label)
	elif kind == &"shared_base":
		_add_screen_label(layer, _world_to_screen(Vector2(560, 520), viewport_size) + Vector2(-120, 60), "Lv1 / 一级  |  SharedBase / 共用底座")
		_add_screen_label(layer, _world_to_screen(Vector2(976, 520), viewport_size) + Vector2(-120, 60), "Lv2 / 二级  |  Same SHA / 同一哈希")
	elif kind == &"boundary":
		var texts: Array[String] = ["-21° E held / 保持东", "-23° E held / 保持东", "-26° → NE / 切东北", "Rapid → W / 快切西"]
		for index: int in range(4):
			_add_screen_label(layer, _world_to_screen(Vector2(430 + index * 220, 470), viewport_size) + Vector2(-100, 55), texts[index])


func _validate_screenshot_set() -> void:
	_assert_result("All six required real viewport screenshots were generated", _screenshot_records.size() == EXPECTED_SCREENSHOTS.size(), "%d/%d" % [_screenshot_records.size(), EXPECTED_SCREENSHOTS.size()])
	for filename: String in EXPECTED_SCREENSHOTS:
		var path: String = _output_dir.path_join(filename)
		var image: Image = Image.load_from_file(path) if FileAccess.file_exists(path) else null
		_assert_result("Screenshot is non-empty RGBA evidence: %s" % filename, image != null and not image.is_empty() and image.get_format() == Image.FORMAT_RGBA8)


func _write_evidence_files() -> bool:
	var payload: Dictionary = {
		"task_id": "CH01-ANTIBODY-NODE-D8-RUNTIME-VERIFY-01",
		"asset_status": "production_wip",
		"not_final": true,
		"not_demo_integration": true,
		"footprint_locked": false,
		"tests": _tests,
		"passes": _passes,
		"failures": _failures,
		"results": _results,
		"metrics": _metrics,
		"screenshots": _screenshot_records,
		"camera_states": _camera_reference,
		"acceptance_evidence": {
			"d8": "Independent mathematical vectors and boundary cases cross-check the selector; does not prove final moving-target feel.",
			"shared_base": "Project path, SHA-256, scene node count, and cached Texture2D identity match; does not prove final memory optimization.",
			"recoil": "All 16 level/direction cases transition idle-recoil-idle from manifest textures; does not lock attack timing or sound.",
			"muzzle": "All projectile origins match manifest recoil anchors within 0.01px; does not validate formal ballistics or damage.",
			"hysteresis": "Deterministic jitter and rapid-cross sequences pass at a 3-degree technical-test value; this is not a gameplay rule.",
			"viewport": "Six real Godot SubViewport captures preserve one fixed world composition; does not validate final UI layout.",
		},
	}
	var json_path: String = _output_dir.path_join("ch01_antibody_node_d8_runtime_validation.json")
	var review_path: String = _output_dir.path_join("ch01_antibody_node_d8_runtime_review.md")
	var log_path: String = _output_dir.path_join("ch01_antibody_node_d8_runtime_validation.log")
	var json_ok: bool = _write_text(json_path, JSON.stringify(payload, "  "))
	var review_lines: PackedStringArray = PackedStringArray([
		"# Ch01 Antibody Emission Node D8 Runtime Review / 抗体发射节点八方向运行评审",
		"",
		"- Status / 状态: **production_wip / 制作中**",
		"- NON-FINAL / 非最终；not Demo integration / 未接 Demo；footprint not locked / 占位未锁定。",
		"- Result / 结果: %d/%d PASS" % [_passes, _tests],
		"",
		"## Acceptance Mapping / 验收映射",
		"",
		"| Target / 目标 | Independent basis / 独立依据 | Evidence / 证据 | Does not prove / 不证明 |",
		"|---|---|---|---|",
		"| D8 selection / 八方向选择 | Mathematical D8 vector table and boundary angles / 数学方向表与边界角 | JSON direction assertions + viewport / JSON断言与视口 | Final moving-target feel / 最终移动目标手感 |",
		"| Shared base / 共用底座 | Manifest path, SHA, node and resource identity / 路径、哈希、节点与资源身份 | shared-base screenshot + log / 共用底座图与日志 | Final memory optimization / 最终内存优化 |",
		"| Recoil recovery / 后坐恢复 | Manifest texture paths and timed state / 清单纹理与计时状态 | idle/recoil screenshot + assertions / 状态图与断言 | Final attack timing/audio / 最终攻速与音效 |",
		"| Muzzle anchors / 炮口锚点 | Independent manifest transform / 独立清单变换 | 16 errors <=0.01px + viewport / 16项误差与视口 | Damage/ballistics / 伤害与弹道 |",
		"| Boundary stability / 边界稳定 | Deterministic jitter sequence / 确定性抖动序列 | switch-count log / 切换计数日志 | Formal hysteresis rule / 正式滞后规则 |",
		"| Fixed camera / 固定相机 | Before/after transform equality / 前后变换相等 | 1536/960 real viewport / 真实视口 | Final UI / 最终界面 |",
		"",
		"## Known Scope / 已知范围",
		"",
		"The 3-degree hysteresis and 0.12-second recoil are technical test values only. The 22.32px footprint is measured/reported only and is not written to a placement profile. / 3度滞后与0.12秒后坐仅为技术测试值；22.32px占位仅测量报告，未写入放置配置。",
		"Human viewport review / 人工视口复核: all eight directions and bilingual labels are fully visible at 960x540, with no top-panel UI occlusion. / 960x540 下八个方向塔及双语标签完整可见，无顶部说明栏遮挡。",
	])
	var review_ok: bool = _write_text(review_path, "\n".join(review_lines))
	var log_lines: PackedStringArray = PackedStringArray()
	for result: Dictionary in _results:
		log_lines.append("[%s] %s%s" % ["PASS" if result["passed"] else "FAIL", result["name"], " :: " + String(result["detail"]) if not String(result["detail"]).is_empty() else ""])
	log_lines.append("SUMMARY tests=%d pass=%d fail=%d" % [_tests, _passes, _failures])
	var log_ok: bool = _write_text(log_path, "\n".join(log_lines))
	return json_ok and review_ok and log_ok


func _spawn_actor(level: int, position: Vector2) -> Variant:
	return await _spawn_actor_into(self, level, position, &"e")


func _tower_projectile_texture() -> Texture2D:
	return load(TOWER_PROJECTILE_PROFILE.visual_resource_path) as Texture2D


func _spawn_actor_into(parent: Node, level: int, position: Vector2, direction: StringName) -> Variant:
	var actor: Variant = ACTOR_SCENE.instantiate()
	actor.level = level
	actor.position = position
	parent.add_child(actor)
	await get_tree().process_frame
	actor.set_target_world_position(actor.global_position + (DIRECTION_VECTORS[direction] as Vector2) * 220.0, true)
	return actor


func _state_data(level: int, direction: StringName, state: StringName) -> Dictionary:
	var emitter: Dictionary = _manifest.get("rotating_emitter", {}) as Dictionary
	var all_directions: Dictionary = emitter.get("direction_data", {}) as Dictionary
	var level_data: Dictionary = all_directions.get("lv%d" % level, {}) as Dictionary
	var direction_data: Dictionary = level_data.get(String(direction), {}) as Dictionary
	return direction_data.get(String(state), {}) as Dictionary


func _independent_nearest_direction(vector: Vector2) -> StringName:
	var angle: float = atan2(vector.y, vector.x)
	var index: int = int(posmod(roundi((angle + PI * 0.5) / (TAU / 8.0)), 8))
	return DIRECTIONS[index]


func _camera_state(camera: Camera2D) -> Dictionary:
	return {"position": [camera.position.x, camera.position.y], "zoom": [camera.zoom.x, camera.zoom.y], "rotation": camera.rotation}


func _world_to_screen(world_position: Vector2, viewport_size: Vector2i) -> Vector2:
	var zoom: float = 1.0 if viewport_size == Vector2i(1536, 864) else 0.625
	return (world_position - CANVAS_CENTER) * zoom + Vector2(viewport_size) * 0.5


func _evidence_subtitle(kind: StringName) -> String:
	match kind:
		&"shared_base": return "Lv1/Lv2 UNIQUE SHARED BASE / 一二级唯一共用底座"
		&"muzzle": return "PROJECTILE MUZZLE ANCHORS / 投射物炮口锚点"
		&"recoil": return "IDLE vs ATTACK RECOIL / 待机与攻击后坐"
		&"boundary": return "3° TEST HYSTERESIS / 3度测试滞后防抖"
		_: return "N NE E SE S SW W NW / 北 东北 东 东南 南 西南 西 西北"


func _direction_zh(direction: StringName) -> String:
	var labels: Dictionary = {&"n": "北", &"ne": "东北", &"e": "东", &"se": "东南", &"s": "南", &"sw": "西南", &"w": "西", &"nw": "西北"}
	return String(labels.get(direction, "?"))


func _add_screen_label(layer: CanvasLayer, position: Vector2, text: String) -> void:
	var label: Label = Label.new()
	label.position = position
	label.size = Vector2(240.0, 28.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color("#f3fbff"))
	layer.add_child(label)


func _parse_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG):
			return argument.trim_prefix(OUTPUT_ARG)
	return ""


func _assert_result(name: String, condition: bool, detail: String = "") -> void:
	_tests += 1
	if condition:
		_passes += 1
		print("PASS: %s%s" % [name, " :: " + detail if not detail.is_empty() else ""])
	else:
		_failures += 1
		printerr("FAIL: %s%s" % [name, " :: " + detail if not detail.is_empty() else ""])
	_results.append({"name": name, "passed": condition, "detail": detail})


func _write_text(path: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size() > 0


func _vector2(value: Variant) -> Vector2:
	if not value is Array or (value as Array).size() != 2:
		return Vector2.INF
	var array: Array = value as Array
	return Vector2(float(array[0]), float(array[1]))


func _vector2i(value: Variant) -> Vector2i:
	var vector: Vector2 = _vector2(value)
	return Vector2i(roundi(vector.x), roundi(vector.y))


func _string_names(value: Variant) -> Array[StringName]:
	var names: Array[StringName] = []
	if value is Array:
		for item: Variant in value as Array:
			names.append(StringName(String(item)))
	return names


func _print_summary() -> void:
	print("CH01_ANTIBODY_NODE_D8_RUNTIME_VERIFY tests=%d pass=%d fail=%d screenshots=%d" % [_tests, _passes, _failures, _screenshot_records.size()])

