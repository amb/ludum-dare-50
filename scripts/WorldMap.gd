extends Node2D
# A world of terrain, forests, roads and towns that wraps around at the edges.
#
# The map data is generated once and repeats forever in every direction. Tiles,
# and the collisions that come with them, are only painted in chunks near the
# player, so the player never has to be moved at the map edge.

signal world_generated

const WORLD_SIZE = 256
const TILE = 16
const WORLD_PIXELS = WORLD_SIZE * TILE

const CHUNK = 16
# Chunks kept around the one the player is in. Reaches at least 32 tiles.
const LOAD_RADIUS = 2
const UNLOAD_RADIUS = 3

# A road that leaves another one and comes back to it is left out when the loop
# would be shorter than this, in tiles
const SHORTEST_ROAD_LOOP = 120
const SIDES = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]

const NOTHING = -1
const WATER = 0
const DIRT = 1
const GRASS = 2
const FLOOR = 4
const WALL = 5
const ROAD = 8

const OBSTACLE_SOURCE = 6
const PLANT_SOURCE = 7

const SMALL_TREE = Vector2i(0, 0)
const PINE = Vector2i(1, 0)
const BIG_TREES = [Vector2i(2, 0), Vector2i(4, 0)]
const ROCKS = [Vector2i(6, 0), Vector2i(7, 0)]
const GRASS_TUFTS = [Vector2i(6, 1), Vector2i(7, 1)]
const FLOWERS = [Vector2i(6, 2), Vector2i(7, 2)]
const MUSHROOM = Vector2i(6, 3)

# Tiles in the shadow tileset
const SHADOWS = {
	SMALL_TREE: Vector2i(0, 0),
	PINE: Vector2i(1, 0),
	BIG_TREES[0]: Vector2i(2, 0),
	BIG_TREES[1]: Vector2i(2, 0),
	ROCKS[0]: Vector2i(3, 0),
	ROCKS[1]: Vector2i(3, 0),
}

# Trees, rocks and plants come in this many versions, each a few pixels off the
# middle of the tile. They are alternative tiles 1 and up, 0 is in the middle.
const SCATTER = 16
# Plants have one more version for each of these: half a tile towards that corner
const CORNERS = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]

# Atlas coordinates for tiles that are not autotiled, and the fallback (the
# Godot 3 "icon" tile) for autotiles with no variant for a given neighbourhood.
const DEFAULT_ATLAS_COORDS = {
	0: Vector2i(4, 3),   # water
	1: Vector2i(0, 0),   # dirt/base
	2: Vector2i(12, 4),  # grass/vegetation
	4: Vector2i(8, 8),   # room floor
	5: Vector2i(1, 12),  # wall
}

# Peering bits, using the same values as Godot 3 autotile bitmasks.
const PEERING_BITS = {
	TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER: 1,
	TileSet.CELL_NEIGHBOR_TOP_SIDE: 2,
	TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER: 4,
	TileSet.CELL_NEIGHBOR_LEFT_SIDE: 8,
	TileSet.CELL_NEIGHBOR_RIGHT_SIDE: 32,
	TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER: 64,
	TileSet.CELL_NEIGHBOR_BOTTOM_SIDE: 128,
	TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER: 256,
}
const CORNER_BITS = 1 | 4 | 64 | 256

@export var tiles_base_path: NodePath
@export var tiles_ground_path: NodePath
@export var tiles_blocking_path: NodePath
@export var tiles_objects_path: NodePath
@export var tiles_shadows_path: NodePath
@export var map_tileset: TileSet
@export var player_path: NodePath
## 0 makes a different world every time
@export var world_seed := 0
@export var town_count := 7
@export var town_radius := 14
## Roads on top of the ones needed to reach every town. Makes loops and crossings.
@export var extra_roads := 4
@export_range(0.0, 1.0) var water_amount := 0.14
@export_range(0.0, 1.0) var grass_amount := 0.6
@export_range(0.0, 1.0) var forest_amount := 0.3

var tilesBase: TileMapLayer
var tilesGround: TileMapLayer
var tilesBlocking: TileMapLayer
var tilesObjects: TileMapLayer
var tilesShadows: TileMapLayer
var player: Node2D
var rng := RandomNumberGenerator.new()
var mapUpdateTick: Timer

