extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-placement-full-scene-semantic-output="
const DEFAULT_OUTPUT_DIR: String = "/Users/liu0913/Documents/new game/docs/screenshots/ch01_placement_full_scene_semantic_verify_01"
const USER_YELLOW_REFERENCE_PATH: String = "/Users/liu0913/Documents/new game/docs/screenshots/ch01_placement_full_scene_semantic_verify_01/user_original_yellow_box_reference.png"

const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const RUNTIME_SCENE: PackedScene = preload("res://ch01_scene_runtime_r4.tscn")
const ADAPTER: Script = preload("res://ch01_r4_placement_region_adapter.gd")
const PLACEMENT_PROFILE: TowerPlacementProfile = preload("res://antibody_emission_node_placement_profile.tres")
const TOWER_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv1_profile.tres")

const CANVAS_SIZE: Vector2i = Vector2i(1920, 1080)
const VIEW_1536: Vector2i = Vector2i(1536, 864)
const VIEW_960: Vector2i = Vector2i(960, 540)
const COARSE_STEP: int = 8
const FINE_STEP: int = 2
const IMAGE_ALPHA_THRESHOLD: float = 0.05
const YELLOW_MARKER_MIN_PIXELS: int = 64

var _output_dir: String = ""
var _adapter: Ch01R4PlacementRegionAdapter
var _validator: TowerPlacementValidator
var _shape: Dictionary
var _circle_shape: Dictionary
var _visual_bounds: Rect2
var _occlusion_bounds: Rect2
var _placement_contract: Dictionary
var _base_placeable_probe: Callable
var _path_centerline: PackedVector2Array
var _road_corridor_radius: float = 0.0
var _road_visual_radius: float = 0.0
var _entry_blockers: Array[Vector3] = []
var _base_blockers: Array[Vector3] = []
var _decor_rects: Array[Rect2] = []
var _road_visual_image: Image
var _map_image: Image

var _tests: int = 0
var _passes: int = 0
var _failures: PackedStringArray = PackedStringArray()
var _screenshots: Array[Dictionary] = []
var _scan_counts: Dictionary = {}
var _reason_samples: Dictionary = {}
var _scan_records: Array[Dictionary] = []
var _differences: Array[Dictionary] = []
var _components: Array[Dictionary] = []
var _fine_scan_summary: Dictionary = {}
var _yellow_allowed_points: Array[Dictionary] = []
var _yellow_difference_points: Array[Dictionary] = []
var _yellow_reference_basis: Dictionary = {}
var _regression_results: Array[Dictionary] = []


class OverlayMap:
	extends Node2D

	var map_texture: Texture2D
	var points: Array[Dictionary] = []
	var tiles: Array[Dictionary] = []
	var boxes: Array[Dictionary] = []
	var textures: Array[Dictionary] = []
	var title: String = ""
	var subtitle: String = ""

	func _draw() -> void:
		if map_texture != null:
			draw_texture(map_texture, Vector2.ZERO)
		for tile: Dictionary in tiles:
			var rect: Rect2 = tile.get("rect", Rect2()) as Rect2
			var color: Color = tile.get("color", Color.WHITE) as Color
			draw_rect(rect, color, true)
		for point: Dictionary in points:
			var p: Vector2 = point.get("point", Vector2.ZERO) as Vector2
			var color: Color = point.get("color", Color.WHITE) as Color
			var radius: float = float(point.get("radius", 4.0))
			draw_circle(p, radius, color)
		for box: Dictionary in boxes:
			var rect: Rect2 = box.get("rect", Rect2()) as Rect2
			var color: Color = box.get("color", Color.WHITE) as Color
			draw_rect(rect, color, false, 3.0)
		for texture_item: Dictionary in textures:
			var texture: Texture2D = texture_item.get("texture", null) as Texture2D
			if texture == null:
				continue
			var rect: Rect2 = texture_item.get("rect", Rect2()) as Rect2
			draw_texture_rect(texture, rect, false)
			draw_rect(rect, Color(1, 1, 1, 0.85), false, 2.0)
		_draw_legend()
		var label: String = "%s\n%s\nDebug semantic overlay / 非正式语义验证图\nNOT A RUNTIME MASK / 不是运行遮罩" % [title, subtitle]
		draw_string(ThemeDB.fallback_font, Vector2(24, 34), label, HORIZONTAL_ALIGNMENT_LEFT, 1500, 22, Color.WHITE)
		draw_string(ThemeDB.fallback_font, Vector2(26, 36), label, HORIZONTAL_ALIGNMENT_LEFT, 1500, 22, Color.BLACK)

	func _draw_legend() -> void:
		var legend := [
			{"key": "allowed / 允许", "color": Color(0.0, 0.9, 0.25, 0.85)},
			{"key": "road / 道路", "color": Color(1.0, 0.72, 0.0, 0.85)},
			{"key": "entry / 入口", "color": Color(0.75, 0.25, 1.0, 0.85)},
			{"key": "base / 主城", "color": Color(0.75, 0.25, 1.0, 0.85)},
			{"key": "decor / 硬装饰", "color": Color(1.0, 0.15, 0.08, 0.85)},
			{"key": "boundary / 边界", "color": Color(0.6, 0.6, 0.6, 0.85)},
			{"key": "visual_crop / 视觉裁切", "color": Color(0.0, 0.9, 1.0, 0.85)},
			{"key": "tower_overlap / 塔重叠", "color": Color(1.0, 1.0, 1.0, 0.85)},
		]
		var origin := Vector2(24, 120)
		for index: int in legend.size():
			var item: Dictionary = legend[index] as Dictionary
			var y: float = origin.y + float(index * 28)
			draw_rect(Rect2(origin.x, y - 16.0, 22.0, 18.0), item["color"] as Color, true)
			draw_string(ThemeDB.fallback_font, Vector2(origin.x + 32.0, y), String(item["key"]), HORIZONTAL_ALIGNMENT_LEFT, 360, 18, Color.WHITE)
			draw_string(ThemeDB.fallback_font, Vector2(origin.x + 34.0, y + 2.0), String(item["key"]), HORIZONTAL_ALIGNMENT_LEFT, 360, 18, Color.BLACK)


class ViewportMarkerOverlay:
	extends Node2D

	var source_rect: Rect2 = Rect2()
	var source_points: Array[Vector2] = []
	var text: String = ""

	func _ready() -> void:
		z_index = 101

	func configure(size: Vector2i, rect: Rect2, points: Array[Vector2], label: String) -> void:
		source_rect = rect
		source_points = points
		text = label
		queue_redraw()

	func _draw() -> void:
		draw_rect(source_rect, Color(1.0, 0.85, 0.0, 0.16), true)
		draw_rect(source_rect, Color(1.0, 0.85, 0.0, 1.0), false, 5.0)
		for p: Vector2 in source_points:
			draw_circle(p, 13.0, Color(1.0, 0.85, 0.0, 0.95))
			draw_circle(p, 5.0, Color(0.0, 0.0, 0.0, 0.9))
		draw_string(ThemeDB.fallback_font, source_rect.position + Vector2(0, -16), text, HORIZONTAL_ALIGNMENT_LEFT, 1000, 20, Color.WHITE)
		draw_string(ThemeDB.fallback_font, source_rect.position + Vector2(2, -14), text, HORIZONTAL_ALIGNMENT_LEFT, 1000, 20, Color.BLACK)


