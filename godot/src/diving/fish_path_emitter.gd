@tool
extends Node3D
## 鱼群路径发射器：把「范围发射器」绑在一条可编辑的 Curve3D 上，像粒子发射器一样持续出鱼。
##
## 用法：把本节点放在 Path3D 下（或任意 Node3D 下，用 `path_node` 指到一条 Path3D），
## 在编辑器里直接拖 Path3D 的控制点与手柄，曲线就是鱼群的路线。
##
## 口径：
##   · 鱼沿路径切线前进，朝向取曲线切线（sample_baked_with_rotation 的 -Z 前向）。
##   · 每条鱼在「路径包络」里有一个随机偏移（横向 spread × 纵向 spread × 竖向 spread），
##     所以一群鱼是围绕路线的一束，而不是排成一列。
##   · 走到路径末尾后回到起点（loop=true）或在两端淡出淡入（loop=false）。
##   · 发射范围可以比路径短：spawn_span < 1 时鱼只从路径前段随机位置出发。
##   · 三档 LOD 按「鱼到相机的距离」切：近 / 中 / 远各自一个 MultiMesh。
##     为了不出现 LOD 切换时的数量抖动，每条鱼在同一帧只属于一档。

const FishMeshes = preload("res://src/diving/fish_mesh_library.gd")
const SpeciesLib = preload("res://src/diving/fish_species.gd")
const MaterialLib = preload("res://src/diving/uw_materials.gd")
const SWIM_SHADER := preload("res://shaders/fish_swim.gdshader")

## 着色器摆尾的横向位移：lateral + head_counter = swim_amp × (1 - 0.18)。
## swim_amp / bob_amp 逐鱼种不同（cruise 0.075 / dart 0.110 / idle 0.030），
## 所以不能写死，采样时从鱼种表读 —— 与着色器 uniform 同一个来源。
const SWIM_HEAD_COUNTER := 0.82
## 同群共用朝向，但朝向相对曲线帧带一个最多 atan(0.10)=5.7° 的偏航。
## 因为**同群所有成员共用同一个曲线帧与同一条朝向**，鱼身是互相平行的盒子 ——
## 平行盒子的分离轴检测（SAT）只需要三条棱轴，所以判据是精确的，不需要「轴对齐」近似。
const HEADING_YAW := 0.10
## 群内个体游走幅度（米）：`_agent_transform` 里 drift 的三个轴的上限（体长 0.34 m 的锚点值）。
## 采样时要把两条鱼各自的最大游走量（×2）从间距里扣掉，否则游着游着又会贴上。
##
## ⚠️ 这个值**随体长缩放**（`_drift_scale`）：固定米数会让 0.13 m 的小鱼晃 ±43% 体长
## （群散成一团），而 1.16 m 的大鱼只晃 ±14%（像冻住）。按体长同比缩放后，
## 两种体型的鱼都是「晃自己 15% 左右体长」，小鱼群才收得住、大鱼才不僵硬。
const DRIFT_REACH := Vector3(0.16, 0.11, 0.16)
## 每个群内位置的采样次数：全部被已放入的成员挡住时，取「分离余量最大」的那个候选。
const SPACING_ATTEMPTS := 48

@export_enum("lemon_tetra", "rose_sprite", "azure_goby", "sunset_butterfly", "gold_anthias", "mint_chromis", "clown_reef", "violet_anthias", "amber_damselfish", "ocean_angelfish", "silver_fusilier", "emerald_wrasse", "blue_tang", "crimson_snapper", "jade_trevally", "midnight_barracuda", "silver_kingfish")
var species := "amber_damselfish":
	set(value):
		species = value
		_rebuild_if_ready()

@export_group("路径")
## 路线来源。留空时取父节点（父节点是 Path3D 的常见摆放方式）。
@export var path_node: NodePath
## 路径首尾相接循环。关掉的话鱼在两端淡出淡入。
@export var loop := true:
	set(value):
		loop = value
		_rebuild_if_ready()
## 鱼只在路径的前这一段比例里随机出发（1 = 全程）。用来控制「群」从哪儿冒出来。
@export_range(0.05, 1.0, 0.01) var spawn_span := 1.0:
	set(value):
		spawn_span = value
		_rebuild_if_ready()
## 沿路径的游速（米/秒）。0 = 按体长自动给（约 2.2 倍体长/秒）。
@export_range(0.0, 12.0, 0.05) var speed := 0.0:
	set(value):
		speed = value
		_rebuild_if_ready()
@export_group("发射范围")
## 发射范围里的鱼总数。实际按 `school_size` 切成若干群。
@export_range(1, 800, 1) var count := 24:
	set(value):
		count = value
		_rebuild_if_ready()
## 每群多少条鱼。
##
## ⚠️ 没有它之前，鱼是**沿整条路线均匀撒开**的：一条 88 m 的环线上 22 条鱼，
## 相邻两条平均隔 3.7 m（11 个体长），实测最近邻 2.3–6.3 m —— 那是散兵，不叫鱼群。
## 切成紧凑的群之后，一群鱼才真的读成「一群」。
@export_range(1, 200, 1) var school_size := 12:
	set(value):
		school_size = maxi(1, value)
		_rebuild_if_ready()
