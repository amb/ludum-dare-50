class_name EnemySpawn
extends Resource

@export var type: EnemyType
## How common it is compared to the others
@export var weight := 1.0
## Minutes survived before it starts to show up
@export var from_minute := 0.0
## How many come at once at the start of the run
@export var swarm_start := 1
## This many more at once for every minute survived
@export var swarm_growth := 0.0
## Most that can come at once
@export var max_swarm := 6

func get_count(minutes: float) -> int:
	return mini(swarm_start + int(int(minutes) * swarm_growth), max_swarm)