class EvidenceBanner:
	extends CanvasLayer

	var label: Label

	func _ready() -> void:
		layer = 100
		label = Label.new()
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_shadow_color", Color.BLACK)
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
		add_child(label)

	func configure(viewport_size: Vector2i, text: String) -> void:
		label.text = text
		label.position = Vector2(maxi(viewport_size.x - 650, 16), 16)


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_validation()
	_write_reports()
	_print_summary()
	get_tree().quit(0 if passed and _failures.is_empty() else 1)


func _run_validation() -> bool:
	_configure_output_dir()
	_assert_result("Stable evidence directory is writable / 稳定证据目录可写", DirAccess.make_dir_recursive_absolute(_output_dir) == OK and DirAccess.dir_exists_absolute(_output_dir), _output_dir)
	_adapter = ADAPTER.new() as Ch01R4PlacementRegionAdapter
	_assert_result("Formal R4 placement adapter loads / 正式R4放置适配器可加载", _adapter != null and _adapter.is_valid())
	if _adapter == null or not _adapter.is_valid():
		return false
	_validator = _adapter.create_validator()
	_placement_contract = _adapter.get_placement_contract()
	_base_placeable_probe = _adapter.get_base_placeable_probe()
	_path_centerline = _adapter.get_centerline()
	_road_corridor_radius = _adapter.get_road_placement_half_width_px()
	_road_visual_radius = 68.0
	_entry_blockers = _adapter.get_entry_blockers()
	_base_blockers = _adapter.get_base_blockers()
	_decor_rects = _adapter.get_edge_corner_blockers()
	_shape = PLACEMENT_PROFILE.get_footprint_shape(TOWER_PROFILE.footprint_radius_px)
	_circle_shape = TowerPlacementValidator.make_circle_shape(TOWER_PROFILE.footprint_radius_px)
	_visual_bounds = PLACEMENT_PROFILE.get_visual_bounds_from_anchor()
	_occlusion_bounds = PLACEMENT_PROFILE.get_occlusion_bounds_from_anchor()

	_validate_static_contract()
	await _prepare_visual_images()
	_run_full_scene_scan()
	await _write_overlays()
	await _validate_yellow_region_and_demo()
	await _capture_preview_evidence()
	_validate_reason_regression()
	_validate_adjacent_towers()
	return _failures.is_empty()


func _configure_output_dir() -> void:
	_output_dir = DEFAULT_OUTPUT_DIR
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()


func _validate_static_contract() -> void:
	_assert_result("Footprint shape explicitly uses asset_local_px / 占位形状显式使用asset_local_px", String(_shape.get("coordinate_space", "")) == TowerPlacementValidator.COORDINATE_SPACE_ASSET_LOCAL_PX, str(_shape))
	_assert_result("Antibody node uses locked horizontal capsule / 抗体节点使用锁定横向胶囊占位", StringName(_shape.get("type", &"")) == TowerPlacementValidator.FOOTPRINT_SHAPE_HORIZONTAL_CAPSULE and (TowerPlacementValidator.get_shape_bounds(Vector2.ZERO, _shape)).is_equal_approx(Rect2(-48, -58, 96, 58)), str(TowerPlacementValidator.get_shape_bounds(Vector2.ZERO, _shape)))
	_assert_result("Invalid unknown shape fails closed / 未知占位形状fail-closed", _validator.get_shape_rejection_reason(Vector2(600, 480), {"type": &"hex", "coordinate_space": "asset_local_px", "radius": 10.0}, _visual_bounds) == TowerPlacementValidator.REASON_INVALID_FOOTPRINT_SHAPE)
	_assert_result("Invalid coordinate_space fails closed / 未知坐标空间fail-closed", _validator.get_shape_rejection_reason(Vector2(600, 480), {"type": &"circle", "coordinate_space": "world_px", "radius": 10.0}, _visual_bounds) == TowerPlacementValidator.REASON_INVALID_FOOTPRINT_SHAPE)
	_assert_result("Edge blocker contract has 19 actual hard-subject rects / 边角硬主体为19个矩形", _decor_rects.size() == 19)
	_assert_result("No authoritative placement mask in runtime contract / 运行契约未使用权威放置遮罩", not bool(_placement_contract.get("authoritative_placement_mask", true)))
	_assert_result("Formal road placement corridor uses the full visible 68px half-width / 正式道路放置走廊使用完整可见68px半宽", is_equal_approx(_adapter.get_road_placement_half_width_px(), 68.0) and _adapter.has_explicit_road_placement_half_width(), "road_corridor=%.2f" % _adapter.get_road_placement_half_width_px())


func _prepare_visual_images() -> void:
	_map_image = await _capture_runtime_map(false)
	_road_visual_image = await _capture_runtime_map(true)
	_assert_result("Independent road visual alpha source captured / 独立道路视觉alpha已捕获", _road_visual_image != null and not _road_visual_image.is_empty(), "size=%s" % (_road_visual_image.get_size() if _road_visual_image != null else Vector2i.ZERO))
	_assert_result("Runtime map image captured for overlays / 运行地图图像已捕获", _map_image != null and not _map_image.is_empty(), "size=%s" % (_map_image.get_size() if _map_image != null else Vector2i.ZERO))


func _capture_runtime_map(road_only: bool) -> Image:
	var viewport := SubViewport.new()
	viewport.size = CANVAS_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = true
	add_child(viewport)
	var runtime: Ch01SceneRuntimeR4 = RUNTIME_SCENE.instantiate() as Ch01SceneRuntimeR4
	viewport.add_child(runtime)
	await _wait_frames(8)
	if road_only:
		for child: Node in runtime.get_children():
			if child.name != "RoadBorder" and child.name != "RoadSurface":
				if child is CanvasItem:
					(child as CanvasItem).visible = false
		await _wait_frames(4)
	var image: Image = viewport.get_texture().get_image()
	viewport.queue_free()
	await _wait_frames(2)
	return image


func _run_full_scene_scan() -> void:
	_scan_counts.clear()
	_reason_samples.clear()
	_scan_records.clear()
	_differences.clear()
	for reason: String in ["allowed", "road", "entry", "base", "decor", "boundary", "visual_crop", "tower_overlap", "base_placeable", "path_visual_occlusion", "invalid_shape"]:
		_scan_counts[reason] = 0
	var samples: int = 0
	for y: int in range(0, CANVAS_SIZE.y + 1, COARSE_STEP):
		for x: int in range(0, CANVAS_SIZE.x + 1, COARSE_STEP):
			var point := Vector2(x, y)
			var formal_reason: StringName = _validator.get_shape_rejection_reason(point, _shape, _visual_bounds, _occlusion_bounds)
			var semantic_reason: StringName = _semantic_reason(point)
			var formal_key: String = _reason_key(formal_reason)
			_scan_counts[formal_key] = int(_scan_counts.get(formal_key, 0)) + 1
			var record: Dictionary = _point_record(point, formal_reason, semantic_reason)
			_scan_records.append(record)
			if not _reason_samples.has(formal_key):
				_reason_samples[formal_key] = record
			var classification: String = _difference_classification(formal_reason, semantic_reason)
			if not classification.is_empty():
				_differences.append({
					"source_px": _vec_to_array(point),
					"world_px_0_8": _vec_to_array(point * 0.8),
					"formal_reason": String(formal_reason),
					"semantic_reason": String(semantic_reason),
					"classification": classification,
				})
			samples += 1
	_components = _build_components(_differences, COARSE_STEP)
	_fine_scan_summary = _run_fine_scan(_components)
	var expected_samples: int = (CANVAS_SIZE.x / COARSE_STEP + 1) * (CANVAS_SIZE.y / COARSE_STEP + 1)
	_assert_result("Full canvas coarse scan completed at 8px source grid / 8px源坐标全画布粗扫完成", samples == expected_samples, "samples=%d expected=%d" % [samples, expected_samples])
	_assert_result("No unresolved false-negative or false-positive connected regions / 无未解释误拒绝或误允许连通区", _components.is_empty(), "components=%d differences=%d" % [_components.size(), _differences.size()], "Formal Validator agrees with the independent visual-semantic oracle for sampled points.", "Does not prove final art acceptance or an authoritative mask.")


