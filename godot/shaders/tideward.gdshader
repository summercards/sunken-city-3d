shader_type spatial;
// 保留原调色板与 PBR；只在受日照的表面加投影焦散，不把水体染色写入材质。
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/sunroom_underwater_color.gdshaderinc"
uniform sampler2D palette : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D enamel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_palette = true;
uniform bool vertex_color = false;
uniform vec4 base_color : source_color = vec4(1.0);
uniform float roughness_value = 0.7;
uniform float metallic_value = 0.0;
uniform float caustic_gain : hint_range(0.0, 2.0) = .64;
uniform float elapsed = 0.0;
uniform float saturation_gain : hint_range(0.0, 2.0) = 1.0;
varying vec3 world_position;
varying vec3 world_normal;
varying vec4 mesh_color;
uniform float observer_beam = 1.0;
varying vec3 sun_filter;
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
 if(vertex_color) { original*=mix(vec3(1.),mesh_color.rgb,concrete?.27:(pane?.42:.86)); }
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
 // Back-project to the same waterline and refracted sun as the shafts.
 vec3 toward_sun = region_refracted_sun();
 vec2 p = region_sun_footprint(world_position, toward_sun) * 1.68;
 vec2 warp = vec2(sin(p.y * 1.12 - elapsed * 0.50), cos(p.x * 0.77 + elapsed * 0.44));
 p += warp * 0.71;
 float a = cos(dot(p, vec2(1.0, 0.39)) + elapsed * 0.32);
 float b = cos(dot(p, vec2(-0.44, 1.25)) - elapsed * 0.27);
 float c = cos(dot(p, vec2(0.56, 1.64)) + elapsed * 0.17);
 float ridge = abs(a + b + c * 0.65 - 0.38);
 float pixel_span = length(dFdx(p)) + length(dFdy(p));
 float detail = 1.0 - smoothstep(0.20, 0.85, pixel_span);
 float ink = 1.0 - smoothstep(0.058, 0.32, ridge);
 // Wave groups cast broad, moving pools over the finer caustic lines.
 float swell = sin(p.x * .22 + .12 * elapsed + .63*b)
             + .78 * sin(p.y * .29 - p.x*.12 - .17 * elapsed + .36*a);
 float pool = smoothstep(-.93, 1.30, swell);
 float column = depth / toward_sun.y;
 float shallow = 1.0 - smoothstep(44., 72., depth);
 float transmission = exp(-column*.023) * shallow;
 float ambient_cut = (1.0 - smoothstep(5.,72.,depth)) * sun_strength * smoothstep(.01,.2,sun_direction.y);
 AO = 1.0 - .58 * ambient_cut;
 float base = mix(.82, .33, smoothstep(5.,120.,depth));
 float focus = .29 + 1.27*pool + caustic_gain*ink*detail;
 // Warm shallow crests gradually lose red through the water column.
 vec3 spectrum = mix(vec3(.63,.93,1.12),vec3(1.12,1.,.88),transmission);
 sun_filter = (vec3(base) + spectrum*4.4*focus*transmission) / max(observer_beam,.01);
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
