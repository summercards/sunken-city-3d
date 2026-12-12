extends SceneTree
## 一次性构建：生成家园海底的鱼群路径场景。
##
## ⚠️ 重新运行会覆盖 `scenes/underwater/sunroom_region/fish_paths.tscn`，
## 用户在编辑器里手调过的路径点会被冲掉。路径是「可自由编辑」的设计，
## 所以这个脚本只在首次投放时跑，之后改路径请直接在编辑器里拖。
##
## 路径坐标的依据（全部来自实测，不是猜的）：
##   · 上层水柱 y=30..96 中心 ±88 m 开阔（只有外圈 tall 塔到 y=100.9、阳光房基座 y=44..51）。
##   · 街区里每条折线都用「球扫掠」解出了通畅的 y 区间。
##   · 写完后再用 tools/_probe_fish_sweep.gd 对**场景里真实的曲线**扫掠复核。
##   · 改城市布局后必须重跑：`_probe_fish_sweep.gd` 复核被挡情况，
##     被挡就重跑 `_probe_fish_solve_routes.gd` 求解器。

const OUT := "res://scenes/underwater/sunroom_region/fish_paths.tscn"
const EMITTER := "res://src/diving/fish_path_emitter.gd"

## 每条路径：points = [位置, 入手柄, 出手柄]（世界坐标）；
## 其余字段原样写进发射器的导出属性。
##
## ⚠️ DeepColumn / MainStreet / CrossStreet / NorthLoop 的控制点**不是手摆的**，
## 是 `tools/_probe_fish_solve_routes.gd` 用栅格 A* 在真实碰撞体上解出来的：
## 最初定路线时的扫掠跑在 headless 的**错误碰撞体**上（MultiMesh 读回恒等 → 阳光房基座
## 碰撞体丢光旋转/缩放），修好之后重扫，八条里有四条被挡。改城市布局后要重跑求解器。
##
## ---------------------------------------------------------------- 12-10 第二轮扩充
## 用户要「种类多一些，主要是色彩和大小，还有范围大小，可以在海底多布置一些」。
## 8 条 → 20 条，170 条鱼 → 421 条，6 鱼种 → 17 鱼种全覆盖（体长跨度 0.13–1.16 m）。
##
## ---------------------------------------------------------------- 12-10 第三轮：大群
## 用户要「鱼群可以有一部分是非常多的那种，可以更加大胆一些」「多一些」。
## **20 条 → 22 条，421 条 → 1241 条**（实测，见本文件末尾的打印）。
##
## **新增第五档「巨群」（单群 40 条）**。参数不是估的，是两支探针实测出来的：
##   · `tools/_probe_school_capacity.gd`：逐鱼种扫「单群规模 × 群内半径 × 拉伸」，
##     读 `school_overlaps`（SAT 间距判据能否全部满足）**并**量群内平均最近邻
##     （成群度判据 < 3 体长）—— 两侧夹出来的才是可行**窗口**：
##     只扫 SAT 下界会做出「不穿插但散成一片」的大群，那不是鱼群。
##     **单群容量随体长剧烈变化**：0.13–0.26 m 的小鱼 120 条单群只要 0.45–1.0 m 半径；
##     0.42 m 的蓝吊要 1.6 m；1.16 m 的银鲹王 4.4 m 也只放得下 24 条 ——
##     **结大群的是小鱼**，这正合真实生态。
##     半径给小了不报错，而是让 `school_overlaps` 变正 = 鱼穿插了。
##   · `tools/_probe_fish_cost.gd`：每条鱼 `sample()` 约 1.7–2.1 µs。1241 条实测
##     2.12 ms/帧（占 60 FPS 帧预算 12.7%），按 3.0 ms 的鱼群预算可养约 1757 条，
##     留 30% 余量。
##
## **群内拉伸（`school_stretch`）是这一轮的关键**：真实鱼群是沿行进方向的长流而不是球。
## 拉伸只放大体长轴分量、横向 / 竖向不变，所以**群不变宽** —— 窄巷里放不下球形大群，
## 但放得下一条长流。街区层「多一些」全靠它：`spread_width` 一律不动
## （改它等于改扫掠半径，路线要重解），只加 `count` 与 `school_stretch`。
## 沿行进方向的偏移是按**弧长**实现的（`ahead = along + lane.z × extent.z`），
## 群尾仍在已扫掠验过的曲线上，所以拉伸不会把鱼送进墙里（发卡弯除外）。
##
## **暖色鱼只放浅层**：红光在水里被吸收得最狠，y < 0 的街区层放红 / 玫红 / 橙会被洗成暗褐。
## 浅层（y 72–92）100% 开阔，适合暖色与结大群；街区层只放蓝 / 绿 / 银 / 深色。
##
## ---------------------------------------------------------------- 12-11 第四轮：散兵层
## 用户要「鱼群的感受也要跟图片中一样。多，然后范围大，并且交错，不会现在这么密度高」。
## **1241 → 1407 条**（22 条路线不变）。五条浅层路线从「3–4 群 × 40 条」改成
## 「15–24 群 × 8 条 + 群心沿路径铺开」。
## ⚠️ 做法**不是**把 `school_radius` 调大去「降密度」—— 那会让群内最近邻超 3 体长、
## 成群判据红，实拍读成「零散几条鱼」（这一轮踩过）。正确做法是**换拓扑**：
## 群内保持紧凑（保住成群判据与真实生态）+ 群规模减半 + 群数翻倍 + 群心沿路径铺开。
## 画面上「密度低」是**群与群之间**的密度低，不是群内的密度低。
## 新增发射器属性 `school_layout` / `school_layout_jitter`（见 `fish_path_emitter.gd`）。
##
## ---------------------------------------------------------------- 12-11 第五轮：中段水柱
## **22 条 → 25 条，1407 → 1967 条**。加 MidwaterShoal / CanopyDrift / UpperColumn 三条。
## ⚠️⚠️ 这一轮解决的是第四轮**没解决**的问题：`tools/_probe_fish_column.gd` 实测
## 从海床仰视时视野里的鱼按距离是 **8 / 0 / 14 / 934 / 0**（0–10 / 10–30 / 30–60 /
## 60–120 / 120+ m）—— 鱼在垂直方向上分成互不相连的两团（街区层 251 条、浅层 996 条），
## **中间 64 m 的水柱只有 168 条**。参考图 C 是「从海藻林里向上仰视，鱼在各个深度
## 层叠交错」，缺的正是这一段。详见本文件末尾三条路线的注释。
const ROUTES := [
	{
		"name": "EntryRing",
		"note": "绕入水点正下方的小环：玩家一跳下来就有一群鱼从身边游过",
		"points": [
			[Vector3(7, 92.6, -9), Vector3.ZERO, Vector3(8, 0, 0)],
			[Vector3(21, 93.4, 5), Vector3(0, 0.4, -8), Vector3(0, -0.4, 8)],
			[Vector3(7, 92.0, 19), Vector3(8, 0, 0), Vector3(-8, 0, 0)],
			[Vector3(-7, 92.8, 5), Vector3(0, -0.4, 8), Vector3(0, 0.4, -8)],
			[Vector3(7, 92.6, -9), Vector3(-8, 0, 0), Vector3.ZERO],
		],
		"species": "amber_damselfish", "count": 44, "loop": true,
		"spread_width": 2.4, "spread_height": 1.2, "spread_length": 6.0,
		"speed": 0.9, "seed_value": 3683,
		# 第三轮：2 群 × 22 条。0.34 m 的琥珀雀鲷单群 40 条在拉伸 2.5 下要 0.80 m，
		# 1.1 m / 拉伸 1.5 留足余量。spread_width 不动（改了要重解路线）。
		"school_size": 22, "school_radius": 1.1, "school_stretch": 1.5,
	},
	{
		"name": "ShallowDrift",
		"note": "水面下约 10 m 的大环线：浅水层里远远绕行的一群",
		"points": [
			[Vector3(47, 91.6, 0), Vector3.ZERO, Vector3(0, 0, 22)],
			[Vector3(7, 93.0, 40), Vector3(22, 0, 0), Vector3(-22, 0, 0)],
			[Vector3(-33, 91.6, 0), Vector3(0, 0, 22), Vector3(0, 0, -22)],
			[Vector3(7, 90.2, -40), Vector3(-22, 0, 0), Vector3(22, 0, 0)],
			[Vector3(47, 91.6, 0), Vector3(0, 0, -22), Vector3.ZERO],
		],
		"species": "silver_fusilier", "count": 80, "loop": true,
		"spread_width": 3.0, "spread_height": 1.4, "spread_length": 7.0,
		"speed": 1.1, "seed_value": 3700,
		# 第三轮：0.38 m 的银梅鲷单群 80 条在拉伸 2.5 下要 1.30 m（实测 1.3 体长）。
		# 4 群 × 20 条、半径 1.4、拉伸 2.0。银梅鲷本来就是结大群的鱼。
		"school_size": 20, "school_radius": 1.4, "school_stretch": 2.0,
	},
	{
		"name": "MidwaterSway",
		"note": "水面下约 40 m 的 S 形长线：下潜途中段的陪伴群",
		"points": [
			[Vector3(58, 61.6, -38), Vector3.ZERO, Vector3(-12, 2, 8)],
			[Vector3(28, 64.5, -10), Vector3(12, 0, -6), Vector3(-12, 0, 6)],
			[Vector3(-4, 61.0, 12), Vector3(12, 0, 0), Vector3(-12, 0, 0)],
			[Vector3(-34, 58.5, -6), Vector3(10, 0, 6), Vector3(-10, 0, -6)],
			[Vector3(-56, 61.6, -32), Vector3(6, 0, 10), Vector3(6, 0, -10)],
			[Vector3(-28, 65.0, -56), Vector3(-10, 0, 0), Vector3(12, 0, 0)],
			[Vector3(12, 62.0, -50), Vector3(-12, 0, -4), Vector3(12, 0, -4)],
			[Vector3(44, 60.0, -62), Vector3(-10, 0, 4), Vector3.ZERO],
		],
		"species": "blue_tang", "count": 56, "loop": true,
		"spread_width": 3.4, "spread_height": 1.6, "spread_length": 8.0,
		"speed": 1.3, "seed_value": 3717,
		# 第三轮：4 群 × 14 条。0.42 m 的蓝吊单群 40 条在拉伸 2.5 下要 1.00 m，
		# 1.5 m / 拉伸 2.0 留足余量。
		"school_size": 14, "school_radius": 1.5, "school_stretch": 2.0,
	},
	{
		"name": "DeepColumn",
		"note": "水面下约 70 m 的大环线：绕开基座支撑柱，在城市上方那一层巡游",
		"points": [
			[Vector3(0.0, 31.0, -40.0), Vector3(-9.3, 0.0, 0.0), Vector3(9.3, 0.0, 0.0)],
			[Vector3(28.0, 31.0, -28.0), Vector3(-5.0, 0.0, -3.2), Vector3(5.0, 0.0, 3.2)],
			[Vector3(30.0, 31.0, -21.0), Vector3(-1.5, 0.0, -2.5), Vector3(1.5, 0.0, 2.5)],
			[Vector3(37.0, 31.0, -13.0), Vector3(-1.3, 0.0, -2.8), Vector3(1.3, 0.0, 2.8)],
			[Vector3(38.0, 31.0, -4.0), Vector3(-0.5, 0.0, -2.0), Vector3(0.5, 0.0, 2.0)],
			[Vector3(40.0, 31.0, -1.0), Vector3(-0.3, 0.0, -2.7), Vector3(0.3, 0.0, 2.7)],
			[Vector3(40.0, 31.0, 12.0), Vector3(0.3, 0.0, -2.7), Vector3(-0.3, 0.0, 2.7)],
			[Vector3(38.0, 31.0, 15.0), Vector3(0.5, 0.0, -2.5), Vector3(-0.5, 0.0, 2.5)],
			[Vector3(37.0, 31.0, 27.0), Vector3(1.5, 0.0, -3.2), Vector3(-1.5, 0.0, 3.2)],
			[Vector3(29.0, 31.0, 34.0), Vector3(4.0, 0.0, -1.2), Vector3(-4.0, 0.0, 1.2)],
			[Vector3(13.0, 31.0, 34.0), Vector3(4.7, 0.0, -1.0), Vector3(-4.7, 0.0, 1.0)],
			[Vector3(1.0, 31.0, 40.0), Vector3(3.3, 0.0, -0.7), Vector3(-3.3, 0.0, 0.7)],
			[Vector3(-7.0, 31.0, 38.0), Vector3(4.8, 0.0, 2.0), Vector3(-4.8, 0.0, -2.0)],
			[Vector3(-28.0, 31.0, 28.0), Vector3(3.8, 0.0, 2.8), Vector3(-3.8, 0.0, -2.8)],
			[Vector3(-30.0, 31.0, 21.0), Vector3(2.0, 0.0, 4.5), Vector3(-2.0, 0.0, -4.5)],
			[Vector3(-40.0, 31.0, 1.0), Vector3(1.3, 0.0, 4.7), Vector3(-1.3, 0.0, -4.7)],
			[Vector3(-38.0, 31.0, -7.0), Vector3(-2.0, 0.0, 4.8), Vector3(2.0, 0.0, -4.8)],
			[Vector3(-28.0, 31.0, -28.0), Vector3(-6.3, 0.0, 5.5), Vector3(6.3, 0.0, -5.5)],
			[Vector3(0.0, 31.0, -40.0), Vector3(-6.3, 0.0, 5.5), Vector3(9.3, 0.0, 0.0)],
		],
		"species": "midnight_barracuda", "count": 16, "loop": true,
		"spread_width": 3.2, "spread_height": 1.6, "spread_length": 8.0,
		"speed": 1.2, "seed_value": 3734,
		"school_size": 4, "school_radius": 2.00, "school_stretch": 1.0, "school_spacing": 1.5,
		"size_jitter": 0.10,
	},
	{
		"name": "MainStreet",
		"note": "上层主街：从北向南穿过街心，一次性穿街（两端淡入淡出）",
		"points": [
			[Vector3(8.0, -8.0, -50.0), Vector3.ZERO, Vector3(0.0, 0.0, 3.3)],
			[Vector3(8.0, -8.0, -30.0), Vector3(2.3, 0.0, -5.7), Vector3(-2.3, 0.0, 5.7)],
			[Vector3(-6.0, -8.0, -16.0), Vector3(2.3, 0.0, -2.8), Vector3(-2.3, 0.0, 2.8)],
			[Vector3(-6.0, -8.0, -13.0), Vector3(0.7, 0.0, -1.3), Vector3(-0.7, 0.0, 1.3)],
			[Vector3(-10.0, -8.0, -8.0), Vector3(0.7, 0.0, -5.0), Vector3(-0.7, 0.0, 5.0)],
			[Vector3(-10.0, -8.0, 17.0), Vector3(-0.2, 0.0, -5.2), Vector3(0.2, 0.0, 5.2)],
			[Vector3(-9.0, -8.0, 23.0), Vector3(-1.8, 0.0, -2.8), Vector3(1.8, 0.0, 2.8)],
			[Vector3(1.0, -8.0, 34.0), Vector3(-3.0, 0.0, -4.8), Vector3(3.0, 0.0, 4.8)],
			[Vector3(9.0, -8.0, 52.0), Vector3(-1.3, 0.0, -3.0), Vector3.ZERO],
		],
		"species": "ocean_angelfish", "count": 96, "loop": false,
		"spread_width": 1.8, "spread_height": 1.0, "spread_length": 5.0,
		"speed": 0.9, "seed_value": 3751,
		"school_size": 6, "school_radius": 0.90, "school_stretch": 1.5,
		"school_layout": 1, "school_layout_jitter": 0.35,
	},
	{
		"name": "LowerStreet",
		"note": "下层街道：贴近路面的一群，在珊瑚与海草之间穿过",
		"points": [
			[Vector3(-52, -18.0, -52), Vector3.ZERO, Vector3(0, 0.4, 8)],
			[Vector3(-50, -17.4, -28), Vector3(0, 0, -8), Vector3(0, 0, 8)],
			[Vector3(-53, -18.8, -4), Vector3(0, 0, -8), Vector3(0, 0, 8)],
			[Vector3(-51, -17.8, 18), Vector3(0, 0, -8), Vector3(0, 0, 6)],
			[Vector3(-52, -18.0, 28), Vector3(0, 0, -6), Vector3.ZERO],
		],
		"species": "clown_reef", "count": 90, "loop": false,
		"spread_width": 1.8, "spread_height": 1.0, "spread_length": 5.0,
		"speed": 0.7, "seed_value": 3768,
		"school_size": 6, "school_radius": 0.90, "school_stretch": 1.5,
		"school_layout": 1, "school_layout_jitter": 0.35,
	},
	{
		"name": "CrossStreet",
		"note": "横向短街：一条东西向的直街（求解器在四组航点里挑了最短的 40.7 m）",
		"points": [
			[Vector3(30.0, -10.0, -24.0), Vector3.ZERO, Vector3(-0.5, 0.0, -0.3)],
			[Vector3(27.0, -10.0, -26.0), Vector3(5.7, 0.0, 0.3), Vector3(-5.7, 0.0, -0.3)],
			[Vector3(-4.0, -10.0, -26.0), Vector3(5.5, 0.0, -0.3), Vector3(-5.5, 0.0, 0.3)],
			[Vector3(-6.0, -10.0, -24.0), Vector3(0.3, 0.0, -0.3), Vector3.ZERO],
		],
		"species": "mint_chromis", "count": 64, "loop": false,
		"spread_width": 1.6, "spread_height": 0.9, "spread_length": 4.0,
		"speed": 0.6, "seed_value": 3785,
		# ⚠️ 第六轮：`school_size` 16 → 6 后 r0.80 实测 2.95 体长（判据 < 3.0）——
		# 没翻红但**只差 0.05**，随机序列一变就红。降到 r0.70（实测 2.58）留余量。
		"school_size": 6, "school_radius": 0.70, "school_stretch": 1.5,
		"school_layout": 1, "school_layout_jitter": 0.35,
	},
	{
		"name": "NorthLoop",
		"note": "南侧街区的小环线：绕着一栋楼转圈的一小群",
		"points": [
			[Vector3(8.0, -8.0, 29.0), Vector3(-1.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0)],
			[Vector3(13.0, -8.0, 31.0), Vector3(-2.0, 0.0, 0.0), Vector3(2.0, 0.0, 0.0)],
			[Vector3(20.0, -8.0, 29.0), Vector3(-1.5, 0.0, 0.0), Vector3(1.5, 0.0, 0.0)],
			[Vector3(22.0, -8.0, 31.0), Vector3(-1.7, 0.0, -0.3), Vector3(1.7, 0.0, 0.3)],
			[Vector3(30.0, -8.0, 31.0), Vector3(-2.2, 0.0, 0.7), Vector3(2.2, 0.0, -0.7)],
			[Vector3(35.0, -8.0, 27.0), Vector3(-1.0, 0.0, 1.2), Vector3(1.0, 0.0, -1.2)],
			[Vector3(36.0, -8.0, 24.0), Vector3(-0.2, 0.0, -2.2), Vector3(0.2, 0.0, 2.2)],
			[Vector3(36.0, -8.0, 40.0), Vector3(4.0, 0.0, -2.7), Vector3(-4.0, 0.0, 2.7)],
			[Vector3(12.0, -8.0, 40.0), Vector3(4.7, 0.0, -0.3), Vector3(-4.7, 0.0, 0.3)],
			[Vector3(8.0, -8.0, 42.0), Vector3(2.7, 0.0, 1.3), Vector3(-2.7, 0.0, -1.3)],
			[Vector3(-4.0, -8.0, 32.0), Vector3(2.7, 0.0, 1.7), Vector3(-2.7, 0.0, -1.7)],
			[Vector3(-8.0, -8.0, 32.0), Vector3(0.7, 0.0, 2.0), Vector3(-0.7, 0.0, -2.0)],
			[Vector3(-8.0, -8.0, 20.0), Vector3(0.0, 0.0, 1.3), Vector3(0.0, 0.0, -1.3)],
			[Vector3(-8.0, -8.0, 24.0), Vector3(-0.8, 0.0, -1.5), Vector3(0.8, 0.0, 1.5)],
			[Vector3(-3.0, -8.0, 29.0), Vector3(-2.2, 0.0, -1.2), Vector3(2.2, 0.0, 1.2)],
			[Vector3(5.0, -8.0, 31.0), Vector3(-1.7, 0.0, -0.3), Vector3(1.7, 0.0, 0.3)],
			[Vector3(7.0, -8.0, 31.0), Vector3(-0.5, 0.0, 0.3), Vector3(0.5, 0.0, -0.3)],
			[Vector3(8.0, -8.0, 29.0), Vector3(-0.5, 0.0, 0.3), Vector3(1.0, 0.0, 0.0)],
		],
		"species": "violet_anthias", "count": 120, "loop": true,
		"spread_width": 1.6, "spread_height": 0.9, "spread_length": 4.0,
		"speed": 0.8, "seed_value": 3802,
		# ⚠️ 第六轮实验（2026-12-11）：count 36 → 120、群规模 18 → 6、沿路径铺开。
		# 依据是 `tools/_probe_fish_visible.gd` 的实测 —— 那支探针带**可见性模型**
		# （像素尺寸 × 雾透过率 × 遮挡），量出玩家视野里「读得出是鱼」的只有 0–39 条、
		# 画面占用率 0–7.6%。而 NorthLoop 是「海床街心 · 平视西」机位下唯一 36 条
		# 全部读得出的路线 —— 鱼就在玩家身边 10–20 m。
		# ⚠️ 这是**实验**，不是定案：先看可见性读数涨不涨，再决定要不要推广到其余 7 条街道路线。
		"school_size": 6, "school_radius": 0.90, "school_stretch": 1.5,
		"school_layout": 1, "school_layout_jitter": 0.35,
	},

	# ================================================================= 12-10 新增 9 条
	# 浅层（y 72–92）：_probe_fish_space.gd 实测 100% 净空，可以放心手摆大环线。
	# 暖色鱼种与结大群的鱼种都放在这里 —— 红光在浅层还没被吸收掉。

	{
		"name": "SunsetShoal",
		"note": "浅层大群：落日蝶鱼结成一条长鱼流，绕着入水点外圈缓缓盘旋",
		"points": [
			[Vector3(34, 84.0, -6), Vector3.ZERO, Vector3(0, 0, 26)],
			[Vector3(0, 86.0, 34), Vector3(22, 0, 0), Vector3(-22, 0, 0)],
			[Vector3(-34, 84.0, 0), Vector3(0, 0, 22), Vector3(0, 0, -22)],
			[Vector3(-2, 82.4, -36), Vector3(-20, 0, 0), Vector3(20, 0, 0)],
			[Vector3(34, 84.0, -6), Vector3(0, 0, -26), Vector3.ZERO],
		],
		"species": "sunset_butterfly", "count": 128, "loop": true,
		"spread_width": 6.0, "spread_height": 6.0, "spread_length": 9.0,
		"speed": 0.8, "seed_value": 4101,
		# 第四轮：6 群 × 16 条 → 16 群 × 8 条，铺开布局。
		# ⚠️ 半径**不是**取合成探针窗口的最松端 —— `_probe_fish_scatter.gd` 扫的是
		# 「8 群 × 8 条」的合成场景，正式场景是 16 群、随机序列不同，
		# 按那个窗口取 r1.00 实测**群0 = 3.5 体长**（超 3.0 判据）。
		# 改用 `tools/_probe_fish_safe_radius.gd` 在**正式场景**上逐群扫：
		# r1.30→4.53✗  r1.15→4.01✗  r1.00→3.49✗  r0.90→2.84✓  → 安全半径 r0.90。
		"school_size": 8, "school_radius": 0.90, "school_spacing": 1.4,
		"school_stretch": 1.0,
		"school_layout": 1, "school_layout_jitter": 0.35,
	},
	{
		"name": "RoseCloud",
		"note": "浅层迷你群：玫红小鲷一小撮一小撮地飘，数量多、群小、群与群离得远",
		"points": [
			[Vector3(-20, 79.0, -22), Vector3.ZERO, Vector3(0, 0, 16)],
			[Vector3(-44, 81.0, 8), Vector3(0, 0, 18), Vector3(0, 0, -18)],
			[Vector3(-22, 78.4, 36), Vector3(-14, 0, 0), Vector3(14, 0, 0)],
			[Vector3(6, 80.2, 20), Vector3(12, 0, 10), Vector3(-12, 0, -10)],
			[Vector3(-2, 79.4, -14), Vector3(10, 0, 10), Vector3(-10, 0, -10)],
			[Vector3(-20, 79.0, -22), Vector3(0, 0, -8), Vector3.ZERO],
		],
		"species": "rose_sprite", "count": 168, "loop": true,
		"spread_width": 7.0, "spread_height": 6.0, "spread_length": 14.0,
		"speed": 0.5, "seed_value": 4118,
		# 第四轮：15 群 × 8 条 → 21 群 × 8 条，铺开布局。
		# 实拍基线里这是「抱成小球」最严重的一条：15 个小球、每个跨度只有 0.8 m，
		# 群与群之间全是空水。
		# ⚠️ 半径同样按**正式场景实测**收：合成探针窗口给 r0.80，正式场景 21 群实测
		# r0.80→3.35✗  r0.70→2.72✓（`_probe_fish_safe_radius.gd`）→ 取 r0.70。
		"school_size": 8, "school_radius": 0.70, "school_spacing": 1.6,
		"school_layout": 1, "school_layout_jitter": 0.35,
		"size_jitter": 0.08,
	},
	{
		"name": "CrimsonPass",
		"note": "浅层深红笛鲷：从阳光房外侧斜穿而过的一群，红色在浅水里最显眼",
		"points": [
			[Vector3(52, 88.0, -30), Vector3.ZERO, Vector3(-14, 0, 12)],
			[Vector3(22, 89.6, -4), Vector3(12, 0, -10), Vector3(-12, 0, 10)],
			[Vector3(-8, 88.4, 22), Vector3(12, 0, 0), Vector3(-12, 0, 0)],
			[Vector3(-38, 87.0, 40), Vector3(12, 0, -6), Vector3.ZERO],
		],
		"species": "crimson_snapper", "count": 40, "loop": false,
		"spread_width": 2.6, "spread_height": 1.4, "spread_length": 7.0,
		"speed": 1.0, "seed_value": 4135,
		# 第三轮：0.46 m 的圆胖笛鲷单群 40 条在拉伸 2.5 下要 1.30 m（实测 1.4 体长）。
		# 2 群 × 20 条、半径 1.5、拉伸 2.0 —— spread_width 不动（改了要重解路线）。
		"school_size": 20, "school_radius": 1.5, "school_stretch": 2.0,
	},
	{
		"name": "KingfishTide",
		"note": "浅层最大的一群：1.16 m 的银鲹王结成大群，绕着最外圈巡游，给远景一个「大鱼」的尺度",
		"points": [
			[Vector3(48, 72.0, -44), Vector3.ZERO, Vector3(-10, 0, 22)],
			[Vector3(0, 73.6, -12), Vector3(24, 0, 0), Vector3(-24, 0, 0)],
			[Vector3(-46, 72.4, -40), Vector3(-6, 0, 20), Vector3(6, 0, -20)],
			[Vector3(-20, 74.0, -64), Vector3(-18, 0, 0), Vector3(18, 0, 0)],
			[Vector3(30, 73.0, -62), Vector3(14, 0, -6), Vector3(-14, 0, 6)],
			[Vector3(48, 72.0, -44), Vector3(-12, 0, 10), Vector3.ZERO],
		],
		"species": "silver_kingfish", "count": 12, "loop": true,
		"spread_width": 4.4, "spread_height": 2.2, "spread_length": 11.0,
		"speed": 1.5, "seed_value": 4152,
		"school_size": 6, "school_radius": 2.60, "school_stretch": 1.0, "school_spacing": 1.6,
		"size_jitter": 0.10,
	},

	# ---- 中层两条：求解器在真实碰撞体上解出来的（被挡 0 处）----
	# 航点取自 _probe_fish_space.gd：y=22 净空 70%、y=6 净空 69%，中央被基座挡住 → 走外圈环。
	{
		"name": "JadeRing",
		"note": "中层大环：0.68 m 的翠玉鲹绕开基座支撑柱，在城市上方那一层拉成一条长流",
		"points": [
			[Vector3(0.0, 22.0, -48.0), Vector3(-7.7, 0.0, 1.3), Vector3(7.7, 0.0, -1.3)],
			[Vector3(29.0, 22.0, -48.0), Vector3(-7.7, 0.0, -1.3), Vector3(7.7, 0.0, 1.3)],
			[Vector3(46.0, 22.0, -40.0), Vector3(-2.8, 0.0, -6.3), Vector3(2.8, 0.0, 6.3)],
			[Vector3(46.0, 22.0, -10.0), Vector3(-0.8, 0.0, -6.7), Vector3(0.8, 0.0, 6.7)],
			[Vector3(51.0, 22.0, 0.0), Vector3(-0.7, 0.0, -7.0), Vector3(0.7, 0.0, 7.0)],
			[Vector3(50.0, 22.0, 32.0), Vector3(0.8, 0.0, -6.7), Vector3(-0.8, 0.0, 6.7)],
			[Vector3(46.0, 22.0, 40.0), Vector3(5.5, 0.0, -1.3), Vector3(-5.5, 0.0, 1.3)],
			[Vector3(17.0, 22.0, 40.0), Vector3(7.5, 0.0, -1.3), Vector3(-7.5, 0.0, 1.3)],
			[Vector3(1.0, 22.0, 48.0), Vector3(7.7, 0.0, -1.3), Vector3(-7.7, 0.0, 1.3)],
			[Vector3(-29.0, 22.0, 48.0), Vector3(7.8, 0.0, 1.3), Vector3(-7.8, 0.0, -1.3)],
			[Vector3(-46.0, 22.0, 40.0), Vector3(2.8, 0.0, 5.8), Vector3(-2.8, 0.0, -5.8)],
			[Vector3(-46.0, 22.0, 13.0), Vector3(1.0, 0.0, 6.7), Vector3(-1.0, 0.0, -6.7)],
			[Vector3(-52.0, 22.0, 0.0), Vector3(0.7, 0.0, 7.5), Vector3(-0.7, 0.0, -7.5)],
			[Vector3(-50.0, 22.0, -32.0), Vector3(-1.0, 0.0, 6.7), Vector3(1.0, 0.0, -6.7)],
			[Vector3(-46.0, 22.0, -40.0), Vector3(-5.5, 0.0, 1.3), Vector3(5.5, 0.0, -1.3)],
			[Vector3(-17.0, 22.0, -40.0), Vector3(-7.7, 0.0, 1.3), Vector3(7.7, 0.0, -1.3)],
			[Vector3(0.0, 22.0, -48.0), Vector3(-7.7, 0.0, 1.3), Vector3(7.7, 0.0, -1.3)],
		],
		"species": "jade_trevally", "count": 48, "loop": true,
		"spread_width": 2.6, "spread_height": 1.6, "spread_length": 9.0,
		"speed": 1.4, "seed_value": 4169,
		"school_size": 12, "school_radius": 1.90, "school_stretch": 2.0, "school_spacing": 1.5,
	},
	{
		"name": "EmeraldCanopy",
		"note": "街区上方一层：翠绿隆头鱼贴着楼顶外沿绕行，绿色在深水里最耐看",
		"points": [
			[Vector3(-40.0, 6.0, -50.0), Vector3(-4.0, 0.0, 4.0), Vector3(4.0, 0.0, -4.0)],
			[Vector3(-27.0, 6.0, -50.0), Vector3(-2.5, 0.0, 0.3), Vector3(2.5, 0.0, -0.3)],
			[Vector3(-25.0, 6.0, -52.0), Vector3(-10.5, 0.0, 0.3), Vector3(10.5, 0.0, -0.3)],
			[Vector3(36.0, 6.0, -52.0), Vector3(-11.7, 0.0, -0.8), Vector3(11.7, 0.0, 0.8)],
			[Vector3(45.0, 6.0, -47.0), Vector3(-2.0, 0.0, -0.8), Vector3(2.0, 0.0, 0.8)],
			[Vector3(48.0, 6.0, -47.0), Vector3(-1.0, 0.0, -0.5), Vector3(1.0, 0.0, 0.5)],
			[Vector3(51.0, 6.0, -44.0), Vector3(-0.7, 0.0, -6.2), Vector3(0.7, 0.0, 6.2)],
			[Vector3(52.0, 6.0, -10.0), Vector3(0.0, 0.0, -11.7), Vector3(0.0, 0.0, 11.7)],
			[Vector3(51.0, 6.0, 26.0), Vector3(1.0, 0.0, -7.7), Vector3(-1.0, 0.0, 7.7)],
			[Vector3(46.0, 6.0, 36.0), Vector3(5.0, 0.0, -1.7), Vector3(-5.0, 0.0, 1.7)],
			[Vector3(21.0, 6.0, 36.0), Vector3(7.7, 0.0, -1.7), Vector3(-7.7, 0.0, 1.7)],
			[Vector3(0.0, 6.0, 46.0), Vector3(3.8, 0.0, -1.2), Vector3(-3.8, 0.0, 1.2)],
			[Vector3(-2.0, 6.0, 43.0), Vector3(0.3, 0.0, 1.8), Vector3(-0.3, 0.0, -1.8)],
			[Vector3(-2.0, 6.0, 35.0), Vector3(0.5, 0.0, 1.8), Vector3(-0.5, 0.0, -1.8)],
			[Vector3(-5.0, 6.0, 32.0), Vector3(7.0, 0.0, 0.5), Vector3(-7.0, 0.0, -0.5)],
			[Vector3(-44.0, 6.0, 32.0), Vector3(7.2, 0.0, 0.3), Vector3(-7.2, 0.0, -0.3)],
			[Vector3(-48.0, 6.0, 30.0), Vector3(0.7, 0.0, 5.7), Vector3(-0.7, 0.0, -5.7)],
			[Vector3(-48.0, 6.0, -2.0), Vector3(0.7, 0.0, 6.5), Vector3(-0.7, 0.0, -6.5)],
			[Vector3(-52.0, 6.0, -9.0), Vector3(0.5, 0.0, 4.0), Vector3(-0.5, 0.0, -4.0)],
			[Vector3(-51.0, 6.0, -26.0), Vector3(-2.0, 0.0, 6.8), Vector3(2.0, 0.0, -6.8)],
			[Vector3(-40.0, 6.0, -50.0), Vector3(-4.0, 0.0, 4.0), Vector3(4.0, 0.0, -4.0)],
		],
		"species": "emerald_wrasse", "count": 48, "loop": true,
		"spread_width": 2.2, "spread_height": 1.3, "spread_length": 7.0,
		"speed": 1.0, "seed_value": 4186,
		"school_size": 12, "school_radius": 1.40, "school_stretch": 2.0,
	},

	# ---- 街区层三条：求解器解出来的（被挡 0 处）----
	# ⚠️ 最初给 TetraLane 挑的 (10,-46)→(10,30) 与 MainStreet 几乎重合、
	# 给 KingfishBroad 挑的 z=44 与 NorthLoop 同层重叠 —— 两条鱼群会叠在一起游。
	# 改用 _probe_fish_space.gd 打出的大块开阔地：y=-4 南侧 z 30..46、y=-17 南侧 z 34..46。
	{
		"name": "KingfishBroad",
		"note": "街区上方的宽街：银鲹王单群穿过南侧开阔地，街区层唯一的大鱼",
		"points": [
			[Vector3(48.0, -4.0, 40.0), Vector3(6.8, 0.0, 0.0), Vector3(-6.8, 0.0, 0.0)],
			[Vector3(7.0, -4.0, 40.0), Vector3(8.0, 0.0, 1.2), Vector3(-8.0, 0.0, -1.2)],
			[Vector3(0.0, -4.0, 33.0), Vector3(1.8, 0.0, 1.3), Vector3(-1.8, 0.0, -1.3)],
			[Vector3(-4.0, -4.0, 32.0), Vector3(4.3, 0.0, 0.0), Vector3(-4.3, 0.0, 0.0)],
			[Vector3(-26.0, -4.0, 33.0), Vector3(3.7, 0.0, -0.2), Vector3.ZERO],
		],
		"species": "silver_kingfish", "count": 5, "loop": false,
		"spread_width": 1.8, "spread_height": 1.0, "spread_length": 5.0,
		"speed": 1.2, "seed_value": 4203,
		"school_size": 5, "school_radius": 2.20, "school_stretch": 1.0, "school_spacing": 1.6,
		"size_jitter": 0.10,
	},
	{
		"name": "TetraLane",
		"note": "贴近路面的一窄条：蓝纹虾虎一小撮一小撮地贴着沙面穿行",
		"points": [
			[Vector3(-6.0, -17.0, 23.0), Vector3(0.5, 0.0, 0.3), Vector3(-0.5, 0.0, -0.3)],
			[Vector3(-9.0, -17.0, 21.0), Vector3(0.8, 0.0, 1.0), Vector3(-0.8, 0.0, -1.0)],
			[Vector3(-11.0, -17.0, 17.0), Vector3(4.2, 0.0, 0.7), Vector3(-4.2, 0.0, -0.7)],
			[Vector3(-34.0, -17.0, 17.0), Vector3(6.3, 0.0, -0.8), Vector3(-6.3, 0.0, 0.8)],
			[Vector3(-49.0, -17.0, 22.0), Vector3(3.2, 0.0, -1.3), Vector3(-3.2, 0.0, 1.3)],
			[Vector3(-53.0, -17.0, 25.0), Vector3(0.8, 0.0, -1.0), Vector3(-0.8, 0.0, 1.0)],
			[Vector3(-54.0, -17.0, 28.0), Vector3(0.2, 0.0, -0.5), Vector3.ZERO],
		],
		"species": "azure_goby", "count": 120, "loop": false,
		"spread_width": 0.9, "spread_height": 0.5, "spread_length": 5.0,
		"speed": 0.5, "seed_value": 4220,
		# ⚠️ 第六轮（2026-12-11）：`school_size` 15 → 6 之后半径**必须跟着缩** ——
		# `tools/_probe_fish_safe_radius.gd` 在正式场景逐群扫出：r0.60 → 群内最近邻
		# 3.59 体长 ✗（`_probe_fish_schools_density.gd` 判据 < 3.0，SEA-DIVE-R109），
		# r0.50 → 2.99 ✓、r0.45 → 2.46 ✓。取 r0.45：r0.50 只差 0.01 贴判据，
		# 随机序列一变就会翻红，而本轮 `count` 还在调。
		"school_size": 6, "school_radius": 0.45, "school_stretch": 1.5,
		"school_layout": 1, "school_layout_jitter": 0.35, "school_spacing": 1.6,
		"size_jitter": 0.08,
	},
	{
		"name": "AngelfishCourt",
		"note": "上层主街北段的岔路：蓝纹神仙鱼高身宽体，和主街那一群平行但错开一层",
		"points": [
			[Vector3(28.0, -8.0, -48.0), Vector3(1.2, 0.0, 0.2), Vector3(-1.2, 0.0, -0.2)],
			[Vector3(21.0, -8.0, -49.0), Vector3(1.7, 0.0, -0.3), Vector3(-1.7, 0.0, 0.3)],
			[Vector3(18.0, -8.0, -46.0), Vector3(0.7, 0.0, -2.5), Vector3(-0.7, 0.0, 2.5)],
			[Vector3(17.0, -8.0, -34.0), Vector3(-2.2, 0.0, -4.7), Vector3(2.2, 0.0, 4.7)],
			[Vector3(31.0, -8.0, -18.0), Vector3(-2.7, 0.0, -3.5), Vector3(2.7, 0.0, 3.5)],
			[Vector3(33.0, -8.0, -13.0), Vector3(-0.3, 0.0, -0.8), Vector3.ZERO],
		],
		"species": "ocean_angelfish", "count": 48, "loop": false,
		"spread_width": 1.4, "spread_height": 0.8, "spread_length": 4.0,
		"speed": 0.7, "seed_value": 4237,
		"school_size": 6, "school_radius": 0.90, "school_stretch": 1.5,
		"school_layout": 1, "school_layout_jitter": 0.35,
	},
	{
		"name": "GobyShallows",
		"note": "下层街道中段：蓝纹虾虎贴地一小群，和小丑鱼那条街错开",
		"points": [
			[Vector3(-9.0, -18.0, -37.0), Vector3(-0.2, 0.0, -3.0), Vector3(0.2, 0.0, 3.0)],
			[Vector3(-8.0, -18.0, -19.0), Vector3(0.5, 0.0, -3.8), Vector3(-0.5, 0.0, 3.8)],
			[Vector3(-12.0, -18.0, -14.0), Vector3(0.7, 0.0, -1.8), Vector3(-0.7, 0.0, 1.8)],
			[Vector3(-12.0, -18.0, -8.0), Vector3(0.0, 0.0, -1.0), Vector3.ZERO],
		],
		"species": "azure_goby", "count": 80, "loop": false,
		"spread_width": 1.2, "spread_height": 0.7, "spread_length": 5.0,
		"speed": 0.5, "seed_value": 4254,
		"school_size": 6, "school_radius": 0.50, "school_stretch": 1.5,
		"school_layout": 1, "school_layout_jitter": 0.35, "school_spacing": 1.6,
		"size_jitter": 0.08,
	},

	# ---- 12-10 补：暖色鱼种的浅层落点 ----
	# 探针量化出来的事实：暖色鱼在深水层会**整只读不出来** ——
	# 柠檬灯鱼放 y=-17 时色相漂移 120°（黄读成青）、金花鮨放 y=-8 时饱和度只剩 5%（读成灰）。
	# 所以暖色鱼种全部放浅层（y 72–92 实测 100% 净空），深水层只放冷色。
	{
		"name": "GoldReef",
		"note": "浅层东南角：金花鮨绕着一小圈缓缓转，黄配紫鳍在浅水里最亮",
		"points": [
			[Vector3(40, 76.0, 12), Vector3.ZERO, Vector3(0, 0, 14)],
			[Vector3(22, 77.2, 40), Vector3(12, 0, 0), Vector3(-12, 0, 0)],
			[Vector3(46, 76.4, 46), Vector3(-10, 0, 6), Vector3(10, 0, -6)],
			[Vector3(52, 75.6, 26), Vector3(0, 0, 12), Vector3(0, 0, -12)],
			[Vector3(40, 76.0, 12), Vector3(8, 0, -8), Vector3.ZERO],
		],
		"species": "gold_anthias", "count": 60, "loop": true,
		"spread_width": 2.8, "spread_height": 1.4, "spread_length": 7.0,
		"speed": 0.7, "seed_value": 4271,
		"school_size": 20, "school_radius": 1.00, "school_stretch": 2.0,
	},
	{
		"name": "LemonDart",
		"note": "浅层北侧：柠檬灯鱼一小撮一小撮地快速穿过，0.13 m 的小鱼在浅水里黄得发亮",
		"points": [
			[Vector3(-30, 80.0, -44), Vector3.ZERO, Vector3(16, 0, 0)],
			[Vector3(0, 81.4, -56), Vector3(14, 0, 4), Vector3(-14, 0, -4)],
			[Vector3(30, 80.6, -46), Vector3(0, 0, 10), Vector3(0, 0, -10)],
			[Vector3(2, 81.0, -38), Vector3(12, 0, -4), Vector3(-12, 0, 4)],
			[Vector3(-30, 80.0, -44), Vector3(10, 0, 6), Vector3.ZERO],
		],
		"species": "lemon_tetra", "count": 120, "loop": true,
		"spread_width": 6.0, "spread_height": 6.0, "spread_length": 10.0,
		"speed": 0.6, "seed_value": 4288,
		# 第四轮：6 群 × 15 条 → 15 群 × 8 条，铺开布局。
		# 0.13 m 的小鱼 8 条一档的窗口是 r0.30（近邻 1.3）到 r0.60（近邻 2.3）——
		# ⚠️ 小鱼的最松端反而小（体长短，3 体长的绝对距离就小）。
		# 取 0.60（比原来 0.48 松一档），群数翻倍多铺开一倍范围。
		"school_size": 8, "school_radius": 0.60, "school_stretch": 1.0, "school_spacing": 1.6,
		"school_layout": 1, "school_layout_jitter": 0.35,
		"size_jitter": 0.08,
	},

	# ================================================================= 12-10 第三轮：巨群
	# 用户要「有一部分是非常多的那种，可以更加大胆一些」。
	# 位置：浅层 y 72–92 实测 100% 净空，且**避开已有 20 条路线的包围范围**
	# （`_probe_route_extents.gd` 从真实烘焙曲线读出，不是控制点）。
	#   · 西南角 x[-60,-12] z[18,76] y 73–75 —— 现有浅层路线全在 z < 12 或 x > 19。
	#   · 东北角 x[44,84] z[-80,-40] y 84–87 —— 现有浅层路线没有一条进这块。
	#
	# ⚠️ 单群 40 条的半径不是估的：`_probe_school_capacity.gd` 逐鱼种扫出来
	#   0.24 m 薄荷光鳃鱼 40 条 → 0.45 m（拉伸 2.5）/ 0.80 m（拉伸 1.0）；
	#   0.38 m 银梅鲷 40 条 → 1.00 m（拉伸 2.5）/ 1.30 m（拉伸 1.0）。
	# 这里都取「拉伸 2.5 档的最小可行半径 + 一档余量」，`school_overlaps` 才恒为 0。

	{
		"name": "ChromisCloud",
		"note": "浅层西南角巨群：薄荷光鳃鱼 80 条拉成一条长鱼流，青绿色在开阔水里铺成一片",
		"points": [
			[Vector3(-14, 73.6, 22), Vector3.ZERO, Vector3(-12, 0, 14)],
			[Vector3(-44, 74.8, 36), Vector3(10, 0, -12), Vector3(-12, 0, 12)],
			[Vector3(-62, 73.8, 60), Vector3(4, 0, -14), Vector3(8, 0, 14)],
			[Vector3(-34, 74.4, 74), Vector3(14, 0, 2), Vector3(-14, 0, -2)],
			[Vector3(-10, 73.2, 52), Vector3(4, 0, 14), Vector3(-4, 0, -14)],
			[Vector3(-14, 73.6, 22), Vector3(12, 0, 6), Vector3.ZERO],
		],
		"species": "mint_chromis", "count": 192, "loop": true,
		"spread_width": 5.0, "spread_height": 5.0, "spread_length": 10.0,
		"speed": 0.6, "seed_value": 4305,
		# 第四轮（用户 2026-12-11：「多，然后范围大，并且交错，不会现在这么密度高」）。
		# ⚠️ 实拍基线：40 条挤成一个球、群与群之间全是空水 —— 群内过密、群外太空。
		# 参考图 C 要的是「上百条小鱼极度松散地散布在整个水体里，不抱团、不成球」。
		#
		# 做法**不是**把半径调大去「降密度」（那会让群内近邻超 3 体长、成群判据红，
		# 实拍读成零散几条鱼 —— 上一轮踩过）。而是换拓扑：
		#   · 群规模 40 → 8（`school_size`）；
		#   · 群数 4 → 24（`count` 160 → 192，条数仍然更多）；
		#   · 群心**沿路径铺开**（`school_layout = 1`），不再纯随机扎堆；
		#   · 半径取可行窗口的**最松端**（`tools/_probe_fish_scatter.gd` 实测 0.24 m 的鱼
		#     8 条一档：最小 0.30 m（近邻 0.8 体长）到最大 1.30 m（近邻 2.6 体长））。
		#
		# ⚠️ 实测群间最小间距：随机布局只有 **1.0–1.7 体长**（20 群挤在 14 m 里必然扎堆），
		# 铺开布局拉到 **60–217 体长** —— 这才是「交错不抱团」的关键。
		"school_size": 8, "school_radius": 1.00, "school_stretch": 1.0,
		"school_spacing": 1.5, "size_jitter": 0.10,
		"school_layout": 1, "school_layout_jitter": 0.35,
	},
	{
		"name": "SilverRush",
		"note": "浅层东北角巨群：银梅鲷 120 条结成一条银色的长流，快速掠过外圈",
		"points": [
			[Vector3(48, 85.0, -44), Vector3.ZERO, Vector3(-14, 0, -12)],
			[Vector3(60, 86.4, -70), Vector3(-8, 0, 12), Vector3(10, 0, -12)],
			[Vector3(82, 85.4, -64), Vector3(-10, 0, -8), Vector3(-8, 0, 10)],
			[Vector3(70, 84.4, -42), Vector3(10, 0, 8), Vector3(-10, 0, -8)],
			[Vector3(48, 85.0, -44), Vector3(10, 0, 6), Vector3.ZERO],
		],
		"species": "silver_fusilier", "count": 144, "loop": true,
		"spread_width": 6.0, "spread_height": 6.0, "spread_length": 9.0,
		"speed": 1.2, "seed_value": 4322,
		# 第四轮：3 群 × 40 条 → 18 群 × 8 条，铺开布局。
		#
		# ⚠️ 旧注释说「0.38 m 的银梅鲷**球形群放不下**，必须拉伸 ≥ 1.5」——
		# **那个结论是错的**：`_probe_fish_scatter.gd` 第一版把「SAT 失败（半径太小）」
		# 和「成群度超界（半径太大）」写进同一个 `break`，于是最小半径 r0.30 一失败
		# 就整行报 ✗。修掉之后实测拉伸 1.0 下 r0.60·1.0 → r1.30·2.0 完全可行。
		# 这里保留拉伸 1.5 只是因为 r1.00·1.5 已过正式场景逐群扫（`_probe_fish_safe_radius.gd`），
		# 换拉伸等于换形状、要重扫 —— 不是因为球形放不下。
		"school_size": 8, "school_radius": 1.00, "school_stretch": 1.5,
		"school_spacing": 1.5, "size_jitter": 0.10,
		"school_layout": 1, "school_layout_jitter": 0.35,
	},

	# ================================================================= 12-11 第五轮：中段水柱散兵层
	# 用户要「鱼群的感受也要跟图片中一样。多，然后范围大，并且交错，不会现在这么密度高」。
	#
	# ⚠️⚠️ 为什么是「补中段」而不是「再加浅层」：`tools/_probe_fish_column.gd` 实测
	# 从海床仰视时，视野里的鱼按距离是 **8 / 0 / 14 / 934 / 0**（0–10 / 10–30 / 30–60 /
	# 60–120 / 120+ m）。鱼在垂直方向上分成互不相连的两团：玩家身边的街区层 251 条、
	# 90 m 外的浅层 996 条，**中间 64 m 的水柱只有 168 条**（EmeraldCanopy / JadeRing /
	# DeepColumn / MidwaterSway 四张薄片）。参考图 C 是「从海藻林里向上仰视，上百条小鱼
	# 极度松散地散布在整个水体里，前后层叠交错」—— 缺的正是这一段。
	#
	# 三条路线都由 `tools/_probe_fish_solve_routes.gd` 在**真实碰撞体**上解出（A* → RDP →
	# Catmull-Rom → 按真实扫掠半径复核），**被挡 0 处**。控制点不是手摆的。
	#   · 高度与已有四条错开 ≥ 6 m：已有 y = 6 / 22 / 31 / 58.5–65。
	#   · ⚠️ `spread_width` 第五轮已撑开（求解时是 2.6，现为 4.0 / 3.6 / 4.2）——
	#     依据是 `tools/_probe_fish_envelope_room.gd` 在真实碰撞体上量出的**最大通畅半径**
	#     MidwaterShoal r6.0 / CanopyDrift r5.0 / UpperColumn r6.0，
	#     撑开后的扫掠半径（宽 + 0.6 = 4.6 / 4.2 / 4.8）都还在这个上限之内。
	#     ⚠️ 再往上撑之前必须重跑那支探针 —— 求解器只按旧的 3.2 m 验过路线本身。
	#   · 只用**冷色**鱼：红光在水里被吸收得最狠，暖色下到 60 m 以下会被洗成暗褐
	#     （`fish_species.gd`）。所以中段放青 / 绿 / 蓝。
	#
	# ⚠️ 半径取 `_probe_fish_scatter.gd`（铺开布局 / 拉伸 1.0 / 间距 1.3 / 8 条一档）
	# 量出的可行窗口**最松端** —— 参考图要的是「松散铺满、不抱团」：
	#   mint_chromis   0.24 m  r0.40·1.0 → r1.00·2.1
	#   emerald_wrasse 0.40 m  r0.60·1.0 → r1.30·1.9
	#   blue_tang      0.42 m  r0.80·1.2 → r1.30·1.8
	# ⚠️ 合成探针的窗口只是**必要条件**：正式场景群数更多、随机序列不同，
	# 还要过 `tools/_probe_fish_safe_radius.gd` 在正式场景上逐群扫。
	{
		"name": "MidwaterShoal",
		"note": "街区正上方 31 m：薄荷光鳃鱼一小撮一小撮地飘满整圈，抬头就有一层",
		"points": [
			[Vector3(0.0, 13.0, -44.0), Vector3(-7.3, 0.0, 1.3), Vector3(7.3, 0.0, -1.3)],
			[Vector3(27.0, 13.0, -44.0), Vector3(-7.3, 0.0, -1.3), Vector3(7.3, 0.0, 1.3)],
			[Vector3(44.0, 13.0, -36.0), Vector3(-3.2, 0.0, -12.7), Vector3(3.2, 0.0, 12.7)],
			[Vector3(46.0, 13.0, 32.0), Vector3(0.0, 0.0, -12.0), Vector3(0.0, 0.0, 12.0)],
			[Vector3(44.0, 13.0, 36.0), Vector3(4.8, 0.0, -0.7), Vector3(-4.8, 0.0, 0.7)],
			[Vector3(17.0, 13.0, 36.0), Vector3(7.2, 0.0, -1.3), Vector3(-7.2, 0.0, 1.3)],
			[Vector3(1.0, 13.0, 44.0), Vector3(7.3, 0.0, -1.3), Vector3(-7.3, 0.0, 1.3)],
			[Vector3(-27.0, 13.0, 44.0), Vector3(7.5, 0.0, 1.3), Vector3(-7.5, 0.0, -1.3)],
			[Vector3(-44.0, 13.0, 36.0), Vector3(3.2, 0.0, 12.7), Vector3(-3.2, 0.0, -12.7)],
			[Vector3(-46.0, 13.0, -32.0), Vector3(0.0, 0.0, 12.0), Vector3(0.0, 0.0, -12.0)],
			[Vector3(-44.0, 13.0, -36.0), Vector3(-4.8, 0.0, 0.7), Vector3(4.8, 0.0, -0.7)],
			[Vector3(-17.0, 13.0, -36.0), Vector3(-7.3, 0.0, 1.3), Vector3(7.3, 0.0, -1.3)],
			[Vector3(0.0, 13.0, -44.0), Vector3(-7.3, 0.0, 1.3), Vector3(7.3, 0.0, -1.3)],
		],
		"species": "mint_chromis", "count": 224, "loop": true,
		"spread_width": 4.0, "spread_height": 4.0, "spread_length": 9.0,
		"speed": 0.6, "seed_value": 4339,
		"school_size": 8, "school_radius": 1.00, "school_stretch": 1.0,
		"school_spacing": 1.3, "size_jitter": 0.10,
		"school_layout": 1, "school_layout_jitter": 0.35,
	},
	{
		"name": "CanopyDrift",
		"note": "城市上方 58 m：翠绿隆头鱼一小撮一小撮地绕行，仰视时与下面那层错开",
		"points": [
			[Vector3(17.0, 40.0, -40.0), Vector3(-9.5, 0.0, -3.8), Vector3(9.5, 0.0, 3.8)],
			[Vector3(40.0, 40.0, -17.0), Vector3(-3.8, 0.0, -9.5), Vector3(3.8, 0.0, 9.5)],
			[Vector3(40.0, 40.0, 17.0), Vector3(0.5, 0.0, -6.5), Vector3(-0.5, 0.0, 6.5)],
			[Vector3(37.0, 40.0, 22.0), Vector3(0.7, 0.0, -1.8), Vector3(-0.7, 0.0, 1.8)],
			[Vector3(36.0, 40.0, 28.0), Vector3(1.3, 0.0, -2.2), Vector3(-1.3, 0.0, 2.2)],
			[Vector3(29.0, 40.0, 35.0), Vector3(3.0, 0.0, -2.0), Vector3(-3.0, 0.0, 2.0)],
			[Vector3(18.0, 40.0, 40.0), Vector3(7.7, 0.0, -0.8), Vector3(-7.7, 0.0, 0.8)],
			[Vector3(-17.0, 40.0, 40.0), Vector3(9.7, 0.0, 3.8), Vector3(-9.7, 0.0, -3.8)],
			[Vector3(-40.0, 40.0, 17.0), Vector3(3.8, 0.0, 9.5), Vector3(-3.8, 0.0, -9.5)],
			[Vector3(-40.0, 40.0, -17.0), Vector3(-3.8, 0.0, 9.5), Vector3(3.8, 0.0, -9.5)],
			[Vector3(-17.0, 40.0, -40.0), Vector3(-9.5, 0.0, 3.8), Vector3(9.5, 0.0, -3.8)],
			# ⚠️ 闭合点必须与**首点完全一致**（位置 / 入手柄 / 出手柄都相同），
			# 这样闭合处的切线才平滑衔接首点的出手柄方向。抄错成求解器的
			# `last_out` 会让最后一段甩出一个钩。
			[Vector3(17.0, 40.0, -40.0), Vector3(-9.5, 0.0, -3.8), Vector3(9.5, 0.0, 3.8)],
		],
		"species": "emerald_wrasse", "count": 160, "loop": true,
		"spread_width": 3.6, "spread_height": 3.4, "spread_length": 9.0,
		"speed": 0.8, "seed_value": 4356,
		"school_size": 8, "school_radius": 1.30, "school_stretch": 1.0,
		"school_spacing": 1.3, "size_jitter": 0.10,
		"school_layout": 1, "school_layout_jitter": 0.35,
	},
	{
		"name": "UpperColumn",
		"note": "城市上方 68 m：蓝吊一小撮一小撮地盘旋，与浅层那几条隔着一段空水",
		"points": [
			[Vector3(0.0, 50.0, -48.0), Vector3(-5.7, 0.0, 2.3), Vector3(5.7, 0.0, -2.3)],
			[Vector3(4.0, 50.0, -48.0), Vector3(-5.7, 0.0, -2.3), Vector3(5.7, 0.0, 2.3)],
			[Vector3(34.0, 50.0, -34.0), Vector3(-5.0, 0.0, -3.0), Vector3(5.0, 0.0, 3.0)],
			[Vector3(34.0, 50.0, -30.0), Vector3(-2.3, 0.0, -5.5), Vector3(2.3, 0.0, 5.5)],
			[Vector3(48.0, 50.0, -1.0), Vector3(-2.3, 0.0, -5.7), Vector3(2.3, 0.0, 5.7)],
			[Vector3(48.0, 50.0, 4.0), Vector3(2.3, 0.0, -5.8), Vector3(-2.3, 0.0, 5.8)],
			[Vector3(34.0, 50.0, 34.0), Vector3(3.0, 0.0, -5.0), Vector3(-3.0, 0.0, 5.0)],
			[Vector3(30.0, 50.0, 34.0), Vector3(5.5, 0.0, -2.3), Vector3(-5.5, 0.0, 2.3)],
			[Vector3(1.0, 50.0, 48.0), Vector3(5.7, 0.0, -2.3), Vector3(-5.7, 0.0, 2.3)],
			[Vector3(-4.0, 50.0, 48.0), Vector3(5.8, 0.0, 2.3), Vector3(-5.8, 0.0, -2.3)],
			[Vector3(-34.0, 50.0, 34.0), Vector3(5.0, 0.0, 3.0), Vector3(-5.0, 0.0, -3.0)],
			[Vector3(-34.0, 50.0, 30.0), Vector3(2.3, 0.0, 5.5), Vector3(-2.3, 0.0, -5.5)],
			[Vector3(-48.0, 50.0, 1.0), Vector3(2.3, 0.0, 5.7), Vector3(-2.3, 0.0, -5.7)],
			[Vector3(-48.0, 50.0, -4.0), Vector3(-2.3, 0.0, 5.8), Vector3(2.3, 0.0, -5.8)],
			[Vector3(-34.0, 50.0, -34.0), Vector3(-3.0, 0.0, 5.0), Vector3(3.0, 0.0, -5.0)],
			[Vector3(-30.0, 50.0, -34.0), Vector3(-5.7, 0.0, 2.3), Vector3(5.7, 0.0, -2.3)],
			[Vector3(0.0, 50.0, -48.0), Vector3(-5.7, 0.0, 2.3), Vector3(5.7, 0.0, -2.3)],
		],
		"species": "blue_tang", "count": 176, "loop": true,
		"spread_width": 4.2, "spread_height": 4.2, "spread_length": 9.0,
		"speed": 0.9, "seed_value": 4373,
		"school_size": 8, "school_radius": 1.30, "school_stretch": 1.0,
		"school_spacing": 1.3, "size_jitter": 0.10,
		"school_layout": 1, "school_layout_jitter": 0.35,
	},
]


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var script := load(EMITTER) as Script
	if script == null:
		push_error("找不到鱼群发射器脚本 %s" % EMITTER)
		quit(1)
		return

	var root_node := Node3D.new()
	root_node.name = "FishPaths"
	root_node.set_meta("visual_only", true)
	root_node.set_meta("category", "fish_path_emitters")
	root_node.set_meta("coordinate_space", "world_reference_identity_parent")
	root_node.set_meta("note", "路径可在编辑器里自由拖动；重新运行 tools/build_fish_paths.gd 会覆盖手调结果")

	var total := 0
	for route in ROUTES:
		var spec: Dictionary = route
		var path := Path3D.new()
		path.name = String(spec["name"])
		var curve := Curve3D.new()
		for point in spec["points"]:
			var p: Array = point
			curve.add_point(p[0], p[1], p[2])
		curve.bake_interval = 0.5
		path.curve = curve
		root_node.add_child(path)
		path.owner = root_node

		var emitter := Node3D.new()
		emitter.name = "Emitter"
		emitter.set_script(script)
		path.add_child(emitter)
		emitter.owner = root_node

		emitter.set("species", String(spec["species"]))
		emitter.set("count", int(spec["count"]))
		emitter.set("loop", bool(spec["loop"]))
		emitter.set("spread_width", float(spec["spread_width"]))
		emitter.set("spread_height", float(spec["spread_height"]))
		emitter.set("spread_length", float(spec["spread_length"]))
		emitter.set("speed", float(spec["speed"]))
		emitter.set("seed_value", int(spec["seed_value"]))
		emitter.set("school_size", int(spec["school_size"]))
		emitter.set("school_radius", float(spec["school_radius"]))
		# 下面三项是可选的：旧的 8 条没写就走发射器默认值（1.3 / 1.0 / 0.15），
		# 新路线要显式控制「大鱼群更松散」「大群拉成长流」和「迷你鱼体型更整齐」。
		if spec.has("school_spacing"):
			emitter.set("school_spacing", float(spec["school_spacing"]))
		if spec.has("school_stretch"):
			emitter.set("school_stretch", float(spec["school_stretch"]))
		if spec.has("size_jitter"):
			emitter.set("size_jitter", float(spec["size_jitter"]))
		# 第四轮新增：群心沿路径铺开（默认 0 = 随机，逐位不变）。
		if spec.has("school_layout"):
			emitter.set("school_layout", int(spec["school_layout"]))
		if spec.has("school_layout_jitter"):
			emitter.set("school_layout_jitter", float(spec["school_layout_jitter"]))
		emitter.set("near_distance", 18.0)
		emitter.set("mid_distance", 55.0)
		emitter.set_meta("route_note", String(spec["note"]))
		total += int(spec["count"])
		print("[build] %-16s %-18s %3d 条 × %2d 群  半径 %.1f  拉伸 %.1f  长度=%.1f m" % [
			spec["name"], spec["species"], spec["count"], spec["school_size"],
			spec["school_radius"], float(spec.get("school_stretch", 1.0)),
			curve.get_baked_length()])

	var packed := PackedScene.new()
	var pack_error := packed.pack(root_node)
	if pack_error != OK:
		push_error("打包失败：%d" % pack_error)
		quit(1)
		return
	var save_error := ResourceSaver.save(packed, OUT)
	if save_error != OK:
		push_error("保存失败：%d" % save_error)
		quit(1)
		return
	print("[build] 已保存 %s  路径=%d  鱼总数=%d" % [OUT, ROUTES.size(), total])
	root_node.free()
	quit(0)
