class_name Ch01SceneRuntimeR4
extends Node2D

## Reusable R4 map presentation and path ownership. It deliberately contains
## no HUD, combat, wave, hero-card or placement decisions.

const ART_DIR: String = "res://art/scenes/ch01_bilirubin_r4_p0"
const RUNTIME_MANIFEST_PATH: String = ART_DIR + "/scene_ch01_r4_runtime_manifest.json"
const Geometry: Script = preload("res://ch01_r4_path_geometry.gd")

const ENTRY_V3_TOP_LEFT: Vector2 = Vector2(722.0, 66.0)
const ENTRY_V3_SOCKET_AXIS_LOCAL_X: float = 128.0
const ENTRY_ALPHA_BOUNDS_LOCAL: Rect2 = Rect2(44.0, 12.0, 166.0, 244.0)

const ROAD_TEXTURES: Dictionary = {
	"straight_h_surface": preload("res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_straight_h_256x168_surface_simplified_proof_v0_4_3.png"),
	"straight_h_border": preload("res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_straight_h_256x168_border_simplified_proof_v0_4_3.png"),
	"straight_v_surface": preload("res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_straight_v_168x256_surface_v0_4.png"),
	"straight_v_border": preload("res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_straight_v_168x256_border_v0_4.png"),
	"turn_r104_ne_surface": preload("res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_turn_r104_ne_376x376_surface_simplified_proof_v0_4_3.png"),
	"turn_r104_ne_border": preload("res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_turn_r104_ne_376x376_border_simplified_proof_v0_4_3.png"),
	"turn_r84_ne_surface": preload("res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_turn_r84_ne_336x336_surface_v0_4.png"),
	"turn_r84_ne_border": preload("res://art/scenes/ch01_bilirubin_r4_p0/road/road_ch01_honey_turn_r84_ne_336x336_border_v0_4.png"),
}

const TYPE_ONE_TEXTURES: Dictionary = {
	"flower_peach": preload("res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_flower_small_peach_64x64_v0_2.png"),
	"flower_cream": preload("res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_flower_small_cream_64x64_v0_2.png"),
	"bubble_blush": preload("res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_bubble_small_blush_64x64_v0_2.png"),
	"bubble_trio": preload("res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_bubble_small_trio_64x64_v0_2.png"),
	"shard_honey": preload("res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_crystal_shard_flat_honey_48x48_v0_2_1.png"),
	"shard_rose": preload("res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_crystal_shard_flat_rose_48x48_v0_2_1.png"),
	"cell_peach": preload("res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_cell_light_peach_32x32_v0_2.png"),
	"cell_lilac": preload("res://art/scenes/ch01_bilirubin_r4_p0/scene/decor_ch01_cell_light_lilac_32x32_v0_2.png"),
}

const TYPE_ONE_LAYOUT: Array[Dictionary] = [
	{"id": "flower_peach", "position": Vector2(252, 178), "scale": 0.58, "rotation": -12.0},
	{"id": "flower_cream", "position": Vector2(1020, 152), "scale": 0.55, "rotation": -8.0},
	{"id": "bubble_blush", "position": Vector2(1518, 180), "scale": 0.56, "rotation": 0.0},
	{"id": "bubble_trio", "position": Vector2(348, 690), "scale": 0.54, "rotation": 0.0},
	{"id": "shard_honey", "position": Vector2(520, 938), "scale": 0.72, "rotation": 8.0},
	{"id": "shard_rose", "position": Vector2(1120, 958), "scale": 0.70, "rotation": -20.0},
	{"id": "cell_peach", "position": Vector2(704, 418), "scale": 0.62, "rotation": 0.0},
	{"id": "cell_lilac", "position": Vector2(980, 704), "scale": 0.62, "rotation": 0.0},
]

@onready var enemy_path: Path2D = %EnemyPath
@onready var entry_anchor: Marker2D = %EntryAnchor
@onready var entry_threshold_anchor: Marker2D = %EntryThresholdAnchor
@onready var path_goal_anchor: Marker2D = %PathGoalAnchor
@onready var goal_absorption_anchor: Marker2D = %GoalAbsorptionAnchor
@onready var base_visual_anchor: Marker2D = %BaseVisualAnchor
@onready var entry_visual_anchor: Marker2D = %EntryVisualAnchor
@onready var legacy_entrance: Sprite2D = $Entrance
@onready var entrance_back_interior: Sprite2D = %EntranceBackInterior
@onready var entrance_socket_blend: Sprite2D = %EntranceSocketBlend
@onready var entrance_foreground_shell: Sprite2D = %EntranceForegroundShell
@onready var road_border: Node2D = %RoadBorder
@onready var road_surface: Node2D = %RoadSurface
@onready var type_one_decor: Node2D = %TypeOneDecor

