extends Node

signal scene_ready(camera: Camera2D, map_size_pixels: Vector2)

const TILE_SIZE: Vector2i = Vector2i(64, 64)
const MAP_SIZE: Vector2i = Vector2i(20, 14)
const MAP_SIZE_PIXELS: Vector2 = Vector2(MAP_SIZE * TILE_SIZE)
const MAP_CENTER: Vector2 = MAP_SIZE_PIXELS * 0.5

const GRASS_SOURCE_ID: int = 0
const PATH_SOURCE_ID: int = 0
const PATH_EDGE_SOURCE_ID: int = 1
const ATLAS_COORDS: Vector2i = Vector2i.ZERO
const GROUND_SATURATION_AMOUNT: float = 0.8

const RIVER_TEXTURE_PATH: String = "res://art/environment/river_strip.png"
const BRIDGE_TEXTURE_PATH: String = "res://art/environment/bridge_wood.png"

const RUIN_TEXTURE_PATHS: Dictionary = {
	"RuinsA": "res://art/environment/ruin_a.png",
	"RuinsB": "res://art/environment/ruin_b.png",
	"RuinsC": "res://art/environment/ruin_c.png",
	"RuinsD": "res://art/environment/ruin_d.png",
}

func _ready() -> void:
	_setup_current_scene.call_deferred()


func _setup_current_scene() -> void:
	await get_tree().process_frame

	var game: Node = get_tree().current_scene
	if game == null:
		push_warning("SceneSetup could not find a current scene.")
		return
	if game.scene_file_path in [
		"res://ch01_demo_scene.tscn",
		"res://ch01_path_graybox_review.tscn",
		"res://ch01_path_graybox_v3_review.tscn",
		"res://ch01_logic_region_review.tscn",
		"res://ch01_scene_v2_1_art_review.tscn",
		"res://ch01_scene_v3_1_art_review.tscn",
		"res://ch01_scene_runtime_v3_1.tscn",
		"res://ch01_scene_runtime_v3_1_validation.tscn",
		"res://ch01_v3_placement_review.tscn",
		"res://ch01_scene_runtime.tscn",
		"res://ch01_runtime_module_validation.tscn",
	] or game.name == "Ch01DemoScene":
		return
	if not game.has_node("MainCamera") or not game.has_node("GroundLayer") or not game.has_node("PathLayer") or not game.has_node("WorldYSort"):
		return

	var camera: Camera2D = game.get_node("MainCamera") as Camera2D
	camera.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	camera.position = MAP_CENTER
	camera.enabled = true

	var ground_layer: TileMapLayer = game.get_node("GroundLayer") as TileMapLayer
	var path_layer: TileMapLayer = game.get_node("PathLayer") as TileMapLayer
	_setup_ground(ground_layer)
	_setup_paths(path_layer)

	var world_y_sort: Node2D = game.get_node("WorldYSort") as Node2D
	world_y_sort.y_sort_enabled = true
	_setup_world_sprites(world_y_sort)
	_setup_preview_assets(world_y_sort)

	scene_ready.emit(camera, MAP_SIZE_PIXELS)


func _setup_ground(layer: TileMapLayer) -> void:
	layer.tile_set = _build_single_tile_set(
		Color(0.36, 0.58, 0.32),
		Color(0.28, 0.44, 0.25),
		Color(0.40, 0.62, 0.34)
	)
	layer.clear()

	for y: int in MAP_SIZE.y:
		for x: int in MAP_SIZE.x:
			layer.set_cell(Vector2i(x, y), GRASS_SOURCE_ID, ATLAS_COORDS)


