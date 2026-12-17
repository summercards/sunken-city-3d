extends Node3D
## 家园海底植被：面片 + 图集贴图 + GPU 扭动，按相机距离切三档 LOD。
##
## 三种形态共用这一个种植器（`kind` 决定图集 / 网格 / 生长方向）：
##   · 0 长海带（ribbon）—— 立着的交叉面片，1.4–3.6 m；原先只有这一种。
##   · 1 宽叶巨藻（kelp）—— 同一套交叉面片，换 512×2048 格的图集，**20–32 m 高**
##     （用户口径：「高的海草至少 20 米起步，不然感受不出来」），24 段网格。
##   · 2 贴地苔藓（moss）—— 平躺在命中面上的四边形，不摆动、法线跟面走。
##
## ⚠️ 巨藻与长海带**不是同一量级**，下面这几项都按形态分流过：
##   · 网格分段（8 / 4 / 1 vs 24 / 12 / 4）—— 20 m 的株用 8 段会折成硬折线；
##   · 摆幅（按株高等比放大）—— 着色器摆幅是世界空间的米数，0.34 m 对 20 m 只有 1.7%；
##   · 压低系数（除回 scale²）—— 着色器的压低量是摆幅的平方，不除会一摆就缩水；
##   · 上方净空（`headroom`）—— 街面上方有骑楼 / 桥面 / 阳台底板，巨藻会穿进去。
## 改了其中任何一项都要问一句「另一种形态会不会被连累」。
##
## 口径：
##  · 接地用**物理射线**打真实碰撞（玩家踩到的城市铺装），不用 Terrain3D 高度：
##    实测城市 220×220 m 内 Terrain3D 沙面露出 0 处，12321 个 2 m 采样全被城市网格盖住。
##  · LOD 按「块」切：每块三档各一个 MultiMesh，按块心到相机的距离只显示一档。
##    实例变换只写一次，运行时不做逐株重排（静态植被不该每帧搬实例）。
##  · 不写 ALPHA：面片走 alpha 截断 + 不透明深度，避免被水面 shader 当「水下空白」抹掉。
##
## 编辑器里不生成：接地要等区域碰撞体提交到物理空间，而且遍历城市网格很贵。
## 参数在检查器里改，运行游戏或跑抓图工具时生效。

const SHADER := preload("res://shaders/seaweed_card.gdshader")
const RIBBON_ATLAS := preload("res://assets/textures/vegetation/seaweed_atlas.png")
const KELP_ATLAS := preload("res://assets/textures/vegetation/kelp_atlas.png")
const MOSS_ATLAS := preload("res://assets/textures/vegetation/moss_atlas.png")
const MaterialLib = preload("res://src/diving/uw_materials.gd")

const SAND_JSON := "res://assets/baked/seabed_sand.json"
const SAND_BIN := "res://assets/baked/seabed_sand.bin"

## 形态枚举。改图集 / 网格的分支必须同步改这里和 `statistics()`。
enum Kind { RIBBON, KELP, MOSS }

## 沙面允许低于株位地面多少（米）。
## 沙厚 9–14 cm，沙面本该浮在铺装之上；低于就说明这格沙被铺装埋了 ——
## 沙层是纯视觉、不建碰撞，被埋就是看不见，草会读成「直接长在铺装上」。
const SAND_TOLERANCE := 0.02
## 沙面允许高出株位地面多少（米）。再高就是草根整个埋进沙里看不见。
const SAND_BURY_MAX := 0.40

## 着色器的沙斑边缘参数，必须与 `shaders/seabed_sand.gdshader` 的 uniform 默认值一致。
## ⚠️ 改着色器默认值要同步改这里，否则种植器会种在着色器实际丢掉的边缘上。
## 着色器的丢弃条件：`dist < 1.0 || dist + jitter * edge_noise < edge_width`，
## 其中 jitter 幅度约 ±1.0 m —— 所以 dist 要 ≥ edge_width + edge_noise 才**保证**出沙。
const SAND_EDGE_WIDTH := 2.0
const SAND_EDGE_NOISE := 1.1

## 面片竖向分段：分段越多扭动越顺滑，远景一档不需要分段。
##
## ⚠️ 分段必须**按形态**给，不能三态共用一组：巨藻 20–32 m 高，8 段就是每段 2.5–4 m，
## 摆动会折成几截硬折线（实拍读成「塑料片」）。巨藻按株高给 24 / 12 / 4。
const RIBBON_SEGMENTS: Array[int] = [8, 4, 1]
const KELP_SEGMENTS: Array[int] = [24, 12, 4]
## 每株的交叉面片对数（2 = X 形）。
const CARD_PAIRS := 2
## 图集列数（形态数）。三张图集都是 4 列 × 3 行。
## ⚠️ 着色器里对应的 `atlas_columns` / `atlas_rows` 是 **uniform**，由这里推过去，
## 不要在着色器里写死 —— 写死就得两处同步，而不同步的症状是「采到隔壁格」且不报错。
const ATLAS_COLUMNS := 4
const ATLAS_ROWS := 3
## 苔藓网格：一张贴面的四边形，UV 铺满整格。
## ⚠️ 不分段（2 个三角面）：它不摆动，分段纯浪费。
const MOSS_SEGMENTS := 1
## 巨藻摆幅换算的参考株高（米）。`sway_amplitude` 的默认值 0.34 是在这个量级的
## 长海带（1.4–3.6 m）上实拍标定的，巨藻按「株高 / 本值」等比放大摆幅。
const SWAY_REFERENCE_HEIGHT := 2.6
## 着色器 `sway_drop` 的默认值（长海带实拍标定值）。
const SWAY_DROP := 0.35
## 长海带摆动比原标定慢一倍多，避免整片海带像被急流推动；巨藻保留原节奏。
const RIBBON_SWAY_SPEED_SCALE := 0.43
## 逆光透射色。长海带沿用着色器默认值（亮绿）。
const RIBBON_TRANSLUCENCY_TINT := Color(0.62, 1.0, 0.36)
## 巨藻的逆光透射色：褐藻门的橄榄褐黄。
##
## ⚠️ 不能沿用长海带的亮绿：巨藻图集本身画的是橄榄褐黄，被亮绿透射一乘，
## 实拍读成亮黄绿 —— 与参考图（褐藻门的橄榄褐）和现有长海带都拉不开色相。
## 绿色通道压到 0.86、红蓝往上提，透光时是「黄褐透亮」而不是「黄绿发光」。
const KELP_TRANSLUCENCY_TINT := Color(0.90, 0.86, 0.42)

@export_group("范围")
## 种植中心（本节点局部坐标）。y 只决定「从哪儿开始往下找地面」，
## 不要求精确：种植器取**该点下方第一个朝上的面**。
@export var center := Vector3.ZERO
## 向下找地面的最大深度（米）。节点摆得比地面高很多时靠它兜住。
@export_range(1.0, 200.0, 0.5) var probe_down := 60.0:
	set(value):
		probe_down = value
		_mark_dirty()
## 向上抬一点再开始找（米）。给节点摆在地面略低处时留的余量。
@export_range(0.0, 20.0, 0.1) var probe_up := 2.5:
	set(value):
		probe_up = value
		_mark_dirty()
## 种植半径（米）。
@export_range(0.5, 120.0, 0.5) var radius := 9.0:
	set(value):
		radius = value
		_mark_dirty()
## 目标株数。实际株数会因接地失败 / 间距拒绝而略少。
@export_range(1, 4000, 1) var count := 160:
	set(value):
		count = value
		_mark_dirty()
@export var seed_value := 4201:
	set(value):
		seed_value = value
		_mark_dirty()
## 株间最小间距（米）。太密会糊成一片，太疏读不出「草丛」。
@export_range(0.05, 3.0, 0.05) var min_spacing := 0.34:
	set(value):
		min_spacing = value
		_mark_dirty()

## 只种在沙斑里：株位到「非平坦区」的沙层遮罩距离 ≥ sand_min_depth 才种。
##
## ⚠️ 家园海底的珊瑚簇几乎全摆在**沙斑边缘**（实测 32 簇里 29 簇 dist ≤ 1，沿路缘摆的），
## 所以「草站在沙里」和「草贴着珊瑚」天然冲突 —— 光挪种植中心解不了。
## 正确解法是**放大半径 + 只种在沙里**：草从沙斑内部一路铺到珊瑚脚下，
## 两种东西才读成同一片礁区，而不是各占画面一角。
@export var sand_only := true:
	set(value):
		sand_only = value
		_mark_dirty()
