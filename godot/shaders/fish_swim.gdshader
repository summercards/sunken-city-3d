shader_type spatial;
// 家园海底鱼群专用材质：单条鱼 × MultiMesh 批量，GPU 摆尾。
//
// 与骨骼动画同源：Blender 侧 `build_fish.py` 把脊椎参数 s 写进 UV.x，
// 三套动画与这里用的是同一条解析曲线 lateral(s,t) = amp * s^env * sin(2π(cycles*t/T - k*s))。
// 运行时鱼群不逐条跑骨骼，所以这里必须用同一组 profile 常量，改一处要同时改两边。
//
// render_mode 取值与既有水下实体一致（uw_surface.gdshaderinc）：实体不写 ALPHA、
// 使用真实光源、阴影与统一屏幕水雾，避免被水面 shader 当「水下空白」抹掉。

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
// 仅由金色观赏鱼群启用；独立可捕鱼沿用原材质。
uniform bool gold_scales = false;

// 顶点色 g 通道的分区值（与 build_fish.py 的 ZONE_* 一致）。
const float ZONE_FIN = 0.5;
const float ZONE_EYE = 1.0;

// v_world / v_normal_w / v_color / v_view_depth 由 uw_common 声明，这里只补自己的。
varying float v_spine;
varying float scale_tint;
varying float sunlight;
varying float flank;
varying vec3 v_local;

void vertex() {
	v_color = COLOR;
	v_spine = UV.x;
	v_local = VERTEX;

	// 每条鱼自己的时钟：INSTANCE_CUSTOM.x = 相位 0..1，y = 游速倍率。
	float phase = INSTANCE_CUSTOM.x;
	scale_tint = phase;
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

	// Chromatophores on the back, pale countershading below, cool silver on the flanks.
	float depth = max(water_level - v_world.y, 0.0);
	float shallow = 1.0 - smoothstep(5.,72.,depth);
	float skin = (1.0 - is_fin) * (1.0 - is_eye);
	float silver = smoothstep(.24,.60,min(body_color.b,body_color.g));
	flank = skin * (1.0 - abs(n_w.y)) * (.48 + .52*silver);
	vec3 variation = mix(vec3(.65,.82,.96),vec3(.92,.97,1.0),scale_tint);
	base *= mix(vec3(1.),variation,silver*skin);
	base *= mix(1.,.67,skin*dorsal*dorsal);
	// 浅水直射下，金色鳞面少反射蓝光，减弱冲白的环境反射。鱼鳍、眼和深水不变。
	float gold = gold_scales ? skin * smoothstep(0., .65, shallow) : 0.;
	base *= mix(vec3(1.), vec3(.72, .468, .072), gold);
	ALBEDO = base * mix(.96,.47,shallow);
	AO = 1.0 - .36*shallow;
	ROUGHNESS = mix(.52,.31,flank);
	SPECULAR = mix(.29,.56,flank) * mix(1., .4, gold);
	// Project wave groups from the waterline along the same refracted axis as the city.
	vec2 lateral = normalize(sun_direction).xz / max(1.001,surface_ior);
	float up = sqrt(max(.01,1.0 - dot(lateral,lateral)));
	vec2 p = (v_world.xz + lateral*depth/up)*1.68;
	float t = uw_time();
	p += .71*vec2(sin(p.y*1.12-t*.50),cos(p.x*.77+t*.44));
	float a = cos(dot(p,vec2(1.,.39))+t*.32);
	float b = cos(dot(p,vec2(-.44,1.25))-t*.27);
	float swell = sin(p.x*.22 + .12*t + .63*b) + .78*sin(p.y*.29 - p.x*.12 - .17*t + .36*a);
	sunlight = mix(1.,.55 + .92*smoothstep(-.93,1.30,swell),shallow);
}

void light() {
	// Direct sun and the diver's real spotlight both vanish when switched off.
	float cosine = max(dot(NORMAL,LIGHT),0.);
	vec3 irradiance = LIGHT_COLOR * ATTENUATION * cosine / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		irradiance *= sunlight;
	}
	DIFFUSE_LIGHT += irradiance;
	// A short, angular flash as a fish turns. No rim light in the shade.
	vec3 halfway = normalize(LIGHT + VIEW);
	float exponent = mix(23.,96.,flank);
	float highlight = pow(max(0.,dot(NORMAL,halfway)),exponent);
	SPECULAR_LIGHT += irradiance * highlight * (.008 + .010*flank) * (exponent + 2.);
}
