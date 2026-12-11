extends Node3D
## 钓点区域的水下黑影：玩家能在这里钓到鱼，钓走一条之后这一群就空了。
##
## 2026-12-10 用户要求「采集鱼的区域，做成水下的鱼的黑影游动，高低不一样，
## 大小随机（会根据能钓上的鱼的大小进行设计），取消现在的彩色鱼群和波纹的效果」。
## 同日用户再要求：「钓鱼点的这个鱼，换成海底的做的那个鱼的模型，这个鱼的模型不好看。
## 然后不要凑这么挤在一起，现在还是在海面的位置，要往下挪一些，只少 3–5 米。」
##
## 三件事在这里落地：
##   · **换网格** —— 从 animal_mesh.gd 的「椭球 + 三角扇尾鳍」换成家园海底鱼群用的
##     sea_fish.fbx（`fish_mesh_library.gd` 烘焙好的近景 LOD，647 面）。那一套有真正的
##     背鳍 / 臀鳍 / 胸鳍与尾柄，读起来是鱼，不是一根香肠。
##   · **拉开间距** —— 旧版 SPREAD / MIN_GAP 是写死的米数（1.35 / 1.15），不随体型变：
##     480 cm 的鲸鲨影子体长 1.38 m，却只给 1.15 m 的最小间距，鱼身真的会叠在一起 ——
##     这就是用户看到的「凑这么挤」。现在间距由**体长反推**（见 `_layout()`），
##     任何体型都保证「鱼身 + 两条鱼各自的巡游半径」不相交。
##   · **下沉 3–5 m** —— 旧版整群贴在浪面下 0.42–1.35 m，俯视就是一层贴纸；现在沉到
##     3–5 m，水面吸收（water.tres `absorption` 0.106 / 0.065 / 0.038，5 m 处逐通道透过率
##     R 0.59 / G 0.72 / B 0.83）会把深的那几条压得更淡，「高低不一样」靠深度差 + 水色
##     共同读出来 —— 只改深度不改颜色是读不出的。
##     沉深已在**真实碰撞体**上验过：`tools/_probe_school_depth.gd` 对 16 个钓点逐个打
##     正下方 1–6 m 与半径 5 m 环带的 3 / 4 / 5 m 射线，全部 0 命中，不会穿进建筑 / 栈桥 / 海床。
##
## 颜色全去掉（`shaders/fish_silhouette.gdshader`）：不透明剪影 + GPU 摆尾。
## 摆尾由着色器按 UV.x 脊椎参数做，所以这里**不再有 Tail 节点**，也不再有 profile meta。
const FishMeshes = preload("res://src/diving/fish_mesh_library.gd")
const Geometry = preload("res://src/ambient/animal_mesh.gd")
const SILHOUETTE_SHADER := preload("res://shaders/fish_silhouette.gdshader")

## 剪影色。与 fishing_shadow.SHADOW_COLOR 同值：两处影子必须是同一种东西。
const SHADOW_COLOR := Color("#0a2731")
## 整群缩放的基数。`Geometry.shadow_scale()` 返回的是「相对 animal_mesh 扁胖型原长
## 0.6 m 的倍数」—— 钓点里游的黑影和咬钩时游来的那条影子（fishing_shadow.gd 仍用
## animal_mesh）必须**一样大**，否则玩家会读成两种不同的东西。
const SIZE_SCALE := 1.55
## 海底鱼模型烘焙后的体长是 1.0 m，animal_mesh 的扁胖型原长是 0.6 m。
## 实例缩放要乘这个换算，把体长拉回旧口径 —— 上面那条「两处影子一样大」才成立。
const MODEL_LENGTH_REF := 0.60
## 个体抖动（见 `_fish_scale`）的上限：间距按最大那条鱼算，小一号的那几条才有余量。
const FISH_JITTER_MAX := 1.06

## 鱼**最高点**离浪面的沉深范围（米）。用户 2026-12-10 要求「往下挪一些，只少 3–5 米」。
const SUBMERGE_MIN := 3.0
const SUBMERGE_MAX := 5.0

