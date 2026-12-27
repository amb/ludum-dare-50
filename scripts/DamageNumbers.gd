extends Node2D
# Shows the damage enemies take as numbers that float up. One node draws all of
# them. Enemies find it by its group, levels without it don't show numbers.

# Based on Minecraft.ttf, with a one pixel black outline
const TEXTURE = preload("res://assets/numbers.png")
const CHARACTERS = "0123456789+-"
# Without the outline
const WIDTHS = [4, 3, 4, 4, 5, 4, 4, 4, 4, 4, 5, 3]
const CELL = Vector2(7, 8)

## The outline stays black
@export var color := Color.WHITE
## Seconds a number is shown
@export var duration := 0.6
## In pixels
@export var rise := 12.0
@export var max_numbers := 150

# Each is [text, position, age], oldest first
var numbers := []

func _ready():
	add_to_group("damage_numbers")

func show_damage(amount: float, pos: Vector2) -> void:
	var text := str(roundi(amount))
	var width := 1
	for character in text:
		width += WIDTHS[CHARACTERS.find(character)] + 1
	# A bit to the side, so numbers from quick hits don't cover each other
	pos.x += randi_range(-4, 4) - width / 2.0
	numbers.append([text, pos, 0.0])
	if numbers.size() > max_numbers:
		numbers.pop_front()

func _process(delta):
	if numbers.is_empty():
		return
	for number in numbers:
		number[2] += delta
	while not numbers.is_empty() and numbers[0][2] >= duration:
		numbers.pop_front()
	queue_redraw()

func _draw():
	for number in numbers:
		# Fast at first, slowing down. Whole pixels only.
		var progress: float = number[2] / duration
		var up := rise * (1.0 - (1.0 - progress) * (1.0 - progress))
		var pos: Vector2 = (number[1] - Vector2(0, up + CELL.y)).round()
		for character in number[0]:
			var index := CHARACTERS.find(character)
			var size := Vector2(WIDTHS[index] + 2, CELL.y)
			draw_texture_rect_region(TEXTURE, Rect2(pos, size), Rect2(Vector2(index * CELL.x, 0), size), color)
			# The outlines of neighbors overlap
			pos.x += WIDTHS[index] + 1
