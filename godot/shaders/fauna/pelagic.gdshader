shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back, depth_draw_opaque;
#include "res://shaders/uw_common.gdshaderinc"

uniform float rage = 0.0;
void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal_w = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_color = COLOR;
	v_view_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	// No emissive fill. Both flank highlights and the warning pattern need real light.
	float shallow = 1.0 - smoothstep(5., 72., max(water_level - v_world.y, 0.0));
	float warning = smoothstep(0.18, 0.84, UV.x) * (0.76 + 0.24 * sin(uw_time() * 7.5 + UV.y * 4.0));
	vec3 pigment = mix(v_color.rgb, vec3(1.0, 0.094, 0.028), rage * warning);
	ALBEDO = pigment * mix(0.92, 0.55, shallow);
	AO = 1.0 - 0.36 * shallow;
	ROUGHNESS = 0.43;
	SPECULAR = 0.36;
}
