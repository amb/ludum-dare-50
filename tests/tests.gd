extends Node
# Checks that the game still behaves like the original Godot 3 version.
# Run with ./test.sh

const FAR_AWAY = Vector2(-500, -300)

var level: Node
var map: Node
var player: CharacterBody2D
var failures := 0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(5)
	level = load("res://levels/default.tscn").instantiate()
	add_child(level)
	map = level.get_node("MapGenerator")
	player = level.get_node("Node2D/Player")
	level.get_node("Node2D/SimpleSpawner").isRunning = false
	map.mapUpdateTick.stop()
	for weapon in player.weapons:
		weapon.attackTimer.stop()
		weapon.weapon.use_instant = false

	test_tiles()
	await test_movement()
	await test_water()
	await test_level_up()

	print("FAILED: %d" % failures if failures else "All tests passed")
	get_tree().quit(1 if failures else 0)

func check(ok: bool, what: String):
	print("  ok    " if ok else "  FAIL  ", what)
	if not ok:
		failures += 1

func check_near(value: float, expected: float, tolerance: float, what: String):
	check(absf(value - expected) <= tolerance, "%s: %.1f, expected %.1f" % [what, value, expected])

func frames(count: int):
	for i in count:
		await get_tree().physics_frame

func clear_map():
	map.groundGrid = map._make_grid(-1)
	map.blockingGrid = map._make_grid(-1)
	map.tilesGround.clear()
	map.tilesBlocking.clear()

func spawn_enemy(pos: Vector2) -> RigidBody2D:
	var enemy = load("res://prefabs/Enemy.tscn").instantiate()
	enemy.position = pos
	level.get_node("Node2D").add_child(enemy)
	enemy.seekTimer.stop()
	return enemy

func test_tiles():
	for i in 200:
		map._map_update_tick()
	var wrong := 0
	for layer in [[map.groundGrid, map.tilesGround], [map.blockingGrid, map.tilesBlocking]]:
		for x in map.mapSize:
			for y in map.mapSize:
				if layer[1].get_cell_source_id(Vector2i(x, y)) != layer[0][x][y]:
					wrong += 1
	check(wrong == 0, "drawn tiles match the map after flooding (%d wrong)" % wrong)

	# A 3x3 pond, a lone grass tile and a wall corner, with their Godot 3 tiles
	clear_map()
	for x in range(10, 13):
		for y in range(10, 13):
			map.groundGrid[x][y] = 0
	map.groundGrid[20][20] = 2
	for i in 3:
		map.blockingGrid[30 + i][30] = 5
		map.blockingGrid[30][30 + i] = 5
	map._render_grid_to_layer(map.groundGrid, map.tilesGround)
	map._render_grid_to_layer(map.blockingGrid, map.tilesBlocking)
	var ground: TileMapLayer = map.tilesGround
	check(ground.get_cell_atlas_coords(Vector2i(10, 10)) == Vector2i(4, 6), "pond corner tile")
	check(ground.get_cell_atlas_coords(Vector2i(11, 11)) == Vector2i(6, 3), "pond middle tile")
	check(ground.get_cell_atlas_coords(Vector2i(11, 12)) == Vector2i(5, 5), "pond bottom tile")
	check(ground.get_cell_atlas_coords(Vector2i(20, 20)) == Vector2i(12, 4), "lone grass tile is a bush")
	check(map.tilesBlocking.get_cell_atlas_coords(Vector2i(30, 30)) == Vector2i(0, 12), "wall corner tile")

func test_movement():
	clear_map()
	player.global_position = Vector2.ZERO
	var slow := spawn_enemy(FAR_AWAY)
	slow.setAIDifficulty(0)
	var fast := spawn_enemy(FAR_AWAY + Vector2(0, -50))
	fast.setAIDifficulty(9)
	for enemy in [slow, fast]:
		enemy.movementVector = Vector2.LEFT * enemy.movementForce * enemy.mass
	var hit := spawn_enemy(FAR_AWAY + Vector2(0, 50))
	var hit_start := hit.global_position
	hit.apply_central_impulse(Vector2(50, 0))
	var pushed := spawn_enemy(Vector2(60, 0))

	Input.action_press("ui_right")
	await frames(180)
	var starts := [player.global_position, slow.global_position, fast.global_position]
	await frames(60)
	Input.action_release("ui_right")
	check_near(player.global_position.distance_to(starts[0]), 60, 2, "player speed while pushing an enemy")
	check(pushed.global_position.x > player.global_position.x, "enemy gets pushed")
	check_near(slow.global_position.distance_to(starts[1]), 40, 2, "enemy speed in the first minute")
	check_near(fast.global_position.distance_to(starts[2]), 75, 2, "enemy speed at top difficulty")
	check_near(hit.global_position.distance_to(hit_start), 25, 2, "knockback distance")
	for enemy in [slow, fast, hit, pushed]:
		enemy.queue_free()

func test_water():
	clear_map()
	player.global_position = Vector2.ZERO
	for x in range(68, 74):
		for y in map.mapSize:
			map.groundGrid[x][y] = 0
	map._render_grid_to_layer(map.groundGrid, map.tilesGround)
	var enemy := spawn_enemy(Vector2(190, 8))
	enemy.movementVector = Vector2(-80, 0)
	Input.action_press("ui_right")
	await frames(90)
	var start := player.global_position
	await frames(60)
	Input.action_release("ui_right")
	check_near(player.global_position.distance_to(start), 30, 2, "player speed in water")
	check(player.stats.health < player.stats.maxHealth, "water hurts the player")
	check(is_instance_valid(enemy) and enemy.global_position.x > 160, "water blocks enemies")
	if is_instance_valid(enemy):
		var cell := Vector2i((enemy.global_position / 16).floor()) + Vector2i(64, 64)
		map.groundGrid[cell.x][cell.y] = 0
		map._render_grid_to_layer(map.groundGrid, map.tilesGround)
		await frames(10)
		check(not is_instance_valid(enemy), "rising water drowns enemies")

func test_level_up():
	var popup = level.get_node("CanvasLayer/Control/CenterContainer/LevelUpBox")
	popup.activate()
	check(get_tree().paused, "level-up pauses the game")
	check(popup.get_node("VBoxContainer").get_child_count() == 3, "level-up offers 3 choices")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape)
	await frames(5)
	check(not popup.visible and not get_tree().paused, "Esc closes the popup and the game goes on")
