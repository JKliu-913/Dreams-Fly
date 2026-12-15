class_name Ch01SceneRuntimeV31
extends Node2D

const SOURCE_CANVAS_SIZE: Vector2 = Vector2(1920, 1080)
const WORLD_CANVAS_SIZE: Vector2 = Vector2(1536, 864)
const VISUAL_SCALE: float = 0.8
const RUNTIME_ART_DIR: String = "res://art/scenes/ch01_bilirubin_v3_1"
const MANIFEST_PATH: String = RUNTIME_ART_DIR + "/scene_ch01_layer_manifest_v3_1.json"

const LAYER_NODE_BY_ID: Dictionary = {
	&"bg_environment": NodePath("Layers/Background"),
	&"decor_edge_groups": NodePath("Layers/DecorEdgeGroups"),
	&"entrance": NodePath("Layers/Entrance"),
	&"path_border": NodePath("Layers/PathBorder"),
	&"path_surface": NodePath("Layers/PathSurface"),
	&"goal_pedestal_or_base_safe": NodePath("Layers/GoalPedestalOrBaseSafe"),
	&"goal_core": NodePath("Layers/GoalCore"),
	&"foreground_overlay": NodePath("Layers/ForegroundOverlay"),
}

@onready var foreground_overlay: Sprite2D = %ForegroundOverlay
@onready var goal_core: Sprite2D = %GoalCore
@onready var goal_pedestal_or_base_safe: Sprite2D = %GoalPedestalOrBaseSafe

var _path_surface_image: Image
var _manifest: Dictionary = {}
var _base_stable_modulate: Color = Color.WHITE
var _base_feedback_tween: Tween


func get_canvas_size() -> Vector2:
	return WORLD_CANVAS_SIZE


func get_source_canvas_size() -> Vector2:
	return SOURCE_CANVAS_SIZE


func get_visual_scale() -> float:
	return VISUAL_SCALE


func get_goal_core_sprite() -> Sprite2D:
	return goal_core


func get_goal_pedestal_sprite() -> Sprite2D:
	return goal_pedestal_or_base_safe


func get_base_instance() -> Node2D:
	return self


func set_healthy() -> void:
	_set_base_visual_modulate(Color.WHITE)


func set_hit() -> void:
	play_hit_feedback()


func set_damaged() -> void:
	_set_base_visual_modulate(Color(1.0, 0.9, 0.82, 1.0))


func set_critical() -> void:
	_set_base_visual_modulate(Color(1.0, 0.72, 0.62, 1.0))


func set_healed() -> void:
	_set_base_visual_modulate(Color(0.84, 1.0, 0.86, 1.0))


func play_hit_feedback() -> void:
	if _base_feedback_tween != null and _base_feedback_tween.is_valid():
		_base_feedback_tween.kill()
	goal_core.modulate = Color(1.0, 0.72, 0.58, 1.0)
	_base_feedback_tween = create_tween()
	_base_feedback_tween.set_trans(Tween.TRANS_QUAD)
	_base_feedback_tween.tween_property(goal_core, "modulate", _base_stable_modulate, 0.18)


func is_world_point_on_visible_road(world_point: Vector2, alpha_threshold: float = 0.01) -> bool:
	var path_surface: Sprite2D = get_node("Layers/PathSurface") as Sprite2D
	if _path_surface_image == null:
		_path_surface_image = path_surface.texture.get_image()
	var texture_point: Vector2 = to_local(world_point)
	var texture_size: Vector2i = path_surface.texture.get_size()
	var pixel: Vector2i = Vector2i(floori(texture_point.x), floori(texture_point.y))
	if pixel.x < 0 or pixel.y < 0 or pixel.x >= texture_size.x or pixel.y >= texture_size.y:
		return false
	return _path_surface_image.get_pixelv(pixel).a >= alpha_threshold


