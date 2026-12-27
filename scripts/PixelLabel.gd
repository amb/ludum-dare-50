extends Control
# One line of text in the pixel font, in the middle of the control's height

# Screen pixels per art pixel, the same as the camera zoom
const PIXEL_SIZE = 2

@export var text := "":
	set(value):
		text = value
		queue_redraw()
@export var align_right := false

func _draw():
	var area := (size / PIXEL_SIZE).floor()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * PIXEL_SIZE)
	var left := area.x - PixelText.get_width(text) if align_right else 0.0
	PixelText.draw(self, text, Vector2(left, floorf((area.y + PixelText.HEIGHT) / 2.0)), Color.WHITE)
