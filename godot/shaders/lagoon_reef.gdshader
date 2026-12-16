shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled, depth_draw_opaque;
#include "res://shaders/uw_common.gdshaderinc"
varying float rise;
void vertex(){
	v_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	v_normal_w=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	v_color=COLOR;
	v_view_depth=-(MODELVIEW_MATRIX*vec4(VERTEX,1.)).z;
	rise=smoothstep(-.04,1.18,VERTEX.y);
	v_color.rgb*=mix(vec3(.95,.90,1.08),vec3(1.08,1.02,.87),INSTANCE_CUSTOM.z);
}
void fragment(){
	vec3 n=normalize(v_normal_w)*(FRONT_FACING?1.:-1.);
	// Diffuse and specular response come from scene lighting. Warm pinks lose
	// chroma faster at depth. The base remains shaded by the coral canopy.
	float deep=smoothstep(5.,120.,max(0.,water_level-v_world.y));
	float y=dot(v_color.rgb,vec3(.2126,.7152,.0722));
	vec3 pigment=mix(vec3(y),v_color.rgb,mix(.78,.65,deep));
	pigment*=mix(.69,1.08,rise);
	ALBEDO=pigment;
	SPECULAR=.23;
	ROUGHNESS=.78;
	EMISSION=uw_emission(pigment,n);
}
