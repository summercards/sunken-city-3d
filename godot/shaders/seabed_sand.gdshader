shader_type spatial;
// 海床沙层：沙粒 + 水流沙波纹 + 角色踩踏压痕。
//
// 口径：
//  · 实体水下材质，**不写 ALPHA**（水面 shader 会把不写深度的透明物体当「水下空白」抹掉），
//    边缘用噪声 discard 碎掉，而不是半透明淡出。
//  · 沙粒是**离散颗粒**：每格一颗位置随机、半径随机的圆点，每颗有自己的明暗；
//    三层（粗 4.5 cm / 细 1.4 cm / 极细 0.5 cm），按屏幕足迹逐层淡出到中性值，远看不闪烁。
//  · 沙波纹（ripple marks）：波长约 0.7 m 的平行波纹，方向随位置缓慢偏转，
//    只做法线扰动与弱明暗，不改几何。
//  · 踩踏：读一张世界空间的压痕图（R8 = 压实强度）。**老化在 CPU 侧做**
//    （时间戳放进贴图会被双线性插值破坏），着色器只按压痕梯度扰动法线做出坑的明暗，
//    压实处变暗（湿沙）、颗粒对比度降低，坑壁被挤起来的沙略亮。
//  · 光照 / 焦散 / 头灯 / 水雾全部走 uw_common，与其它水下实体同口径。

render_mode diffuse_lambert, specular_schlick_ggx, cull_back, depth_draw_opaque;

#include "res://shaders/uw_common.gdshaderinc"

uniform vec3 sand_light : source_color = vec3(0.98, 0.90, 0.74);
uniform vec3 sand_dark : source_color = vec3(0.72, 0.62, 0.48);
// 压实后的湿沙。
uniform vec3 sand_wet : source_color = vec3(0.48, 0.41, 0.31);
// 稀疏亮颗粒（石英 / 贝壳碎屑）。
uniform vec3 sand_glint : source_color = vec3(1.0, 0.97, 0.90);
uniform float glint_density : hint_range(0.0, 0.5) = 0.10;
// 颗粒对比度（0 = 完全均匀，1 = 沙粒分明）。
uniform float grain_contrast : hint_range(0.0, 3.0) = 1.0;
uniform float grain_scale : hint_range(0.2, 4.0) = 1.0;
// 沙面反照率的**逐通道**增益。⚠️ 不是美术偏好，是实测反推。
//
// ⚠️⚠️ 定值 (1.4, 1.2, 1.15)，依据 `tools/_probe_sand_match.gd`（**与本文件同步**）：
//   上一轮定的是 (3.8, 1.8, 1.7)，那是按「浅米色 TARGET (0.74, 0.66, 0.50)」扫出来的
//   （`tools/_probe_sand_tune.gd`）—— **目标本身错了**。在 111 m 深的青绿水体里，
//   红通道推到 3.8 倍会让沙面比同水层的铺装亮太多、暖太多，
//   实拍读成「贴上去的一块暖色补丁」（用户 2026-12-11 反馈：「沙床的材质和周围环境不匹配」）。
//   沙面该追求的是**与同一水层里的铺装同调**，不是「在空气里好看的浅米色」。
//
//   实测（12 m 俯视机位，玩家第三人称量级；沙面占画面 26.6%，读数差 0.641）：
//     gain            沙面出屏               亮/周围   色相差
//     (3.8, 1.8, 1.7) (0.737, 0.691, 0.557)  1.55     0.432   ← 旧值，补丁
//     (2.4, 1.6, 1.5) (0.624, 0.660, 0.521)  1.43     0.312
//     (2.0, 1.7, 1.5) (0.583, 0.674, 0.522)  1.44     0.230
//     (1.6, 1.5, 1.3) (0.524, 0.642, 0.485)  1.35     0.182
//     (1.4, 1.2,1.15) (0.481, 0.583, 0.451)  1.23     0.191   ← 现值
//     (1.2, 1.15,1.0) (0.443, 0.571, 0.422)  1.19     0.140
//     (1.0, 1.0, 1.0) (0.395, 0.534, 0.416)  1.11     0.106   ← 沙面读成苔地
//   同一组在 1.5 m 近景机位下：(1.4, 1.2, 1.15) 亮/铺装 1.03、色相差 0.109；
//   (3.8, 1.8, 1.7) 亮/铺装 1.31、色相差 0.348。
//
// ⚠️ 补丁感是**距离**放大的，近景测不出来：近景下沙面铺满画面，比值看起来正常；
//   俯视下水雾按视距衰减把远处铺装压成青绿，反照率高出 3–4 倍的沙面会顶穿水雾。
// ⚠️ 定值与**机位**绑定：换机位 / 换环境光 / 换水深 / 换 tonemap 都要重跑扫描。
// ⚠️ 不能加 source_color：那是 sRGB→线性转换，会把乘数变成乱值。增益就是乘数。
// ⚠️ 只能取扫描表里**实测过的那一组**，不能按两组读数插值外推。
uniform vec3 tint_gain = vec3(1.4, 1.2, 1.15);
// 沙波纹强度（法线）与明暗。
uniform float ripple_strength : hint_range(0.0, 3.0) = 1.0;
uniform float ripple_tint : hint_range(0.0, 1.0) = 0.135;
uniform float ripple_wavelength : hint_range(0.2, 3.0) = 0.89;
// 边缘遮罩：1 m 分辨率的「到非平坦区距离」场，由 tools/build_seabed_sand.gd 烘焙。
// ⚠️ 沙斑形状必须走**贴图**而不是顶点属性：1 m 的距离场经 2 m 顶点插值，
// 等值线必然沿网格走，出来就是大段直线和直角（tools/_probe_sand_edge.gd 实测）。
uniform sampler2D mask_map : filter_linear, repeat_disable;
uniform float mask_half = 120.0;
// 边缘带宽度（米）：离墙根/台阶多远开始有沙。
uniform float edge_width : hint_range(0.5, 8.0) = 2.0;
// 边缘碎化的噪声幅度（米）：撕出的毛边能有多不规则。
uniform float edge_noise : hint_range(0.0, 3.0) = 1.1;

