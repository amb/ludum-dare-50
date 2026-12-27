class_name RageBehavior
extends EnemyBehavior
# Rage: gets angrier the longer it goes after the player, and calms down at once when
# it gives up.

## Added for every second of chasing, as a share of the normal speed
@export var speed_growth := 0.01
## Added for every second of chasing, as a share of the normal damage
@export var damage_growth := 0.01
## The sprite's colors are multiplied with this at full tint
@export var tint := Color(1.0, 0.25, 0.2)
## Seconds of chasing until the full tint. Speed and damage grow past it.
@export var full_tint_time := 100.0

func tick(enemy: RigidBody2D) -> void:
	if enemy.is_after_player():
		enemy.chaseTime += interval
	else:
		enemy.chaseTime = 0.0
	enemy.speedFactor = 1.0 + speed_growth * enemy.chaseTime
	enemy.damageFactor = 1.0 + damage_growth * enemy.chaseTime
	enemy.set_tint(Color.WHITE.lerp(tint, minf(enemy.chaseTime / full_tint_time, 1.0)))
