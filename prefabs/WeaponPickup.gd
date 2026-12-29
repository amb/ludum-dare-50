extends Area2D
# A weapon lying on the ground. Walk over it to get it.

const MINIMAP_COLOR = Color("fbf236")
const MINIMAP_FROM_AFAR = true

var weaponName := ""
var age := 0.0

func setup(weapon_name: String):
	weaponName = weapon_name
	$Frame/Icon.texture = AssetLoader.weaponList[weapon_name].get_icon()

func _process(delta):
	age += delta
	$Frame.position.y = -9.0 + roundf(sin(age * 4.0))

func _on_body_entered(body):
	if body.has_method("addWeapon") and body.stats.health > 0.0:
		# Physics objects can't be added while the physics engine is reporting contacts
		body.addWeapon.call_deferred(weaponName)
		AudioManager.play(preload("res://audio/gem_pickup.sfxr"))
		queue_free()
