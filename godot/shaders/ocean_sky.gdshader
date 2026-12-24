shader_type sky;
// 海面天空（2026-12-10 贴图+法线+深度动态重光照版）：
// 参考江之电夏日海景 —— 澄澈通透的夏日青蓝天幕 + 由 gemini-nano-banana-3 基于
// 原参考图拆解制作的双层全景厚积云贴图（含像素对齐的切线空间法线图与光学深度/
// 厚度图），在天空着色器中按真实太阳方向实时重光照、计算薄边次表面透光（银边）
// 与厚云腹底自阴影，并与全天六时段（清晨 / 上午 / 正午 / 下午 / 黄昏 / 星空深夜）
// 平滑联动，极贴海平线处由一薄层清新空气雾带与远海无缝收口。
//
// ## 核心构成
//
// 1. **真实的厚涂/摄影级积云雕塑形态**：
//    云团轮廓与花椰菜鼓包细节由 nanobanana3 拆解参考图制作（两组互补的 4:1
//    全景云带，拼出 360° 不重复、宽阔留白的远近双层云塔群），彻底消除纯程序化
//    噪声的「雪山尖峰 / 平行条带 / 重复感」。
// 2. **法线图 + 深度图实时动态重光照**：
//    · `cloud_*_normal` 提供每个云团鼓包的 3D 切线空间法线，按当前 `LIGHT0_DIRECTION`
//      实时算朝光/背光面，随太阳东升西落动态移动受光面；
//    · `cloud_*_depth` 提供光学厚度（薄边暗、厚芯亮），同时驱动两件事：
//        (a) 透射银边（薄边在逆光/侧光下泛起清透暖光）；
//        (b) 厚腹自阴影（云体最厚实的下部与背光凹缝自然沉入柔灰蓝/晚霞紫）。
//    · 结合原贴图自带的微妙笔触细节（`albedo_luma`），既有手绘厚涂的质感，又
//      能完全响应 DaylightRig 的清晨/上午/正午/黄昏/深夜配色。
// 3. **双层视差缓慢漂移**：
//    远层主云塔 + 中近层低空厚云群以不同角速度缓慢绕地平线飘动，既保证 22°
//    日常游玩俯角抬头即可见到远海尽头的蓬松云冠，平视/仰视时又有极强的层次纵深。
// 4. **cubemap pass 隔离**：
//    环境光/反射仅采样干净天空渐变（不含云与星星），不污染场景环境光色偏。

// ---- 与 ProceduralSkyMaterial 兼容的 7 项 ----------------------------------
// 对标 Marble 晴空白天参考图：鲜活明澈的钴青蓝天幕（#0882ca → #289bd7），
// 向下在海平线收出一线清透的粉蓝亮光（#a9c6dd）。
uniform vec3 sky_top_color : source_color = vec3(0.02, 0.36, 0.72);
uniform vec3 sky_horizon_color : source_color = vec3(0.24, 0.66, 0.86);
uniform vec3 ground_horizon_color : source_color = vec3(0.32, 0.64, 0.78);
uniform vec3 ground_bottom_color : source_color = vec3(0.02, 0.14, 0.28);
uniform float sky_curve : hint_range(0.0, 1.0, 0.01) = 0.28;
uniform float sun_curve : hint_range(0.0, 1.0, 0.01) = 0.12;
uniform float sun_angle_max : hint_range(0.0, 90.0, 0.1) = 5.0;

// ---- 海平线清透微光雾带（与 water.gdshader 同步）---------------------------
uniform vec3 haze_color : source_color = vec3(0.46, 0.72, 0.84);
uniform float haze_strength : hint_range(0.0, 1.0, 0.01) = 0.30;
uniform float haze_height : hint_range(0.004, 0.25, 0.002) = 0.013;

// ---- 厚积云贴图资产（Albedo + Normal + Depth，两组互补 4:1 全景带）---------
uniform sampler2D cloud_a_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud_a_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud_a_depth : filter_linear_mipmap, repeat_enable;

