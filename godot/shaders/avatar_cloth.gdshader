shader_type spatial;
render_mode specular_disabled;
uniform vec4 base_color : source_color = vec4(0.36,0.63,0.56,1.0);
uniform vec4 stripe_color : source_color = vec4(0.96,0.92,0.82,1.0);
varying float cloth_height;
uniform bool striped = false;
void vertex() {
	cloth_height = VERTEX.y;
}
void fragment() {
	float phase = fract((cloth_height + 1.04) * 3.8);
	float band = smoothstep(0.74, 0.78, phase) * (1.0 - smoothstep(0.95, 0.99, phase));
	// A plain shoulder yoke meets the sleeves above the chest stripes.
	band *= 1.0 - smoothstep(0.42, 0.47, cloth_height);
	vec3 col = mix(base_color.rgb, stripe_color.rgb, striped ? band : 0.0);
	float hem_shade = smoothstep(-1.02, -0.58, cloth_height);
	if (striped) { col *= mix(0.90, 1.0, hem_shade); }
	float rim = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = col + vec3(0.035, 0.032, 0.025) * rim;
	ROUGHNESS = 0.86;
}
