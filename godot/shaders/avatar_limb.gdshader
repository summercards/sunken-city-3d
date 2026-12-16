shader_type spatial;
render_mode specular_disabled;
// Linear masks in vertex COLOR: sleeve, leg, lower garment, neck.
uniform bool striped = false;
uniform vec4 base_color : source_color;
uniform vec4 stripe_color : source_color = vec4(0.96,0.92,0.82,1.0);
uniform vec4 skin_color : source_color;
uniform vec4 cloth_color : source_color;
uniform vec4 trouser_color : source_color;
uniform vec4 shoe_color : source_color;
uniform vec4 sole_color : source_color;
uniform float sleeve_end = 0.115;
uniform float trouser_end = 0.18;
uniform float shoe_start = 0.341;
uniform bool sneakers = true;
// UV2 is in rest metres. Clothing and trim widths use authored proportions.
uniform float body_scale = 1.0;
varying float front;
void vertex() {
	// Interpolate direction, not the wrapped angle across the last shared edge.
	front = max(sin(UV.x * TAU), 0.0);
}
void fragment() {
	float distance = UV2.x / body_scale;
	float from_ankle = UV2.y / body_scale;
	vec3 color = skin_color.rgb;
	// Subtle warm skin volume at hands and knees
	float skin_warmth = smoothstep(0.18, 0.35, distance);
	vec3 warm_skin = mix(skin_color.rgb, skin_color.rgb * vec3(1.02, 0.94, 0.90), skin_warmth * 0.45);
	color = warm_skin;
	if (COLOR.g > 0.5) {
		float cuff = 1.0 - smoothstep(trouser_end - 0.008, trouser_end + 0.004, distance);
		vec3 trouser = trouser_color.rgb;
		// Subtle woven cuff trim at trouser hem
		if (trouser_end < 0.5 && abs(distance - (trouser_end - 0.012)) < 0.007) {
			trouser = trouser * 1.12;
		}
		color = mix(color, trouser, cuff);
		// Keep the sock inside long trousers. Curve the tongue up the instep.
		float opening = shoe_start - 0.010 * front * front;
		float sock = smoothstep(opening - 0.019, opening - 0.010, distance);
		color = mix(color, vec3(0.95, 0.92, 0.84), sock * (1.0 - cuff) * 0.75);
		float shoe_mask = smoothstep(opening - 0.004, opening + 0.004, distance);
		vec3 shoe = shoe_color.rgb * (0.87 + 0.13 * smoothstep(opening, opening + 0.021, distance));
		color = mix(color, shoe, shoe_mask);
		float edge = (sneakers ? 0.019 : 0.024) - 0.005 * front * front;
		color = mix(color, sole_color.rgb, smoothstep(edge - 0.0015, edge + 0.0015, from_ankle));
	} else if (COLOR.r > 0.5) {
		float sleeve_mask = 1.0 - smoothstep(sleeve_end - 0.006, sleeve_end + 0.005, distance);
		vec3 sleeve = cloth_color.rgb;
		if (abs(distance - (sleeve_end - 0.010)) < 0.005) {
			sleeve = sleeve * 1.10;
		}
		color = mix(color, sleeve, sleeve_mask);
	} else {
		float h = UV.y;
		float phase = fract((h + 1.04) * 3.8);
		float band = smoothstep(0.74, 0.78, phase) * (1.0 - smoothstep(0.95, 0.99, phase));
		band *= 1.0 - smoothstep(0.42, 0.47, h);
		vec3 fabric = mix(base_color.rgb, stripe_color.rgb, striped ? band : 0.0);
		if (striped) { fabric *= mix(0.9, 1.0, smoothstep(-1.02, -0.58, h)); }
		color = mix(fabric, trouser_color.rgb, smoothstep(0.43, 0.57, COLOR.b));
		color = mix(color, skin_color.rgb, smoothstep(0.42, 0.58, COLOR.a));
	}
	float rim = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = color + vec3(0.035, 0.032, 0.025) * rim;
	ROUGHNESS = 0.86;
}
