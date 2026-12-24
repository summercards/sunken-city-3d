shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;

// The volume wraps around the camera. Positions are world-locked so that even a
// slow pan has parallax. Wind is integrated, never multiplied by absolute time.
uniform vec3 drift;
uniform vec2 breeze;
uniform float density = 0.0;
uniform float tempest = 0.0;
uniform float light_level = 1.0;
uniform float sea_level;
varying float strength;

vec3 scatter(float id) {
	vec3 v = fract((id + 0.781) * vec3(0.1031, 0.11369, 0.13787));
	v += dot(v, v.yzx + 19.19);
	return fract((v.xxy + v.yzz) * v.zyx);
}

void vertex() {
	vec3 seed = scatter(float(INSTANCE_ID));
	vec3 profile = scatter(float(INSTANCE_ID) + 3976.83);
	vec3 span = vec3(50.0, 46.0, 50.0);
	vec3 offset = mod(seed * span + drift - CAMERA_POSITION_WORLD + 0.5 * span, span) - 0.5 * span;
	vec3 p = (VIEW_MATRIX * vec4(offset, 0.0)).xyz;
	float distance_m = length(offset);
	float fade = smoothstep(1.3, 5.5, distance_m) * (1.0 - smoothstep(16.0, 22.9, distance_m));
	// Actual impact is clipped by the displaced sea, including the troughs.
	// The low cutoff only culls distant instances safely below the lowest wave.
	fade *= smoothstep(sea_level - 6.0, sea_level - 5.0, CAMERA_POSITION_WORLD.y + offset.y);
	vec3 v = mat3(VIEW_MATRIX) * vec3(breeze.x, -15.0 - 6.0 * tempest, breeze.y);
	vec2 axis = normalize(v.xy + vec2(0.0001, 0.0));
	vec2 side = vec2(-axis.y, axis.x);
	// Slightly longer shutter for the distant fine rain, softened at both tips.
	float streak = mix(0.012, 0.030, profile.y) * (1.0 - tempest * 0.06);
	float width = clamp(-p.z * 0.0021, 0.011, 0.052) * (0.65 + profile.z * 0.62);
	strength = fade * (0.16 + 0.41 * profile.z) * smoothstep(profile.x * 0.89, profile.x * 0.89 + 0.11, density);
	VERTEX = p + VERTEX.y * v * streak + VERTEX.x * vec3(side, 0.0) * width;
}

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float veil = (1.0 - smoothstep(0.04, 1.0, x)) * smoothstep(0.0, 0.27, UV.y) * (1.0 - smoothstep(0.53, 1.0, UV.y));
	ALBEDO = mix(vec3(0.14,0.23,0.34), vec3(0.74,0.89,0.98), light_level);
	ALPHA = strength * veil * (1.0 - 0.10 * tempest);
}