func _setup_paths(layer: TileMapLayer) -> void:
	layer.tile_set = _build_single_tile_set(
		Color(0.72, 0.58, 0.38),
		Color(0.48, 0.36, 0.22),
		Color(0.79, 0.65, 0.43)
	)
	layer.clear()

	var left_path: Array[Vector2i] = [
		Vector2i(4, 0), Vector2i(4, 1), Vector2i(5, 2), Vector2i(6, 3),
		Vector2i(7, 4), Vector2i(7, 5), Vector2i(6, 6), Vector2i(5, 7),
		Vector2i(4, 8), Vector2i(4, 9), Vector2i(5, 10), Vector2i(6, 11),
		Vector2i(6, 12), Vector2i(7, 13)
	]
	var right_path: Array[Vector2i] = [
		Vector2i(15, 0), Vector2i(15, 1), Vector2i(14, 2), Vector2i(13, 3),
		Vector2i(12, 4), Vector2i(12, 5), Vector2i(13, 6), Vector2i(14, 7),
		Vector2i(15, 8), Vector2i(15, 9), Vector2i(14, 10), Vector2i(13, 11),
		Vector2i(13, 12), Vector2i(12, 13)
	]

	_paint_path(layer, left_path)
	_paint_path(layer, right_path)
	_add_path_edges(layer, left_path + right_path)


func _paint_path(layer: TileMapLayer, cells: Array[Vector2i]) -> void:
	for cell: Vector2i in cells:
		layer.set_cell(cell, PATH_SOURCE_ID, ATLAS_COORDS)
		var shoulder: Vector2i = cell + Vector2i(1, 0)
		if shoulder.x < MAP_SIZE.x:
			layer.set_cell(shoulder, PATH_SOURCE_ID, ATLAS_COORDS)


func _add_path_edges(layer: TileMapLayer, path_cells: Array[Vector2i]) -> void:
	var painted_path_cells: Dictionary = {}
	for cell: Vector2i in path_cells:
		painted_path_cells[cell] = true
		var shoulder: Vector2i = cell + Vector2i(1, 0)
		if shoulder.x < MAP_SIZE.x:
			painted_path_cells[shoulder] = true

	var edge_set: Dictionary = {}
	var offsets: Array[Vector2i] = [
		Vector2i(1, 0),
		Vector2i(-1, 0),
		Vector2i(0, 1),
		Vector2i(0, -1),
	]
	for cell: Vector2i in painted_path_cells.keys():
		for offset: Vector2i in offsets:
			var neighbor: Vector2i = cell + offset
			if neighbor.x < 0 or neighbor.x >= MAP_SIZE.x or neighbor.y < 0 or neighbor.y >= MAP_SIZE.y:
				continue
			if not painted_path_cells.has(neighbor):
				edge_set[neighbor] = true

	for edge_cell: Vector2i in edge_set.keys():
		layer.set_cell(edge_cell, PATH_EDGE_SOURCE_ID, ATLAS_COORDS)


func _setup_world_sprites(world_y_sort: Node2D) -> void:
	var river: Sprite2D = world_y_sort.get_node("River") as Sprite2D
	river.texture = _load_texture(RIVER_TEXTURE_PATH)
	if river.texture == null:
		river.texture = _make_rect_texture(Vector2i(MAP_SIZE_PIXELS.x, 96), Color(0.18, 0.55, 0.78), Color(0.49, 0.82, 0.96))
	river.position = MAP_CENTER

	var bridge_a: Sprite2D = world_y_sort.get_node("BridgeA") as Sprite2D
	var bridge_b: Sprite2D = world_y_sort.get_node("BridgeB") as Sprite2D
	var bridge_texture: Texture2D = _load_texture(BRIDGE_TEXTURE_PATH)
	if bridge_texture == null:
		bridge_texture = _make_bridge_texture()
	bridge_a.texture = bridge_texture
	bridge_b.texture = bridge_texture
	bridge_a.position = Vector2(384, MAP_CENTER.y)
	bridge_b.position = Vector2(896, MAP_CENTER.y)

	var shadow_texture: Texture2D = _make_oval_texture(Vector2i(48, 20), 0.35)
	for shadow: Sprite2D in world_y_sort.find_children("Shadow", "Sprite2D", true, false):
		shadow.texture = shadow_texture
		shadow.scale = Vector2(1.65, 1.0)
		shadow.position = Vector2(8, 28)
		shadow.modulate.a = 0.35
		shadow.z_index = -1

	for ruin_name: String in RUIN_TEXTURE_PATHS.keys():
		var ruin: Node2D = world_y_sort.get_node("Obstacles/%s" % ruin_name) as Node2D
		var placeholder: CanvasItem = ruin.get_node_or_null("Sprite") as CanvasItem
		if placeholder != null:
			placeholder.visible = false

		var art: Sprite2D = _get_or_create_sprite(ruin, "Art")
		art.texture = _load_texture(RUIN_TEXTURE_PATHS[ruin_name])
		art.centered = true
		art.offset = Vector2(0, -64)
		art.z_index = 1


