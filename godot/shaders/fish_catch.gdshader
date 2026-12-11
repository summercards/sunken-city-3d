shader_type spatial;
// 渔获专用材质：海底鱼模型（sea_fish.fbx）+ 物品表配色 + GPU 摆尾。
//
// 为什么不能直接用 fish_swim.gdshader：那份是**水下**鱼群用的 —— include 了
// uw_common（焦散、头灯、屏幕水雾、潜水员深度）。渔获从出水那一刻起就举在空气里，
// 再套水雾会把一条刚钓上来的鱼染成水下的青灰色，玩家看不出自己钓到了什么。
// 这里只保留鱼该有的东西：背深腹浅的渐变、鳍色、眼睛、AO。
//
// ⚠️ 必须**不透明**（不写 ALPHA + depth_draw_opaque）：水面 shader（water.gdshader）是
// blend_mix + depth_draw_never + render_priority 2，读屏幕与深度纹理做折射与逐通道吸收。
// 透明物体不写深度 → 水面读到的深度图里没有它 → 当成「水下空白」整片抹掉。
// 提竿阶段渔获有一截在水下被往水面拎，不透明才能被水面按真实深度压成水色。
//
// 摆尾曲线与 fish_silhouette.gdshader / fish_swim.gdshader / build_fish.py 同名同值：
//   lateral(s,t) = amp × s^envelope × sin(2π(rate×t − k×s))
// 脊椎参数 s 存在 UV.x（与 FBX 蒙皮权重同源），所以三处的动画口径不会分叉。
// 渔获只有一条，用普通 uniform 而不是 instance uniform —— rig 每帧直接改幅度与速率。

render_mode diffuse_toon, specular_disabled, cull_disabled, depth_draw_opaque;

// ---- 配色（由 fishing_rig.set_catch 按物品表颜色填）----
// ⚠️ 三色必须**互相分得开**，否则整条鱼读成一片纯色：2026-12-11 第一版
// `belly = lighten(0.55)` / `fin = lighten(0.18)`，而 80 种鱼的物品色亮度都在
// 140–222（都偏亮），提亮后三色几乎同值，再叠 `EMISSION = base × color_preserve`
// 直接冲顶截断 —— 目检近景里鱼轮廓正确却看不到鳍、眼睛和背腹渐变。
// 现在由 `FishingRig.catch_palette()` 统一派生（背压暗 / 腹提亮 / 鳍加饱和压暗）。
uniform vec3 body_color : source_color = vec3(0.90, 0.60, 0.30);
uniform vec3 belly_color : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 fin_color : source_color = vec3(0.95, 0.50, 0.20);
uniform vec3 eye_color : source_color = vec3(0.05, 0.06, 0.08);

uniform vec3 back_color : source_color = vec3(0.45, 0.28, 0.14);

// ---- 固有色保持 ----
// 举在手里的是「玩家这竿的收获」，颜色要一眼读得出。引擎光照会把暖色压暗一档，
// 这里托一点不受光照影响的固有色（不是发光体：AO 与背腹渐变原样带着）。
uniform float color_preserve : hint_range(0.0, 1.0) = 0.30;

// ---- 摆尾（rig 每帧按挣扎强度改）----
uniform float wag_amp = 0.075;          // 尾端摆幅（米，网格体长 1 m）
uniform float wag_rate = 2.0;           // 每秒摆尾次数
uniform float wag_wavenumber = 0.85;    // 沿体轴的波数
uniform float wag_envelope_power = 1.8;

// 顶点色 g 通道的分区值（与 build_fish.py 的 ZONE_* 一致）。
const float ZONE_FIN = 0.5;
const float ZONE_EYE = 1.0;

// Godot 4 的 COLOR 只在 vertex() 里可读，fragment 必须走 varying（与 uw_common 同一约定）。
varying float v_spine;
varying float v_zone;
varying float v_ao;
varying vec3 v_local;

void vertex() {
	float spine = UV.x;
	v_spine = spine;
	v_zone = COLOR.g;
	v_ao = COLOR.r;
	v_local = VERTEX;

	// 侧向摆尾：绕竖轴的横向位移，越靠尾部越大，头部几乎不动。
	float envelope = pow(max(spine, 0.0), wag_envelope_power);
	float wave = sin(6.2831853 * (wag_rate * TIME - wag_wavenumber * spine));
	float lateral = wag_amp * envelope * wave;
	// 摆尾会让身体略微缩短，保持体长不因位移而拉伸。
	float shorten = 0.5 * lateral * lateral;
	// 头部反向补偿：真鱼摆尾时头会略微反向偏。
	float head_counter = -0.18 * wag_amp * envelope * wave;

	VERTEX.x += lateral + head_counter;
	VERTEX.z += shorten;
}

void fragment() {
	// 躯干：背深腹浅的渐变；鳍用更亮的鳍色；眼睛压黑。
	// 建模时 UV.y 绕体一周：0 与 1 在腹部中线，0.5 在背中线（见 build_fish.py）。
	//
	// 三段色带（背 → 体侧 → 腹）：只做两段（体侧 → 腹）时，背那一截和体侧同色，
	// 俯视机位下整条鱼就是一块平色。背色由 `FishingRig.catch_palette()` 压暗给。
	float around = abs(UV.y - 0.5) * 2.0;
	float dorsal = smoothstep(0.30, 0.02, around);
	float belly = smoothstep(0.52, 0.86, around);
	vec3 base = mix(body_color, back_color, dorsal);
	base = mix(base, belly_color, belly);

	float is_fin = step(ZONE_FIN - 0.25, v_zone) * (1.0 - step(ZONE_EYE - 0.25, v_zone));
	float is_eye = step(ZONE_EYE - 0.25, v_zone);
	base = mix(base, fin_color, is_fin);
	// 鳍条：沿体轴方向明暗交替，鳍面才有「鳍条」的读感（与 fish_swim 同一做法）。
	// 没有这一层，鳍和躯干只差一个色值，俯视下分不出哪里是鳍。
	//
	// ⚠️ 频率与幅度都比 fish_swim 低：那份是给**水下远景鱼群**用的（鳍条糊成一片，
	// 只留一点明暗），渔获是举在手里的近景主体，160 周期/米的条纹近看像羽毛。
	// 鳍条只留 12% 的明暗，周期放疏到 70 —— 读得出「这是鳍」但不会抢成纹理。
	float ray = 0.88 + 0.12 * sin(v_local.y * 70.0);
	base *= mix(1.0, ray, is_fin);
	base = mix(base, eye_color, is_eye);

	// 顶点色 r 通道 = 建模时烘的 AO（腹暗背亮），替无阴影的鱼补体积。
	base *= mix(0.72, 1.0, v_ao);

	ALBEDO = base;
	ROUGHNESS = mix(0.55, 0.45, is_fin);
	METALLIC = 0.0;
	EMISSION = base * color_preserve;
}
