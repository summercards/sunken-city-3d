// Linear light: retain contrast between roots and tips. Vary the wash from
// blue spruce to sea green using the existing patch or instance variation.
vec3 coastal_foliage(vec3 pigment, float variation, float amount) {
	float lightness = dot(pigment, vec3(0.2126, 0.7152, 0.0722));
	vec3 teal = mix(vec3(0.52, 0.86, 1.03), vec3(0.61, 0.94, 0.72), variation);
	return mix(pigment, lightness * teal, amount);
}
