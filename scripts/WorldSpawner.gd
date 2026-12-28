extends Node2D
# Spawns enemies just outside the view, and removes the ones left far behind.

@export var spawnItem: PackedScene
@export var isRunning: bool
@export var tracking_path: NodePath
@export var map_source_path: NodePath
## Which enemies show up, how often and from when
@export var spawn_table: EnemySpawnTable
## Seconds between enemies at the start. Halves every two minutes.
@export var start_interval := 2.0
@export var shortest_interval := 0.25
@export var max_enemies := 40
@export var more_enemies_per_minute := 40
## Extra health for every minute survived, on top of the minute before: 0.44 is
## 1.44 * 1.44 * 1.44 times the type's own health after three. Only for new enemies.
@export var health_growth := 0.44

# In tiles from the player. The view reaches 16 x 10 tiles.
const VIEW = Vector2i(18, 12)
const FARTHEST = Vector2i(23, 17)
const REMOVE_DISTANCE = 30 * 16.0

var startTime
var timer: Timer
var tracking: Node2D
var mapSource: Node

func _ready():
	timer = Timer.new()
	timer.autostart = true
	timer.wait_time = 1.0
	add_child(timer)
	timer.connect("timeout", Callable(self, "_timeout"))

	tracking = get_node(tracking_path) as Node2D
	mapSource = get_node(map_source_path)
	startTime = Time.get_ticks_msec()

func _timeout():
	if not isRunning or not is_instance_valid(tracking):
		return
	var secs: float = (Time.get_ticks_msec() - startTime) / 1000.0
	timer.wait_time = maxf(start_interval / pow(2.0, secs / 120.0), shortest_interval)

	var alive := 0
	for enemy in get_parent().get_children():
		if enemy is RigidBody2D:
			if enemy.global_position.distance_to(tracking.global_position) > REMOVE_DISTANCE:
				enemy.queue_free()
			else:
				alive += 1
	var room := max_enemies + int(more_enemies_per_minute * secs / 60.0) - alive
	if room <= 0:
		return

	var center: Vector2i = mapSource.global_to_cell(tracking.global_position)
	for attempt in 20:
		var offset := Vector2i(randi_range(-FARTHEST.x, FARTHEST.x), randi_range(-FARTHEST.y, FARTHEST.y))
		if _can_spawn(center, offset):
			var spawn := spawn_table.pick(secs / 60.0) if spawn_table else null
			var count := spawn.get_count(secs / 60.0) if spawn else 1
			_spawn_group(spawn, mini(count, room), center, offset, int(secs / 60))
			return

func _can_spawn(center: Vector2i, offset: Vector2i) -> bool:
	if absi(offset.x) <= VIEW.x and absi(offset.y) <= VIEW.y:
		return false
	return mapSource.is_open_cell(center + offset)

# Swarms come from the same spot, spread over the free tiles around it
func _spawn_group(spawn: EnemySpawn, count: int, center: Vector2i, offset: Vector2i, minute: int) -> void:
	var cells: Array[Vector2i] = []
	for x in range(-2, 3):
		for y in range(-2, 3):
			if Vector2i(x, y) != Vector2i.ZERO and _can_spawn(center, offset + Vector2i(x, y)):
				cells.append(center + offset + Vector2i(x, y))
	cells.shuffle()
	cells.push_front(center + offset)
	var swarm := []
	for i in count:
		var enemy = spawnItem.instantiate()
		if spawn:
			enemy.type = spawn.type
		swarm.append(enemy)
		enemy.swarm = swarm
		enemy.position = Vector2(cells[i % cells.size()]) * 16.0 + Vector2(8, 8)
		get_parent().add_child(enemy)
		enemy.setAIDifficulty(minute)
		enemy.health *= pow(1.0 + health_growth, minute)
		enemy.setTarget(tracking)
