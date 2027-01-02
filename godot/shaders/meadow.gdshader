shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled, depth_draw_opaque;
#include "res://shaders/uw_common.gdshaderinc"
#include "res://shaders/coastal_foliage.gdshaderinc"
uniform float coastal_wash : hint_range(0.0, 1.0) = 0.0;

varying float rock;
void vertex() {
	rock=step(.9,INSTANCE_CUSTOM.x);
	vec3 root=MODEL_MATRIX[3].xyz;
	float h=max(0.0,VERTEX.y);
	float bend=h*h/(.42+h);
	float current=uw_time()*.86+dot(root.xz,vec2(.41,.29))-.76*h;
	float flutter=sin(current*1.9+INSTANCE_CUSTOM.y*TAU+VERTEX.x*4.0);
	v_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	v_world.xz+=bend*(1.-rock)*vec2(.21*sin(current)+.049*flutter,.11*cos(.78*current));
	VERTEX=(inverse(MODEL_MATRIX)*vec4(v_world,1.)).xyz;
	v_normal_w=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	v_color=COLOR;
	if (coastal_wash > 0.0 && rock < 0.5) {
		v_color.rgb = coastal_foliage(v_color.rgb, INSTANCE_CUSTOM.y, coastal_wash);
	}
	v_color.rgb*=mix(.52,1.14,smoothstep(0.,.44,h))*mix(.91,1.09,INSTANCE_CUSTOM.z);
	v_view_depth=-(MODELVIEW_MATRIX*vec4(VERTEX,1.)).z;
}
void fragment(){
	vec3 n=FRONT_FACING?v_normal_w:-v_normal_w;
	vec3 pigment=v_color.rgb;
	float rim=1.-abs(dot(normalize(NORMAL),VIEW));
	pigment=mix(vec3(dot(pigment,vec3(.2126,.7152,.0722))),pigment,mix(.87,.61,rock));
	ALBEDO=pigment;
	ROUGHNESS=.86;
	SPECULAR=.18;
	EMISSION=uw_emission(pigment,n)+pigment*(1.-rock)*.06*rim*rim*sun_strength;
}
