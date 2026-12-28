extends Node2D
# How the overworld looks: ground that doesn't repeat, light, clouds, wind and the
# way things move on the pixel grid. Nothing here changes how the game plays.
#
# TODO: Shadows that fit the light, for everything in the same way: walls, trees,
# rocks, enemies and the player. From the sun by day, and from the lamps, missiles
# and so on at dusk and night. Until then walls have none, and the rest only have
# the round ones under them (Shadows.gd and the shadow tiles).

enum Lighting {DAY, DUSK, NIGHT}

const MAX_LIGHTS = 48 # the same as in world_light.gdshader
# Light colors are linear and get added together, so they can go over 1
const AMBIENT = {
	Lighting.DAY: Vector3.ONE,
	Lighting.DUSK: Vector3(0.30, 0.28, 0.58),
	Lighting.NIGHT: Vector3(0.07, 0.10, 0.34),
}
const PLAYER_LIGHT = Vector3(0.95, 0.70, 0.20)
const MISSILE_LIGHT = Vector3(1.60, 0.60, 0.12)
const ROOM_LIGHT = Vector3(1.45, 0.65, 0.12)
const GEM_LIGHT = Vector3(0.25, 0.75, 1.25)
const DROP_LIGHT = Vector3(1.10, 0.80, 0.15)

# In tiles from the shore, where the water is at its deepest
const DEEPEST = 5

@export var lighting := Lighting.DUSK:
	set(value):
		lighting = value
		_apply_settings()
## Drifting shadows. Only shown by day.
@export var clouds := true:
	set(value):
		clouds = value
		_apply_settings()
@export var wind := true:
	set(value):
		wind = value
		_apply_settings()
## How many pixels enemies bob when they walk
@export var walk_bob := 2.0

@export var map_source_path: NodePath
@export var player_path: NodePath
@export var camera_path: NodePath
@export var tiles_objects_path: NodePath

@onready var groundPass: ColorRect = $Ground
@onready var lightPass: ColorRect = $Light

var mapSource: Node
var player: Node2D
var camera: Camera2D
# Where the player's sprites belong when the player is on a whole pixel
var playerParts := {}
# Middles of the rooms, in pixels
var rooms: Array[Vector2] = []
var clock := 0.0
var lights := PackedVector3Array()
var colors := PackedVector3Array()

func _ready():
	# After everything has moved
	process_priority = 100
	mapSource = get_node(map_source_path)
	player = get_node(player_path)
	camera = get_node(camera_path)
	for part in ["Hero", "Shadow", "PlayerHPbar"]:
		var node := player.get_node(part)
		playerParts[node] = node.position
	# This moves the camera from now on, see _put_player_on_grid
	player.get_node("CameraLock").update_position = false
	mapSource.world_generated.connect(_read_world)
	_read_world()
	_apply_settings()

func _apply_settings() -> void:
	if not is_node_ready():
		return
	lightPass.material.set_shader_parameter("ambient", AMBIENT[lighting])
	lightPass.material.set_shader_parameter("clouds", clouds and lighting == Lighting.DAY)
	get_node(tiles_objects_path).material.set_shader_parameter("wind", wind)

# --- The map for the shaders ---

func _read_world() -> void:
	var size: int = mapSource.WORLD_SIZE
	var depths := _get_water_depths(size)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	for x in size:
		var ground: Array = mapSource.groundGrid[x]
		var blocking: Array = mapSource.blockingGrid[x]
		for y in size:
			var i := (x + y * size) * 3
			data[i] = 255 if blocking[y] == mapSource.WALL else 0
			data[i + 1] = (depths[x + y * size] - 1) * 255 / (DEEPEST - 1) if depths[x + y * size] > 0 else 0
			match ground[y]:
				mapSource.ROAD: data[i + 2] = 0
				mapSource.FLOOR: data[i + 2] = 128
				_: data[i + 2] = 255
	var texture := ImageTexture.create_from_image(Image.create_from_data(size, size, false, Image.FORMAT_RGB8, data))
	groundPass.material.set_shader_parameter("world", texture)
	lightPass.material.set_shader_parameter("world", texture)

	rooms.clear()
	for town in mapSource.rooms:
		for room: Rect2i in mapSource.rooms[town]:
			rooms.append((Vector2(room.position) + Vector2(room.size) / 2.0) * mapSource.TILE)