# Grids of [x][y], with NOTHING or one of the tiles above
var baseGrid: Array = []
var groundGrid: Array = []
var blockingGrid: Array = []

# Town centers. The player starts in the first one, at 0, 0.
var towns: Array[Vector2i] = []
# Town center -> the rooms in its houses, without the walls
var rooms := {}
# Vector2i -> [source id, atlas coords], for trees, rocks and plants
var objects := {}
# Vector2i -> true, cells where nothing may grow
var roads := {}

# Autotile source id -> {neighbour bitmask -> atlas coords}
var autotileVariants: Dictionary = {}
# Autotile source ids that only match corners (Godot 3 "2x2" mode)
var cornerOnlySources: Dictionary = {}

# Chunk -> true. Chunk coordinates go on forever, they don't wrap.
var paintedChunks := {}
var chunkQueue: Array[Vector2i] = []
var playerChunk := Vector2i(1 << 20, 0)

func _ready():
	tilesBase = get_node(tiles_base_path)
	tilesGround = get_node(tiles_ground_path)
	tilesBlocking = get_node(tiles_blocking_path)
	tilesObjects = get_node(tiles_objects_path)
	tilesShadows = get_node(tiles_shadows_path)
	player = get_node(player_path)
	_build_autotile_variants()
	_make_scattered_tiles()

	rng.seed = world_seed if world_seed != 0 else randi()
	_generate_world()

	_queue_chunks()
	while not chunkQueue.is_empty():
		_paint_chunk(chunkQueue.pop_front())

	mapUpdateTick = Timer.new()
	mapUpdateTick.autostart = true
	mapUpdateTick.wait_time = 0.5
	mapUpdateTick.timeout.connect(_wrap_entities)
	add_child(mapUpdateTick)

# --- Wrapping ---

func wrap_cell(cell: Vector2i) -> Vector2i:
	return Vector2i(posmod(cell.x, WORLD_SIZE), posmod(cell.y, WORLD_SIZE))

# Shortest way from one cell to another, going over the edge when that is closer
func wrapped_delta(from: Vector2i, to: Vector2i) -> Vector2i:
	var half := Vector2i(WORLD_SIZE / 2, WORLD_SIZE / 2)
	return wrap_cell(to - from + half) - half

func global_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i((pos / TILE).floor())

func _make_grid(value: int) -> Array:
	var grid := []
	for x in range(WORLD_SIZE):
		grid.append([])
		for y in range(WORLD_SIZE):
			grid[x].append(value)
	return grid

func _get_grid_cell(grid: Array, x, y) -> int:
	return grid[posmod(x, WORLD_SIZE)][posmod(y, WORLD_SIZE)]

func _set_grid_cell(grid: Array, x, y, tile_id: int) -> void:
	grid[posmod(x, WORLD_SIZE)][posmod(y, WORLD_SIZE)] = tile_id

# Things left behind show up again when the player has gone around the world.
# They get moved while they are half a world away, so it is never visible.
func _wrap_entities() -> void:
	if not is_instance_valid(player):
		return
	for entity in player.get_parent().get_children():
		if entity is Area2D:
			var diff: Vector2 = entity.global_position - player.global_position
			var shift := (diff / WORLD_PIXELS).round() * WORLD_PIXELS
			if shift != Vector2.ZERO:
				entity.global_position -= shift

# --- Questions about the map ---

func is_water_at_global_position(pos: Vector2) -> bool:
	var cell := global_to_cell(pos)
	return _get_grid_cell(groundGrid, cell.x, cell.y) == WATER

func is_open_cell(cell: Vector2i) -> bool:
	if _get_grid_cell(blockingGrid, cell.x, cell.y) != NOTHING:
		return false
	var object = objects.get(wrap_cell(cell))
	if object != null and object[0] == OBSTACLE_SOURCE:
		return false
	return _get_grid_cell(groundGrid, cell.x, cell.y) not in [WATER, FLOOR]

# --- World generation ---

func _generate_world() -> void:
	baseGrid = _make_grid(DIRT)
	groundGrid = _make_grid(NOTHING)
	blockingGrid = _make_grid(NOTHING)
	objects.clear()
	roads.clear()
	rooms.clear()
	_make_terrain()
	_place_towns()
	for town in towns:
		_pave_square(town)
	_connect_towns()
	for town in towns:
		_build_town(town)
	_grow_objects()
	world_generated.emit()