## 株位必须与中心点**同层**（|株位地面 y − 中心地面 y| ≤ `level_tolerance`）。
##
## 屋顶 / 露台丛专用。屋顶的圆盘边缘会溢出屋顶外沿，往下打就掉到几米到二十米下的
## 街面 —— 那种株位站在街面的沙里，和「屋顶上的草」完全不是同一层，
## 从玩家视角看是屋顶上莫名长出一撮草、街上又多一撮读不出归属的草。
## `tools/_probe_roof_sites.gd` 的 `same_layer` 判据就是这个（实测 60 株里 54–60 株同层），
## 布置时靠这一项把它从「统计量」变成「硬约束」。
@export var require_same_level := false:
	set(value):
		require_same_level = value
		_mark_dirty()
## 同层判据的容差（米）。屋顶本身有女儿墙 / 檐口起伏，0.6 m 足够容忍，
## 又远小于上下层街面之间的 4–5 m 落差。
@export_range(0.05, 4.0, 0.05) var level_tolerance := 0.6:
	set(value):
		level_tolerance = value
		_mark_dirty()
## 沙斑内的最小深度（米）。
##
## ⚠️ 默认值对齐 `shaders/seabed_sand.gdshader` 的 discard 条件：
## 着色器丢的是 `dist < 1.0 || dist + jitter * edge_noise < edge_width`（默认 edge_width=2.0、
## edge_noise=1.1，jitter 幅度约 ±1.0 m），所以 dist 在 1.0–2.0 之间是「概率出沙」带。
## 设成 1.2 会让约 3–17% 的株位站在着色器其实会丢掉的边缘上（实测 tools/_probe_seaweed_foot.gd）。
## 2.0 = 一定出沙；想留一点毛边就往下降到 1.6 左右，别低于 1.5。
@export_range(0.0, 8.0, 0.1) var sand_min_depth := 2.0:
	set(value):
		sand_min_depth = value
		_mark_dirty()

@export_group("形态")
## 形态：0 长海带 / 1 宽叶巨藻 / 2 贴地苔藓。
##
## ⚠️ 换成非 0 时 `forms` 仍按图集列索引（4 列），但**网格 / 生长方向 / 着色器参数**都跟着换：
##   · 长海带 / 巨藻：立着的交叉面片，按 `height_min/max` 与 `width_ratio` 缩放，摆动。
##   · 苔藓：贴命中面的四边形，尺寸按 `height_min/max`（当直径用）与 `width_ratio`（宽高比），
##     **不摆动、法线跟面走、根部不压暗**。
##
## ⚠️ 苔藓**仍然要做墙面三道净空判据**：种在屋里内墙上的苔藓和种在屋里内墙上的草一样，
## 会被游进空心建筑的玩家看见（街区网格单面、背面剔除，从屋里往外看墙是透的）。
## 苔藓免掉的只是「生长仰角 ≥ 45°」这一条 —— 它本来就该完全贴着面。
@export_enum("长海带", "宽叶巨藻", "贴地苔藓") var kind := 0:
	set(value):
		kind = value
		_mark_dirty()
## 株高范围（米）。海草要「很长」才压得住场面。
## 苔藓丛里这一项当**斑块直径**用（宽 = 直径 × `width_ratio`）。
##
## ⚠️ 上限 40 是为巨藻留的（用户口径「至少 20 米起步，不然感受不出来」）。
## 改成 16 的时候巨藻丛根本填不进 20 m。
@export_range(0.2, 40.0, 0.05) var height_min := 1.7:
	set(value):
		height_min = value
		_mark_dirty()
@export_range(0.2, 40.0, 0.05) var height_max := 3.4:
	set(value):
		height_max = value
		_mark_dirty()
## 面片宽 / 高。
@export_range(0.05, 1.5, 0.01) var width_ratio := 0.36:
	set(value):
		width_ratio = value
		_mark_dirty()
## 允许使用的图集形态列（海带图集：0 长带状大叶藻 / 1 细长丝带草 / 2 宽叶海带幼株 / 3 分叉鹿角草；
## 巨藻图集：0 单茎大叶 / 1 高茎多叶 / 2 宽叶丛 / 3 幼株；苔藓图集：0 圆团块 / 1 长条裂缝斑 /
## 2 多团连片 / 3 稀疏散点）。
@export var forms: PackedInt32Array = PackedInt32Array([0, 1, 2, 3]):
	set(value):
		forms = value
		_mark_dirty()
## 整体色调。
@export var tint := Color(1.0, 1.0, 1.0):
	set(value):
		tint = value
		_apply_tint()

@export_group("墙面附着")
## 墙面附着：允许海草从**建筑立面 / 栏杆 / 碎石侧面**长出来，而不只是朝上的面。
##
## ⚠️ 默认 false —— 现有 8 丛「只种在沙里」的行为**完全不变**。
## 打开后株位判据从「朝上的面」放宽到「任意面」，面片按命中面的法线向外倾斜生长
## （不再只绕 Y 轴转）。真实礁区的海草就是长在礁石侧面与墙缝里的，
## 家园海底的沉没城市全是直立墙面，全禁掉就只剩街面那几丛。
##
## ⚠️ 立面株位**不查沙**（墙面上本来就没有沙层），所以它与 `sand_only` 互斥：
## 打开本项时 `sand_only` 自动失效，株位落在哪面就算哪面。
## 想同时要「沙里的丛」和「墙上的丛」，就摆两个节点（一个沙地丛、一个墙面丛）。
@export var wall_attach := false:
	set(value):
		wall_attach = value
		_mark_dirty()
## 墙面附着的最大倾角（度）：命中面的法线与 +Y 的夹角超过它就拒绝。
##
## 90 = 纯竖直的墙面也算；再往上（屋檐底面、楼板底）一律拒绝 ——
## 从天花板往下长的草读起来是「挂着的」，不像礁区。
@export_range(0.0, 180.0, 1.0) var wall_max_tilt := 90.0:
	set(value):
		wall_max_tilt = value
		_mark_dirty()
## 墙面附着的**最小**倾角（度）：命中面的法线与 +Y 的夹角小于它就拒绝。
##
## ⚠️ 没有这一条墙面丛会收到**朝上的面**：水平射线打到窗台 / 屋檐沿 / 骑楼顶板的棱边时
## 法线接近 +Y（tilt ≈ 0°），草就竖直立在窗台上 —— 实拍（`tools/_probe_wall_visible.gd`
## 的 WallNorthHigh）底部那一排「堆在窗台上的草」就是这么来的，读起来完全不是「从墙里长出来」。
## 朝上的面归屋顶丛管（`sand_only = false` + `require_same_level`），墙面丛只收立面。
##
## 35° 是实测标定的（`tools/_probe_wall_tilt.gd` + `tools/_probe_wall_clearance.gd`）：
##   · 全局：通过三道净空判据的 2378 个命中点里 90°~100° 档占 2158（90.7%），
##     35° 只损失 2.6%（保留 2315）；
##   · 6 个正式站点：种满后实际株位最小倾角 45°~90°，`倾角 < 35°` 一株都没有。
## 上一轮「35° 把 3 丛打空」是**误判** —— 真凶是与墙面相切的贴墙球体（假阳性 60.2%），
## 与本参数无关。
@export_range(0.0, 90.0, 1.0) var wall_min_tilt := 35.0:
	set(value):
		wall_min_tilt = value
		_mark_dirty()
## 墙面株位离墙根的最小高度（米）。贴地太近会和街面的丛叠在一起，读成一坨。
@export_range(0.0, 20.0, 0.1) var wall_min_height := 0.6:
	set(value):
		wall_min_height = value
		_mark_dirty()
## 墙面株位离墙根的最大高度（米）。太高就跑到屋顶上了（那是屋顶丛的活）。
@export_range(0.0, 60.0, 0.1) var wall_max_height := 12.0:
	set(value):
		wall_max_height = value
		_mark_dirty()
## 株位上方要求的净空（米）。0 = 不查。
##
## ⚠️ 巨藻丛必开（20–32 m 高）：街面上方常有骑楼 / 桥面 / 阳台底板，
## 巨藻会直接穿进去 —— 实拍里读成「草从天花板里长出来」。
## ⚠️ 值要**不小于株高上限**（例如 32 m 的株开 34）：开小了叶片照样穿进头顶的楼板。
## 现有长海带丛（1.4–3.6 m）保持 0：它们的株位已经过了沙斑判据，
## 突然加这一条会把现有 25 丛的株数全部改掉。
@export_range(0.0, 60.0, 0.5) var headroom := 0.0:
	set(value):
		headroom = value
		_mark_dirty()
