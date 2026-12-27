extends Control
# An icon with a short text inside its bottom edge

# Screen pixels per art pixel, the same as the camera zoom
const PIXEL_SIZE = 2

var icon: Texture2D
var text := "":
	set(value):
		text = value
		queue_redraw()

func _get_minimum_size() -> Vector2:
	return icon.get_size() * PIXEL_SIZE if icon else Vector2.ZERO

func _draw():
	var bounds := icon.get_size()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * PIXEL_SIZE)
	draw_texture(icon, Vector2.ZERO)
	var left := floorf((bounds.x - PixelText.get_width(text)) / 2.0)
	PixelText.draw(self, text, Vector2(left, bounds.y - 1.0), Color.WHITE)
