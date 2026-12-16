shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform bool keepsake = true;

void vertex() {
	// Billboard with depth testing. A street or wall still hides the cue.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= length(MODEL_MATRIX[0].xyz);
}

float mask_shape(float d) {
	float aa = max(0.5 * fwidth(d), 0.006);
	return 1.0 - smoothstep(-aa, aa, d);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y += 0.18;
	float disk = length(p) - 0.66;
	float tip = max(abs(p.x) - (1.08 - p.y) * 0.69, 0.37 - p.y);
	float edge = min(disk, tip);
	vec3 accent = keepsake ? vec3(1.0, 0.74, 0.18) : vec3(0.24, 1.0, 0.72);
	vec3 ink = vec3(0.008, 0.045, 0.076);
	vec3 paint = mix(ink, accent, mask_shape(edge));
	paint = mix(paint, ink, mask_shape(disk + 0.095));
	float symbol = abs(p.x) + abs(p.y) + 3.2 * abs(p.x*p.y) - 0.46;
	if (!keepsake) {
		vec2 q = vec2(abs(p.x) - 0.17, p.y + 0.105);
		float leaf = length(vec2((q.x + q.y) * 0.707, (q.x - q.y) * 0.36)) - 0.125;
		symbol = min(leaf, max(abs(p.x) - 0.054, abs(p.y - 0.15) - 0.19));
	}
	ALBEDO = mix(paint, accent, mask_shape(symbol));
	ALPHA = mask_shape(edge - 0.08);
}
