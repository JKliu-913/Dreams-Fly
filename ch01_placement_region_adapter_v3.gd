class_name Ch01PlacementRegionAdapterV3
extends RefCounted

const PathGeometry: GDScript = preload("res://ch01_path_geometry_v3.gd")
const PlacementValidator: GDScript = preload("res://tower_placement_validator.gd")

const WORLD_CANVAS_SIZE: Vector2 = PathGeometry.CANVAS_SIZE
const SOURCE_CANVAS_SIZE: Vector2 = Vector2(1920, 1080)
const SOURCE_TO_WORLD_SCALE: float = 0.8
const SAFETY_GAP: float = 6.28
const PATH_READABILITY_MARGIN: float = 4.0
const ENTRY_RADIUS: float = 58.0
const BASE_RADIUS: float = 114.0
const DEFAULT_LAYERED_DIR: String = "/Users/liu0913/Documents/new game/美术资源设定/塔防项目正式设定/场景/Ch01_新生儿黄疸_教学地图/正式资源/BTD6比例重构WIP/layered_v3_1"
const DEFAULT_MANIFEST_PATH: String = "res://art/scenes/ch01_bilirubin_v3_1/scene_ch01_layer_manifest_v3_1.json"
const DEFAULT_DEPLOY_GUIDE_PATH: String = DEFAULT_LAYERED_DIR + "/scene_ch01_deploy_logic_guide_v3_1.png"

static func create_validator(
	target_canvas_size: Vector2 = WORLD_CANVAS_SIZE,
	manifest_path: String = DEFAULT_MANIFEST_PATH,
	base_placeable_guide_path: String = DEFAULT_DEPLOY_GUIDE_PATH
) -> TowerPlacementValidator:
	var scale_factor: float = _get_uniform_scale(target_canvas_size)
	var geometry: Dictionary = PathGeometry.build_geometry()
	var source_points: PackedVector2Array = geometry["centerline_points"] as PackedVector2Array
	var scaled_points: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in source_points:
		scaled_points.append(point * scale_factor)

	var validator: TowerPlacementValidator = PlacementValidator.new() as TowerPlacementValidator
	validator.configure(
		Rect2(Vector2.ZERO, target_canvas_size),
		scaled_points,
		PathGeometry.ROAD_HALF_WIDTH * scale_factor,
		SAFETY_GAP * scale_factor,
		[Vector3(scaled_points[0].x, scaled_points[0].y, ENTRY_RADIUS * scale_factor)],
		[Vector3(scaled_points[-1].x, scaled_points[-1].y, BASE_RADIUS * scale_factor)],
		[],
		_collect_static_blocker_rects(manifest_path, scale_factor),
		PATH_READABILITY_MARGIN * scale_factor
	)

	var guide_image: Image = Image.load_from_file(base_placeable_guide_path)
	if guide_image != null and not guide_image.is_empty():
		validator.set_base_placeable_probe(_make_color_placeable_probe(guide_image, scale_factor))
	else:
		push_warning("Ch01 v3 base placeable guide unavailable; validator will skip base inclusion: %s" % base_placeable_guide_path)
	return validator


static func footprint_radius_from_diameter_cells(diameter_cells: float, target_canvas_size: Vector2 = WORLD_CANVAS_SIZE) -> float:
	return PathGeometry.CELL_SIZE.y * diameter_cells * 0.5 * _get_uniform_scale(target_canvas_size)


static func get_centerline(target_canvas_size: Vector2 = WORLD_CANVAS_SIZE) -> PackedVector2Array:
	var scale_factor: float = _get_uniform_scale(target_canvas_size)
	var geometry: Dictionary = PathGeometry.build_geometry()
	var points: PackedVector2Array = geometry["centerline_points"] as PackedVector2Array
	var scaled: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		scaled.append(point * scale_factor)
	return scaled


static func get_path_start_anchor(target_canvas_size: Vector2 = WORLD_CANVAS_SIZE) -> Vector2:
	var points: PackedVector2Array = get_centerline(target_canvas_size)
	return points[0]


static func get_path_goal_anchor(target_canvas_size: Vector2 = WORLD_CANVAS_SIZE) -> Vector2:
	var points: PackedVector2Array = get_centerline(target_canvas_size)
	return points[-1]


static func _collect_static_blocker_rects(manifest_path: String, world_scale: float) -> Array[Rect2]:
	var manifest: Dictionary = _load_manifest(manifest_path)
	var blockers: Array[Rect2] = []
	for layer_value: Variant in manifest.get("z_stack", []):
		var layer: Dictionary = layer_value as Dictionary
		if not bool(layer.get("collision_candidate", false)):
			continue
		var layer_id: String = str(layer.get("id", ""))
		if layer_id == "path_border" or layer_id == "path_surface" or layer_id == "entrance":
			continue
		var stats: Dictionary = layer.get("stats", {}) as Dictionary
		var bbox_value: Variant = stats.get("alpha_bbox", null)
		if bbox_value == null:
			continue
		var bbox: Array = bbox_value as Array
		if bbox.size() != 4:
			continue
		var position: Vector2 = Vector2(float(bbox[0]), float(bbox[1])) * SOURCE_TO_WORLD_SCALE * world_scale
		var end: Vector2 = Vector2(float(bbox[2]) + 1.0, float(bbox[3]) + 1.0) * SOURCE_TO_WORLD_SCALE * world_scale
		blockers.append(Rect2(position, end - position))
	return blockers


static func _make_color_placeable_probe(guide_image: Image, world_scale: float) -> Callable:
	return func(position: Vector2, footprint_radius: float) -> bool:
		var source_position: Vector2 = position / (SOURCE_TO_WORLD_SCALE * world_scale)
		var source_radius: float = footprint_radius / (SOURCE_TO_WORLD_SCALE * world_scale)
		var sample_points: Array[Vector2] = [
			source_position,
			source_position + Vector2(source_radius, 0),
			source_position + Vector2(-source_radius, 0),
			source_position + Vector2(0, source_radius),
			source_position + Vector2(0, -source_radius),
		]
		for sample: Vector2 in sample_points:
			var pixel: Vector2i = Vector2i(roundi(sample.x), roundi(sample.y))
			if pixel.x < 0 or pixel.y < 0 or pixel.x >= guide_image.get_width() or pixel.y >= guide_image.get_height():
				return false
			if not _is_base_placeable_color(guide_image.get_pixelv(pixel)):
				return false
		return true


static func _is_base_placeable_color(color: Color) -> bool:
	if color.a <= 0.05:
		return false
	return color.g > 0.35 and color.g > color.r + 0.08 and color.g > color.b + 0.05


static func _load_manifest(manifest_path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(manifest_path, FileAccess.READ)
	if file == null:
		push_warning("Could not read Ch01 v3.1 manifest: %s" % manifest_path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_warning("Invalid Ch01 v3.1 manifest JSON: %s" % manifest_path)
		return {}
	return parsed as Dictionary


static func _get_uniform_scale(target_canvas_size: Vector2) -> float:
	var scale_x: float = target_canvas_size.x / WORLD_CANVAS_SIZE.x
	var scale_y: float = target_canvas_size.y / WORLD_CANVAS_SIZE.y
	assert(is_equal_approx(scale_x, scale_y), "Ch01 v3 placement geometry requires uniform canvas scaling.")
	return scale_x

