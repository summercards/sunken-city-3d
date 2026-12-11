extends Node3D
## 钓鱼的水花：和海水交接处的可见反馈（动物之森式的「噗通」）。
##
## 为什么单独一个文件而不是塞进 fishing_rig：rig 是「竿 + 线 + 漂 + 鱼」这套**持续存在**的
## 几何；水花是**一次性事件**（落水 / 咬钩 / 出水各发一次，各自播完就回收）。
## 两者生命周期完全不同，混在一起会让 rig 每次收竿都要清理一堆半路状态。
##
## 为什么不能用现成的 `water_surface.emit_ripple()` 顶替：那个槽位只改水面**法线**
## （shaders/water.gdshader 里 `slope += ...`），画面上是一圈很淡的明暗扰动，
## 在俯视机位 + 卡通材质下几乎读不出来。用户要的是「和海水的交接有水花、波纹，状态会变化」，
## 所以这里自己做两样东西：
##   · 水滴：一小簇白色小水珠沿抛物线飞起再落回水面 —— 读作「有东西砸进水里」；
##   · 环：贴着水面扩散的白色圆环 —— 读作「波纹」。
## 两者都是**不透明**网格（见 `_material` 的说明：透明材质会被水面 shader 整条吃掉）。
##
## 用法：`var s := FishingSplash.new(); add_child(s); s.burst(world_pos, strength)`。
## 播完自动隐藏；重复 burst 会重置计时，不会叠加两套水花。

## 白色水花与青白波纹。偏暖的白才和项目的水面泡沫（contact_foam_color）是一家人。
const DROP_COLOR := Color("#f7fffb")
const RING_COLOR := Color("#eafff6")

## 一朵水花的水滴数。8 颗足够读出「一簇」，再多的收益被 29 m 的机位距离吃掉。
const DROPS := 8
## 水滴飞行时长（秒）与初速范围（米/秒）。
const DROP_LIFE := 0.62
const DROP_SPEED_MIN := 1.5
const DROP_SPEED_MAX := 2.7
const DROP_UP_MIN := 2.0
const DROP_UP_MAX := 3.4
## 重力（米/秒²）。比真实 9.8 小：真实重力下 0.6 秒只飞 1.8 m 高，
## 在俯视机位里就是原地跳一下；这里要的是「看得见地扬起来」。
const DROP_GRAVITY := 7.0
## 水滴半径（米）。≥ 3 cm 才在 1440×900 下占满一个像素。
const DROP_RADIUS := 0.045

## 波纹环：一圈扩散圆环，从 RING_R0 张到 RING_R1。
const RING_LIFE := 1.05
const RING_R0 := 0.12
const RING_R1 := 0.95
## 环贴在水面上多高（米）。必须高于浪面否则会被水面吃掉；但也不能高到读成悬空。
const RING_LIFT := 0.035
## 第二个环晚多少秒出发 —— 错开半拍才读作「一圈接一圈」，不是一粗一细两个同心圆。
const RING_STAGGER := 0.18

var _drops: Array[MeshInstance3D] = []
var _drop_velocity: Array[Vector3] = []
var _rings: Array[MeshInstance3D] = []
var _age := -1.0
var _strength := 1.0
var _drop_mesh: SphereMesh
var _ring_mesh: TorusMesh
var _drop_material: StandardMaterial3D
var _ring_material: StandardMaterial3D


func _ready() -> void:
	_drop_mesh = SphereMesh.new()
	_drop_mesh.radius = DROP_RADIUS
	_drop_mesh.height = DROP_RADIUS * 2.0
	_drop_mesh.radial_segments = 8
	_drop_mesh.rings = 5
	# 环：内外半径 0.86 / 1.0，线宽 = 半径的 14%。整体缩放时环会跟着变粗 ——
	# 正好是想要的读法（越散越虚），所以不逐环改网格参数，两环共用一份。
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.86
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 28
	_ring_mesh.ring_segments = 6
	_drop_material = _material(DROP_COLOR)
	_ring_material = _material(RING_COLOR)
	for i in DROPS:
		var drop := MeshInstance3D.new()
		drop.name = "Drop%d" % i
		drop.mesh = _drop_mesh
		drop.material_override = _drop_material
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drop.visible = false
		add_child(drop)
		_drops.append(drop)
		_drop_velocity.append(Vector3.ZERO)
	for i in 2:
		var ring := MeshInstance3D.new()
		ring.name = "Ring%d" % i
		ring.mesh = _ring_mesh
		ring.material_override = _ring_material
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		add_child(ring)
		_rings.append(ring)
	visible = false


