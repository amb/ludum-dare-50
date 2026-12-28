shader_type canvas_item;
// Trees and plants from tiles_nature.png lean in the wind, a whole pixel at a time.
// Outlines and highlights are softer than in the texture, so that enemies stand
// out from them. Every pixel only changes color, nothing is blurred.

#include "res://shaders/color.gdshaderinc"

uniform bool wind = true;
uniform float softness : hint_range(0.0, 1.0) = 1.0;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// Trees are on the left side of the texture, two tiles high at most
	vec2 pixel = floor(UV / TEXTURE_PIXEL_SIZE);
	bool tree = pixel.x < 96.0;
	bool rock = !tree && pixel.y < 16.0;

	if (wind && !rock) {
		vec2 p = floor(world_pos);
		float height = tree ? (30.0 - pixel.y) / 30.0 : (16.0 - mod(pixel.y, 16.0)) / 9.0;
		float gust = sin(TIME * 2.1 - p.x * 0.016 + p.y * 0.010) * 0.75 + sin(TIME * 4.7 + floor(p.x / 24.0)) * 0.35;
		// The tiles have one empty column on both sides, so one pixel is the most that fits
		float lean = clamp(round(gust * clamp(height, 0.0, 1.0) * 1.15), -1.0, 1.0);
		// except for the small tree, which has none on the right
		if (pixel.x < 16.0) lean = min(lean, 0.0);
		pixel.x -= lean;
	}

	vec4 c = texture(TEXTURE, (pixel + 0.5) * TEXTURE_PIXEL_SIZE);
	c.rgb = to_srgb(c.rgb);
	vec3 outline = rock ? vec3(0.27, 0.27, 0.31) : (tree ? vec3(0.15, 0.23, 0.20) : vec3(0.20, 0.30, 0.18));
	vec3 middle = rock ? vec3(0.42, 0.43, 0.44) : (tree ? vec3(0.23, 0.38, 0.26) : vec3(0.30, 0.42, 0.22));
	float brightness = dot(c.rgb, vec3(0.30, 0.59, 0.11));
	if (brightness < 0.17) c.rgb = mix(c.rgb, outline, softness * 0.85);
	else if (brightness > 0.42) c.rgb = mix(c.rgb, middle, softness * (tree ? 0.45 : 0.6));
	else c.rgb = mix(c.rgb, middle, softness * 0.15);
	COLOR = vec4(to_linear(c.rgb), c.a);
}
