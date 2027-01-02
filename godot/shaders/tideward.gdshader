shader_type spatial;
// 保留原调色板与 PBR；只在受日照的表面加投影焦散，不把水体染色写入材质。
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/uw_direct_sun.gdshaderinc"
uniform sampler2D palette : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D enamel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_palette = true;
uniform bool vertex_color = false;
uniform vec4 base_color : source_color = vec4(1.0);
uniform float roughness_value = 0.7;
uniform float metallic_value = 0.0;
uniform float saturation_gain : hint_range(0.0, 2.0) = 1.0;
varying vec3 world_position;
varying vec3 world_normal;
varying vec4 mesh_color;
void vertex() {
 world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 mesh_color=COLOR;
}
void fragment() {
 vec3 original=base_color.rgb;
 if(has_palette) { original*=texture(palette,UV).rgb; }
 int tile=int(floor(UV.x*8.0))+8*(7-int(floor(UV.y*8.0)));
 bool pane=tile>=24 && tile<=29;
 bool trim=tile>=57 && tile<=59;
 bool concrete=tile==22 || tile==30 || tile==31 || tile>=60;
 // Large wall panels span many small projections. Limit interpolated corner occlusion.
 if(vertex_color) { original*=mix(vec3(1.),mesh_color.rgb,concrete?.18:(pane?.22:.30)); }
 float depth=max(0.0,water_level-world_position.y);
 float luminance=dot(original,vec3(0.2126,0.7152,0.0722));
 vec3 saturated=mix(vec3(luminance),original,saturation_gain);
 NORMAL_MAP = texture(enamel_normal, UV).rgb;
 // Enamel tiles are inset by 13 pixels, so tile ID remains stable at mip transitions.
 NORMAL_MAP_DEPTH=pane?.08:(concrete?.26:.53);
 float face=clamp(dot(normalize(NORMAL),VIEW),0.,1.);
 vec3 stone=saturated;
 if(pane){
    // A restrained, view-dependent sky reflection on frosted old glass.
    float fresnel=pow(1.-face,3.);
    stone=mix(stone,vec3(.23,.326,.415),.33+.19*fresnel);
 } else if(concrete){
    float silt=smoothstep(.68,.98,world_normal.y)*smoothstep(85.,120.,depth);
    stone=mix(stone,vec3(.43,.47,.48)*(.58+.42*luminance),silt*.24);
 } else if(trim){
    stone=mix(vec3(luminance),stone,.83);
 } else {
    float wet=smoothstep(65.,120.,depth)*smoothstep(.6,.98,world_normal.y);
    stone=mix(stone,vec3(.4,.46,.48)*(.41+.59*luminance),.13*wet);
 }
 ALBEDO=stone;
 ROUGHNESS=pane?.35:(trim?.78:roughness_value);
 METALLIC=metallic_value;
 SPECULAR=0.5;
 vec4 direct = uw_direct_sun(world_position, depth);
 sun_filter = direct.rgb;
 AO = direct.a;
}

// Only the shadowed direct light term carries the ripple. Keep the lamp independent.
void light() {
 float nl = max(dot(NORMAL, LIGHT), 0.);
 vec3 energy = LIGHT_COLOR * ATTENUATION / PI;
 if (LIGHT_IS_DIRECTIONAL) {
    energy *= sun_filter;
 }
 DIFFUSE_LIGHT += energy * nl;
 vec3 halfway = normalize(LIGHT + VIEW);
 float exponent = mix(90., 7., ROUGHNESS);
 float spec = pow(max(dot(NORMAL, halfway),0.), exponent);
 SPECULAR_LIGHT += energy * (.015 * (exponent+2.) * spec * nl);
}
