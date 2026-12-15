extends "res://ch01_r4_104_full_route_godot_verify.gd"

## Review-only extension of the committed R4 route validator. It consumes the
## same handoff-derived road assembly, then layers the AssetKit 07.1 scene data.

const LAYOUT_ARG: String = "--layout-manifest="
const ENVELOPE_ARG: String = "--tower-envelope-manifest="

const OUTPUT_FULL_1920: String = "ch01_r4_full_scene_godot_verify_01_1920x1080.png"
const OUTPUT_FULL_1536: String = "ch01_r4_full_scene_godot_verify_01_1536x864.png"
const OUTPUT_FULL_960: String = "ch01_r4_full_scene_godot_verify_01_960x540.png"
const OUTPUT_FULL_DEBUG: String = "ch01_r4_full_scene_godot_verify_01_debug.png"
const OUTPUT_DENSITY: String = "ch01_r4_full_scene_godot_verify_01_4tower_12enemy.png"
const OUTPUT_FULL_REVIEW: String = "ch01_r4_full_scene_godot_verify_01_review.md"

const MEDIUM_FOOTPRINT_RADIUS: float = 22.32
const MEDIUM_VISUAL_BOUNDS: Rect2 = Rect2(-64.0, -102.4, 128.0, 102.4)
const PLACEMENT_SAFETY_GAP: float = 6.28
const PATH_READABILITY_MARGIN: float = 4.0

const COLOR_ALLOWED: Color = Color("#58dc84")
const COLOR_REJECTED: Color = Color("#ef5e6b")
const COLOR_EDGE: Color = Color("#f39b4a")
const COLOR_ENVELOPE: Color = Color("#8ee8f5")
const COLOR_FOOTPRINT: Color = Color("#5be3d8")

var _layout_manifest_path: String = ""
var _envelope_manifest_path: String = ""
var _layout: Dictionary = {}
var _envelope: Dictionary = {}
var _scene_images: Dictionary = {}
var _edge_blockers: Array[Rect2] = []
var _entry_blockers: Array[Vector3] = []
var _base_blockers: Array[Vector3] = []
var _placement_validator: TowerPlacementValidator
var _candidate_results: Array[Dictionary] = []
var _medium_proxy: Image
var _slime_image: Image


func _run_validation() -> bool:
	# The parent owns the authoritative R4 road assembly, Path2D and socket tests.
	if not super._run_validation():
		return false
	_layout_manifest_path = _required_path(LAYOUT_ARG, "AssetKit 07.1 layout manifest")
	_envelope_manifest_path = _required_path(ENVELOPE_ARG, "tower visual envelope manifest")
	if _layout_manifest_path.is_empty() or _envelope_manifest_path.is_empty():
		_print_summary()
		return false
	_assert_result("layout manifest exists", FileAccess.file_exists(_layout_manifest_path), _layout_manifest_path)
	_assert_result("tower envelope manifest exists", FileAccess.file_exists(_envelope_manifest_path), _envelope_manifest_path)
	if not FileAccess.file_exists(_layout_manifest_path) or not FileAccess.file_exists(_envelope_manifest_path):
		_print_summary()
		return false
	_layout = _read_json(_layout_manifest_path)
	_envelope = _read_json(_envelope_manifest_path)
	_assert_result("layout and envelope manifests parse", not _layout.is_empty() and not _envelope.is_empty())
	if _layout.is_empty() or _envelope.is_empty():
		_print_summary()
		return false
	_validate_full_scene_contract()
	_load_full_scene_assets()
	_validate_full_scene_assets()
	_configure_placement_validator()
	_validate_placement()
	_export_full_scene_outputs()
	_print_summary()
	return _all_passed()


