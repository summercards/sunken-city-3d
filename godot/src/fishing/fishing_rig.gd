extends Node3D
## 钓鱼的表现层载体：鱼竿实例 + 钓线 / 浮漂 / 渔获这些「不进模型」的运行时几何。
##
## 分层与 rowing 同一原则 —— rig 拥有竿和挂点，动作（fishing_action.gd）只读它给的
## 全局坐标去摆 IK，不反过来写 rig 的 transform。规则（现在到哪一步、这一竿钓到什么）
## 在 fishing_service.gd，本文件不知道任何玩法状态。
##
## 为什么不让鱼竿挂在 Character.item_socket 上：那个 socket 跟着手骨走，手往哪抬竿就
## 往哪歪，握点和竿身方向耦合在一起没法单独调。这里反过来 —— 竿的姿态由本文件按
## 「抛 / 持 / 提 / 举」四段自己插值，双手用 IK 贴到 GripRight / GripLeft 上。
##
## 鱼竿模型（art_source/items/fishing_rod/v002/fishing_rod.manifest.json）：
##   · 原点 = 右手握点 GripRight，竿身沿 +Y，导环与绕线轮朝 -Z；
##   · Upper 节点是唯一带子节点的节点，节点原点就在弯竿关节（bend_joint_y = 1.42），
##     运行时绕它转就是弯竿；竿尖 Tip 是 Upper 的子节点（沿竿 2.44 m）。
##   · 钓线起点 LineStart 是根级节点（绕线轮出线口），所以出线方向不随弯竿变化。
##
## v002（2026-12-09）：v001 竿长 1.86 m、竿身根部半径 12.5 mm，在跟随相机约 38° 俯视的
## 实机画面里只有 1–2 像素宽，用户反馈「根本看不到」。v002 竿长 2.60 m、竿身整体约 ×1.75，
## 握点位置（GripRight = 原点、GripLeft = 0.28 m）不动，所以手臂 IK 与可达求解不用改。
##
## ⚠️ 水花**不是** rig 的子节点（影子是）。原因见 `_build_effects()`：鱼逃走那一朵必须活过
## 收竿，而 `top_level` 只脱离变换继承、**不脱离可见性继承** —— 挂在 rig 下的话
## `rig.visible = false` 会连带把它藏掉。

const ROD_SCENE := preload("res://assets/models/items/fishing_rod/v002/fishing_rod.glb")
const FishMeshes = preload("res://src/diving/fish_mesh_library.gd")
const CATCH_SHADER := preload("res://shaders/fish_catch.gdshader")
const ItemDB := preload("res://src/inventory/item_db.gd")
const SplashScript := preload("res://src/fishing/fishing_splash.gd")
const ShadowScript := preload("res://src/fishing/fishing_shadow.gd")

## 手在握点上的落点：手掌中心比「握点标记」略靠竿身内侧一点，IK 目标才落在虎口。
const PALM_INSET := 0.012

## 钓线 / 浮漂的颜色。线要够亮才在深色水面读得出，但太白会抢戏。
const LINE_COLOR := Color(0.97, 0.98, 0.94, 1.0)
const BOB_TOP := Color("#ff5f3d")
const BOB_BELLY := Color("#fff6e6")
const BOB_STEM := Color("#244757")
## 浮漂尺寸（米）。俯视机位下要比鱼群里的单条鱼小一号才不抢，但也不能小到看不见。
const BOB_RADIUS := 0.075
const BOB_HEIGHT := 0.26
## 浮漂立在水里的比例：浮漂总高的一半多一点露在水面上。
const BOB_FLOAT := 0.58
## 咬钩时整只漂往下按的深度（米）。比「全沉」浅 —— 全沉会看不见目标，玩家读不出「咬了」。
const BOB_BITE_SINK := 0.16

## 钓线网格：每帧现算的一根**多段管状网格**（ImmediateMesh），沿一条带垂度与甩动的曲线铺开。
##
## 2026-12-10 用户要求「鱼线要有弯曲的甩动动画，把鱼线的面增加，不用省面，动画做足，要丝滑」。
## v001/v002 是两段 BoxMesh 拼一个折线（竿尖→中点→终点），只有中间一个折角，
## 读不出「线是软的」，更没有甩动。现在改成：
##   · 曲线 = 二次贝塞尔（竿尖 → 控制点 → 终点），控制点带**弹簧阻尼**跟随目标位置，
##     竿尖或终点一动，控制点滞后半拍，线自然甩起来又收回去 —— 丝滑感的来源；
##   · 甩动 = 沿线的行波（横向 + 纵向各一路），包络 `sin(πt)` 保证两端钉死在竿尖与浮漂上；
##   · 面数 = LINE_SEGMENTS 段 × LINE_SIDES 边，不省面。
##
## 粗细按实机像素反推：1440×900、相机距离角色约 29 m 时，1 像素约 2 cm。
## v001 用 10 mm（半像素），线在画面里是断续的虚线；这里给到 26 mm（约 1.3 像素），
## 再粗就成了一根棍子 —— 线是「读得出有」，不是「抢戏」。
const LINE_THICKNESS := 0.026
## 沿线的分段数与每段截面边数。40 × 8 = 320 个四边形，一帧重算一次，开销可忽略。
const LINE_SEGMENTS := 40
const LINE_SIDES := 8
## 线在空中松弛时的下垂量（米，按线长比例）。真线不会绷成直线，但没有风的时候也不该拖到水里。
const LINE_SAG := 0.085
## 控制点弹簧：刚度与阻尼。欠阻尼（阻尼 < 2√刚度）才会甩过头再收回来。
const LINE_SPRING := 30.0
const LINE_DAMPING := 7.5
## 行波甩动：幅度（米，按线长缩放）、沿线的波数、传播角速度（弧度/秒）。
const LINE_WHIP_AMPLITUDE := 0.20
const LINE_WHIP_WAVES := 2.4
const LINE_WHIP_SPEED := 13.0
## 线静止时也保留的一点呼吸幅度（米，按线长缩放）—— 完全绷直的线读起来像一根棍子。
const LINE_IDLE_WAVE := 0.012

