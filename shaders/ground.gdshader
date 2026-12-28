shader_type canvas_item;
// Draws over the finished ground tiles so that they don't repeat. The tiles still
// decide where everything is and what the edges look like. This recognizes them by
// their colors, so new ground art needs its colors added here.
// Works in the pixels of the art: p is always a whole world pixel.

#include "res://shaders/pixel_noise.gdshaderinc"
#include "res://shaders/color.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, filter_nearest;
// One pixel per tile, made by WorldVisuals.gd:
// r: 1 for walls. g: water depth. b: 1 for nature, 0.5 for floors, 0 for roads.
uniform sampler2D world : filter_nearest, repeat_enable;
uniform float zoom = 2.0;
// How much the contrast is lowered. Only changes colors, never blurs.
uniform float softness : hint_range(0.0, 1.0) = 1.0;

const float TILE = 16.0;
const float WORLD_SIZE = 256.0; // in tiles, the same as in WorldMap.gd

const vec3 INK = vec3(34.0, 32.0, 52.0) / 255.0;
const vec3 SOIL = vec3(50.0, 60.0, 57.0) / 255.0;
const vec3 OLIVE = vec3(82.0, 75.0, 36.0) / 255.0;
const vec3 LEAF = vec3(75.0, 105.0, 47.0) / 255.0;
const vec3 TEAL = vec3(55.0, 148.0, 110.0) / 255.0;
const vec3 LIME = vec3(106.0, 190.0, 48.0) / 255.0;
const vec3 YELLOW = vec3(153.0, 229.0, 80.0) / 255.0;
const vec3 RUST = vec3(143.0, 86.0, 59.0) / 255.0;
const vec3 BARK = vec3(102.0, 57.0, 49.0) / 255.0;
const vec3 PLUM = vec3(69.0, 40.0, 60.0) / 255.0;
const vec3 GREY1 = vec3(89.0, 86.0, 82.0) / 255.0;
const vec3 GREY2 = vec3(105.0, 106.0, 106.0) / 255.0;
const vec3 GREY3 = vec3(132.0, 126.0, 135.0) / 255.0;
const vec3 GREY4 = vec3(155.0, 173.0, 183.0) / 255.0;
const vec3 SEA = vec3(48.0, 96.0, 130.0) / 255.0;
const vec3 BLUE = vec3(91.0, 110.0, 225.0) / 255.0;
const vec3 NAVY = vec3(63.0, 63.0, 116.0) / 255.0;
const vec3 FOAM = vec3(203.0, 219.0, 252.0) / 255.0;

const vec2 DIRECTIONS[8] = {
	vec2(1.0, 0.0), vec2(0.7071, 0.7071), vec2(0.0, 1.0), vec2(-0.7071, 0.7071),
	vec2(-1.0, 0.0), vec2(-0.7071, -0.7071), vec2(0.0, -1.0), vec2(0.7071, -0.7071)
};

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

bool eq(vec3 a, vec3 b) {
	return distance(a, b) < 0.02;
}

bool is_water(vec3 c) {
	return eq(c, SEA) || (c.b > 0.5 && c.b > c.r + 0.18 && c.b > c.g + 0.1);
}

bool is_green(vec3 c) {
	return eq(c, LEAF) || eq(c, TEAL) || eq(c, LIME) || eq(c, YELLOW);
}

bool is_grey(vec3 c) {
	return eq(c, GREY1) || eq(c, GREY2) || eq(c, GREY3) || eq(c, GREY4);
}

bool is_ground(vec3 c) {
	return eq(c, SOIL) || eq(c, OLIVE) || eq(c, RUST) || eq(c, BARK) || is_green(c);
}

vec3 tile_color(vec2 uv) {
	return to_srgb(texture(screen, uv).rgb);
}

vec4 cell(vec2 p) {
	return texture(world, (floor(p / TILE) + 0.5) / WORLD_SIZE);
}

