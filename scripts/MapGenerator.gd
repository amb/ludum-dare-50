extends Node2D

@export var tiles_base_path: NodePath
@export var tiles_ground_path: NodePath
@export var tiles_blocking_path: NodePath
@export var map_tileset: TileSet

var tilesBase: TileMapLayer
var tilesGround: TileMapLayer
var tilesBlocking: TileMapLayer
var mapSize := 128
var mapHalfSize := 64

var baseGrid: Array = []
var groundGrid: Array = []
var blockingGrid: Array = []

var mapUpdateTick: Timer
var cellsNextToWater: Dictionary = {}
var cellsNextToWaterList: Array[Vector2i] = []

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

# Autotile source id -> {neighbour bitmask -> atlas coords}
var autotileVariants: Dictionary = {}
# Autotile source ids that only match corners (Godot 3 "2x2" mode)
var cornerOnlySources: Dictionary = {}

func _make_grid(value: int) -> Array:
	var grid := []
	for x in range(mapSize):
		grid.append([])
		for y in range(mapSize):
			grid[x].append(value)
	return grid

func _set_grid_cell(grid: Array, x, y, tile_id: int) -> void:
	var ix := int(x)
	var iy := int(y)
	if ix < 0 or iy < 0 or ix >= mapSize or iy >= mapSize:
		return
	grid[ix][iy] = tile_id

func _get_grid_cell(grid: Array, x, y) -> int:
	var ix := int(x)
	var iy := int(y)
	if ix < 0 or iy < 0 or ix >= mapSize or iy >= mapSize:
		return -1
	return grid[ix][iy]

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

func _render_cell(grid: Array, tmap: TileMapLayer, x: int, y: int) -> void:
	if x < 0 or y < 0 or x >= mapSize or y >= mapSize:
		return
	var coords := Vector2i(x, y)
	var tile_id: int = grid[x][y]
	if tile_id < 0:
		tmap.erase_cell(coords)
		return
	var atlas_coords: Vector2i = DEFAULT_ATLAS_COORDS.get(tile_id, Vector2i.ZERO)
	if autotileVariants.has(tile_id):
		atlas_coords = autotileVariants[tile_id].get(_get_autotile_mask(grid, x, y, tile_id), atlas_coords)
	if tmap.get_cell_source_id(coords) != tile_id or tmap.get_cell_atlas_coords(coords) != atlas_coords:
		tmap.set_cell(coords, tile_id, atlas_coords)

func _render_grid_to_layer(grid: Array, tmap: TileMapLayer) -> void:
	tmap.clear()
	for x in range(mapSize):
		for y in range(mapSize):
			_render_cell(grid, tmap, x, y)

func _get_grid_neighbours(grid: Array, x: int, y: int) -> Array:
	return [
		_get_grid_cell(grid, x, y - 1),
		_get_grid_cell(grid, x + 1, y - 1),
		_get_grid_cell(grid, x + 1, y),
		_get_grid_cell(grid, x + 1, y + 1),
		_get_grid_cell(grid, x, y + 1),
		_get_grid_cell(grid, x - 1, y + 1),
		_get_grid_cell(grid, x - 1, y),
		_get_grid_cell(grid, x - 1, y - 1),
	]

func _cell_dynamics_grid(grid: Array, range_a: int, range_b: int, tile_id: int, iterations: int) -> void:
	for _it in range(iterations):
		var changes := {}
		for x in range(mapSize):
			for y in range(mapSize):
				var n_cells := _get_grid_neighbours(grid, x, y).count(tile_id)
				if n_cells < range_a:
					changes[Vector2i(x, y)] = -1
				if n_cells > range_b:
					changes[Vector2i(x, y)] = tile_id
		for cell in changes.keys():
			var existing := _get_grid_cell(grid, cell.x, cell.y)
			if existing == -1 or existing == tile_id:
				_set_grid_cell(grid, cell.x, cell.y, changes[cell])

func _center_distance_grid(power: float) -> Array:
	var distances := []
	for x in range(mapSize):
		distances.append([])
		for y in range(mapSize):
			var xd := float(abs(x) - mapHalfSize)
			var yd := float(abs(y) - mapHalfSize)
			distances[x].append(pow(clamp((float(mapHalfSize) - sqrt(xd * xd + yd * yd)) / mapHalfSize, 0.0, 1.0), power))
	return distances

func _grid_with_value(value) -> Array:
	var grid := []
	for x in range(mapSize):
		grid.append([])
		for y in range(mapSize):
			grid[x].append(value)
	return grid

