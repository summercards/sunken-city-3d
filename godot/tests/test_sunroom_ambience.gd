extends SceneTree
## 家园海底氛围三件套（鱼群 / 海草 / 沙层）的结构与行为回归。
##
## 为什么单独一个测试：这三套系统是本轮新做的，此前只有临时探针在验，
## 探针不进 runner 就等于没有回归 —— 改坏城市布局或沙层烘焙不会有人知道。
##
## ⚠️ 全部断言走「不依赖渲染服务器」的口径：
##   · 鱼群用 `agent_transforms()` 而不是 `MultiMesh.get_instance_transform()`
##     —— headless 是 dummy renderer，读回恒为恒等变换，会把朝向 / 缩放误判成全错。
##   · 海草用种植器自记的 `_plant_positions`，同一原因。
##   · 沙层压痕用 `stamp_at()` 直接读压痕图，不采样屏幕像素。
const SCENE_PATH := "res://scenes/underwater/sunroom_region.tscn"
const FISH_FBX := "res://assets/models/underwater/fish/sea_fish.fbx"
## 判「鱼朝自己面对的方向前进」时，往前推多少秒。游速最慢的路线 0.6 m/s，
## 0.25 秒走 0.15 m —— 远大于 1e-6 的浮点噪声，又小到不会跨过路线接缝。
const HEADING_STEP := 0.25
## 墙面丛的株位外侧净空半径（米），与 seaweed_patch.gd 的 `wall_clearance` 默认值同口径。
## ⚠️ 种植器的球（半径 0.24 / 球心 0.26 → 覆盖 [0.02, 0.50]）必须**严格包住**这一枪，
## 否则这里红的是测试比种植器严，不是种植器漏了。
const WALL_CLEARANCE := 0.24
const WALL_CLEAR_GAP := 0.02
## 墙面草的生长仰角低于它算「偏横」（度）。45° 以上才读成「往上长」。
## ⚠️ 量的是**实例基的 Y 轴**（`plant_up_dirs`），不是命中面法线 ——
## 实测 wall_lean = 0.55 时全部 314 株仰角只有 39°（实拍读成「躺在平台上」），
## 而那些株位的命中面倾角全部 ≥ 45°，只量命中面查不出这类问题。
## ⚠️ 只对**立生海草**生效。贴地苔藓（`kind == 2`）本来就该平躺在面上，仰角必然接近 0°，
## 拿这条去量它就是把正确的东西判红（实测 3 丛墙面苔藓 178 / 180 株被判偏横）。
## 苔藓改查「完全贴着面」（生长方向·命中面法线 ≥ MOSS_FLUSH_DOT）。
const WALL_MIN_ELEVATION := 45.0
## 贴地苔藓的贴面判据：生长方向与命中面法线的夹角余弦必须 ≥ 这个值。
const MOSS_FLUSH_DOT := 0.999
## 巨藻的株高下限（米）。用户口径「高的海草至少 20 米起步，不然感受不出来」。
const KELP_MIN_HEIGHT := 20.0

var checks := 0
var failures := 0
var scene: Node3D


