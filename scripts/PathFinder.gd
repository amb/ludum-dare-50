extends Node2D


var drawTimer

var djkPath : Array
var djkDirection : PackedVector2Array

@export var djkSide: int

var djkWidth : int
var tileWidth : int
var tileWidthf : float

@export var djkTilesPaths = [] # (Array, NodePath)
var djkTiles
@export var debugDraw: bool
## Enemies that see the player also go around blocked tiles, like trees and
## rocks, instead of running straight at the player
@export var around_obstacles := false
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

var debugMoves
var debugOrigins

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
	djkDirection = PackedVector2Array()
	blockingCells = []
	for i in range(djkWidth*djkWidth):
		djkPath.append(0)
		djkDirection.append(Vector2.ZERO)
		blockingCells.append(false)
		
	# Get all tile sources with collision shapes, use those to block path
	blocker_tiles = {}
	var tset: TileSet = djkTiles[0].tile_set
	for i in tset.get_source_count():
		var source_id = tset.get_source_id(i)
		if _source_has_collision(tset, tset.get_source(source_id)):
			blocker_tiles[source_id] = true
			
	debugMoves = []
	debugOrigins = []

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

func get_grid_value(loc) -> int:
	if around_obstacles:
		var value := _cell_value(_path_start(loc))
		return value if value > 0 else -9999
	var tl = _global_to_tile(loc)
	if tl.x >= 1 and tl.x < djkWidth-1 and tl.y >= 1 and tl.y < djkWidth-1:
		var pos = tl.x + tl.y * djkWidth
		return djkPath[pos]
#		if pos < djkPath.size():
#			return djkPath[pos]
#		else:
#			return -9999
	else:
		return -9999
	
func find_move(loc) -> Vector2:
	# Based on DJK grid, go toward a higher value (closer to DJK target)
	var tl = _global_to_tile(loc)
	if tl.x >= 1 and tl.x < djkWidth-1 and tl.y >= 1 and tl.y < djkWidth-1:
		if debugDraw:
			debugMoves.append(tl)
			debugOrigins.append(loc)
		var pos = tl.x + tl.y * djkWidth
#		var maxmove = djkPath[pos]
#		var r = djkPath[pos+1]
#		var b = djkPath[pos+djkWidth]
#		var l = djkPath[pos-1]
#		var t = djkPath[pos-djkWidth]
#		var maxchoice = Vector2(0, 0)
#		if r > maxmove:
#			maxmove = r
#			maxchoice = Vector2(1, 0)
#		if b > maxmove:
#			maxmove = b
#			maxchoice = Vector2(0, 1)
#		if l > maxmove:
#			maxmove = l
#			maxchoice = Vector2(-1, 0)
#		if t > maxmove:
#			maxmove = t
#			maxchoice = Vector2(0, -1)
#		return maxchoice
		return djkDirection[pos]
	else:
		return Vector2(0, 0)

func _global_to_tile(loc):
	var tile_loc = ((loc - global_position) / tileWidthf).round()
	return tile_loc + Vector2(djkSide, djkSide)
		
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

func _grid_djk_step(djk_grid, blocking_cells: Array[bool]):
	var step = 1
	for x in range(1, djkWidth-1):
		for y in range(1, djkWidth-1):
			var pos = x + y * djkWidth
			if not blocking_cells[pos] and djk_grid[pos] == 0:
				djk_grid[pos] = max(max(max(djk_grid[pos], djk_grid[pos-1]), djk_grid[pos-djkWidth])-step, 0)
	
	for x in range(djkWidth-2, 0, -1):
		for y in range(djkWidth-2, 0, -1):
			var pos = x + y * djkWidth
			if not blocking_cells[pos] and djk_grid[pos] == 0:
				djk_grid[pos] = max(max(max(djk_grid[pos], djk_grid[pos+1]), djk_grid[pos+djkWidth])-step, 0)

func _grid_ray_center_step(djk_grid, blocking_cell):
	# var maxd = sqrt(width*height)
	# widht == height, so...
	var maxd = float(djkSide) * sqrt(2.0)
	var rc = 0
	var ray_blocks = []
	for i in range(36):
		ray_blocks.append(false)
	var astep = 2.0*PI/ray_blocks.size()
	while rc < maxd:
		rc += 0.5
		for a in range(ray_blocks.size()):
			if not ray_blocks[a]:
				var af = float(a) * astep
				var x = sin(af) * rc + djkSide + 0.5
				var y = cos(af) * rc + djkSide + 0.5
				var cell_value = int(maxd - rc) + 70
				var pos = int(x)+int(y)*djkWidth
				if not blocking_cell.has(Vector2(int(x), int(y))) and \
				x >= 0 and y >= 0 and \
				x < djkWidth and y < djkWidth:
					djk_grid[pos] = cell_value
				else:
					ray_blocks[a] = true
		
