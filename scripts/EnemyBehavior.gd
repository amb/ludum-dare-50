class_name EnemyBehavior
extends Resource
# Adjusts the way an enemy wants to go. Finding the player and the way there is
# done in Enemy.gd. The resource is shared by all enemies of the type, so
# anything that belongs to one enemy has to be kept in the enemy.

## Seconds between adjustments
@export var interval := 0.15

# Takes and returns a direction with a length of 1
func steer(_enemy: RigidBody2D, direction: Vector2) -> Vector2:
	return direction