func _setup_preview_assets(world_y_sort: Node2D) -> void:
	var towers: Node2D = world_y_sort.get_node("Towers") as Node2D
	var enemies: Node2D = world_y_sort.get_node("Enemies") as Node2D

	_add_sprite(towers, "PlaceableBaseStone", "res://art/environment/placeable_base_stone.png", Vector2(640, 224), Vector2.ZERO, 0)
	_add_shadow(towers, "CannonPreviewShadow", Vector2(640, 230), Vector2(1.9, 1.0), 1)
	_add_sprite(towers, "CannonPreview", "res://art/towers/cannon_lv1.png", Vector2(640, 224), Vector2(0, -80), 2)
	_add_sprite(towers, "PlaceableBaseWood", "res://art/environment/placeable_base_wood.png", Vector2(832, 672), Vector2.ZERO, 0)
	_add_shadow(towers, "ArcherPreviewShadow", Vector2(832, 678), Vector2(1.8, 1.0), 1)
	_add_sprite(towers, "ArcherPreview", "res://art/towers/archer_lv1.png", Vector2(832, 672), Vector2(0, -80), 2)

	_add_shadow(enemies, "SoldierBasicPreviewShadow", Vector2(352, 484), Vector2(1.0, 0.82), 2)
	_add_sprite(enemies, "SoldierBasicPreview", "res://art/characters/soldier_basic.png", Vector2(352, 480), Vector2(0, -64), 3)
	_add_shadow(enemies, "RunnerLightPreviewShadow", Vector2(928, 420), Vector2(0.9, 0.75), 2)
	_add_sprite(enemies, "RunnerLightPreview", "res://art/characters/runner_light.png", Vector2(928, 416), Vector2(0, -64), 3)

	_add_sprite(world_y_sort, "CannonProjectilePreview", "res://art/vfx/cannon_projectile.png", Vector2(512, 300), Vector2.ZERO, 20)
	_add_sprite(world_y_sort, "ArrowProjectilePreview", "res://art/vfx/arrow_projectile.png", Vector2(760, 640), Vector2.ZERO, 20)
	_add_sprite(world_y_sort, "FrostImpactPreview", "res://art/vfx/frost_impact.png", Vector2(960, 416), Vector2.ZERO, 21)


func _build_tile_set_from_texture(texture_path: String, fill_color: Color, border_color: Color, accent_color: Color) -> TileSet:
	var texture: Texture2D = _load_texture(texture_path)
	if texture == null:
		return _build_single_tile_set(fill_color, border_color, accent_color)

	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = TILE_SIZE
	source.create_tile(ATLAS_COORDS)

	var tile_set: TileSet = TileSet.new()
	tile_set.tile_size = TILE_SIZE
	tile_set.add_source(source, 0)
	return tile_set