## 群心布局（沿行进方向）。
##
## ⚠️ 纯随机（0）会让群心扎堆：20 群挤在 14 m 里时，实测群间最小间距只有
## **1.0–1.7 体长**（`tools/_probe_fish_scatter.gd`）—— 画面上就是几个孤立的鱼球，
## 群内密、群外全是空水（用户 2026-12-11：「不会现在这么密度高」）。
## 沿路径铺开（1）把沿行进方向切成 `school_count` 个槽位，每群占一格，
## 横向 / 竖向仍然随机 —— 群内保持紧凑（保住成群度），宏观上铺满整条路线。
@export_enum("随机", "沿路径铺开") var school_layout := 0:
	set(value):
		school_layout = value
		_rebuild_if_ready()
## 沿路径铺开时槽位的抖动（0 = 严格等距，1 = 完全随机）。给一点抖动才不像排队。
@export_range(0.0, 1.0, 0.01) var school_layout_jitter := 0.35:
	set(value):
		school_layout_jitter = clampf(value, 0.0, 1.0)
		_rebuild_if_ready()
## 群内散布半径（米）：一条鱼相对自己那群的重心能偏多远。
## 群心的可用范围会扣掉这个半径（`spread_width - school_radius`），
## 所以整群仍然落在路线包络里，不会顶出去钻进墙里。
##
## ⚠️ 半径必须跟着**体长与群规模**一起放大 —— `tools/_probe_school_capacity.gd` 实测：
##   · 0.13 m 的柠檬灯鱼，110 条单群只要 1.0 m 半径；
##   · 0.42 m 的蓝吊，110 条要 4.0 m；0.68 m 的翠玉鲹要 5.2 m；
##   · 1.16 m 的银鲹王，5.2 m 半径也只放得下 30 条。
## 半径给小了不会报错，而是让 `school_overlaps` 变正（拒绝采样全被挡住），
## 鱼就穿插了 —— 验收靠 `statistics()["school_overlaps"]` 报出来。
@export_range(0.0, 12.0, 0.05) var school_radius := 1.1:
	set(value):
		school_radius = maxf(0.0, value)
		_rebuild_if_ready()
## 群内沿行进方向的拉伸倍数（1 = 球形群；> 1 = 拉成一条长鱼流）。
##
## 真实鱼群是**沿行进方向的长流**而不是球：头鱼在前、群尾拖后。
## 拉伸只作用于群内个体的采样（横向 / 竖向仍受 `school_radius` 约束），
## 所以群不会变宽 —— 窄巷里放不下球形大群，但放得下一条长流。
##
## ⚠️ 改这一项等于改间距判据的几何：采样候选沿体长轴乘 `school_stretch`，
## 判据本身（SAT）不变，所以 `school_overlaps == 0` 仍然是有效验收。
@export_range(1.0, 6.0, 0.05) var school_stretch := 1.0:
	set(value):
		school_stretch = maxf(1.0, value)
		_rebuild_if_ready()
## 群内最小间距（体长倍数）：同群两条鱼沿行进方向至少错开这么多个体长。
##
## ⚠️ 没有它之前，同群两条鱼可以贴到 **0.06 m = 0.16 体长**（`tools/_probe_fish_overlap.gd` 实测），
## 实拍里就是几条鱼叠成一坨（EntryRing 中间四条、NorthLoop 挤成一条线）。
## 而 `tools/_probe_fish_schools_density.gd` 只量**平均**最近邻（最差 0.79 m），
## 平均值把「少数几条贴在一起」完全抹掉了 —— 穿插是**最小**间距的问题，不是平均的问题。
##
## 判据是**三轴分离**：两条鱼只要在横向 / 竖向 / 沿行进方向任意一轴上分得够开就不会穿插
## （轴对齐包围盒分离定理）。所以真正的硬下限是体长 1.0（沿行进方向首尾相接），
## 这个值是在硬下限之上再加的「松散度」：调大 = 群更松散、更像一条鱼流。
@export_range(1.0, 3.0, 0.05) var school_spacing := 1.3:
	set(value):
		school_spacing = maxf(1.0, value)
		_rebuild_if_ready()
## 范围半宽（米）：垂直于行进方向的左右散布。
@export_range(0.0, 40.0, 0.1) var spread_width := 3.0:
	set(value):
		spread_width = value
		_rebuild_if_ready()
## 范围半高（米）：上下散布。
@export_range(0.0, 20.0, 0.1) var spread_height := 1.6:
	set(value):
		spread_height = value
		_rebuild_if_ready()
## 沿路径方向的前后错开（米）：让鱼群拉成一长条而不是一个圆球。
@export_range(0.0, 60.0, 0.1) var spread_length := 6.0:
	set(value):
		spread_length = value
		_rebuild_if_ready()
## 范围截面从圆变方（0 = 椭圆，1 = 矩形）。礁石缝里用方形更贴墙。
@export_range(0.0, 1.0, 0.01) var boxiness := 0.0:
	set(value):
		boxiness = value
		_rebuild_if_ready()