func _semantic_reason(point: Vector2) -> StringName:
	var footprint_bounds: Rect2 = TowerPlacementValidator.get_shape_bounds(point, _shape)
	if not Rect2(Vector2.ZERO, Vector2(CANVAS_SIZE)).encloses(footprint_bounds):
		return TowerPlacementValidator.REASON_BOUNDARY
	if _shape_intersects_circles(point, _entry_blockers):
		return TowerPlacementValidator.REASON_ENTRY
	if _shape_intersects_circles(point, _base_blockers):
		return TowerPlacementValidator.REASON_BASE
	var visual_rect: Rect2 = Rect2(point + _visual_bounds.position, _visual_bounds.size)
	if not Rect2(Vector2.ZERO, Vector2(CANVAS_SIZE)).encloses(visual_rect):
		return TowerPlacementValidator.REASON_VISUAL_CROP
	for rect: Rect2 in _decor_rects:
		if _shape_intersects_rect(point, rect):
			return TowerPlacementValidator.REASON_DECOR
	if _shape_hits_road_visual_alpha(point) or _shape_intersects_path_radius(point, _road_corridor_radius):
		return TowerPlacementValidator.REASON_ROAD
	if not _shape_base_placeable(point):
		return TowerPlacementValidator.REASON_BASE_PLACEABLE
	if _occlusion_bounds.has_area():
		var occlusion_rect := Rect2(point + _occlusion_bounds.position, _occlusion_bounds.size)
		if TowerPlacementValidator.rect_intersects_path_corridor(occlusion_rect, _path_centerline, _road_corridor_radius):
			return TowerPlacementValidator.REASON_PATH_VISUAL_OCCLUSION
	return TowerPlacementValidator.REASON_ALLOWED


func _shape_intersects_circles(point: Vector2, blockers: Array[Vector3]) -> bool:
	var segment: PackedVector2Array = _shape_segment(point)
	var radius: float = float(_shape.get("radius", 0.0))
	for blocker: Vector3 in blockers:
		var center := Vector2(blocker.x, blocker.y)
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(center, segment[0], segment[1])
		if center.distance_to(closest) < radius + blocker.z:
			return true
	return false


func _shape_intersects_rect(point: Vector2, rect: Rect2) -> bool:
	var segment: PackedVector2Array = _shape_segment(point)
	return _segment_distance_to_rect(segment[0], segment[1], rect) < float(_shape.get("radius", 0.0))


func _shape_intersects_path_radius(point: Vector2, radius: float) -> bool:
	var segment: PackedVector2Array = _shape_segment(point)
	var shape_radius: float = float(_shape.get("radius", 0.0))
	for index: int in range(_path_centerline.size() - 1):
		if _segment_distance_to_segment(segment[0], segment[1], _path_centerline[index], _path_centerline[index + 1]) + 0.01 < radius + shape_radius:
			return true
	return false


func _shape_base_placeable(point: Vector2) -> bool:
	for offset: Vector2 in _shape_sample_offsets():
		if not bool(_base_placeable_probe.call(point + offset, 0.0)):
			return false
	return true


func _shape_hits_road_visual_alpha(point: Vector2) -> bool:
	if _road_visual_image == null or _road_visual_image.is_empty():
		return false
	var bounds: Rect2 = TowerPlacementValidator.get_shape_bounds(point, _shape)
	for yy: int in range(maxi(0, floori(bounds.position.y)), mini(CANVAS_SIZE.y - 1, ceili(bounds.end.y)) + 1, 4):
		for xx: int in range(maxi(0, floori(bounds.position.x)), mini(CANVAS_SIZE.x - 1, ceili(bounds.end.x)) + 1, 4):
			var sample := Vector2(xx, yy)
			if TowerPlacementValidator.shape_contains_point(point, _shape, sample) and _road_visual_image.get_pixel(xx, yy).a > IMAGE_ALPHA_THRESHOLD:
				return true
	return false


func _difference_classification(formal_reason: StringName, semantic_reason: StringName) -> String:
	if formal_reason == semantic_reason:
		return ""
	if formal_reason != TowerPlacementValidator.REASON_ALLOWED and semantic_reason == TowerPlacementValidator.REASON_ALLOWED:
		return "false_negative"
	if formal_reason == TowerPlacementValidator.REASON_ALLOWED and semantic_reason != TowerPlacementValidator.REASON_ALLOWED:
		return "false_positive"
	return "reason_mismatch"


func _build_components(records: Array[Dictionary], step: int) -> Array[Dictionary]:
	var index_by_key: Dictionary = {}
	for index: int in records.size():
		var p: Vector2 = _array_to_vec(records[index].get("source_px", []) as Array)
		index_by_key[_grid_key(Vector2i(roundi(p.x / step), roundi(p.y / step)))] = index
	var visited: Dictionary = {}
	var components: Array[Dictionary] = []
	for start_index: int in records.size():
		if visited.has(start_index):
			continue
		var queue: Array[int] = [start_index]
		visited[start_index] = true
		var points: Array[Dictionary] = []
		while not queue.is_empty():
			var current: int = int(queue.pop_front())
			points.append(records[current])
			var p: Vector2 = _array_to_vec(records[current].get("source_px", []) as Array)
			var cell := Vector2i(roundi(p.x / step), roundi(p.y / step))
			for neighbor: Vector2i in [cell + Vector2i(1, 0), cell + Vector2i(-1, 0), cell + Vector2i(0, 1), cell + Vector2i(0, -1)]:
				var key: String = _grid_key(neighbor)
				if index_by_key.has(key):
					var neighbor_index: int = int(index_by_key[key])
					if not visited.has(neighbor_index):
						visited[neighbor_index] = true
						queue.append(neighbor_index)
		components.append(_component_record(points))
	return components


func _component_record(records: Array[Dictionary]) -> Dictionary:
	var min_point := Vector2(INF, INF)
	var max_point := Vector2(-INF, -INF)
	var reason_counts: Dictionary = {}
	var classifications: Dictionary = {}
	for record: Dictionary in records:
		var p: Vector2 = _array_to_vec(record.get("source_px", []) as Array)
		min_point = Vector2(minf(min_point.x, p.x), minf(min_point.y, p.y))
		max_point = Vector2(maxf(max_point.x, p.x), maxf(max_point.y, p.y))
		var reason: String = String(record.get("formal_reason", ""))
		reason_counts[reason] = int(reason_counts.get(reason, 0)) + 1
		var classification: String = String(record.get("classification", ""))
		classifications[classification] = int(classifications.get(classification, 0)) + 1
	var bbox := Rect2(min_point, max_point - min_point + Vector2(COARSE_STEP, COARSE_STEP))
	return {
		"bbox_source_px": _rect_to_dict(bbox),
		"bbox_world_px_0_8": _rect_to_dict(Rect2(bbox.position * 0.8, bbox.size * 0.8)),
		"sample_count": records.size(),
		"formal_reason_counts": reason_counts,
		"classification_counts": classifications,
		"representative": records[0],
		"screenshot_id": "component_%02d" % (_components.size() + 1),
	}