uniform sampler2D cloud_b_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud_b_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud_b_depth : filter_linear_mipmap, repeat_enable;

// ---- 厚积云控制与时段色 ----------------------------------------------------
uniform bool clouds_enabled = true;
uniform float cloud_coverage : hint_range(0.0, 1.0, 0.01) = 0.85;
uniform float cloud_scale : hint_range(0.25, 4.0, 0.01) = 1.0;
uniform float cloud_flatten : hint_range(0.2, 4.0, 0.01) = 1.0;
// 法线重光照强度（0 = 纯吃原贴图，1 = 强动态法线体积重光照）。
uniform float cloud_normal_strength : hint_range(0.0, 2.0, 0.01) = 0.92;
// 深度图透光（次表面散射银边）强度。
uniform float cloud_sss_strength : hint_range(0.0, 1.5, 0.01) = 0.42;
// 三层厚积云体积色（严格按 Marble 参考图吉卜力暖奶油白 + 柔长春花蓝灰影标定）：
uniform vec3 cloud_lit : source_color = vec3(0.95, 0.93, 0.84);
uniform vec3 cloud_mid : source_color = vec3(0.52, 0.68, 0.83);
uniform vec3 cloud_shade : source_color = vec3(0.30, 0.46, 0.68);
// 夜晚柔和星光强度（0 = 白天不显示，1 = 深夜清晰柔和）。由 DaylightRig 驱动。
uniform float star_strength : hint_range(0.0, 1.0, 0.01) = 0.0;
// 云漂移速度与相位（由 Main._process 推进）。
uniform float cloud_speed : hint_range(0.0, 0.2, 0.001) = 0.0018;
uniform float cloud_time = 0.0;
// 运行时风、云、雨、雾及沿海面 XZ 积分的位移。全零即沿用晴天。
uniform vec4 sea_weather = vec4(0.0);
uniform vec2 weather_offset = vec2(0.0);
// Intensity of this flash, event index, and amount of low storm cloud.
uniform vec3 sea_flash = vec3(0.0);

#include "res://shaders/storm_sky.gdshaderinc"

// 以水平面投影云底，远层慢、近层快。在地平线压低细节，避免薄云在远处闪烁。
vec3 stratus(vec3 beneath, vec3 ray, float cover) {
	vec2 plane = ray.xz / (max(ray.y, 0.0) + 0.16);
	vec2 upper = plane - weather_offset * 0.46;
	vec2 lower = plane - weather_offset;
	float high = stratus_noise(upper * vec2(1.35, 2.50) + 8.6);
	vec2 fold = vec2(lower.x * 0.81 + lower.y * 0.59, lower.y * 0.81 - lower.x * 0.59);
	float low = stratus_noise(fold * vec2(1.8, 4.4) + high);
	float detail = stratus_noise(lower * vec2(7.0, 12.0) + low);
	float density = high * 0.48 + low * 0.36 + detail * 0.16;
	if (sea_flash.z > 0.0) {
		float folds = stratus_noise(fold * vec2(3.4, 7.8) + vec2(low, high) * 2.5);
		density = mix(density, clamp(0.53 + (density - 0.5) * 1.6 + (folds - 0.5) * 0.32, 0.0, 1.0), sea_flash.z);
	}
	float storm = max(sea_weather.z, sea_weather.x * sea_weather.y);
	float opacity = smoothstep(0.70, 1.05, density + cover * 0.72);
	opacity = mix(opacity, 1.0, storm * 0.86);
	opacity *= smoothstep(0.0, 0.45, cover) * clamp(cloud_coverage * 1.18, 0.0, 1.0);
	float light = clamp(1.15 - density - 0.19 * storm + 0.14 * (high - low), 0.0, 1.0);
	vec3 layer = mix(cloud_shade, cloud_mid, smoothstep(0.10, 0.72, light));
	layer = mix(layer, cloud_lit, 0.58 * smoothstep(0.55, 1.0, light));
	return mix(beneath, layer, opacity * smoothstep(-0.01, 0.05, ray.y));
}

