class_name FlockBehavior
extends EnemyBehavior
# Boids. The flock is the swarm the enemy was spawned with.

## How far, in pixels, others of the swarm are noticed
@export var neighbor_radius := 80.0
## Closer than this, in pixels, they move away from each other
@export var separation_distance := 22.0

@export_group("Strengths")
## Going after the player, or wherever the enemy would go without a flock
@export var pursuit := 1.0
## Keeping a distance to each other
@export var separation := 1.2
## Going in the same direction as the others
@export var alignment := 0.5
## Staying together
@export var cohesion := 0.5
## Weaving from side to side
@export var wander := 0.35

# How far ahead must be free of obstacles
const LOOK_AHEAD = 24.0

func steer(enemy: RigidBody2D, direction: Vector2) -> Vector2:
	var pos := enemy.global_position
	var away := Vector2.ZERO
	var heading := Vector2.ZERO
	var center := Vector2.ZERO
	var count := 0
	for other in enemy.swarm:
		if other == enemy or other.health <= 0.0:
			continue
		var offset: Vector2 = pos - other.global_position
		var distance := offset.length()
		if distance > neighbor_radius:
			continue
		count += 1
		heading += other.linear_velocity
		center += other.global_position
		if distance < separation_distance and distance > 0.0:
			away += offset / distance * (1.0 - distance / separation_distance)

	var result := direction * pursuit + away * separation
	if count > 0:
		result += heading.normalized() * alignment
		result += (center / count - pos) / neighbor_radius * cohesion
	# Everyone weaves in their own rhythm
	var phase := Time.get_ticks_msec() / 250.0 + enemy.get_instance_id() % 100
	result += direction.orthogonal() * sin(phase) * wander
	if result.length() < 0.01:
		return direction
	result = result.normalized()

	# The path around obstacles matters more than the flock
	var finder = enemy.pathFinder
	if is_instance_valid(finder) and not finder.is_way_clear(pos, pos + result * LOOK_AHEAD):
		return direction
	return result