func _noise(frequency: float) -> PackedByteArray:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi() & 0x7fffffff
	noise.frequency = frequency
	var image := noise.get_seamless_image(WORLD_SIZE, WORLD_SIZE)
	image.convert(Image.FORMAT_L8)
	return image.get_data()

# The noise value that the given share of the map is below
func _noise_level(noise: PackedByteArray, share: float) -> int:
	var sorted := noise.duplicate()
	sorted.sort()
	return sorted[int(clampf(share, 0.0, 1.0) * (sorted.size() - 1))]

func _make_terrain() -> void:
	var height := _noise(0.022)
	var meadow := _noise(0.05)
	var water_level := _noise_level(height, water_amount)
	var grass_level := _noise_level(meadow, 1.0 - grass_amount)
	for x in WORLD_SIZE:
		for y in WORLD_SIZE:
			var i := x + y * WORLD_SIZE
			if height[i] < water_level:
				groundGrid[x][y] = WATER
			elif meadow[i] >= grass_level:
				groundGrid[x][y] = GRASS

func _place_towns() -> void:
	towns = [Vector2i.ZERO]
	var spacing := town_radius * 4.0
	for attempt in 500:
		if towns.size() >= town_count:
			break
		var spot := Vector2i(rng.randi_range(0, WORLD_SIZE - 1), rng.randi_range(0, WORLD_SIZE - 1))
		if towns.all(func(town): return wrapped_delta(town, spot).length() >= spacing):
			towns.append(spot)
	# Dry land for the towns
	for town in towns:
		for x in range(-town_radius - 3, town_radius + 4):
			for y in range(-town_radius - 3, town_radius + 4):
				var cell := town + Vector2i(x, y)
				if Vector2(x, y).length() < town_radius + rng.randf() * 1.5 and _get_grid_cell(groundGrid, cell.x, cell.y) == WATER:
					_set_grid_cell(groundGrid, cell.x, cell.y, NOTHING)

# Every town gets a road to the closest one that is already connected, and then
# the shortest missing ones are added
func _connect_towns() -> void:
	var links := []
	for a in towns.size():
		for b in range(a + 1, towns.size()):
			links.append([wrapped_delta(towns[a], towns[b]).length(), a, b])
	links.sort_custom(func(x, y): return x[0] < y[0])

	var group := range(towns.size())
	var extra := []
	for link in links:
		var from: int = group[link[1]]
		var to: int = group[link[2]]
		if from == to:
			extra.append(link)
			continue
		_make_road(towns[link[1]], towns[link[2]])
		for i in group.size():
			if group[i] == to:
				group[i] = from
	for link in extra.slice(0, extra_roads):
		_make_road(towns[link[1]], towns[link[2]])

# One tile wide, following a gentle curve in straight runs with few turns
func _make_road(from: Vector2i, to: Vector2i) -> void:
	var way := Vector2(wrapped_delta(from, to))
	var side := way.orthogonal().normalized() * way.length() * rng.randf_range(0.05, 0.12)
	var bends := rng.randi_range(1, 3) * (1 if rng.randf() < 0.5 else -1)
	var legs := maxi(2, roundi(way.length() / 16.0))
	var spot := Vector2i.ZERO
	var heading := Vector2i(signi(int(way.x)), 0) if absf(way.x) > absf(way.y) else Vector2i(0, signi(int(way.y)))
	var path: Array[Vector2i] = [wrap_cell(from)]
	for i in range(1, legs + 1):
		var t := float(i) / legs
		var goal := Vector2i((way * t + side * sin(t * PI * bends)).round())
		# Going straight on first keeps the runs long. When the goal is behind,
		# turning first avoids going back over the same road.
		var axis := 0 if heading.x != 0 else 1
		if signi(goal[axis] - spot[axis]) == -heading[axis]:
			axis = 1 - axis
		for leg_axis in [axis, 1 - axis]:
			while spot[leg_axis] != goal[leg_axis]:
				heading = Vector2i.ZERO
				heading[leg_axis] = signi(goal[leg_axis] - spot[leg_axis])
				spot += heading
				path.append(wrap_cell(from + spot))
	_pave_new_parts(_without_loops(path))