## 单条鱼的巡游半径按体型缩放的基数（中等鱼 = 1.0 档），以及上下限（米）。
const ORBIT_BASE := 0.38
const ORBIT_FLOOR := 0.28
const ORBIT_MAX := 0.70
## 每条鱼的轨道半径取 `orbit × [ORBIT_SPREAD_MIN, 1.0]` —— 全给满会读成「同一圈上排队」。
const ORBIT_SPREAD_MIN := 0.55
## 两条鱼之间额外留的空隙（米）：鱼身不相交之外的余量，俯视才读得出「分开」。
const GAP_MARGIN := 0.30
## 群半径相对最小间距的倍数。6 条鱼要铺进一个压扁的椭圆：
## π·R²·0.78 ≥ 6·π·(gap/2)² → R ≥ 1.39·gap，取 1.45 给互斥迭代留一点余量。
const SPREAD_PER_GAP := 1.45
## 群半径下限（米）：再小的鱼也不能挤成一个点。
const SPREAD_FLOOR := 2.0
## 中等鱼的影子体长（米），摆尾速率以它为 1.0 档。
const BODY_REF_LEN := SIZE_SCALE * MODEL_LENGTH_REF

var fish: Array[Node3D] = []
## x = 相位, y = 轨道半径, z = 速度, w = 沉深（米）；每条鱼另有 offsets[i] 的群内偏移。
var motions: Array[Vector4] = []
var offsets: Array[Vector3] = []
## 鱼群自己不再建涟漪圈；保留字段是为了让还在读它的旧工具 / 旧档兼容路径不炸。
var ripple: MeshInstance3D

static var _shared_material: ShaderMaterial
static var _top_cache := -1.0


## 涟漪圈。opacity / rings / waves 的默认值等于旧观感（双圈 + 两道脉冲、0.56）。
## 漂流物资继续用默认值 —— 2026-12-10 只取消**鱼群**的波纹，物资的圈不许跟着变。
static func make_ripple(radius: float, phase: float, opacity := 0.56, rings := 2.0, waves := 2.0,
		tint := Color(0.76, 0.98, 0.95)) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "SurfaceRipple"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	plane.subdivide_width = 12
	plane.subdivide_depth = 12
	node.mesh = plane
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/surface_ripple.gdshader")
	material.render_priority = 3
	material.set_shader_parameter("phase", phase)
	material.set_shader_parameter("opacity", opacity)
	material.set_shader_parameter("ring_count", rings)
	material.set_shader_parameter("wave_count", waves)
	material.set_shader_parameter("ring_tint", Vector3(tint.r, tint.g, tint.b))
	node.material_override = material
	return node


static func sync_ripple(node: MeshInstance3D, water: MeshInstance3D, time: float) -> void:
	if node == null:
		return
	var mat := node.material_override as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("u_time", water.time if water != null else time)
	if water != null:
		mat.set_shader_parameter("ocean_waves", water.ocean_waves)
		mat.set_shader_parameter("wave_scale", water.wave_scale)


## 点击锚点相对本节点原点（水面）的竖直下沉量（米）：整群黑影的几何中心。
##
## `sea_props.pick()` 按它投影屏幕坐标去判定「点没点中这群鱼」。旧版是写死的 0.45
## （当时整群贴在浪面下约 0.5 m），沉到 3–5 m 之后仍按水面取锚点会偏出大半个身位 ——
## 口径放在这里，pick() 只读不算，两边不会各写各的。
static func anchor_drop() -> float:
	return (SUBMERGE_MIN + SUBMERGE_MAX) * 0.5 + 0.30


## 这一群黑影按什么鱼缩放。返回整群共用的倍数（相对 0.6 m 原长）。
##
## `species` / `length_cm` 是这个钓点区域预锁的那条鱼（每个区域只产一条）：
## 玩家看影子大小就能判断这一竿值不值得抛 —— 用户要求「大小会根据能钓上的鱼的大小设计」。
## 传空串 / 0 表示区域还没锁鱼（旧档），按中等鱼给。
func _size_for(_species: String, length_cm: float) -> float:
	return Geometry.shadow_scale(length_cm, SIZE_SCALE)


