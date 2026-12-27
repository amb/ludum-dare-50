class_name EnemySpawn
extends Resource

@export var type: EnemyType
## How common it is compared to the others
@export var weight := 1.0
## Minutes survived before it starts to show up
@export var from_minute := 0.0
## Comes in swarms: this many more at once for every minute survived. 0 always comes alone.
@export var swarm_growth := 0.0
## Most that can come at once
@export var max_swarm := 6

func get_count(minutes: float) -> int:
	return mini(1 + int(int(minutes) * swarm_growth), max_swarm)
