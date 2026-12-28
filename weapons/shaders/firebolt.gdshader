shader_type canvas_item;
// It glows, so darkness doesn't change it
render_mode unshaded;
// Makes the tail of the flame lick from side to side, in whole pixels.
// The texture needs an empty column on both sides.

uniform float speed = 14.0;
// Where the tail starts, from the top of the texture
uniform float tail : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	float row = floor(UV.y / TEXTURE_PIXEL_SIZE.y);
	float shift = UV.y > tail ? round(sin(TIME * speed + row * 1.7)) : 0.0;
	vec2 uv = UV + vec2(shift * TEXTURE_PIXEL_SIZE.x, 0.0);
	COLOR = uv.x < 0.0 || uv.x > 1.0 ? vec4(0.0) : texture(TEXTURE, uv);
}