# Tiles from the shore: 0 on land, 1 next to it and so on up to DEEPEST
func _get_water_depths(size: int) -> PackedByteArray:
	var depths := PackedByteArray()
	depths.resize(size * size)
	for x in size:
		var ground: Array = mapSource.groundGrid[x]
		for y in size:
			if ground[y] == mapSource.WATER:
				depths[x + y * size] = DEEPEST
	for depth in range(1, DEEPEST):
		for x in size:
			for y in size:
				var i := x + y * size
				if depths[i] != DEEPEST:
					continue
				# Only what the round before this one has set counts
				var shallower := depth - 1
				if depths[posmod(x - 1, size) + y * size] == shallower \
						or depths[posmod(x + 1, size) + y * size] == shallower \
						or depths[x + posmod(y - 1, size) * size] == shallower \
						or depths[x + posmod(y + 1, size) * size] == shallower:
					depths[i] = depth
	return depths

# --- Every frame ---

func _process(delta):
	clock += delta
	if is_instance_valid(player):
		_put_player_on_grid()
	_bob_enemies()
	_place_passes()
	_place_lights()

# The camera and the player's sprites go to whole pixels together, or else the
# player would shake while walking. The player itself stays where it is.
func _put_player_on_grid() -> void:
	var spot := player.global_position.round()
	camera.global_position = spot
	camera.force_update_scroll()
	for part in playerParts:
		part.position = playerParts[part] + spot - player.global_position

func _bob_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not enemy is RigidBody2D:
			continue
		var sprite: Sprite2D = enemy.get_node("Sprite2D")
		var bob := 0.0
		if enemy.linear_velocity.length_squared() > 36.0:
			bob = roundf(absf(sin(clock * 11.0 + enemy.get_instance_id() % 7)) * walk_bob)
		# The same place as in Enemy.gd
		sprite.position.y = 1.0 - sprite.texture.get_height() / 2.0 - bob

func _place_passes() -> void:
	var view := get_viewport_rect().size / camera.zoom
	for rect: ColorRect in [groundPass, lightPass]:
		rect.size = (view + Vector2(16, 16)).ceil()
		rect.global_position = (camera.global_position - rect.size / 2.0).floor()
		rect.material.set_shader_parameter("zoom", camera.zoom.x)

func _place_lights() -> void:
	lights.clear()
	colors.clear()
	if lighting != Lighting.DAY:
		# On the ground, where walls stop them. The most important ones first, in case
		# there are too many.
		if is_instance_valid(player):
			var flicker := roundf(sin(clock * 7.8) * 2.0)
			_add_light(player.global_position.round(), 105.0 + flicker, PLAYER_LIGHT)
		for room in rooms:
			# The closest copy of the room, the world repeats
			var away := camera.global_position - room
			_add_light(room + (away / mapSource.WORLD_PIXELS).round() * mapSource.WORLD_PIXELS, 85.0, ROOM_LIGHT)
		for drop in get_tree().get_nodes_in_group("minimap_drop"):
			_add_light(drop.global_position, 32.0, DROP_LIGHT)
		for missile in get_tree().get_nodes_in_group("missile"):
			_add_light(missile.global_position, 46.0, MISSILE_LIGHT)
		for gem in get_tree().get_nodes_in_group("gem"):
			_add_light(gem.global_position, 20.0, GEM_LIGHT)
	var count := lights.size()
	lights.resize(MAX_LIGHTS)
	colors.resize(MAX_LIGHTS)
	lightPass.material.set_shader_parameter("lights", lights)
	lightPass.material.set_shader_parameter("colors", colors)
	lightPass.material.set_shader_parameter("light_count", count)

func _add_light(spot: Vector2, radius: float, color: Vector3) -> void:
	if lights.size() == MAX_LIGHTS:
		return
	if lightPass.get_global_rect().grow(radius).has_point(spot):
		lights.append(Vector3(spot.x, spot.y, radius))
		colors.append(color)
