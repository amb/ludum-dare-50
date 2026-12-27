extends Control
# The world around the player, one pixel per tile. Wraps around like the world.
# Important drops flash on it. They are in the group minimap_drop and have:
#   MINIMAP_COLOR
#   MINIMAP_FROM_AFAR, true to show at the edge when it is outside the map

@export var map_source_path: NodePath
@export var player_path: NodePath
## Screen pixels per tile. 2 is the same pixel size as the rest of the game.
@export var pixel_size := 2

@export_group("Colors")
@export var dirt_color := Color("524b34")
@export var grass_color := Color("5d8a3a")
@export var water_color := Color("5b6ee1")
@export var road_color := Color("a8a8b0")
@export var floor_color := Color("802a48")
@export var wall_color := Color("222034")
@export var tree_color := Color("2c5a2e")
@export var rock_color := Color("847e87")
@export var player_color := Color.WHITE
@export var frame_color := Color("222034")
## Drops flash between this and their own color
@export var flash_color := Color.WHITE

## Seconds each color of a flashing drop is shown
@export var flash_time := 0.25

var mapSource: Node
var player: Node2D
var texture: ImageTexture
var center := Vector2i.ZERO
var flashAge := 0.0
var flashing := false

func _ready():
	mapSource = get_node(map_source_path)
	player = get_node(player_path)
	mapSource.world_generated.connect(_build_texture)
	_build_texture()

func _build_texture() -> void:
	var size_in_tiles: int = mapSource.WORLD_SIZE
	var image := Image.create(size_in_tiles, size_in_tiles, false, Image.FORMAT_RGB8)
	var ground_colors := {
		mapSource.NOTHING: dirt_color,
		mapSource.GRASS: grass_color,
		mapSource.WATER: water_color,
		mapSource.ROAD: road_color,
		mapSource.FLOOR: floor_color,
	}
	for x in size_in_tiles:
		for y in size_in_tiles:
			var is_wall: bool = mapSource.blockingGrid[x][y] != mapSource.NOTHING
			image.set_pixel(x, y, wall_color if is_wall else ground_colors[mapSource.groundGrid[x][y]])
	for cell in mapSource.objects:
		var object: Array = mapSource.objects[cell]
		if object[0] == mapSource.OBSTACLE_SOURCE:
			image.set_pixelv(cell, rock_color if object[1] in mapSource.ROCKS else tree_color)
	texture = ImageTexture.create_from_image(image)
	queue_redraw()

func _process(delta):
	flashAge += delta
	if flashAge >= flash_time:
		flashAge = 0.0
		flashing = not flashing
		queue_redraw()
	if not is_instance_valid(player):
		return
	var cell: Vector2i = mapSource.global_to_cell(player.global_position)
	if cell != center:
		center = cell
		queue_redraw()

# The visible part can go over the edges of the world, so it is put together from
# up to four parts. Returns [place on screen, part of the texture] for each.
func _get_parts() -> Array:
	var world: int = mapSource.WORLD_SIZE
	var tiles := Vector2i(size) / pixel_size
	var start: Vector2i = mapSource.wrap_cell(center - tiles / 2)
	var parts := []
	for x in range(0, start.x + tiles.x, world):
		for y in range(0, start.y + tiles.y, world):
			var part := Rect2i(x, y, world, world).intersection(Rect2i(start, tiles))
			if part.has_area():
				parts.append([
					Rect2((part.position - start) * pixel_size, part.size * pixel_size),
					Rect2(part.position - Vector2i(x, y), part.size)])
	return parts

func _draw():
	draw_rect(Rect2(Vector2.ZERO, size).grow(pixel_size), frame_color)
	for part in _get_parts():
		draw_texture_rect_region(texture, part[0], part[1])
	_draw_drops()
	# The player, with an outline to stand out
	var spot := Rect2(Vector2i(size) / pixel_size / 2 * pixel_size, Vector2.ONE * pixel_size)
	draw_rect(spot.grow(pixel_size), frame_color)
	draw_rect(spot, player_color)

func _draw_drops() -> void:
	var tiles := Vector2i(size) / pixel_size
	for drop in get_tree().get_nodes_in_group("minimap_drop"):
		var spot: Vector2i = mapSource.wrapped_delta(center, mapSource.global_to_cell(drop.global_position)) + tiles / 2
		# Two pixels wide and an outline
		var inside := spot.clamp(Vector2i.ONE, tiles - Vector2i(3, 3))
		if spot != inside and not drop.MINIMAP_FROM_AFAR:
			continue
		var dot := Rect2(inside * pixel_size, Vector2.ONE * 2 * pixel_size)
		draw_rect(dot.grow(pixel_size), frame_color)
		draw_rect(dot, flash_color if flashing else drop.MINIMAP_COLOR)
