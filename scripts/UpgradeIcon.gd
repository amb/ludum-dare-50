extends Control
# An icon with its rank inside the top edge and its bonus inside the bottom edge

# Screen pixels per art pixel, the same as the camera zoom
const PIXEL_SIZE = 2

var icon: Texture2D
# Like 2/4
var rank := "":
	set(value):
		rank = value
		queue_redraw()
var bonus := "":
	set(value):
		bonus = value
		queue_redraw()

func _get_minimum_size() -> Vector2:
	return icon.get_size() * PIXEL_SIZE if icon else Vector2.ZERO

func _draw():
	var bounds := icon.get_size()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * PIXEL_SIZE)
	draw_texture(icon, Vector2.ZERO)
	_draw_centered(rank, PixelText.HEIGHT + 1.0)
	_draw_centered(bonus, bounds.y - 1.0)

func _draw_centered(text: String, bottom: float) -> void:
	var left := floorf((icon.get_size().x - PixelText.get_width(text)) / 2.0)
	PixelText.draw(self, text, Vector2(left, bottom), Color.WHITE)
