shader_type spatial;
render_mode diffuse_toon, specular_schlick_ggx;
instance uniform vec4 motion = vec4(0.0);
void vertex() {
	float limb = floor(UV.y * 8.0);
	float walk = motion.y;
	if (limb > 0.5 && limb < 2.5) {
		float phase = motion.x + (limb > 1.5 ? 3.14159 : 0.0);
		float tip = smoothstep(0.25, 0.59, abs(VERTEX.x));
		VERTEX.x += 0.081 * sin(phase) * walk * tip;
		VERTEX.y += 0.089 * max(0.0,cos(phase)) * walk * tip;
	} else if (limb > 2.5) {
		float probe = sin(motion.z * 4.0 + (limb > 3.5 ? 2.6 : 0.0));
		float reach = smoothstep(0.18, 0.42, VERTEX.z);
		VERTEX.y += (probe*0.052 + motion.w*0.1) * reach;
		VERTEX.x -= sign(VERTEX.x) * reach * (probe + 1.0) * 0.03;
	} else {
		VERTEX.y += 0.013 * sin(motion.z * 2.7) + 0.014 * walk * abs(sin(motion.x));
	}
}
void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * vec3(0.38,0.23,0.12);
	ROUGHNESS = 0.37;
}
