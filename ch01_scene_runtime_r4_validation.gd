extends Node2D

const OUTPUT_ARG_PREFIX: String = "--ch01-r4-runtime-output="
const RUNTIME_SCENE: PackedScene = preload("res://ch01_scene_runtime_r4.tscn")
const Geometry: Script = preload("res://ch01_r4_path_geometry.gd")
const RUNTIME_MANIFEST_PATH: String = "res://art/scenes/ch01_bilirubin_r4_p0/scene_ch01_r4_runtime_manifest.json"
const OUTPUT_1536: String = "ch01_hero_card_p0_r4_runtime_1536x864.png"
const OUTPUT_960: String = "ch01_hero_card_p0_r4_runtime_960x540.png"

const REQUIRED_RESOURCES: PackedStringArray = [
	"res://art/scenes/ch01_bilirubin_r4_p0/ch01_r4_runtime_geometry_manifest.json",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/scene_ch01_base_ground_1920x1080_v0_4_1.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/entrance_ch01_bilirubin_deposit_256x256_v0_4_1.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/edge_ch01_top_full_1920x96_v0_4_1.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/edge_ch01_bottom_full_1920x96_v0_4_1.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/edge_ch01_left_full_128x1080_v0_4_1.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/edge_ch01_right_full_128x1080_v0_4_1.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/corner_ch01_top_left_soft_256x192_v0_4_1.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/corner_ch01_top_right_soft_256x192_v0_4_1.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/corner_ch01_bottom_left_soft_256x192_v0_4_1.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/corner_ch01_bottom_right_soft_256x192_v0_4_1.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_flower_small_peach_64x64_v0_2.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_flower_small_cream_64x64_v0_2.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_bubble_small_blush_64x64_v0_2.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_bubble_small_trio_64x64_v0_2.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_crystal_shard_flat_honey_48x48_v0_2_1.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_crystal_shard_flat_rose_48x48_v0_2_1.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_cell_light_peach_32x32_v0_2.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_cell_light_lilac_32x32_v0_2.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/base/base_ch01_lotus_core_placeholder_512x384_v0_2.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_straight_h_256x168_surface_simplified_proof_v0_4_3.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_straight_h_256x168_border_simplified_proof_v0_4_3.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_straight_v_168x256_surface_v0_4.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_straight_v_168x256_border_v0_4.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_turn_r104_ne_376x376_surface_simplified_proof_v0_4_3.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_turn_r104_ne_376x376_border_simplified_proof_v0_4_3.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_turn_r84_ne_336x336_surface_v0_4.png",
	"res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_turn_r84_ne_336x336_border_v0_4.png",
]

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _runtime: Ch01SceneRuntimeR4
var _runtime_manifest: Dictionary = {}


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_validation()
	_print_summary()
	get_tree().quit(0 if passed else 1)


func _run_validation() -> bool:
	if not _configure_output():
		return false
	_runtime_manifest = _load_json(RUNTIME_MANIFEST_PATH)
	_assert_result("project-contained runtime manifest parses", not _runtime_manifest.is_empty())
	if _runtime_manifest.is_empty():
		return false
	_validate_manifest_and_resources()
	_runtime = RUNTIME_SCENE.instantiate() as Ch01SceneRuntimeR4
	add_child(_runtime)
	_runtime.set_runtime_scale(0.8)
	await get_tree().process_frame
	await get_tree().process_frame
	await _validate_runtime_geometry()
	await _export_screenshots()
	return _all_passed()


func _configure_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()
	if _output_dir.is_empty():
		push_error("Missing runtime output parameter: %s" % OUTPUT_ARG_PREFIX)
		_assert_result("required stable output directory parameter", false)
		return false
	var error: Error = DirAccess.make_dir_recursive_absolute(_output_dir)
	var ready: bool = error == OK and DirAccess.dir_exists_absolute(_output_dir)
	_assert_result("stable output directory available", ready, _output_dir)
	return ready


