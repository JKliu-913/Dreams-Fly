extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-tower-placement-visual-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const LEGAL_POINT: Vector2 = Vector2(602.0, 480.0)
const ROAD_POINT: Vector2 = Vector2(850.0, 500.0)
const OUTPUT_FILES: Array[String] = [
	"legal_preview_1536x864.png",
	"invalid_preview_1536x864.png",
	"debug_derived_region_1536x864.png",
	"legal_preview_960x540.png",
	"invalid_preview_960x540.png",
]

var _output_dir: String = ""
var _tests: int = 0
var _passes: int = 0
var _failures: PackedStringArray = PackedStringArray()
var _screenshots: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _resolve_output_directory()
	var passed: bool = await _run_validation()
	var reports_written: bool = _write_reports()
	print("CH01_TOWER_PLACEMENT_VISUAL tests=%d pass=%d fail=%d" % [_tests, _passes, _failures.size()])
	get_tree().quit(0 if passed and reports_written and _failures.is_empty() else 1)


func _run_validation() -> bool:
	_assert_result("Stable evidence directory is writable / 稳定证据目录可写", not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK)
	_validate_lazy_debug_contract()
	await _validate_resolution(Vector2i(1536, 864), "1536x864")
	await _validate_resolution(Vector2i(960, 540), "960x540")
	_assert_result("All required real viewport screenshots exist / 所有要求的真实视口截图存在", _screenshots.size() == OUTPUT_FILES.size(), "count=%d" % _screenshots.size())
	return _failures.is_empty()


func _validate_lazy_debug_contract() -> void:
	var source: String = FileAccess.get_file_as_string("res://ch01_demo_scene.gd")
	_assert_result(
		"Derived region generation is gated by Debug and build mode / 派生区域生成受调试与放塔状态共同约束",
		source.contains("if is_enabled and _debug_enabled:") and source.contains("if _debug_enabled and _is_placement_preview_active():")
	)
	_assert_result(
		"Derived region visibility is Debug-only during placement / 派生区域仅在调试放塔时可见",
		source.contains("_debug_enabled and _is_placement_preview_active()")
	)


func _validate_resolution(size: Vector2i, label: String) -> void:
	var context: Dictionary = await _create_context(size)
	if context.is_empty():
		return
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	var camera_before: Dictionary = {"position": camera.position, "zoom": camera.zoom}
	var region: Sprite2D = demo.get("_placement_region_sprite") as Sprite2D
	var preview: Node2D = demo.get("_placement_preview_root") as Node2D
	var tower: Node2D = demo.get("_placement_preview_tower") as Node2D
	var range_fill: Polygon2D = demo.get("_placement_attack_range_fill") as Polygon2D
	var range_outline: Line2D = demo.get("_placement_attack_range_outline") as Line2D

	demo.call("_set_build_mode", true)
	demo.set("_preview_probe_active", true)
	demo.set("_preview_probe_position", LEGAL_POINT)
	demo.call("_update_placement_preview")
	_assert_result("%s legal preview has no global green overlay / %s合法预览无全图绿色覆盖" % [label, label], preview.visible and not region.visible and region.texture == null)
	_assert_result("%s legal preview is green with a blue 220px range / %s合法预览为绿色塔虚影与蓝色220像素射程" % [label, label], tower.modulate.g > tower.modulate.r and range_fill.visible and range_outline.visible and is_equal_approx(_range_radius(range_outline), 220.0) and range_outline.default_color.b > range_outline.default_color.r, "range=%.4f tower=%s outline=%s" % [_range_radius(range_outline), tower.modulate, range_outline.default_color])
	await _capture(context, "legal_preview_%s.png" % label)

	demo.set("_preview_probe_position", ROAD_POINT)
	demo.call("_update_placement_preview")
	_assert_result("%s road preview is red without a global overlay / %s道路预览为红色且无全图覆盖" % [label, label], tower.modulate.r > tower.modulate.g and not region.visible and range_fill.visible)
	await _capture(context, "invalid_preview_%s.png" % label)

	if size == Vector2i(1536, 864):
		var debug_key := InputEventKey.new()
		debug_key.keycode = KEY_D
		debug_key.pressed = true
		demo._input(debug_key)
		await _wait_frames(3)
		_assert_result("Debug placement lazily creates and shows derived region / 调试放塔按需生成并显示派生区域", region.visible and region.texture != null)
		await _capture(context, "debug_derived_region_1536x864.png")
		demo._input(debug_key)
		await _wait_frames(2)
		_assert_result("Closing Debug immediately hides the derived region / 关闭调试立即隐藏派生区域", not region.visible and preview.visible)

	var energy_before: int = int(demo.get("_energy"))
	demo.set("_preview_probe_position", LEGAL_POINT)
	demo.call("_update_placement_preview")
	var placed: bool = bool(demo.call("_confirm_antibody_node_placement", LEGAL_POINT))
	_assert_result("Successful placement clears preview and range and charges energy / 成功放置清理预览射程并扣费", placed and not preview.visible and int(demo.get("_energy")) == energy_before - 40)
	demo.call("_set_build_mode", true)
	demo.call("_confirm_antibody_node_placement", ROAD_POINT)
	_assert_result("Illegal left placement clears preview and range without cost / 非法左键清理预览射程且不扣费", not preview.visible and int(demo.get("_energy")) == energy_before - 40)
	demo.call("_set_build_mode", true)
	var right_click := InputEventMouseButton.new()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	right_click.pressed = true
	demo._unhandled_input(right_click)
	_assert_result("Right-click clears preview and range / 右键清理预览与射程", not preview.visible)
	demo.call("_set_build_mode", true)
	demo.call("_start_next_wave")
	_assert_result("Successful wave start clears preview and range / 成功开波清理预览与射程", not preview.visible and bool(demo.get("_wave_in_progress")))
	_assert_result("Fixed camera remains unchanged / 固定相机保持不变", camera.position == camera_before["position"] and camera.zoom == camera_before["zoom"])
	await _destroy_context(context)


