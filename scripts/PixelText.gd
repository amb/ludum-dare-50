class_name PixelText
# Small text with a one pixel black outline, based on Minecraft.ttf

# All printable ASCII characters in order, 16 on a row
const TEXTURE = preload("res://assets/pixel_font.png")
const COLUMNS = 16
const CELL = Vector2(9, 10)
# From the top of a capital letter to the line it stands on, with the outline.
# The two rows under it are for letters like g.
const HEIGHT = 8
# Without the outline
const WIDTHS = [
	2, 1, 3, 5, 5, 5, 5, 1, 2, 2, 3, 5, 2, 3, 1, 4,
	4, 3, 4, 4, 5, 4, 4, 4, 4, 4, 1, 2, 3, 4, 3, 4,
	7, 4, 4, 4, 4, 4, 4, 4, 4, 3, 4, 4, 4, 5, 4, 4,
	4, 4, 4, 4, 5, 4, 5, 5, 5, 5, 4, 2, 4, 2, 3, 4,
	2, 4, 4, 3, 4, 4, 3, 4, 4, 1, 3, 3, 1, 5, 4, 4,
	4, 4, 4, 4, 3, 4, 3, 5, 3, 4, 4, 3, 1, 3, 4,
]

# Characters that are not in the font become question marks
static func _get_index(character: String) -> int:
	var index := character.unicode_at(0) - 32
	return index if index >= 0 and index < WIDTHS.size() else 31

static func get_width(text: String) -> int:
	var width := 1
	for character in text:
		width += WIDTHS[_get_index(character)] + 1
	return width

# Call from _draw() of the canvas item, with the bottom left corner at the position
static func draw(canvas: CanvasItem, text: String, pos: Vector2, tint: Color) -> void:
	pos = (pos - Vector2(0, HEIGHT)).round()
	for character in text:
		var index := _get_index(character)
		var size := Vector2(WIDTHS[index] + 2, CELL.y)
		@warning_ignore("integer_division")
		var cell := Vector2(index % COLUMNS, index / COLUMNS) * CELL
		canvas.draw_texture_rect_region(TEXTURE, Rect2(pos, size), Rect2(cell, size), tint)
		# The outlines of neighbors overlap
		pos.x += WIDTHS[index] + 1
