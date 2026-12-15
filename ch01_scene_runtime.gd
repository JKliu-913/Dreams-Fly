class_name Ch01SceneRuntime
extends Node2D

const SOURCE_CANVAS_SIZE: Vector2 = Vector2(1920, 1080)
const WORLD_CANVAS_SIZE: Vector2 = Vector2(1536, 864)
const VISUAL_SCALE: float = 0.8
const ENTRY_VISUAL_ANCHOR_SOURCE: Vector2 = Vector2(0, 216)
const BASE_VISUAL_ANCHOR_SOURCE: Vector2 = Vector2(1637, 963)
const ENTRY_VISUAL_ANCHOR: Vector2 = ENTRY_VISUAL_ANCHOR_SOURCE * VISUAL_SCALE
const BASE_VISUAL_ANCHOR: Vector2 = BASE_VISUAL_ANCHOR_SOURCE * VISUAL_SCALE
const BASE_DISPLAY_SCALE: float = 189.0 / 392.0
const EXPECTED_ALPHA_PIXELS: Dictionary = {
	&"Background": 2073600,
	&"PathBorder": 110059,
	&"PathSurface": 502163,
	&"Entrance": 8719,
	&"GoalPedestal": 16160,
}

@onready var base_instance: Node2D = %BaseInstance
@onready var foreground_slot: Node2D = %ForegroundSlot

var _path_surface_image: Image


func _ready() -> void:
	base_instance.scale = Vector2.ONE * BASE_DISPLAY_SCALE


func get_canvas_size() -> Vector2:
	return WORLD_CANVAS_SIZE


func get_source_canvas_size() -> Vector2:
	return SOURCE_CANVAS_SIZE


func get_entry_visual_anchor() -> Vector2:
	return ENTRY_VISUAL_ANCHOR


func get_base_visual_anchor() -> Vector2:
	return BASE_VISUAL_ANCHOR


func get_base_instance() -> Node2D:
	return base_instance


func is_world_point_on_visible_road(world_point: Vector2, alpha_threshold: float = 0.01) -> bool:
	var path_surface: Sprite2D = get_node("Layers/PathSurface") as Sprite2D
	if _path_surface_image == null:
		_path_surface_image = path_surface.texture.get_image()
	var source_point: Vector2 = to_local(world_point)
	var texture_point: Vector2 = source_point - path_surface.position
	var texture_size: Vector2i = path_surface.texture.get_size()
	var pixel: Vector2i = Vector2i(floori(texture_point.x), floori(texture_point.y))
	if pixel.x < 0 or pixel.y < 0 or pixel.x >= texture_size.x or pixel.y >= texture_size.y:
		return false
	return _path_surface_image.get_pixelv(pixel).a >= alpha_threshold


func validate_visual_integrity() -> bool:
	var passed: bool = true
	for node_name: StringName in EXPECTED_ALPHA_PIXELS:
		var sprite: Sprite2D = get_node("Layers/%s" % node_name) as Sprite2D
		var image: Image = sprite.texture.get_image()
		var alpha_pixels: int = _count_nontransparent_pixels(image)
		var expected: int = int(EXPECTED_ALPHA_PIXELS[node_name])
		var matches: bool = alpha_pixels == expected
		print("%s runtime %s alpha pixels %d/%d" % ["PASS" if matches else "FAIL", node_name, alpha_pixels, expected])
		passed = matches and passed
	passed = _report_check((get_node("Layers/Entrance") as Sprite2D).position.x == 0.0, "runtime entrance remains at x=0") and passed
	passed = _report_check(base_instance.global_position.is_equal_approx(to_global(BASE_VISUAL_ANCHOR_SOURCE)), "runtime base visual anchor scales to (1309.6, 770.4)") and passed
	passed = _report_check(foreground_slot.get_child_count() == 0, "runtime foreground slot remains optional and empty") and passed
	return passed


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

