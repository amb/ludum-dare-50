// The project uses hdr_2d, so shaders get and return linear colors. Those that
// compare or mix the colors of the art as they are in an image editor use these.

vec3 to_srgb(vec3 c) {
	return mix(1.055 * pow(max(c, 0.0), vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
}

vec3 to_linear(vec3 c) {
	return mix(pow((max(c, 0.0) + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}