# The shortest way through the cells of a path, for when it crosses itself
func _without_loops(path: Array[Vector2i]) -> Array[Vector2i]:
	var cells := {}
	for cell in path:
		cells[cell] = true
	var steps := _steps_along(cells, path[-1])
	var cell := path[0]
	var result: Array[Vector2i] = [cell]
	while cell != path[-1]:
		for side in SIDES:
			var next := wrap_cell(cell + side)
			if steps.get(next, INF) < steps[cell]:
				cell = next
				break
		result.append(cell)
	return result

# Paves a path, except for the parts that only leave a road to come back to it.
# Running right next to a road counts as being on it.
func _pave_new_parts(path: Array[Vector2i]) -> void:
	var last := 0
	for i in range(1, path.size()):
		if not _touches_road(path[i]):
			continue
		var steps := _steps_along(roads, _road_at(path[i]))
		if steps.get(_road_at(path[last]), INF) + i - last >= SHORTEST_ROAD_LOOP:
			for j in range(last, i + 1):
				_pave(path[j])
		last = i

func _touches_road(cell: Vector2i) -> bool:
	return roads.has(_road_at(cell))

# The cell itself if it has a road, or else a road next to it
func _road_at(cell: Vector2i) -> Vector2i:
	if not roads.has(wrap_cell(cell)):
		for side in SIDES:
			if roads.has(wrap_cell(cell + side)):
				return wrap_cell(cell + side)
	return wrap_cell(cell)

# How many steps every cell is from the start, moving only on the given cells
func _steps_along(cells: Dictionary, start: Vector2i) -> Dictionary:
	var steps := {start: 0}
	var queue: Array[Vector2i] = [start]
	var i := 0
	while i < queue.size():
		var cell := queue[i]
		i += 1
		for side in SIDES:
			var next := wrap_cell(cell + side)
			if cells.has(next) and not steps.has(next):
				steps[next] = steps[cell] + 1
				queue.append(next)
	return steps

func _pave(cell: Vector2i) -> void:
	# Roads go over water too, so every town can be reached
	_set_grid_cell(groundGrid, cell.x, cell.y, ROAD)
	roads[wrap_cell(cell)] = true

func _pave_square(town: Vector2i) -> void:
	for x in range(-4, 5):
		for y in range(-4, 5):
			if Vector2(x, y).length() < 4.5:
				_pave(town + Vector2i(x, y))

func _build_town(town: Vector2i) -> void:
	rooms[town] = []
	var wanted := rng.randi_range(5, 8)
	for attempt in 300:
		if rooms[town].size() >= wanted:
			break
		var size := Vector2i(rng.randi_range(5, 9), rng.randi_range(5, 7))
		var spot := Vector2i(
			rng.randi_range(-town_radius, town_radius - size.x),
			rng.randi_range(-town_radius, town_radius - size.y))
		if _try_build_house(town, Rect2i(spot, size)):
			rooms[town].append(Rect2i(town + spot, size).grow(-1))

func _is_free_for_house(town: Vector2i, area: Rect2i) -> bool:
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			var cell := town + Vector2i(x, y)
			if roads.has(wrap_cell(cell)) or _get_grid_cell(blockingGrid, cell.x, cell.y) != NOTHING:
				return false
	return true

func _try_build_house(town: Vector2i, house: Rect2i) -> bool:
	if not _is_free_for_house(town, house.grow(1)):
		return false

	# A door on the side that faces the town square
	var last := house.size - Vector2i.ONE
	var center := house.get_center()
	var door := house.position + Vector2i(rng.randi_range(1, last.x - 1), rng.randi_range(1, last.y - 1))
	var out := Vector2i.ZERO
	if absi(center.x) > absi(center.y):
		out.x = -signi(center.x)
		door.x = house.position.x if out.x < 0 else house.position.x + last.x
	else:
		out.y = -signi(center.y) if center.y != 0 else 1
		door.y = house.position.y if out.y < 0 else house.position.y + last.y

	# And a path from it to the closest road: straight ahead, then one turn
	var path: Array[Vector2i] = []
	var spot := door + out
	while true:
		if house.has_point(spot) or path.size() > town_radius * 2:
			return false
		if _get_grid_cell(blockingGrid, town.x + spot.x, town.y + spot.y) != NOTHING:
			return false
		path.append(spot)
		if _touches_road(town + spot):
			break
		if out.x != 0 and spot.x != 0:
			spot.x -= signi(spot.x)
		elif spot.y != 0:
			spot.y -= signi(spot.y)
		else:
			spot.x -= signi(spot.x)

	for x in house.size.x:
		for y in house.size.y:
			var cell := town + house.position + Vector2i(x, y)
			var edge := x == 0 or y == 0 or x == last.x or y == last.y
			var corner := (x == 0 or x == last.x) and (y == 0 or y == last.y)
			_set_grid_cell(groundGrid, cell.x, cell.y, NOTHING if corner else FLOOR)
			if edge:
				_set_grid_cell(blockingGrid, cell.x, cell.y, WALL)
	_set_grid_cell(blockingGrid, town.x + door.x, town.y + door.y, NOTHING)
	for step in path:
		_pave(town + step)
	return true

