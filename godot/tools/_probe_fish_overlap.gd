extends SceneTree
## 量化「同群鱼互相穿插」—— 用**精确的分离轴检测（SAT）**，不用欧氏距离。
##
## ⚠️ 两版判据都错过：
##   1. `_probe_fish_schools_density.gd` 只量**平均**最近邻（最差 0.79 m = 2.0 体长），
##      平均值把「少数几条贴在一起」完全抹掉。
##   2. 本工具的第一版用「欧氏距离 < 最长体长」判穿插，**比发射器的判据还粗**：
##      两条鱼并排隔 0.3 m、纵向对齐时欧氏距离只有 0.3 m，可体侧半宽才 0.052 m，
##      它们根本不穿插 —— 这种判据会把「并排」误报成「穿插」。
##
## 现在：每条鱼一个**有向包围盒**（近景模型的实测 AABB × 缩放，再叠加着色器的摆尾位移），
## 两条鱼之间跑 15 轴 SAT。这一套算式与发射器内部的「三轴近似」判据互相独立，
## 所以它能真的验出发射器的判据够不够。
##
## 鱼的帧约定（fish_mesh_library.gd）：体侧 = X、背 = +Y、吻端 = -Z。

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const TIMES: Array[float] = [0.0, 3.7, 10.0, 30.0, 60.0, 120.0]
const FishMeshes = preload("res://src/diving/fish_mesh_library.gd")
const SpeciesLib = preload("res://src/diving/fish_species.gd")
## 着色器摆尾：lateral + head_counter = swim_amp × (1 - 0.18)。
## ⚠️ swim_amp / bob_amp 逐鱼种不同，不能写死 —— 从鱼种表读，与着色器 uniform 同一个来源。
const SWIM_HEAD_COUNTER := 0.82


func _init() -> void:
	call_deferred("run")


## 模型实测中心与半尺寸（体长 1 m）。由 run() 里的 AABB 扫描填入。
## ⚠️ 中心不一定在原点 —— 不能拿实例原点当盒子中心，两条体长不同的鱼会算错半个身位。
var _center := Vector3.ZERO
var _half := Vector3(0.134, 0.212, 0.5)


## 两条有向盒子是否相交（15 轴 SAT）。boxes = [中心, 三个单位轴, 三个半长]。
static func _boxes_overlap(
	a_center: Vector3, a_axes: Array[Vector3], a_half: Vector3,
	b_center: Vector3, b_axes: Array[Vector3], b_half: Vector3
) -> bool:
	var offset := b_center - a_center
	var axes: Array[Vector3] = []
	axes.append_array(a_axes)
	axes.append_array(b_axes)
	for i in 3:
		for j in 3:
			var cross := a_axes[i].cross(b_axes[j])
			if cross.length_squared() > 1e-8:
				axes.append(cross.normalized())
	for axis in axes:
		var distance := absf(offset.dot(axis))
		var reach_a := 0.0
		var reach_b := 0.0
		for i in 3:
			reach_a += a_half[i] * absf(a_axes[i].dot(axis))
			reach_b += b_half[i] * absf(b_axes[i].dot(axis))
		if distance > reach_a + reach_b:
			return false
	return true