func _probability_tile_fill_grid(grid: Array, tile_id: int, probability_grid: Array) -> void:
	for x in range(mapSize):
		for y in range(mapSize):
			if grid[x][y] == -1 and randf() > probability_grid[x][y]:
				grid[x][y] = tile_id

func _get_blocking_grid_from_tile(grid: Array, tile_id: int) -> Array:
	var res := []
	for x in range(mapSize):
		res.append([])
		for y in range(mapSize):
			res[x].append(grid[x][y] == tile_id)
	return res

func _remove_with_grid(grid: Array, tile_id: int, mask_grid: Array) -> void:
	for x in range(mapSize):
		for y in range(mapSize):
			if mask_grid[x][y] and grid[x][y] == tile_id:
				grid[x][y] = -1

func _add_rooms_grid(grid: Array, block_mask: Array) -> Array:
	var new_tiles := _grid_with_value(false)
	var rooms := []
	var found_rooms := 0
	for _tr in range(50):
		var sizex := (randi() % 4) * 2 + 6
		var sizey := (randi() % 4) * 2 + 6
		var asize := 18
		var loc := Vector2i(
			randi() % (asize * 2 - sizex) + int(mapSize * 0.5) - asize,
			randi() % (asize * 2 - sizey) + int(mapSize * 0.5) - asize
		)
		var fits := true
		for y in range(-1, sizey + 2):
			for x in range(-1, sizex + 2):
				if block_mask[loc.x + x][loc.y + y]:
					fits = false
					break
			if not fits:
				break
		if fits:
			found_rooms += 1
			rooms.append([loc.x, loc.y, sizex, sizey])
			for x in range(sizex + 1):
				for y in range(sizey + 1):
					var cx := loc.x + x
					var cy := loc.y + y
					grid[cx][cy] = 4
					new_tiles[cx][cy] = true
					block_mask[cx][cy] = true
		if found_rooms > 5:
			break
	return [new_tiles, rooms]

func _add_water_frontier_cell(cell: Vector2i) -> void:
	if cell.x < 0 or cell.y < 0 or cell.x >= mapSize or cell.y >= mapSize:
		return
	if cellsNextToWater.has(cell):
		return
	cellsNextToWater[cell] = cellsNextToWaterList.size()
	cellsNextToWaterList.append(cell)

func _remove_water_frontier_cell(cell: Vector2i) -> void:
	if not cellsNextToWater.has(cell):
		return
	var idx: int = cellsNextToWater[cell]
	var last_cell: Vector2i = cellsNextToWaterList[-1]
	cellsNextToWaterList[idx] = last_cell
	cellsNextToWater[last_cell] = idx
	cellsNextToWaterList.pop_back()
	cellsNextToWater.erase(cell)

func _rebuild_water_frontier() -> void:
	cellsNextToWater.clear()
	cellsNextToWaterList.clear()
	for x in range(mapSize):
		for y in range(mapSize):
			var nb := _get_grid_neighbours(groundGrid, x, y)
			if groundGrid[x][y] != 0 and (nb[0] == 0 or nb[2] == 0 or nb[4] == 0 or nb[6] == 0):
				_add_water_frontier_cell(Vector2i(x, y))