func validate_visual_integrity() -> bool:
	var passed: bool = true
	if not _load_manifest():
		return false
	passed = _report_check(str(_manifest.get("asset_status", "")) == "import_candidate", "v3.1 runtime manifest asset_status is import_candidate") and passed
	passed = _report_check(str(_manifest.get("schema", "")) == "ch01_layer_manifest_v3_1", "v3.1 runtime manifest schema matches") and passed
	passed = _report_check(str(_manifest.get("final_status", "")) == "not final", "v3.1 runtime manifest remains WIP/not final") and passed
	var canvas: Dictionary = _manifest.get("canvas", {}) as Dictionary
	passed = _report_check(int(canvas.get("width", 0)) == 1920 and int(canvas.get("height", 0)) == 1080, "v3.1 runtime source canvas is 1920x1080") and passed
	passed = _report_check(SOURCE_CANVAS_SIZE * VISUAL_SCALE == WORLD_CANVAS_SIZE, "v3.1 runtime scales source canvas to 1536x864") and passed
	passed = _report_check(int(_manifest.get("road_alpha_mismatch_pixels", -1)) == 0, "v3.1 runtime road alpha mismatch is zero") and passed
	passed = _validate_layers() and passed
	passed = _report_check(_logic_guide_nodes_absent(), "v3.1 runtime scene contains no guide/debug layers") and passed
	passed = _report_check(foreground_overlay.texture != null, "v3.1 runtime foreground slot exists as empty texture layer") and passed
	return passed


func _load_manifest() -> bool:
	var file: FileAccess = FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if file == null:
		print("FAIL could not open v3.1 runtime manifest: %s" % MANIFEST_PATH)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		print("FAIL invalid v3.1 runtime manifest JSON: %s" % MANIFEST_PATH)
		return false
	_manifest = parsed as Dictionary
	return true


func _validate_layers() -> bool:
	var passed: bool = true
	var previous_z: int = -999999
	for value: Variant in _manifest.get("z_stack", []):
		var layer: Dictionary = value as Dictionary
		var layer_id: StringName = StringName(str(layer.get("id", "")))
		var node_path: NodePath = LAYER_NODE_BY_ID.get(layer_id, NodePath())
		var node_exists: bool = not node_path.is_empty() and has_node(node_path)
		passed = _report_check(node_exists, "v3.1 runtime node exists for %s" % layer_id) and passed
		if not node_exists:
			continue
		var sprite: Sprite2D = get_node(node_path) as Sprite2D
		var texture: Texture2D = sprite.texture
		var texture_ok: bool = texture != null and texture.get_size() == SOURCE_CANVAS_SIZE
		passed = _report_check(texture_ok, "%s texture is 1920x1080" % layer_id) and passed
		passed = _report_check(sprite.centered == false and sprite.position == Vector2.ZERO, "%s uses full-canvas origin placement" % layer_id) and passed
		var z_order: int = int(layer.get("z_order", -999999))
		passed = _report_check(sprite.z_index == z_order and z_order >= previous_z, "%s z order matches manifest" % layer_id) and passed
		previous_z = z_order
		if texture == null:
			continue
		var stats: Dictionary = layer.get("stats", {}) as Dictionary
		var expected_alpha: int = int(stats.get("visible_pixels", -1))
		var actual_alpha: int = _count_nontransparent_pixels(texture.get_image())
		passed = _report_check(actual_alpha == expected_alpha, "%s alpha count matches manifest (%d/%d)" % [layer_id, actual_alpha, expected_alpha]) and passed
	return passed


func _logic_guide_nodes_absent() -> bool:
	for child: Node in find_children("*", "Node", true, false):
		var lower_name: String = child.name.to_snake_case().to_lower()
		if lower_name.contains("guide") or lower_name.contains("deploy_logic") or lower_name.contains("blocked_logic"):
			return false
	return true


func _set_base_visual_modulate(color: Color) -> void:
	_base_stable_modulate = color
	if _base_feedback_tween != null and _base_feedback_tween.is_valid():
		_base_feedback_tween.kill()
	goal_core.modulate = color


func _count_nontransparent_pixels(image: Image) -> int:
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				count += 1
	return count


func _report_check(condition: bool, label: String) -> bool:
	print("%s %s" % ["PASS" if condition else "FAIL", label])
	return condition