func run() -> void:
	# ---- 1) 近景模型的实测 AABB ----
	var arrays := FishMeshes.mesh(0).surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	for v in vertices:
		min_v = min_v.min(v)
		max_v = max_v.max(v)
	var size := max_v - min_v
	_center = (min_v + max_v) * 0.5
	_half = size * 0.5
	var mesh_half := _half
	print("[overlap] 近景模型 AABB  体侧 %.3f × 背腹 %.3f × 体长 %.3f（体长倍数）" % [size.x, size.y, size.z])
	print("[overlap] 盒子中心 %s（≠ 实例原点 %s 时，两条体长不同的鱼会算错半个身位）" % [
		str(_center), "0,0,0" if _center.length() > 1e-4 else "≈"])

	# ---- 2) 逐路线逐时刻的 SAT ----
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 8:
		await physics_frame
	var paths := scene.get_node("FishPaths")

	var total_pairs := 0
	var worst_route := ""
	var worst_pairs := 0
	var worst_cross := 0
	var failed := 0
	var detail_prints := 0
	for route in paths.get_children():
		var emitter: Node = route.get_node_or_null("Emitter")
		if emitter == null:
			continue
		var schools: PackedInt32Array = emitter.call("agent_schools")
		var agents: Array = emitter.get("_agents")
		var stats: Dictionary = emitter.call("statistics")
		var species_id := String(emitter.get("species"))
		var swim := SpeciesLib.get_swim(species_id)
		# ⚠️ 体型是非等比缩放（体侧 / 背腹 / 体长）：盒子半长与中心都要乘它。
		# 高身鱼（蝶鱼 shape.y 1.28）的背腹半长是标准鱼的 1.28 倍，
		# 按等比算会把它们判成「不穿插」而实际叠在一起。
		var shape := SpeciesLib.body_shape(species_id)
		# 着色器给每条鱼加的位移（体长倍数），逐鱼种不同。
		var amp := float(swim["amp"])
		var shader_reach := Vector3(amp * SWIM_HEAD_COUNTER, float(swim["bob"]), 0.5 * amp * amp)
		var overlaps := int(stats["school_overlaps"])
		if overlaps > 0:
			failed += 1
			print("[overlap] ⚠️ %s 采样时有 %d 条鱼「全部候选都被挡住」，间距约束没满足" % [route.name, overlaps])
		var line := ""
		var route_worst := 0
		var route_cross_worst := 0
		for time in TIMES:
			var transforms: Array[Transform3D] = emitter.call("agent_transforms", time)
			var members := {}
			for i in mini(transforms.size(), schools.size()):
				if float(emitter.call("_fade", agents[i], time)) <= 0.0:
					continue
				if not members.has(schools[i]):
					members[schools[i]] = []
				(members[schools[i]] as Array).append(i)
			var pairs := 0
			var cross_pairs := 0
			for key in members:
				var indices: Array = members[key]
				for i in indices.size():
					for j in range(i + 1, indices.size()):
						var ia: int = indices[i]
						var ib: int = indices[j]
						var xa: Transform3D = emitter.global_transform * transforms[ia]
						var xb: Transform3D = emitter.global_transform * transforms[ib]
						var sa := float(agents[ia]["scale"])
						var sb := float(agents[ib]["scale"])
						var axes_a: Array[Vector3] = [
							xa.basis.x.normalized(), xa.basis.y.normalized(), xa.basis.z.normalized()]
						var axes_b: Array[Vector3] = [
							xb.basis.x.normalized(), xb.basis.y.normalized(), xb.basis.z.normalized()]
						# 盒子中心 = 实例原点 + 朝向 × (网格中心 × 体型 × 体长)。
						# ⚠️ 不能拿实例原点当盒子中心：网格中心未必在原点。
						var basis_a := xa.basis.orthonormalized()
						var basis_b := xb.basis.orthonormalized()
						var center_a: Vector3 = xa.origin + basis_a * (_center * shape * sa)
						var center_b: Vector3 = xb.origin + basis_b * (_center * shape * sb)
						# 半长 = （模型半尺寸 + 着色器位移）× 体型 × 体长。
						var half_a := (mesh_half + shader_reach) * shape * sa
						var half_b := (mesh_half + shader_reach) * shape * sb
						if _boxes_overlap(center_a, axes_a, half_a, center_b, axes_b, half_b):
							pairs += 1
							# 只在首次出现时把细节打出来：发射器的判据漏了什么，看这里。
							if detail_prints < 6:
								detail_prints += 1
								var delta: Vector3 = center_b - center_a
								print("[overlap]   ↳ %s t=%.0f 鱼#%d/#%d 交叠：体长 %.3f/%.3f  盒子中心差 (%.3f, %.3f, %.3f)  半长和 x%.3f y%.3f z%.3f" % [
									route.name, time, ia, ib, sa, sb, delta.x, delta.y, delta.z,
									half_a.x + half_b.x, half_a.y + half_b.y, half_a.z + half_b.z])
			# 跨群：同一条路线上不同群的鱼（发卡弯两条腿贴得很近时会迎面穿过）。
			var keys := members.keys()
			for ki in keys.size():
				for kj in range(ki + 1, keys.size()):
					var group_a: Array = members[keys[ki]]
					var group_b: Array = members[keys[kj]]
					for ia: int in group_a:
						for ib: int in group_b:
							var xa: Transform3D = emitter.global_transform * transforms[ia]
							var xb: Transform3D = emitter.global_transform * transforms[ib]
							var sa := float(agents[ia]["scale"])
							var sb := float(agents[ib]["scale"])
							var axes_a: Array[Vector3] = [
								xa.basis.x.normalized(), xa.basis.y.normalized(), xa.basis.z.normalized()]
							var axes_b: Array[Vector3] = [
								xb.basis.x.normalized(), xb.basis.y.normalized(), xb.basis.z.normalized()]
							var center_a: Vector3 = xa.origin + xa.basis.orthonormalized() * (_center * shape * sa)
							var center_b: Vector3 = xb.origin + xb.basis.orthonormalized() * (_center * shape * sb)
							var half_a := (mesh_half + shader_reach) * shape * sa
							var half_b := (mesh_half + shader_reach) * shape * sb
							if _boxes_overlap(center_a, axes_a, half_a, center_b, axes_b, half_b):
								cross_pairs += 1
								if detail_prints < 6:
									detail_prints += 1
									print("[overlap]   ↳ %s t=%.0f **跨群** 鱼#%d(群%d)/#%d(群%d) 交叠" % [
										route.name, time, ia, schools[ia], ib, schools[ib]])
			route_worst = maxi(route_worst, pairs)
			route_cross_worst = maxi(route_cross_worst, cross_pairs)
			line += " t%.0f:%d(+%d)" % [time, pairs, cross_pairs]
		total_pairs += route_worst
		if route_worst > worst_pairs:
			worst_pairs = route_worst
			worst_route = String(route.name)
		print("[overlap] %-14s 同群交叠对数（括号内为跨群）%s  → 同群最多 %d，跨群最多 %d" % [
			route.name, line, route_worst, route_cross_worst])
		worst_cross = maxi(worst_cross, route_cross_worst)

	print("\n[overlap] 全场：同群最多同时交叠 %d 对（%s）；跨群最多 %d 对；采样未满足约束的路线 %d 条" % [
		worst_pairs, worst_route, worst_cross, failed])
	quit(0 if worst_pairs == 0 and worst_cross == 0 and failed == 0 else 1)