// 评估一层「贴图 + 法线 + 深度」厚积云带的动态重光照结果，返回 vec4(rgb, alpha)。
//
// 切线空间定义（与 nanobanana3 生成的 OpenGL 法线图严格一致）：
//   +X = 沿视线右侧（屏幕右方向 tangent）
//   +Y = 天球向上（bitangent）
//   +Z = 朝向相机（-EYEDIR，面向观察者）
vec4 sample_textured_cloud_bank(
	sampler2D tex_albedo,
	sampler2D tex_normal,
	sampler2D tex_depth,
	float az_norm,
	float elev,
	float elev_min,
	float elev_max,
	float tiles,
	float az_offset,
	vec3 view_dir,
	vec3 sun_dir,
	bool has_sun,
	vec3 air_col,
	float air_strength
) {
	if (elev < elev_min || elev > elev_max) {
		return vec4(0.0);
	}
	float v = 1.0 - (elev - elev_min) / max(elev_max - elev_min, 0.001);
	if (v <= 0.002 || v >= 0.998) {
		return vec4(0.0);
	}
	float u = fract(az_norm * tiles + az_offset);
	vec2 uv = vec2(u, v);

	// 强制使用 textureLod(..., 0.0)：`atan(z, x)` 与 `fract(u)` 在接缝处会产生
	// 1.0 的 screen-space 导数阶跃，自动 mip 采样会在接缝处留下 1px 细竖线。
	// 云贴图本身是 2048x512 非 mip 资产，显式 lod 0.0 彻底消灭接缝线。
	vec4 alb = textureLod(tex_albedo, uv, 0.0);
	float alpha = alb.a * clamp(cloud_coverage * 1.18, 0.0, 1.0);
	if (alpha <= 0.003) {
		return vec4(0.0);
	}
	// 上下极窄安全羽化，杜绝贴图边界线
	alpha *= smoothstep(0.0, 0.025, v) * smoothstep(1.0, 0.96, v);

	// 1) 解码切线空间法线（OpenGL 约定：R=+X右, G=+Y上, B=+Z朝观察者）
	vec3 n_raw = textureLod(tex_normal, uv, 0.0).rgb * 2.0 - 1.0;
	n_raw.xy *= cloud_normal_strength;
	vec3 n_ts = normalize(vec3(n_raw.x, n_raw.y, max(n_raw.z, 0.15)));

	// 2) 读取光学深度/厚度（0 = 透明薄边，1 = 最厚云芯/最凸鼓包）
	float depth_thick = textureLod(tex_depth, uv, 0.0).r;

	// 3) 把世界太阳方向投影到当前像素的天球切线基（T=右, B=上, N=朝向观察者）
	vec3 cam_forward = normalize(view_dir);
	vec3 tangent_r = normalize(cross(cam_forward, vec3(0.0, 1.0, 0.0)));
	vec3 bitangent_u = normalize(cross(tangent_r, cam_forward));
	vec3 normal_to_cam = -cam_forward;

	vec3 light_dir_ws = has_sun ? normalize(sun_dir) : normalize(vec3(0.5, 0.72, -0.35));
	vec3 light_ts = normalize(vec3(
		dot(light_dir_ws, tangent_r),
		dot(light_dir_ws, bitangent_u),
		dot(light_dir_ws, normal_to_cam)
	));

	// 4) 动态法线照明（Half-Lambert 柔和体积包裹光，适合厚积云的多次散射）
	float ndotl = dot(n_ts, light_ts);
	float wrap_lit = clamp(ndotl * 0.56 + 0.54, 0.0, 1.0);
	// 顶部朝天法线（+Y）额外获得天穹漫射光，云底（-Y）自然沉入阴影
	float sky_hemi = clamp(n_ts.y * 0.5 + 0.5, 0.0, 1.0);

	// 5) 原贴图的画家笔触明度（线性空间），保留 nanobanana3 细腻的花椰菜明暗肌理
	float paint_luma = dot(alb.rgb, vec3(0.299, 0.587, 0.114));
	float paint_detail = smoothstep(0.10, 0.88, paint_luma);

	// 6) 深度/厚度图驱动体积自阴影与次表面散射
	float height_rel = clamp(1.0 - v, 0.0, 1.0);
	float thickness_shadow = mix(1.0, 0.62, depth_thick * (1.0 - smoothstep(0.18, 0.78, height_rel)));
	float combined_lit = (wrap_lit * 0.46 + sky_hemi * 0.18 + paint_detail * 0.42) * thickness_shadow;

	// 太阳方位整体朝光增益
	float sun_dot_view = has_sun ? dot(cam_forward, light_dir_ws) : 0.25;
	float sun_facing = 0.88 + 0.14 * clamp(sun_dot_view * 0.5 + 0.5, 0.0, 1.0);
	combined_lit = clamp(combined_lit * sun_facing, 0.0, 1.0);

	// 7) 用当前时段的三层体积色（cloud_shade → cloud_mid → cloud_lit）重映射着色
	vec3 col = mix(cloud_shade, cloud_mid, smoothstep(0.10, 0.50, combined_lit));
	col = mix(col, cloud_lit, smoothstep(0.44, 0.86, combined_lit));

	// 8) 深度图驱动的次表面透光（银边 / Silver Lining）
	float thin_edge = (1.0 - smoothstep(0.12, 0.78, depth_thick)) * smoothstep(0.02, 0.25, alpha);
	float forward_scatter = pow(max(sun_dot_view, 0.0), 4.0) * 0.75 + 0.25 * sky_hemi;
	float sss = thin_edge * forward_scatter * cloud_sss_strength;
	col += cloud_lit * sss * 0.45;

	// 9) 远景空气透视 + 云底贴近海平线的柔化
	float base_air = exp(-max(elev, 0.0) / 0.024) * 0.30;
	col = mix(col, air_col, clamp(air_strength + base_air * (1.0 - air_strength), 0.0, 0.62));

	return vec4(col, alpha);
}