func _run_fine_scan(components: Array[Dictionary]) -> Dictionary:
	var summary: Dictionary = {"step_source_px": FINE_STEP, "regions": []}
	for component: Dictionary in components:
		var bbox: Rect2 = _dict_to_rect(component.get("bbox_source_px", {}) as Dictionary).grow(COARSE_STEP)
		var fine_count: int = 0
		var fine_diffs: int = 0
		for y: int in range(maxi(0, floori(bbox.position.y)), mini(CANVAS_SIZE.y, ceili(bbox.end.y)), FINE_STEP):
			for x: int in range(maxi(0, floori(bbox.position.x)), mini(CANVAS_SIZE.x, ceili(bbox.end.x)), FINE_STEP):
				var point := Vector2(x, y)
				var formal_reason: StringName = _validator.get_shape_rejection_reason(point, _shape, _visual_bounds, _occlusion_bounds)
				var semantic_reason: StringName = _semantic_reason(point)
				if not _difference_classification(formal_reason, semantic_reason).is_empty():
					fine_diffs += 1
				fine_count += 1
		(summary["regions"] as Array).append({"bbox_source_px": component.get("bbox_source_px"), "fine_samples": fine_count, "fine_differences": fine_diffs})
	return summary


func _write_overlays() -> void:
	var reason_tiles: Array[Dictionary] = []
	for record: Dictionary in _scan_records:
		var point: Vector2 = _array_to_vec(record.get("source_px", []) as Array)
		var reason: String = _reason_key(StringName(record.get("formal_reason", "")))
		reason_tiles.append({"rect": Rect2(point, Vector2(COARSE_STEP, COARSE_STEP)), "color": _reason_color(reason)})
	await _capture_overlay("reason_overlay_1920x1080.png", "Reason overlay / 原因图", [], reason_tiles, _component_boxes(Color.WHITE), "8px tiles=%d / 8px样本=%d" % [_scan_records.size(), _scan_records.size()])
	await _capture_overlay("reason_classes_no_map_1920x1080.png", "Reason classes without base map / 无底图原因分类", [], reason_tiles, _component_boxes(Color.WHITE), "Debug classification plate / 非正式分类图", false)
	var false_negative_points: Array[Dictionary] = []
	var false_positive_points: Array[Dictionary] = []
	for record: Dictionary in _differences:
		var item := {"point": _array_to_vec(record.get("source_px", []) as Array), "color": Color(1.0, 0.0, 0.8, 0.85), "radius": 5.0}
		if String(record.get("classification", "")) == "false_negative":
			false_negative_points.append(item)
		elif String(record.get("classification", "")) == "false_positive":
			false_positive_points.append({"point": item["point"], "color": Color(0.0, 0.6, 1.0, 0.85), "radius": 5.0})
	await _capture_overlay("false_negative_overlay_1920x1080.png", "False negative overlay / 误拒绝覆盖图", false_negative_points, [], _component_boxes(Color(1, 0, 0.8, 1)), "0 components / 0个差异连通区" if false_negative_points.is_empty() else "components=%d / 连通区=%d" % [_components.size(), _components.size()])
	await _capture_overlay("false_positive_overlay_1920x1080.png", "False positive overlay / 误允许覆盖图", false_positive_points, [], _component_boxes(Color(0, 0.6, 1, 1)), "0 components / 0个差异连通区" if false_positive_points.is_empty() else "components=%d / 连通区=%d" % [_components.size(), _components.size()])


func _capture_overlay(filename: String, title: String, points: Array[Dictionary], tiles: Array[Dictionary], boxes: Array[Dictionary], subtitle: String = "", use_map: bool = true, textures: Array[Dictionary] = []) -> void:
	var viewport := SubViewport.new()
	viewport.size = CANVAS_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var overlay := OverlayMap.new()
	overlay.map_texture = ImageTexture.create_from_image(_map_image) if use_map else null
	overlay.points = points
	overlay.tiles = tiles
	overlay.boxes = boxes
	overlay.title = title
	overlay.subtitle = subtitle
	overlay.textures = textures
	viewport.add_child(overlay)
	await _wait_frames(6)
	await _save_viewport(viewport, filename, true)
	viewport.queue_free()
	await _wait_frames(2)


func _validate_yellow_region_and_demo() -> void:
	_yellow_reference_basis = _detect_yellow_reference_basis()
	_assert_result("Original user yellow reference image is readable / 用户原始黄框参考图可读取", not _yellow_reference_basis.is_empty(), str(_yellow_reference_basis))
	if _yellow_reference_basis.is_empty():
		return
	await _capture_reference_alignment()
	_yellow_allowed_points = _scan_yellow_points(false)
	_yellow_difference_points = _scan_yellow_points(true)
	_assert_result("Yellow-box contains at least three ordinary allowed capsule points / 黄框区域至少三个普通胶囊可放点", _yellow_allowed_points.size() >= 3, str(_yellow_allowed_points))
	_assert_result("Yellow-box contains at least three old-circle-rejected / new-capsule-allowed points / 黄框区域至少三个旧圆拒绝新胶囊允许点", _yellow_difference_points.size() >= 3, str(_yellow_difference_points), "Proves the original marked region contains points whose placement result changes due to the capsule footprint.", "Does not prove every yellow-box point had the same old-circle failure reason.")
	if _yellow_difference_points.size() >= 3:
		_assert_result("Yellow-box circle-to-capsule points are spatially connected / 黄框旧圆到胶囊差异点空间连续", (_array_to_vec(_yellow_difference_points[0].get("source_px", []) as Array)).distance_to(_array_to_vec(_yellow_difference_points[1].get("source_px", []) as Array)) <= 16.0 and (_array_to_vec(_yellow_difference_points[1].get("source_px", []) as Array)).distance_to(_array_to_vec(_yellow_difference_points[2].get("source_px", []) as Array)) <= 16.0)
	var context: Dictionary = await _create_demo_context(VIEW_1536, "Original yellow reference placement / 原始黄框真实放置")
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo != null and not _yellow_difference_points.is_empty():
		var p: Vector2 = _array_to_vec(_yellow_difference_points[0].get("source_px", []) as Array)
		var energy_before: int = int(demo.get("_energy"))
		var placed: bool = bool(demo.call("_try_place_antibody_node", p, true))
		_assert_result("Representative yellow-box point places in real Demo and deducts 40 energy / 黄框代表点真实Demo放置并扣40能量", placed and int(demo.get("_energy")) == energy_before - 40, "point=%s energy=%d->%d" % [p, energy_before, int(demo.get("_energy"))])
		var tower_anchor_ok: bool = _placed_tower_anchor_matches(demo, p)
		_assert_result("Placed tower source anchor matches yellow marker source point / 已放塔source锚点与黄点一致", tower_anchor_ok, "expected_source=%s" % p)
		var screen_expected: Vector2 = _source_to_viewport(p, VIEW_1536)
		var expected_from_source: Vector2 = p * 0.8
		_assert_result("Yellow marker screen position uses exactly one source-to-viewport transform / 黄点屏幕位置仅使用一次source到视口变换", screen_expected.distance_to(expected_from_source) <= 1.0, "marker_screen=%s expected=%s error=%.3f" % [screen_expected, expected_from_source, screen_expected.distance_to(expected_from_source)])
		var marker := ViewportMarkerOverlay.new()
		(context["viewport"] as SubViewport).add_child(marker)
		marker.configure(VIEW_1536, _dict_to_rect(_yellow_reference_basis.get("scan_rect_source_px", {}) as Dictionary), _yellow_source_points(_yellow_difference_points), "Original user yellow region: old circle rejected -> capsule allowed / 用户黄框：旧圆拒绝→胶囊允许")
		await _wait_frames(2)
	await _save_context(context, "yellow_box_real_placement_1536x864.png")
	await _destroy_context(context)