func _grow_objects() -> void:
	var trees := _noise(0.03)
	var kinds := _noise(0.015)
	var flowers := _noise(0.06)
	var forest_level := _noise_level(trees, 1.0 - forest_amount)
	var pine_level := _noise_level(kinds, 0.6)
	var flower_level := _noise_level(flowers, 0.8)
	for x in WORLD_SIZE:
		for y in WORLD_SIZE:
			var cell := Vector2i(x, y)
			var ground: int = groundGrid[x][y]
			if ground not in [NOTHING, GRASS] or roads.has(cell) or _is_next_to_building_or_water(cell):
				continue
			var i := x + y * WORLD_SIZE
			var forest := trees[i] >= forest_level
			if towns.any(func(town): return wrapped_delta(town, cell).length() < town_radius):
				forest = false
			var roll := rng.randf()
			if roll < (0.24 if forest else 0.012):
				objects[cell] = [OBSTACLE_SOURCE, _pick_tree(kinds[i] >= pine_level)]
			elif roll > (0.99 if ground == GRASS else 0.97):
				objects[cell] = [OBSTACLE_SOURCE, _pick(ROCKS)]
			elif ground == GRASS and rng.randf() < 0.1:
				var plant: Vector2i = _pick(GRASS_TUFTS)
				if flowers[i] >= flower_level:
					plant = _pick(FLOWERS)
				elif forest and rng.randf() < 0.25:
					plant = MUSHROOM
				objects[cell] = [PLANT_SOURCE, plant]

func _pick(options: Array):
	return options[rng.randi() % options.size()]

func _pick_tree(pines: bool) -> Vector2i:
	var roll := rng.randf()
	if roll < 0.25:
		return SMALL_TREE
	if roll < (0.9 if pines else 0.3):
		return PINE
	return _pick(BIG_TREES)

func _is_next_to_building_or_water(cell: Vector2i) -> bool:
	for x in range(-1, 2):
		for y in range(-1, 2):
			if _get_grid_cell(blockingGrid, cell.x + x, cell.y + y) != NOTHING:
				return true
			if _get_grid_cell(groundGrid, cell.x + x, cell.y + y) in [WATER, FLOOR]:
				return true
	return false

# --- Scattering ---

# How far from the middle a tile may move. Things that block the way stay inside
# their own tile, so the gaps between them don't close and paths stay valid.
func _get_scatter_area(source_id: int, tile: Vector2i) -> Rect2i:
	if source_id == PLANT_SOURCE:
		return Rect2i(-6, -5, 13, 10)
	if tile == SMALL_TREE:
		return Rect2i(-5, -6, 11, 7)
	if tile == PINE:
		return Rect2i(-5, -7, 11, 8)
	if tile in BIG_TREES:
		return Rect2i(-4, -8, 9, 9)
	return Rect2i(-1, -4, 3, 5)

# Version 1 and up, spread evenly over the area. The corners come after those.
func _get_scatter(source_id: int, tile: Vector2i, version: int) -> Vector2i:
	if version > SCATTER:
		return CORNERS[version - SCATTER - 1] * TILE / 2
	var area := _get_scatter_area(source_id, tile)
	return area.position + Vector2i(
		int(fposmod((version - 1) * 0.618, 1.0) * area.size.x),
		int((version - 0.5) / SCATTER * area.size.y))

