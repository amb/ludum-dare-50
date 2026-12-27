extends Node
# Decides when a killed enemy drops a weapon or a magnet instead of a gem.
# Only drops weapons the player does not have yet.

@export var weapons: Array[String] = ["missile", "orbs", "garlic"]
@export var base_chance := 0.01
## Added for every kill since the last weapon drop
@export var chance_increase := 0.0025

## Seconds until the next enemy killed in view drops a magnet, over and over.
## 0 for no magnets.
@export var magnet_interval := 0.0

const PICKUP = preload("res://prefabs/WeaponPickup.tscn")
const MAGNET = preload("res://prefabs/MagnetPickup.tscn")
# From the player, a bit inside the edges of the screen
const VIEW = Vector2(240, 130)

var killsWithoutDrop := 0
# Weapon name -> pickup lying on the ground
var onGround := {}
var magnetTime := 0.0
var magnetsReady := 0

func _process(delta):
	if magnet_interval <= 0.0:
		return
	magnetTime += delta
	if magnetTime >= magnet_interval:
		magnetTime -= magnet_interval
		magnetsReady += 1

# Returns a pickup to add to the world, or null when this kill drops a gem
func roll(player: Node, position: Vector2) -> Node2D:
	if magnetsReady > 0 and _is_in_view(player, position) and not player.mapSource.is_water_at_global_position(position):
		magnetsReady -= 1
		return MAGNET.instantiate()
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

func _is_in_view(player: Node, position: Vector2) -> bool:
	var away: Vector2 = (position - player.global_position).abs()
	return away.x <= VIEW.x and away.y <= VIEW.y