// Short strokes in dry and damp patches, with a few pebbles
vec3 dirt(vec2 p) {
	float dry = noise(p / 74.0) * 0.6 + noise(p / 27.0 + 40.0) * 0.4;
	float stroke = noise(vec2(p.x / 4.5 + hash(vec2(p.y, 3.0)) * 50.0, p.y));
	vec3 c = stroke > mix(0.92, 0.30, smoothstep(0.25, 0.72, dry)) ? OLIVE : SOIL;
	if (dry > 0.62 && hash(p + 17.0) > 0.985) c = RUST;
	if (dry > 0.66 && stroke < 0.16) c = BARK;
	vec2 spot = floor(p / 13.0);
	if (hash(spot + 1.0) > 0.86) {
		vec2 l = mod(p, 13.0) - floor(vec2(hash(spot + 3.0), hash(spot + 9.0)) * 9.0) - 1.0;
		if (l.y == 0.0 && l.x >= 0.0 && l.x <= 1.0) c = GREY3;
		if (l.y == 1.0 && l.x >= 0.0 && l.x <= 2.0) c = GREY1;
		if (l.y == 2.0 && l.x >= 0.0 && l.x <= 2.0) c = INK;
	}
	return mix(c, mix(SOIL, OLIVE, 0.45) * 0.95, softness * 0.5);
}

// Mostly flat, with flecks in loose clumps, so that sprites stand out
vec3 grass(vec2 p) {
	float lush = noise(p / 60.0 + 11.0) * 0.6 + noise(p / 20.0 + 70.0) * 0.4;
	float clump = noise(p / 9.0 + 33.0);
	float fleck = noise(p / vec2(2.4, 1.6) + 5.0);
	vec3 c = LEAF;
	if (fleck > mix(1.02, 0.74, smoothstep(0.45, 0.75, (lush + clump) * 0.5))) c = TEAL;
	if (fleck < mix(0.34, 0.02, smoothstep(0.28, 0.52, lush))) c = OLIVE;
	if (hash(p + 5.0) > 0.996) c = LIME;
	// Blades
	vec2 spot = floor(p / 7.0);
	if (hash(spot + 2.0) < lush * 0.30) {
		vec2 l = mod(p, 7.0) - floor(vec2(hash(spot + 21.0), hash(spot + 8.0)) * 4.0);
		if (l.x == 1.0 && l.y >= 0.0 && l.y <= 1.0) c = LIME;
		if ((l.x == 0.0 || l.x == 2.0) && l.y == 1.0) c = TEAL;
		if (l.y == 2.0 && l.x >= 0.0 && l.x <= 2.0) c = SOIL;
	}
	return mix(c, LEAF * 0.88, softness * 0.6);
}

// Uneven stones: every pixel belongs to the closest center in a shaken-up grid
vec3 cobble(vec2 p) {
	const vec2 SIZE = vec2(7.0, 6.0);
	vec2 middle = floor(p / SIZE);
	float closest = 99.0;
	float second = 99.0;
	vec2 stone = middle;
	vec2 center = p;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 other = middle + vec2(float(x), float(y));
			vec2 spot = (other + 0.2 + 0.6 * vec2(hash(other + 31.0), hash(other + 57.0))) * SIZE;
			float dist = length((p - spot) * vec2(0.9, 1.1));
			if (dist < closest) {
				second = closest;
				closest = dist;
				stone = other;
				center = spot;
			} else if (dist < second) {
				second = dist;
			}
		}
	}
	float moss = noise(p / 38.0 + 23.0) * 0.6 + noise(p / 11.0) * 0.4;
	float kind = hash(stone + 77.0);
	vec2 l = p - center;
	vec3 c = kind < 0.30 ? GREY2 : GREY3;
	if (l.x + l.y > 2.6) c = kind < 0.30 ? GREY1 : GREY2;
	if (l.x + l.y < -2.2 && kind > 0.45) c = GREY4;
	if (moss > 0.64 && hash(p + 3.0) > 0.70) c = LEAF;
	if (kind > 0.965) c = hash(p) > 0.5 ? OLIVE : SOIL; // a missing stone
	if (second - closest < 1.0) c = moss > 0.56 ? LEAF : (kind > 0.5 ? OLIVE : GREY1);
	return mix(c, mix(GREY1, GREY2, 0.45), softness * 0.62);
}

// The floor tile has two rows of bricks, the lower one half a brick to the side
vec3 brick(vec2 p) {
	float row = floor(p.y / 8.0);
	vec2 id = vec2(floor((p.x + mod(row, 2.0) * 8.0) / 16.0), row);
	float kind = hash(id + 13.0);
	vec3 c = PLUM;
	if (kind > 0.86) c = mix(PLUM, BARK, 0.35);
	if (kind < 0.18) c = mix(PLUM, INK, 0.45);
	bool crack = kind > 0.40 && kind < 0.56 && abs(noise(p / 5.0 + id * 3.0) - 0.5) < 0.05;
	if (crack || hash(p + 9.0) > 0.985) c = INK;
	return mix(c, PLUM, softness * 0.5);
}