func _validate_full_scene_contract() -> void:
	_assert_result("07.1 remains production_wip", String(_layout.get("asset_status", "")) == "production_wip")
	_assert_result("07.1 is marked not_final", bool(_layout.get("not_final", false)))
	_assert_result("07.1 has no authoritative placement mask", not bool(_layout.get("authoritative_placement_mask", true)))
	var canvas: Array = _layout.get("canvas_px", []) as Array
	_assert_result("07.1 canvas is 1920x1080", canvas.size() == 2 and int(canvas[0]) == 1920 and int(canvas[1]) == 1080, str(canvas))
	var counts: Dictionary = _layout.get("scene_counts", {}) as Dictionary
	_assert_result("scene has eight Type-1 and zero Type-2", int(counts.get("type_1_non_blocker", -1)) == 8 and int(counts.get("type_2_blocker", -1)) == 0, str(counts))
	_assert_result("geometry remains one ordered path", bool((_geometry.get("route", {}) as Dictionary).get("ordered_path", false)))
	_assert_result("geometry retains zero branches/intersections and two loops", int((_geometry.get("route", {}) as Dictionary).get("branches", -1)) == 0 and int((_geometry.get("route", {}) as Dictionary).get("intersections", -1)) == 0 and int((_geometry.get("route", {}) as Dictionary).get("readable_return_loops", -1)) == 2)
	var road: Dictionary = _layout.get("road", {}) as Dictionary
	_assert_result("layout uses R4 104/136 road", int(road.get("core_width_px", 0)) == 104 and int(road.get("border_each_side_px", 0)) == 16 and int(road.get("visual_width_px", 0)) == 136)
	_assert_result("layout keeps road alpha handoff equality", int((road.get("checks", {}) as Dictionary).get("surface_alpha_mismatch_vs_geometry_px", -1)) == 0 and int((road.get("checks", {}) as Dictionary).get("border_alpha_mismatch_vs_geometry_px", -1)) == 0)
	_assert_result("envelope remains a review-only production_wip proxy", String(_envelope.get("asset_status", "")) == "production_wip" and String(_envelope.get("purpose", "")) == "validation_proxy" and not bool(_envelope.get("authoritative_placement_mask", true)))
	var medium: Dictionary = _medium_envelope_spec()
	var runtime: Dictionary = medium.get("derived_runtime_px", {}) as Dictionary
	var footprint: Dictionary = _envelope.get("placement_footprint_reference_art_px", {}) as Dictionary
	_assert_result("medium envelope is 128x102.4 at runtime", runtime.get("envelope_size_px", []) == [128.0, 102.4])
	_assert_result("medium footprint is independent 44.64px", is_equal_approx(float(footprint.get("derived_runtime_diameter_px", 0.0)), 44.64))


func _load_full_scene_assets() -> void:
	_scene_images.clear()
	_edge_blockers.clear()
	for raw_instance: Variant in _layout.get("instances", []) as Array:
		var instance: Dictionary = raw_instance as Dictionary
		var source_file: String = String(instance.get("source_file", ""))
		if source_file.is_empty():
			continue # Road modules are assembled by the parent from the geometry handoff.
		var source_package: String = String(instance.get("source_package", ""))
		var absolute_path: String = source_package.path_join(source_file)
		_assert_result("layout source exists %s" % source_file, FileAccess.file_exists(absolute_path), absolute_path)
		if FileAccess.file_exists(absolute_path):
			_scene_images[absolute_path] = Image.load_from_file(absolute_path)
		if String(instance.get("category", "")) == "edge_blocker":
			_edge_blockers.append(_array_rect(instance.get("composited_bbox_px", []) as Array))
	var placeholders: Dictionary = _layout.get("scale_placeholders", {}) as Dictionary
	var proxy_path: String = String(placeholders.get("tower_proxy_source", ""))
	var slime_path: String = String(placeholders.get("enemy_source", ""))
	_assert_result("medium tower proxy exists", FileAccess.file_exists(proxy_path), proxy_path)
	_assert_result("bilirubin slime WIP exists", FileAccess.file_exists(slime_path), slime_path)
	_medium_proxy = Image.load_from_file(proxy_path) if FileAccess.file_exists(proxy_path) else Image.new()
	_slime_image = Image.load_from_file(slime_path) if FileAccess.file_exists(slime_path) else Image.new()


func _validate_full_scene_assets() -> void:
	var category_counts: Dictionary = {}
	for raw_instance: Variant in _layout.get("instances", []) as Array:
		var instance: Dictionary = raw_instance as Dictionary
		var category: String = String(instance.get("category", ""))
		if category.is_empty():
			continue
		category_counts[category] = int(category_counts.get(category, 0)) + 1
		var file_name: String = String(instance.get("source_file", ""))
		if file_name.is_empty():
			continue
		var image: Image = _scene_image(instance)
		_assert_result("%s reads" % file_name, not image.is_empty())
		_assert_result("%s is RGBA" % file_name, image.get_format() == Image.FORMAT_RGBA8, str(image.get_format()))
		_assert_result("%s has visible alpha" % file_name, _count_alpha(image) > 0)
	_assert_result("category base_ground count", int(category_counts.get("base_ground", 0)) == 1)
	_assert_result("category edge_blocker count", int(category_counts.get("edge_blocker", 0)) == 8)
	_assert_result("category entrance count", int(category_counts.get("function_building_entrance", 0)) == 1)
	_assert_result("category base core count", int(category_counts.get("function_building_base_core_with_pedestal", 0)) == 1)
	_assert_result("category Type-1 count", int(category_counts.get("type_1_non_blocker", 0)) == 8)
	_assert_result("road assembly has 23 modules", _ordered_steps.size() == 23)
	_assert_result("Type-1 resources create no decor blocker", _edge_blockers.size() == 8, "only edge hard zones supplied as static rect blockers")
	_assert_result("medium proxy reads RGBA", not _medium_proxy.is_empty() and _medium_proxy.get_format() == Image.FORMAT_RGBA8)
	_assert_result("slime WIP reads RGBA", not _slime_image.is_empty() and _slime_image.get_format() == Image.FORMAT_RGBA8)


