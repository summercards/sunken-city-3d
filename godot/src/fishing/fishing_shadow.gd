extends Node3D
## 咬钩前的水下鱼影：一条深色的鱼，从远处游过来、凑上去试探、咬钩时顶在漂下面。
##
## 2026-12-09 用户要求「鱼来咬钩前，水下会有鱼的影子出现，带有动画」。
## 2026-12-10 用户要求参考动物之森的四段鱼情：游过 / 探饵 / 咬饵 / 挣扎。
## 2026-12-11 用户两条新要求都落在这个文件里：
##   · 「钓鱼的过程中的那个鱼的模型也要换掉」—— 与钓点黑影同一个模型（`sea_fish.fbx`
##     近景 LOD，647 面）与**同一份剪影材质**（`FishMeshes.silhouette_material()`）。
##     旧的 `animal_mesh` 椭球 + 三角扇尾鳍在这个机位下读成一根香肠。
##   · 「不要一下杆就有鱼跑过来」—— 规则层在游过之前加了潜伏段（`mood == "lurk"`），
##     这段**水里什么都没有**，本文件按 mood 直接隐藏。落水 2 秒鱼影就贴上来读成
##     「鱼是被抛竿动作叫来的」，那不是钓鱼。
##
## 影子按 `mood`（不是按 `phase`）摆位置 —— 同样是 waiting，潜伏 / 游过 / 探饵的走法完全不同：
##   · lurk   潜伏：**不出现**（浮漂落水后空竿等口）；
##   · pass   游过：从远处沿一条收拢的弧线游向浮漂，越近越浅（先看到深水里的暗影）；
##   · nibble 探饵：贴着漂打转，每次轻点都往漂上撞一下再退开；
##   · bite   咬饵：嘴顶在漂正下方，跟着漂一起抖。
##
## 为什么是「影子」而不是把真鱼画在水下：真鱼有配色有眼睛，放在浮漂旁边会读成
## 「已经钓上来了 / 鱼群路过」，和咬钩前的状态不符。这里只给**剪影** ——
## 深海青的鱼身，不画眼睛，俯视看就是水面下一团会摆尾的暗影。
##
## 必须是**不透明**网格：和钓线、水花同一条约束 —— 水面 shader 读屏幕深度做折射，
## 透明物体不写深度，会被水面当水下空白整片抹掉。不透明的暗影写进深度后，
## 水面的折射与逐通道吸收会自然把它压成「水下的深色」，比自己在材质里调色可靠。
##
## 提竿（landing）开始就整体隐藏：2026-12-10 用户要求「从出水开始，鱼钩上都是鱼的模型」，
## 渔获实体从提竿那一刻就挂在钩上往水面上提，水面上下不能同时有两条鱼。

const FishMeshes = preload("res://src/diving/fish_mesh_library.gd")
const Geometry = preload("res://src/ambient/animal_mesh.gd")

## 体型倍数。扁胖型原长 0.6 m；放大到约 0.93 m 才在 29 m 机位下有足够像素长度。
## 体长 → 倍数的映射走 Geometry.shadow_scale（与钓点黑影同一份）：
## 玩家靠影子大小判断「这条大不大」，看到小影子却钓上鲸鲨会读成 bug。
const SIZE_SCALE := 1.55
## 海底鱼模型烘焙后的体长是 1.0 m，animal_mesh 的扁胖型原长是 0.6 m。
## 实例缩放要乘这个换算，把体长拉回旧口径 —— 与 `fish_school_visual` 同一个常量，
## 两处影子才真的一样大。
const MODEL_LENGTH_REF := 0.60
## 鱼**最高点**离浪面的深度（米）。与钓点黑影同一口径（不是鱼心）。
## 0.42 是「水膜稳定盖住整条鱼」的下限再往浅让一点 —— 咬钩的影子要贴着水面才读得出是它
## （钓点黑影沉在 3–5 m 是为了「高低不一样」，咬钩这条必须贴着漂，两者刻意不同）。
const SUBMERGE := 0.42
## 游过阶段：起点离浮漂多远（米）、起点比终点再深多少（米）。
## 远处那条一开始在更深的水里（水色把它压得更淡），游近时一路浮上来 ——
## 深度变化才读得出「它在游过来」。
## 2026-12-11 从 4.4 / 0.55 加大到 6.5 / 1.10：配合潜伏段，鱼是「远远出现再游过来」，
## 不是「从浮漂底下冒出来」。
const APPROACH_DISTANCE := 6.5
const APPROACH_EXTRA_DEPTH := 1.10
## 游到浮漂边之后的绕圈半径。
const ORBIT_RADIUS := 0.62
## 探饵时每一下撞上去的水平距离（米）。
const NIBBLE_NOSE_OFFSET := 0.10
## 绕圈角速度（弧度/秒）。
const ORBIT_SPEED := 1.05
## 咬饵后嘴离浮漂的水平距离（米）。
const BITE_NOSE_OFFSET := 0.10
## 着色器摆尾速率的基准（小鱼摆得快、大鱼摆得慢，1.0 = 中等鱼）。
const WAG_BASE := 1.6

