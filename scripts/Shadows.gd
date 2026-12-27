extends Node2D
# Draws the shadows of everything that moves. It is in a CanvasGroup together
# with the shadows of trees and rocks. They are all solid there, and the group
# as a whole is see-through, so overlapping shadows don't get darker.

## Shadows of the children of this node are drawn, from their Shadow sprites
@export var entities_path: NodePath

var sprites: Array[Sprite2D] = []

func _ready():
	var entities := get_node(entities_path)
	for entity in entities.get_children():
		_add_entity(entity)
	entities.child_entered_tree.connect(_add_entity)

func _add_entity(entity: Node) -> void:
	var sprite := entity.get_node_or_null("Shadow") as Sprite2D
	if sprite:
		sprite.visible = false
		sprites.append(sprite)

func _process(_delta):
	queue_redraw()

func _draw():
	for i in range(sprites.size() - 1, -1, -1):
		if not is_instance_valid(sprites[i]):
			sprites.remove_at(i)
			continue
		var sprite := sprites[i]
		var rect := sprite.get_rect()
		rect.position += sprite.global_position
		var part := Rect2(Vector2(sprite.frame_coords) * rect.size, rect.size)
		draw_texture_rect_region(sprite.texture, rect, part)
