class_name Ch01R4PlacementRegionAdapter
extends RefCounted

## Project-contained R4 placement contract. It converts runtime-manifest data
## into the existing formal TowerPlacementValidator inputs; it is not a mask.

const RUNTIME_MANIFEST_PATH: String = "res://art/scenes/ch01_bilirubin_r4_p0/scene_ch01_r4_runtime_manifest.json"
const Geometry: Script = preload("res://ch01_r4_path_geometry.gd")

var _runtime_manifest: Dictionary = {}
var _geometry_manifest: Dictionary = {}
var _placement_contract: Dictionary = {}
var _base_ground: Image


func _init() -> void:
	_runtime_manifest = _read_json(RUNTIME_MANIFEST_PATH)
	_geometry_manifest = Geometry.load_manifest()
	_placement_contract = _runtime_manifest.get("placement_contract", {}) as Dictionary
	_base_ground = _load_base_ground()


func is_valid() -> bool:
	return not _runtime_manifest.is_empty() and not _geometry_manifest.is_empty() and not _placement_contract.is_empty() and _base_ground != null and not _base_ground.is_empty() and _is_edge_corner_contract_valid()


func get_runtime_manifest() -> Dictionary:
	return _runtime_manifest.duplicate(true)


func get_geometry_manifest() -> Dictionary:
	return _geometry_manifest.duplicate(true)


func get_placement_contract() -> Dictionary:
	return _placement_contract.duplicate(true)


func get_centerline() -> PackedVector2Array:
	return Geometry.build_centerline(_geometry_manifest)


func get_canvas_bounds() -> Rect2:
	return Rect2(Vector2.ZERO, Geometry.CANVAS_SIZE)


func get_entry_blockers() -> Array[Vector3]:
	return _circle_blockers_from("entry_blockers")


func get_base_blockers() -> Array[Vector3]:
	return _circle_blockers_from("base_blockers")


func get_edge_corner_blockers() -> Array[Rect2]:
	var blockers: Array[Rect2] = []
	var contract: Dictionary = get_edge_corner_blocker_contract()
	for raw_resource: Variant in contract.get("resources", []) as Array:
		var resource: Dictionary = raw_resource as Dictionary
		if String(resource.get("blocker_type", "")) != "decor_blocker":
			continue
		var instance_position: Vector2 = Geometry.vector_from_array(resource.get("instance_position_px", []) as Array)
		var pivot: Vector2 = Geometry.vector_from_array(resource.get("pivot_px", []) as Array)
		for raw_shape: Variant in resource.get("blocker_shapes", []) as Array:
			var shape_contract: Dictionary = (raw_shape as Dictionary).get("blocker_shape", {}) as Dictionary
			if String(shape_contract.get("type", "")) != "rect" or String(shape_contract.get("coordinate_space", "")) != "asset_local_px":
				continue
			var local_rect: Rect2 = _rect_from_array(shape_contract.get("rect_px", []) as Array)
			blockers.append(Rect2(instance_position - pivot + local_rect.position, local_rect.size))
	return blockers


func get_edge_corner_blocker_contract() -> Dictionary:
	return (_placement_contract.get("edge_corner_blockers", {}) as Dictionary).duplicate(true)


func get_medium_validation_proxy() -> Dictionary:
	return _placement_contract.get("medium_validation_proxy", {}) as Dictionary


func get_medium_footprint_radius() -> float:
	return float(get_medium_validation_proxy().get("footprint_radius_px", 0.0))


func get_medium_visual_bounds() -> Rect2:
	return _rect_from_array(get_medium_validation_proxy().get("visual_bounds_from_anchor_px", []) as Array)


func get_base_placeable_probe() -> Callable:
	var ground: Image = _base_ground
	var alpha_threshold: float = float((_placement_contract.get("base_placeable_intent", {}) as Dictionary).get("alpha_threshold", 0.01))
	return func(position: Vector2, footprint_radius: float) -> bool:
		for offset: Vector2 in _cardinal_samples(footprint_radius):
			var sample: Vector2i = Vector2i(roundi(position.x + offset.x), roundi(position.y + offset.y))
			if sample.x < 0 or sample.y < 0 or sample.x >= ground.get_width() or sample.y >= ground.get_height():
				return false
			if ground.get_pixelv(sample).a <= alpha_threshold:
				return false
		return true