func _configure_placement_validator() -> void:
	_entry_blockers = [Vector3(0.0, 430.0, 128.0)]
	# The bottom-center base art is a 410px-wide scaled WIP placeholder.
	_base_blockers = [Vector3(1306.0, 926.5, 160.0)]
	_placement_validator = TowerPlacementValidator.new()
	_placement_validator.configure(
		Rect2(Vector2.ZERO, Vector2(CANVAS_SIZE)),
		_centerline,
		CORE_WIDTH * 0.5,
		PLACEMENT_SAFETY_GAP,
		_entry_blockers,
		_base_blockers,
		[],
		_edge_blockers,
		PATH_READABILITY_MARGIN
	)
	_placement_validator.set_base_placeable_probe(_base_placeable_intent_probe())


func _base_placeable_intent_probe() -> Callable:
	# AssetKit 07.1 provides ground art, not an authoritative deploy bitmap. The
	# review therefore verifies inclusion against its opaque base-ground intent.
	var ground: Image = _base_ground_image()
	return func(position: Vector2, footprint_radius: float) -> bool:
		for offset: Vector2 in [Vector2.ZERO, Vector2(footprint_radius, 0), Vector2(-footprint_radius, 0), Vector2(0, footprint_radius), Vector2(0, -footprint_radius)]:
			var sample: Vector2i = Vector2i(roundi(position.x + offset.x), roundi(position.y + offset.y))
			if sample.x < 0 or sample.y < 0 or sample.x >= ground.get_width() or sample.y >= ground.get_height() or ground.get_pixelv(sample).a <= 0.01:
				return false
		return true


func _validate_placement() -> void:
	var candidate_points: Array[Vector2] = [Vector2(228, 660), Vector2(602, 480), Vector2(1050, 250), Vector2(1705, 650)]
	_candidate_results.clear()
	for index: int in candidate_points.size():
		var point: Vector2 = candidate_points[index]
		var reason: StringName = _placement_validator.get_rejection_reason(point, MEDIUM_FOOTPRINT_RADIUS, MEDIUM_VISUAL_BOUNDS)
		_candidate_results.append({"point": point, "reason": reason})
		_assert_result("candidate %d is validator-allowed" % (index + 1), reason == TowerPlacementValidator.REASON_ALLOWED, str(reason))
	_assert_result("road negative point rejects as road", _placement_reason(Vector2(500, 230)) == TowerPlacementValidator.REASON_ROAD)
	_assert_result("edge hard-zone negative point rejects as decor blocker", _placement_reason(Vector2(150, 650)) == TowerPlacementValidator.REASON_DECOR)
	_assert_result("entry negative point rejects as entry", _placement_reason(Vector2(32, 430)) == TowerPlacementValidator.REASON_ENTRY)
	_assert_result("base negative point rejects as base", _placement_reason(Vector2(1306, 926)) == TowerPlacementValidator.REASON_BASE)
	_assert_result("boundary negative point rejects as boundary", _placement_reason(Vector2(10, 650)) == TowerPlacementValidator.REASON_BOUNDARY)
	var crop_probe: TowerPlacementValidator = TowerPlacementValidator.new()
	crop_probe.configure(Rect2(Vector2.ZERO, Vector2(CANVAS_SIZE)), _centerline, CORE_WIDTH * 0.5, PLACEMENT_SAFETY_GAP, [], [], [], [], PATH_READABILITY_MARGIN)
	crop_probe.set_base_placeable_probe(_base_placeable_intent_probe())
	_assert_result("visual crop negative point rejects as visual_crop", crop_probe.get_rejection_reason(Vector2(960, 100), MEDIUM_FOOTPRINT_RADIUS, MEDIUM_VISUAL_BOUNDS) == TowerPlacementValidator.REASON_VISUAL_CROP)
	_assert_result("base placeable inclusion probe accepts legal ground", _placement_reason(candidate_points[0]) == TowerPlacementValidator.REASON_ALLOWED)
	var overlap_towers: Array[Dictionary] = [{"position": candidate_points[0], "radius": MEDIUM_FOOTPRINT_RADIUS}]
	_assert_result("existing tower overlap rejects", _placement_validator.get_rejection_reason(candidate_points[0], MEDIUM_FOOTPRINT_RADIUS, MEDIUM_VISUAL_BOUNDS, Rect2(), overlap_towers) == TowerPlacementValidator.REASON_TOWER_OVERLAP)
	var type_one_point: Vector2 = Vector2(1518, 180)
	_assert_result("Type-1 visual overlap remains placeable", _placement_reason(type_one_point) == TowerPlacementValidator.REASON_ALLOWED, "Type-1 is rendered but is not a blocker")
	_assert_result("visual envelope remains report-only", not MEDIUM_VISUAL_BOUNDS.has_point(Vector2.ZERO) and _placement_validator.decor_circle_blockers.is_empty())


