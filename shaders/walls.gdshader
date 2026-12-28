shader_type canvas_item;
// Less contrast in the stone of walls, so that sprites stand out. The dark tops
// stay as they are.

#include "res://shaders/color.gdshaderinc"

const vec3 STONE = vec3(89.0, 86.0, 82.0) / 255.0;

uniform float softness : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec3 c = to_srgb(COLOR.rgb);
	if (c.r > 0.3) COLOR.rgb = to_linear(mix(c, STONE, softness * 0.6));
}
