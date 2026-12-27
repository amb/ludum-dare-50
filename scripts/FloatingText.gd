extends Node2D
# Shows the damage enemies take as numbers that float up, and marks over their
# heads. One node draws all of them. Enemies find it by its group, levels
# without it don't show any.

# Based on Minecraft.ttf, with a one pixel black outline
const TEXTURE = preload("res://assets/pixel_font.png")
const CHARACTERS = "0123456789+-!?"
# Without the outline
const WIDTHS = [4, 3, 4, 4, 5, 4, 4, 4, 4, 4, 5, 3, 1, 4]
const CELL = Vector2(7, 8)

@export_group("Damage numbers")
## The outline stays black
@export var color := Color.WHITE
## Seconds a number is shown
@export var duration := 0.6
## In pixels
@export var rise := 12.0
@export var max_numbers := 150

@export_group("Marks")
@export var scent_color := Color("fbf236")
@export var sight_color := Color("ff4040")
@export var lost_color := Color("fbf236")
## Seconds a mark is shown
@export var mark_duration := 1.0

# Each is [text, position, age], oldest first
var numbers := []
# Enemy -> [text, color, age]. A new mark replaces the old one.
var marks := {}

func _ready():
	add_to_group("floating_text")

func show_damage(amount: float, pos: Vector2) -> void:
	var text := str(roundi(amount))
	# A bit to the side, so numbers from quick hits don't cover each other
	pos.x += randi_range(-4, 4) - _get_width(text) / 2.0
	numbers.append([text, pos, 0.0])
	if numbers.size() > max_numbers:
		numbers.pop_front()

func show_scent(enemy: Node2D) -> void:
	marks[enemy] = ["!", scent_color, 0.0]

func show_sight(enemy: Node2D) -> void:
	marks[enemy] = ["!", sight_color, 0.0]

func show_lost(enemy: Node2D) -> void:
	marks[enemy] = ["?", lost_color, 0.0]

func _process(delta):
	if numbers.is_empty() and marks.is_empty():
		return
	for number in numbers:
		number[2] += delta
	while not numbers.is_empty() and numbers[0][2] >= duration:
		numbers.pop_front()
	for enemy in marks.keys():
		if not is_instance_valid(enemy):
			marks.erase(enemy)
			continue
		marks[enemy][2] += delta
		if marks[enemy][2] >= mark_duration:
			marks.erase(enemy)
	queue_redraw()

func _draw():
	for enemy in marks:
		if is_instance_valid(enemy):
			var text: String = marks[enemy][0]
			_draw_text(text, enemy.get_head_position() - Vector2(_get_width(text) / 2.0, 0), marks[enemy][1])
	for number in numbers:
		# Fast at first, slowing down. Whole pixels only.
		var progress: float = number[2] / duration
		var up := rise * (1.0 - (1.0 - progress) * (1.0 - progress))
		_draw_text(number[0], number[1] - Vector2(0, up), color)

func _get_width(text: String) -> int:
	var width := 1
	for character in text:
		width += WIDTHS[CHARACTERS.find(character)] + 1
	return width

# With the bottom left corner at the position
func _draw_text(text: String, pos: Vector2, tint: Color) -> void:
	pos = (pos - Vector2(0, CELL.y)).round()
	for character in text:
		var index := CHARACTERS.find(character)
		var size := Vector2(WIDTHS[index] + 2, CELL.y)
		draw_texture_rect_region(TEXTURE, Rect2(pos, size), Rect2(Vector2(index * CELL.x, 0), size), tint)
		# The outlines of neighbors overlap
		pos.x += WIDTHS[index] + 1