func _grid_make_vectors(djk_grid):
	for _tr in range(0):
		for x in range(1, djkWidth-1):
			for y in range(1, djkWidth-1):
				var pos = x + y * djkWidth
				if djk_grid[pos] == 0:
					continue
				var r = djk_grid[pos+1]
				var l = djk_grid[pos-1]
				var b = djk_grid[pos+djkWidth]
				var t = djk_grid[pos-djkWidth]
				var count = int(r>0) * 1 + int(l>0) * 1 + int(b>0) * 1 + int(t>0) * 1
				djk_grid[pos] = (djk_grid[pos] + r + l + b + t)/(count+1)
		
	var vecl = Vector2(-1.0, 0.0)
	var vecr = Vector2(1.0, 0.0)
	var vecu = Vector2(0.0, -1.0)
	var vecd = Vector2(0.0, 1.0)
		
	# Create directions
	for x in range(1, djkWidth-1):
		for y in range(1, djkWidth-1):
			var pos = x + y * djkWidth
			var dir = Vector2.ZERO
			dir = dir+(djk_grid[pos-1] - djk_grid[pos]) * vecl if (djk_grid[pos-1] > 0) else dir
			dir = dir+(djk_grid[pos+1] - djk_grid[pos]) * vecr if (djk_grid[pos+1] > 0) else dir
			dir = dir+(djk_grid[pos-djkWidth] - djk_grid[pos]) * vecu if (djk_grid[pos-djkWidth] > 0) else dir
			dir = dir+(djk_grid[pos+djkWidth] - djk_grid[pos]) * vecd if (djk_grid[pos+djkWidth] > 0) else dir
			djkDirection[pos] = dir.normalized()
		
func _grid_update_tick():
	_grid_update_inner({})
		
func _grid_update_thread(userdata):
	while true:
		builder_mutex.lock()
		_grid_update_inner(userdata)
		builder_mutex.unlock()
		OS.delay_msec(200)
		
func _grid_update_inner(_userdata):
	# Update DJK grid for pathfinding calculations. Done on every tick because the
	# rising water changes the map even when the target stands still.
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
		djkDirection[i] = Vector2.ZERO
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
	
	# Render rays from center, mark distance
#		_grid_ray_center_step(djkPath, blockingCells)
	
	# Calculate paths, spread from known positions (non-zero)
	if around_obstacles:
		_grid_fill()
	else:
		for r in range(3):
			_grid_djk_step(djkPath, blockingCells)
		
	_grid_make_vectors(djkPath)

	queue_redraw()


func _get_fmod(iv):
	# Get tile remainder based on 2D location 
	var x_off = fmod(iv.x, tileWidthf)
	if x_off < 0.0:
		x_off += tileWidthf
	var y_off = fmod(iv.y, tileWidthf)
	if y_off < 0.0:
		y_off += tileWidthf
	return Vector2(x_off, y_off)

func visible(_x, _y):
	# Simple visibility test based on smaller numbers
	# compared to what it would be without obstructing tile(s)
	# max(abs(x-y), abs(x+y)) is the function for open area 
	# (max possible values)
#	var maxnum = djkPath[djkSide+djkSide*djkWidth]
#	var tnum = djkPath[(x+djkSide)+(y+djkSide)*djkWidth]
#	return maxnum - max(abs(x-y), abs(x+y)) - 1 > tnum
	pass

func _draw_sub():
#	builder_mutex.lock()
	
	# Purely for debugging
	var gpos = self.global_position
#	var xpos = gpos.x
#	var ypos = gpos.y
	
	var v_off = _get_fmod(gpos)
	var x_off = v_off.x
	var y_off = v_off.y

#	var maxnum = djkPath[0+djkSide+(0+djkSide)*djkWidth]
	for x in range(-djkSide, djkSide+1):
		for y in range(-djkSide, djkSide+1):
			var xloc = float(x*tileWidth)
			var yloc = float(y*tileWidth)
			var center = Vector2(xloc, yloc)-v_off+Vector2(8.0,8.0)
#			var pos = x+djkSide+(y+djkSide)*djkWidth
#			var num = djkPath[pos]
			# DJK value
#			draw_string(font, Vector2(xloc+2.0, yloc+12.0)-v_off, str(num), Color.yellow)
			# DJK direction
			draw_line(center, center + djkDirection[x+djkSide+(y+djkSide)*djkWidth] * 7.0, Color.GREEN, 2.0)

	# Draw world origin
	# draw_circle(Vector2(-xpos, -ypos), 3.0, Color.yellow)
	
	# Draw grid
	if true:
		draw_circle(Vector2(tileWidthf/2, tileWidthf/2)-v_off, 5.0, Color.BLUE)
		
		for x in range(-djkSide, djkSide+2):
			var xloc = float(x*tileWidth)-x_off
			draw_line(Vector2(xloc, -tileWidth*djkSide-y_off), Vector2(xloc, tileWidth*(djkSide+1)-y_off), Color.RED)

		for y in range(-djkSide, djkSide+2):
			var yloc = float(y*tileWidth)-y_off
			draw_line(Vector2(-tileWidth*djkSide-x_off, yloc), Vector2(tileWidth*(djkSide+1)-x_off, yloc), Color.RED)

	# Draw move query origins
	if false:
		var tvec = Vector2(djkSide*tileWidth-tileWidthf/2, djkSide*tileWidth-tileWidthf/2)
		for mq in debugMoves:
			draw_circle(mq*tileWidth-tvec-v_off, 5.0, Color.YELLOW)
		for mq in debugOrigins:
			draw_circle(mq-global_position, 3.0, Color.SIENNA)
				
	debugMoves = []
	debugOrigins = []
			
func _draw():
	if debugDraw:
		_draw_sub()