func _placement_reason(point: Vector2) -> StringName:
	return _placement_validator.get_rejection_reason(point, MEDIUM_FOOTPRINT_RADIUS, MEDIUM_VISUAL_BOUNDS)


func _export_full_scene_outputs() -> void:
	var normal: Image = _render_full_scene(false, false)
	var debug: Image = _render_full_scene(true, false)
	var density: Image = _render_full_scene(false, true)
	_assert_result("save 1920 full-scene review", normal.save_png(_output_dir.path_join(OUTPUT_FULL_1920)) == OK)
	var image_1536: Image = normal.duplicate() as Image
	image_1536.resize(1536, 864, Image.INTERPOLATE_LANCZOS)
	_assert_result("save 1536 full-scene review", image_1536.save_png(_output_dir.path_join(OUTPUT_FULL_1536)) == OK)
	var image_960: Image = normal.duplicate() as Image
	image_960.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	_assert_result("save 960 full-scene review", image_960.save_png(_output_dir.path_join(OUTPUT_FULL_960)) == OK)
	debug.resize(1536, 864, Image.INTERPOLATE_LANCZOS)
	density.resize(1536, 864, Image.INTERPOLATE_LANCZOS)
	_assert_result("save debug full-scene review", debug.save_png(_output_dir.path_join(OUTPUT_FULL_DEBUG)) == OK)
	_assert_result("save 4tower 12enemy density review", density.save_png(_output_dir.path_join(OUTPUT_DENSITY)) == OK)
	_write_full_scene_review()


func _render_full_scene(show_debug: bool, show_density: bool) -> Image:
	var output: Image = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	output.fill(Color("#2b5d5d"))
	_render_category(output, "base_ground")
	_render_category(output, "type_1_non_blocker")
	_blit_alpha(output, _assembled_border, Vector2i.ZERO)
	_blit_alpha(output, _assembled_surface, Vector2i.ZERO)
	_render_category(output, "edge_blocker")
	_render_category(output, "function_building_entrance")
	_render_category(output, "function_building_base_core_with_pedestal")
	if show_density:
		_render_density(output)
	if show_debug:
		_render_debug(output)
	return output


func _render_category(output: Image, category: String) -> void:
	for raw_instance: Variant in _layout.get("instances", []) as Array:
		var instance: Dictionary = raw_instance as Dictionary
		if String(instance.get("category", "")) != category:
			continue
		var image: Image = _scene_image(instance)
		if image.is_empty():
			continue
		_blit_instance(output, image, instance)


func _render_density(output: Image) -> void:
	var placeholders: Dictionary = _layout.get("scale_placeholders", {}) as Dictionary
	for raw_point: Variant in placeholders.get("enemy_path_positions_px", []) as Array:
		var point: Vector2 = _array_vector(raw_point as Array)
		_blit_anchor_scaled(output, _slime_image, point, Vector2(0.224, 0.224), Vector2(0.5, 1.0))
	for raw_result: Dictionary in _candidate_results:
		var point: Vector2 = raw_result.get("point", Vector2.ZERO) as Vector2
		_blit_anchor_scaled(output, _medium_proxy, point, Vector2(0.8, 0.8), Vector2(0.5, 1.0))
		_draw_rect_outline(output, Rect2i(point + MEDIUM_VISUAL_BOUNDS.position, MEDIUM_VISUAL_BOUNDS.size), COLOR_ENVELOPE, 2)
		_draw_circle_outline(output, point, MEDIUM_FOOTPRINT_RADIUS, COLOR_FOOTPRINT, 2)