## 范围中心的整体偏移（米，路径局部坐标），用来把鱼群从路面抬起来或压向一侧。
@export var center_offset := Vector3.ZERO:
	set(value):
		center_offset = value
		_rebuild_if_ready()
@export var seed_value := 11:
	set(value):
		seed_value = value
		_rebuild_if_ready()
## 个体体型抖动（±比例）。
@export_range(0.0, 0.5, 0.01) var size_jitter := 0.15:
	set(value):
		size_jitter = value
		_rebuild_if_ready()

@export_group("LOD")
## 近景距离上限（米）：小于它用近景模型。
@export_range(1.0, 200.0, 0.5) var near_distance := 18.0:
	set(value):
		near_distance = value
		_rebuild_if_ready()
## 中景距离上限（米）：介于两者之间用中景模型，超出用远景。
@export_range(1.0, 400.0, 0.5) var mid_distance := 55.0:
	set(value):
		mid_distance = value
		_rebuild_if_ready()

## 强制使用的档位（-1 = 按距离自动；0/1/2 = 强制近/中/远，用于验收与截图）。
@export_range(-1, 2, 1) var force_lod := -1

@export_group("运行")
@export var autonomous := true
## 冻结在指定时刻（秒）。非负时不再推进时钟，便于逐帧比对与截图。
@export_range(-1.0, 600.0, 0.01) var preview_time := -1.0

var _built := false
var _clock := 0.0
var _agents: Array[Dictionary] = []
## 每群一份：群心沿路径的出发位置、游速、群心在包络里的偏移。
## ⚠️ 同群成员**必须共用游速与出发点**，否则游着游着就散了 ——
## 实测个体游速差 ±18% 时，60 秒后同群两条鱼会拉开 20 m 以上。
var _schools: Array[Dictionary] = []
## 每群已放入成员的偏移与体长（米），`_school_offset` 靠它做拒绝采样。
var _school_members: Array[Array] = []
## 采样时「全部候选都被挡住、只能略挤」的条数。验收要求它恒为 0。
var _school_overlaps := 0
var _multimeshes: Array[MultiMesh] = []
## 群心在路线包络里的可用半范围（已扣掉群内半径）。
var _school_extent := Vector3.ZERO
var _instances: Array[MultiMeshInstance3D] = []
var _material: ShaderMaterial
## 当前鱼种的体型（体侧 / 背腹 / 体长的非等比缩放）。全部鱼共用一份网格，胖瘦高矮靠它。
var _shape := Vector3.ONE
var _length := 0.0
var _curve: Curve3D


func _ready() -> void:
	_ensure_built()
	# 鱼群材质不在共享缓存里，但深度 / 太阳 / 头灯必须与其它水下实体同口径。
	MaterialLib.register_external(_material)
	sample(preview_time if preview_time >= 0.0 else 0.0)
	set_process(not Engine.is_editor_hint() and preview_time < 0.0)


func _exit_tree() -> void:
	if _material != null:
		MaterialLib.unregister_external(_material)


func _process(delta: float) -> void:
	if not autonomous or not is_visible_in_tree():
		return
	# 整条路线都落在视锥之外时只推进时钟，免去逐鱼采样、LOD 和实例上传。
	# 复用上一帧的完整路线包围盒，额外留一个身位，转镜重新入画时按绝对时钟恢复。
	var camera := get_viewport().get_camera_3d()
	if camera != null and not _instances.is_empty() and _instances[0].custom_aabb.has_volume():
		var bounds := global_transform * _instances[0].custom_aabb
		var center := bounds.get_center()
		var extent := bounds.size * 0.5
		for plane: Plane in camera.get_frustum():
			if plane.distance_to(center) > plane.normal.abs().dot(extent) + 1.5:
				_clock += delta
				return
	sample(_clock + delta)


func _resolve_path() -> Path3D:
	if not path_node.is_empty():
		return get_node_or_null(path_node) as Path3D
	var parent := get_parent()
	if parent is Path3D:
		return parent as Path3D
	return null


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_material = ShaderMaterial.new()
	_material.shader = SWIM_SHADER
	_apply_species()

	# 三档 LOD 各一个 MultiMeshInstance3D，逐档一个 draw call。
	for index in 3:
		var node := MultiMeshInstance3D.new()
		node.name = "FishLod%d" % index
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = FishMeshes.mesh(index)
		node.multimesh = multimesh
		node.material_override = _material
		# 仅近景投影，三档鱼都接收建筑和礁石的阴影。
		node.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if index == 0
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.extra_cull_margin = 8.0
		add_child(node)
		_instances.append(node)
		_multimeshes.append(multimesh)
	_rebuild_agents()


func _apply_species() -> void:
	SpeciesLib.apply(_material, species)
	_material.set_shader_parameter("gold_scales", species in ["sunset_butterfly", "gold_anthias"])


func _rebuild_if_ready() -> void:
	if _built:
		if _material != null:
			_apply_species()
		_rebuild_agents()
		sample(_clock)


