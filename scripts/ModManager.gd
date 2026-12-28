extends Node2D

@export var mod_resources: Array[Resource] = [
	preload("res://mods/area.tres"),
	preload("res://mods/damage.tres"),
	preload("res://mods/cast.tres"),
	preload("res://mods/speed.tres"),
	preload("res://mods/pickup.tres"),
	preload("res://mods/health.tres"),
	preload("res://mods/projectiles.tres"),
	preload("res://mods/range.tres"),
	preload("res://mods/experience.tres"),
	preload("res://mods/knockback.tres"),
]

var mods: Dictionary = {}
var hasProjectileWeapon := false
var hasRangedWeapon := false

func _ready():
	mods.clear()
	for mod_resource in mod_resources:
		var mod = mod_resource.runtime_copy()
		mods[mod.id] = mod

func _get_mods_keys_with_levelups() -> Array:
	var res := []
	for k in mods.keys():
		if mods[k].needs_projectile_weapon and not hasProjectileWeapon:
			continue
		if mods[k].needs_ranged_weapon and not hasRangedWeapon:
			continue
		if mods[k].can_level_up():
			res.append(k)
	return res

func getRandomPowerupName():
	return mods.keys()[randi() % mods.size()]

func getPowerupNames():
	var res := {}
	for k in _get_mods_keys_with_levelups():
		res[k] = tr(mods[k].description)
	return res
	
func getActivatedMods():
	var res := []
	for k in mods.keys():
		if mods[k].level > 0:
			res.append([k, mods[k]])
	return res
			
func getActiveModsDict():
	var res := {}
	for k in mods.keys():
		if mods[k].level > 0:
			res[k] = mods[k]
	return res
	
func raise_max_level(mod_name: String, amount: int) -> void:
	mods[mod_name].max_level += amount

func powerupMod(mod_name):
	mods[mod_name].powerup()