func _render_debug(output: Image) -> void:
	for edge: Rect2 in _edge_blockers:
		_draw_rect_outline(output, Rect2i(edge.position, edge.size), COLOR_EDGE, 2)
	for index: int in range(_centerline.size() - 1):
		_draw_line(output, _centerline[index], _centerline[index + 1], COLOR_CENTERLINE, 1)
	if _centerline.size() > 4:
		for ratio: float in [0.2, 0.5, 0.8]:
			var point_index: int = clampi(roundi(float(_centerline.size() - 1) * ratio), 0, _centerline.size() - 2)
			_draw_arrow(output, _centerline[point_index], _centerline[point_index + 1], COLOR_CENTERLINE)
	for result: Dictionary in _candidate_results:
		var point: Vector2 = result.get("point", Vector2.ZERO) as Vector2
		var color: Color = COLOR_ALLOWED if result.get("reason", &"" as StringName) == TowerPlacementValidator.REASON_ALLOWED else COLOR_REJECTED
		_draw_circle_outline(output, point, MEDIUM_FOOTPRINT_RADIUS, color, 3)
		_draw_rect_outline(output, Rect2i(point + MEDIUM_VISUAL_BOUNDS.position, MEDIUM_VISUAL_BOUNDS.size), COLOR_ENVELOPE, 1)
	for raw_point: Vector3 in _entry_blockers:
		_draw_circle_outline(output, Vector2(raw_point.x, raw_point.y), raw_point.z, Color("#f4c26b"), 2)
	for raw_point: Vector3 in _base_blockers:
		_draw_circle_outline(output, Vector2(raw_point.x, raw_point.y), raw_point.z, Color("#f18ca9"), 2)


func _blit_instance(output: Image, source: Image, instance: Dictionary) -> void:
	var position: Vector2 = _array_vector(instance.get("position_px", []) as Array)
	var scale_values: Array = instance.get("scale", [1.0, 1.0]) as Array
	var scale: Vector2 = _array_vector(scale_values)
	var anchor_name: String = String(instance.get("pivot_or_anchor", "top_left"))
	var anchor_ratio: Vector2 = Vector2.ZERO
	if anchor_name == "center":
		anchor_ratio = Vector2(0.5, 0.5)
	elif anchor_name == "bottom_center":
		anchor_ratio = Vector2(0.5, 1.0)
	_blit_anchor_scaled(output, source, position, scale, anchor_ratio, float(instance.get("rotation_deg", 0.0)))


func _blit_anchor_scaled(output: Image, source: Image, anchor_world: Vector2, scale: Vector2, anchor_ratio: Vector2, rotation_deg: float = 0.0) -> void:
	if source.is_empty():
		return
	var local_anchor: Vector2 = Vector2(source.get_width() * anchor_ratio.x, source.get_height() * anchor_ratio.y)
	var radians: float = deg_to_rad(rotation_deg)
	var radius: float = 0.0
	for corner: Vector2 in [
		Vector2.ZERO,
		Vector2(float(source.get_width()), 0.0),
		Vector2(0.0, float(source.get_height())),
		Vector2(float(source.get_width()), float(source.get_height())),
	]:
		var scaled_offset: Vector2 = (corner - local_anchor) * scale
		radius = maxf(radius, scaled_offset.length())
	radius += 2.0
	var begin: Vector2i = Vector2i(floori(anchor_world.x - radius), floori(anchor_world.y - radius))
	var end: Vector2i = Vector2i(ceili(anchor_world.x + radius), ceili(anchor_world.y + radius))
	for y: int in range(begin.y, end.y + 1):
		if y < 0 or y >= output.get_height():
			continue
		for x: int in range(begin.x, end.x + 1):
			if x < 0 or x >= output.get_width():
				continue
			var inverse: Vector2 = (Vector2(x, y) - anchor_world).rotated(-radians)
			var sample: Vector2 = local_anchor + Vector2(inverse.x / scale.x, inverse.y / scale.y)
			var sx: int = floori(sample.x)
			var sy: int = floori(sample.y)
			if sx < 0 or sy < 0 or sx >= source.get_width() or sy >= source.get_height():
				continue
			var color: Color = source.get_pixel(sx, sy)
			if color.a > 0.0:
				_composite_pixel(output, x, y, color)