func _rebuild_agents() -> void:
	_curve = null
	var path := _resolve_path()
	if path != null:
		_curve = path.curve
	_length = _curve.get_baked_length() if _curve != null and _curve.point_count >= 2 else 0.0

	_agents.clear()
	_schools.clear()
	_school_members.clear()
	_school_overlaps = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, species])
	var body_length: float = SpeciesLib.get_species(species)["length"]
	# 体型（体侧 / 背腹 / 体长的非等比缩放）：全部鱼共用一份网格，胖瘦高矮只能靠它。
	_shape = SpeciesLib.body_shape(species)
	var swim_speed := speed if speed > 0.0 else body_length * 2.2
	var size := maxi(1, school_size)
	var school_count := maxi(1, int(ceil(float(count) / float(size))))
	# 群心可用范围 = 路线包络扣掉群内半径，保证整群不顶出包络。
	# ⚠️ 沿行进方向要扣 `school_radius × school_stretch`：拉伸后群尾拖得更长，
	# 不扣掉的话群会顶出 `spread_length` 包络，鱼就可能游进墙里。
	var center_width := maxf(0.0, spread_width - school_radius)
	var center_height := maxf(0.0, spread_height - school_radius * 0.6)
	var center_length := maxf(0.0, spread_length - school_radius * school_stretch)
	for s in school_count:
		# ⚠️ 同群成员共用游速与出发点：个体游速差 ±18% 时，60 秒后同群两条鱼会拉开 20 m 以上。
		#
		# ⚠️⚠️ 下面五次抽取的**顺序不能改**：`start` / `speed` / `lane.x` / `lane.y` / `lane.z`
		# 共用同一个 rng，改顺序会让现有 22 条已验收路线的随机结果**全部变样**
		# （群心位置变 → 交叠 / 穿模 / 实拍全部要重验）。铺开布局只**改写**已抽出的值，
		# 绝不额外插入抽取 —— 这样默认模式（随机布局）逐位不变。
		var start := rng.randf()
		var school_speed := swim_speed * rng.randf_range(0.88, 1.12)
		var lane := Vector3(
			rng.randf_range(-1.0, 1.0),
			rng.randf_range(-1.0, 1.0),
			rng.randf_range(-1.0, 1.0))
		var wobble := rng.randf() * TAU
		if school_layout == 1 and school_count > 1:
			# 沿路径铺开：群心按槽位等距 + 抖动分布在整条路线上，而不是纯随机扎堆
			# （`school_layout` 的说明里量过纯随机的群间间距只有 1.0–1.7 体长）。
			#
			# ⚠️⚠️ 抖动与包络内前后偏移的**总量必须由几何反算**，不能给固定比例：
			#   实测 SilverRush（18 群铺在 117.5 m 上 → 槽位间距 6.5 m，群沿路径占 ±1.5 m）
			#   在「抖动 0.35 槽位 + 包络偏移 ±4.9 m」下相邻两群互相穿插，
			#   `tools/_probe_fish_overlap.gd` 报出跨群交叠。
			#   预算 = 半个槽位 − 群自身沿路径的占位 − 两条鱼的身位余量。
			var span := _length * spawn_span
			var slot_span := span / float(school_count)
			var group_half := school_radius * school_stretch + body_length
			var budget := maxf(0.0, slot_span * 0.5 - group_half)
			var jitter_m := budget * school_layout_jitter
			var slot := (float(s) + 0.5) / float(school_count)
			start = clampf(
				slot + rng.randf_range(-1.0, 1.0) * jitter_m / maxf(span, 0.01), 0.0, 1.0)
			# 包络内的前后偏移同样不能超出余量，否则相邻群会互相穿插。
			lane.z = 0.0
			if center_length > 0.0:
				lane.z = clampf(lane.z * (budget - jitter_m) / center_length, -1.0, 1.0)
			# 铺开布局下所有群**共用游速**：游速差 ±12% 时 60 秒后相邻群会互相穿过
			# （跨群交叠），而铺开的意义正是让群间相对位置稳定。
			school_speed = swim_speed
		_schools.append({
			"start": start,
			"speed": school_speed,
			"lane": lane,
			"wobble": wobble,
		})
		_school_members.append([])
	for i in count:
		var school_index := i % school_count
		var school: Dictionary = _schools[school_index]
		var scale := body_length * (1.0 + rng.randf_range(-size_jitter, size_jitter))
		# 群内偏移：带间距约束的拒绝采样（见 _school_offset）。
		# ⚠️ 不能纯随机采：实拍里同群两条鱼贴到 0.16 体长，叠成一坨。
		# 偏航取群心 lane 的 x：`_agent_transform` 里 heading = basis × (lane.x × 0.10, 0, -1)，
		# 同群成员共用这一条，所以判据在群内坐标系里精确成立。
		var lane: Vector3 = school["lane"]
		var local := _school_offset(rng, _school_members[school_index], scale, lane.x)
		if not bool(local["separated"]):
			_school_overlaps += 1
		var offset: Vector3 = local["offset"]
		_school_members[school_index].append({"local": offset, "scale": scale})
		_agents.append({
			"school": school_index,
			# 群心在包络里的位置（单位方块，运行时再乘可用范围）。
			"center": school["lane"],
			# 相对群心的偏移（米）。
			"local": offset,
			"scale": scale,
			"phase": rng.randf(),
			"rate": rng.randf_range(0.85, 1.2),
			"wobble": rng.randf() * TAU,
		})
	# 记录群心可用范围，供 _agent_transform 用。
	_school_extent = Vector3(center_width, center_height, center_length)
	for multimesh in _multimeshes:
		multimesh.instance_count = count


