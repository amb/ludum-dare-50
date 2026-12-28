extends Node2D
# Fires homing missiles at the nearest enemies that are not behind a wall.

const RETRY_DELAY = 0.1
const WALL_MASK = 1 << 6
const SPREAD = 0.35

var weapon: Resource
var wp_zero: Resource
var attachment: Node2D
var missileCount := 1
var cooldown := 0.0

func setup(wp: Resource, attach):
	weapon = wp.runtime_copy()
	wp_zero = weapon.runtime_copy()
	attachment = attach

func applyMods(mods):
	# Only the hit area grows, never the sprite
	weapon.collision_radius = wp_zero.collision_radius * mods.area.value
	weapon.damage.low = int(wp_zero.damage.low * mods.damage.value)
	weapon.damage.add = int(wp_zero.damage.add * mods.damage.value)
	weapon.damage.knockback = wp_zero.damage.knockback * mods.knockback.value
	weapon.timer_delay = wp_zero.timer_delay / mods.cast.value
	weapon.attack_range = wp_zero.attack_range * mods.range.value
	missileCount = 1 + mods.projectiles.level

func _physics_process(delta):
	cooldown -= delta
	if cooldown <= 0.0:
		cooldown = weapon.timer_delay if _fire() else RETRY_DELAY

func _fire() -> bool:
	var targets := _find_targets()
	if targets.is_empty():
		return false
	for i in missileCount:
		# One missile per enemy. Extra missiles start at an angle from each other.
		var target: Node2D = targets[i % targets.size()]
		var extra := i / targets.size()
		var side := (extra + 1) / 2 * (1 if extra % 2 else -1)
		var direction := global_position.direction_to(target.global_position).rotated(side * SPREAD)
		_shoot(target, direction)
	return true

func _shoot(target: Node2D, direction: Vector2) -> void:
	var missile := preload("res://weapons/Missile.gd").new()
	missile.setup(weapon, target, direction)
	missile.position = global_position
	missile.start = global_position
	missile.hero = attachment
	attachment.get_parent().add_child(missile)

func _find_targets() -> Array:
	var near := []
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy is RigidBody2D and enemy.health > 0.0:
			var distance := global_position.distance_to(enemy.global_position)
			if distance <= weapon.attack_range:
				near.append([distance, enemy])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var targets := []
	var space := get_world_2d().direct_space_state
	for entry in near:
		var query := PhysicsRayQueryParameters2D.create(global_position, entry[1].global_position, WALL_MASK)
		if space.intersect_ray(query).is_empty():
			targets.append(entry[1])
			if targets.size() == missileCount:
				break
	return targets
