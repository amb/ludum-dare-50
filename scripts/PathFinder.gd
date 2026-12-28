extends Node2D


var drawTimer

var djkPath : Array

@export var djkSide: int

var djkWidth : int
var tileWidth : int
var tileWidthf : float

@export var djkTilesPaths = [] # (Array, NodePath)
var djkTiles
var target
#export(NodePath) var target
#export(int) var collisionLayer

var builder_thread : Thread
var builder_mutex : Mutex

var tickTimer : Timer

var target_position : Vector2
# The tile in the top left corner of the grid
var gridOrigin : Vector2i

var blocker_tiles
var blockingCells: Array[bool]

# NOTE: If target speed over more than 1 cell per 0.1 seconds
#       may cause issues by pathfinding going back to history locations
#       causing jerky movement

# NOTE: does not support tilemap tiles with unequal width and height

func _ready():
	# Use the layer index from the Godot GUI
#	assert (collisionLayer >= 1)
#	collisionLayer -= 1
	
	djkTiles = []
	for dt in djkTilesPaths.size():
		djkTiles.append(get_node(djkTilesPaths[dt]))
	
	
	tileWidth = djkTiles[0].tile_set.tile_size.x
	tileWidthf = float(tileWidth)
	
	djkWidth = djkSide * 2 + 1
	
	target = get_parent()
	target_position = target.global_position

	# Init necessary arrays
	djkPath = Array()
	blockingCells = []
	for i in range(djkWidth*djkWidth):
		djkPath.append(0)
		blockingCells.append(false)
		
	# Get all tile sources with collision shapes, use those to block path
	blocker_tiles = {}
	var tset: TileSet = djkTiles[0].tile_set
	for i in tset.get_source_count():
		var source_id = tset.get_source_id(i)
		if _source_has_collision(tset, tset.get_source(source_id)):
			blocker_tiles[source_id] = true
			
	if false:
		# Builder thread start
		builder_thread = Thread.new()
		builder_mutex = Mutex.new()
		builder_thread.start(Callable(self, "_grid_update_thread").bind([]))
	else:
		# Mostly for debugging (can't debug a thread)
		tickTimer = Timer.new()
		tickTimer.autostart = true
		tickTimer.wait_time = 0.2
		tickTimer.connect("timeout", Callable(self, "_grid_update_tick"))
		add_child(tickTimer)
	
func _source_has_collision(tset: TileSet, source: TileSetAtlasSource) -> bool:
	for t in source.get_tiles_count():
		var data = source.get_tile_data(source.get_tile_id(t), 0)
		for layer in tset.get_physics_layers_count():
			if data.get_collision_polygons_count(layer) > 0:
				return true
	return false

# --- Going around obstacles, in whole tiles ---

const PATH_LOOKAHEAD = 8
# World and Obstacle
const SOLID_LAYERS = 4 | 128

func _grid_cell(loc: Vector2) -> Vector2i:
	return Vector2i(((loc - djkTiles[0].global_position) / tileWidthf).floor()) - gridOrigin

func _cell_center(cell: Vector2i) -> Vector2:
	return djkTiles[0].global_position + (Vector2(cell + gridOrigin) + Vector2(0.5, 0.5)) * tileWidthf

func _in_grid(cell: Vector2i) -> bool:
	return cell.x >= 1 and cell.x < djkWidth-1 and cell.y >= 1 and cell.y < djkWidth-1

func _is_blocked(cell: Vector2i) -> bool:
	# The target can stand on the free part of a blocked tile
	if not _in_grid(cell) or cell == Vector2i(djkSide, djkSide):
		return false
	return blockingCells[cell.x + cell.y * djkWidth]

func _cell_value(cell: Vector2i) -> int:
	return djkPath[cell.x + cell.y * djkWidth] if _in_grid(cell) else 0

# Colliders are smaller than their tiles, so enemies can be on a blocked tile.
# They continue from the closest tile that has a path and isn't behind a trunk.
func _path_start(loc: Vector2) -> Vector2i:
	var cell := _grid_cell(loc)
	if _cell_value(cell) > 0:
		return cell
	var best := cell
	var best_distance := INF
	for x in range(-1, 2):
		for y in range(-1, 2):
			var near := cell + Vector2i(x, y)
			var distance := loc.distance_squared_to(_cell_center(near))
			if _cell_value(near) == 0 or distance >= best_distance:
				continue
			# Too narrow to squeeze through diagonally
			if x != 0 and y != 0 and _is_blocked(cell + Vector2i(x, 0)) and _is_blocked(cell + Vector2i(0, y)):
				continue
			var ray := PhysicsRayQueryParameters2D.create(loc, _cell_center(near), SOLID_LAYERS)
			if get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
				best = near
				best_distance = distance
	return best

