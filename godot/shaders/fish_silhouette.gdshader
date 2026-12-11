shader_type spatial;
// 钓点区域水下黑影专用材质：海底鱼模型（sea_fish.fbx）+ 纯色剪影 + GPU 摆尾。
//
// 为什么不直接用 fish_swim.gdshader：那份是海底彩色鱼群用的（吃引擎光照 + 水下焦散 +
// 头灯 + 屏幕水雾）。钓点黑影要的是「水面下一团会摆尾的深色暗影」，颜色必须全去掉 ——
// 用户 2026-12-10 要求「做成水下的鱼的黑影」，彩色就读成「看得见鱼」而不是影子。
//
// ⚠️ 必须**不透明**（不写 ALPHA + depth_draw_opaque）：水面 shader（water.gdshader）是
// blend_mix + depth_draw_never + render_priority 2，读屏幕与深度纹理做折射与逐通道吸收。
// 透明物体不写深度 → 水面读到的深度图里没有它 → 当成「水下空白」整片抹掉。
// 不透明后影子先写深度，再被水面的折射与吸收按真实深度压成「水下的深色」。
// 沉到 3–5 m 之后仍可见：water.tres 的 absorption = (0.106, 0.065, 0.038)，
// 5 m 处逐通道透过率 R 0.59 / G 0.72 / B 0.83。

// 摆尾曲线与 fish_swim.gdshader / tools/blender/underwater_fish/build_fish.py 同名同值：
//   lateral(s,t) = amp × s^envelope × sin(2π(cycles×t/T − k×s))
// 脊椎参数 s 存在 UV.x（与 FBX 蒙皮权重同源），所以动画口径不会和骨骼分叉。

render_mode unshaded, cull_disabled, depth_draw_opaque;

// ---- 剪影色 ----
// 与 fishing_shadow.SHADOW_COLOR / fish_school_visual.SHADOW_COLOR 同值：
// 钓点里游的黑影和咬钩时游来的那条影子必须读成同一种东西。
uniform vec3 silhouette_color : source_color = vec3(0.039, 0.153, 0.192);

// ---- 游动曲线（与 build_fish.py 的 SWIM_PROFILES 同名同值）----
uniform float swim_cycles = 2.0;        // 每个循环摆尾次数
uniform float swim_period = 1.0;        // 循环时长（秒）
uniform float swim_amp = 0.075;         // 尾端摆幅（米，网格体长 1 m）
uniform float swim_wavenumber = 0.85;   // 沿体轴的波数
uniform float swim_envelope_power = 1.8;
uniform float bob_amp = 0.012;          // 整体上下起伏（米）
uniform float bob_cycles = 1.0;

// ---- 每条鱼自己的时钟 ----
// 用 instance uniform 而不是「逐条一份材质」：16 个钓点 × 3–6 条鱼会建出近百份材质，
// 而它们只是相位不同。逐实例给参数，全群共用同一份材质（与 mesh_builder.gd /
// sunny_palette.gdshader 同一套 instance_index 约定）。
instance uniform float phase : instance_index(0) = 0.0;
instance uniform float rate : instance_index(1) = 1.0;

void vertex() {
	float spine = UV.x;
	float t = TIME * rate + phase * swim_period;

	// 1) 侧向摆尾：绕竖轴的横向位移，越靠尾部越大，头部几乎不动。
	float envelope = pow(max(spine, 0.0), swim_envelope_power);
	float wave = sin(6.2831853 * (swim_cycles * t / swim_period - swim_wavenumber * spine));
	float lateral = swim_amp * envelope * wave;
	// 摆尾会让身体略微缩短，保持体长不因位移而拉伸。
	float shorten = 0.5 * lateral * lateral;

	// 2) 整体起伏：与摆尾不同周期，一群鱼才不会整齐划一。
	float bob = bob_amp * sin(6.2831853 * bob_cycles * t / swim_period);

	// 3) 头部反向补偿：真鱼摆尾时头会略微反向偏，剪影更活。
	float head_counter = -0.18 * swim_amp * envelope * wave;

	VERTEX.x += lateral + head_counter;
	VERTEX.z += shorten;
	VERTEX.y += bob;
}

void fragment() {
	// 只给颜色：不吃光照、不给花色、不画眼睛 —— 读作影子而不是真鱼。
	ALBEDO = silhouette_color;
}
