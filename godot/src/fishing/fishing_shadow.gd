extends Node3D
## 咬钩前的水下鱼影：一条深色的鱼，从远处游过来、凑上去试探、咬钩时顶在漂下面。
##
## 2026-12-09 用户要求「鱼来咬钩前，水下会有鱼的影子出现，带有动画」。
## 2026-12-10 用户要求参考动物之森的四段鱼情：游过 / 探饵 / 咬饵 / 挣扎。
## 影子按 `mood`（不是按 `phase`）摆位置 —— 同样是 waiting，游过和探饵的走法完全不同：
##   · pass   游过：从远处沿一条收拢的弧线游向浮漂，越近越浅（先看到深水里的暗影）；
##   · nibble 探饵：贴着漂打转，每次轻点都往漂上撞一下再退开；
##   · bite   咬饵：嘴顶在漂正下方，跟着漂一起抖。
##
## 为什么是「影子」而不是把真鱼画在水下：真鱼有配色有眼睛，放在浮漂旁边会读成
## 「已经钓上来了 / 鱼群路过」，和咬钩前的状态不符。这里只给**剪影** ——
## 深海青的鱼身 + 同色尾鳍，不画眼睛，俯视看就是水面下一团会摆尾的暗影。
##
## 必须是**不透明**网格：和钓线、水花同一条约束 —— 水面 shader 读屏幕深度做折射，
## 透明物体不写深度，会被水面当水下空白整片抹掉。不透明的暗影写进深度后，
## 水面的折射与逐通道吸收会自然把它压成「水下的深色」，比自己在材质里调色可靠。
##
## 提竿（landing）开始就整体隐藏：2026-12-10 用户要求「从出水开始，鱼钩上都是鱼的模型」，
## 渔获实体从提竿那一刻就挂在钩上往水面上提，水面上下不能同时有两条鱼。

const Geometry := preload("res://src/ambient/animal_mesh.gd")

## 剪影色。压到很深的水下青黑：过水面折射与吸收后仍要读成「一团暗影」，
## 太浅会变成一条灰鱼（那就成了「看得见鱼」，不是「影子」）。
## 与钓点区域的黑影（fish_school_visual.SHADOW_COLOR）同值 —— 两处影子必须是同一种东西。
const SHADOW_COLOR := Color("#0a2731")
## 体型倍数。扁胖型原长 0.6 m；放大到约 0.93 m 才在 29 m 机位下有足够像素长度。
## 体长 → 倍数的映射走 Geometry.shadow_scale（与钓点黑影同一份）：
## 玩家靠影子大小判断「这条大不大」，看到小影子却钓上鲸鲨会读成 bug。
const SIZE_SCALE := 1.55
## 鱼**最高点**离浪面的深度（米）。与 decorative_fish_school 同一口径（不是鱼心）。
## 0.42 是「水膜稳定盖住整条鱼」的下限再往浅让一点 —— 影子要贴着水面才读得出是它。
const SUBMERGE := 0.42
## 游过阶段：起点离浮漂多远（米）、起点比终点再深多少（米）。
## 远处那条一开始在更深的水里，游近时一路浮上来 —— 深度变化才读得出「它在游过来」。
const APPROACH_DISTANCE := 4.4
const APPROACH_EXTRA_DEPTH := 0.55
## 游到浮漂边之后的绕圈半径。
const ORBIT_RADIUS := 0.62
## 探饵时每一下撞上去的水平距离（米）。
const NIBBLE_NOSE_OFFSET := 0.10
## 绕圈角速度（弧度/秒）与摆尾速度。
const ORBIT_SPEED := 1.05
const TAIL_WAG := 9.0
## 咬饵后嘴离浮漂的水平距离（米）。
const BITE_NOSE_OFFSET := 0.10

var _body: Node3D
var _tail: Node3D
var _time := 0.0
## 影子入场方向（弧度，XZ 平面）。激活时按「背离船的方向」定一次，之后不再改。
var _angle := 0.0
## 绕圈相位（累加，不直接用 `_time * 速度` —— 速度会随鱼情变，乘出来会跳相位）。
var _orbit := 0.0
var _active := false


