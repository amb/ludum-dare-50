class_name EnemyType
extends Resource
# What makes one kind of enemy different from another. The
# difficulty table is made for the default values.

@export_group("Looks")
## Drawn facing right, with the feet on the bottom row
@export var texture: Texture2D:
	set(value):
		texture = value
		image = value.get_image() if value else null
## Collision radius. Over 7 may not fit through one tile wide gaps.
@export var radius := 5.0

# The texture's pixels, for effects. Getting them from the graphics card makes the game
# wait, so it is done when the type is loaded.
var image: Image

@export_group("Body")
@export var health := 12.0
## Heavier ones are knocked back less and push others out of the way. Doesn't change speed.
@export var mass := 1.0
## Multiplies the speed from the difficulty table
@export var speed := 1.0
## How quickly it gets up to speed and turns. Doesn't change top speed.
@export var agility := 2.0

## Special behavior, like flocking or rage. Goes straight where it wants when empty.
@export var behavior: EnemyBehavior

@export_group("Senses")
## Multiplies how far it notices a player it can see
@export var sight := 1.0
## Multiplies how far it can follow a player it has lost sight of
@export var smell := 1.0
## Finds the player without seeing them from this many tiles of walking distance.
## 0 never does. Works up to about 17 tiles from the player.
@export var nose := 0
## Once it has smelled or seen the player, keeps following from up to this many
## tiles of walking distance. Always stops outside the PathFinder grid.
@export var follow_range := 0
## Multiplies how far ahead of a moving player it aims
@export var prediction := 1.0

@export_group("Attack")
@export var damage := 1.0
## Seconds between attacks while touching the player
@export var attack_interval := 0.5

@export_group("Loot")
## Drops the scene's normal loot when empty
@export var loot: PackedScene