// 踩踏压痕图（R8，单通道）。窗口跟随潜水员，见 src/diving/seabed_sand.gd。
uniform sampler2D stamp_map : filter_linear, repeat_disable;
uniform vec2 stamp_center = vec2(0.0);
uniform float stamp_extent = 64.0;
uniform float stamp_depth : hint_range(0.0, 4.0) = 2.2;
uniform float stamp_darken : hint_range(0.0, 1.0) = 0.42;
uniform float stamp_rim : hint_range(0.0, 1.0) = 0.30;
// 压痕斜光强度。压痕梯度量级约 1.9 /m（强度 0.78 / 半径 0.42 m），
// 所以这个系数在 0.5 上下就是满强度；给大了整圈坑壁会硬切成黑白两半。
uniform float stamp_relief : hint_range(0.0, 2.0) = 0.55;
uniform bool stamp_enabled = false;

varying vec2 v_sand;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal_w = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_color = COLOR;
	v_view_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	// UV = (到非平坦区的距离系数, 沙斑密度)。
	v_sand = UV;
}

float sand_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float sand_value(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = sand_hash(i);
	float b = sand_hash(i + vec2(1.0, 0.0));
	float c = sand_hash(i + vec2(0.0, 1.0));
	float d = sand_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 颗粒层：每格一颗沙粒，位置在格内随机（会越到邻格，所以查 3×3），
// 半径占格子的 0.26–0.56，每颗有自己的明暗。返回 (明暗 0..1, 覆盖率 0..1)。
//
// ⚠️ 必须是**圆点**，不能是「格子值 + 格内 value noise」：粗层一颗 4.5 cm 的格子在近景
// 有 17 px 宽，value noise 出来是连成片的软斑驳，读成「苔地」而不是沙。
// ⚠️ 格子号先 mod：世界坐标 ±120 m 除以 0.5 cm 的格子会到 ±24000，
// hash 里乘 123.34 之后 float32 只剩两位小数精度，颗粒会糊成一片。
vec2 sand_grain(vec2 p, float cell_m) {
	vec2 g = p / cell_m;
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float cover = 0.0;
	float shade = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 o = vec2(float(i), float(j));
			vec2 id = mod(cell + o, 2048.0);
			vec2 pos = o + vec2(sand_hash(id + 1.7), sand_hash(id + 5.3)) - f;
			float radius = 0.26 + 0.30 * sand_hash(id + 9.1);
			float d = length(pos) / radius;
			if (d < 1.0) {
				float a = 1.0 - d * d;
				shade += a * sand_hash(id + 13.9);
				cover += a;
			}
		}
	}
	if (cover <= 0.0) {
		return vec2(0.5, 0.0);
	}
	return vec2(shade / cover, clamp(cover, 0.0, 1.0));
}