## 墙面株位外侧要求的水平净空（米）。
##
## ⚠️ 这是区分「临街外墙」和「空心建筑内墙」的关键判据，**不是**可选的保险。
## 沉没城市的碰撞体是 `ConcavePolygonShape3D` + `backface_collision = true`，
## 射线会打到背面，而引擎把背面命中的法线翻向射线来向
## （`tools/_probe_wall_normals.gd` 实测 427/427 恒迎着射线）—— **法线分不出内外墙**。
## 街区网格又是单面 `underwater_culled.gdshader`，从建筑内部往外看墙是透的，
## 所以「种在屋里」的草会透过墙被玩家看见。
## 判据：从命中点外侧沿「法线水平分量 + 上」45° 打这么远，被挡就是屋里有天花板。
## `tools/_probe_wall_sites.gd` 实测这一条挡掉了 29051 次命中里的 16714 次（57.5%）。
@export_range(1.0, 120.0, 1.0) var wall_sky_reach := 60.0:
	set(value):
		wall_sky_reach = value
		_mark_dirty()
## 墙面株位外侧要求的水平净空（米）。挡住的就是墙角 / 柱子背面，草会穿进隔壁构件。
@export_range(0.0, 10.0, 0.1) var wall_side_reach := 2.0:
	set(value):
		wall_side_reach = value
		_mark_dirty()
## A 判据：命中点外侧 `wall_clearance` 半径的球体净空（米）。0 = 关掉这一枪。
##
## ⚠️ 球心在 `wall_clearance + WALL_CLEAR_GAP`（0.02），所以球覆盖外侧
## [0.02, 2×clearance + 0.02]，且**与墙面不相切**。
##
## ⚠️ 贴着墙面 0–2 cm 那一层**任何不碰墙自身的球体都查不到**（几何上做不到），
## 上一轮（2026-12-10）为此加的「贴墙球」是错的，两个方向都错：
##   · 球心 = 半径 → 与墙面相切，平整外墙假阳性 60.2%（实测 3604 / 5989），
##     `_wall_ready()` 的 32 次尝试每次 40% 存活 → 0.4³² ≈ 0，6 丛里整丛打空 3 丛；
##   · 留缝之后它被本球**内切包住**（本球 [0.02, 0.42] ⊃ 贴墙球 [0.02, 0.22]），
##     恒为冗余 —— 实测「关掉」与「开 0.10」输出逐字节相同。
## 所以这一枪已删除，改成把本球放大到**严格包住验收探针的球**：
## 验收（`tools/_probe_wall_visible.gd`）用半径 0.20 / 球心 0.25 → [0.05, 0.45]，
## 本球 0.24 / 0.26 → [0.02, 0.50] 严格包含它 —— 验收红才是真的种植器漏了。
@export_range(0.0, 2.0, 0.01) var wall_clearance := 0.24:
	set(value):
		wall_clearance = value
		_mark_dirty()
## 墙面株位的倾斜：0 = 完全竖直向上长（看不出是从墙里出来的），
## 1 = 完全顺着墙面法线横着长（像挂在墙上）。
##
## ⚠️ 0.35 是实拍 A/B 标定的（`tools/_probe_wall_growth.gd`，同一机位三档对比）：
##   · 0.55（初版）→ 生长仰角只有 39°，**全部 314 株都比墙还横**，实拍读成「躺在平台上」；
##   · 0.35 → 仰角 62°，偏横（< 45°）0 株，实拍读成「从墙缝里斜着探出来」；
##   · 0.18 → 仰角 78°，几乎竖直，顶部几株被窗楣挡掉，反而读成「墙边立着的」。
## ⚠️ 仰角不是命中面倾角：`up_dir = UP.lerp(outward, lean)`，纯竖直墙上
## 仰角 = atan((1 − lean) / lean)。所以验收必须量**实例基的 Y 轴**（`plant_up_dirs`），
## 只量命中面法线查不出这类问题 —— 实测那些「躺在平台上」的株位命中面倾角全部 ≥ 45°。
@export_range(0.0, 1.0, 0.01) var wall_lean := 0.35:
	set(value):
		wall_lean = value
		_mark_dirty()

@export_group("LOD")
@export_range(1.0, 300.0, 0.5) var near_distance := 18.0
@export_range(1.0, 600.0, 0.5) var mid_distance := 55.0
## 强制档位（-1 = 按距离自动；0/1/2 = 强制近/中/远，验收与截图用）。
@export_range(-1, 2, 1) var force_lod := -1
## 分块边长（米）。块太大 LOD 切换会跳，块太小 draw call 变多。
@export_range(2.0, 64.0, 0.5) var chunk_size := 12.0:
	set(value):
		chunk_size = value
		_mark_dirty()

@export_group("扭动")
@export_range(0.0, 2.0, 0.01) var sway_amplitude := 0.34
@export_range(0.0, 4.0, 0.01) var sway_speed := 0.62
@export_range(0.0, 1.0, 0.01) var twist_amplitude := 0.20
@export_range(0.0, 3.0, 0.01) var translucency := 1.15

## 首次种植最多等多少个物理帧。
## ⚠️ 不能只等固定帧数就种：区域碰撞体要几帧才提交到物理空间，早种会中心射线打空。
## 所以这里**重试到中心射线打中为止**，超了才报警。
const BUILD_RETRY_FRAMES := 240
## 中心探针最多往下穿透几层非朝上的面（斜坡 / 立面 / 楼板底面）。
const CENTER_PROBE_LAYERS := 8

var _material: ShaderMaterial
var _chunks: Array[Dictionary] = []
var _placed := 0
var _floor_y := NAN
var _dirty := true
var _tick := 0.0
var _cards := {}
var _last_lod := -1
## 沙层遮罩（「到非平坦区的距离」，1 m 分辨率）。读不到就退化成不筛沙。
var _sand_mask := PackedFloat32Array()
var _sand_cells := 0
var _sand_half := 0.0
## 沙层网格的顶点高度（世界 XZ → y），2 m 规则网格。用来判断「沙面是否浮在株位地面之上」。
## ⚠️ 光看遮罩不够：遮罩只说「这里离墙根多远」，不管沙面有没有被铺装顶穿。
## 实测（tools/_probe_seaweed_foot.gd）SouthEastCorner 84 株里 80 株的沙面低于株位地面
## —— 沙层是纯视觉、不建碰撞，被埋就是看不见，草读成「直接长在绿色铺装上」。
var _sand_grid := {}
var _sand_cell_m := 2.0
## 因「不在沙斑里」被拒绝的株数（验收用：太大说明半径盖到了沙斑外）。
var _rejected_off_sand := 0
## 因「沙面被铺装埋 / 不在同一层」被拒绝的株数。
var _rejected_buried := 0
## 因「墙面株位过不了三道净空判据 / 离墙根高度不在范围内」被拒绝的株数。
var _rejected_wall := 0
## 墙面株位的拒绝原因分布（诊断用）。`miss` 射线打空 / `tilt_min` 朝上的面 /
## `tilt_max` 朝下的面 / `a_blocked` 外侧球体撞到 /
## `b_blocked` 外侧水平被挡 / `c_blocked` 45° 上行被挡（屋里）/ `pass` 通过。
var _wall_reasons := {}
## 因「与中心点不同层」被拒绝的株数（屋顶丛专用）。
var _rejected_off_level := 0
## 因「上方净空不足」被拒绝的株数（巨藻丛专用）。
var _rejected_no_headroom := 0
## 本轮实际种下的株位（世界坐标）。验收用：
## headless 下 MultiMesh.get_instance_transform() 读回恒为恒等变换（dummy renderer），
## 所以不能靠读实例反查株位，得种植器自己记一份。
var _plant_positions := PackedVector3Array()
## 与 `_plant_positions` 一一对应的株位外法线（地面丛恒为 +Y；墙面丛是命中面法线）。
## 验收用：墙面丛要能证明「株位外侧真的没有遮挡」而不是长在屋里。
var _plant_normals := PackedVector3Array()
## 与 `_plant_positions` 一一对应的**实际生长方向**（实例基的 Y 轴，世界坐标）。
## 验收用：墙面草读成「从墙里斜着探出来」还是「躺在平台上」，取决于它而不是命中面法线 ——
## 实拍（tools/_probe_wall_visible.gd 的 WallNorthHigh）底部那排草，命中面倾角 ≥ 45°（没有一株
## 打在朝上的面上），却仍然读成躺在平台上 —— 只量命中面法线查不出这类问题。
var _plant_up_dirs := PackedVector3Array()
## 与 `_plant_positions` 一一对应的**实例根位置**（世界坐标）。
##
## ⚠️ 沙地苔藓的根在**沙面**上而不在株位地面上（沙层浮在铺装之上 0.08–0.29 m），
## 所以验收不能拿 `_plant_positions` 当根 —— 查「根有没有被沙埋」必须读这一份。
var _plant_roots := PackedVector3Array()


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_apply_kind()
	_apply_tint()
	_apply_motion()
	_load_sand_mask()
	# 区域在父节点 _ready 里建碰撞体，物理形状要再等几帧才提交到空间。
	_build_when_ready()