## 整群共用一个倍数，但每条鱼再叠一点个体抖动 —— 全群同大读起来像复制粘贴。
func _fish_scale(group_size: float, index: int) -> float:
	return group_size * (0.90 + float(index % 3) * 0.08)


## 按体型反推群内布局：巡游半径、最小间距、群半径。
##
## 旧版这三项是写死的米数，体型一变就露馅：鲸鲨影子体长 1.38 m 却只给 1.15 m 的最小间距，
## 鱼身叠在一起（用户看到的「凑这么挤」）。现在从体长反推 —— 两条鱼要不相交，
## 中心距必须 ≥ 体长 + 两条鱼各自的巡游半径 + 余量。
func _layout(group_size: float) -> Dictionary:
	# 间距按最大那条鱼（个体抖动上限）算，小一号的那几条才有余量。
	var body_len := group_size * FISH_JITTER_MAX * MODEL_LENGTH_REF
	var orbit := clampf(ORBIT_BASE * group_size, ORBIT_FLOOR, ORBIT_MAX)
	var min_gap := body_len + orbit * 2.0 + GAP_MARGIN
	return {
		"orbit": orbit,
		"min_gap": min_gap,
		"spread": maxf(SPREAD_FLOOR, min_gap * SPREAD_PER_GAP),
	}


## 摆尾速率倍率：小鱼摆得快、大鱼摆得慢（`fish_species.swim_rate` 同一拟合，锚点换成
## 中等影子体长）。着色器只改播放速度，曲线仍是 build_fish.py 那一条。
static func _swim_rate(body_len: float) -> float:
	return clampf(pow(BODY_REF_LEN / maxf(body_len, 0.01), 0.6), 0.35, 1.6)


## 网格最高点相对原点的 y（米，体长 1 m 口径）。
##
## ⚠️ **不在原点**：烘焙后的帧只保证吻端 -Z / 背 +Y / 体长 1 m，几何中心实测偏在
## (0, 0.0218, 0.08)。把鱼压到「最高点离浪面 X 米」时必须从实测包围盒读，不能想当然。
static func _top_y() -> float:
	if _top_cache < 0.0:
		var bounds := FishMeshes.body_bounds()
		var center: Vector3 = bounds[0]
		var half: Vector3 = bounds[1]
		_top_cache = center.y + half.y
	return _top_cache


## 全群共用一份剪影材质：逐条不同的只有相位与速率，走 instance uniform（见着色器注释），
## 不为每条鱼建一份材质。
static func _material() -> ShaderMaterial:
	if _shared_material == null:
		_shared_material = ShaderMaterial.new()
		_shared_material.shader = SILHOUETTE_SHADER
		_shared_material.set_shader_parameter("silhouette_color", SHADOW_COLOR)
	return _shared_material