var _body: Node3D
var _fish: MeshInstance3D
var _time := 0.0
## 影子入场方向（弧度，XZ 平面）。激活时按「背离船的方向」定一次，之后不再改。
var _angle := 0.0
## 绕圈相位（累加，不直接用 `_time * 速度` —— 速度会随鱼情变，乘出来会跳相位）。
var _orbit := 0.0
var _active := false
## 网格最高点相对原点的 y（米，体长 1 m 口径），首次用到时才量。
static var _top_cache := -1.0


func _ready() -> void:
	top_level = true
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	_fish = MeshInstance3D.new()
	_fish.name = "Fish"
	_fish.mesh = FishMeshes.mesh(0)
	# 与钓点黑影**同一个材质对象** —— 两处影子不会各改各的。
	_fish.material_override = FishMeshes.silhouette_material()
	_fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(_fish)
	visible = false


func is_active() -> bool:
	return _active


func hide_shadow() -> void:
	_active = false
	visible = false


## 网格最高点相对原点的 y（米，体长 1 m 口径）。
##
## ⚠️ **不在原点**：烘焙后的帧只保证吻端 -Z / 背 +Y / 体长 1 m，几何中心实测偏在
## (0, 0.0218, 0.08)。把鱼压到「最高点离浪面 X 米」时必须从实测包围盒读。
static func _top_y() -> float:
	if _top_cache < 0.0:
		var bounds := FishMeshes.body_bounds()
		var center: Vector3 = bounds[0]
		var half: Vector3 = bounds[1]
		_top_cache = center.y + half.y
	return _top_cache