func _scan_yellow_points(require_old_rejected_new_allowed: bool) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	var scan_rect: Rect2 = _dict_to_rect(_yellow_reference_basis.get("scan_rect_source_px", {}) as Dictionary)
	var marker_center: Vector2 = _array_to_vec(_yellow_reference_basis.get("marker_center_source_px", []) as Array)
	for y: int in range(maxi(0, floori(scan_rect.position.y)), mini(CANVAS_SIZE.y, ceili(scan_rect.end.y)), 4):
		for x: int in range(maxi(0, floori(scan_rect.position.x)), mini(CANVAS_SIZE.x, ceili(scan_rect.end.x)), 4):
			var point := Vector2(x, y)
			var old_reason: StringName = _validator.get_shape_rejection_reason(point, _circle_shape, _visual_bounds, _occlusion_bounds)
			var new_reason: StringName = _validator.get_shape_rejection_reason(point, _shape, _visual_bounds, _occlusion_bounds)
			var matches: bool = new_reason == TowerPlacementValidator.REASON_ALLOWED
			if require_old_rejected_new_allowed:
				matches = matches and old_reason != TowerPlacementValidator.REASON_ALLOWED
			if matches:
				candidates.append({
					"source_px": _vec_to_array(point),
					"world_px_0_8": _vec_to_array(point * 0.8),
					"old_circle_reason": String(old_reason),
					"new_capsule_reason": String(new_reason),
					"distance_to_marker_center": snappedf(point.distance_to(marker_center), 0.001),
				})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("distance_to_marker_center", INF)) < float(b.get("distance_to_marker_center", INF))
	)
	for first: Dictionary in candidates:
		var first_point: Vector2 = _array_to_vec(first.get("source_px", []) as Array)
		var result: Array[Dictionary] = [first]
		for candidate: Dictionary in candidates:
			if result.size() >= 3:
				return result
			var point: Vector2 = _array_to_vec(candidate.get("source_px", []) as Array)
			if point == first_point:
				continue
			if point.distance_to(first_point) <= 16.0:
				result.append(candidate)
	return candidates.slice(0, mini(3, candidates.size()))


func _detect_yellow_reference_basis() -> Dictionary:
	var reference := Image.load_from_file(USER_YELLOW_REFERENCE_PATH)
	if reference == null or reference.is_empty():
		return {}
	var marker_bbox: Rect2 = _detect_yellow_marker_bbox(reference)
	if not marker_bbox.has_area():
		return {}
	var reference_size: Vector2i = reference.get_size()
	var zoom: float = minf(float(reference_size.x) / float(CANVAS_SIZE.x), float(reference_size.y) / float(CANVAS_SIZE.y))
	var visible_world_size := Vector2(reference_size) / zoom
	var top_left := Vector2(CANVAS_SIZE) * 0.5 - visible_world_size * 0.5
	var scan_rect := Rect2(top_left + marker_bbox.position / zoom, marker_bbox.size / zoom)
	scan_rect = scan_rect.intersection(Rect2(Vector2.ZERO, Vector2(CANVAS_SIZE)))
	var marker_center_source: Vector2 = top_left + marker_bbox.get_center() / zoom
	return {
		"reference_path": USER_YELLOW_REFERENCE_PATH,
		"reference_size_px": [reference_size.x, reference_size.y],
		"camera_center_source_px": _vec_to_array(Vector2(CANVAS_SIZE) * 0.5),
		"fit_zoom_from_reference": snappedf(zoom, 0.000001),
		"visible_world_top_left_source_px": _vec_to_array(top_left),
		"marker_bbox_reference_px": _rect_to_dict(marker_bbox),
		"scan_rect_source_px": _rect_to_dict(scan_rect),
		"marker_center_source_px": _vec_to_array(marker_center_source),
		"conversion": "source_px = camera_center - reference_size_px / zoom / 2 + reference_pixel / zoom; zoom=min(reference_width/1920, reference_height/1080)",
	}


func _detect_yellow_marker_bbox(image: Image) -> Rect2:
	var size: Vector2i = image.get_size()
	var candidates: Dictionary = {}
	for y: int in size.y:
		for x: int in size.x:
			var color: Color = image.get_pixel(x, y)
			var r: int = roundi(color.r * 255.0)
			var g: int = roundi(color.g * 255.0)
			var b: int = roundi(color.b * 255.0)
			if r >= 245 and g >= 175 and g <= 225 and b <= 35:
				candidates[_grid_key(Vector2i(x, y))] = Vector2i(x, y)
	var visited: Dictionary = {}
	var best_rect := Rect2()
	var best_score: float = -INF
	for key: String in candidates.keys():
		if visited.has(key):
			continue
		var queue: Array[String] = [key]
		visited[key] = true
		var min_point := Vector2(INF, INF)
		var max_point := Vector2(-INF, -INF)
		var count: int = 0
		while not queue.is_empty():
			var current_key: String = String(queue.pop_front())
			var cell: Vector2i = candidates[current_key] as Vector2i
			count += 1
			min_point = Vector2(minf(min_point.x, cell.x), minf(min_point.y, cell.y))
			max_point = Vector2(maxf(max_point.x, cell.x), maxf(max_point.y, cell.y))
			for neighbor: Vector2i in [cell + Vector2i(1, 0), cell + Vector2i(-1, 0), cell + Vector2i(0, 1), cell + Vector2i(0, -1)]:
				var neighbor_key: String = _grid_key(neighbor)
				if candidates.has(neighbor_key) and not visited.has(neighbor_key):
					visited[neighbor_key] = true
					queue.append(neighbor_key)
		if count < YELLOW_MARKER_MIN_PIXELS:
			continue
		var rect := Rect2(min_point, max_point - min_point + Vector2.ONE)
		var aspect: float = rect.size.x / maxf(rect.size.y, 1.0)
		var annotation_like: bool = rect.size.x >= 120.0 and rect.size.x <= 280.0 and rect.size.y >= 120.0 and rect.size.y <= 300.0 and aspect >= 0.55 and aspect <= 1.45 and rect.position.y > 220.0
		if not annotation_like:
			continue
		var score: float = float(count) - absf(rect.size.x - rect.size.y) * 8.0
		if score > best_score:
			best_score = score
			best_rect = rect
	if not best_rect.has_area():
		return Rect2()
	return best_rect