## 群内一个成员的偏移（米，相对群心）。用拒绝采样保证与同群已有成员**不穿插**。
##
## 判据是**平行盒子的分离轴检测（SAT）**，在「群内坐标系」里做，精确、无近似：
##   · 同群所有成员共用同一个曲线帧与同一条朝向，所以鱼身是互相平行的盒子，
##     SAT 只需要三条棱轴（体侧 / 背腹 / 体长），不需要「轴对齐」近似；
##   · 盒子中心不是实例原点 —— 网格中心未必在原点（`FishMeshes.body_bounds()`），
##     两条体长不同的鱼，中心差 ≠ 原点差；
##   · 盒子半长要叠上着色器给每条鱼加的位移（摆尾 / 起伏 / 摆尾缩短），
##     摆幅逐鱼种不同，从鱼种表读 —— 与着色器 uniform 同一个来源。
##
## ⚠️ 判据漏过什么就会漏过去：`tools/_probe_fish_overlap.gd` 用世界空间 SAT 实测抓到过
## 「竖向余量只剩 0.0083 m，而着色器起伏要占 0.0123 m」这种差 0.004 m 的交叠。
## 所以间距里还要扣掉两条鱼各自的游走量（`DRIFT_REACH`），否则游着游着又会贴上。
##
## 全部候选都被挡住时（群太挤而 `school_radius` 太小），取「分离余量最大」的那个候选，
## 并在返回值里标记 `separated = false` —— 验收靠 `statistics()["school_overlaps"]` 报出来。
func _school_offset(
	rng: RandomNumberGenerator,
	members: Array,
	scale: float,
	lane_x: float
) -> Dictionary:
	var bounds := FishMeshes.body_bounds()
	var mesh_center: Vector3 = bounds[0]
	var mesh_half: Vector3 = bounds[1]
	var swim := SpeciesLib.get_swim(species)
	var amp := float(swim["amp"])
	# 着色器在网格局部空间里给每条鱼加的位移（体长倍数）：
	#   x：摆尾 lateral + head_counter = amp × 0.82；y：整体起伏 bob_amp；
	#   z：摆尾让身体略微缩短 0.5 × lateral²（只会把尾端往后推，不会缩短包围盒，取上界）。
	var shader_reach := Vector3(amp * SWIM_HEAD_COUNTER, float(swim["bob"]), 0.5 * amp * amp)
	# 群内坐标系里，鱼身盒子三条棱轴。`Basis.looking_at` 对旋转等变：
	# `_agent_transform` 里的 look = basis × 这里的 look，所以不必知道曲线帧就能在这里判定。
	var look := Basis.looking_at(Vector3(lane_x * HEADING_YAW, 0.0, -1.0).normalized(), Vector3.UP)
	var axes: Array[Vector3] = [look.x, look.y, look.z]
	# 游走在每条棱轴上的最坏投影（两条鱼各算一份，下面 ×2）。
	var wander := DRIFT_REACH * _drift_scale() * minf(1.0, school_radius * 0.35)
	var wander_axis := Vector3.ZERO
	for i in 3:
		var axis := axes[i]
		var projection := absf(axis.x) * wander.x + absf(axis.y) * wander.y + absf(axis.z) * wander.z
		wander_axis[i] = projection
	# 体长轴再乘 `school_spacing`：硬下限是首尾相接，这个倍数是「松散度」，
	# 把群拉成一条鱼流而不是一坨。
	var loosen := Vector3(1.0, 1.0, school_spacing)
	# ⚠️ 盒子半长与中心都要乘**体型**（非等比缩放）：高身鱼（蝶鱼 shape.y 1.28）的
	# 背腹半长是标准鱼的 1.28 倍，等比假设会把它们判成「不穿插」而实际叠在一起。
	var half_a := (mesh_half + shader_reach) * _shape * scale
	var center_offset_a := look * (mesh_center * _shape * scale)
	var best := Vector3.ZERO
	var best_slack := -INF
	for attempt in SPACING_ATTEMPTS:
		var direction := Vector3(
			rng.randfn(0.0, 1.0),
			rng.randfn(0.0, 1.0) * 0.6,
			rng.randfn(0.0, 1.0))
		if direction.length() < 0.001:
			direction = Vector3(1.0, 0.0, 0.0)
		var candidate := direction.normalized() * (school_radius * pow(rng.randf(), 0.5))
		if school_stretch > 1.0:
			# 沿行进方向（`axes[2]` = look.z，即曲线切线的反向轴）拉伸：
			# 只放大体长轴分量，横向 / 竖向不变 —— 群不会变宽，窄巷里也放得下。
			var along := candidate.dot(axes[2])
			candidate += axes[2] * along * (school_stretch - 1.0)
		var center_a := candidate + center_offset_a
		# 与已放入成员的最小分离余量（> 0 表示至少一条棱轴分得够开 = 不交叠）。
		var slack := INF
		for member: Dictionary in members:
			var other_scale := float(member["scale"])
			var other_local: Vector3 = member["local"]
			var center_b := other_local + look * (mesh_center * _shape * other_scale)
			var half_b := (mesh_half + shader_reach) * _shape * other_scale
			var delta := center_b - center_a
			var separated := -INF
			for i in 3:
				var reach := (half_a[i] + half_b[i]) * loosen[i] + wander_axis[i] * 2.0
				separated = maxf(separated, absf(delta.dot(axes[i])) - reach)
			slack = minf(slack, separated)
		if slack > 0.0:
			return {"offset": candidate, "separated": true}
		if slack > best_slack:
			best_slack = slack
			best = candidate
	return {"offset": best, "separated": false}


