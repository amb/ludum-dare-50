extends Node
# Puts items in the houses of every town. Each raises the highest level of a
# random upgrade.

@export var map_source_path: NodePath
@export var mod_manager_path: NodePath
## The items are added here, next to the player
@export var entities_path: NodePath

@export_group("Per town")
@export var min_items := 1
@export var max_items := 3

@export_group("Per item")
@export var min_levels := 1
@export var max_levels := 1

const PICKUP = preload("res://prefabs/UpgradePickup.tscn")
# From the middle of the room, so the icon is centered in it
const OFFSET = Vector2(0, 16)

var mapSource: Node
var modManager: Node
var items: Array[Node] = []

func _ready():
	mapSource = get_node(map_source_path)
	modManager = get_node(mod_manager_path)
	mapSource.world_generated.connect(_place_items)
	_place_items()

func _place_items() -> void:
	for item in items:
		if is_instance_valid(item):
			item.queue_free()
	items.clear()
	for town in mapSource.towns:
		# One in a house, and different upgrades in the same town
		var rooms: Array = mapSource.rooms[town].duplicate()
		var upgrades: Array = modManager.mods.values()
		rooms.shuffle()
		upgrades.shuffle()
		for i in mini(randi_range(min_items, max_items), rooms.size()):
			var item := PICKUP.instantiate()
			item.setup(upgrades[i], randi_range(min_levels, max_levels))
			item.position = (Vector2(rooms[i].position) + Vector2(rooms[i].size) / 2.0) * mapSource.TILE + OFFSET
			get_node(entities_path).add_child(item)
			items.append(item)
