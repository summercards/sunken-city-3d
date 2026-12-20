shader_type spatial;
// 海面观赏鱼群专用材质：海底鱼网格（sea_fish.fbx）+ 高饱和三色 + GPU 摆尾。
//
// 与 fish_swim.gdshader 的区别：不走水下 uw_common（屏幕水雾 / 潜水灯 / 焦散），
// 因为海面观赏鱼由海面水着色器折射与吸收，再叠一层水下雾会把颜色洗成灰黑。
// 与 fish_catch.gdshader 的区别：逐实例相位（INSTANCE_CUSTOM.x）让每条鱼摆尾错开。
// 必须不透明并 depth_draw_opaque：水面 shader 读屏幕深度，透明物体会被当成水下空白抹掉。
//
// 2026-12-18：去掉自发光。之前是 unshaded，鱼永远以固定亮色输出（等同自发光），
// 夜晚水面全暗时仍像一排发亮的光点。现在走真实场景光照（diffuse_toon），
// 白天靠太阳/环境光读出鲜艳体色，夜里随环境一起暗下去，不再自发光。

render_mode diffuse_toon, specular_disabled, cull_disabled, depth_draw_opaque;

uniform vec3 body_color : source_color = vec3(1.0, 0.35, 0.12);
uniform vec3 alt_body_color : source_color = vec3(0.70, 0.24, 1.0);
uniform vec3 belly_color : source_color = vec3(1.0, 0.94, 0.75);
uniform vec3 fin_color : source_color = vec3(1.0, 0.82, 0.10);
uniform vec3 back_color : source_color = vec3(0.85, 0.20, 0.08);
uniform vec3 stripe_color : source_color = vec3(0.12, 0.55, 1.0);
uniform float stripe_amount : hint_range(0.0, 1.0) = 0.35;
uniform float stripe_frequency : hint_range(0.0, 12.0) = 2.5;
uniform vec3 eye_color : source_color = vec3(0.05, 0.06, 0.08);

uniform float wag_amp : hint_range(0.0, 0.3) = 0.085;
uniform float wag_period = 1.0;
uniform float wag_wavenumber : hint_range(0.0, 3.0) = 0.85;
uniform float wag_envelope_power = 1.8;
uniform float surface_gain : hint_range(0.5, 3.0) = 1.30;

const float ZONE_FIN = 0.5;
const float ZONE_EYE = 1.0;

varying float v_spine;
varying float v_zone;
varying float v_ao;
varying float v_phase;
varying float v_alt;
varying vec3 v_local;

void vertex() {
	float spine = UV.x;
	v_spine = spine;
	v_zone = COLOR.g;
	v_ao = COLOR.r;
	v_phase = INSTANCE_CUSTOM.x;
	v_alt = INSTANCE_CUSTOM.z;
	v_local = VERTEX;

	float envelope = pow(max(spine, 0.0), wag_envelope_power);
	float t = TIME / max(wag_period, 0.05) + v_phase * 6.2831853;
	float wave = sin(6.2831853 * (2.0 * t - wag_wavenumber * spine));
	float lateral = wag_amp * envelope * wave;
	float shorten = 0.5 * lateral * lateral;
	float head_counter = -0.18 * wag_amp * envelope * wave;

	VERTEX.x += lateral + head_counter;
	VERTEX.z += shorten;
}

void fragment() {
	float around = abs(UV.y - 0.5) * 2.0;
	float dorsal = smoothstep(0.30, 0.02, around);
	float belly = smoothstep(0.52, 0.86, around);
	vec3 main_col = mix(body_color, alt_body_color, step(0.5, v_alt));
	vec3 back_tint = main_col * 0.72;
	vec3 base = mix(main_col, back_tint, dorsal);
	base = mix(base, belly_color, belly);

	float stripe = smoothstep(0.35, 0.65, sin(v_spine * 6.2831853 * stripe_frequency));
	base = mix(base, stripe_color, stripe * stripe_amount * (1.0 - belly));

	float is_fin = step(ZONE_FIN - 0.25, v_zone) * (1.0 - step(ZONE_EYE - 0.25, v_zone));
	float is_eye = step(ZONE_EYE - 0.25, v_zone);
	base = mix(base, fin_color, is_fin);
	float ray = 0.86 + 0.14 * sin(v_local.y * 70.0);
	base *= mix(1.0, ray, is_fin);
	base = mix(base, eye_color, is_eye);

	base *= mix(0.72, 1.0, v_ao);

	// 只作为受光反照率：不写 EMISSION，也不使用 unshaded，昼夜亮度交给场景光照。
	ALBEDO = base * surface_gain;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
