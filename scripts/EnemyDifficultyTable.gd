class_name EnemyDifficultyTable
extends Resource

## One entry per minute survived. The last one is used from then on.
@export var levels: Array[EnemyDifficulty] = []

func get_level(index: int) -> EnemyDifficulty:
	return levels[clampi(index, 0, levels.size() - 1)]
