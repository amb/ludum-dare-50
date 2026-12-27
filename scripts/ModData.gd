class_name ModData
extends Resource

@export var id := ""
@export var description := ""
@export var multiply := 1.0
@export var increase := 0.0
@export var level := 0
@export var max_level := 1
@export var value := 1.0
## Only offered when the player has a weapon that fires projectiles
@export var needs_projectile_weapon := false
## Only offered when the player has a weapon that shoots, see uses_range in WeaponData
@export var needs_ranged_weapon := false

func runtime_copy():
	return duplicate(true)

func can_level_up() -> bool:
	return level < max_level

func powerup() -> void:
	if can_level_up():
		level += 1
		value *= multiply
		value += increase
