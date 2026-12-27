class_name PixelText
# Small text with a one pixel black outline, based on Minecraft.ttf

const TEXTURE = preload("res://assets/pixel_font.png")
const CHARACTERS = "0123456789+-!?%"
# Without the outline
const WIDTHS = [4, 3, 4, 4, 5, 4, 4, 4, 4, 4, 5, 3, 1, 4, 5]
const CELL = Vector2(7, 8)

static func get_width(text: String) -> int:
	var width := 1
	for character in text:
		width += WIDTHS[CHARACTERS.find(character)] + 1
	return width

# Call from _draw() of the canvas item, with the bottom left corner at the position
static func draw(canvas: CanvasItem, text: String, pos: Vector2, tint: Color) -> void:
	pos = (pos - Vector2(0, CELL.y)).round()
	for character in text:
		var index := CHARACTERS.find(character)
		var size := Vector2(WIDTHS[index] + 2, CELL.y)
		canvas.draw_texture_rect_region(TEXTURE, Rect2(pos, size), Rect2(Vector2(index * CELL.x, 0), size), tint)
		# The outlines of neighbors overlap
		pos.x += WIDTHS[index] + 1
