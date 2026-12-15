class_name Ch01R4PathGeometry
extends RefCounted

## Project-contained R4 geometry. The copied handoff manifest is the runtime
## source of truth for vertices, module instances, pivots and sockets.

const MANIFEST_PATH: String = "res://art/scenes/ch01_bilirubin_r4_p0/ch01_r4_runtime_geometry_manifest.json"
const CANVAS_SIZE: Vector2 = Vector2(1920.0, 1080.0)
const ROAD_CORE_WIDTH: float = 104.0
const ROAD_BORDER_WIDTH: float = 16.0
const ROAD_VISUAL_WIDTH: float = 136.0
const CORNER_RADIUS_FACTOR: float = 0.42


static func load_manifest() -> Dictionary:
	var file: FileAccess = FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if file == null:
		push_error("Ch01 R4 geometry manifest is missing: %s" % MANIFEST_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Ch01 R4 geometry manifest is invalid JSON: %s" % MANIFEST_PATH)
		return {}
	return parsed as Dictionary


static func build_curve(manifest: Dictionary) -> Curve2D:
	var curve: Curve2D = Curve2D.new()
	curve.bake_interval = 1.0
	for point: Vector2 in build_centerline(manifest):
		curve.add_point(point)
	return curve


static func build_centerline(manifest: Dictionary) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for step: Dictionary in build_ordered_steps(manifest):
		if String(step.get("kind", "")) == "straight":
			_append_unique(points, vector_from_array(step.get("start_px", []) as Array))
			_append_unique(points, vector_from_array(step.get("end_px", []) as Array))
			continue
		var start: Vector2 = vector_from_array(step.get("start_socket_world_px", []) as Array)
		var end: Vector2 = vector_from_array(step.get("end_socket_world_px", []) as Array)
		var pivot: Vector2 = vector_from_array(step.get("pivot_world_px", []) as Array)
		_append_unique(points, start)
		var start_angle: float = (start - pivot).angle()
		var signed: float = wrapf((end - pivot).angle() - start_angle, -PI, PI)
		var radius: float = start.distance_to(pivot)
		for sample: int in range(1, 17):
			_append_unique(points, pivot + Vector2(cos(start_angle + signed * float(sample) / 16.0), sin(start_angle + signed * float(sample) / 16.0)) * radius)
	return points


static func build_ordered_steps(manifest: Dictionary) -> Array[Dictionary]:
	var straights: Dictionary = {}
	var turns: Dictionary = {}
	for raw_instance: Variant in manifest.get("assembly_instances", []) as Array:
		var instance: Dictionary = raw_instance as Dictionary
		var index: int = int(instance.get("instance_index", -1))
		if String(instance.get("kind", "")) == "straight":
			straights[index] = instance
		elif String(instance.get("kind", "")) == "turn":
			turns[index] = instance
	var steps: Array[Dictionary] = []
	var first_main_straight_index := 0
	var entry_lead: Dictionary = manifest.get("entry_lead_in", {}) as Dictionary
	if not entry_lead.is_empty():
		var lead_straight: Dictionary = entry_lead.get("straight", {}) as Dictionary
		if not lead_straight.is_empty():
			steps.append(lead_straight.duplicate(true))
			first_main_straight_index = int(entry_lead.get("join_straight_index", 0))
	var straight_count: int = int((manifest.get("route", {}) as Dictionary).get("straight_instances", 0))
	for index: int in range(first_main_straight_index, straight_count):
		steps.append(straights[index] as Dictionary)
		if turns.has(index):
			steps.append(turns[index] as Dictionary)
	return steps


static func entry_anchor(manifest: Dictionary) -> Vector2:
	var entry_lead: Dictionary = manifest.get("entry_lead_in", {}) as Dictionary
	if not entry_lead.is_empty():
		return vector_from_array(entry_lead.get("path_start_px", []) as Array)
	var vertices: Array = (manifest.get("route", {}) as Dictionary).get("vertices", []) as Array
	return vector_from_array(vertices.front() as Array) if not vertices.is_empty() else Vector2.ZERO


static func goal_anchor(manifest: Dictionary) -> Vector2:
	var vertices: Array = (manifest.get("route", {}) as Dictionary).get("vertices", []) as Array
	return vector_from_array(vertices.back() as Array) if not vertices.is_empty() else Vector2.ZERO


static func vector_from_array(values: Array) -> Vector2:
	return Vector2(float(values[0]), float(values[1])) if values.size() == 2 else Vector2.ZERO


static func _append_unique(points: PackedVector2Array, point: Vector2) -> void:
	if points.is_empty() or not points[-1].is_equal_approx(point):
		points.append(point)

