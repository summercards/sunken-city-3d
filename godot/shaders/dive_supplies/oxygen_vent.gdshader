shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled;
uniform float elapsed = 0.0;
uniform float stopped = -1.0;
uniform float started = -10.0;
varying float strength;
varying float glimmer;

void vertex() {
	float duration = 3.2 + INSTANCE_CUSTOM.y * 2.7;
	float cycle = elapsed / duration + INSTANCE_CUSTOM.x;
	float age = fract(cycle);
	float birth = elapsed - age * duration;
	float angle = age * 8.0 + INSTANCE_CUSTOM.z * TAU;
	float side = (INSTANCE_CUSTOM.z - 0.5) * 1.34;
	vec3 off = vec3(side + sin(angle) * (0.04 + age * 0.17),
		0.39 + age * (4.1 + age * 1.14),
		-side * 0.11 + cos(angle * 1.43) * (0.04 + age * 0.24));
	vec3 center = (MODELVIEW_MATRIX * vec4(off, 1.0)).xyz;
	float scale = length(MODEL_MATRIX[1].xyz);
	float rad = (0.046 + 0.10 * INSTANCE_CUSTOM.w * INSTANCE_CUSTOM.w) * (0.77 + age * 0.49);
	VERTEX = center + vec3(VERTEX.xy * scale * rad * vec2(1.0, 0.95 + 0.10 * sin(angle * 1.7)), 0.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	strength = smoothstep(0.0, 0.07, age) * (1.0 - smoothstep(0.76, 1.0, age));
	strength *= smoothstep(0.13, 0.48, -center.z) * (1.0 - smoothstep(18.0, 44.0, -center.z));
	strength *= step(started, birth);
	if (stopped >= 0.0) {
		strength *= step(birth, stopped) * (1.0 - smoothstep(0.13, 1.4, elapsed - stopped));
	}
	glimmer = 0.93 + 0.07 * sin(angle);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float width = clamp(fwidth(r) * 0.65, 0.05, 0.20);
	float band = (r - 0.78) / width;
	float arc = dot(p, vec2(-0.54, -0.83));
	float rim = exp(-band * band) * (0.34 + 0.79 * abs(arc));
	vec2 spark = p + vec2(0.29,0.46);
	vec2 pearl = p - vec2(0.48,0.33);
	float spec = exp(-dot(spark,spark) * 43.0) + 0.61 * exp(-dot(pearl,pearl) * 94.0);
	ALBEDO = mix(vec3(0.21,0.56,0.72), vec3(0.72,0.95,1.0), smoothstep(-0.53,0.43,arc)) + 0.56 * spec;
	ALPHA = strength * glimmer * min(0.96, (0.055 + rim + spec) * (1.0 - smoothstep(0.86, 1.0, r)));
}