func _make_scattered_tiles() -> void:
	for source_id in [OBSTACLE_SOURCE, PLANT_SOURCE]:
		var source := tilesObjects.tile_set.get_source(source_id) as TileSetAtlasSource
		for i in source.get_tiles_count():
			_scatter_tile(source, source.get_tile_id(i), source_id)
	var shadows := tilesShadows.tile_set.get_source(0) as TileSetAtlasSource
	for tile in SHADOWS:
		for version in range(1, SCATTER + 1):
			var id := _get_shadow_version(tile, version)
			# The tileset stays loaded when the level restarts
			if not shadows.has_alternative_tile(SHADOWS[tile], id):
				shadows.create_alternative_tile(SHADOWS[tile], id)
				var middle := shadows.get_tile_data(SHADOWS[tile], 0)
				shadows.get_tile_data(SHADOWS[tile], id).texture_origin = middle.texture_origin - _get_scatter(OBSTACLE_SOURCE, tile, version)

func _scatter_tile(source: TileSetAtlasSource, tile: Vector2i, source_id: int) -> void:
	var versions := SCATTER + (CORNERS.size() if source_id == PLANT_SOURCE else 0)
	for version in range(1, versions + 1):
		if source.has_alternative_tile(tile, version):
			continue
		source.create_alternative_tile(tile, version)
		var middle := source.get_tile_data(tile, 0)
		var data := source.get_tile_data(tile, version)
		var move := _get_scatter(source_id, tile, version)
		data.texture_origin = middle.texture_origin - move
		data.y_sort_origin = middle.y_sort_origin + move.y
		for layer in tilesObjects.tile_set.get_physics_layers_count():
			data.set_collision_polygons_count(layer, middle.get_collision_polygons_count(layer))
			for i in middle.get_collision_polygons_count(layer):
				var points := middle.get_collision_polygon_points(layer, i)
				for j in points.size():
					points[j] += Vector2(move)
				data.set_collision_polygon_points(layer, i, points)

# Different kinds of trees share a shadow but not how far they move
func _get_shadow_version(tile: Vector2i, version: int) -> int:
	return version + SHADOWS.keys().find(tile) * SCATTER if version > 0 else 0

# Always the same for the same place
func _pick_version(cell: Vector2i, source_id: int) -> int:
	var number := hash(wrap_cell(cell))
	if source_id == PLANT_SOURCE:
		# The tiles at the edge of the grass only have grass in the corners where
		# all four tiles are grass, so the plants there go to one of those
		var corners := []
		for i in CORNERS.size():
			if _is_grass_corner(cell, CORNERS[i]):
				corners.append(SCATTER + 1 + i)
		if corners.is_empty():
			# A small round patch of its own
			return 0
		if corners.size() < CORNERS.size():
			return corners[posmod(number, corners.size())]
	return 1 + posmod(number, SCATTER)

func _is_grass_corner(cell: Vector2i, corner: Vector2i) -> bool:
	for offset in [Vector2i.ZERO, Vector2i(corner.x, 0), Vector2i(0, corner.y), corner]:
		if _get_grid_cell(groundGrid, cell.x + offset.x, cell.y + offset.y) != GRASS:
			return false
	return true

# --- Painting ---

func _process(_delta):
	if is_instance_valid(player):
		_queue_chunks()
	# One per frame, they are far outside the view
	if not chunkQueue.is_empty():
		_paint_chunk(chunkQueue.pop_front())

func _queue_chunks() -> void:
	var center := Vector2i((player.global_position / (CHUNK * TILE)).floor())
	if center == playerChunk:
		return
	playerChunk = center
	chunkQueue.clear()
	for x in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
		for y in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
			var chunk := center + Vector2i(x, y)
			if not paintedChunks.has(chunk):
				chunkQueue.append(chunk)
	chunkQueue.sort_custom(func(a, b):
		return (a - center).length_squared() < (b - center).length_squared())
	for chunk in paintedChunks.keys():
		var away: Vector2i = (chunk - center).abs()
		if maxi(away.x, away.y) > UNLOAD_RADIUS:
			_erase_chunk(chunk)