void fragment() {
	vec2 q = v_world.xz;
	float view_m = max(v_view_depth, 0.0);
	// 一个像素在世界里跨多少米：用来把小于屏幕分辨率的颗粒层淡出。
	float px_m = max(fwidth(q.x), fwidth(q.y));

	// ---- 沙斑形状 ----
	// 采样烘焙的 1 m 距离场（世界坐标 → 遮罩 UV），得到「离墙根/台阶多远」。
	// ⚠️ 形状必须在这里按世界坐标算，不能靠顶点属性：1 m 的距离场经 2 m 顶点插值，
	// 等值线必然沿网格走，出来就是大段直线和直角（tools/_probe_sand_edge.gd 实测）。
	// 遮罩按米存距离（R 通道 = 米），采样格中心在 -half + (i + 0.5) * cell。
	vec2 mask_uv = (q + vec2(mask_half)) / (mask_half * 2.0);
	float dist = texture(mask_map, mask_uv).r;
	// 噪声把「到墙根的距离」推前推后，撕出不规则的毛边。
	// 两层：大尺度（1.5 m）决定沙斑的进退，小尺度（0.3 m）给边缘细节。
	float jitter = (sand_value(q * 0.67) - 0.5) * 1.4 + (sand_value(q * 3.3) - 0.5) * 0.6;
	float reach = dist + jitter * edge_noise;
	// 墙根那一格（dist < 1 m）无条件丢弃：网格边界就在那里，不丢会露出网格直边。
	if (dist < 1.0 || reach < edge_width) {
		discard;
	}

	// ---- 踩踏压痕 ----
	float press = 0.0;
	vec2 press_slope = vec2(0.0);
	if (stamp_enabled) {
		vec2 stamp_uv = (q - stamp_center) / max(stamp_extent, 0.001) + 0.5;
		if (stamp_uv.x > 0.0 && stamp_uv.x < 1.0 && stamp_uv.y > 0.0 && stamp_uv.y < 1.0) {
			float texel = 1.0 / 512.0;
			float cell_m = stamp_extent / 512.0;
			press = texture(stamp_map, stamp_uv).r;
			float left = texture(stamp_map, stamp_uv - vec2(texel, 0.0)).r;
			float right = texture(stamp_map, stamp_uv + vec2(texel, 0.0)).r;
			float up = texture(stamp_map, stamp_uv - vec2(0.0, texel)).r;
			float down = texture(stamp_map, stamp_uv + vec2(0.0, texel)).r;
			press_slope = vec2(right - left, down - up) / (2.0 * cell_m);
		}
	}

	// ---- 沙波纹 ----
	float heading = 0.86;
	vec2 dir = vec2(cos(heading), sin(heading));
	float along = dot(q, dir);
	float across = dot(q, vec2(-dir.y, dir.x));
	// Local current distortion without stretching crests at the map edges.
	float warp = sand_value(q * 0.31) * 0.73 + sin(across*.32 + sin(along*.24))*.58;
	float phase = along * (TAU / max(ripple_wavelength, 0.05)) + warp * 4.2 + sin(across * 0.85) * 1.3;
	// Broad tide ridges with a narrow crest and a longer lee slope.
	float crest = 0.5 + 0.5 * sin(phase);
	float ridge = smoothstep(.55,.97,crest);
	float ripple = 1.6 * crest * crest + .4*ridge - 1.;
	// 远看波纹会摩尔纹，按屏幕足迹淡出。
	float ripple_fade = 1.0 - clamp(fwidth(phase) * 0.55, 0.0, 1.0);
	vec2 ripple_slope = dir * cos(phase) * (0.3 + 1.4 * crest) * ripple_strength * ripple_fade;

	// ---- 沙粒（三层）----
	// 每层按「一个像素跨多少个格子」淡出到中性值：格子比像素还小时颗粒只会闪烁。
	float near_detail = 1.0 - smoothstep(3.0, 14.0, view_m);
	float coarse_keep = 1.0 - clamp(px_m * 1.2 / 0.045, 0.0, 1.0);
	float fine_keep = near_detail * (1.0 - clamp(px_m * 1.2 / 0.014, 0.0, 1.0));
	float dust_keep = near_detail * (1.0 - clamp(px_m * 1.2 / 0.005, 0.0, 1.0));
	// The 3x3 neighborhoods no longer contribute past each footprint cutoff.
	vec2 coarse = vec2(0.5, 0.0);
	vec2 fine = coarse;
	vec2 dust = coarse;
	if (coarse_keep > 0.0) {
		coarse = sand_grain(q * grain_scale, 0.045);
	}
	if (fine_keep > 0.0) {
		fine = sand_grain(q * grain_scale, 0.014);
	}
	if (dust_keep > 0.0) {
		dust = sand_grain(q * grain_scale, 0.005);
	}
	float grain = 0.5
		+ (coarse.x - 0.5) * 0.40 * coarse_keep
		+ (fine.x - 0.5) * 0.35 * fine_keep
		+ (dust.x - 0.5) * 0.25 * dust_keep;
	grain = clamp(0.5 + (grain - 0.5) * grain_contrast, 0.0, 1.0);
	// 稀疏亮颗粒：细层里最亮的那一小撮，换成石英色。
	float glint = step(1.0 - glint_density, fine.x) * fine.y * fine_keep;

	// 低频明暗：沙斑本身有深浅。
	float tone = sand_value(q * 0.21) * 0.55 + sand_value(q * 0.07) * 0.45;

	// ---- 颜色 ----
	vec3 base = mix(sand_dark, sand_light, grain);
	// Silty green seams at the stone edges, pale shell sand in open patches.
	float pale = smoothstep(1.5, 5.5, reach + 2.0 * (tone - 0.5));
	base *= mix(vec3(0.60, 0.77, 0.76), vec3(1.05, 1.02, 0.97), pale);
	base *= 0.82 + 0.36 * tone;
	float drift = smoothstep(.23,.86,sand_value(q*.134+warp*.14));
	base *= mix(vec3(.76,.87,.85),vec3(1.06,1.045,1.02),drift);
	base *= 1.+(.065*ridge-.085*cos(phase))*(.6+.4*drift)*ripple_fade;
	base = mix(base, sand_glint, glint * 0.85);
	base *= 1.0 - ripple_tint * (0.5 - 0.5 * ripple) * ripple_fade;
	// 压实：湿沙更暗、颗粒对比度降低。
	float packed = clamp(press * 1.25, 0.0, 1.0);
	base = mix(base, mix(sand_wet, sand_light, grain * 0.35), packed * (0.35 + 0.65 * stamp_darken));
	// 坑壁被挤起来的沙略亮。
	float rim = smoothstep(0.05, 0.32, length(press_slope)) * (1.0 - packed) * stamp_rim;
	base = mix(base, sand_light * 1.06, clamp(rim, 0.0, 1.0));

	// ---- 压痕的立体感 ----
	// ⚠️ 家园海底水深约 123 m，直射日光到不了，光照几乎全是**各向同性**的环境光 ——
	// 法线怎么扰动明暗都不变，压痕只会是一块平涂的暗斑（实测就是这个结果）。
	// 所以坑的立体感必须自己算：按压痕梯度给一道「水下散射主方向」的斜光，
	// 远侧坑壁受光略亮、近侧坑壁背光略暗；坑底再压一层环境遮蔽。
	// press_slope 指向坑中心（press 增大的方向），所以与光向同侧的坑壁是受光面。
	vec2 light_xz = normalize(sun_direction.xz + vec2(0.0001));
	float relief = clamp(dot(press_slope, light_xz) * stamp_relief, -1.0, 1.0);
	base *= 1.0 + relief * 0.55;
	// 坑底遮蔽：压得越深越暗，把「平涂暗斑」变成有深度的坑。
	base *= 1.0 - 0.22 * packed;

	// ---- 法线 ----
	vec3 n_w = normalize(v_normal_w);
	n_w = normalize(n_w + vec3(-ripple_slope.x, 0.0, -ripple_slope.y)
		+ vec3(press_slope.x, 0.0, press_slope.y) * stamp_depth);

	// 逐通道增益同时给 ALBEDO 和焦散，否则亮色被环境光压回去而焦散不变，沙面会发灰。
	// Shell grit gathers along open sand runs. Depth limits the reflected sky.
	float bathymetry=smoothstep(5.,120.,max(0.,water_level-v_world.y));
	float lane=smoothstep(.24,.83,drift*.51+pale*.49);
	float shelf_light=sun_strength*mix(1.,.32,bathymetry);
	vec3 lit=base*tint_gain*mix(vec3(.68,.86,1.14),vec3(1.14,1.22,1.38),lane);
	vec3 pearl_bounce=lit*mix(vec3(.04,.16,.25),vec3(.73,.58,.49),lane)*shelf_light;
	ALBEDO = lit;
	ROUGHNESS = mix(0.86, 0.72, packed);
	METALLIC = 0.0;
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(n_w, 0.0)).xyz);
	// ⚠️ 头灯下不跟着 tint_gain 放大：家园海底水深约 123 m，uw_emission 里焦散与闪光的
	// shallow 系数已经是 0，剩下的只有头灯项 —— 4 倍反照率 × 头灯增益会直接烧成一片白。
	// 沙面朝上，焦散/头灯按扰动后的世界法线给。
	float lamp_hit = clamp(uw_lamp(n_w) * 0.75, 0.0, 1.0);
	EMISSION = uw_emission(base * mix(tint_gain, vec3(1.0), lamp_hit), n_w)+pearl_bounce;
}
