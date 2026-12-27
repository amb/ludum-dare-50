extends "res://scripts/SimpleSpawner.gd"
# Spawns enemies just outside the view, and removes the ones left far behind.

## Seconds between enemies at the start. Halves every two minutes.
@export var start_interval := 2.0
@export var shortest_interval := 0.25
@export var max_enemies := 40
@export var more_enemies_per_minute := 20

# In tiles from the player. The view reaches 16 x 10 tiles.
const VIEW = Vector2i(18, 12)
const FARTHEST = Vector2i(23, 17)
const REMOVE_DISTANCE = 30 * 16.0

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
	if alive >= max_enemies + int(more_enemies_per_minute * secs / 60.0):
		return

	var center: Vector2i = mapSource.global_to_cell(tracking.global_position)
	for attempt in 20:
		var offset := Vector2i(randi_range(-FARTHEST.x, FARTHEST.x), randi_range(-FARTHEST.y, FARTHEST.y))
		if absi(offset.x) <= VIEW.x and absi(offset.y) <= VIEW.y:
			continue
		if mapSource.is_open_cell(center + offset):
			var enemy = spawnItem.instantiate()
			enemy.position = Vector2(center + offset) * 16.0 + Vector2(8, 8)
			get_parent().add_child(enemy)
			enemy.setAIDifficulty(int(secs / 60))
			enemy.setTarget(tracking)
			return
