shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back, depth_draw_opaque;
#include "res://shaders/uw_common.gdshaderinc"

// Kind, phase, tint seed and motion gain are constant across one colony.
varying float jelly;

void vertex() {
	float phase = INSTANCE_CUSTOM.y * TAU;
	float t = uw_time();
	float kind = INSTANCE_CUSTOM.x;
	jelly = step(0.9, kind);
	if (jelly > 0.5) {
		// Bell contraction pushes the animal up; the eight arms trail the bell.
		float beat = t * (2.05 + INSTANCE_CUSTOM.w * 0.38) + phase;
		float arm = smoothstep(0.18, 1.0, -VERTEX.y);
		float pulse = sin(beat - arm * 2.0);
		VERTEX.xz *= 1.0 - pulse * 0.095;
		VERTEX.y *= 1.0 + 0.12 * pulse;
		VERTEX.y += 0.39 * sin(t * 0.63 + phase) - 0.13 * cos(beat);
		VERTEX.xz += vec2(cos(t * 0.41 + phase), sin(t * 0.57 + phase)) * 0.47;
		VERTEX.x += 0.16 * arm * sin(beat + 2.0 * VERTEX.y);
	} else if (kind < 0.5) {
		float tip = smoothstep(0.36, 2.0, VERTEX.y);
		VERTEX.x += 0.085 * tip * sin(t * 1.15 + phase - VERTEX.y);
		VERTEX.z += 0.055 * tip * cos(t + phase);
	}
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_view_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	v_normal_w = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_color = COLOR;
	v_color.rgb *= mix(vec3(0.97, 0.77, 1.12), vec3(1.1, 1.08, 0.65), INSTANCE_CUSTOM.z);
}

void fragment() {
	vec3 n = normalize(v_normal_w);
	float grey = dot(v_color.rgb,vec3(.2126,.7152,.0722));
	vec3 pigment = mix(vec3(grey),v_color.rgb,mix(.64,1.,jelly));
	float edge = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);

	ALBEDO = pigment;
	ROUGHNESS = mix(0.72, 0.33, jelly);
	SPECULAR = 0.27;
	// Only the jellyfish rim is bioluminescent.
	EMISSION = uw_emission(pigment, n)
		+ jelly * (0.24 * pigment + vec3(0.26, 0.61, 0.64) * edge * edge);
}
