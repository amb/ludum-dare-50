shader_type canvas_item;
// Light and cloud shadows on top of the whole world, below the HUD. Also puts
// everything on the same pixel grid, sprites between pixels too.
// Light is added up in linear color. This converts by itself and not with the
// hdr_2d setting, because that does nothing in the web version's renderer.

#include "res://shaders/pixel_noise.gdshaderinc"

const int MAX_LIGHTS = 48; // the same as in WorldVisuals.gd
const float TILE = 16.0;
const float WORLD_SIZE = 256.0;
const float FRONT = 11.0; // height of the stone front of walls, with its corners
const float STEPS = 4.0;
// Where many lights meet, no color channel gets brighter than this
const float BRIGHTEST = 2.0;
const vec3 CLOUD_SHADOW = vec3(0.45, 0.51, 0.75);

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform sampler2D world : filter_nearest, repeat_enable; // see ground.gdshader
uniform float zoom = 2.0;
uniform bool clouds = false;
// The light there is everywhere. This and the colors of lights are linear.
uniform vec3 ambient = vec3(1.0);
uniform vec3 lights[MAX_LIGHTS]; // x, y, radius
uniform vec3 colors[MAX_LIGHTS];
uniform int light_count = 0;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, vec3(lessThan(c, vec3(0.04045))));
}

vec3 to_srgb(vec3 c) {
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, vec3(lessThan(c, vec3(0.0031308))));
}

vec4 get_cell(vec2 cell) {
	return texture(world, (cell + 0.5) / WORLD_SIZE);
}

bool is_wall(vec2 cell) {
	return get_cell(cell).r > 0.5;
}

// Light goes into walls but doesn't come out on the other side. This goes from tile
// to tile along the line and looks for a place where it leaves a wall.
bool is_blocked(vec2 from, vec2 to) {
	vec2 cell = floor(from / TILE);
	vec2 away = abs(floor(to / TILE) - cell);
	vec2 way = to - from;
	vec2 direction = sign(way);
	// How far along the line the next edges are, and how far apart edges are
	vec2 size = max(abs(way), vec2(0.001));
	vec2 next = abs((cell + max(direction, 0.0)) * TILE - from) / size;
	// A straight line never gets to the edges beside it
	next += (1.0 - abs(direction)) * 1000000.0;
	vec2 between = TILE / size;
	bool in_wall = false;
	for (int i = 0; i < int(away.x + away.y); i++) {
		if (next.x < next.y) {
			cell.x += direction.x;
			next.x += between.x;
		} else {
			cell.y += direction.y;
			next.y += between.y;
		}
		bool now_in_wall = is_wall(cell);
		if (in_wall && !now_in_wall) return true;
		in_wall = now_in_wall;
	}
	return false;
}

void fragment() {
	vec2 p = floor(world_pos);
	vec3 c = texture(screen, SCREEN_UV + (p + 0.5 / zoom - world_pos) * zoom * SCREEN_PIXEL_SIZE).rgb;

	vec2 cell = floor(p / TILE);
	vec4 here = get_cell(cell);
	bool wall = here.r > 0.5;
	bool indoors = !wall && here.b > 0.25 && here.b < 0.75;

	vec3 light = ambient;
	if (clouds && !indoors) {
		vec2 q = p + floor(TIME * vec2(14.0, 6.0));
		float cloud = noise(q / 95.0) * 0.7 + noise(q / 34.0 + 7.0) * 0.3;
		if (cloud + (bayer(p) - 0.5) * 0.07 > 0.56) light *= CLOUD_SHADOW;
	}

	// The front of a wall faces down, so light from above doesn't reach it
	float bottom = (cell.y + 1.0) * TILE;
	bool front = wall && p.y >= bottom - FRONT && !is_wall(cell + vec2(0.0, 1.0));
	for (int i = 0; i < light_count; i++) {
		if (front && lights[i].y < bottom) continue;
		vec2 away = (p - lights[i].xy) * vec2(1.0, 1.15);
		float strength = 1.0 - length(away) / lights[i].z;
		if (strength > 0.0 && !is_blocked(lights[i].xy, p)) {
			float level = min(floor(min(strength * 1.5, 1.0) * STEPS + bayer(p)), STEPS) / STEPS;
			// Squared, so that the steps look even
			light += colors[i] * level * level;
		}
	}
	light *= min(1.0, BRIGHTEST / max(light.r, max(light.g, light.b)));
	COLOR = vec4(to_srgb(min(to_linear(c) * light, vec3(1.0))), 1.0);
}
