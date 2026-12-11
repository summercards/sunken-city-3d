shader_type spatial;
// 家园海底鱼群专用材质：单条鱼 × MultiMesh 批量，GPU 摆尾。
//
// 与骨骼动画同源：Blender 侧 `build_fish.py` 把脊椎参数 s 写进 UV.x，
// 三套动画与这里用的是同一条解析曲线 lateral(s,t) = amp * s^env * sin(2π(cycles*t/T - k*s))。
// 运行时鱼群不逐条跑骨骼，所以这里必须用同一组 profile 常量，改一处要同时改两边。
//
// render_mode 取值与既有水下实体一致（uw_surface.gdshaderinc）：实体不写 ALPHA、
// 走引擎光照 + 自发光 + 统一屏幕水雾，避免被水面 shader 当「水下空白」抹掉。

render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled, depth_draw_opaque;

#include "res://shaders/uw_common.gdshaderinc"

// ---- 游动曲线（与 build_fish.py 的 SWIM_PROFILES 同名同值）----
uniform float swim_cycles = 2.0;        // 每个循环摆尾次数
uniform float swim_period = 1.0;        // 循环时长（秒）
uniform float swim_amp = 0.075;         // 尾端摆幅（米）
uniform float swim_wavenumber = 0.85;   // 沿体轴的波数
uniform float swim_envelope_power = 1.8;
uniform float bob_amp = 0.012;          // 整体上下起伏（米）
uniform float bob_cycles = 1.0;

// ---- 配色 ----
uniform vec3 body_color : source_color = vec3(1.0, 0.62, 0.16);
uniform vec3 belly_color : source_color = vec3(1.0, 0.93, 0.80);
uniform vec3 fin_color : source_color = vec3(1.0, 0.45, 0.10);
uniform vec3 stripe_color : source_color = vec3(0.18, 0.30, 0.62);
uniform float stripe_amount : hint_range(0.0, 1.0) = 0.6;
uniform float stripe_frequency : hint_range(0.0, 12.0) = 4.0;
uniform vec3 eye_color : source_color = vec3(0.05, 0.06, 0.08);
uniform float eye_rim : hint_range(0.0, 1.0) = 0.35;

// ---- 固有色保持 ----
// 水下太阳光偏青、红通道本来就少，暖色鱼（红 / 橙 / 玫红 / 黄）只靠 ALBEDO × 引擎光照
// 会被洗成暗褐 —— 12-10 实拍里深红笛鲷读成暗红褐、琥珀雀鲷读成暗橙、落日蝶鱼读成芥末黄。
//
// 逐鱼种给一份不受引擎光照影响的固有色自发光（`fish_species.gd` 的 `glow`）：
// 暖色鱼给 0.55–0.90，冷色鱼（银 / 蓝 / 绿 / 青 / 深色）给 0 —— 它们本来就读得清楚，
// 再加就会变成不受环境影响的发光体，失去体积感。
// 这是卡通口径（与「身体色往高饱和推、腹部留白」同向），不是物理写实。
//
// ⚠️ 0.30–0.45 实测不够：`tools/_probe_fish_color.gd` 量化出来主色饱和度只保住三到六成。
// 现在 0.55–0.90 保住 58%–80%，主色占鱼身 36%–75%，色相漂移 ≤ 26°。
uniform float color_preserve : hint_range(0.0, 1.0) = 0.0;

// 顶点色 g 通道的分区值（与 build_fish.py 的 ZONE_* 一致）。
const float ZONE_FIN = 0.5;
const float ZONE_EYE = 1.0;

// v_world / v_normal_w / v_color / v_view_depth 由 uw_common 声明，这里只补自己的。
varying float v_spine;
varying vec3 v_local;

void vertex() {
	v_color = COLOR;
	v_spine = UV.x;
	v_local = VERTEX;

	// 每条鱼自己的时钟：INSTANCE_CUSTOM.x = 相位 0..1，y = 游速倍率。
	float phase = INSTANCE_CUSTOM.x;
	float rate = INSTANCE_CUSTOM.y;
	float t = uw_time() * rate + phase * swim_period;

	// 1) 侧向摆尾：绕竖轴的横向位移，越靠尾部越大，头部几乎不动。
	float envelope = pow(max(v_spine, 0.0), swim_envelope_power);
	float wave = sin(6.2831853 * (swim_cycles * t / swim_period - swim_wavenumber * v_spine));
	float lateral = swim_amp * envelope * wave;
	// 摆尾会让身体略微缩短，保持体长不因位移而拉伸。
	float shorten = 0.5 * lateral * lateral;

	// 2) 整体起伏：与摆尾不同周期，鱼群看起来才不会整齐划一。
	float bob = bob_amp * sin(6.2831853 * bob_cycles * t / swim_period);

	// 3) 头部反向补偿：真鱼摆尾时头会略微反向偏，剪影更活。
	float head_counter = -0.18 * swim_amp * envelope * wave;

	VERTEX.x += lateral + head_counter;
	VERTEX.z += shorten;
	VERTEX.y += bob;

	// 法线跟着摆尾一起转，否则摆动时光照不跟着变，鱼身像一张纸在平移。
	float slope = swim_amp * envelope * 6.2831853 * swim_wavenumber
		* cos(6.2831853 * (swim_cycles * t / swim_period - swim_wavenumber * v_spine));
	NORMAL = normalize(NORMAL + vec3(slope, 0.0, 0.0) * 0.6);

	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal_w = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_view_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	vec3 n_w = uw_face_normal(FRONT_FACING);

	// 躯干：背深腹浅的渐变 + 可选横纹；鳍用更亮的鳍色；眼睛压黑并留一圈眼白。
	// 建模时 UV.y 绕体一周：0 与 1 在腹部中线，0.5 在背中线（见 build_fish.py）。
	float zone = v_color.g;
	float around = abs(UV.y - 0.5) * 2.0;
	float belly = smoothstep(0.38, 0.78, around);
	vec3 base = mix(body_color, belly_color, belly);
	float stripe = smoothstep(0.35, 0.65, sin(v_spine * 6.2831853 * stripe_frequency));
	float dorsal = 1.0 - belly;
	base = mix(base, stripe_color, stripe * stripe_amount * dorsal);

	float is_fin = step(ZONE_FIN - 0.25, zone) * (1.0 - step(ZONE_EYE - 0.25, zone));
	float is_eye = step(ZONE_EYE - 0.25, zone);
	base = mix(base, fin_color, is_fin);
	// 鳍条：沿体轴方向明暗交替，鳍面才有「鳍条」的读感。
	float ray = 0.82 + 0.18 * sin(v_local.y * 160.0);
	base *= mix(1.0, ray, is_fin);
	base = mix(base, eye_color, is_eye);

	// 顶点色 r 通道 = 建模时烘的 AO（腹暗背亮），替无阴影的批量渲染补体积。
	base *= mix(0.72, 1.0, v_color.r);

	ALBEDO = base;
	ROUGHNESS = mix(0.42, 0.58, is_fin);
	METALLIC = 0.0;
	SPECULAR = 0.5;
	// 固有色保持：只托「本来的颜色」，不做成发光体。
	// 背侧受光、腹部留白的那层明暗（v_color.r 的 AO）原样带着，所以鱼身仍然有体积。
	EMISSION = uw_emission(base, n_w) + base * color_preserve;
}