## 不透明、无光照的纯色材质。
##
## 和钓线同一条约束：水面 shader 读屏幕深度做折射与吸收，透明物体不写深度，
## 于是「透明的水花」在深度图里不存在，被水面当水下空白整片抹掉 ——
## 2026-12-09 用户反馈的「鱼线看不见」就是这一条。改不透明后水花才真的浮在水面之上。
func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	return mat


## 现在是否正在播。
func is_bursting() -> bool:
	return _age >= 0.0


## 在世界坐标 `at`（该点此刻的**水面**位置）发一朵水花。
## `strength` 1 = 落水，咬钩更小、提竿出水更大。
func burst(at: Vector3, strength := 1.0) -> void:
	_strength = clampf(strength, 0.25, 2.0)
	_age = 0.0
	visible = true
	global_position = at
	# 水滴方向：按黄金角铺开一整圈，不让一簇水珠偏向一侧。
	# 速度按 strength 缩放，但高度只缩一点 —— 咬钩的小水花也得跳得起来才读得到。
	for i in _drops.size():
		var angle := float(i) * 2.399963 + 0.4
		var speed := lerpf(DROP_SPEED_MIN, DROP_SPEED_MAX, fmod(float(i) * 0.37, 1.0)) * _strength
		var up := lerpf(DROP_UP_MIN, DROP_UP_MAX, fmod(float(i) * 0.61, 1.0)) * (0.55 + 0.45 * _strength)
		_drop_velocity[i] = Vector3(cos(angle) * speed, up, sin(angle) * speed)
		_drops[i].position = Vector3.ZERO
		_drops[i].visible = true
	_rings[0].visible = true
	_rings[1].visible = false
	_update()


## 立刻收掉（收竿 / 换场景时用）。
func clear() -> void:
	_age = -1.0
	visible = false
	for drop in _drops:
		drop.visible = false
	for ring in _rings:
		ring.visible = false


func _process(delta: float) -> void:
	if _age < 0.0:
		return
	_age += delta
	_update()
	if _age >= maxf(DROP_LIFE, RING_LIFE + RING_STAGGER):
		clear()


func _update() -> void:
	# 水滴在**节点局部**空间里飞：局部 y = 0 就是水花中心（水面），落回 y < 0 即入水。
	for i in _drops.size():
		var drop := _drops[i]
		if not drop.visible:
			continue
		var v := _drop_velocity[i]
		var local := Vector3(v.x * _age, v.y * _age - 0.5 * DROP_GRAVITY * _age * _age, v.z * _age)
		if local.y < 0.0 and _age > 0.08:
			# 落回水面：这个水珠的任务结束了。
			drop.visible = false
			continue
		drop.position = local
		# 水珠越飞越小：起飞最大、落回时接近 0，读作「化进水里」。
		var k := clampf(_age / DROP_LIFE, 0.0, 1.0)
		drop.scale = Vector3.ONE * lerpf(1.0, 0.35, k) * (0.7 + 0.3 * _strength)
	for i in _rings.size():
		var ring := _rings[i]
		var t := _age - float(i) * RING_STAGGER
		if t < 0.0 or t >= RING_LIFE:
			ring.visible = false
			continue
		ring.visible = true
		var k := t / RING_LIFE
		# 半径按缓出涨：开头涨得快（刚砸下去那一下最有力），后头慢慢散。
		var eased := 1.0 - pow(1.0 - k, 2.2)
		var radius := lerpf(RING_R0, RING_R1, eased) * (0.75 + 0.25 * _strength)
		# Y 压扁成贴水面的薄环（环面朝上），X/Z 按半径放大。
		ring.scale = Vector3(radius, 0.10, radius)
		ring.position = Vector3(0.0, RING_LIFT, 0.0)