func _range_radius(outline: Line2D) -> float:
	var radius: float = 0.0
	for point: Vector2 in outline.points:
		radius = maxf(radius, point.length())
	return radius


func _create_context(size: Vector2i) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if demo == null:
		_assert_result("Formal Ch01 Demo instantiates / 正式Ch01 Demo可实例化", false)
		viewport.queue_free()
		return {}
	viewport.add_child(demo)
	await _wait_frames(8)
	return {"viewport": viewport, "demo": demo}


func _capture(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context["viewport"] as SubViewport
	await _wait_frames(6)
	var image: Image = viewport.get_texture().get_image() if viewport != null and viewport.get_texture() != null else Image.new()
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size and image.save_png(path) == OK
	var reread: Image = Image.load_from_file(path) if saved else Image.new()
	var valid: bool = saved and not reread.is_empty() and reread.get_size() == viewport.size and FileAccess.get_file_as_bytes(path).size() > 1000
	_assert_result("Real Godot viewport saves %s / 真实Godot视口保存%s" % [filename, filename], valid)
	if valid:
		_screenshots.append({"file": filename, "path": path, "runtime_viewport": true, "sha256": FileAccess.get_sha256(path)})


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(3)


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _resolve_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
	return ""


func _write_reports() -> bool:
	var results := {"task": "CH01-TOWER-PLACEMENT-VISUAL-02", "tests": _tests, "pass": _passes, "fail": _failures.size(), "failures": _failures, "screenshots": _screenshots, "proves": ["Normal placement has no DerivedPlacementRegion overlay", "Debug placement lazily generates the derived overlay", "Preview lifecycle and fixed camera remain intact"], "does_not_prove": ["Final map art, final UI art, player balance, or user acceptance"]}
	var review := "# CH01 Tower Placement Visual 02 / 放塔视觉验证\n\n- Independent basis / 独立依据：真实正式Demo节点状态、真实Godot视口回读、以及Debug输入事件。\n- PASS proves / 通过证明：普通放塔不绘制全图绿色覆盖，当前光标预览保留绿/红塔虚影和蓝色220px范围；Debug放塔时才按需生成派生区域。\n- Does not prove / 不证明：最终地图美术、最终UI、平衡或用户接受。\n"
	var log := "CH01_TOWER_PLACEMENT_VISUAL tests=%d pass=%d fail=%d\n%s\n" % [_tests, _passes, _failures.size(), "\n".join(_failures)]
	return _write_text("results.json", JSON.stringify(results, "  ")) and _write_text("review.md", review) and _write_text("command_log.txt", log)


func _write_text(filename: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(_output_dir.path_join(filename), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return true


func _assert_result(target: String, passed: bool, details: String = "") -> void:
	_tests += 1
	if passed:
		_passes += 1
		print("PASS %s%s" % [target, " | " + details if not details.is_empty() else ""])
	else:
		var failure: String = "FAIL %s%s" % [target, " | " + details if not details.is_empty() else ""]
		_failures.append(failure)
		push_error(failure)