func _validate_manifest_and_resources() -> void:
	_assert_result("runtime asset status remains production_wip", String(_runtime_manifest.get("asset_status", "")) == "production_wip")
	_assert_result("runtime manifest remains non-final", bool(_runtime_manifest.get("not_final", false)))
	_assert_result("runtime has no authoritative placement mask", not bool(_runtime_manifest.get("authoritative_placement_mask", true)))
	var road: Dictionary = _runtime_manifest.get("road", {}) as Dictionary
	_assert_result("runtime records one ordered path", bool(road.get("ordered_path", false)) and int(road.get("branches", -1)) == 0)
	_assert_result("runtime records zero intersections and two readable loops", int(road.get("intersections", -1)) == 0 and int(road.get("readable_return_loops", -1)) == 2)
	_assert_result("runtime records 104/16/136 road baseline", int(road.get("core_width_px", 0)) == 104 and int(road.get("border_each_side_px", 0)) == 16 and int(road.get("visual_width_px", 0)) == 136)
	var source_trace: Dictionary = _runtime_manifest.get("source_trace", {}) as Dictionary
	_assert_result("runtime retains source and commit trace", not String(source_trace.get("full_scene_validation_commit", "")).is_empty() and not String(source_trace.get("geometry_baseline_commit", "")).is_empty())
	var raw_manifest: String = FileAccess.get_file_as_string(RUNTIME_MANIFEST_PATH)
	var runtime_script: String = FileAccess.get_file_as_string("res://ch01_scene_runtime_r4.gd")
	var geometry_script: String = FileAccess.get_file_as_string("res://ch01_r4_path_geometry.gd")
	_assert_result("runtime has no absolute path or external manifest dependency", not raw_manifest.contains("/Users/") and not raw_manifest.contains("user://") and not runtime_script.contains("/Users/") and not runtime_script.contains("--") and not geometry_script.contains("/Users/"))
	for resource_path: String in REQUIRED_RESOURCES:
		var readable: bool = FileAccess.file_exists(resource_path)
		if resource_path.get_extension().to_lower() == "png":
			var texture: Texture2D = load(resource_path) as Texture2D
			readable = texture != null and not texture.get_image().is_empty()
		_assert_result("project resource exists and reads %s" % resource_path.get_file(), ResourceLoader.exists(resource_path) and readable, resource_path)


func _validate_runtime_geometry() -> void:
	_assert_result("runtime scene instantiates", _runtime != null)
	if _runtime == null:
		return
	var geometry: Dictionary = Geometry.load_manifest()
	_assert_result("runtime geometry manifest parses", not geometry.is_empty())
	var route: Dictionary = geometry.get("route", {}) as Dictionary
	_assert_result("geometry stays ordered without branches", bool(route.get("ordered_path", false)) and int(route.get("branches", -1)) == 0)
	_assert_result("geometry stays zero-intersection with two return-loops", int(route.get("intersections", -1)) == 0 and int(route.get("readable_return_loops", -1)) == 2)
	_assert_result("runtime path has a single curve", _runtime.get_path_2d() != null and _runtime.get_path_2d().curve != null and _runtime.get_path_2d().get_child_count() == 0)
	_assert_result("runtime builds the entry lead plus unchanged main-route road modules per layer", _runtime.road_border.get_child_count() == 18 and _runtime.road_surface.get_child_count() == 18)
	_assert_result("runtime preserves eight Type-1 non-blocker visuals", _runtime.type_one_decor.get_child_count() == 8)
	var expected_entry: Vector2 = Geometry.entry_anchor(geometry)
	var expected_goal: Vector2 = Geometry.goal_anchor(geometry)
	_assert_result("entry anchor matches R4 geometry", _runtime.get_entry_anchor().position.distance_to(expected_entry) <= 0.01, str(_runtime.get_entry_anchor().position))
	_assert_result("path goal anchor matches R4 geometry", _runtime.get_path_goal_anchor().position.distance_to(expected_goal) <= 0.01, str(_runtime.get_path_goal_anchor().position))
	_assert_result("base visual anchor is not used as a second path", _runtime.get_base_visual_anchor().position.distance_to(expected_goal) <= 0.01)
	_assert_result("runtime canvas remains 1920x1080", _runtime.get_canvas_size() == Vector2(1920, 1080))
	_assert_result("runtime scales to 1536x864", _runtime.scale == Vector2(0.8, 0.8) and _runtime.get_canvas_size() * _runtime.scale == Vector2(1536, 864))
	await _validate_path_follow_surface_samples()


