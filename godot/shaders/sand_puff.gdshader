shader_type spatial;
// 扬沙：一团贴着海床升起的沙尘。
//
// 与环境泡 / 悬浮尘同一套屏幕水雾口径（sunroom_underwater_particles），
// 区别只有三点：面片是**水平圆盘**（俯视看到的沙尘团，而不是朝相机的面片）、
// 颜色取沙色、形状是「边缘破碎的雾团」而不是泡。
//
// 透明物体不写深度，也不参与 uw_common 的实体流程，所以雾要自己衰减。

render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;

#include "res://shaders/sunroom_underwater_color.gdshaderinc"

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 tint : source_color = vec3(0.80, 0.74, 0.58);
uniform float opacity : hint_range(0.0, 1.0) = 0.34;
uniform float soft_contact_distance : hint_range(0.0, 2.0) = 0.5;
uniform float water_fade : hint_range(0.0, 1.0) = 0.85;

varying float puff_seed;
varying float puff_world_y;

float puff_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float puff_value(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(puff_hash(i), puff_hash(i + vec2(1.0, 0.0)), f.x),
		mix(puff_hash(i + vec2(0.0, 1.0)), puff_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	// COLOR.a = 生命周期进度（0 出生 → 1 散尽），COLOR.rgb 由 MultiMesh 颜色给出。
	puff_seed = INSTANCE_CUSTOM.x;
	puff_world_y = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).y;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radial = length(p);
	float life = COLOR.a;
	// 雾团：中心浓、边缘被噪声撕碎。
	float body = exp(-radial * radial * 2.6);
	float ragged = puff_value(p * 3.4 + puff_seed * 17.0) * 0.65 + puff_value(p * 7.9 - puff_seed * 9.0) * 0.35;
	float shape = body * (0.45 + 0.85 * ragged) * (1.0 - smoothstep(0.72, 1.0, radial));

	float raw_depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc.z = raw_depth * 2.0 - 1.0;
#endif
	vec4 opaque_view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float opaque_depth = -opaque_view.z / opaque_view.w;
	float soft_contact = smoothstep(0.0, soft_contact_distance, opaque_depth + VERTEX.z);
	float camera_fade = smoothstep(0.35, 1.6, -VERTEX.z);
	float far_fade = 1.0 - smoothstep(45.0, 110.0, length(VERTEX));
	float active_depth_m = region_active_depth();
	float water_fog = region_fog_amount(length(VERTEX));
	float surface_fade = 1.0 - smoothstep(water_level - 0.14, water_level - 0.02, puff_world_y);

	ALBEDO = mix(tint, uw_display_to_hdr(region_water_display(SCREEN_UV)), water_fog);
	ALPHA = shape * opacity * soft_contact * camera_fade * far_fade * (1.0 - water_fog)
		* surface_fade * water_fade * mix(1.0, 0.5, smoothstep(30.0, 120.0, active_depth_m));
}
