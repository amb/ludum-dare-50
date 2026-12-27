extends "res://weapons/MissileWeapon.gd"
# Fires straight at the nearest enemy. More projectiles fan out from there.

func _fire() -> bool:
	var targets := _find_targets()
	if targets.is_empty():
		return false
	var aim := global_position.direction_to(targets[0].global_position)
	for i in missileCount:
		var angle: float = (i - (missileCount - 1) / 2.0) * weapon.fan_angle
		_shoot(targets[0], aim.rotated(deg_to_rad(angle)))
	return true