func _scene_image(instance: Dictionary) -> Image:
	var path: String = String(instance.get("source_package", "")).path_join(String(instance.get("source_file", "")))
	return _scene_images.get(path, Image.new()) as Image


func _base_ground_image() -> Image:
	for raw_instance: Variant in _layout.get("instances", []) as Array:
		var instance: Dictionary = raw_instance as Dictionary
		if String(instance.get("category", "")) == "base_ground":
			return _scene_image(instance)
	return Image.new()


func _medium_envelope_spec() -> Dictionary:
	for raw_asset: Variant in _envelope.get("assets", []) as Array:
		var asset: Dictionary = raw_asset as Dictionary
		if String(asset.get("validation_role", "")) == "default_gate":
			return asset
	return {}


func _array_rect(values: Array) -> Rect2:
	return Rect2(float(values[0]), float(values[1]), float(values[2]), float(values[3])) if values.size() == 4 else Rect2()


func _count_alpha(image: Image) -> int:
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			count += 1 if image.get_pixel(x, y).a > 0.0 else 0
	return count


func _blit_alpha(destination: Image, source: Image, top_left: Vector2i) -> void:
	for y: int in source.get_height():
		var target_y: int = top_left.y + y
		if target_y < 0 or target_y >= destination.get_height():
			continue
		for x: int in source.get_width():
			var target_x: int = top_left.x + x
			if target_x < 0 or target_x >= destination.get_width():
				continue
			var foreground: Color = source.get_pixel(x, y)
			if foreground.a <= 0.0:
				continue
			_composite_pixel(destination, target_x, target_y, foreground)


func _composite_pixel(destination: Image, x: int, y: int, foreground: Color) -> void:
	var background: Color = destination.get_pixel(x, y)
	var output_alpha: float = foreground.a + background.a * (1.0 - foreground.a)
	var output_rgb: Vector3 = Vector3(foreground.r, foreground.g, foreground.b) * foreground.a + Vector3(background.r, background.g, background.b) * background.a * (1.0 - foreground.a)
	if output_alpha > 0.0:
		output_rgb /= output_alpha
	destination.set_pixel(x, y, Color(output_rgb.x, output_rgb.y, output_rgb.z, output_alpha))


func _draw_circle_outline(image: Image, center: Vector2, radius: float, color: Color, thickness: int) -> void:
	var circumference: int = maxi(16, ceili(TAU * radius * 1.5))
	for index: int in range(circumference):
		var angle: float = TAU * float(index) / float(circumference)
		_draw_marker(image, center + Vector2(cos(angle), sin(angle)) * radius, color, thickness)


func _write_full_scene_review() -> void:
	var text: String = """# Ch01 R4 完整场景 Godot 独立验证

状态：`production_wip`。`NON-FINAL TECHNICAL VALIDATION / 非正式技术验证`；`NOT PLACEMENT MASK / 不是放置遮罩`。

## 组装

- AssetKit 07.1：base ground 1、edge/corner blocker 8、entrance 1、base core with pedestal 1、Type-1 non-blocker 8。
- R4 road：沿已提交 geometry handoff 组装 23 个模块（12 straight、11 turn）；surface 与 border 保持 parent verifier 的 handoff/socket/pivot 测试。
- 06.3 提供 `straight_h` / `turn_r104_ne`；AssetKit 06 提供独立 `straight_v` / `turn_r84_ne`。
- 主城：`bottom_center (1306,1080)`、scale `(0.8,0.8)`；入口：`(0,430)`。

## 放置验证

- 使用正式 `TowerPlacementValidator`，medium footprint 半径 `22.32px`，visual envelope `128×102.4px`。
- base placeable inclusion 只读取 base ground alpha；本包没有 authoritative deploy mask。四边硬区以静态 rect blocker 输入，入口/主城以功能 circle blocker 输入。
- Type-1 仅渲染、不注入 blocker；visual envelope 仅报告，不扩大 blocker。

## 已知视觉债务（仅报告）

- 06.3 与 AssetKit 06 材质/高光差异。
- 直路/转弯可见接口缝。
- 包边周期性高光。

技术通过仅代表独立组装与 placement 接口可复现，不代表正式美术通过、资源状态晋级或允许接入 Demo。
"""
	var file: FileAccess = FileAccess.open(_output_dir.path_join(OUTPUT_FULL_REVIEW), FileAccess.WRITE)
	_assert_result("write full-scene technical review", file != null)
	if file != null:
		file.store_string(text)