func _build_single_tile_set(fill_color: Color, border_color: Color, _accent_color: Color) -> TileSet:
	var image: Image = Image.create_empty(TILE_SIZE.x, TILE_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(_desaturate_color(fill_color, GROUND_SATURATION_AMOUNT))

	for y: int in TILE_SIZE.y:
		for x: int in TILE_SIZE.x:
			var block_x: int = x / 8
			var block_y: int = y / 8
			if (block_x + block_y) % 2 == 1:
				image.set_pixel(x, y, _desaturate_color(border_color, GROUND_SATURATION_AMOUNT))

	var texture: ImageTexture = ImageTexture.create_from_image(image)
	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = TILE_SIZE
	source.create_tile(ATLAS_COORDS)

	var tile_set: TileSet = TileSet.new()
	tile_set.tile_size = TILE_SIZE
	tile_set.add_source(source, 0)
	tile_set.add_source(_build_path_edge_source(), PATH_EDGE_SOURCE_ID)
	return tile_set


func _build_path_edge_source() -> TileSetAtlasSource:
	var image: Image = Image.create_empty(TILE_SIZE.x, TILE_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))

	var edge_color: Color = Color(0.34, 0.25, 0.14, 0.18)
	for y: int in TILE_SIZE.y:
		for x: int in TILE_SIZE.x:
			var edge_distance: int = min(min(x, TILE_SIZE.x - 1 - x), min(y, TILE_SIZE.y - 1 - y))
			if edge_distance < 10:
				var alpha: float = (1.0 - float(edge_distance) / 10.0) * edge_color.a
				image.set_pixel(x, y, Color(edge_color.r, edge_color.g, edge_color.b, alpha))

	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = TILE_SIZE
	source.create_tile(ATLAS_COORDS)
	return source


func _make_rect_texture(size: Vector2i, fill_color: Color, accent_color: Color) -> Texture2D:
	var image: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(fill_color)

	for y: int in size.y:
		for x: int in size.x:
			if (x + y * 3) % 53 == 0:
				image.set_pixel(x, y, accent_color)

	return ImageTexture.create_from_image(image)


func _make_bridge_texture() -> Texture2D:
	var size: Vector2i = Vector2i(128, 96)
	var image: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.34, 0.22, 0.13))

	for y: int in size.y:
		for x: int in size.x:
			if y < 8 or y > size.y - 9:
				image.set_pixel(x, y, Color(0.21, 0.13, 0.08))
			elif x % 24 < 3:
				image.set_pixel(x, y, Color(0.23, 0.14, 0.08))
			elif y % 20 < 3:
				image.set_pixel(x, y, Color(0.47, 0.31, 0.18))

	return ImageTexture.create_from_image(image)


func _make_oval_texture(size: Vector2i, alpha: float) -> Texture2D:
	var image: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))

	var center: Vector2 = Vector2(size) * 0.5
	for y: int in size.y:
		for x: int in size.x:
			var delta: Vector2 = (Vector2(x, y) - center) / center
			var distance: float = delta.length()
			if distance <= 1.0:
				image.set_pixel(x, y, Color(0, 0, 0, (1.0 - distance) * alpha))

	return ImageTexture.create_from_image(image)


func _load_texture(path: String) -> Texture2D:
	var image: Image = Image.load_from_file(path)
	if image == null or image.is_empty():
		push_warning("Could not load texture: %s" % path)
		return null
	return ImageTexture.create_from_image(image)


func _get_or_create_sprite(parent: Node, node_name: String) -> Sprite2D:
	var sprite: Sprite2D = parent.get_node_or_null(node_name) as Sprite2D
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.name = node_name
		parent.add_child(sprite)
	return sprite


func _add_sprite(parent: Node, node_name: String, texture_path: String, position: Vector2, offset: Vector2, z_index: int) -> void:
	var sprite: Sprite2D = _get_or_create_sprite(parent, node_name)
	sprite.texture = _load_texture(texture_path)
	sprite.position = position
	sprite.offset = offset
	sprite.centered = true
	sprite.z_index = z_index


func _add_shadow(parent: Node, node_name: String, position: Vector2, scale: Vector2, z_index: int) -> void:
	var shadow: Sprite2D = _get_or_create_sprite(parent, node_name)
	shadow.texture = _make_oval_texture(Vector2i(48, 20), 0.35)
	shadow.position = position
	shadow.scale = scale
	shadow.centered = true
	shadow.z_index = z_index


func _desaturate_color(color: Color, amount: float) -> Color:
	var luminance: float = color.r * 0.299 + color.g * 0.587 + color.b * 0.114
	return Color(
		lerpf(luminance, color.r, amount),
		lerpf(luminance, color.g, amount),
		lerpf(luminance, color.b, amount),
		color.a
	)