## 把单位方块里的随机点按 boxiness 拉成椭圆 / 矩形截面。
static func _section(lane: Vector3, boxiness: float) -> Vector3:
	var rounded := lane.normalized() * minf(1.0, lane.length())
	return rounded.lerp(lane, clampf(boxiness, 0.0, 1.0))


## 群内游走幅度相对体长 0.34 m 锚点的倍率（`DRIFT_REACH` 是锚点值）。
## 小鱼按体长同比缩小游走量，大鱼同比放大 —— 两者都是「晃自己约 15% 体长」。
func _drift_scale() -> float:
	var body_length: float = SpeciesLib.get_species(species)["length"]
	return clampf(body_length / 0.34, 0.35, 3.5)


## 每个小群只采样两次曲线。发卡弯内外侧的鱼位移不同，不能直接共用群心切线。
## 用很短的前视估计每条鱼实际轨迹的切向，避免鱼头逆着位移。
const TURN_LOOKAHEAD := 0.18


func _school_frame(school_index: int, time: float) -> Dictionary:
	var frame := _pose_at(school_index, time)
	var future := _pose_at(school_index, time + TURN_LOOKAHEAD)
	# 开放路径的循环重生点不算一次转弯；保持原朝向。
	var advance: Vector3 = future.origin - frame.origin
	var speed_mps := float(_schools[school_index]["speed"])
	if advance.length_squared() < pow(speed_mps * TURN_LOOKAHEAD + 0.10, 2.0):
		frame["future"] = future
	return frame


func _pose_at(school_index: int, time: float) -> Dictionary:
	var school: Dictionary = _schools[school_index]
	var travel := _travel(school, time)
	var along := fposmod(travel, _length) if loop else clampf(travel, 0.0, _length)
	var lane := _section(school["lane"], boxiness)
	# 沿路径方向的前后错开用「弧长」实现，不改曲线本身。
	var ahead := fposmod(along + lane.z * _school_extent.z, _length) if loop \
		else clampf(along + lane.z * _school_extent.z, 0.0, _length)
	# sample_baked_with_rotation 的 -Z 就是曲线切线方向。
	var baked := _curve.sample_baked_with_rotation(ahead, true, true)
	var basis := baked.basis.orthonormalized()
	# 群心自己也在缓慢游走，让几个群之间不是死板地保持初始间距。
	var wobble := float(school["wobble"])
	var center_drift := Vector3(
		sin(time * 0.23 + wobble) * 0.35,
		sin(time * 0.19 + wobble * 1.7) * 0.22,
		0.0) * minf(1.0, spread_width * 0.25)
	var center_local := Vector3(
		lane.x * _school_extent.x,
		lane.y * _school_extent.y,
		0.0) + center_drift
	# 朝向：沿切线（帧的 -Z），叠加一个由横向偏移带来的轻微偏航，鱼群才会「跟着弯道散开」。
	# Basis.looking_at(h) 的 -Z 轴就等于 h（不是 -h），所以直接传行进方向。
	var heading := (basis * Vector3(lane.x * 0.10, 0.0, -1.0)).normalized()
	var up := (basis * Vector3.UP).normalized()
	return {
		"origin": baked.origin,
		"basis": basis,
		"center_local": center_local,
		"look": Basis.looking_at(heading, up),
	}


## 群内个体游走幅度的倍率（**全群相同**，只依赖鱼种与 `school_radius`）。
## 幅度随体长缩放（`_drift_scale`），否则小鱼晃得比自己的身位还远。
func _drift_gain() -> float:
	return minf(1.0, school_radius * 0.35) * _drift_scale()


func _agent_point(agent: Dictionary, frame: Dictionary, drift_gain: float, time: float) -> Vector3:
	# 群内个体小幅游走：让群里的鱼不是死板地保持初始偏移。
	var agent_wobble := float(agent["wobble"])
	var drift := Vector3(
		sin(time * 0.61 + agent_wobble) * 0.16,
		sin(time * 0.47 + agent_wobble * 1.7) * 0.11,
		sin(time * 0.39 + agent_wobble * 2.3) * 0.16) * drift_gain
	var local: Vector3 = (frame["center_local"] as Vector3) + (agent["local"] as Vector3) + drift
	return (frame["origin"] as Vector3) + (frame["basis"] as Basis) * local + center_offset