// How deep the water is, dithered into flat steps: 0, 1 and so on
float depth_step(vec2 p) {
	vec2 q = p - TILE * 0.5;
	vec2 f = fract(q / TILE);
	float top = mix(cell(q).g, cell(q + vec2(TILE, 0.0)).g, f.x);
	float bottom = mix(cell(q + vec2(0.0, TILE)).g, cell(q + vec2(TILE)).g, f.x);
	return floor(mix(top, bottom, f.y) * 3.0 + bayer(p) * 0.6);
}

vec3 water(vec2 p, float shore) {
	bool deep = depth_step(p) >= 2.0;
	float y = p.y + round(noise(p / vec2(17.0, 40.0) + vec2(TIME * 0.22, 0.0)) * 9.0
		+ sin(p.x / 9.0 + TIME * 1.2 + noise(p / 50.0) * 6.0) * 1.3);
	float gap = noise(vec2(p.x / 21.0 + TIME * 0.15, floor(y / 8.0) * 5.3));
	float width = gap > 0.62 ? 0.0 : (gap > 0.42 ? 2.0 : 3.0);
	vec3 low = deep ? NAVY : SEA;
	vec3 high = deep ? SEA : BLUE;
	vec3 c = mod(y, 8.0) < width ? high : low;
	c = mix(c, deep ? mix(NAVY, SEA, 0.35) : mix(SEA, NAVY, 0.25), softness * 0.62);
	if (shore < 5.0) c = mix(c, BLUE, 0.2);
	// Foam: one line that stays at the shore and another that comes and goes
	float line = floor(2.5 + 1.7 * sin(TIME * 1.6 + noise(p / 22.0) * 9.0)) + 1.0;
	bool broken = noise(p / 5.0 + floor(TIME * 3.0) * 0.23) <= 0.38;
	if (shore == 1.0 || (shore == line && !broken)) c = mix(FOAM, vec3(0.35, 0.49, 0.74), softness);
	return c;
}

void fragment() {
	vec2 p = floor(world_pos);
	vec2 one = zoom * SCREEN_PIXEL_SIZE;
	// The middle of the first screen pixel in this art pixel
	vec2 uv = SCREEN_UV + (p + 0.5 / zoom - world_pos) * one;
	vec3 c = tile_color(uv);
	vec4 here = cell(p);
	bool indoors = here.b > 0.25 && here.b < 0.75;

	if (is_water(c)) {
		// Pixels to the closest land, if there can be any that close
		float shore = 9.0;
		for (int r = 1; r <= 6 && shore > 6.0 && here.g < 0.3; r++) {
			for (int a = 0; a < 8; a++) {
				vec2 offset = round(DIRECTIONS[a] * float(r));
				if (!is_water(tile_color(uv + offset * one))) {
					shore = float(r);
					break;
				}
			}
		}
		c = water(p, shore);
	} else if (indoors) {
		if (eq(c, PLUM)) c = brick(p);
		else if (is_grey(c)) c = mix(c, GREY2 * 0.85, softness * 0.6);
	} else if (eq(c, INK)) {
		bool by_house = cell(p + vec2(TILE, 0.0)).r > 0.5 || cell(p - vec2(TILE, 0.0)).r > 0.5
			|| cell(p + vec2(0.0, TILE)).r > 0.5 || cell(p - vec2(0.0, TILE)).r > 0.5;
		if (!by_house) c = mix(INK, SOIL, softness * 0.75);
	} else {
		bool road = here.b < 0.25;
		if (road && is_grey(c)) {
			c = cobble(p);
		} else if (is_ground(c)) {
			// Grass and stone have specks of the dirt's colors, so the neighbors decide
			int same = 0;
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec3 near = tile_color(uv + vec2(float(x), float(y)) * one);
					if (road ? is_grey(near) : is_green(near)) same++;
				}
			}
			if (road && same >= 3) c = cobble(p);
			else if (!road && same >= 4) c = grass(p);
			else c = dirt(p);
		}
	}

	COLOR = vec4(to_linear(c), 1.0);
}
