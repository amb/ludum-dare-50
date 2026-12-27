class_name RageBehavior
extends EnemyBehavior
# Gets angrier the longer it goes after the player, and calms down at once when
# it gives up.

## Added for every second of chasing, as a share of the normal speed
@export var speed_growth := 0.01
## Added for every second of chasing, as a share of the normal damage
@export var damage_growth := 0.01

func tick(enemy: RigidBody2D) -> void:
	if enemy.is_after_player():
		enemy.chaseTime += interval
	else:
		enemy.chaseTime = 0.0
	enemy.speedFactor = 1.0 + speed_growth * enemy.chaseTime
	enemy.damageFactor = 1.0 + damage_growth * enemy.chaseTime
