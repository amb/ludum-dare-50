class_name EnemyDifficulty
extends Resource

## How far, in tiles of walking distance, an enemy keeps following without seeing the player
@export var tracking := 0
## How far, in tiles, an idle enemy notices a player it can see
@export var aggro := 15
## Movement force. Top speed in px/s is half of this (force / linear damp)
@export var speed := 80.0
## How far ahead of a moving player the enemy aims
@export var predict := 0.0
## Matches EnemyState in Enemy.gd
@export_enum("Idle", "Chasing", "Tracking") var start_state := 0