func _paint_chunk(chunk: Vector2i) -> void:
	paintedChunks[chunk] = true
	var start := chunk * CHUNK
	for x in range(start.x, start.x + CHUNK):
		for y in range(start.y, start.y + CHUNK):
			var coords := Vector2i(x, y)
			tilesBase.set_cell(coords, DIRT, DEFAULT_ATLAS_COORDS[DIRT])
			_paint_cell(groundGrid, tilesGround, coords)
			_paint_cell(blockingGrid, tilesBlocking, coords)
			var object = objects.get(wrap_cell(coords))
			var version := _pick_version(coords, object[0]) if object != null else 0
			if object != null:
				tilesObjects.set_cell(coords, object[0], object[1], version)
			else:
				tilesObjects.erase_cell(coords)
			if object != null and object[0] == OBSTACLE_SOURCE:
				tilesShadows.set_cell(coords, 0, SHADOWS[object[1]], _get_shadow_version(object[1], version))
			else:
				tilesShadows.erase_cell(coords)

func _paint_cell(grid: Array, tmap: TileMapLayer, coords: Vector2i) -> void:
	var tile_id := _get_grid_cell(grid, coords.x, coords.y)
	if tile_id == NOTHING:
		tmap.erase_cell(coords)
		return
	var atlas_coords: Vector2i = DEFAULT_ATLAS_COORDS.get(tile_id, Vector2i.ZERO)
	if autotileVariants.has(tile_id):
		atlas_coords = autotileVariants[tile_id].get(_get_autotile_mask(grid, coords.x, coords.y, tile_id), atlas_coords)
	tmap.set_cell(coords, tile_id, atlas_coords)

func _erase_chunk(chunk: Vector2i) -> void:
	paintedChunks.erase(chunk)
	var start := chunk * CHUNK
	for x in range(start.x, start.x + CHUNK):
		for y in range(start.y, start.y + CHUNK):
			for layer in [tilesBase, tilesGround, tilesBlocking, tilesObjects, tilesShadows]:
				layer.erase_cell(Vector2i(x, y))

# --- Tiles that depend on their neighbors ---

func _build_autotile_variants() -> void:
	autotileVariants.clear()
	cornerOnlySources.clear()
	for i in range(map_tileset.get_source_count()):
		var source_id := map_tileset.get_source_id(i)
		var source := map_tileset.get_source(source_id) as TileSetAtlasSource
		var variants := {}
		for t in range(source.get_tiles_count()):
			var coords := source.get_tile_id(t)
			var data := source.get_tile_data(coords, 0)
			if data.terrain_set < 0 or data.terrain < 0:
				continue
			if map_tileset.get_terrain_set_mode(data.terrain_set) == TileSet.TERRAIN_MODE_MATCH_CORNERS:
				cornerOnlySources[source_id] = true
			var mask := 0
			for neighbour in PEERING_BITS:
				if data.is_valid_terrain_peering_bit(neighbour) and data.get_terrain_peering_bit(neighbour) == data.terrain:
					mask |= PEERING_BITS[neighbour]
			variants[mask] = coords
		if not variants.is_empty():
			autotileVariants[source_id] = variants

# Same rules as Godot 3 autotiling: neighbours match when they have the same
# tile id, and a corner only counts when both sides next to it match too.
# Unlike set_cells_terrain_connect() this never changes any other cell.
func _get_autotile_mask(grid: Array, x: int, y: int, tile_id: int) -> int:
	var top := _get_grid_cell(grid, x, y - 1) == tile_id
	var bottom := _get_grid_cell(grid, x, y + 1) == tile_id
	var left := _get_grid_cell(grid, x - 1, y) == tile_id
	var right := _get_grid_cell(grid, x + 1, y) == tile_id
	var mask := 0
	if top:
		mask |= 2
	if left:
		mask |= 8
	if right:
		mask |= 32
	if bottom:
		mask |= 128
	if top and left and _get_grid_cell(grid, x - 1, y - 1) == tile_id:
		mask |= 1
	if top and right and _get_grid_cell(grid, x + 1, y - 1) == tile_id:
		mask |= 4
	if bottom and left and _get_grid_cell(grid, x - 1, y + 1) == tile_id:
		mask |= 64
	if bottom and right and _get_grid_cell(grid, x + 1, y + 1) == tile_id:
		mask |= 256
	if cornerOnlySources.has(tile_id):
		mask &= CORNER_BITS
	return mask