var _geometry_manifest: Dictionary = {}
var _runtime_manifest: Dictionary = {}


func _ready() -> void:
	_geometry_manifest = Geometry.load_manifest()
	_runtime_manifest = _load_json(RUNTIME_MANIFEST_PATH)
	if _geometry_manifest.is_empty() or _runtime_manifest.is_empty():
		return
	enemy_path.curve = Geometry.build_curve(_geometry_manifest)
	entry_anchor.position = Geometry.entry_anchor(_geometry_manifest)
	path_goal_anchor.position = Geometry.goal_anchor(_geometry_manifest)
	goal_absorption_anchor.position = Geometry.vector_from_array((_runtime_manifest.get("anchors", {}) as Dictionary).get("goal_absorption", []) as Array)
	_configure_entry_visual()
	base_visual_anchor.position = path_goal_anchor.position
	_validate_goal_absorption_contract()
	_build_road_layers()
	_build_type_one_decor()


func get_canvas_size() -> Vector2:
	return Geometry.CANVAS_SIZE


func get_path_2d() -> Path2D:
	return enemy_path


func get_entry_anchor() -> Marker2D:
	return entry_anchor


func get_entry_visual_anchor() -> Marker2D:
	return entry_visual_anchor


func get_entry_visual_alpha_bounds_world() -> Rect2:
	return Rect2(entry_visual_anchor.position + ENTRY_ALPHA_BOUNDS_LOCAL.position, ENTRY_ALPHA_BOUNDS_LOCAL.size)


func get_entry_threshold_anchor() -> Marker2D:
	return entry_threshold_anchor


func get_entry_v3_axis_world_x() -> float:
	return entry_visual_anchor.global_position.x + ENTRY_V3_SOCKET_AXIS_LOCAL_X


func get_entry_v3_layers() -> Dictionary:
	return {
		"back_interior": entrance_back_interior,
		"socket_blend": entrance_socket_blend,
		"foreground_shell": entrance_foreground_shell,
	}


func get_path_goal_anchor() -> Marker2D:
	return path_goal_anchor


func get_goal_absorption_anchor() -> Marker2D:
	return goal_absorption_anchor


func get_goal_absorption_progress() -> float:
	if enemy_path == null or enemy_path.curve == null or goal_absorption_anchor == null:
		return -1.0
	return enemy_path.curve.get_closest_offset(enemy_path.to_local(goal_absorption_anchor.global_position))


func get_goal_absorption_mapping_error_px() -> float:
	if enemy_path == null or enemy_path.curve == null or goal_absorption_anchor == null:
		return INF
	var progress: float = get_goal_absorption_progress()
	if progress < 0.0:
		return INF
	return enemy_path.to_global(enemy_path.curve.sample_baked(progress)).distance_to(goal_absorption_anchor.global_position)


func get_base_visual_anchor() -> Marker2D:
	return base_visual_anchor


func get_geometry_manifest() -> Dictionary:
	return _geometry_manifest.duplicate(true)


func get_runtime_manifest() -> Dictionary:
	return _runtime_manifest.duplicate(true)


func set_runtime_scale(value: float) -> void:
	scale = Vector2.ONE * value


func _configure_entry_visual() -> void:
	if legacy_entrance.texture == null or entrance_back_interior.texture == null or entrance_socket_blend.texture == null or entrance_foreground_shell.texture == null:
		push_error("Ch01 R4 v3 entry textures are unavailable.")
		return
	var anchors: Dictionary = _runtime_manifest.get("anchors", {}) as Dictionary
	entry_visual_anchor.position = Geometry.vector_from_array(anchors.get("entry_visual", []) as Array)
	entry_threshold_anchor.position = Geometry.vector_from_array(anchors.get("entry_threshold", []) as Array)
	var lead: Dictionary = _geometry_manifest.get("entry_lead_in", {}) as Dictionary
	var join_anchor: Vector2 = Geometry.vector_from_array(lead.get("join_anchor_px", []) as Array)
	if entry_anchor.position.distance_to(Geometry.vector_from_array(anchors.get("entry", []) as Array)) > 0.01 or entry_threshold_anchor.position.distance_to(join_anchor) > 0.01 or entry_visual_anchor.position.distance_to(ENTRY_V3_TOP_LEFT) > 0.01 or not is_zero_approx(get_entry_v3_axis_world_x() - entry_anchor.position.x):
		push_error("Ch01 R4 entry anchors disagree between runtime and geometry manifests.")
	legacy_entrance.visible = false
	legacy_entrance.position = entry_visual_anchor.position
	entrance_back_interior.position = entry_visual_anchor.position
	entrance_socket_blend.position = entry_visual_anchor.position
	entrance_foreground_shell.position = entry_visual_anchor.position