func get_road_placement_half_width_px() -> float:
	var road: Dictionary = _placement_contract.get("road", {}) as Dictionary
	return resolve_road_placement_half_width_px(road)


func has_explicit_road_placement_half_width() -> bool:
	var road: Dictionary = _placement_contract.get("road", {}) as Dictionary
	return road.has("placement_half_width_px")


static func resolve_road_placement_half_width_px(road: Dictionary) -> float:
	if road.has("placement_half_width_px"):
		return float(road.get("placement_half_width_px", 0.0))
	return float(road.get("core_half_width_px", 0.0)) + float(road.get("safety_gap_px", 0.0))


func create_validator(canvas_override: Rect2 = Rect2()) -> TowerPlacementValidator:
	var road: Dictionary = _placement_contract.get("road", {}) as Dictionary
	var road_half_width_for_validator: float = get_road_placement_half_width_px()
	var safety_gap_for_validator: float = 0.0 if has_explicit_road_placement_half_width() else float(road.get("safety_gap_px", 0.0))
	var validator: TowerPlacementValidator = TowerPlacementValidator.new()
	validator.configure(
		canvas_override if canvas_override.has_area() else get_canvas_bounds(),
		get_centerline(),
		road_half_width_for_validator,
		safety_gap_for_validator,
		get_entry_blockers(),
		get_base_blockers(),
		[],
		get_edge_corner_blockers(),
		float(road.get("path_readability_margin_px", 0.0))
	)
	validator.set_base_placeable_probe(get_base_placeable_probe())
	return validator


func _circle_blockers_from(key: String) -> Array[Vector3]:
	var blockers: Array[Vector3] = []
	for raw_blocker: Variant in _placement_contract.get(key, []) as Array:
		var blocker: Dictionary = raw_blocker as Dictionary
		var center: Vector2 = Geometry.vector_from_array(blocker.get("center_px", []) as Array)
		blockers.append(Vector3(center.x, center.y, float(blocker.get("radius_px", 0.0))))
	return blockers


func _load_base_ground() -> Image:
	var intent: Dictionary = _placement_contract.get("base_placeable_intent", {}) as Dictionary
	var resource_path: String = String(intent.get("resource", ""))
	var texture: Texture2D = load(resource_path) as Texture2D
	return texture.get_image() if texture != null else null


func _read_json(resource_path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(resource_path, FileAccess.READ)
	if file == null:
		push_error("Ch01 R4 placement manifest is missing: %s" % resource_path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Ch01 R4 placement manifest is invalid JSON: %s" % resource_path)
		return {}
	return parsed as Dictionary


func _rect_from_array(values: Array) -> Rect2:
	return Rect2(float(values[0]), float(values[1]), float(values[2]), float(values[3])) if values.size() == 4 else Rect2()


func _cardinal_samples(radius: float) -> Array[Vector2]:
	return [Vector2.ZERO, Vector2(radius, 0.0), Vector2(-radius, 0.0), Vector2(0.0, radius), Vector2(0.0, -radius)]


func _is_edge_corner_contract_valid() -> bool:
	var contract: Dictionary = _placement_contract.get("edge_corner_blockers", {}) as Dictionary
	if contract.is_empty() or bool(contract.get("legacy_full_canvas_rects_active", true)) or bool(contract.get("runtime_dependency_on_review_json", true)):
		return false
	var shape_count: int = 0
	for raw_resource: Variant in contract.get("resources", []) as Array:
		var resource: Dictionary = raw_resource as Dictionary
		if String(resource.get("blocker_type", "")) != "decor_blocker" or not ResourceLoader.exists(String(resource.get("resource", ""))):
			return false
		if (resource.get("instance_position_px", []) as Array).size() != 2 or (resource.get("pivot_px", []) as Array).size() != 2:
			return false
		for raw_shape: Variant in resource.get("blocker_shapes", []) as Array:
			var shape_contract: Dictionary = (raw_shape as Dictionary).get("blocker_shape", {}) as Dictionary
			if String(shape_contract.get("type", "")) != "rect" or String(shape_contract.get("coordinate_space", "")) != "asset_local_px":
				return false
			var rect: Rect2 = _rect_from_array(shape_contract.get("rect_px", []) as Array)
			if not rect.has_area():
				return false
			shape_count += 1
	return shape_count == int(contract.get("hard_subject_shape_count", -1)) and shape_count == 19

