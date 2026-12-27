class_name EnemySpawnTable
extends Resource

@export var spawns: Array[EnemySpawn] = []

# A random one out of those that can show up by now. Null when there are none.
func pick(minutes: float) -> EnemySpawn:
	var available := spawns.filter(func(s): return minutes >= s.from_minute)
	var total := 0.0
	for spawn in available:
		total += spawn.weight
	var roll := randf() * total
	for spawn in available:
		roll -= spawn.weight
		if roll < 0.0:
			return spawn
	return null