func _agent_transform_in(agent: Dictionary, frame: Dictionary, drift_gain: float, time: float) -> Transform3D:
	var position := _agent_point(agent, frame, drift_gain, time)
	var look: Basis = frame.look
	if frame.has("future"):
		var delta := _agent_point(agent, frame.future, drift_gain, time + TURN_LOOKAHEAD) - position
		if delta.length_squared() > 0.000001:
			var direction := delta.normalized()
			var up := look.y if absf(direction.dot(look.y)) < 0.98 else look.x
			look = Basis.looking_at(direction, up)
	var scale := float(agent["scale"])
	# ⚠️ 体型是**局部**非等比缩放（`look * Basis.from_scale`），不是 `look.scaled(...)`：
	# `Basis.scaled` 是全局缩放（缩放行 = 按父空间轴向），非等比时会把鱼身扭成斜的；
	# 只有右乘对角阵才是「沿鱼自己的体侧 / 背腹 / 体长轴」缩放。
	return Transform3D(look * Basis.from_scale(_shape * scale), position)


func _agent_transform(agent: Dictionary, time: float) -> Transform3D:
	## 返回「路径局部空间」里的实例变换（曲线点所在的坐标系）。
	##
	## ⚠️ 这是**验收接口**的慢路径（`agent_transforms` / `agent_world_positions` /
	## `agent_lods`），每条鱼各算一次群帧 —— 简单但贵。`sample()` 走
	## `_agent_transform_in` + 按群缓存的群帧，两条路径算式相同。
	if _curve == null or _length <= 0.01:
		return Transform3D.IDENTITY
	var frame := _school_frame(int(agent["school"]), time)
	return _agent_transform_in(agent, frame, _drift_gain(), time)


## 一群鱼从出发起已经游过的弧长（米）。
## loop=false 时按「一轮」的弧长取模：鱼游到尽头淡出后，会在起点重新淡入，
## 表现上就是一个持续出鱼的发射器，而不是游一趟就永久消失。
func _travel(school: Dictionary, time: float) -> float:
	var start := float(school["start"]) * _length * spawn_span
	if loop:
		return start + float(school["speed"]) * time
	return start + fposmod(float(school["speed"]) * time, _length)


## 一群鱼的淡出系数。**只依赖群**（`_travel` 也只看群的 start / speed），
## 所以 `sample()` 按群缓存它；`_fade` 是同一算式的单条包装。
func _school_fade(school_index: int, time: float) -> float:
	if loop or _curve == null or _length <= 0.01:
		return 1.0
	var school: Dictionary = _schools[school_index]
	var travel := _travel(school, time)
	var edge := minf(travel, _length - travel)
	return clampf(edge / 3.0, 0.0, 1.0)


func _fade(agent: Dictionary, time: float) -> float:
	return _school_fade(int(agent["school"]), time)


## 冻结时钟的入口：不推进时间，按当前时间摆好三档实例。
func sample(time: float) -> void:
	_ensure_built()
	_clock = maxf(time, 0.0)
	var camera := get_viewport().get_camera_3d() if get_viewport() != null else null
	var has_camera := camera != null
	var camera_position := camera.global_position if has_camera else Vector3.ZERO
	var counts := [0, 0, 0]

	# 曲线点在路径节点的局部空间里，而 MultiMesh 挂在发射器自己下面：
	# 发射器如果相对 Path3D 有偏移/旋转，这里必须换算，否则鱼会整体错位。
	var path := _resolve_path()
	var to_self := Transform3D.IDENTITY
	if path != null and is_inside_tree():
		to_self = global_transform.affine_inverse() * path.global_transform

	# ⚠️⭐⭐ 群帧按群缓存：`ahead` / 曲线采样 / 群心漂移 / 朝向基 / 淡出**全部只依赖群**，
	# 同群成员算的是同一个值。重构前每条鱼各算一遍（1407 次曲线采样），
	# 现在每群只算当前和前视两个时刻。
	var frames: Array = []
	var fades: Array = []
	if _curve != null and _length > 0.01:
		frames.resize(_schools.size())
		fades.resize(_schools.size())
		for s in _schools.size():
			frames[s] = _school_frame(s, _clock)
			fades[s] = _school_fade(s, _clock)
	var drift_gain := _drift_gain()

	for agent in _agents:
		var school_index := int(agent["school"])
		var fade := 1.0
		if not frames.is_empty():
			fade = fades[school_index]
		if fade <= 0.0:
			continue
		var xform := to_self * _agent_transform_in(agent, frames[school_index], drift_gain, _clock)
		var lod := 0
		if force_lod >= 0:
			lod = force_lod
		elif has_camera:
			lod = lod_for_distance(global_transform * xform, camera_position)
		var index: int = counts[lod]
		if index >= _multimeshes[lod].instance_count:
			continue
		counts[lod] = index + 1
		var multimesh := _multimeshes[lod]
		multimesh.set_instance_transform(index, xform)
		multimesh.set_instance_custom_data(index, Color(float(agent["phase"]), float(agent["rate"]), fade, 0.0))

	# visible_instance_count 收掉尾部空位：每档只提交真正有鱼的实例。
	var box := to_self * _path_bounds()
	for lod in 3:
		_multimeshes[lod].visible_instance_count = counts[lod]
		_instances[lod].visible = counts[lod] > 0
		# 相机在远处时整群可裁；这里给一个覆盖路径与散布范围的大盒。
		_instances[lod].custom_aabb = box


