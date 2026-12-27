extends Control
# An icon with a short text inside its bottom edge

var icon: Texture2D
var text := "":
	set(value):
		text = value
		queue_redraw()

func _get_minimum_size() -> Vector2:
	return icon.get_size() if icon else Vector2.ZERO

func _draw():
	var bounds := _get_minimum_size()
	draw_texture(icon, Vector2.ZERO)
	var left := floorf((bounds.x - PixelText.get_width(text)) / 2.0)
	PixelText.draw(self, text, Vector2(left, bounds.y - 1.0), Color.WHITE)