void sky() {
	float up = EYEDIR.y;
	float elev = asin(clamp(up, -1.0, 1.0));

	// ---- 1. 清澈夏日青蓝天空梯度 --------------------------------------------
	float h_sky = clamp(up, 0.0, 1.0);
	float grad_t = pow(h_sky, max(sky_curve, 0.05));
	vec3 mid_sky = mix(sky_horizon_color, sky_top_color, 0.42) * vec3(0.92, 1.04, 1.05);
	vec3 colour = mix(sky_horizon_color, mid_sky, smoothstep(0.0, 0.38, grad_t));
	colour = mix(colour, sky_top_color, smoothstep(0.22, 1.0, grad_t));

	// 地平线以下（反射与兜底）
	colour = mix(colour, ground_horizon_color, pow(clamp(-up, 0.0, 1.0), sky_curve * 2.0));
	colour = mix(colour, ground_bottom_color, pow(clamp(-up, 0.0, 1.0), sky_curve));

	// ---- 2. 精致太阳与克制光晕 ----------------------------------------------
	if (LIGHT0_ENABLED) {
		float sun_amount = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		float disc_cos = cos(radians(clamp(sun_angle_max * 0.22, 0.55, 3.0)));
		float sun_disc = smoothstep(disc_cos - 0.0005, disc_cos + 0.0002, sun_amount);
		float halo_inner = pow(sun_amount, 260.0);
		float halo_outer = pow(sun_amount, 28.0) * (1.0 - smoothstep(0.0, 0.45, h_sky));
		colour += LIGHT0_COLOR * LIGHT0_ENERGY * (sun_disc * 1.35 + halo_inner * 0.14 + halo_outer * 0.04) * step(-0.01, up);
	}

	if (!AT_CUBEMAP_PASS) {
		// ---- 3. 深夜柔和星光（云层之下）-------------------------------------
		if (star_strength > 0.005 && up > 0.03) {
			vec2 star_uv = EYEDIR.xz / (up + 0.16) * 62.0;
			vec2 sid = floor(star_uv);
			vec2 sf = fract(star_uv) - 0.5;
			float rnd = hash21(sid);
			if (rnd > 0.966) {
				vec2 offset = vec2(hash21(sid + 13.1), hash21(sid + 29.7)) - 0.5;
				float d = length(sf - offset * 0.65);
				float twinkle = 0.72 + 0.28 * sin(cloud_time * 1.8 + rnd * 90.0);
				float star = smoothstep(0.10, 0.015, d) * smoothstep(0.03, 0.22, up) * twinkle;
				vec3 star_col = mix(vec3(0.76, 0.88, 1.0), vec3(1.0, 0.95, 0.82), fract(rnd * 31.7));
				// 夜晚 sky_energy = 0.16 会整体缩放天空输出，星光按其反比补偿保持清晰柔和。
				colour += star_col * star * star_strength * 2.6;
			}
		}

		// ---- 4. 双层全景厚积云贴图（Albedo + Normal + Depth 实时重光照）-----
		if (clouds_enabled && cloud_coverage > 0.01 && elev > -0.02 && elev < 0.65) {
			float az = atan(EYEDIR.z, EYEDIR.x);
			float az_norm = fract(az / TWO_PI + 0.5);
			float sc = clamp(cloud_scale, 0.5, 2.5);
			float fl = clamp(cloud_flatten, 0.4, 2.5);
			vec3 air_tint = mix(sky_horizon_color, haze_color, 0.46);
			vec3 sun_d = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.5, 0.72, -0.35);

			// (a) 远层巨型夏日动画积云塔（云带 A，仰角 0.1°..24°，高耸饱满花椰菜云山）
			vec4 far_bank = sample_textured_cloud_bank(
				cloud_a_albedo, cloud_a_normal, cloud_a_depth,
				az_norm, elev,
				0.002, 0.42 / fl,
				max(1.0, round(2.0 * sc)),
				cloud_time * cloud_speed * 0.30 + 0.06,
				EYEDIR, sun_d, LIGHT0_ENABLED,
				air_tint, 0.14
			);
			if (far_bank.a > 0.002) {
				colour = mix(colour, far_bank.rgb, far_bank.a * 0.96);
			}

			// (b) 中近层远海厚积云群（云带 B，仰角 -0.2°..13°，紧贴海平线立起，
			//     在游戏内 22° 合法抬头视角顶部即可露出蓬松饱满的动画厚云）
			vec4 near_bank = sample_textured_cloud_bank(
				cloud_b_albedo, cloud_b_normal, cloud_b_depth,
				az_norm, elev,
				-0.004, 0.22 / fl,
				max(1.0, round(3.0 * sc)),
				cloud_time * cloud_speed * 0.52 + 0.34,
				EYEDIR, sun_d, LIGHT0_ENABLED,
				air_tint, 0.04
			);
			if (near_bank.a > 0.002) {
				colour = mix(colour, near_bank.rgb, near_bank.a * 0.98);
			}
		}

		// ---- 5. 起风出现断续的高云，雨天由低云压住原有积云及星光。----------
		float cover = max(max(sea_weather.y, sea_weather.z), sea_weather.x * 0.54);
		if (cover > 0.001 && clouds_enabled && cloud_coverage > 0.01 && up > -0.01) {
			colour = stratus(colour, EYEDIR, cover);
		}

		// ---- 6. 海雾沿海平线向上扩散，色调与水面远雾保持一致。--------------
		float height = haze_height + 0.055 * sea_weather.z + 0.18 * sea_weather.w;
		height = mix(height, 0.055, sea_flash.z);
		height += 0.38 * smoothstep(0.88, 1.0, sea_weather.w) * (1.0 - sea_flash.z);
		float haze = exp(-max(elev, 0.0) / max(height, 0.004));
		colour = mix(colour, haze_color, haze * haze_strength);
		if (sea_flash.x > 0.0 && up > 0.0 && up < 0.72) {
			colour += distant_lightning(EYEDIR, sea_flash.y, weather_offset) * sea_flash.x;
		}
	}

	COLOR = colour;
}
