class_name FlockBehavior
extends EnemyBehavior
# Boids. The flock is everyone of the same type nearby, or only the swarm the
# enemy was spawned with.

## Flock with everyone of the same type, not only with the swarm it was spawned with
@export var join_others := true
## How far, in pixels, others of the flock are noticed. Farther is slower.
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
const ENEMY_LAYER = 2
# Godot finds them in no particular order, so this has to be enough for a whole crowd
const MAX_FOUND = 256

var query := PhysicsShapeQueryParameters2D.new()
var circle := CircleShape2D.new()

func _init():
	query.shape = circle
	query.collision_mask = ENEMY_LAYER

# Godot's physics already knows who is where, so nobody has to go through all enemies
func _find_flock(enemy: RigidBody2D) -> Array:
	if not join_others:
		return enemy.swarm
	circle.radius = neighbor_radius
	query.transform = Transform2D(0.0, enemy.global_position)
	var found := enemy.get_world_2d().direct_space_state.intersect_shape(query, MAX_FOUND)
	var flock := []
	for hit in found:
		if hit.collider.type == enemy.type:
			flock.append(hit.collider)
	return flock

func steer(enemy: RigidBody2D, direction: Vector2) -> Vector2:
	var pos := enemy.global_position
	var away := Vector2.ZERO
	var heading := Vector2.ZERO
	var center := Vector2.ZERO
	var count := 0
	for other in _find_flock(enemy):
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
