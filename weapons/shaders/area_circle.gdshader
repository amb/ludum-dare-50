shader_type canvas_item;
// Filled circle with pixels the size of the game's art at any scale.
// Its radius is half the sprite's width times its scale, like the hit area.

varying vec2 offset; // from the center, in world pixels
varying flat float radius;
varying flat vec4 tint;

void vertex() {
	float world_scale = length(MODEL_MATRIX[0].xy);
	radius = 0.5 / TEXTURE_PIXEL_SIZE.x * world_scale;
	// A bit of room, so that whole pixels fit at the edge
	VERTEX *= (radius + 1.0) / radius;
	offset = VERTEX * world_scale;
	tint = COLOR;
}

void fragment() {
	vec2 pixel = floor(offset) + 0.5;
	COLOR = vec4(tint.rgb, tint.a * step(length(pixel), radius));
}