func _generate_new_map(min_range: int, max_range: int, iterations: int) -> void:
	baseGrid = _make_grid(-1)
	groundGrid = _make_grid(-1)
	blockingGrid = _make_grid(-1)
	for x in range(1, mapSize - 1):
		for y in range(1, mapSize - 1):
			baseGrid[x][y] = 1

	_probability_tile_fill_grid(groundGrid, 0, _center_distance_grid(1.0))
	_cell_dynamics_grid(groundGrid, min_range, max_range, 0, iterations)

	var water_mask := _get_blocking_grid_from_tile(groundGrid, 0)
	water_mask[mapHalfSize][mapHalfSize] = true
	var room_result := _add_rooms_grid(groundGrid, water_mask)
	var new_rooms: Array = room_result[1]
	for r in new_rooms:
		var loc := Vector2i(r[0], r[1])
		var sizex: int = r[2]
		var sizey: int = r[3]

		groundGrid[loc.x][loc.y] = -1
		groundGrid[loc.x + sizex][loc.y] = -1
		groundGrid[loc.x][loc.y + sizey] = -1
		groundGrid[loc.x + sizex][loc.y + sizey] = -1

		for y in range(sizey + 1):
			blockingGrid[loc.x][loc.y + y] = 5
			blockingGrid[loc.x + sizex][loc.y + y] = 5
		for x in range(sizex):
			blockingGrid[loc.x + x][loc.y] = 5
			blockingGrid[loc.x + x][loc.y + sizey] = 5

		var pokes := [false, false, false, false]
		for i in range(pokes.size()):
			pokes[i] = randf() > 0.6
		if pokes.count(true) == 0:
			pokes[randi() % 4] = true
		for hside in range(2):
			if pokes[hside]:
				blockingGrid[loc.x + sizex * hside][loc.y + 1 + (randi() % (sizey - 1))] = -1
		for vside in range(2):
			if pokes[vside + 2]:
				blockingGrid[loc.x + 1 + (randi() % (sizex - 1))][loc.y + sizey * vside] = -1

	var grass_probability := _grid_with_value(0.4)
	_probability_tile_fill_grid(groundGrid, 2, grass_probability)
	_cell_dynamics_grid(groundGrid, 3, 4, 2, 2)
	_remove_with_grid(groundGrid, 2, water_mask)

	_render_grid_to_layer(baseGrid, tilesBase)
	_render_grid_to_layer(blockingGrid, tilesBlocking)
	_render_grid_to_layer(groundGrid, tilesGround)
	_rebuild_water_frontier()

func _ready():
	tilesBase = get_node(tiles_base_path) as TileMapLayer
	tilesGround = get_node(tiles_ground_path) as TileMapLayer
	tilesBlocking = get_node(tiles_blocking_path) as TileMapLayer
	if map_tileset == null:
		push_error("MapGenerator requires a Godot 4 TileSet resource.")
		return
	_build_autotile_variants()
	tilesBase.tile_set = map_tileset
	tilesGround.tile_set = map_tileset
	tilesBlocking.tile_set = map_tileset
	var tile_size := tilesBase.tile_set.tile_size.x
	tilesBase.position = Vector2(-mapHalfSize, -mapHalfSize) * tile_size
	tilesGround.position = Vector2(-mapHalfSize, -mapHalfSize) * tile_size
	tilesBlocking.position = Vector2(-mapHalfSize, -mapHalfSize) * tile_size
	_generate_new_map(3, 4, 2)

	mapUpdateTick = Timer.new()
	mapUpdateTick.autostart = true
	mapUpdateTick.wait_time = 0.2
	mapUpdateTick.connect("timeout", Callable(self, "_map_update_tick"))
	add_child(mapUpdateTick)

func get_spawn_positions_near_water() -> Array:
	# Enemies crawl out of the shoreline
	var res := []
	var tile_size := tilesBase.tile_set.tile_size.x
	for c in cellsNextToWaterList:
		if blockingGrid[c.x][c.y] == -1:
			res.append(Vector2(c) * tile_size + tilesBase.position)
	return res

func getWaterCells() -> Array:
	return get_spawn_positions_near_water()

func is_water_at_global_position(pos: Vector2) -> bool:
	var tile_size := tilesGround.tile_set.tile_size.x
	var cell := Vector2i(floor((pos.x - tilesGround.global_position.x) / tile_size), floor((pos.y - tilesGround.global_position.y) / tile_size))
	if cell.x < 0 or cell.y < 0 or cell.x >= mapSize or cell.y >= mapSize:
		return false
	return groundGrid[cell.x][cell.y] == 0

func _map_update_tick() -> void:
	if cellsNextToWaterList.is_empty():
		return
	var kk := cellsNextToWaterList[randi() % cellsNextToWaterList.size()]
	groundGrid[kk.x][kk.y] = 0
	blockingGrid[kk.x][kk.y] = -1
	tilesBlocking.erase_cell(kk)
	_remove_water_frontier_cell(kk)

	for offset in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		var neighbour: Vector2i = kk + offset
		# Outside the map reads as -1, and is skipped by _add_water_frontier_cell
		if _get_grid_cell(groundGrid, neighbour.x, neighbour.y) != 0:
			_add_water_frontier_cell(neighbour)

	# Only the look of the surrounding tiles changes, not what they are
	for x in range(kk.x - 1, kk.x + 2):
		for y in range(kk.y - 1, kk.y + 2):
			_render_cell(groundGrid, tilesGround, x, y)

func create_new_map(min_range, max_range, iterations) -> void:
	_generate_new_map(min_range, max_range, iterations)
