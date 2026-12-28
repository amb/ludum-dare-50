extends CPUParticles2D
# Starts the particles from the pixels of a sprite, in their colors. The editor shows
# them from a plain circle.

## The share of the sprite's pixels that fly off
@export_range(0.0, 1.0) var share := 0.6

# Reading a texture is slow, so each one is only read once
static var images := {}

func use_sprite(sprite: Sprite2D) -> void:
	if not images.has(sprite.texture):
		images[sprite.texture] = sprite.texture.get_image()
	var image: Image = images[sprite.texture]
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for x in image.get_width():
		for y in image.get_height():
			var pixel := image.get_pixel(x, y)
			# Not the dark outline, its bits would look like holes in the light
			if pixel.a > 0.5 and pixel.v > 0.3:
				var spot := Vector2(x, y) - image.get_size() / 2.0
				points.append(Vector2(-spot.x, spot.y) if sprite.flip_h else spot)
				colors.append(pixel)
	emission_shape = EMISSION_SHAPE_POINTS
	emission_points = points
	emission_colors = colors
	amount = maxi(1, int(points.size() * share))