func _validate_goal_absorption_contract() -> void:
	var anchors: Dictionary = _runtime_manifest.get("anchors", {}) as Dictionary
	var contract: Dictionary = _runtime_manifest.get("goal_absorption_contract", {}) as Dictionary
	if not anchors.has("goal_absorption") or contract.is_empty() or enemy_path == null or enemy_path.curve == null:
		push_error("Ch01 R4 goal absorption contract is incomplete.")
		return
	var progress: float = get_goal_absorption_progress()
	var path_length: float = enemy_path.curve.get_baked_length()
	var max_error: float = float(contract.get("path_mapping_max_error_px", 0.0))
	if progress < 0.0 or progress >= path_length or get_goal_absorption_mapping_error_px() > max_error:
		push_error("Ch01 R4 goal absorption anchor must map inside the ordered Path2D.")


func _load_json(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Ch01 R4 runtime manifest is missing: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Ch01 R4 runtime manifest is invalid JSON: %s" % path)
		return {}
	return parsed as Dictionary


func _build_road_layers() -> void:
	for child: Node in road_border.get_children():
		child.queue_free()
	for child: Node in road_surface.get_children():
		child.queue_free()
	for step: Dictionary in Geometry.build_ordered_steps(_geometry_manifest):
		var module_id: String = String(step.get("module_id", ""))
		if String(step.get("kind", "")) == "straight":
			_add_straight(road_border, step, module_id, "border")
			_add_straight(road_surface, step, module_id, "surface")
		else:
			_add_turn(road_border, step, module_id, "border")
			_add_turn(road_surface, step, module_id, "surface")


func _build_type_one_decor() -> void:
	for child: Node in type_one_decor.get_children():
		child.queue_free()
	for item: Dictionary in TYPE_ONE_LAYOUT:
		var sprite: Sprite2D = Sprite2D.new()
		sprite.name = "TypeOne_%s" % String(item["id"])
		sprite.texture = TYPE_ONE_TEXTURES[item["id"]] as Texture2D
		sprite.position = item["position"] as Vector2
		sprite.scale = Vector2.ONE * float(item["scale"])
		sprite.rotation = deg_to_rad(float(item["rotation"]))
		type_one_decor.add_child(sprite)


func _add_straight(layer: Node2D, step: Dictionary, module_id: String, layer_id: String) -> void:
	var horizontal: bool = module_id == "straight_h"
	var texture: Texture2D = ROAD_TEXTURES["%s_%s" % [module_id, layer_id]] as Texture2D
	var length: float = float(step.get("length_px", 0))
	var patch: NinePatchRect = NinePatchRect.new()
	patch.name = "%s_%s" % [module_id, layer_id]
	patch.texture = texture
	patch.position = Geometry.vector_from_array(step.get("top_left_px", []) as Array)
	patch.size = Vector2(length, float(texture.get_height())) if horizontal else Vector2(float(texture.get_width()), length)
	patch.patch_margin_left = 16 if horizontal else 0
	patch.patch_margin_right = 16 if horizontal else 0
	patch.patch_margin_top = 16 if not horizontal else 0
	patch.patch_margin_bottom = 16 if not horizontal else 0
	patch.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	patch.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(patch)


func _add_turn(layer: Node2D, step: Dictionary, module_id: String, layer_id: String) -> void:
	var texture: Texture2D = ROAD_TEXTURES["%s_%s" % [module_id, layer_id]] as Texture2D
	var pivot: Vector2 = Geometry.vector_from_array(step.get("pivot_world_px", []) as Array)
	var holder: Node2D = Node2D.new()
	holder.name = "%s_%s" % [module_id, layer_id]
	holder.position = pivot
	holder.rotation = deg_to_rad(float(step.get("rotation_deg", 0)))
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.position = -texture.get_size() * 0.5
	holder.add_child(sprite)
	layer.add_child(holder)