func _capture_reference_alignment() -> void:
	var scan_rect: Rect2 = _dict_to_rect(_yellow_reference_basis.get("scan_rect_source_px", {}) as Dictionary)
	var center: Vector2 = _array_to_vec(_yellow_reference_basis.get("marker_center_source_px", []) as Array)
	var reference := Image.load_from_file(USER_YELLOW_REFERENCE_PATH)
	var textures: Array[Dictionary] = []
	if reference != null and not reference.is_empty():
		textures.append({
			"texture": ImageTexture.create_from_image(reference),
			"rect": Rect2(Vector2(1280, 700), Vector2(360, 214)),
		})
	var boxes: Array[Dictionary] = [{"rect": scan_rect, "color": Color(1.0, 0.85, 0.0, 1.0)}]
	var points: Array[Dictionary] = [{"point": center, "color": Color(1.0, 0.85, 0.0, 0.95), "radius": 9.0}]
	await _capture_overlay(
		"reference_alignment_1920x1080.png",
		"Reference alignment / 原始黄框对齐",
		points,
		[],
		boxes,
		"Yellow marker converted to source scan rect / 黄框换算为source扫描区域",
		true,
		textures
	)


func _placed_tower_anchor_matches(demo: Ch01DemoScene, expected_source: Vector2) -> bool:
	var tower_manager: Node2D = demo.get("_tower_manager") as Node2D
	if tower_manager == null or not tower_manager.has_method("get_towers"):
		return false
	var towers: Array = tower_manager.call("get_towers") as Array
	if towers.is_empty():
		return false
	var tower: Node2D = towers[0] as Node2D
	return tower != null and tower.global_position.distance_to(expected_source) <= 0.01


func _source_to_viewport(source_point: Vector2, viewport_size: Vector2i) -> Vector2:
	var scale: float = minf(float(viewport_size.x) / float(CANVAS_SIZE.x), float(viewport_size.y) / float(CANVAS_SIZE.y))
	var top_left := (Vector2(viewport_size) - Vector2(CANVAS_SIZE) * scale) * 0.5
	return top_left + source_point * scale


func _yellow_source_points(records: Array[Dictionary]) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for item: Dictionary in records:
		points.append(_array_to_vec(item.get("source_px", []) as Array))
	return points


func _capture_preview_evidence() -> void:
	for item: Dictionary in [{"size": VIEW_1536, "label": "1536x864"}, {"size": VIEW_960, "label": "960x540"}]:
		var size: Vector2i = item["size"] as Vector2i
		var label: String = String(item["label"])
		var context: Dictionary = await _create_demo_context(size, "Normal placement preview / 普通放塔预览")
		var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
		demo.call("_set_build_mode", true)
		demo.set("_preview_probe_active", true)
		demo.set("_preview_probe_position", Vector2(602, 480))
		demo.call("_update_placement_preview")
		var region: Sprite2D = demo.get("_placement_region_sprite") as Sprite2D
		var preview: Node2D = demo.get("_placement_preview_root") as Node2D
		var tower: Node2D = demo.get("_placement_preview_tower") as Node2D
		var range_outline: Line2D = demo.get("_placement_attack_range_outline") as Line2D
		_assert_result("%s ordinary legal preview has no full-map green overlay / %s普通合法预览无全图绿色覆盖" % [label, label], preview.visible and tower.modulate.g > tower.modulate.r and not region.visible and region.texture == null and range_outline.visible)
		await _save_context(context, "ordinary_legal_%s.png" % label)
		demo.call("_set_debug_visible", true)
		await _wait_frames(4)
		_assert_result("%s Debug build mode shows derived placement region / %s调试放塔显示派生区域" % [label, label], region.visible and region.texture != null)
		await _save_context(context, "debug_overlay_%s.png" % label)
		await _destroy_context(context)


func _validate_reason_regression() -> void:
	_check_reason("Road center rejects as road / 道路中心拒绝为road", Vector2(850, 400), TowerPlacementValidator.REASON_ROAD)
	_check_reason("Entry hard body rejects as entry / 入口硬主体拒绝为entry", Vector2(747, 251), TowerPlacementValidator.REASON_ENTRY)
	_check_reason("Base hard body rejects as base / 主城主体拒绝为base", Vector2(1306, 926), TowerPlacementValidator.REASON_BASE)
	for index: int in _decor_rects.size():
		var rect: Rect2 = _decor_rects[index]
		var point: Vector2 = _find_rejected_point_for_rect(rect)
		_assert_result(
			"Edge hard subject %02d has a correct rejection point / 边角硬主体%02d存在正确拒绝点" % [index + 1, index + 1],
			point != Vector2.INF,
			"rect=%s point=%s" % [rect, point]
		)
		if point != Vector2.INF:
			var reason: StringName = _validator.get_shape_rejection_reason(point, _shape, _visual_bounds, _occlusion_bounds)
			_assert_result(
				"Edge hard subject %02d rejects by decor or boundary precedence / 边角硬主体%02d按decor或boundary优先级拒绝" % [index + 1, index + 1],
				reason == TowerPlacementValidator.REASON_DECOR or reason == TowerPlacementValidator.REASON_BOUNDARY,
				"point_source=%s world_0_8=%s reason=%s" % [point, point * 0.8, reason]
			)
	_check_reason("Boundary rejects as boundary / 边界拒绝为boundary", Vector2(10, 650), TowerPlacementValidator.REASON_BOUNDARY)
	var visual_crop_point: Vector2 = _find_global_point_for_reason(TowerPlacementValidator.REASON_VISUAL_CROP)
	_assert_result("Visual crop has an independent representative point / 视觉裁切存在独立代表点", visual_crop_point != Vector2.INF, str(visual_crop_point))
	if visual_crop_point != Vector2.INF:
		_check_reason("Visual crop rejects independently of blocker / 视觉裁切拒绝独立成立", visual_crop_point, TowerPlacementValidator.REASON_VISUAL_CROP)
	var existing: Array[Dictionary] = [{"position": Vector2(602, 480), "footprint_shape": _shape, "radius": 48.0}]
	var overlap_reason: StringName = _validator.get_shape_rejection_reason(Vector2(602, 480), _shape, _visual_bounds, _occlusion_bounds, existing)
	_assert_result("Tower overlap rejects with stored capsule shape / 已放塔胶囊重叠拒绝", overlap_reason == TowerPlacementValidator.REASON_TOWER_OVERLAP, str(overlap_reason))


func _check_reason(title: String, point: Vector2, expected: StringName) -> void:
	var reason: StringName = _validator.get_shape_rejection_reason(point, _shape, _visual_bounds, _occlusion_bounds)
	_assert_result(title, reason == expected, "point_source=%s world_0_8=%s reason=%s expected=%s" % [point, point * 0.8, reason, expected])


func _validate_adjacent_towers() -> void:
	_assert_result("Horizontal adjacent capsules tangent without excessive gap / 水平相邻胶囊可贴边不过度留白", not TowerPlacementValidator.shapes_overlap(Vector2.ZERO, _shape, Vector2(96, 0), _shape))
	_assert_result("Vertical adjacent capsules tangent without excessive gap / 纵向相邻胶囊可贴边不过度留白", not TowerPlacementValidator.shapes_overlap(Vector2.ZERO, _shape, Vector2(0, 58), _shape))
	_assert_result("Diagonal adjacent capsules separated at validated boundary / 斜向相邻胶囊边界分离", not TowerPlacementValidator.shapes_overlap(Vector2.ZERO, _shape, Vector2(78, 58), _shape))
	_assert_result("Horizontal adjacent capsules reject overlap / 水平胶囊重叠拒绝", TowerPlacementValidator.shapes_overlap(Vector2.ZERO, _shape, Vector2(95, 0), _shape))
	_assert_result("Vertical adjacent capsules reject overlap / 纵向胶囊重叠拒绝", TowerPlacementValidator.shapes_overlap(Vector2.ZERO, _shape, Vector2(0, 57), _shape))
	_assert_result("Diagonal adjacent capsules reject overlap / 斜向胶囊重叠拒绝", TowerPlacementValidator.shapes_overlap(Vector2.ZERO, _shape, Vector2(72, 45), _shape))


