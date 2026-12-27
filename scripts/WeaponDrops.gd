extends Node
# Decides when a killed enemy drops a weapon instead of a gem.
# Only drops weapons the player does not have yet.

@export var weapons: Array[String] = ["missile", "orbs", "garlic"]
@export var base_chance := 0.01
## Added for every kill since the last weapon drop
@export var chance_increase := 0.0025

const PICKUP = preload("res://prefabs/WeaponPickup.tscn")

var killsWithoutDrop := 0
# Weapon name -> pickup lying on the ground
var onGround := {}

# Returns a pickup to add to the world, or null when this kill drops a gem
func roll(player: Node, position: Vector2) -> Node2D:
	var available := weapons.filter(func(w):
		return not player.hasWeapon(w) and not is_instance_valid(onGround.get(w)))
	if available.is_empty() or player.mapSource.is_water_at_global_position(position):
		return null
	var chance := base_chance + chance_increase * killsWithoutDrop
	killsWithoutDrop += 1
	if randf() >= chance:
		return null
	killsWithoutDrop = 0
	var pickup := PICKUP.instantiate()
	var weapon_name: String = available.pick_random()
	pickup.setup(weapon_name, player.mapSource)
	onGround[weapon_name] = pickup
	return pickup