func _validate_path_follow_surface_samples() -> void:
	var road_surface: Image = await _capture_runtime_viewport(Vector2i(1920, 1080), 1.0, true)
	_assert_result("actual road-surface viewport renders", not road_surface.is_empty() and road_surface.get_size() == Vector2i(1920, 1080), str(road_surface.get_size()))
	if road_surface.is_empty():
		return
	var path: Path2D = _runtime.get_path_2d()
	for ratio: float in [0.0, 0.12, 0.31, 0.52, 0.73, 0.94, 1.0]:
		var follow: PathFollow2D = PathFollow2D.new()
		follow.loop = false
		path.add_child(follow)
		follow.progress_ratio = ratio
		var requested: Vector2i = Vector2i(roundi(follow.position.x), roundi(follow.position.y))
		var sample: Vector2i = Vector2i(clampi(requested.x, 0, road_surface.get_width() - 1), clampi(requested.y, 0, road_surface.get_height() - 1))
		var alpha: float = road_surface.get_pixelv(sample).a
		var detail: String = "alpha=%.3f point=%s" % [alpha, sample]
		if sample != requested:
			detail += " (canvas-edge sample)"
		_assert_result("PathFollow %.2f is inside actual rendered road core" % ratio, alpha > 0.01, detail)
		follow.queue_free()


func _export_screenshots() -> void:
	var screenshot_1536: Image = await _capture_runtime_viewport(Vector2i(1536, 864), 0.8, false)
	_assert_result("actual 1536 runtime viewport captures", not screenshot_1536.is_empty() and screenshot_1536.get_size() == Vector2i(1536, 864), str(screenshot_1536.get_size()))
	if not screenshot_1536.is_empty():
		_assert_result("save actual 1536 runtime screenshot", screenshot_1536.save_png(_output_dir.path_join(OUTPUT_1536)) == OK)
	var screenshot_960: Image = await _capture_runtime_viewport(Vector2i(960, 540), 0.5, false)
	_assert_result("actual 960 runtime viewport captures", not screenshot_960.is_empty() and screenshot_960.get_size() == Vector2i(960, 540), str(screenshot_960.get_size()))
	if not screenshot_960.is_empty():
		_assert_result("save actual 960 runtime screenshot", screenshot_960.save_png(_output_dir.path_join(OUTPUT_960)) == OK)


func _capture_runtime_viewport(viewport_size: Vector2i, runtime_scale: float, surface_only: bool) -> Image:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = viewport_size
	viewport.transparent_bg = surface_only
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var instance: Ch01SceneRuntimeR4 = RUNTIME_SCENE.instantiate() as Ch01SceneRuntimeR4
	viewport.add_child(instance)
	instance.set_runtime_scale(runtime_scale)
	await get_tree().process_frame
	await get_tree().process_frame
	if surface_only:
		for node_name: StringName in [&"Background", &"RoadBorder", &"TypeOneDecor", &"DecorEdges", &"Entrance", &"BaseState", &"ForegroundSlot"]:
			instance.get_node(NodePath(node_name)).hide()
		await get_tree().process_frame
		await get_tree().process_frame
	var texture: Texture2D = viewport.get_texture()
	var image: Image = texture.get_image() if texture != null else Image.new()
	viewport.queue_free()
	return image


func _load_json(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


func _assert_result(name: String, passed: bool, detail: String = "") -> void:
	_results.append({"name": name, "passed": passed, "detail": detail})


func _all_passed() -> bool:
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			return false
	return true


func _print_summary() -> void:
	var passed: int = 0
	for result: Dictionary in _results:
		var ok: bool = bool(result.get("passed", false))
		passed += 1 if ok else 0
		print("%s %s :: %s" % ["PASS" if ok else "FAIL", String(result.get("name", "")), String(result.get("detail", ""))])
	print("CH01_HEROCARD_P0_R4_RUNTIME tests=%d pass=%d fail=%d" % [_results.size(), passed, _results.size() - passed])
	print("CH01_HEROCARD_P0_R4_RUNTIME asset_status=production_wip demo_integration=false placement_mask=false")