## 按 `kind` 换图集与着色器形态开关。`_ready()` 与 `rebuild()` 都要走一遍：
## 检查器里改 `kind` 只置 `_dirty`，材质参数得在重建时跟上。
func _apply_kind() -> void:
	if _material == null:
		return
	var atlas: Texture2D = RIBBON_ATLAS
	if kind == Kind.KELP:
		atlas = KELP_ATLAS
	elif kind == Kind.MOSS:
		atlas = MOSS_ATLAS
	_material.set_shader_parameter("atlas", atlas)
	_material.set_shader_parameter("atlas_columns", float(ATLAS_COLUMNS))
	_material.set_shader_parameter("atlas_rows", float(ATLAS_ROWS))
	# 苔藓贴着面：法线跟面走、不摆动、根部不压暗。
	_material.set_shader_parameter("upright", 0.0 if kind == Kind.MOSS else 1.0)


## 读沙层产物：1 m 遮罩（到非平坦区的距离）+ 2 m 网格顶点高度。
## 文件缺失只警告，不阻断种植（退化成一丛普通的草）。
func _load_sand_mask() -> void:
	var path := "res://assets/baked/seabed_sand_mask.bin"
	if not FileAccess.file_exists(path):
		push_warning("海草：沙层遮罩缺失，退化成不筛沙（先跑 tools/build_seabed_sand.gd）")
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 12:
		return
	var header := bytes.slice(0, 12).to_int32_array()
	if header.size() < 3 or bytes.size() != 12 + int(header[2]) * int(header[2]) * 4:
		push_warning("海草：沙层遮罩字节数对不上，退化成不筛沙")
		return
	_sand_cells = header[2]
	_sand_half = float(_sand_cells) * 0.5
	_sand_mask = bytes.slice(12).to_float32_array()
	_load_sand_grid()


## 读沙层网格顶点（世界 XZ → 高度）。读不到就退化成不查「沙面是否被埋」。
func _load_sand_grid() -> void:
	if not FileAccess.file_exists(SAND_JSON) or not FileAccess.file_exists(SAND_BIN):
		push_warning("海草：沙层网格缺失，退化成不查沙面高度（先跑 tools/build_seabed_sand.gd）")
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAND_JSON))
	if not parsed is Dictionary:
		return
	var index: Dictionary = parsed
	_sand_cell_m = float(index.get("grid_cell_m", 2.0))
	var bytes := FileAccess.get_file_as_bytes(SAND_BIN)
	var rows: Array = index.get("chunks", [])
	for row: Dictionary in rows:
		var vertex_count: int = int(row["vertex_count"])
		var offset: int = int(row["offset"])
		var body := bytes.slice(offset, offset + vertex_count * 3 * 4).to_float32_array()
		for i in vertex_count:
			_sand_grid[Vector2i(roundi(body[i * 3] / _sand_cell_m), roundi(body[i * 3 + 2] / _sand_cell_m))] = body[i * 3 + 1]


## 世界坐标处的沙斑深度（到非平坦区的米数）；遮罩没读到返回 +INF（等于不筛）。
func _sand_depth_at(x: float, z: float) -> float:
	if _sand_mask.is_empty():
		return INF
	var ix := int(floor(x + _sand_half))
	var iz := int(floor(z + _sand_half))
	if ix < 0 or iz < 0 or ix >= _sand_cells or iz >= _sand_cells:
		return 0.0
	return _sand_mask[iz * _sand_cells + ix]


## 沙层网格在 (x,z) 处的高度（按 0→2 对角线剖分，与网格生成时同口径）。
## 该处没有沙层网格返回 NAN。
func _sand_height_at(x: float, z: float) -> float:
	if _sand_grid.is_empty():
		return NAN
	var cx := floorf(x / _sand_cell_m) * _sand_cell_m
	var cz := floorf(z / _sand_cell_m) * _sand_cell_m
	var k0 := Vector2i(roundi(cx / _sand_cell_m), roundi(cz / _sand_cell_m))
	var k1 := Vector2i(roundi((cx + _sand_cell_m) / _sand_cell_m), roundi(cz / _sand_cell_m))
	var k2 := Vector2i(roundi((cx + _sand_cell_m) / _sand_cell_m), roundi((cz + _sand_cell_m) / _sand_cell_m))
	var k3 := Vector2i(roundi(cx / _sand_cell_m), roundi((cz + _sand_cell_m) / _sand_cell_m))
	if not (_sand_grid.has(k0) and _sand_grid.has(k1) and _sand_grid.has(k2) and _sand_grid.has(k3)):
		return NAN
	var h0: float = _sand_grid[k0]
	var h1: float = _sand_grid[k1]
	var h2: float = _sand_grid[k2]
	var h3: float = _sand_grid[k3]
	var u := (x - cx) / _sand_cell_m
	var v := (z - cz) / _sand_cell_m
	if u >= v:
		return h0 + (h1 - h0) * u + (h2 - h1) * v
	return h0 + (h2 - h3) * u + (h3 - h0) * v


## —— 以下逐字复现 shaders/seabed_sand.gdshader 的沙斑边缘判据 ——
## 着色器按世界坐标采样遮罩贴图 + 两层 value noise 撕出毛边，
## 种植器必须用**同一条**判据，否则会种在着色器实际会丢掉的边缘上。
func _sand_hash(p: Vector2) -> float:
	var q := Vector2(fposmod(p.x * 123.34, 1.0), fposmod(p.y * 456.21, 1.0))
	var d := q.dot(q + Vector2(45.32, 45.32))
	q = q + Vector2(d, d)
	return fposmod(q.x * q.y, 1.0)