## 竿尖沿竿身的高度（米）与弯竿关节高度。动作层按它采样竿身做净空判定，
## 取不到 Tip 节点时的兜底也用它 —— 与 v002 manifest 的 `bend_joint_y` / markers.Tip 同源。
const ROD_TIP_Y := 2.44
const ROD_JOINT_Y := 1.42

## 渔获出水时在镜头前的展示尺寸（米）。鱼种表里的模型尺寸是鱼群里的真实体型，
## 举在手里按原尺寸读不出「钓到了什么」，这里统一放大到能看清轮廓的档。
##
## 2026-12-11 换模型后三档数值**跟着换了**：旧的 animal_mesh 拼件「身体 + 尾鳍」总长是
## 身体 hull 的 1.46 倍，而旧版按 hull 归一（账本记为遗留：鲱鱼标称 0.47 m、实测 0.65 m）。
## 换成整条鱼的模型后网格全长就是体长，再给旧标称值会小一圈 —— 0.52 m 那档原来屏幕上
## 实际呈现 0.76 m。这里直接给「旧版实际呈现的长度」，观感不变。
const CATCH_DISPLAY_SPAN := 0.73
## 海底鱼模型（`sea_fish.fbx` 近景 LOD）烘焙后的体长是 1.0 m，**吻端在 -Z**。
## 渔获的挂点与展示尺寸都以这个口径为准 —— 旧版 animal_mesh 的扁胖型原长 0.6 m、
## 吻端在 +Z，两者朝向相反且尺寸口径不同，换模型时两处都要换算。
const CATCH_MODEL_LENGTH := 1.0
## 体长 → 展示尺寸的映射（对数）：3 cm 的海蝴蝶与 5 m 的鲸鲨不能都举成同一个尺寸。
## 中等鱼（40 cm）是 `CATCH_DISPLAY_SPAN`；按体长在 [CATCH_SPAN_MIN, CATCH_SPAN_MAX] 之间
## 浮动，同一鱼种里大个的那条举起来也明显更大 —— 破纪录的那一竿要能一眼看出「这条更大」。
const CATCH_SPAN_MIN := 0.42
const CATCH_SPAN_MAX := 1.29
const CATCH_LENGTH_REF := 40.0
## 体长每翻一倍，展示尺寸放大这么多。1.32 让 5 cm → 0.42 m、40 cm → 0.73 m、500 cm → 1.29 m。
const CATCH_LENGTH_POWER := 0.40
## 体长未知（0）时的兜底：按中等鱼的档位给。
const CATCH_SPAN_FALLBACK := 0.73

## 渔获三段色带（背 / 体侧 / 腹）与鳍色从物品色派生的规则。
##
## 2026-12-11 目检近景发现第一版配色读不出分区：`belly = lighten(0.55)`、
## `fin = lighten(0.18)` 把三者全推向近白 —— 而 80 种鱼的物品色亮度都在 140–222
## （都偏亮），再叠 `EMISSION = base × color_preserve` 直接冲顶截断，整条鱼一片纯色
## （轮廓是对的，鳍 / 眼睛 / 背腹渐变全看不见）。
## 现在：体侧保持物品色（玩家认得出这是哪条鱼），背压暗、鳍加饱和再压暗、腹才提亮。
const CATCH_BACK_DARKEN := 0.52
const CATCH_FIN_DARKEN := 0.72
const CATCH_FIN_SATURATE := 1.35
const CATCH_BELLY_LIGHTEN := 0.50

var rod: Node3D
var upper: Node3D
var tip: Node3D
var line_start: Node3D
var grip_right: Node3D
var grip_left: Node3D
var reel_crank: Node3D
var _crank_rest := Transform3D.IDENTITY

## 运行时几何。全部由本文件创建并持有，动作层只读它们的全局坐标。
var line: MeshInstance3D
var bobber: Node3D
var _bob_body: Node3D
var catch: Node3D
## 渔获网格实例。摆尾走着色器（`fish_catch.gdshader` 按 UV.x 脊椎参数做），
## 所以这里**不再有 Tail 节点** —— 与钓点黑影同一套做法。
var _catch_mesh: MeshInstance3D
var _catch_material: ShaderMaterial
var _catch_item := ""
## 这一竿渔获的体长（厘米）。0 表示未知（按中等鱼的档位显示）。
var _catch_length := 0.0
## 一次性水花（落水 / 咬钩 / 出水）与咬钩前的水下鱼影。
var splash: Node3D
var shadow: Node3D
## 上一帧看到的阶段 —— 阶段切换时才发一次性水花。
var _phase_seen := ""
## 上一帧的「鱼情键」：`(phase, mood, 还剩几次探饵)` 拼成的串。
##
## 为什么不用事件信号而用状态键：规则层 tick 与表现层 sample 是两个调用方，
## 事件队列一旦有一帧没读到就永久丢了；状态键是幂等的，漏一帧下一帧照样对得上。
## 探饵的每一次轻点（`nibbles_left` 递减）都会让键变一次 —— 每次都发一下小水花。
var _mood_key_seen := ""
## 这一竿的鱼情档案（`power` 力气 / `splash` 水花倍数 / `shake` 抖动强度）。
## 反馈强度一律乘它 —— 小鱼轻、大鱼重，「根据鱼的不同情况做不同反馈」就落在这里。
var _temper: Dictionary = {}
## 钓线：一根每帧现算的管状网格 + 一个带弹簧阻尼的贝塞尔控制点。
var _line_mesh: ImmediateMesh
var _line_ctrl := Vector3.ZERO
var _line_ctrl_vel := Vector3.ZERO
## 线还没出现过（第一次显示 / 收竿后重新抛）时为假：控制点直接落在目标上，不从旧位置甩过来。
var _line_ready := false
## 行波甩动能量（0..1）：竿尖或终点动得越快、鱼挣扎越凶，甩得越明显；自己不喂能量时会衰减。
var _whip := 0.0
## 当前阶段与挣扎强度：由 sync_geometry 每帧写入，_sync_line / _sync_catch 读。
var _phase_now := ""
var _thrash := 0.0
## 渔获已经离水、竿收起、单手拿着鱼。此时竿与钓线都不再显示。
var _held := false
## 收竿过渡进度（0..1）：竿随它缩短消失。
var _stow := 0.0
## 尾鳍摆动相位（累加，不是 `_time * 速率` —— 挣扎时速率会变，乘出来会跳相位）。
var _tail_phase := 0.0
## 举在手里时尾鳍还剩多少扑腾（0..1）。
var _wag := 0.0

