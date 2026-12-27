class_name EnemyBehavior
extends Resource
# Adjusts the way an enemy wants to go, or changes the enemy over time. Finding the player and the way there is
# done in Enemy.gd. The resource is shared by all enemies of the type, so
# anything that belongs to one enemy has to be kept in the enemy.

## Seconds between ticks and adjustments
@export var interval := 0.15

# Called every interval, before steering
func tick(_enemy: RigidBody2D) -> void:
	pass

# Takes and returns a direction with a length of 1
func steer(_enemy: RigidBody2D, direction: Vector2) -> Vector2:
	return direction