func _sand_value(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	f = f * f * (Vector2(3.0, 3.0) - f * 2.0)
	var a := _sand_hash(i)
	var b := _sand_hash(i + Vector2(1.0, 0.0))
	var c := _sand_hash(i + Vector2(0.0, 1.0))
	var d := _sand_hash(i + Vector2(1.0, 1.0))
	return lerpf(lerpf(a, b, f.x), lerpf(c, d, f.x), f.y)


## 遮罩按贴图采样：格中心在 -half + (i + 0.5)，filter_linear 等价于双线性插值。
func _sand_dist_bilinear(x: float, z: float) -> float:
	if _sand_mask.is_empty():
		return INF
	var fx := x + _sand_half - 0.5
	var fz := z + _sand_half - 0.5
	var i0 := int(floor(fx))
	var j0 := int(floor(fz))
	var tx := fx - float(i0)
	var tz := fz - float(j0)
	var sum := 0.0
	var total := 0.0
	for dj in 2:
		for di in 2:
			var i := clampi(i0 + di, 0, _sand_cells - 1)
			var j := clampi(j0 + dj, 0, _sand_cells - 1)
			var w := (tx if di == 1 else 1.0 - tx) * (tz if dj == 1 else 1.0 - tz)
			sum += _sand_mask[j * _sand_cells + i] * w
			total += w
	return sum / total if total > 0.0 else 0.0


## 着色器在这个世界坐标上会不会把沙丢掉（与 fragment() 里的 discard 同式）。
func _sand_discarded_at(x: float, z: float) -> bool:
	if _sand_mask.is_empty():
		return false
	var q := Vector2(x, z)
	var dist := _sand_dist_bilinear(x, z)
	var jitter := (_sand_value(q * 0.67) - 0.5) * 1.4 + (_sand_value(q * 3.3) - 0.5) * 0.6
	return dist < 1.0 or dist + jitter * SAND_EDGE_NOISE < SAND_EDGE_WIDTH


## 株位（世界坐标）脚下有没有「看得见的沙」。
## 沙层是纯视觉、不建碰撞，所以要同时满足三件事：
##   · 着色器不在该点丢沙（否则沙斑边缘毛边外，草直接站在铺装上）；
##   · 沙面不能低于株位地面 —— 低于就是被铺装顶穿，画面上只看得到铺装；
##   · 沙面不能高出太多 —— 高出就是株位在下层、沙在上层平台，草被埋在沙里。
## 沙层产物读不到时一律放行（退化）。
func _sand_ok_at(position: Vector3) -> bool:
	if _sand_discarded_at(position.x, position.z):
		return false
	var sand_y := _sand_height_at(position.x, position.z)
	if is_nan(sand_y):
		return true
	var gap := sand_y - position.y
	return gap >= -SAND_TOLERANCE and gap <= SAND_BURY_MAX


func _exit_tree() -> void:
	if _material != null:
		MaterialLib.unregister_external(_material)


func _build_when_ready() -> void:
	# 区域在父节点 _ready 里建碰撞体，物理形状要等几帧才提交到物理空间。
	# 早先写死「等 8 帧就种」，真渲染下仍可能打空 → 整丛永久留空。
	# ⚠️ 就绪判据按丛的类型分流：地面丛看「中心点下方有朝上的面」，
	# 墙面丛看「四周能打到可附着的立面」—— 墙面丛的节点可能悬在河道 / 空地上方，
	# 拿地面判据会永远等不到、跑满 BUILD_RETRY_FRAMES 后整丛留空。
	for attempt in BUILD_RETRY_FRAMES:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		var space := get_world_3d().direct_space_state
		if _probe_ready(space):
			rebuild()
			return
	push_warning("海草种植器等 %d 帧仍未找到可种的表面，放弃首轮种植（之后改参数会重试）" % BUILD_RETRY_FRAMES)


func _mark_dirty() -> void:
	_dirty = true


func _apply_tint() -> void:
	if _material != null:
		_material.set_shader_parameter("tint", tint)


func _apply_motion() -> void:
	if _material == null:
		return
	var sway := sway_amplitude
	var twist := twist_amplitude
	var drop := SWAY_DROP
	var through_tint := RIBBON_TRANSLUCENCY_TINT
	var speed_scale := 1.0
	if kind == Kind.RIBBON:
		speed_scale = RIBBON_SWAY_SPEED_SCALE
	if kind == Kind.KELP:
		# ⚠️ 着色器的摆幅是**世界空间的米数**，不是相对株高的比例。
		# 0.34 m 摆幅对 1.4–3.6 m 的长海带正好（相对 10–24%），
		# 对 20–32 m 的巨藻只有 1–2%，实拍读成一根不动的柱子。
		# 所以巨藻按株高放大到与长海带同样的相对摆幅。
		#
		# ⚠️ 只对 KELP 生效：现有 25 丛长海带已经过了实拍验收
		# （`visual-sunroom-seaweed-wall` 合计像素差 92086），
		# 动它们的摆幅会作废那批截图。
		var mean_height := (minf(height_min, height_max) + maxf(height_min, height_max)) * 0.5
		var scale := maxf(1.0, mean_height / SWAY_REFERENCE_HEIGHT)
		sway *= scale
		twist *= scale
		# ⚠️ 压低量是摆幅的**平方**（着色器 `drop = |bend|² × sway_drop`），
		# 摆幅放大 scale 倍时必须把系数除回 scale²，否则巨藻一摆就缩短一截。
		drop = SWAY_DROP / (scale * scale)
		# ⚠️ 透射色必须按形态给：着色器默认的亮绿 (0.62, 1.0, 0.36) 是长海带标定的，
		# 巨藻图集本身是橄榄褐黄，被亮绿透射一乘，实拍读成亮黄绿 —— 与参考图
		# （褐藻门的橄榄褐）和现有长海带都拉不开色相。
		through_tint = KELP_TRANSLUCENCY_TINT
	_material.set_shader_parameter("sway_amplitude", sway)
	_material.set_shader_parameter("sway_speed", sway_speed * speed_scale)
	_material.set_shader_parameter("twist_amplitude", twist)
	_material.set_shader_parameter("sway_drop", drop)
	_material.set_shader_parameter("translucency", translucency)
	_material.set_shader_parameter("translucency_tint", through_tint)


## 交叉面片网格。UV.x 横跨面片宽度，UV.y 是「高度参数」（0 根 → 1 尖），
## **不是**图像 UV —— 着色器拿它算摆动权重，再自己换算图集 V。
##
## ⚠️ 缓存 key 必须带 `kind`：海带与巨藻的分段数不同（8 vs 24），
## 共用一个 key 的话第二种形态会拿到第一种的分段（实拍读成「巨藻被折成硬折线」）。
func _card_mesh(lod: int) -> ArrayMesh:
	# ⚠️ 类型必须显式给：三元表达式两支分别是 String 和 int，`:=` 会推断成 Variant 报错。
	var cache_key: String = "kelp%d" % lod if kind == Kind.KELP else "ribbon%d" % lod
	if _cards.has(cache_key):
		return _cards[cache_key]
	var segments: int = (KELP_SEGMENTS if kind == Kind.KELP else RIBBON_SEGMENTS)[lod]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for pair in CARD_PAIRS:
		var yaw := PI * float(pair) / float(CARD_PAIRS)
		var across := Vector3(cos(yaw), 0.0, sin(yaw))
		var facing := Vector3(-sin(yaw), 0.0, cos(yaw))
		var base := vertices.size()
		for s in segments + 1:
			var t := float(s) / float(segments)
			vertices.append(across * -0.5 + Vector3(0.0, t, 0.0))
			vertices.append(across * 0.5 + Vector3(0.0, t, 0.0))
			normals.append(facing)
			normals.append(facing)
			uvs.append(Vector2(0.0, t))
			uvs.append(Vector2(1.0, t))
		for s in segments:
			var i := base + s * 2
			# 双面材质（cull_disabled），绕序不影响可见性。
			indices.append_array(PackedInt32Array([i, i + 1, i + 2, i + 1, i + 3, i + 2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cards[cache_key] = mesh
	return mesh


## 贴地苔藓网格：一张躺在局部 XZ 平面上的四边形，法线 = +Y，UV 铺满整格。
##
## ⚠️ 三档共用同一个网格（`_cards` 的 key 加 `moss` 前缀），因为苔藓不摆动、不需要分段；
## LOD 只换图集行（贴图的远景档更简），几何不变。
## 这样苔藓每株只要 2 个三角面。
func _moss_mesh() -> ArrayMesh:
	if _cards.has("moss"):
		return _cards["moss"]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	# 单位正方形（-0.5..0.5），实例变换负责缩放成实际尺寸。
	for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		vertices.append(Vector3(corner.x, 0.0, corner.y))
		normals.append(Vector3.UP)
		uvs.append(corner + Vector2(0.5, 0.5))
	# 双面材质（cull_disabled），绕序不影响可见性。
	indices.append_array(PackedInt32Array([0, 1, 2, 1, 3, 2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cards["moss"] = mesh
	return mesh


## 打一束向下的射线，取真实地表。返回 {} 表示这里没有可种的地面。
func _ground_at(space: PhysicsDirectSpaceState3D, point: Vector3, reach_up: float, reach_down: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		point + Vector3(0.0, reach_up, 0.0), point - Vector3(0.0, reach_down, 0.0), 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return {}
	var normal: Vector3 = hit["normal"]
	# 只种在朝上的面上：墙面、碎石侧面、楼体立面都拒绝。
	if normal.y < 0.85:
		return {}
	return hit


## 墙面附着专用的水平探针：从 `origin` 沿 `direction` 打，打中就返回命中信息。
##
## ⚠️ 沉没城市的碰撞体是 `ConcavePolygonShape3D` 且 `backface_collision = true`，
## 所以射线**会**打到背面（从建筑内部打到外壳）。`tools/_probe_wall_normals.gd` 实测
## 427 次命中里 **法线恒迎着射线**（`normal·dir > 0` 零例）—— 引擎把背面命中的法线
## 翻向射线来向了。**所以法线分不出外墙和内墙**，不能拿它当判据。
##
## 真正能分开的是**外侧净空**，三道判据缺一不可（`tools/_probe_wall_sites.gd` 实测）：
##   A 命中点外侧 0.2 m 球体净空 —— 挡掉薄片 / 建筑内部构件（35% 的命中属这类）；
##   B 外侧水平 2 m 净空 —— 挡掉墙角 / 柱子背面（实测挡掉 4%）；
##   C 外侧 45° 上行 60 m 净空 —— **挡掉「屋里」**（实测挡掉 57.5%，是主力判据）。
## C 必须是主力：街区网格是单面 `underwater_culled.gdshader`，从建筑内部往外看墙是透的，
## 所以「种在屋里」的草会透过墙被玩家看见 —— 光靠 A、B 拦不住。
func _wall_at(space: PhysicsDirectSpaceState3D, origin: Vector3, direction: Vector3, reach: float,
		reasons: Variant = null) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * reach, 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		_count(reasons, "miss")
		return {}
	var normal: Vector3 = hit["normal"]
	var point: Vector3 = hit["position"]
	# ⚠️ 实测法线**恒迎着射线**（`normal·dir > 0` 零例），所以 `normal` 本身就是
	# 「朝外」的方向 —— 不要取反，取反会把草种进墙里。
	# （保留这个条件分支是为了将来引擎改了约定时不会静默种反：真出现 `dot > 0` 才翻。）
	var outward := normal if normal.dot(direction) <= 0.0 else -normal
	# 倾角判据：屋檐底面 / 楼板底（法线朝下）一律拒绝 —— 从天花板往下长的草读成「挂着的」；
	# 朝上的面（窗台 / 屋檐沿）也拒绝 —— 那是屋顶丛的活，墙面丛收下会读成「堆在窗台上的草」。
	var tilt := rad_to_deg(acos(clampf(outward.y, -1.0, 1.0)))
	if tilt > wall_max_tilt:
		_count(reasons, "tilt_max")
		return {}
	if tilt < wall_min_tilt:
		_count(reasons, "tilt_min")
		return {}
	# A：命中点外侧必须有空，否则是薄片 / 建筑内部。
	# 球心放在 `wall_clearance + WALL_CLEAR_GAP`、半径 `wall_clearance`，
	# 所以球覆盖外侧 [GAP, 2×clearance + GAP]，且与墙面不相切。
	# 贴着墙面 0–GAP 那一层查不到 —— 几何上任何不碰墙自身的球都做不到，
	# 上一轮为此加的「贴墙球」两个方向都错（相切 → 假阳性 60.2%；留缝 → 被本球内切包住恒冗余），
	# 已删除。详见 `wall_clearance` 的注释。
	if wall_clearance > 0.0:
		var sphere := SphereShape3D.new()
		sphere.radius = wall_clearance
		var probe := PhysicsShapeQueryParameters3D.new()
		probe.shape = sphere
		probe.collision_mask = 1
		probe.transform = Transform3D(Basis.IDENTITY, point + outward * (wall_clearance + WALL_CLEAR_GAP))
		if not space.intersect_shape(probe, 1).is_empty():
			_count(reasons, "a_blocked")
			return {}
	var from := point + outward * 0.3
	# B：外侧水平净空 —— 挡掉墙角 / 柱子背面。
	if wall_side_reach > 0.0 and not _ray_clear(space, from, outward, wall_side_reach):
		_count(reasons, "b_blocked")
		return {}
	# C：外侧 45° 上行净空 —— 挡掉「屋里」（空心建筑的内墙外侧有天花板）。
	# 用法线的**水平分量** + 上构造方向：纯竖直朝下的面已经被倾角判据拒掉了，
	# 这里剩下的面水平分量一定够用。
	var flat := Vector3(outward.x, 0.0, outward.z)
	if flat.length() < 0.01:
		_count(reasons, "no_flat")
		return {}
	if wall_sky_reach > 0.0 and not _ray_clear(space, from, (flat.normalized() + Vector3.UP).normalized(), wall_sky_reach):
		_count(reasons, "c_blocked")
		return {}
	_count(reasons, "pass")
	return {"position": point, "normal": outward}


## 拒绝原因计数器（诊断用）。`reasons` 为 null 时不记。
##
## ⚠️ 判据必须用 `null` 而不是 `is_empty()`：空字典是合法的初始状态，
## 上一版用 `is_empty()` 当「不记」的开关，结果试种探针拿到的分布永远是空的。
func _count(reasons: Variant, key: String) -> void:
	if reasons == null:
		return
	var table: Dictionary = reasons
	table[key] = int(table.get(key, 0)) + 1


## 从 `from` 沿 `direction` 打 `reach`，一路无遮挡返回 true。
func _ray_clear(space: PhysicsDirectSpaceState3D, from: Vector3, direction: Vector3, reach: float) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * reach, 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	return space.intersect_ray(query).is_empty()


## 墙面探针方向数：按角度均匀撒一圈，株位才会铺满整面墙而不是只打一条线。
const WALL_DIRECTIONS := 8
## 净空球体与墙面之间留的缝（米）。
##
## ⚠️ 不能为 0：球心离墙等于半径时球与墙面**相切**，命中与否纯看数值噪声。
## 上一轮（2026-12-10）的贴墙球体就是球心 = 半径，实测把平整外墙上大量命中点
## 误判成「撞到墙」，6 丛里打空 3 丛（tools/_probe_wall_clearance.gd）。
const WALL_CLEAR_GAP := 0.02
## 墙面株位离命中面的水平探出距离上限（米）。
##
## ⚠️ 这是**株位必须落在种植圆盘内**的兜底：`radius` 是「草长在哪些墙上」的范围，
## 没有这一条的话水平射线会一路打到 `WALL_REACH`（40 m）外那面墙上，
## 丛会「吸」到远处的墙面去，节点摆哪儿都控制不了它长在哪。
const WALL_REACH := 40.0
## 墙面草根往墙里埋多少（米）。不埋的话从侧面看是「贴在墙上的一块牌子」。
const WALL_ROOT_SINK := 0.06
## 墙面丛的尝试倍数。地面丛是 `count × 6`，墙面丛必须高得多：
## `tools/_probe_wall_sites.gd` 实测 29051 次命中里只有 5078 次（17.5%）过得了三道净空判据，
## 另有大量射线直接打空。用地面丛的 6 会让 `placed` 悄悄停在很低的数上。
const WALL_ATTEMPT_FACTOR := 24
## 往墙根下探的最大深度（米）。找「命中点外侧脚下的第一个朝上的面」用，
## 用来量株位离墙根有多高。
const WALL_ROOT_SEARCH := 30.0


## 中心探针专用：从 point 往下找**第一个朝上的面**，中途撞到斜坡 / 立面就穿过去继续找。
##
## ⚠️ `_ground_at` 单枪被拒就返回 {}，而中心探针一旦返回 {}，`rebuild()` 会整丛放弃 ——
## 实测 BaseFootingGrove 的中心点 (20, -22.53, -12) 正压在阳光房基座的斜坡上
## （solar_base y=-21.9782，normal=(0, 0.600, 0.800)），于是那丛永久 0 株
## （tools/_probe_footing_normal.gd）。任何压在台阶 / 坡边 / 碎石旁的丛都会中招。
## 株位探针**不能**用这个：斜坡上本来就不该种草。
func _ground_below(space: PhysicsDirectSpaceState3D, point: Vector3, reach_up: float, reach_down: float) -> Dictionary:
	var bottom := point.y - reach_down
	var y := point.y + reach_up
	for layer in CENTER_PROBE_LAYERS:
		var query := PhysicsRayQueryParameters3D.create(
			Vector3(point.x, y, point.z), Vector3(point.x, bottom, point.z), 1)
		query.collide_with_bodies = true
		query.collide_with_areas = false
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return {}
		var normal: Vector3 = hit["normal"]
		if normal.y >= 0.85:
			return hit
		# 穿透这一层，从它下面 1 cm 继续往下找。
		y = (hit["position"] as Vector3).y - 0.01
		if y <= bottom:
			return {}
	return {}


func rebuild() -> void:
	_dirty = false
	for chunk in _chunks:
		for node in chunk["nodes"]:
			if is_instance_valid(node):
				node.queue_free()
	_chunks.clear()
	_placed = 0
	_last_lod = -1
	_plant_positions.clear()
	_plant_normals.clear()
	_plant_up_dirs.clear()
	_plant_roots.clear()
	_rejected_off_sand = 0
	_rejected_buried = 0
	_rejected_wall = 0
	_rejected_off_level = 0
	_rejected_no_headroom = 0
	_wall_reasons.clear()
	if _material == null or not is_inside_tree():
		return
	_apply_kind()
	# ⚠️ 摆幅与 `height_min/max` 相关（巨藻按株高放大），改株高后必须重算 ——
	# 只调 `_apply_kind()` 的话检查器里改株高不会生效。
	_apply_motion()

	var space := get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, int(center.x * 7.0), int(center.z * 13.0)])
	var usable: PackedInt32Array = PackedInt32Array()
	for form in forms:
		if form >= 0 and form < ATLAS_COLUMNS:
			usable.append(form)
	if usable.is_empty():
		usable.append(0)

	var origin := global_transform * center
	# 中心点自己的地面高度：先探一次，后面每株都从「这个高度 + 余量」往下打，
	# 这样节点摆得再高也不会打空，也不用要求用户把 y 摆准。
	# ⚠️ 用 _ground_below 而不是 _ground_at：中心点压在斜坡上时单枪会被拒，
	# 整丛就永久留空了（实测 BaseFootingGrove）。
	# 墙面丛不需要它（中心点可能正悬在河道 / 空地上方），拿不到就记 NAN。
	var center_hit := _ground_below(space, origin, probe_up, probe_down)
	var floor_y := NAN
	if not center_hit.is_empty():
		floor_y = (center_hit["position"] as Vector3).y
	_floor_y = floor_y

	var rows: Array[Dictionary] = []
	var placed := 0
	if wall_attach:
		if _wall_ready(space, origin):
			placed = _collect_wall_rows(space, rng, origin, floor_y, usable, rows)
		else:
			push_warning("墙面海草丛在 %s 四周找不到可附着的立面（wall_reach=%.0f）"
				% [str(origin), WALL_REACH])
			return
	else:
		if center_hit.is_empty():
			push_warning("海草种植器在 %s 找不到朝上的地面（probe_up=%.1f probe_down=%.1f）"
				% [str(origin), probe_up, probe_down])
			return
		placed = _collect_ground_rows(space, rng, origin, floor_y, usable, rows)
	_placed = placed

	# 按 XZ 分块（间距拒绝已在各自的 _collect_*_rows 里做过）。
	var groups := {}
	for row: Dictionary in rows:
		var position: Vector3 = row["position"]
		var chunk_key := Vector2i(floori(position.x / chunk_size), floori(position.z / chunk_size))
		if not groups.has(chunk_key):
			groups[chunk_key] = []
		(groups[chunk_key] as Array).append(row)

	for chunk_key in groups:
		var chunk_rows: Array = groups[chunk_key]
		var nodes: Array[MultiMeshInstance3D] = []
		var bounds := AABB()
		for lod in 3:
			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.use_custom_data = true
			# 苔藓三档共用一张 2 三角面的网格（它不摆动、不需要分段），只换图集行。
			multimesh.mesh = _moss_mesh() if kind == Kind.MOSS else _card_mesh(lod)
			multimesh.instance_count = chunk_rows.size()
			var chunk_bounds := AABB()
			for i in chunk_rows.size():
				var row: Dictionary = chunk_rows[i]
				var pose: Transform3D = row["pose"]
				multimesh.set_instance_transform(i, pose)
				multimesh.set_instance_custom_data(i, Color(
					float(row["column"]), float(row["phase"]), float(row["gain"]), float(lod)))
				var box: AABB = pose * multimesh.mesh.get_aabb()
				chunk_bounds = box if i == 0 else chunk_bounds.merge(box)
			multimesh.custom_aabb = chunk_bounds.grow(1.5)
			var node := MultiMeshInstance3D.new()
			node.name = "Seaweed_%d_%d_lod%d" % [chunk_key.x, chunk_key.y, lod]
			node.multimesh = multimesh
			node.material_override = _material
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			node.set_meta("visual_only", true)
			add_child(node)
			node.visible = false
			nodes.append(node)
			if lod == 0:
				bounds = chunk_bounds
		_chunks.append({
			"nodes": nodes,
			"center": (bounds.position + bounds.end) * 0.5,
			"count": chunk_rows.size(),
		})

	MaterialLib.register_external(_material)
	_update_lod(true)


## 地面丛：圆盘内取点，往下打真实碰撞，只种朝上的面（+ `sand_only` 时只种沙里）。
func _collect_ground_rows(space: PhysicsDirectSpaceState3D, rng: RandomNumberGenerator,
		origin: Vector3, floor_y: float, usable: PackedInt32Array, rows: Array[Dictionary]) -> int:
	var cell := maxf(min_spacing, 0.05)
	var occupied := {}
	var attempts := count * 6
	var placed := 0
	for attempt in attempts:
		if placed >= count:
			break
		# 圆盘内均匀取点（sqrt 修正，否则会往中心挤）。
		var angle := rng.randf() * TAU
		var distance := sqrt(rng.randf()) * radius
		var local := Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
		# 只种在沙斑里：半径可以放得比沙斑大，落在沙外的那部分直接不要，
		# 草丛边缘自然跟着沙斑的毛边走（而不是一个圆）。
		if sand_only and _sand_depth_at(origin.x + local.x, origin.z + local.z) < sand_min_depth:
			_rejected_off_sand += 1
			continue
		# 从中心地面高度 + 余量往下打：不同楼层 / 台阶都能接到各自的地面，
		# 又不会因为节点摆得高而打空。
		var probe := Vector3(origin.x + local.x, floor_y, origin.z + local.z)
		var hit := _ground_at(space, probe, probe_up, probe_down)
		if hit.is_empty():
			continue
		var position: Vector3 = hit["position"]
		# 沙面必须浮在株位地面之上，否则沙层（纯视觉、不建碰撞）被铺装埋住看不见，
		# 草读成「直接长在铺装上」。实测 SouthEastCorner 84 株里 80 株踩在
		# `city_structure` 的阳台 / 骑楼顶板上（比街面高 1.8–2.5 m），沙在下层街面，
		# 草和沙根本不在同一层。
		if sand_only and not _sand_ok_at(position):
			_rejected_buried += 1
			continue
		# 同层判据：屋顶丛的圆盘边缘会溢出屋顶外沿，往下打就掉到十几米下的街面沙里。
		# 那种株位和「屋顶上的草」完全不是同一层，从玩家视角看是屋顶上莫名多出一撮、
		# 街上又多一撮读不出归属的草。
		if require_same_level and absf(position.y - floor_y) > level_tolerance:
			_rejected_off_level += 1
			continue
		# 上方净空：巨藻 5–10 m 高，头顶有骑楼 / 桥面 / 阳台底板就会穿进去。
		if headroom > 0.0 and not _ray_clear(space, position + Vector3(0.0, 0.2, 0.0), Vector3.UP, headroom):
			_rejected_no_headroom += 1
			continue
		var key := Vector3i(floori(position.x / cell), floori(position.y / 2.0), floori(position.z / cell))
		if occupied.has(key):
			continue
		occupied[key] = true

		var size := rng.randf_range(minf(height_min, height_max), maxf(height_min, height_max))
		var yaw := rng.randf() * TAU
		var basis: Basis
		var root := position
		if kind == Kind.MOSS:
			# 苔藓：平躺在命中面上。局部 Y = 面法线，局部 XZ = 面内。
			basis = _lean_basis(Vector3.UP, yaw, Vector3(size * width_ratio, 1.0, size))
			# ⚠️⚠️ 沙地苔藓的根必须落在**沙面**上，不是铺装上：
			# 沙层浮在铺装之上 0.08–0.29 m（实测中位 0.09 m），而着色器的防 z-fight 抬升
			# 近处只有 0.03 m —— 贴在铺装上的苔藓会被沙整片埋掉。
			# 实测（tools/_probe_moss_bury.gd）：4 丛 360 株里 357 株近处被埋，
			# 表现是「实拍里大片沙斑上没有苔藓，只有沙斑边缘的铺装上有几块」。
			# ⚠️ 验收探针查不出这个：它查的是「脚下有没有看得见的沙」（gap ≥ -0.02），
			# 苔藓贴着铺装、沙在它头顶 0.09 m 时那一项是绿的。
			if sand_only:
				var sand_y := _sand_height_at(position.x, position.z)
				if not is_nan(sand_y) and sand_y > position.y:
					root = Vector3(position.x, sand_y, position.z)
		else:
			basis = Basis(Vector3.UP, yaw).scaled(Vector3(size * width_ratio, size, size * width_ratio))
		var to_self := global_transform.affine_inverse()
		rows.append({
			"pose": to_self * Transform3D(basis, root),
			"position": position,
			"normal": Vector3.UP,
			"column": float(usable[rng.randi() % usable.size()]),
			"phase": rng.randf(),
			"gain": rng.randf_range(0.72, 1.28),
		})
		_plant_positions.append(position)
		_plant_normals.append(Vector3.UP)
		_plant_up_dirs.append(basis.y.normalized())
		_plant_roots.append(root)
		placed += 1
	return placed


## 墙面丛：圆盘内取点 + 随机高度 + 随机水平方向，打立面找株位。
##
## ⚠️ 通过率远低于地面丛：`tools/_probe_wall_sites.gd` 实测 29051 次命中里只有
## 5078 次（17.5%）过得了三道净空判据，另有大量射线直接打空。
## 所以 attempts 是 `count × WALL_ATTEMPT_FACTOR`（24），不是地面丛的 6 ——
## 用地面丛的倍数会种不满，`placed` 悄悄停在很低的数上。
func _collect_wall_rows(space: PhysicsDirectSpaceState3D, rng: RandomNumberGenerator,
		origin: Vector3, floor_y: float, usable: PackedInt32Array, rows: Array[Dictionary]) -> int:
	var cell := maxf(min_spacing, 0.05)
	var occupied := {}
	var attempts := count * WALL_ATTEMPT_FACTOR
	var placed := 0
	# 中心点下方没有地面时（节点悬在河道 / 空地上方）以节点自身高度为基准。
	var base_y := floor_y if not is_nan(floor_y) else origin.y
	var low := minf(wall_min_height, wall_max_height)
	var high := maxf(wall_min_height, wall_max_height)
	var to_self := global_transform.affine_inverse()
	for attempt in attempts:
		if placed >= count:
			break
		var angle := rng.randf() * TAU
		var distance := sqrt(rng.randf()) * radius
		var from := Vector3(
			origin.x + cos(angle) * distance,
			base_y + rng.randf_range(low, high),
			origin.z + sin(angle) * distance)
		# 方向按 8 等分取，再加一点抖动：纯 8 等分会让每面墙只被 8 条平行线扫到，
		# 株位排成整齐的竖条；纯随机又会漏掉整面墙。
		var yaw := TAU * float(rng.randi() % WALL_DIRECTIONS) / float(WALL_DIRECTIONS) + rng.randf() * 0.35
		var direction := Vector3(cos(yaw), 0.0, sin(yaw))
		var hit := _wall_at(space, from, direction, WALL_REACH, _wall_reasons)
		if hit.is_empty():
			_rejected_wall += 1
			continue
		var position: Vector3 = hit["position"]
		var outward: Vector3 = hit["normal"]
		# ⚠️ 株位必须落在种植圆盘内。`_wall_at` 的射线会一路打到 WALL_REACH（40 m）外，
		# 没有这一条的话丛会「吸」到远处的墙面上，节点摆哪儿都控制不了它长在哪。
		if Vector2(position.x - origin.x, position.z - origin.z).length() > radius:
			_count(_wall_reasons, "off_radius")
			_rejected_wall += 1
			continue
		# 株位离墙根的高度：以命中点**外侧**脚下第一个朝上的面为墙根。
		# 不用中心点的 floor_y —— 圆盘里不同位置的墙根高度不一样（台阶 / 骑楼 / 上下层街面）。
		var below := _ground_below(space, position + outward * 0.3, 0.0, WALL_ROOT_SEARCH)
		if not below.is_empty():
			var above := position.y - (below["position"] as Vector3).y
			if above < low or above > high:
				_count(_wall_reasons, "off_height")
				_rejected_wall += 1
				continue
		var key := Vector3i(floori(position.x / cell), floori(position.y / cell), floori(position.z / cell))
		if occupied.has(key):
			_count(_wall_reasons, "spacing")
			continue
		occupied[key] = true

		var size := rng.randf_range(minf(height_min, height_max), maxf(height_min, height_max))
		var basis: Basis
		var root: Vector3
		if kind == Kind.MOSS:
			# 苔藓：贴在命中面上。局部 Y = 命中面法线，局部 XZ = 面内。
			# ⚠️ 墙面上的苔藓**不能**按 wall_lean 倾斜 —— 它本来就该完全贴着墙，
			# 斜着翘起来反而会穿进墙里或者像一块挂着的牌子。
			basis = _lean_basis(outward, rng.randf() * TAU, Vector3(size * width_ratio, 1.0, size))
			root = position
		else:
			# 面片朝「上 + 外侧」倾斜：0 = 竖直长（看不出从墙里出来），1 = 顺着墙面横着长。
			var up_dir := Vector3.UP.lerp(outward, wall_lean).normalized()
			basis = _lean_basis(up_dir, rng.randf() * TAU,
				Vector3(size * width_ratio, size, size * width_ratio))
			# 草根往墙里埋一点，否则从侧面看是「贴在墙上的一块牌子」。
			root = position - outward * WALL_ROOT_SINK
		rows.append({
			"pose": to_self * Transform3D(basis, root),
			"position": position,
			"normal": outward,
			"column": float(usable[rng.randi() % usable.size()]),
			"phase": rng.randf(),
			"gain": rng.randf_range(0.72, 1.28),
		})
		_plant_positions.append(position)
		_plant_normals.append(outward)
		_plant_up_dirs.append(basis.y.normalized())
		_plant_roots.append(root)
		placed += 1
	return placed


## 以 `up_dir` 为「上」构造正交基，再绕它自转 `yaw`。
## ⚠️ 缩放必须走 `Basis.from_scale`（局部缩放）—— `Basis.scaled` 是**全局**缩放，
## 基已经倾斜时非等比缩放会把面片扭歪。
func _lean_basis(up_dir: Vector3, yaw: float, scale: Vector3) -> Basis:
	var y := up_dir.normalized()
	var reference := Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT
	var x := reference.cross(y).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z) * Basis(Vector3.UP, yaw) * Basis.from_scale(scale)


## 墙面丛的就绪判据：中心点四周任一方向能打到通过三道净空判据的立面。
## （地面丛用的是「中心点下方有朝上的面」—— 墙面丛的节点可能悬在河道 / 空地上方。）
func _wall_ready(space: PhysicsDirectSpaceState3D, origin: Vector3) -> bool:
	var low := minf(wall_min_height, wall_max_height)
	var high := maxf(wall_min_height, wall_max_height)
	for d in WALL_DIRECTIONS:
		var yaw := TAU * float(d) / float(WALL_DIRECTIONS)
		var direction := Vector3(cos(yaw), 0.0, sin(yaw))
		for step in 4:
			var lift := lerpf(low, high, float(step) / 3.0)
			if not _wall_at(space, origin + Vector3(0.0, lift, 0.0), direction, WALL_REACH).is_empty():
				return true
	return false


## 种植器是否已经能种（区域碰撞体提交到物理空间了）。
func _probe_ready(space: PhysicsDirectSpaceState3D) -> bool:
	var origin := global_transform * center
	if wall_attach:
		return _wall_ready(space, origin)
	return not _ground_below(space, origin, probe_up, probe_down).is_empty()


func _process(delta: float) -> void:
	if _dirty and _material != null and is_inside_tree():
		# ⚠️ 这里也会抢跑：`_dirty` 初值就是 true，而区域碰撞体要到首轮才提交完。
		# 早先直接 rebuild() → 中心射线打空 → 整丛永久留空（BaseFootingGrove 实测 0 株）。
		# 和 _build_when_ready 同口径：打不中就保持 _dirty，下一帧再试。
		if _probe_ready(get_world_3d().direct_space_state):
			rebuild()
		return
	if _chunks.is_empty():
		return
	_tick += delta
	if _tick < 0.3 or not is_visible_in_tree():
		return
	_tick = 0.0
	_update_lod(false)


func _update_lod(force: bool) -> void:
	var camera := get_viewport().get_camera_3d() if get_viewport() != null else null
	var camera_position := camera.global_position if camera != null else Vector3.ZERO
	var distribution := [0, 0, 0]
	for chunk in _chunks:
		var lod := 2
		if force_lod >= 0:
			lod = force_lod
		elif camera != null:
			# ⚠️ chunk["center"] 是**本节点局部坐标**（实例姿态过过 to_self），
			# 相机是**世界坐标** —— 直接比距离时，种植点离世界原点越远 LOD 判得越错：
			# 实测把节点放在 (-10, -22, -64)、相机贴到 8 m 外，判出来仍是远景档。
			# 之前探针把节点摆在原点（局部 == 世界）所以一直没暴露。
			# 这里必须先过 global_transform；用户拖动节点时实例跟着走，转换也仍然成立。
			var world_center := global_transform * (chunk["center"] as Vector3)
			var distance := world_center.distance_to(camera_position)
			lod = 0 if distance < near_distance else (1 if distance < mid_distance else 2)
		var nodes: Array = chunk["nodes"]
		for index in 3:
			(nodes[index] as MultiMeshInstance3D).visible = index == lod
		distribution[lod] += int(chunk["count"])
	_last_lod = 0 if force_lod < 0 else force_lod
	if force:
		set_meta("lod_distribution", distribution)


## 验收用：当前种植结果与 LOD 分布。
func statistics() -> Dictionary:
	var distribution := [0, 0, 0]
	var visible_nodes := 0
	for chunk in _chunks:
		var nodes: Array = chunk["nodes"]
		for index in 3:
			if (nodes[index] as MultiMeshInstance3D).visible:
				distribution[index] += int(chunk["count"])
				visible_nodes += 1
	var triangles := []
	for lod in 3:
		var mesh := _moss_mesh() if kind == Kind.MOSS else _card_mesh(lod)
		triangles.append(mesh.surface_get_array_index_len(0) / 3)
	return {
		"requested": count,
		"placed": _placed,
		"chunks": _chunks.size(),
		"floor_y": _floor_y,
		"kind": kind,
		"lod_visible": distribution,
		"draw_calls": visible_nodes,
		"triangles_per_plant": triangles,
		"near_distance": near_distance,
		"mid_distance": mid_distance,
		"forms": Array(forms),
		"sand_only": sand_only and not wall_attach,
		"sand_min_depth": sand_min_depth,
		"rejected_off_sand": _rejected_off_sand,
		"rejected_buried": _rejected_buried,
		"require_same_level": require_same_level,
		"level_tolerance": level_tolerance,
		"rejected_off_level": _rejected_off_level,
		"headroom": headroom,
		"rejected_no_headroom": _rejected_no_headroom,
		"wall_attach": wall_attach,
		"wall_max_tilt": wall_max_tilt,
		"wall_min_tilt": wall_min_tilt,
		"wall_min_height": wall_min_height,
		"wall_max_height": wall_max_height,
		"wall_sky_reach": wall_sky_reach,
		"wall_side_reach": wall_side_reach,
		"wall_lean": wall_lean,
		"rejected_wall": _rejected_wall,
		"wall_reasons": _wall_reasons,
		"plant_positions": _plant_positions,
		"plant_normals": _plant_normals,
		"plant_up_dirs": _plant_up_dirs,
		"plant_roots": _plant_roots,
	}