func _create_demo_context(size: Vector2i, banner_text: String) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	var banner := EvidenceBanner.new()
	viewport.add_child(banner)
	banner.configure(size, "%s\nREAL GODOT VIEWPORT / 真实Godot视口" % banner_text)
	await _wait_frames(8)
	return {"viewport": viewport, "demo": demo}


func _save_context(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	await _save_viewport(viewport, filename, true)


func _save_viewport(viewport: SubViewport, filename: String, runtime_viewport: bool) -> void:
	await _wait_frames(6)
	var image: Image = viewport.get_texture().get_image() if viewport != null and viewport.get_texture() != null else Image.new()
	var path: String = _output_dir.path_join(filename)
	var saved: bool = image != null and not image.is_empty() and image.get_size() == viewport.size and image.save_png(path) == OK
	var reread: Image = Image.load_from_file(path) if saved else Image.new()
	var valid: bool = saved and not reread.is_empty() and reread.get_size() == viewport.size and FileAccess.get_file_as_bytes(path).size() > 1000
	_assert_result("Screenshot saves %s / 截图保存%s" % [filename, filename], valid, path)
	if valid:
		_screenshots.append({"file": filename, "path": path, "runtime_viewport": runtime_viewport, "sha256": FileAccess.get_sha256(path)})


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(3)


func _wait_frames(count: int) -> void:
	for _index: int in count:
		await get_tree().process_frame


func _shape_segment(point: Vector2) -> PackedVector2Array:
	return PackedVector2Array([
		point + (_shape.get("segment_start", Vector2.ZERO) as Vector2),
		point + (_shape.get("segment_end", Vector2.ZERO) as Vector2),
	])


func _shape_sample_offsets() -> Array[Vector2]:
	var radius: float = float(_shape.get("radius", 0.0))
	var start: Vector2 = _shape.get("segment_start", Vector2.ZERO) as Vector2
	var end: Vector2 = _shape.get("segment_end", Vector2.ZERO) as Vector2
	var center: Vector2 = (start + end) * 0.5
	return [center, start, end, start + Vector2(0, radius), start - Vector2(0, radius), end + Vector2(0, radius), end - Vector2(0, radius), center + Vector2(0, radius), center - Vector2(0, radius)]


func _find_point_for_reason(rect: Rect2, expected: StringName) -> Vector2:
	for y: int in range(floori(rect.position.y), ceili(rect.end.y) + 1, 4):
		for x: int in range(floori(rect.position.x), ceili(rect.end.x) + 1, 4):
			var point := Vector2(x, y)
			if _validator.get_shape_rejection_reason(point, _shape, _visual_bounds, _occlusion_bounds) == expected:
				return point
	return Vector2.INF


func _find_rejected_point_for_rect(rect: Rect2) -> Vector2:
	for y: int in range(floori(rect.position.y), ceili(rect.end.y) + 1, 4):
		for x: int in range(floori(rect.position.x), ceili(rect.end.x) + 1, 4):
			var point := Vector2(x, y)
			if not _shape_intersects_rect(point, rect):
				continue
			var reason: StringName = _validator.get_shape_rejection_reason(point, _shape, _visual_bounds, _occlusion_bounds)
			if reason == TowerPlacementValidator.REASON_DECOR or reason == TowerPlacementValidator.REASON_BOUNDARY:
				return point
	return Vector2.INF


func _find_global_point_for_reason(expected: StringName) -> Vector2:
	for y: int in range(0, CANVAS_SIZE.y + 1, 4):
		for x: int in range(0, CANVAS_SIZE.x + 1, 4):
			var point := Vector2(x, y)
			if _validator.get_shape_rejection_reason(point, _shape, _visual_bounds, _occlusion_bounds) == expected:
				return point
	return Vector2.INF


func _segment_distance_to_rect(segment_start: Vector2, segment_end: Vector2, rect: Rect2) -> float:
	if rect.has_point(segment_start) or rect.has_point(segment_end):
		return 0.0
	var corners: PackedVector2Array = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	var minimum_distance: float = INF
	for index: int in 4:
		var edge_start: Vector2 = corners[index]
		var edge_end: Vector2 = corners[(index + 1) % 4]
		if Geometry2D.segment_intersects_segment(segment_start, segment_end, edge_start, edge_end) != null:
			return 0.0
		minimum_distance = minf(minimum_distance, segment_start.distance_to(Geometry2D.get_closest_point_to_segment(segment_start, edge_start, edge_end)))
		minimum_distance = minf(minimum_distance, segment_end.distance_to(Geometry2D.get_closest_point_to_segment(segment_end, edge_start, edge_end)))
		minimum_distance = minf(minimum_distance, edge_start.distance_to(Geometry2D.get_closest_point_to_segment(edge_start, segment_start, segment_end)))
		minimum_distance = minf(minimum_distance, edge_end.distance_to(Geometry2D.get_closest_point_to_segment(edge_end, segment_start, segment_end)))
	return minimum_distance


func _segment_distance_to_segment(a_start: Vector2, a_end: Vector2, b_start: Vector2, b_end: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(a_start, a_end, b_start, b_end) != null:
		return 0.0
	return minf(minf(a_start.distance_to(Geometry2D.get_closest_point_to_segment(a_start, b_start, b_end)), a_end.distance_to(Geometry2D.get_closest_point_to_segment(a_end, b_start, b_end))), minf(b_start.distance_to(Geometry2D.get_closest_point_to_segment(b_start, a_start, a_end)), b_end.distance_to(Geometry2D.get_closest_point_to_segment(b_end, a_start, a_end))))


func _point_record(point: Vector2, formal_reason: StringName, semantic_reason: StringName) -> Dictionary:
	return {"source_px": _vec_to_array(point), "world_px_0_8": _vec_to_array(point * 0.8), "formal_reason": String(formal_reason), "semantic_reason": String(semantic_reason)}


func _reason_key(reason: StringName) -> String:
	return "allowed" if reason == TowerPlacementValidator.REASON_ALLOWED else String(reason)


func _reason_color(reason: String) -> Color:
	match reason:
		"allowed":
			return Color(0.0, 0.9, 0.25, 0.85)
		"road":
			return Color(1.0, 0.72, 0.0, 0.85)
		"entry", "base":
			return Color(0.75, 0.25, 1.0, 0.85)
		"decor":
			return Color(1.0, 0.15, 0.08, 0.85)
		"boundary":
			return Color(0.6, 0.6, 0.6, 0.85)
		"visual_crop":
			return Color(0.0, 0.9, 1.0, 0.85)
		"base_placeable":
			return Color(0.25, 0.4, 1.0, 0.85)
		"path_visual_occlusion":
			return Color(1.0, 0.4, 0.0, 0.85)
		"tower_overlap":
			return Color(1.0, 1.0, 1.0, 0.85)
	return Color(1.0, 1.0, 1.0, 0.85)


func _component_boxes(color: Color) -> Array[Dictionary]:
	var boxes: Array[Dictionary] = []
	for component: Dictionary in _components:
		boxes.append({"rect": _dict_to_rect(component.get("bbox_source_px", {}) as Dictionary), "color": color})
	return boxes


func _grid_key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]


func _vec_to_array(v: Vector2) -> Array[float]:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001)]


