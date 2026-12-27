class_name ModData
extends Resource

@export var id := ""
@export var description := ""
## 32x32, for the level-up menu
@export var icon: Texture2D
@export var multiply := 1.0
@export var increase := 0.0
@export var level := 0
@export var max_level := 1
@export var value := 1.0
## Only offered when the player has a weapon that fires projectiles
@export var needs_projectile_weapon := false
## Only offered when the player has a weapon that shoots, see uses_range in WeaponData
@export var needs_ranged_weapon := false

# The value before any upgrades
var base_value := 0.0

func runtime_copy():
	var copy = duplicate(true)
	copy.base_value = value
	return copy

# "+60%" for multipliers, "+2" for upgrades that count up from zero
func get_bonus_text() -> String:
	if base_value == 0.0:
		return "+%d" % roundi(value)
	return "+%d%%" % roundi((value / base_value - 1.0) * 100.0)

func can_level_up() -> bool:
	return level < max_level

func powerup() -> void:
	if can_level_up():
		level += 1
		value *= multiply
		value += increase
