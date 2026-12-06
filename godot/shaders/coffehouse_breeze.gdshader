shader_type spatial;

// Same nearest-neighbour palette and matte response as the imported part.
// Reused on selected visual meshes only; UV and physical geometry stay intact.
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
uniform vec3 offset = vec3(0.0);
uniform vec2 height_range = vec2(0.0, 1.0); // zero weight, then full weight
uniform bool roof_panel = false;

vec2 eased_weight(float value, vec2 bounds) {
	float t = clamp((value - bounds.x) / (bounds.y - bounds.x), 0.0, 1.0);
	return vec2(t * t * (3.0 - 2.0 * t), 6.0 * t * (1.0 - t) / (bounds.y - bounds.x));
}

void vertex() {
	float weight;
	vec3 slope;
	if (roof_panel) {
		// The three longitudinal tie lines and both outer edges stay sewn in place.
		float u = fract((VERTEX.x - 0.084) / 2.688);
		float span = sin(PI * u);
		vec2 back = eased_weight(VERTEX.z, vec2(-3.150, -2.75));
		vec2 front = eased_weight(VERTEX.z, vec2(-0.505, -0.105));
		float width = back.x * (1.0 - front.x);
		weight = span * span * width;
		slope = vec3(sin(TAU * u) * PI / 2.688 * width, 0.0,
			span * span * (back.y * (1.0 - front.x) - front.y * back.x));
	} else {
		vec2 profile = eased_weight(VERTEX.y, height_range);
		weight = profile.x;
		slope = vec3(0.0, profile.y, 0.0);
	}
	VERTEX += offset * weight;
	// Normal of p + offset*weight(p), so flutter keeps its lighting and shadows.
	NORMAL = normalize(NORMAL - slope * dot(offset, NORMAL) / (1.0 + dot(slope, offset)));
}

void fragment() {
	ALBEDO = texture(palette, UV).rgb;
	ROUGHNESS = 0.79;
}