## 一条鱼（世界变换）在给定相机位置下用哪一档 LOD。档位判定的**唯一来源**：
## `sample()` 与验收接口都走这里，改阈值不会让两边分叉。
func lod_for_distance(world: Transform3D, camera_position: Vector3) -> int:
	var distance := world.origin.distance_to(camera_position)
	return 0 if distance < near_distance else (1 if distance < mid_distance else 2)


func _path_bounds() -> AABB:
	if _curve == null or _length <= 0.01:
		return AABB(Vector3(-50.0, -50.0, -50.0), Vector3(100.0, 100.0, 100.0))
	var bounds := AABB(_curve.sample_baked(0.0), Vector3.ZERO)
	var steps := maxi(8, int(_length / 4.0))
	for i in steps + 1:
		var point := _curve.sample_baked(_length * float(i) / steps)
		bounds = bounds.expand(point)
	var reach := Vector3(spread_width, spread_height, spread_length) + center_offset.abs()
	bounds = bounds.grow(maxf(reach.x, maxf(reach.y, reach.z)) + 2.0)
	return bounds


## 验收用：返回当前时间下的完整状态（数量、LOD 分布、是否落在路径包络内）。
func statistics() -> Dictionary:
	var counts := [0, 0, 0]
	for lod in 3:
		counts[lod] = _multimeshes[lod].visible_instance_count
	return {
		"species": species,
		"body_length": float(SpeciesLib.get_species(species)["length"]),
		"body_shape": _shape,
		"count": count,
		"school_size": school_size,
		"school_count": _schools.size(),
		"school_radius": school_radius,
		"school_stretch": school_stretch,
		"school_spacing": school_spacing,
		## 群内采样时「全部候选都被挡住、只能略挤」的条数。验收要求恒为 0。
		"school_overlaps": _school_overlaps,
		"path_length": _length,
		"has_path": _curve != null and _length > 0.01,
		"loop": loop,
		"lod_visible": counts,
		"lod_triangles": FishMeshes.triangle_counts(),
		"draw_calls": int(counts[0] > 0) + int(counts[1] > 0) + int(counts[2] > 0),
		"near_distance": near_distance,
		"mid_distance": mid_distance,
		"frame_error": FishMeshes.frame_error(),
	}


## 验收用：某条鱼属于第几群（与 `agent_transforms` 同下标）。
func agent_schools() -> PackedInt32Array:
	_ensure_built()
	var out := PackedInt32Array()
	for agent in _agents:
		out.append(int(agent["school"]))
	return out


## 验收用：给定相机位置与时刻，每条鱼会用哪一档 LOD（与 `agent_transforms` 同下标）。
##
## ⚠️ 不能靠 `statistics()["lod_visible"]` 的**多数档**验 LOD：一条 260 m 的路线上
## 同时有好几个群，相机贴近焦点鱼时其余的群在 18 m 外，多数档本就不是近景。
## 要验「贴近用近景、拉远用远景」，只能看**指定的那条鱼**自己落在哪一档。
func agent_lods(time: float, camera_position: Vector3) -> PackedInt32Array:
	_ensure_built()
	var out := PackedInt32Array()
	for agent in _agents:
		if force_lod >= 0:
			out.append(force_lod)
			continue
		var world := global_transform * _agent_transform(agent, maxf(time, 0.0))
		out.append(lod_for_distance(world, camera_position))
	return out


## 验收用：直接算出每条鱼在给定时刻的「路径局部空间」变换。
##
## ⚠️ 不能用 `MultiMesh.get_instance_transform()` 验收：headless 用的是 dummy renderer，
## 读回来的恒是恒等变换（缩放 1.0、-Z 朝 -Z），会把「朝向对不对、缩放有没有生效」
## 误判成全错。这里走与 sample() 同一套算式，但不经渲染服务器。
func agent_transforms(time: float) -> Array[Transform3D]:
	_ensure_built()
	var out: Array[Transform3D] = []
	for agent in _agents:
		out.append(_agent_transform(agent, maxf(time, 0.0)))
	return out


## 验收用：当前时间下每条鱼的世界位置（未淡出的才算）。
func agent_world_positions(time: float) -> PackedVector3Array:
	_ensure_built()
	var out := PackedVector3Array()
	for agent in _agents:
		if _fade(agent, maxf(time, 0.0)) <= 0.0:
			continue
		out.append(global_transform * _agent_transform(agent, maxf(time, 0.0)).origin)
	return out