func _init() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func run() -> void:
	scene = (load(SCENE_PATH) as PackedScene).instantiate()
	root.add_child(scene)
	# 区域在 _ready 里建碰撞体，物理形状要几帧才提交；海草种植器自己会重试到打中为止。
	for i in 30:
		await physics_frame
		await process_frame

	_check_fish_asset()
	_check_fish_emitters()
	_check_seaweed()
	_check_sand()

	if is_instance_valid(scene):
		scene.queue_free()
	print("[sunroom-ambience] %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ---------------------------------------------------------------- 鱼资产

## 用户明确要「完整的 blender 模型 + 蒙皮文件 + 动画文件」。
## 运行时鱼群走 shader 摆尾、不逐条跑骨骼，但资产侧必须齐 —— 缺了就没法改回骨骼动画。
func _check_fish_asset() -> void:
	var packed := load(FISH_FBX) as PackedScene
	check(packed != null, "鱼 FBX 可加载")
	if packed == null:
		return
	var asset := packed.instantiate()

	var skeleton := asset.find_child("Skeleton3D", true, false) as Skeleton3D
	check(skeleton != null, "FBX 里有骨架")
	if skeleton != null:
		check(skeleton.get_bone_count() == 7, "骨架 7 根骨骼（实际 %d）" % skeleton.get_bone_count())

	var player := asset.find_child("AnimationPlayer", true, false) as AnimationPlayer
	check(player != null, "FBX 里有 AnimationPlayer")
	if player != null:
		var names := player.get_animation_list()
		check(names.size() >= 2 and names.size() <= 3, "2–3 套游动动画（实际 %d）" % names.size())
		for required in ["swim_cruise", "swim_dart", "swim_idle"]:
			check(names.has(required), "动画 %s 存在" % required)

	for lod_name in ["fish_lod0", "fish_lod1", "fish_lod2"]:
		var instance := asset.find_child(lod_name, true, false) as MeshInstance3D
		check(instance != null and instance.mesh != null, "%s 存在且有网格" % lod_name)
		if instance == null or instance.mesh == null:
			continue
		var arrays := instance.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: Variant = arrays[Mesh.ARRAY_BONES]
		var weights: Variant = arrays[Mesh.ARRAY_WEIGHTS]
		check(bones != null and weights != null, "%s 带蒙皮权重" % lod_name)
		if bones == null or weights == null:
			continue
		var weight_array := weights as PackedFloat32Array
		var bad := 0
		for i in vertices.size():
			var total := 0.0
			for k in 4:
				total += weight_array[i * 4 + k]
			if absf(total - 1.0) > 0.01:
				bad += 1
		check(bad == 0, "%s 蒙皮权重归一（异常顶点 %d）" % [lod_name, bad])
		# UV.x = 脊椎参数、顶点色 g = 分区：着色器摆尾与配色的唯一输入，缺了鱼就是死的。
		check(arrays[Mesh.ARRAY_TEX_UV] != null, "%s 带 UV（脊椎参数）" % lod_name)
		check(arrays[Mesh.ARRAY_COLOR] != null, "%s 带顶点色（AO / 分区）" % lod_name)
	asset.free()

	var counts: Dictionary = preload("res://src/diving/fish_mesh_library.gd").triangle_counts()
	var near := int(counts.get("fish_lod0", 0))
	var mid := int(counts.get("fish_lod1", 0))
	var far := int(counts.get("fish_lod2", 0))
	check(near > mid and mid > far, "三档 LOD 三角面递减 [%d, %d, %d]" % [near, mid, far])
	check(preload("res://src/diving/fish_mesh_library.gd").frame_error() == "",
		"烘焙后的鱼帧约定成立（吻端 -Z、背 +Y、体长 1 m）")


# ---------------------------------------------------------------- 鱼群发射器

func _check_fish_emitters() -> void:
	var root_node := scene.get_node_or_null("FishPaths")
	check(root_node != null, "场景里挂了 FishPaths")
	if root_node == null:
		return
	var emitters: Array = []
	for path_node in root_node.get_children():
		for child in path_node.get_children():
			if child.has_method("statistics"):
				emitters.append(child)
	check(root_node.get_meta("visual_only", false) == true, "FishPaths 只负责观赏，不是捕获目标")
	check(emitters.size() == 66, "家园 600m 景观路线齐全（实际 %d）" % emitters.size())

	var total_fish := 0
	var total_schools := 0
	var species_seen := {}
	for emitter in emitters:
		var stats: Dictionary = emitter.statistics()
		var path_name: String = emitter.get_parent().name
		var count := int(stats["count"])
		var has_path := bool(stats["has_path"])
		var path_length := float(stats["path_length"])
		check(has_path, "%s 绑到了有长度的曲线（%.1f m）" % [path_name, path_length])
		if not has_path:
			continue
		check(path_length >= 20.0, "%s 路线不是一小段（%.1f m）" % [path_name, path_length])
		species_seen[str(stats["species"])] = true
		total_fish += count
		total_schools += int(stats["school_count"])
		check(int(stats["school_size"]) > 1 and int(stats["school_count"]) < count,
			path_name + " 景观鱼按群游动")
		check(int(stats["school_overlaps"]) == 0, "%s 同群间距采样失败 %d 尾" % [path_name, stats["school_overlaps"]])

		# 冻结时钟后核对：每条鱼都落在「路径 + 散布包络」里，朝向跟着切线。
		emitter.set("autonomous", false)
		emitter.set("preview_time", 3.7)
		emitter.call("sample", 3.7)
		var transforms: Array = emitter.call("agent_transforms", 3.7)
		check(transforms.size() == count, "%s 条数与声明一致（%d / %d）" % [path_name, transforms.size(), count])
		var max_reach := float(emitter.get("spread_width")) + float(emitter.get("spread_height")) \
			+ float(emitter.get("spread_length")) + 1.0
		var worst := 0.0
		for xform: Transform3D in transforms:
			# 位置离路径的横向 / 纵向距离不该超过散布范围（+ 游走余量）。
			worst = maxf(worst, _distance_to_curve(emitter, xform.origin))
		check(worst <= max_reach, "%s 每条鱼都在路线包络内（最远 %.2f m ≤ %.2f m）" % [path_name, worst, max_reach])

		# 朝向：鱼必须朝着自己面对的方向前进（否则是横着游、倒着游，或原地打转）。
		#
		# ⚠️ 不能拿「离鱼最近的曲线点」的切线当期望朝向（`_curve_tangent_at` 旧判据）：
		# 路线有发卡弯时，两条腿在空间上只隔 0.26 m 而切线相反（NorthLoop 弧长 108.7 m
		# 与 116.6 m 处），鱼横向偏出之后「最近点」会落到**另一条腿**上，
		# 于是鱼游得完全正确却被判成倒着游。实测那 4 条鱼「自己那段弧长的切线 · 朝向 = 1.000」。
		# 现在的判据不采样曲线，只问一件可观测的事：过一小段时间，鱼有没有往自己面前走。
		var aligned := 0
		var judged := 0
		var worst_dot := 1.0
		var ahead_transforms: Array = emitter.call("agent_transforms", 3.7 + HEADING_STEP)
		for i in transforms.size():
			var now: Transform3D = transforms[i]
			var later: Transform3D = ahead_transforms[i]
			var forward := -now.basis.z.normalized()
			var displacement := later.origin - now.origin
			# 环形路线在接缝处会整段折回起点，那一步的位移是路线全长量级，不算「走反了」。
			if displacement.length() > 1.0:
				continue
			judged += 1
			var along := displacement.dot(forward)
			worst_dot = minf(worst_dot, along / maxf(displacement.length(), 1e-6))
			if along > 0.0:
				aligned += 1
		check(judged > 0 and aligned == judged,
			"%s 每条鱼都朝自己面对的方向前进（%d / %d，最差方向余弦 %.3f）" % [
				path_name, aligned, judged, worst_dot])

		# 缩放：体长 × 抖动，不能是 1.0 的未缩放网格。
		# ⚠️ 取 **z** 轴（体长轴）而不是 `get_scale().length() / sqrt(3)`：
		# 12-10 第二轮起鱼有**体型**（非等比缩放，体侧 / 背腹 / 体长），
		# 三轴长度的均方根在非等比下不等于体长，梭鱼（体型 0.52 / 0.50 / 1.0）
		# 会被算成 0.71 倍而误判。体型 z 恒为 1.0，所以 z 才是体长。
		var scale := (transforms[0] as Transform3D).basis.get_scale().z
		check(scale > 0.05 and scale < 2.0, "%s 个体缩放合理（%.2f）" % [path_name, scale])

		# LOD 真的按距离分档：相机贴近时近景档有鱼，拉远后近景档清空。
		# ⚠️ 基准必须是**某条鱼的实际位置**，不能用 `emitter.global_position` ——
		# 那是曲线起点，鱼沿几十米长的曲线分布，相机贴着起点时离鱼仍有几十米，
		# 判成远景档是对的（第一版就因为用节点原点而全红）。
		var camera := scene.get_node("Camera") as Camera3D
		var fish_positions: PackedVector3Array = emitter.call("agent_world_positions", 3.7)
		if fish_positions.is_empty():
			continue
		var anchor: Vector3 = fish_positions[0]
		var near_counts: Array = []
		var far_counts: Array = []
		for distance: float in [4.0, 140.0]:
			camera.global_position = anchor + Vector3(0.0, 1.0, distance)
			camera.make_current()
			emitter.call("sample", 3.7)
			var lod: Array = emitter.statistics()["lod_visible"]
			check(int(lod[0]) + int(lod[1]) + int(lod[2]) == fish_positions.size(),
				path_name + " 三档合计等于未淡出的鱼数")
			if distance < 10.0:
				near_counts = lod
			else:
				far_counts = lod
		check(int(near_counts[0]) > 0, "%s 相机贴近时用近景档（%s）" % [path_name, str(near_counts)])
		check(int(far_counts[0]) == 0, "%s 相机拉远后近景档清空（%s）" % [path_name, str(far_counts)])
		emitter.set("preview_time", -1.0)
		emitter.set("autonomous", true)

	check(total_fish == 6048 and total_schools == 626,
		"家园 66 条景观路线共 6048 尾、626 群（实际 %d 尾、%d 群）" % [total_fish, total_schools])
	check(species_seen.size() >= 3, "至少三种鱼（实际 %d）" % species_seen.size())
	# 12-10 第二轮扩充：17 个鱼种全部出场、体长跨度真的拉开。
	# 没有这两条，鱼种表被改回清一色 0.3 m 也没人知道。
	check(species_seen.size() == 17, "17 个鱼种全部出场（实际 %d）" % species_seen.size())
	var shortest := INF
	var longest := 0.0
	for emitter in emitters:
		var length: float = preload("res://src/diving/fish_species.gd").get_species(
			String(emitter.statistics()["species"]))["length"]
		shortest = minf(shortest, length)
		longest = maxf(longest, length)
	check(longest / shortest >= 6.0,
		"体长跨度够大（%.2f–%.2f m = %.1f 倍）" % [shortest, longest, longest / shortest])


## 发射器绑的 Path3D（`path_node` 留空时取父节点，与发射器同口径）。
func _emitter_path(emitter: Node) -> Path3D:
	var path_node: NodePath = emitter.get("path_node")
	if not path_node.is_empty():
		return emitter.get_node_or_null(path_node) as Path3D
	return emitter.get_parent() as Path3D


## 世界空间里某点到发射器曲线的最近距离（粗采样，够判「在不在包络内」）。
func _distance_to_curve(emitter: Node, point: Vector3) -> float:
	var path := _emitter_path(emitter)
	if path == null or path.curve == null:
		return 0.0
	var length := path.curve.get_baked_length()
	var best := INF
	var steps := 96
	for i in steps + 1:
		var sample: Vector3 = path.to_global(path.curve.sample_baked(length * float(i) / float(steps)))
		best = minf(best, sample.distance_to(point))
	return best


## 离某点最近的那段曲线的切线（世界空间）。
func _curve_tangent_at(emitter: Node, point: Vector3) -> Vector3:
	var path := _emitter_path(emitter)
	if path == null or path.curve == null:
		return Vector3.ZERO
	var length := path.curve.get_baked_length()
	var best := INF
	var best_offset := 0.0
	var steps := 96
	for i in steps + 1:
		var offset := length * float(i) / float(steps)
		var sample: Vector3 = path.to_global(path.curve.sample_baked(offset))
		var d := sample.distance_to(point)
		if d < best:
			best = d
			best_offset = offset
	var a: Vector3 = path.to_global(path.curve.sample_baked(maxf(0.0, best_offset - 0.5)))
	var b: Vector3 = path.to_global(path.curve.sample_baked(minf(length, best_offset + 0.5)))
	return (b - a).normalized()


# ---------------------------------------------------------------- 海草

func _check_seaweed() -> void:
	var layout := scene.get_node_or_null("SeaweedLayout")
	check(layout != null, "场景里挂了 SeaweedLayout")
	if layout == null:
		return
	var patches: Array = layout.get_children()
	check(patches.size() >= 4, "至少四丛海草（实际 %d）" % patches.size())

	# ⚠️ 断言必须按丛的类型分流：屋顶丛（sand_only = false）与墙面丛（wall_attach = true）
	# 脚下本来就没有沙层，拿「每一株脚下都有看得见的沙」去要求它们会把 17 丛新丛全判红。
	# 沙相关的累计量也只算沙地丛，否则屋顶 / 墙面丛会污染它们。
	var total := 0
	var chunks := 0
	var sand_total := 0
	var visible_all := 0
	var worst_gap := 999.0
	var worst_bury := 0.0
	var roof_total := 0
	var roof_off_sand := 0
	var wall_total := 0
	var wall_clear := 0
	var wall_in_radius := 0
	var wall_flat := 0
	var moss_wall_total := 0
	var moss_wall_flush := 0
	var moss_total := 0
	var kelp_total := 0
	var kelp_short := 0
	var kelp_headroom_ok := 0
	var space := scene.get_world_3d().direct_space_state
	var sphere := SphereShape3D.new()
	sphere.radius = WALL_CLEARANCE
	for patch: Node3D in patches:
		var stats: Dictionary = patch.statistics()
		var placed := int(stats["placed"])
		check(placed > 0, "%s 种上了 %d 株" % [patch.name, placed])
		total += placed
		chunks += int(stats["chunks"])
		var positions: PackedVector3Array = stats["plant_positions"]
		var normals: PackedVector3Array = stats["plant_normals"]
		var up_dirs: PackedVector3Array = stats["plant_up_dirs"]
		check(positions.size() == placed, "%s 株位记录与株数一致（%d / %d）" % [patch.name, positions.size(), placed])
		check(up_dirs.size() == placed, "%s 生长方向记录与株数一致（%d / %d）" % [patch.name, up_dirs.size(), placed])
		var is_wall := bool(stats["wall_attach"])
		var is_sand := bool(stats["sand_only"])
		# ⚠️ 分类**先看 kind**：苔藓丛既有沙地的（sand_only = true）也有屋顶的（sand_only = false）
		# 和墙面的（wall_attach = true），只按这两个开关分会把苔藓塞进三组里，
		# 然后「每一株脚下都有看得见的沙」会把屋顶苔藓判红、
		# 「生长仰角 ≥ 45°」会把墙面苔藓判红（它本来就该平躺）。
		var patch_kind := int(stats["kind"])
		var is_moss := patch_kind == 2
		var is_kelp := patch_kind == 1
		if is_moss:
			moss_total += placed
		if is_kelp:
			kelp_total += placed
			if float(patch.get("height_min")) < KELP_MIN_HEIGHT:
				kelp_short += 1
			# 巨藻的株高要 20–32 m，必须**逐株实测头顶净空**够株高。
			# （种植器的 `headroom` 判据之外再实测一遍 —— 街面上方常有骑楼 / 桥面 /
			# 阳台底板，巨藻会直接穿进去，实拍读成「草从天花板里长出来」。）
			var kelp_need := float(patch.get("height_max"))
			for point in positions:
				var reach := _reach_up(point + Vector3(0.0, 0.2, 0.0), 60.0)
				if reach >= kelp_need:
					kelp_headroom_ok += 1
		if is_sand:
			# 决定性判据：沙层是纯视觉、不建碰撞，沙面必须浮在株位地面之上且不被着色器丢掉，
			# 否则草读成「直接长在铺装上」。
			sand_total += placed
			for point in positions:
				var sand_y := _sand_y(point.x, point.z)
				if is_nan(sand_y):
					continue
				var gap := sand_y - point.y
				worst_gap = minf(worst_gap, gap)
				worst_bury = maxf(worst_bury, gap)
				if gap >= -0.02 and gap <= 0.40 and not _sand_discarded(point.x, point.z):
					visible_all += 1
		elif is_wall:
			# 墙面丛：每一株外侧都要有净空（没种进屋里 —— 单面网格下「屋里」是透的），
			# 落在种植圆盘内（没吸到远处墙面）。
			wall_total += placed
			var center: Vector3 = patch.global_transform * patch.center
			for index in positions.size():
				var point := positions[index]
				var outward: Vector3 = normals[index]
				var probe := PhysicsShapeQueryParameters3D.new()
				probe.shape = sphere
				probe.collision_mask = 1
				probe.transform = Transform3D(Basis.IDENTITY, point + outward * (WALL_CLEARANCE + WALL_CLEAR_GAP))
				if space.intersect_shape(probe, 1).is_empty():
					wall_clear += 1
				if Vector2(point.x - center.x, point.z - center.z).length() <= float(patch.get("radius")) + 0.05:
					wall_in_radius += 1
				# ⚠️ 生长方向判据按形态分流：
				#   · 立生海草 —— 仰角必须 ≥ 45°，否则实拍读成「躺在平台上」；
				#   · 贴地苔藓 —— 本来就该平躺，仰角接近 0°，改查**完全贴着面**
				#     （生长方向·命中面法线 ≥ MOSS_FLUSH_DOT）。
				# 混用一条判据会把墙面苔藓 178 / 180 株判成「偏横」。
				if is_moss:
					moss_wall_total += 1
					if up_dirs[index].dot(outward) >= MOSS_FLUSH_DOT:
						moss_wall_flush += 1
				else:
					var elevation := rad_to_deg(asin(clampf(up_dirs[index].y, -1.0, 1.0)))
					if elevation < WALL_MIN_ELEVATION:
						wall_flat += 1
		elif not is_kelp:
			# 屋顶 / 露台丛：每一株脚下都**没有**沙层 —— 混进沙里就是选点选回了街面。
			#
			# ⚠️ 巨藻丛（kind == 1）**不能进这一组**：它 `sand_only = false` 只是因为
			# 「长在街面沙斑上但不做沙面判据」，脚下本来就有沙 —— 拿屋顶的判据去量它
			# 会把巨藻 52 株全判红（实测「屋顶丛每一株脚下都没有沙层（849 / 874）」）。
			roof_total += placed
			for point in positions:
				var sand_y := _sand_y(point.x, point.z)
				if is_nan(sand_y) or absf(sand_y - point.y) > 0.6:
					roof_off_sand += 1

	check(total >= 300, "海草总株数够铺开（%d 株 / %d 块）" % [total, chunks])
	# 长海带单独减速，宽叶巨藻与苔藓维持原节奏。
	var ribbon_speed := -1.0
	var kelp_speed := -1.0
	var moss_speed := -1.0
	for patch: Node3D in patches:
		var material := patch.get("_material") as ShaderMaterial
		if material == null: continue
		var speed := float(material.get_shader_parameter("sway_speed"))
		match int(patch.get("kind")):
			0: ribbon_speed = speed
			1: kelp_speed = speed
			2: moss_speed = speed
	check(absf(ribbon_speed - 0.62 * 0.43) < 0.0005,
		"长海带摆动速度为原值的 0.43 倍（实测 %.4f）" % ribbon_speed)
	check(absf(kelp_speed - 0.62) < 0.0005 and absf(moss_speed - 0.62) < 0.0005,
		"宽叶巨藻与苔藓摆动速度不变（%.4f / %.4f）" % [kelp_speed, moss_speed])
	check(sand_total > 0, "街面沙地丛合计 %d 株" % sand_total)
	check(visible_all == sand_total, "街面沙地丛每一株脚下都有看得见的沙（%d / %d）" % [visible_all, sand_total])
	check(worst_gap >= -0.02, "沙面从未低于株位地面（最低 %.3f m）" % worst_gap)
	check(worst_bury <= 0.40, "沙面从未高出太多（最高 %.3f m，草根没埋进沙里）" % worst_bury)
	if roof_total > 0:
		check(roof_off_sand == roof_total,
			"屋顶丛每一株脚下都没有沙层（%d / %d）" % [roof_off_sand, roof_total])
	if wall_total > 0:
		check(wall_clear == wall_total,
			"墙面丛每一株外侧都有净空（%d / %d）" % [wall_clear, wall_total])
		check(wall_in_radius == wall_total,
			"墙面丛每一株都落在种植圆盘内（%d / %d）" % [wall_in_radius, wall_total])
		check(wall_flat == 0,
			"立生墙面丛没有偏横的株位（仰角 < %.0f° 的 %d / %d）" % [WALL_MIN_ELEVATION, wall_flat, wall_total])
	if moss_wall_total > 0:
		check(moss_wall_flush == moss_wall_total,
			"墙面苔藓每一株都完全贴着面（生长方向·命中面法线 ≥ %.3f 的 %d / %d）"
			% [MOSS_FLUSH_DOT, moss_wall_flush, moss_wall_total])
	if moss_total > 0:
		check(moss_total > 0, "贴地苔藓合计 %d 株" % moss_total)
	if kelp_total > 0:
		check(kelp_total > 0, "宽叶巨藻合计 %d 株" % kelp_total)
		check(kelp_short == 0,
			"巨藻丛的株高下限都 ≥ %.0f m（用户口径「至少 20 米起步」，不合规 %d 丛）"
			% [KELP_MIN_HEIGHT, kelp_short])
		check(kelp_headroom_ok == kelp_total,
			"巨藻每一株头顶净空都够株高上限（%d / %d）" % [kelp_headroom_ok, kelp_total])

	# 三档 LOD 真的按相机距离切。
	# ⚠️ 样本丛必须挑**立生海草**（长海带 / 巨藻）：苔藓三档三角面恒为 2 / 2 / 2
	# （平躺四边形不随距离减面），拿它当样本会把「三角面递减」判红。
	# 长海带与巨藻都递减（8/4/1 段 vs 24/12/4 段），两者都能当样本。
	var camera := scene.get_node("Camera") as Camera3D
	var sample_patch: Node3D = patches[0]
	for patch: Node3D in patches:
		if int(patch.get("kind")) != 2:
			sample_patch = patch
			break
	var center: Vector3 = sample_patch.global_transform * sample_patch.center
	var seen := [false, false, false]
	for pair: Array in [[8.0, 0], [30.0, 1], [120.0, 2]]:
		var distance: float = pair[0]
		camera.global_position = center + Vector3(0.0, 2.0, distance)
		camera.make_current()
		for patch in patches:
			patch.set_process(true)
		for i in 20:
			await process_frame
		# ⚠️ 必须显式刷新：生产代码的 `_process` 有 0.3 s 节流（25 丛 × 3 档一起切太贵），
		# 这里只等 20 帧刚好卡在节流边界上 —— 实测「30 m 该判中景」读到的是上一轮的近景档。
		# 验收要验的是「距离 → 档位」的映射，不是节流时序。
		sample_patch.call("_update_lod", true)
		var distribution: Array = sample_patch.statistics()["lod_visible"]
		if int(distribution[int(pair[1])]) > 0:
			seen[int(pair[1])] = true
	check(seen[0] and seen[1] and seen[2], "海草三档 LOD 都出现过 %s" % str(seen))

	var triangles: Array = sample_patch.statistics()["triangles_per_plant"]
	check(int(triangles[0]) > int(triangles[1]) and int(triangles[1]) > int(triangles[2]),
		"海草三档三角面递减 %s" % str(triangles))


# ---------------------------------------------------------------- 沙层

func _check_sand() -> void:
	var sand := scene.get_node_or_null("SeabedSand")
	check(sand != null, "场景里挂了 SeabedSand")
	if sand == null:
		return
	var stats: Dictionary = sand.statistics()
	var chunks := int(stats.get("chunks", 0))
	var triangles := int(stats.get("triangles", 0))
	check(chunks > 0 and triangles > 0, "沙层烘焙产物已加载（%d 块 / %d 三角面）" % [chunks, triangles])
	check(int(stats.get("stamp_resolution", 0)) > 0, "压痕图已建")

	# 踩踏：角色贴底走过的地方必须真的留下压痕，且强度封顶不叠成实心坑。
	var before: float = sand.stamp_at(Vector3(30.0, -22.0, -40.0))
	check(before <= 0.01, "没走过的地方没有压痕（%.3f）" % before)
	for step in 6:
		sand.update_sand(0.2, Vector3(30.0 + step * 0.4, -22.0, -40.0), 0.2, 1.6)
	var after: float = sand.stamp_at(Vector3(30.0, -22.0, -40.0))
	check(after > 0.2, "贴底走过留下压痕（%.3f）" % after)
	check(after <= 1.0, "压痕强度封顶（%.3f）" % after)

	# 压痕不消失：深海沙没有潮水回填。
	# ⚠️ 顺序有讲究：压痕窗口跟随潜水员（带滞回），角色走远后旧压痕会被整窗丢弃
	#（实现里写明的内存边界）。所以「不消失」必须让角色**留在压痕附近**验，
	# 而「悬空不留痕」和「滑走丢弃」都要用窗口内的点。
	for step in 10:
		sand.update_sand(0.5, Vector3(30.0, -21.0, -40.0), 3.0, 0.0)
	check(sand.stamp_at(Vector3(30.0, -22.0, -40.0)) > 0.2, "压痕不随时间消失")

	# 悬空：不贴底就不该盖章（角色在水里游过不该在沙上留印）。点在窗口内，才测得出「没盖」。
	var hover := Vector3(33.0, -15.0, -40.0)
	sand.update_sand(0.2, hover, 3.0, 2.0)
	check(sand.stamp_at(hover) <= 0.01, "悬空移动不留压痕")

	# 扬沙：贴底移动会扬起沙尘。
	var puffs_before := int(sand.statistics()["puffs_active"])
	for step in 8:
		sand.update_sand(0.2, Vector3(-20.0 + step * 0.5, -22.0, 20.0), 0.2, 1.8)
	var puffs_after := int(sand.statistics()["puffs_active"])
	check(puffs_after > puffs_before, "贴底移动扬起沙尘（%d → %d）" % [puffs_before, puffs_after])

	# 窗口滑走后的行为：角色走远后旧压痕被丢弃 —— 这是有意的内存边界，不是泄漏。
	sand.update_sand(0.2, Vector3(-60.0, -22.0, 60.0), 0.2, 1.6)
	check(sand.stamp_at(Vector3(30.0, -22.0, -40.0)) <= 0.01, "窗口滑走后旧压痕丢弃")


# ---------------------------------------------------------------- 沙层读数（与着色器同式）

var _sand_grid := {}
var _sand_cell := 2.0
var _mask := PackedFloat32Array()
var _cells := 0
var _half := 120.0


func _ensure_sand_data() -> void:
	if not _sand_grid.is_empty():
		return
	var sand := scene.get_node_or_null("SeabedSand")
	if sand != null:
		for child in sand.get_children():
			var mi := child as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for v in verts:
				var p := mi.global_transform * v
				_sand_grid[Vector2i(roundi(p.x / _sand_cell), roundi(p.z / _sand_cell))] = p.y
	var bytes := FileAccess.get_file_as_bytes("res://assets/baked/seabed_sand_mask.bin")
	if bytes.size() < 12:
		return
	var header := bytes.slice(0, 12).to_int32_array()
	_cells = header[2]
	_half = float(_cells) * 0.5
	_mask = bytes.slice(12).to_float32_array()


## 从 `from` 垂直往上打，返回打中前的距离；打不到返回 `length`。
## 巨藻用它逐株实测头顶净空（街面上方常有骑楼 / 桥面 / 阳台底板）。
func _reach_up(from: Vector3, length: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * length, 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hit := scene.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return length
	return from.distance_to(hit["position"])


func _sand_y(x: float, z: float) -> float:
	_ensure_sand_data()
	if _sand_grid.is_empty():
		return NAN
	var cx := floorf(x / _sand_cell) * _sand_cell
	var cz := floorf(z / _sand_cell) * _sand_cell
	var k0 := Vector2i(roundi(cx / _sand_cell), roundi(cz / _sand_cell))
	var k1 := Vector2i(roundi((cx + _sand_cell) / _sand_cell), roundi(cz / _sand_cell))
	var k2 := Vector2i(roundi((cx + _sand_cell) / _sand_cell), roundi((cz + _sand_cell) / _sand_cell))
	var k3 := Vector2i(roundi(cx / _sand_cell), roundi((cz + _sand_cell) / _sand_cell))
	if not (_sand_grid.has(k0) and _sand_grid.has(k1) and _sand_grid.has(k2) and _sand_grid.has(k3)):
		return NAN
	var h0: float = _sand_grid[k0]
	var h1: float = _sand_grid[k1]
	var h2: float = _sand_grid[k2]
	var h3: float = _sand_grid[k3]
	var u := (x - cx) / _sand_cell
	var v := (z - cz) / _sand_cell
	if u >= v:
		return h0 + (h1 - h0) * u + (h2 - h1) * v
	return h0 + (h2 - h3) * u + (h3 - h0) * v


## 逐字复现 `shaders/seabed_sand.gdshader` 的沙斑边缘 discard 判据。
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


func _dist_bilinear(x: float, z: float) -> float:
	_ensure_sand_data()
	if _mask.is_empty():
		return INF
	var fx := x + _half - 0.5
	var fz := z + _half - 0.5
	var i0 := int(floor(fx))
	var j0 := int(floor(fz))
	var tx := fx - float(i0)
	var tz := fz - float(j0)
	var sum := 0.0
	var total := 0.0
	for dj in 2:
		for di in 2:
			var i := clampi(i0 + di, 0, _cells - 1)
			var j := clampi(j0 + dj, 0, _cells - 1)
			var w := (tx if di == 1 else 1.0 - tx) * (tz if dj == 1 else 1.0 - tz)
			sum += _mask[j * _cells + i] * w
			total += w
	return sum / total if total > 0.0 else 0.0


func _sand_discarded(x: float, z: float) -> bool:
	if _mask.is_empty():
		return false
	var q := Vector2(x, z)
	var dist := _dist_bilinear(x, z)
	var jitter := (_sand_value(q * 0.67) - 0.5) * 1.4 + (_sand_value(q * 3.3) - 0.5) * 0.6
	return dist < 1.0 or dist + jitter * 1.1 < 2.0