## 建一群黑影。`species` / `length_cm` 是这一竿钓点预锁的渔获（见 sea_props._spawn_school）。
##
## `count` 是这一群显示几条影子。区域只产一条鱼，但黑影不能只有一条 ——
## 一条孤零零的影子读成「那里有一条鱼」而不是「这里是个钓点」，和咬钩时游来的那条
## 影子也分不清。3–6 条的规模与旧版一致。
func build(rng: RandomNumberGenerator, count: int, phase: float, species := "", length_cm := 0.0) -> void:
	fish.clear()
	motions.clear()
	offsets.clear()
	# 旧档 / 工具可能已经建过一圈涟漪：重建时先收掉，鱼群不再有波纹。
	for child in get_children():
		if String(child.name).begins_with("SurfaceRipple"):
			child.queue_free()
	ripple = null
	var group_size := _size_for(species, length_cm)
	var layout := _layout(group_size)
	var spread: float = layout["spread"]
	var min_gap: float = layout["min_gap"]
	var orbit: float = layout["orbit"]
	var mesh := FishMeshes.mesh(0)
	var material := _material()
	# 地盘布局先算好：抖过的螺旋 + 互斥，保证 3–6 条鱼散开且不重叠。
	var placements := Geometry.school_offsets(count, spread, 0.78, min_gap, rng)
	for i in count:
		var f := MeshInstance3D.new()
		f.name = "Fish%02d" % i
		f.mesh = mesh
		f.material_override = material
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var size := _fish_scale(group_size, i) * MODEL_LENGTH_REF
		f.scale = Vector3.ONE * size
		add_child(f)
		fish.append(f) # Do not rediscover duplicates by auto-renamed node names.
		# 群内地盘由 Geometry.school_offsets 统一算（抖过的螺旋 + 互斥），
		# 保证散得开又不叠在一起。
		offsets.append(placements[i])
		# Keep rng call count (4 per fish) identical for deterministic seeding.
		var p0 := rng.randf() * TAU
		var r0 := rng.randf_range(orbit * ORBIT_SPREAD_MIN, orbit)
		var spd := rng.randf_range(0.55, 1.05)
		var jitter := rng.randf()
		# 沉深**按条分档**铺开，不是纯随机取样。
		#
		# 纯随机的实测（60 个种子 × 5 条）：15 个种子整群挤在 1 m 以内 —— 用户明确要
		# 「高低不一样」，随机取样做不到。改成把 [MIN, MAX] 切成 count 档，第 i 条鱼落在
		# 自己的那一档里（档内再抖），任何条数都保证整群跨度铺满整个沉深范围。
		var band := (SUBMERGE_MAX - SUBMERGE_MIN) / float(maxi(count, 1))
		var depth := SUBMERGE_MIN + (float(i) + jitter) * band
		motions.append(Vector4(p0, r0, spd, depth))
		# 相位从 p0 导出（不额外消耗 rng），速率按这条鱼自己的体长给。
		f.set_instance_shader_parameter("phase", p0 / TAU)
		f.set_instance_shader_parameter("rate", _swim_rate(size))


func animate(time: float, water: MeshInstance3D) -> void:
	if fish.is_empty():
		return
	var origin := global_position
	var top := _top_y()
	for i in fish.size():
		var f := fish[i]
		var m := motions[i]
		var o := offsets[i]
		var a := time * m.z + m.x
		# 轨道轴比也逐个体微调，避免所有鱼挤在同一个椭圆上同频打转。
		var axis_ratio := 0.72 + 0.20 * sin(m.x * 1.7)
		var px := o.x + cos(a) * m.y
		var pz := o.z + sin(a) * m.y * axis_ratio
		# 浪面高度（**本地** y）。⚠️ `sample_surface().x` 返回的是波高**位移**，不是绝对水高
		# （见 test_scenic_fish_distribution.gd 的同名注释），所以要先加水面节点的世界 y
		# 再换算到本节点的本地坐标。旧版直接把位移当本地浪面高用，等于隐含依赖
		# 「水面节点 y == 鱼群 root y」—— 两者一旦不等，沉深就整体偏掉一个水位。
		var surface_local := 0.0
		if water != null:
			surface_local = water.global_position.y + water.sample_surface(Vector2(origin.x + px, origin.z + pz)).x - origin.y
		# 口径 = 「最高点 = 浪面 - 沉深」：最高点必须乘该条鱼自己的实例缩放，
		# 否则大一号的那条会把背脊顶出水面。
		var py := surface_local - (m.w + top * f.scale.y)
		f.position = Vector3(px, py, pz)
		# 朝向 = 轨道切线。海底鱼模型**吻端在 -Z**（animal_mesh 是 +Z），所以要加半圈。
		# 摆尾交给着色器按脊椎参数做，身体整体不再叠一层抖动。
		var vx := -sin(a) * m.y
		var vz := cos(a) * m.y * axis_ratio
		f.rotation.y = atan2(vx, vz) + PI
	sync_ripple(ripple, water, time)
