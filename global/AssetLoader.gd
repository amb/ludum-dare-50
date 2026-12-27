extends Node

var weaponList: Dictionary = {
	"firebolt": preload("res://weapons/data/firebolt.tres"),
	"garlic": preload("res://weapons/data/garlic.tres"),
	"missile": preload("res://weapons/data/missile.tres"),
	"orbs": preload("res://weapons/data/orbs.tres"),
}

var spawnItem = preload("res://weapons/WeaponGeneric.tscn")

func spawnWeapon(weapon_name, source):
	var data = weaponList[weapon_name]
	var weapon = data.behavior.new() if data.behavior else spawnItem.instantiate()
	weapon.setup(data, source)
	weapon.weapon.id = weapon_name
	return weapon
