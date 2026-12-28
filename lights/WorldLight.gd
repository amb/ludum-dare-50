extends Node2D
# A light that only shows in the dark: not by day, and not in levels without darkness.
# Most are PointLight2D. Projectiles have an additive sprite, because Godot leaves out
# lights when more than 15 shine on the same node.

func _ready():
	visible = get_tree().has_group("darkness")
