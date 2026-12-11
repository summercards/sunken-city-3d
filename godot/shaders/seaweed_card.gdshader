shader_type spatial;
// 家园海底海草：面片 + 贴图 + 水下扭动。
//
// 走既有水下实体的同一套流程（uw_common → 引擎光照 → 自发光 → 统一屏幕水雾），
// **不写 ALPHA**，改用手动 discard + 不透明深度路径：
// 水面 shader 会把不写深度的透明物体当「水下空白」整片抹掉，
// 海草贴着海床生长，一旦走透明混合就会在水面镜头里整片消失。
//
// 扭动口径：根部不动，越往上摆幅越大（weight = v^2），摆幅沿世界 XZ 传播，
// 相邻植株有相位差但不整齐；再加一条沿叶片上行的高频小波，叶片才是「扭」而不是「摆」。

render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled, depth_draw_opaque;

#include "res://shaders/uw_common.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float sway_amplitude : hint_range(0.0, 2.0) = 0.34;
uniform float sway_speed : hint_range(0.0, 4.0) = 0.62;
uniform float twist_amplitude : hint_range(0.0, 1.0) = 0.20;
// 逆光透射：太阳在叶片背后时，叶片薄处透出黄绿。
uniform float translucency : hint_range(0.0, 3.0) = 1.15;
uniform vec3 translucency_tint : source_color = vec3(0.62, 1.0, 0.36);
// 根部收边：贴图生成器已经把根部压暗（make_seaweed_atlas.py 的 shade_blade），
// 着色器**不再乘** —— 乘两次是逆光黑带的第二层来源。留着这枚开关默认 1.0，
// 真要更暗才往下降，且必须同时看逆光机位。
uniform float root_darkness : hint_range(0.0, 1.0) = 1.0;
uniform float alpha_cutoff : hint_range(0.05, 0.95) = 0.36;
uniform vec3 tint : source_color = vec3(1.0);

const float ATLAS_COLUMNS = 4.0;
const float ATLAS_ROWS = 3.0;
// 图集格内留边：高层 mip 会把相邻格的像素混进来，叶片边缘会被邻居污染。
const float CELL_INSET = 0.03;

varying vec2 v_atlas_uv;
varying float v_height;
varying float v_backlight;

void vertex() {
	// UV.y：0 = 根（贴图底部），1 = 尖（贴图顶部）。
	float height = UV.y;
	v_height = height;
	// INSTANCE_CUSTOM：x = 图集列，y = 相位，z = 摆幅倍率，w = LOD 档位（0/1/2）。
	float column = INSTANCE_CUSTOM.x;
	float phase = INSTANCE_CUSTOM.y * 6.2831853;
	float gain = INSTANCE_CUSTOM.z;
	float lod_row = INSTANCE_CUSTOM.w;
	float u = clamp(UV.x, CELL_INSET, 1.0 - CELL_INSET);
	float v = clamp(height, CELL_INSET, 1.0 - CELL_INSET);
	// 图集自上而下是 LOD0 → LOD2，格内根在下、尖在上。
	// Godot 的 UV.y = 0 是图像**顶部**，所以格内 height（0 根 → 1 尖）必须倒过来加：
	// LOD0 的根 = 1/3（该格底边），LOD2 的根 = 1（图像最底）。
	// 按「从底部算」写会让近景档采到中景的图。
	v_atlas_uv = vec2(
		(column + u) / ATLAS_COLUMNS,
		(lod_row + 1.0 - v) / ATLAS_ROWS);

	// MultiMesh 下 MODEL_MATRIX 含实例变换，所以这一行就是这株草的世界位置。
	vec3 root = MODEL_MATRIX[3].xyz;
	float t = uw_time() * sway_speed;
	// 摆动沿世界方向传播：整片海草像被同一股水流推着，但每株有相位差。
	vec2 flow = normalize(vec2(0.86, 0.5));
	float travel = dot(root.xz, flow) * 0.35;
	float gust = 0.55 + 0.45 * sin(travel - t * 0.9);
	float main_wave = sin(t * 1.3 + phase + travel);
	// 沿叶片上行的小波：叶片是「扭」而不是整片平移。
	float ripple = sin(t * 3.1 + phase * 1.7 - height * 7.0);
	float weight = height * height;

	vec2 bend = flow * (main_wave * 0.7 + gust * 0.5) * sway_amplitude * weight * gain;
	bend += vec2(-flow.y, flow.x) * ripple * twist_amplitude * weight * gain;
	// 摆出去多少就压低多少，植株长度看起来才不变。
	float drop = dot(bend, bend) * 0.35;

	// bend / drop 都是世界空间的量（w = 0 → 不吃平移），换回模型空间再加到顶点上。
	// 必须整体过 inverse(MODEL_MATRIX)：实例带缩放时，直接改 VERTEX.y 会把压低量放大。
	vec3 world_bend = vec3(bend.x, -drop, bend.y);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(world_bend, 0.0)).xyz;

	// 面片法线朝上：海草是立着的薄片，用真实面法线会被光照切成一明一暗两块。
	// 朝上的软法线让整株受光均匀，逆光感另外由 translucency 提供。
	NORMAL = normalize(mix(normalize(MODEL_NORMAL_MATRIX * NORMAL), vec3(0.0, 1.0, 0.0), 0.75));

	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal_w = NORMAL;
	v_view_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;

	// 逆光量：相机在叶片背面、太阳在正面时最透。
	vec3 to_camera = normalize(CAMERA_POSITION_WORLD - v_world);
	vec3 to_sun = normalize(sun_direction);
	v_backlight = pow(max(dot(-to_camera, to_sun), 0.0), 2.0) * 0.75 + 0.25;
}

void fragment() {
	vec4 texel = texture(atlas, v_atlas_uv);
	if (texel.a < alpha_cutoff) {
		discard;
	}
	// 法线在 vertex() 里已经朝上混合过，双面材质**不要**再按 FRONT_FACING 翻转：
	// 翻了会让背光面整片变暗，植株随水流摆动时就会一明一暗地闪。
	vec3 n_w = normalize(v_normal_w);

	vec3 base = texel.rgb * tint;
	// 根部压暗：和海床接触处自然过渡。
	base *= mix(root_darkness, 1.0, smoothstep(0.0, 0.35, v_height));

	// 透光：薄叶片逆光时叶身发亮，越薄（越靠尖、越靠边缘）越透。
	//
	// ⚠️ 下限别再往下调：根部到叶尖的透射比就是这一行定的。
	// 早先写成 0.35 + 0.65 * thin，根部只拿到叶尖的 35%；再叠上贴图本身的
	// 根暗尖亮（线性 4.5 倍）与着色器 root_darkness，逆光时根部透射实测只有
	// 叶尖的 1/22 —— 整株底端是一条齐刷刷的黑带。抬到 0.62 后约 1/6.6，
	// 仍有根暗尖亮的层次，但不再是一截黑。
	float thin = smoothstep(0.15, 1.0, v_height);
	vec3 through = base * translucency_tint * translucency * v_backlight * (0.62 + 0.38 * thin);

	ALBEDO = base;
	ROUGHNESS = 0.78;
	METALLIC = 0.0;
	SPECULAR = 0.2;
	// 透射光加在自发光里，与水下实体的焦散 / 头灯同一通道。
	// through 里已经乘过一次 base，这里**不能再乘**：叶身线性值只有约 0.06，
	// 再乘一次等于 base²，透光会被压到零，逆光时叶片不会亮。
	EMISSION = uw_emission(base, n_w) + through * sun_strength;
}