## 浮漂当前所在的全局位置（钓线终点）。落水后由本文件按浪面维护。
var bob_position := Vector3.ZERO
## 最近一帧的落水点、该点浪面高度与这一竿的水花倍数。逃鱼水花在收竿**之后**才发，
## 那时已经没人再喂 `sync_geometry`、而 `clear_effects()` 又把 `_temper` 清空了 ——
## 这三个量必须在这里另存一份。
var _last_anchor := Vector3.ZERO
var _last_surface := 0.0
var _last_gain := 1.0
## 抛竿飞行中的浮漂：起点 / 终点 / 已飞时间 / 飞行时长。-1 表示不在飞行。
var _flight_time := -1.0
var _flight_duration := 0.0
var _flight_from := Vector3.ZERO
var _flight_to := Vector3.ZERO

## 竿身当前弯折（绕 Upper 的 X 轴，弧度）。由动作层通过 set_bend 提交。
var _bend := 0.0
## 绕线轮摇柄累计转角（收线时转得快）。
var _crank := 0.0
var _time := 0.0

var water: MeshInstance3D


func _ready() -> void:
	rod = ROD_SCENE.instantiate()
	rod.name = "FishingRod"
	add_child(rod)
	upper = rod.get_node_or_null("Upper")
	tip = rod.get_node_or_null("Upper/Tip")
	line_start = rod.get_node_or_null("LineStart")
	grip_right = rod.get_node_or_null("GripRight")
	grip_left = rod.get_node_or_null("GripLeft")
	reel_crank = rod.get_node_or_null("ReelCrank")
	if reel_crank != null:
		_crank_rest = reel_crank.transform
	# 竿身不能吃角色阴影以外的额外开销：这是一根跟着手走的细长物，投影关掉。
	for visual in rod.find_children("*", "MeshInstance3D", true, false):
		(visual as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_line()
	_build_bobber()
	_build_effects()
	visible = false


## 水花与鱼影都是 top_level：它们跟的是**世界里的落水点**，不该跟着竿转。
##
## 但两者的挂点**刻意不同**：
##   · 影子挂在本节点下 —— 它只在等待 / 咬饵期存在，收竿必须跟着一起藏；
##   · 水花挂到**父节点**下 —— 跑鱼 / 吓跑那一朵是在收竿**之后**才发的（规则层 `_finish()`
##     同步发 resolved → 主场景当场 retire，之后表现层再也不会被 sample），
##     挂在 rig 下会被 `rig.visible = false` 连带藏掉，那朵水花就白发了。
##     （实测：`top_level` 只脱离变换继承，可见性仍然跟着父节点走。）
func _build_effects() -> void:
	splash = SplashScript.new()
	splash.name = "FishingSplash"
	splash.top_level = true
	var host := get_parent() if get_parent() != null else self
	host.add_child(splash)
	shadow = ShadowScript.new()
	shadow.name = "Shadow"
	add_child(shadow)


func _build_line() -> void:
	line = MeshInstance3D.new()
	line.name = "FishingLine"
	# 每帧重建的管状网格：不用 BoxMesh —— 盒子只能摆直线段，线要「软」就必须沿曲线铺。
	_line_mesh = ImmediateMesh.new()
	line.mesh = _line_mesh
	line.material_override = _line_material()
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 钓线是「世界空间里的一根线」，不能当竿的子节点（否则线会跟着竿一起转）。
	# 用 top_level 保持全局变换，网格直接写世界坐标。
	line.top_level = true
	line.visible = false
	add_child(line)


## 钓线材质：**不透明**的普通 StandardMaterial3D。
##
## 2026-12-09 用户反馈「鱼线会和海水的 shader 冲突导致看不见」。根因不在颜色，在透明度：
## 水面（shaders/water.gdshader）是 `blend_mix` + `depth_draw_always` + `render_priority = 2`，
## 并且读 `hint_screen_texture` / `hint_depth_texture` 做折射与深度吸收。钓线原来挂
## `TRANSPARENCY_ALPHA`，于是和水面挤进同一个透明队列 —— 钓线不写不透明通道深度，
## 水面读到的深度图里根本没有线，折射采样把它当「水下没有东西」，整条线被水色吃掉。
##
## 改成不透明后，线进的是不透明通道：先写深度，再被水面的折射/吸收按真实深度合成。
## 浮在水面之上的那一大段本就不该被水影响，这一改顺带把「线被水染青」也去掉了。
## 不发光、不吃光照（unshaded）：线是一根 26 mm 的细条，任何受光都会让它一闪一闪地跳。
func _line_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = LINE_COLOR
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _build_bobber() -> void:
	bobber = Node3D.new()
	bobber.name = "Bobber"
	bobber.top_level = true
	bobber.visible = false
	add_child(bobber)
	_bob_body = Node3D.new()
	_bob_body.name = "Body"
	bobber.add_child(_bob_body)
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 8
	# 上半个橙红球 + 下半个米白球：俯视时顶部那一点红就是「目标在哪」的读点。
	var top := MeshInstance3D.new()
	top.mesh = sphere
	top.scale = Vector3(BOB_RADIUS, BOB_RADIUS * 0.9, BOB_RADIUS)
	top.position.y = BOB_HEIGHT * 0.5 - BOB_RADIUS * 0.9
	top.material_override = _flat(BOB_TOP)
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bob_body.add_child(top)
	var belly := MeshInstance3D.new()
	belly.mesh = sphere
	belly.scale = Vector3(BOB_RADIUS * 0.92, BOB_HEIGHT * 0.5, BOB_RADIUS * 0.92)
	belly.position.y = BOB_HEIGHT * 0.25
	belly.material_override = _flat(BOB_BELLY)
	belly.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bob_body.add_child(belly)
	# 漂尾：一根细杆，咬钩时往水里按的就是它。
	var stem := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.006
	cylinder.bottom_radius = 0.006
	cylinder.height = BOB_HEIGHT * 0.85
	cylinder.radial_segments = 6
	stem.mesh = cylinder
	stem.position.y = BOB_HEIGHT * 0.92
	stem.material_override = _flat(BOB_STEM)
	stem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bob_body.add_child(stem)


func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.7
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return mat


# ------------------------------------------------------------------ 供动作层读取的挂点

func grip_target_right() -> Vector3:
	if grip_right == null:
		return rod.global_position
	return grip_right.global_position + rod.global_basis.y * PALM_INSET


func grip_target_left() -> Vector3:
	if grip_left == null:
		return rod.global_position + rod.global_basis.y * 0.28
	return grip_left.global_position + rod.global_basis.y * PALM_INSET


func tip_position() -> Vector3:
	return tip.global_position if tip != null else rod.global_position + rod.global_basis.y * ROD_TIP_Y


## 该点此刻的**绝对**浪面高度（米，世界 y）。
##
## ⚠️ `water.sample_surface().x` 返回的是波高**位移**（0 附近），**不是**绝对水高 ——
## 水面节点自己还坐在 `WATER_LEVEL`（1.12 m）上。2026-12-11 用户反馈「浮标不要到水下去，
## 应该在水面跟着水面一起动」：实测整只浮漂沉在浪面下 0.75–1.16 m，根因就是这里少了
## `water.global_position.y`。`fish_school_visual.animate()` 踩过同一个坑并已修
## （见那里的 `surface_local`），钓鱼这侧当时没跟着修。
##
## 这是**唯一口径点**：落水点（`fishing_action._cast_anchor` / `main._fishing_anchor`）、
## 浮漂站位、水花、水下鱼影、渔获出水轨迹全从这里取浪面，改一处就全对。
func surface_height(x: float, z: float) -> float:
	if water != null:
		return water.global_position.y + water.sample_surface(Vector2(x, z)).x
	return global_position.y


func line_start_position() -> Vector3:
	return line_start.global_position if line_start != null else rod.global_position + rod.global_basis.y * 0.17


## 弯竿：绕 Upper 的 X 轴掰，让竿梢朝 `toward`（世界方向）弯 `angle` 弧度。
##
## 为什么传方向而不是传带符号的角度：绕 X 正转是把竿的 +Y 转向 +Z，符号对不对取决于
## 竿此刻怎么拿（放平时工作侧朝上、竖起来时朝前）。第一版把符号写死在表里，
## 提竿看起来像把鱼往天上顶而不是从水里拎。这里按「竿梢该往哪边弯」现算符号，
## 换姿势、换握法都不用再改表。
func set_bend(angle: float, toward: Vector3) -> void:
	_bend = clampf(angle, -0.9, 0.9)
	if upper == null:
		return
	# 绕本地 X 正转 → 竿梢移向本地 +Z。所以 toward 落在 +Z 一侧就是正角。
	upper.rotation.x = _bend * (1.0 if toward.dot(rod.global_basis.z) >= 0.0 else -1.0)


func bend() -> float:
	return _bend


## 收线摇柄：turn 为本帧转过的弧度。
func crank(turn: float) -> void:
	_crank += turn
	if reel_crank != null:
		reel_crank.transform = _crank_rest * Transform3D(Basis(Vector3.RIGHT, _crank), Vector3.ZERO)


# ------------------------------------------------------------------ 浮漂 / 钓线 / 渔获

## 把浮漂抛出去。from 是出手点，to 是落水点，duration 是飞行时长。
func launch_bobber(from: Vector3, to: Vector3, duration: float) -> void:
	_flight_from = from
	_flight_to = to
	_flight_duration = maxf(duration, 0.05)
	_flight_time = 0.0
	bob_position = from
	bobber.visible = true


## 浮漂是否还在空中。
func bobber_in_flight() -> bool:
	return _flight_time >= 0.0


func hide_bobber() -> void:
	_flight_time = -1.0
	bobber.visible = false


## 浮漂在水面上的站立位置：浪面高度 + 浮力比例。sink 0..1 是咬钩下压量。
func bobber_float_position(anchor: Vector3, sink: float) -> Vector3:
	return Vector3(anchor.x, surface_height(anchor.x, anchor.z) + BOB_HEIGHT * (BOB_FLOAT - 0.5) - sink * BOB_BITE_SINK, anchor.z)


## 抛竿飞行动画：一道抛物线，起点出手点、终点落水点，中途抬高一截。
func _flight_position(t: float) -> Vector3:
	var k := clampf(t, 0.0, 1.0)
	var flat := _flight_from.lerp(_flight_to, k)
	# 抛物线顶点按飞行距离给，短线不会飞上天、长线不会贴水面。
	var distance := _flight_from.distance_to(_flight_to)
	var apex := lerpf(0.35, 1.25, clampf(distance / 6.0, 0.0, 1.0))
	return flat + Vector3.UP * sin(k * PI) * apex


## 每帧更新运行时几何。落水点 anchor_world 是钓线在水里的那一端；
## `sink` 0..1 是浮漂下压量；`bob_visible` 决定浮漂此刻是否该露出来。
##
## `phase` / `progress` 来自规则层（fishing_service），这里只读它们来驱动水花与鱼影：
## 水花是**一次性事件**（落水 / 咬钩 / 出水各发一次），鱼影是**持续状态**（等待期游近）。
## 阶段切换的那一帧由 `_phase_seen` 记住，事件只在切换时发一次。
func sync_geometry(delta: float, anchor_world: Vector3, sink: float, bob_visible: bool,
		phase := "", progress := 0.0, away := Vector3.FORWARD, mood := "", thrash := 0.0,
		temper := {}, nibbles := 0) -> void:
	_time += delta
	_phase_now = phase
	_thrash = clampf(thrash, 0.0, 1.0)
	_temper = temper if temper is Dictionary else {}
	var surface := surface_height(anchor_world.x, anchor_world.z)
	_last_anchor = anchor_world
	_last_surface = surface
	_last_gain = float(_temper.get("splash", 1.0))
	if _flight_time >= 0.0:
		_flight_time += delta
		bob_position = _flight_position(_flight_time / _flight_duration)
		if _flight_time >= _flight_duration:
			bob_position = anchor_world
			_flight_time = -1.0
			# 落水：水花 + 水面涟漪，浮漂就地站住。
			_splash_at(anchor_world, surface, 1.0)
	elif bob_visible:
		bob_position = bobber_float_position(anchor_world, sink)
	bobber.visible = bob_visible or _flight_time >= 0.0
	bobber.global_position = bob_position
	# 漂身随浪轻晃，咬钩时抖得厉害。抖动幅度按这一竿的力气给（`shake`）——
	# 小鱼咬钩时漂只是轻轻点，鲸鲨咬钩时漂会抖得像要断。
	var shake := float(_temper.get("shake", 0.7))
	if bobber.visible:
		var wobble := 0.05 + (0.14 + 0.16 * shake) * sink
		_bob_body.rotation.z = sin(_time * 2.3) * wobble
		_bob_body.rotation.x = cos(_time * 1.9) * wobble
	_emit_phase_events(phase, anchor_world, surface, away)
	_emit_mood_events(phase, mood, nibbles, anchor_world, surface, away)
	if shadow != null:
		# 体长一起给：影子大小与这一竿真钓上来的那条对得上。
		shadow.sync(delta, anchor_world, surface, phase, progress, away, _catch_length, mood, _temper)
	_sync_line(delta)
	_sync_catch(delta)


## 阶段切换时发一次性水花。这是「状态会变化」的落点：
## 咬钩 = 鱼在下面顶漂的水花，提竿出水 = 整条鱼离开水面的大水花。
## 强度一律乘这一竿的 `splash`（力气大 → 水花大）。
func _emit_phase_events(phase: String, anchor: Vector3, surface: float, _away: Vector3) -> void:
	if phase == _phase_seen:
		return
	_phase_seen = phase
	var gain := float(_temper.get("splash", 1.0))
	match phase:
		"biting":
			_splash_at(anchor, surface, 0.55 * gain)
		"landing":
			# 鱼被提出水那一下（与 fishing_action 的渔获出水时刻同一份口径）。
			_splash_at(anchor, surface, 1.6 * gain)
		"idle", "casting":
			if shadow != null:
				shadow.hide_shadow()
	# ⚠️ 这里**不能**有 `done` 分支：规则层 `_finish()` 是同步发 `resolved` 的，
	# 主场景收到后当场 `_end_fishing()` → `retire()`，此后 `sample()` 直接返回，
	# 本函数再也等不到 `phase == "done"` 那一帧。跑鱼 / 吓跑的水花走 `escape_splash()`，
	# 由主场景在收竿之后显式调用。


## 鱼情切换时发一次性反馈：影子出现、每一次探饵轻点。
##
## 键 = `phase + mood + 还剩几次探饵`。探饵的每一次轻点都会让键变一次，
## 所以每一下都有一朵小水花 —— 玩家靠它数「它到底试探了几下」，也更容易看出
## 「这一次比上一次沉得深」还是「它已经走了」。
func _emit_mood_events(phase: String, mood: String, nibbles: int,
		anchor: Vector3, surface: float, away: Vector3) -> void:
	var key := "%s/%s/%d" % [phase, mood, nibbles]
	if key == _mood_key_seen:
		return
	var previous := _mood_key_seen
	_mood_key_seen = key
	if phase != "waiting":
		return
	var gain := float(_temper.get("splash", 1.0))
	var depth := float(_temper.get("nibble_depth", 0.42))
	if mood == "pass" and previous.begins_with("waiting/lurk"):
		# 鱼影出现：在它入场的那一侧搅出一圈涟漪（不是水花 —— 那是「砸进水里」）。
		# 玩家读出「那边有东西出现了」，而不是「漂动了一下」。
		# 距离与影子的入场距离同源（ShadowScript.APPROACH_DISTANCE），不写死 ——
		# 涟漪要落在影子真的出现的那一点上，改了一边另一边不能悄悄分叉。
		_ripple_at(anchor + away.normalized() * ShadowScript.APPROACH_DISTANCE, 0.55)
	elif mood == "nibble":
		# 探饵：鱼嘴撞漂。力度按这一竿的探饵深度给 —— 小鱼只是碰一下，大鱼会把漂拽下去一截。
		_splash_at(anchor, surface, lerpf(0.30, 0.62, depth) * gain)


## 在 `at` 处发水花，并让水面涟漪槽位配一圈。
##
## 涟漪与水花是两层：涟漪改水面法线（很淡），水花是看得见的白点与白环。
## 只有涟漪时玩家读不出「有东西砸进水里」；只有水花时水面本身没有波动。
func _splash_at(at: Vector3, surface: float, strength: float) -> void:
	if splash != null:
		splash.burst(Vector3(at.x, surface, at.z), strength)
	_ripple_at(at, clampf(0.45 + 0.35 * strength, 0.3, 1.0))


## 鱼逃走时在漂的位置留一朵水花。由主场景在**收竿之后**调（reason = escaped / early）。
##
## 2026-12-11 用户要求「鱼的反馈要多一些」：旧版跑鱼 / 吓跑**完全没有反馈**，玩家只看到
## 浮漂消失，不知道发生了什么。收竿（cancelled）不该有水花 —— 那是玩家自己收的。
##
## 强度照样乘这一竿的力气（大鱼逃走时水花也大）。倍数取 `_last_gain` 而不是 `_temper` ——
## 调用发生在 `clear_effects()` 之后，那时 `_temper` 已经被清空了。
func escape_splash(strength := 0.5) -> void:
	_splash_at(_last_anchor, _last_surface, strength * _last_gain)


## 只发水面涟漪（不扬水花）：水下的东西搅动水面时用 —— 它没有「砸进水里」那么大的动静。
func _ripple_at(at: Vector3, strength: float) -> void:
	if water != null and water.has_method("emit_ripple"):
		water.emit_ripple(Vector2(at.x, at.z), clampf(strength, 0.2, 1.0))


## 收竿时把一次性的东西全收掉（幂等：主场景有四条路径会走到这里）。
func clear_effects() -> void:
	if splash != null:
		splash.clear()
	if shadow != null:
		shadow.hide_shadow()
	_phase_seen = ""
	_mood_key_seen = ""
	_temper = {}
	# 下一次出线时控制点直接从目标位置起步，不要从上一竿的旧位置甩过来。
	_line_ready = false
	_whip = 0.0
	_line_ctrl_vel = Vector3.ZERO


## 钓线：每帧沿一条带垂度与甩动的曲线铺一根多段管子。
##
## 曲线的三个量：
##   · 起点 = 竿尖，终点 = 浮漂（或出水后的渔获）—— 两端钉死，不会脱手；
##   · 控制点 = 二次贝塞尔的控制点，带**弹簧阻尼**跟随「中点 − 垂度」这个静止目标。
##     竿尖一甩、浮漂一沉、渔获出水，控制点都滞后半拍，线自然甩过头再收回来 ——
##     「丝滑」不是把插值做慢，而是让线有惯性；
##   · 行波 = 沿线的正弦波，包络 `sin(πt)` 保证两端仍然钉在原位。
##     幅度由 `_whip` 喂能：鱼挣扎、竿尖运动都会把能量顶上去，静止时自己衰减。
func _sync_line(delta: float) -> void:
	# 单手拿鱼时竿和线都已经收起来了：不能再画，否则线会从看不见的竿尖垂下来。
	if _held:
		line.visible = false
		_line_ready = false
		return
	# 只画「竿尖 → 浮漂/渔获」，出线口到竿尖那一小段贴在竿身上看不见。
	# 线的显隐跟着「线那一头有没有东西」走，而不是跟着 launch_bobber 的历史状态 ——
	# 收竿后浮漂已经藏了，线不能还挂在那儿。
	var has_end := bobber.visible or (catch != null and catch.visible)
	var end := bob_position
	var holding := catch != null and catch.visible
	if holding:
		end = catch.global_position
	var from := tip_position()
	var span := end - from
	var length := span.length()
	var show := has_end and length >= 0.02
	line.visible = show
	if not show:
		_line_ready = false
		return
	# 垂度：线越长越松。空中飞行最松、落水后收紧、拎着鱼时基本绷直。
	var slack := 1.0 if _flight_time >= 0.0 else (0.30 if holding else 0.55)
	var rest := from + span * 0.5 - Vector3.UP * (LINE_SAG * length * slack)
	if not _line_ready:
		_line_ctrl = rest
		_line_ctrl_vel = Vector3.ZERO
		_line_ready = true
	else:
		# 弹簧阻尼积分。帧间隔封顶 0.05：切场景 / 抓图工具一次推好几秒时不能把控制点甩飞。
		var step := clampf(delta, 0.0, 0.05)
		var accel := (rest - _line_ctrl) * LINE_SPRING - _line_ctrl_vel * LINE_DAMPING
		_line_ctrl_vel += accel * step
		_line_ctrl += _line_ctrl_vel * step
	# 甩动能量：鱼在挣扎 + 控制点自己被甩得厉害都会喂能；不喂时按指数衰减。
	var drive := _thrash * 0.85 + clampf(_line_ctrl_vel.length() * 0.22, 0.0, 0.55)
	_whip = maxf(_whip * exp(-maxf(delta, 0.0) * 2.4), clampf(drive, 0.0, 1.0))
	var amplitude := (LINE_IDLE_WAVE + LINE_WHIP_AMPLITUDE * _whip) * length
	# 行波的两个横向：水平面内垂直于线的那一路 + 竖直那一路。相位错开四分之一圈，
	# 波峰才不会总落在同一个方向上（那读起来像线在原地左右摆，而不是甩）。
	var direction := span / maxf(length, 0.001)
	var flat := Vector3(direction.x, 0.0, direction.z)
	var side := flat.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.0001 else Vector3.RIGHT
	var points := PackedVector3Array()
	points.resize(LINE_SEGMENTS + 1)
	for i in LINE_SEGMENTS + 1:
		var t := float(i) / float(LINE_SEGMENTS)
		var a := (1.0 - t) * (1.0 - t)
		var b := 2.0 * (1.0 - t) * t
		var c := t * t
		var envelope := sin(t * PI)
		var phase := t * LINE_WHIP_WAVES * TAU - _time * LINE_WHIP_SPEED
		var p := from * a + _line_ctrl * b + end * c
		p += side * (sin(phase) * amplitude * envelope)
		p += Vector3.UP * (cos(phase * 0.83 + 0.6) * amplitude * 0.55 * envelope)
		points[i] = p
	_rebuild_line_mesh(points)


## 把一串中心线点铺成管状网格：LINE_SEGMENTS 段 × LINE_SIDES 边，不省面。
##
## 每点取切线方向建一个截面坐标系（side / up），相邻两圈之间连成四边形。
## 材质是 unshaded + 双面，所以只写顶点与法线，不写 UV。
func _rebuild_line_mesh(points: PackedVector3Array) -> void:
	_line_mesh.clear_surfaces()
	var radius := LINE_THICKNESS * 0.5
	var rings: Array = []
	rings.resize(points.size())
	for i in points.size():
		# 切线取相邻两点的连线；端点用单侧差分。
		var before := points[maxi(i - 1, 0)]
		var after := points[mini(i + 1, points.size() - 1)]
		var tangent := after - before
		tangent = tangent.normalized() if tangent.length_squared() > 0.000001 else Vector3.DOWN
		var side := tangent.cross(Vector3.UP)
		side = side.normalized() if side.length_squared() > 0.0001 else Vector3.RIGHT
		var up := side.cross(tangent).normalized()
		var ring: Array = []
		ring.resize(LINE_SIDES)
		for k in LINE_SIDES:
			var angle := TAU * float(k) / float(LINE_SIDES)
			ring[k] = points[i] + (side * cos(angle) + up * sin(angle)) * radius
		rings[i] = ring
	_line_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in LINE_SEGMENTS:
		var near: Array = rings[i]
		var far: Array = rings[i + 1]
		for k in LINE_SIDES:
			var next := (k + 1) % LINE_SIDES
			var a: Vector3 = near[k]
			var b: Vector3 = near[next]
			var c: Vector3 = far[next]
			var d: Vector3 = far[k]
			_line_mesh.surface_add_vertex(a)
			_line_mesh.surface_add_vertex(b)
			_line_mesh.surface_add_vertex(c)
			_line_mesh.surface_add_vertex(a)
			_line_mesh.surface_add_vertex(c)
			_line_mesh.surface_add_vertex(d)
	_line_mesh.surface_end()



# ------------------------------------------------------------------ 渔获

## 挂上渔获。item_id 为空表示这一竿没钓到 / 还在水里。
##
## `length_cm` 是这一竿钓到的体长（0 = 未知）：决定举在手里的尺寸。
##
## 2026-12-11 用户要求「钓鱼的过程中的那个鱼的模型也要换掉」：渔获与咬钩前的水下鱼影、
## 钓点黑影统一用海底鱼模型（`sea_fish.fbx` 近景 LOD，647 面）。旧的 animal_mesh
## 「椭球 + 背脊高光 + 两颗眼珠 + 三角扇尾鳍」在这个机位下读成一根香肠。
## 换模型后挂点与朝向都要跟着换：**吻端在 -Z**（旧版 +Z）、**体长归一 1.0 m**（旧版 0.6 m）。
func set_catch(item_id: String, length_cm := 0.0) -> void:
	if item_id == _catch_item and is_equal_approx(length_cm, _catch_length):
		return
	_catch_item = item_id
	_catch_length = length_cm
	if catch != null:
		catch.get_parent().remove_child(catch)
		catch.queue_free()
		catch = null
		_catch_mesh = null
		_catch_material = null
	if item_id == "":
		return
	catch = Node3D.new()
	catch.name = "Catch"
	catch.visible = false
	# 渔获挂在竿尖下面（top_level，跟钓线一样不随竿转），出水后由动作层摆位置。
	catch.top_level = true
	add_child(catch)
	var color := ItemDB.color(item_id)
	_catch_mesh = MeshInstance3D.new()
	_catch_mesh.name = "Fish"
	_catch_mesh.mesh = FishMeshes.mesh(0)
	_catch_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 配色走物品表的颜色，三段色带与鳍色由 `catch_palette()` 派生（见该函数注释）。
	_catch_material = ShaderMaterial.new()
	_catch_material.shader = CATCH_SHADER
	var palette := catch_palette(color)
	_catch_material.set_shader_parameter("body_color", palette["body"])
	_catch_material.set_shader_parameter("back_color", palette["back"])
	_catch_material.set_shader_parameter("belly_color", palette["belly"])
	_catch_material.set_shader_parameter("fin_color", palette["fin"])
	_catch_material.set_shader_parameter("eye_color", Color("#112e35"))
	_catch_mesh.material_override = _catch_material
	catch.add_child(_catch_mesh)
	# 展示尺寸：按体长对数映射到 [CATCH_SPAN_MIN, CATCH_SPAN_MAX]。
	# 同一个鱼种里大个的那条举起来明显更大 —— 破纪录要能一眼看出来。
	catch.scale = Vector3.ONE * (_display_span(length_cm) / CATCH_MODEL_LENGTH)
	# 挂点：把模型原点挪到「鱼嘴」。海底鱼模型吻端在 -Z，所以沿 +Z 推回去 ——
	# 这样动作层 `place_catch(mouth, basis)` 直接给「嘴在哪」即可，不用再关心模型原点。
	var bounds := FishMeshes.body_bounds()
	var center: Vector3 = bounds[0]
	var half: Vector3 = bounds[1]
	_catch_mesh.position = -Vector3(0.0, center.y, center.z - half.z)


## 体长 → 展示最长边（米）。0 或负数按中等鱼给。
static func _display_span(length_cm: float) -> float:
	if length_cm <= 0.0:
		return CATCH_SPAN_FALLBACK
	var span := CATCH_DISPLAY_SPAN * pow(length_cm / CATCH_LENGTH_REF, CATCH_LENGTH_POWER)
	return clampf(span, CATCH_SPAN_MIN, CATCH_SPAN_MAX)


## 物品色 → 渔获四色（背 / 体侧 / 腹 / 鳍）。
##
## **体侧必须就是物品色**：玩家靠这个颜色认出「这是哪条鱼」，派生色不能改它的色相。
## 其余三色只做一件事 —— 把分区撑开：
##   · 背：压暗（真鱼背深腹浅，俯视机位下背朝上，压暗才读得出「上面」）；
##   · 鳍：加饱和再压暗（鳍要既不同于体侧也不同于背，否则只是三块同色）；
##   · 腹：提亮，但压在 0.50 —— 0.55 以上会连体侧一起推成近白。
##
## ⚠️ 别再改成「全部 lighten」：80 种鱼的物品色亮度都在 140–222，都偏亮，
## 统一提亮等于没分区（2026-12-11 目检近景就是那么读成一片纯色的）。
static func catch_palette(color: Color) -> Dictionary:
	var fin := Color.from_hsv(color.h, clampf(color.s * CATCH_FIN_SATURATE, 0.0, 1.0),
		color.v * CATCH_FIN_DARKEN, color.a)
	return {
		"body": color,
		"back": Color(color.r * CATCH_BACK_DARKEN, color.g * CATCH_BACK_DARKEN,
			color.b * CATCH_BACK_DARKEN, color.a),
		"belly": color.lightened(CATCH_BELLY_LIGHTEN),
		"fin": fin,
	}


func catch_item() -> String:
	return _catch_item


## 把渔获摆到世界坐标 mouth 处（嘴的位置），头朝下挂在竿尖下的线上。
## basis 由动作层给：默认鱼头朝上（被线拎着），举鱼展示时再转平。
func place_catch(mouth: Vector3, basis: Basis) -> void:
	if catch == null:
		return
	catch.visible = true
	catch.global_transform = Transform3D(basis.scaled(catch.scale), mouth)


## 渔获已离水、竿收起，改为单手拿着鱼。
##
## 2026-12-10 用户要求「上来后收起鱼竿，单手拿着鱼」。从这里起钓线与浮漂都不再画
## （线的那一头已经是手上的鱼了），竿本身由 `set_stow()` 单独控制收起进度。
func set_held(held: bool) -> void:
	_held = held
	if held:
		hide_bobber()
		line.visible = false
		_line_ready = false
		if shadow != null:
			shadow.hide_shadow()
	else:
		_stow = 0.0
		if rod != null:
			rod.visible = true
			rod.scale = Vector3.ONE


## 收竿过渡：0 = 竿正常，1 = 完全收起。动作层在 hold 起步按时间喂它 ——
## 竿缩短消失读作「收竿」，比一帧之内凭空消失要好。
func set_stow(amount: float) -> void:
	_stow = clampf(amount, 0.0, 1.0)
	if rod != null:
		rod.visible = _stow < 0.999
		rod.scale = Vector3.ONE * maxf(1.0 - _stow, 0.001)


func is_held() -> bool:
	return _held


## 渔获尾鳍摆动幅度（0..1）。拿在手里时还在扑腾，离水越久越弱。
func set_catch_wag(amount: float) -> void:
	_wag = clampf(amount, 0.0, 1.0)


func hide_catch() -> void:
	if catch != null:
		catch.visible = false


## 竿尖正下方 drop 处的挂点：鱼嘴被线拎着的默认位置。
func catch_position(drop: float) -> Vector3:
	return tip_position() - Vector3.UP * drop


## 渔获甩尾。挣扎时又快又大，举在手里时慢慢弱下去。
##
## 摆尾由 `fish_catch.gdshader` 按 UV.x 脊椎参数在 GPU 上做（与钓点黑影同一条曲线），
## 这里只每帧喂「摆多快 / 摆多大」两个量。
##
## 幅度以**网格体长 1 m** 为口径（`wag_amp` 的单位是米，不是弧度）：旧版是绕尾柄转一个
## 角度，幅度 0.55 弧度；着色器是整条尾巴横向位移，0.16 m 已经是「扑腾得厉害」。
func _sync_catch(delta: float) -> void:
	if catch == null or not catch.visible or _catch_material == null:
		return
	var rate := lerpf(1.6, 5.0, _thrash if not _held else 0.0)
	var amp := 0.16 if not _held else lerpf(0.03, 0.16, _wag)
	_tail_phase += delta * rate
	_catch_material.set_shader_parameter("wag_rate", rate)
	_catch_material.set_shader_parameter("wag_amp", amp)