func is_way_clear(from: Vector2, to: Vector2) -> bool:
	var steps := int(ceil(from.distance_to(to) / (tileWidthf / 4.0)))
	for i in range(steps + 1):
		if _is_blocked(_grid_cell(from.lerp(to, float(i) / maxi(steps, 1)))):
			return false
	return true

# Direction to the farthest tile on the path that can be walked straight to.
# Zero when there is no path.
func find_way_around(loc: Vector2) -> Vector2:
	var cell := _path_start(loc)
	var value := _cell_value(cell)
	if value == 0:
		return Vector2.ZERO
	var goal := _cell_center(cell)
	for i in PATH_LOOKAHEAD:
		var next := cell
		for x in range(-1, 2):
			for y in range(-1, 2):
				var near := cell + Vector2i(x, y)
				if _cell_value(near) <= value:
					continue
				# No cutting corners
				if _is_blocked(cell + Vector2i(x, 0)) or _is_blocked(cell + Vector2i(0, y)):
					continue
				next = near
				value = _cell_value(near)
		if next == cell:
			break
		cell = next
		var center := target.global_position as Vector2 if cell == Vector2i(djkSide, djkSide) else _cell_center(cell)
		if not is_way_clear(loc, center):
			break
		goal = center
	return loc.direction_to(goal)

func get_grid_value(loc: Vector2) -> int:
	var value := _cell_value(_path_start(loc))
	return value if value > 0 else -9999

# Shortest way from every tile that has one, however winding
func _grid_fill():
	var queue := PackedInt32Array([djkSide + djkSide * djkWidth])
	var next := 0
	while next < queue.size():
		var pos := queue[next]
		next += 1
		var value: int = djkPath[pos] - 1
		if value <= 0:
			return
		for step in [-1, 1, -djkWidth, djkWidth]:
			var near: int = pos + step
			if djkPath[near] != 0 or blockingCells[near]:
				continue
			# The outermost tiles are not part of the grid
			var x := near % djkWidth
			if x == 0 or x == djkWidth - 1 or near < djkWidth or near >= djkWidth * (djkWidth - 1):
				continue
			djkPath[near] = value
			queue.append(near)

func _grid_update_tick():
	_grid_update_inner({})
		
func _grid_update_thread(userdata):
	while true:
		builder_mutex.lock()
		_grid_update_inner(userdata)
		builder_mutex.unlock()
		OS.delay_msec(200)
		
func _grid_update_inner(_userdata):
	# Update DJK grid for pathfinding calculations. Done on every tick, also
	# when the target stands still.
	target_position = target.global_position
	var target_tile = Vector2i(
		int(floor((target_position.x - djkTiles[0].global_position.x) / tileWidthf)),
		int(floor((target_position.y - djkTiles[0].global_position.y) / tileWidthf))
	)
	
	var tile_x = target_tile.x - djkSide
	var tile_y = target_tile.y - djkSide
	gridOrigin = Vector2i(tile_x, tile_y)
	
	# Clear previous data without reallocating arrays.
	for i in range(djkWidth*djkWidth):
		djkPath[i] = 0
		blockingCells[i] = false
		
	# Calculate blocking locations into a reusable packed bool array instead of a
	# Dictionary[Vector2, bool]. This runs every path update, so avoiding hash keys
	# and Vector2 allocation is important.
	for dt in djkTiles.size():
		for x in range(0, djkWidth):
			for y in range(0, djkWidth):
				var pos = x + y * djkWidth
				if blockingCells[pos]:
					continue
				var cell = djkTiles[dt].get_cell_source_id(Vector2i(x + tile_x, y + tile_y))
				if blocker_tiles.has(cell):
					blockingCells[pos] = true

	# ... but margin introduces troubles in starting the pathfind
	# as it eats the first step and can get player stuck on wallgrinding
	djkPath[djkSide+djkSide*djkWidth] = 99
	
	# Calculate paths, spread from known positions (non-zero)
	_grid_fill()