func _ready() -> void:
	top_level = true
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var hull := MeshInstance3D.new()
	hull.mesh = Geometry.fish_hull("flat")
	hull.material_override = _silhouette_material(false)
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(hull)
	_tail = Node3D.new()
	_tail.position = Geometry.tail_pivot("flat")
	_body.add_child(_tail)
	var fin := MeshInstance3D.new()
	fin.mesh = Geometry.fish_fin("flat")
	# 尾鳍是单片三角扇，没有背面：单面材质从下方看会消失，剪影不能缺一块。
	fin.material_override = _silhouette_material(true)
	fin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tail.add_child(fin)
	visible = false


func _silhouette_material(two_sided: bool) -> StandardMaterial3D:
	return Geometry.silhouette_material(SHADOW_COLOR, two_sided)


func is_active() -> bool:
	return _active


func hide_shadow() -> void:
	_active = false
	visible = false


## 每帧同步。`phase` / `progress` / `mood` 来自 fishing_service；`anchor` 是落水点（钓线入水处），
## `surface_y` 是该点此刻的浪面高度，`away` 是「从哪一侧游过来」的水平方向。
##
## 为什么把 `away` 交给调用方：本文件不知道船在哪、浮漂在船的哪一侧，
## 让 rig 按「背离船的方向」算一个起点，影子才会从开阔水面那头游过来，
## 而不是从船底下钻出来（那会读成「鱼从船里游出来」）。
func sync(delta: float, anchor: Vector3, surface_y: float, phase: String, progress: float,
		away: Vector3, length_cm := 0.0, mood := "") -> void:
	# 提竿开始就交给实体渔获（用户 2026-12-10 要求从出水起钩上一直是鱼的模型）。
	if phase != "waiting" and phase != "biting":
		hide_shadow()
		return
	if not _active:
		_active = true
		_time = 0.0
		_orbit = 0.0
		_angle = atan2(away.z, away.x)
	visible = true
	_time += delta
	_orbit += delta * ORBIT_SPEED
	# 体长 → 影子倍数（对数映射，与钓点黑影同一份）。未知体长按中等鱼给。
	var size := Geometry.shadow_scale(length_cm, SIZE_SCALE)
	var center := Vector3(anchor.x, 0.0, anchor.z)
	var half_length: float = Geometry.FLAT_BODY.z * size
	var half_height: float = Geometry.fish_half_height("flat") * size
	var depth := SUBMERGE + half_height
	var wag := TAIL_WAG
	var spot: Vector3
	var heading: float
	if phase == "biting":
		# 咬饵：嘴顶在浮漂正下方，身体跟着漂一起抖。
		var offset := Vector3(cos(_angle), 0.0, sin(_angle)) * BITE_NOSE_OFFSET
		spot = center + offset
		heading = atan2(-offset.x, -offset.z)
		wag = TAIL_WAG * 1.9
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
		wag = TAIL_WAG * (1.0 + 0.6 * lunge)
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
		wag = TAIL_WAG * 0.85
		depth += APPROACH_EXTRA_DEPTH * (1.0 - k)
	var forward := Vector3(sin(heading), 0.0, cos(heading))
	# 鱼鼻尖在 +Z：把鱼心往身后退，嘴才真的顶在目标上。
	if phase == "biting" or mood == "nibble":
		spot -= forward * half_length * 0.85
	var swish := sin(_time * wag)
	# 缩放写进 basis：直接赋 global_transform 会把节点的 scale 抹成 1。
	var basis := (Basis(Vector3.UP, heading) * Basis(Vector3.BACK, swish * 0.10)).scaled(Vector3.ONE * size)
	global_transform = Transform3D(basis, Vector3(spot.x, surface_y - depth, spot.z))
	if _tail != null:
		_tail.rotation.y = swish * 0.55
