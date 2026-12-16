shader_type spatial;
render_mode diffuse_toon, specular_schlick_ggx;

// Soft flipper tips flex with the ankle stroke. Heel and foot pocket stay rigid.
instance uniform float flex = 0.0;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
	float blade = max(0.0, VERTEX.z - 0.22);
	VERTEX.y += flex * blade * blade * 2.3;
	NORMAL.z -= flex * blade * 4.6 * NORMAL.y;
	NORMAL = normalize(NORMAL);
}

float band(float x, float radius) {
	float aa = max(fwidth(x) * 0.5, 0.001);
	return 1.0 - smoothstep(radius - aa, radius + aa, abs(x));
}

void fragment() {
	vec3 ink = vec3(0.012, 0.065, 0.105);
	vec3 mango = vec3(1.0, 0.46, 0.035);
	vec3 foam = vec3(0.84, 1.0, 0.91);
	vec3 jade = vec3(0.015, 0.53, 0.47);
	vec3 paint;
	float chevron = local_pos.z + abs(local_pos.x) * 0.70;
	paint = mix(ink, jade, smoothstep(0.11, 0.12, chevron));
	paint = mix(paint, mango, band(chevron - 0.235, 0.028));
	paint = mix(paint, foam, band(chevron - 0.295, 0.013));
	paint = mix(paint, ink, smoothstep(0.063, 0.073, abs(local_pos.x)));
	ALBEDO = paint;
	ROUGHNESS = 0.67;
}
