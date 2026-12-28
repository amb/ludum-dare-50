extends Node2D
# How the overworld looks: ground that doesn't repeat, light, clouds, wind and the
# way things move on the pixel grid. Nothing here changes how the game plays.
#
# Light is Godot's own: the scenes in lights/, and Darkness for how dark it is without
# them. Walls stop it with the occluders in map_tileset.tres.
#
# TODO: Shadows that fit the light, for everything in the same way: trees, rocks,
# enemies and the player too, and from the sun by day. Until then those only have the
# round ones under them (Shadows.gd and the shadow tiles).

enum Lighting {DAY, DUSK, NIGHT}

const DARKNESS = {
	Lighting.DUSK: Color(0.58, 0.56, 0.78),
	Lighting.NIGHT: Color(0.30, 0.35, 0.61),
}
# Godot shows at most 15 lights on one node, so the ground is split into this many
const GROUND_PARTS = Vector2i(4, 3)
const ROOM_LIGHT = preload("res://lights/room.tscn")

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
@onready var groundParts: Array[ColorRect] = [groundPass]
@onready var darkness: CanvasModulate = $Darkness
@onready var roomLights: Node2D = $RoomLights

var mapSource: Node
var player: Node2D
var camera: Camera2D
# Where the player's sprites belong when the player is on a whole pixel
var playerParts := {}
# Middles of the rooms, in pixels
var rooms: Array[Vector2] = []
var clock := 0.0

func _ready():
	# After everything has moved
	process_priority = 100
	mapSource = get_node(map_source_path)
	player = get_node(player_path)
	camera = get_node(camera_path)
	for part in ["Hero", "Shadow", "PlayerHPbar"]:
		var node := player.get_node(part)
		playerParts[node] = node.position
	for i in GROUND_PARTS.x * GROUND_PARTS.y - 1:
		groundParts.append(groundPass.duplicate())
		add_child(groundParts[-1])
	# This moves the camera from now on, see _put_player_on_grid
	player.get_node("CameraLock").update_position = false
	mapSource.world_generated.connect(_read_world)
	_read_world()
	_apply_settings()

func _apply_settings() -> void:
	if not is_node_ready():
		return
	var dark := lighting != Lighting.DAY
	darkness.visible = dark
	darkness.color = DARKNESS.get(lighting, Color.WHITE)
	# WorldLight.gd looks for this group
	if dark:
		darkness.add_to_group("darkness")
	elif darkness.is_in_group("darkness"):
		darkness.remove_from_group("darkness")
	get_tree().call_group("world_light", "set_visible", dark)
	$Clouds.visible = clouds and not dark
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

	rooms.clear()
	for light in roomLights.get_children():
		light.free()
	for town in mapSource.rooms:
		for room: Rect2i in mapSource.rooms[town]:
			rooms.append((Vector2(room.position) + Vector2(room.size) / 2.0) * mapSource.TILE)
			roomLights.add_child(ROOM_LIGHT.instantiate())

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
	_place_ground()
	_place_room_lights()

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

func _place_ground() -> void:
	var view := get_viewport_rect().size / camera.zoom
	var part := ((view + Vector2(16, 16)) / Vector2(GROUND_PARTS)).ceil()
	var corner := (camera.global_position - part * Vector2(GROUND_PARTS) / 2.0).floor()
	for i in groundParts.size():
		groundParts[i].size = part
		groundParts[i].global_position = corner + part * Vector2(i % GROUND_PARTS.x, i / GROUND_PARTS.x)
	groundPass.material.set_shader_parameter("zoom", camera.zoom.x)

# The world repeats, so each light goes to the closest copy of its room
func _place_room_lights() -> void:
	for i in rooms.size():
		var away := camera.global_position - rooms[i]
		roomLights.get_child(i).position = rooms[i] + (away / mapSource.WORLD_PIXELS).round() * mapSource.WORLD_PIXELS