## 每帧同步。`phase` / `progress` / `mood` 来自 fishing_service；`anchor` 是落水点（钓线入水处），
## `surface_y` 是该点此刻的浪面高度，`away` 是「从哪一侧游过来」的水平方向。
##
## 为什么把 `away` 交给调用方：本文件不知道船在哪、浮漂在船的哪一侧，
## 让 rig 按「背离船的方向」算一个起点，影子才会从开阔水面那头游过来，
## 而不是从船底下钻出来（那会读成「鱼从船里游出来」）。
##
## `temper` 是这一竿的鱼情档案（`power` 力气 / `shake` 抖动）：力气大 → 游得急、撞得狠、抖得凶。
func sync(delta: float, anchor: Vector3, surface_y: float, phase: String, progress: float,
		away: Vector3, length_cm := 0.0, mood := "", temper := {}) -> void:
	# 提竿开始就交给实体渔获（用户 2026-12-10 要求从出水起钩上一直是鱼的模型）。
	# 潜伏期水里**没有鱼**（用户 2026-12-11 要求「不要一下杆就有鱼跑过来」）。
	if (phase != "waiting" and phase != "biting") or mood == "lurk":
		hide_shadow()
		return
	var power := float(temper.get("power", 0.5))
	var shake := float(temper.get("shake", 0.7))
	if not _active:
		_active = true
		_time = 0.0
		_orbit = 0.0
		_angle = atan2(away.z, away.x)
	visible = true
	_time += delta
	_orbit += delta * ORBIT_SPEED
	# 体长 → 影子倍数（对数映射，与钓点黑影同一份）。未知体长按中等鱼给。
	var size := Geometry.shadow_scale(length_cm, SIZE_SCALE) * MODEL_LENGTH_REF
	var center := Vector3(anchor.x, 0.0, anchor.z)
	# 半长按「实例缩放 × 体长 1 m 的一半」算：与旧口径（0.6 m 原长的 0.30 半长）数值相同。
	var half_length := 0.5 * size
	var depth := SUBMERGE + _top_y() * size
	var rate := WAG_BASE
	var spot: Vector3
	var heading: float
	var jitter := 0.0
	if phase == "biting":
		# 咬饵：嘴顶在浮漂正下方，身体跟着漂一起抖（力气越大抖得越凶）。
		var offset := Vector3(cos(_angle), 0.0, sin(_angle)) * BITE_NOSE_OFFSET
		spot = center + offset
		heading = atan2(-offset.x, -offset.z)
		rate = WAG_BASE * 2.2
		jitter = 0.10 * shake
		depth += 0.05 + 0.05 * absf(sin(_time * 9.0))
	elif mood == "nibble":
		# 探饵：贴着漂打转，每次轻点都往漂上撞一下再退开。
		# 撞击时刻与 fishing_service.bob_depth() 的脉冲对齐（进度后半段才沉）。
		var lunge := sin(clampf((progress - 0.35) / 0.65, 0.0, 1.0) * PI)
		var radius := lerpf(ORBIT_RADIUS * 0.75, NIBBLE_NOSE_OFFSET, lunge)
		var orbit := _angle + _orbit * 0.8
		var offset := Vector3(cos(orbit), 0.0, sin(orbit)) * radius
		spot = center + offset
		heading = atan2(-offset.x, -offset.z)
		rate = WAG_BASE * (1.0 + 0.7 * lunge)
		depth -= 0.06 * lunge
	else:
		# 游过：从远处沿一条收拢的弧线游到漂边，越近越浅。
		var k := smoothstep(0.0, 1.0, progress)
		var radius := lerpf(APPROACH_DISTANCE, ORBIT_RADIUS, k)
		var arc := _angle + (1.0 - k) * 0.9
		var offset := Vector3(cos(arc), 0.0, sin(arc)) * radius
		spot = center + offset
		# 朝向取「往浮漂去」的方向，尾巴才在身后；纯切线会让远处那条横着游过来。
		heading = atan2(-offset.x, -offset.z)
		# 游得越近越急：远处的鱼是慢慢游过来的，靠近了才加速。
		rate = WAG_BASE * lerpf(0.85, 1.35, k) * lerpf(0.9, 1.2, power)
		depth += APPROACH_EXTRA_DEPTH * (1.0 - k)
	var forward := Vector3(sin(heading), 0.0, cos(heading))
	# 鱼鼻尖在 -Z：把鱼心往身后退，嘴才真的顶在目标上。
	if phase == "biting" or mood == "nibble":
		spot -= forward * half_length * 0.85
	# 咬钩时整条鱼在原地急抖：这一下是纯表现（着色器摆尾之外再加一层），力气越大越明显。
	var tremble := Vector3(sin(_time * 23.0), 0.0, cos(_time * 19.0)) * jitter * 0.05
	# 海底鱼模型**吻端在 -Z**（animal_mesh 是 +Z），所以朝向要多转半圈。
	# 缩放写进 basis：直接赋 global_transform 会把节点的 scale 抹成 1。
	var basis := (Basis(Vector3.UP, heading + PI) * Basis(Vector3.BACK, sin(_time * 11.0) * jitter)).scaled(Vector3.ONE * size)
	global_transform = Transform3D(basis, Vector3(spot.x, surface_y - depth, spot.z) + tremble)
	# 摆尾交给着色器按 UV.x 脊椎参数做（与钓点黑影同一条曲线），这里只喂速率与相位。
	_fish.set_instance_shader_parameter("rate", rate)
	_fish.set_instance_shader_parameter("phase", fmod(_time * 0.37, 1.0))
