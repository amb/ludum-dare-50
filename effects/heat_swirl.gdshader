shader_type canvas_item;
// Hot air: each particle twists the ground behind it, in whole pixels of the art.
// It is below the characters, so that they and their health bars stay easy to see.
// The particle's alpha is how strong the twist is.
// Needs a BackBufferCopy right below it, HeatCopy in the overworld.
render_mode unshaded;

uniform sampler2D screen : hint_screen_texture, filter_nearest;
// Screen pixels per art pixel, the same as the camera zoom
uniform float zoom = 2.0;
// How far the middle turns, in radians
uniform float twist = 1.3;
// How far the air shakes from side to side, in art pixels
uniform float shimmer = 1.0;

varying flat float strength;
varying flat float spin;

void vertex() {
	strength = COLOR.a;
	// Every other one turns the other way
	spin = INSTANCE_ID % 2 == 0 ? 1.0 : -1.0;
}

void fragment() {
	// The middle of this art pixel
	vec2 pixel = floor(FRAGCOORD.xy / zoom);
	vec2 to_middle = (pixel + 0.5) * zoom - FRAGCOORD.xy;
	vec2 per_pixel = vec2(dFdx(UV.x), dFdy(UV.y));
	vec2 from_center = UV + to_middle * per_pixel - 0.5;

	float edge = max(1.0 - 4.0 * dot(from_center, from_center), 0.0);
	float power = strength * edge;
	vec2 offset = from_center / (per_pixel * zoom);
	float angle = twist * power * spin;
	vec2 turned = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * offset;
	vec2 move = turned - offset;
	move.x += sin(TIME * 12.0 + pixel.y * 0.9) * shimmer * power;
	move = round(move);
	// Leaves the particles below visible where this one does nothing
	if (move == vec2(0.0)) discard;
	COLOR = vec4(texture(screen, SCREEN_UV + move * zoom * SCREEN_PIXEL_SIZE).rgb, 1.0);
}