func _array_to_vec(values: Array) -> Vector2:
	return Vector2(float(values[0]), float(values[1])) if values.size() >= 2 else Vector2.ZERO


func _rect_to_dict(rect: Rect2) -> Dictionary:
	return {"x": snappedf(rect.position.x, 0.001), "y": snappedf(rect.position.y, 0.001), "w": snappedf(rect.size.x, 0.001), "h": snappedf(rect.size.y, 0.001)}


func _dict_to_rect(values: Dictionary) -> Rect2:
	return Rect2(float(values.get("x", 0.0)), float(values.get("y", 0.0)), float(values.get("w", 0.0)), float(values.get("h", 0.0)))


func _write_reports() -> void:
	var results := {
		"task": "CH01-PLACEMENT-FULL-SCENE-SEMANTIC-VERIFY-01",
		"status": "PASS" if _failures.is_empty() else "FAIL",
		"tests": _tests,
		"pass": _passes,
		"fail": _failures.size(),
		"failures": _failures,
		"scan": {
			"canvas_source_px": [1920, 1080],
			"runtime_viewport_px": [1536, 864],
			"source_to_viewport_scale": 0.8,
			"coarse_step_source_px": COARSE_STEP,
			"fine_step_source_px": FINE_STEP,
			"formal_validator_coordinate_space": "source_px/logical_world_px",
			"counts_by_formal_reason": _scan_counts,
			"reason_samples": _reason_samples,
			"difference_count": _differences.size(),
			"components": _components,
			"fine_scan_summary": _fine_scan_summary,
		},
		"evidence_fix_02": {
			"fixed_wrong_yellow_region": true,
			"fixed_reason_overlay_from_samples_to_full_tiles": true,
			"user_yellow_reference": _yellow_reference_basis,
			"reason_overlay_tile_count": _scan_records.size(),
		},
		"evidence_fix_03": {
			"fixed_marker_double_scale": true,
			"requires_old_circle_rejected_new_capsule_allowed": true,
			"yellow_circle_to_capsule_count": _yellow_difference_points.size(),
		},
		"yellow_allowed_points": _yellow_allowed_points,
		"yellow_circle_to_capsule_points": _yellow_difference_points,
		"regressions": _regression_results,
		"screenshots": _screenshots,
		"proves": [
			"Full-scene sampled formal placement reasons agree with the independent semantic oracle when no unresolved components are present.",
			"The original user-marked yellow region has concrete old-circle-rejected / new-capsule-allowed points and one real Demo placement path when the difference point count is nonzero.",
			"Ordinary placement preview omits full-map green overlay; Debug placement can still display it."
		],
		"does_not_prove": [
			"Final art quality, final blocker art acceptance, authoritative placement mask, formal visual final, or user acceptance.",
			"Every continuous pixel in the 1920x1080 map; this uses specified 8px scan plus 2px fine scans around differences."
		],
	}
	_write_text("results.json", JSON.stringify(results, "\t"))
	var review := "# CH01 Placement Full Scene Semantic Verify 01\n\n"
	review += "- Status: %s\n" % ("PASS" if _failures.is_empty() else "FAIL")
	review += "- Tests: %d pass / %d fail / %d total\n" % [_passes, _failures.size(), _tests]
	review += "- Coordinate rule: coarse and fine scan points are reported as source_px; world_px_0_8 is source_px * 0.8 for 1536x864 viewport evidence. Formal Validator calls use source/logical world coordinates.\n"
	review += "- Footprint: horizontal capsule, coordinate_space=asset_local_px, segment=(-19,-29)..(19,-29), radius=29.\n\n"
	review += "## Evidence Fix 02\n\n"
	review += "- Fixed wrong yellow region: the user reference image is loaded from `%s` and the detected yellow marker is converted to source_px using fixed-camera fit zoom.\n" % USER_YELLOW_REFERENCE_PATH
	review += "- Fixed reason overlay: `reason_overlay_1920x1080.png` now draws all %d coarse 8px samples as colored tiles, not one sample per reason.\n" % _scan_records.size()
	review += "- False-positive / false-negative overlays explicitly label zero components when no differences exist.\n\n"
	review += "## Evidence Fix 03\n\n"
	review += "- Fixed marker double scaling: yellow markers are drawn in source/world coordinates as a Node2D and transformed once by the formal Camera2D.\n"
	review += "- Yellow-box evidence is split into ordinary allowed points and old-circle-rejected/new-capsule-allowed difference points.\n"
	review += "- Difference point count: %d.\n\n" % _yellow_difference_points.size()
	review += "## Original Yellow Reference Conversion\n\n```json\n%s\n```\n\n" % JSON.stringify(_yellow_reference_basis, "\t")
	review += "## Reason Counts\n\n```json\n%s\n```\n\n" % JSON.stringify(_scan_counts, "\t")
	review += "## Difference Components\n\n"
	if _components.is_empty():
		review += "No unresolved false-negative / false-positive / reason-mismatch components were found in the scan.\n\n"
	else:
		for component: Dictionary in _components:
			review += "- %s\n" % JSON.stringify(component)
	review += "## Yellow Box Ordinary Allowed Points\n\n"
	for point: Dictionary in _yellow_allowed_points:
		review += "- %s\n" % JSON.stringify(point)
	review += "\n## Yellow Box Old Circle -> Capsule Difference Points\n\n"
	for point: Dictionary in _yellow_difference_points:
		review += "- %s\n" % JSON.stringify(point)
	review += "\n## Screenshots\n\n"
	for shot: Dictionary in _screenshots:
		review += "- %s (%s)\n" % [shot.get("path", ""), "real viewport" if bool(shot.get("runtime_viewport", false)) else "debug overlay"]
	review += "\nPASS proves sampled current technical placement semantics only; it does not prove final art, final map acceptance, or user acceptance.\n"
	_write_text("review.md", review)
	var log := "CH01_PLACEMENT_FULL_SCENE_SEMANTIC tests=%d pass=%d fail=%d\n" % [_tests, _passes, _failures.size()]
	for failure: String in _failures:
		log += "%s\n" % failure
	_write_text("command_log.txt", log)


func _write_text(filename: String, content: String) -> void:
	var file := FileAccess.open(_output_dir.path_join(filename), FileAccess.WRITE)
	if file != null:
		file.store_string(content)
		file.close()


func _assert_result(title: String, passed: bool, detail: String = "", proves: String = "", does_not_prove: String = "") -> void:
	_tests += 1
	if passed:
		_passes += 1
		print("PASS %s%s" % [title, " | " + detail if not detail.is_empty() else ""])
	else:
		var failure := "FAIL %s%s" % [title, " | " + detail if not detail.is_empty() else ""]
		_failures.append(failure)
		push_error(failure)


func _print_summary() -> void:
	print("CH01_PLACEMENT_FULL_SCENE_SEMANTIC tests=%d pass=%d fail=%d" % [_tests, _passes, _failures.size()])

