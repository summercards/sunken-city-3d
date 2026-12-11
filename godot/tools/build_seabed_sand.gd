extends SceneTree
## 家园海底沙层的**离线烘焙**脚本：把「和地表一致的沙层网格」一次算好落盘。
##
## 为什么必须离线：城市全部三角面 2,903,296，可行走地面 119,110 面 / 148,259 m²。
## 运行时遍历城市网格做接地要几十秒，绝不能放进游戏流程。
##
## 口径（全部来自实测，见 docs/development/2026-12-10_seabed_sand.md）：
##   · 覆盖区 = 可行走（法线朝上）+ 高度带内 + **平坦**（1 m 网格 3×3 邻域高差 ≤ 0.35 m）。
##     实测平坦部分 32,326 面 / 94,641 m²，占可行走面积 64%。
##   · 沙层网格用 2 m 规则网格，**不照抄铺装三角面**：铺装三角面平均边长约 2.4 m，
##     顶点太稀，承载不了沙面起伏；2 m 网格只要约 47K 面（城市面的 1.6%）。
##   · 顶点高度 = 周围 1 m 采样的**最高值** + 沙厚。取最高值而不是中心值：
##     平坦判据允许 0.35 m 的高差，中心值会让沙层局部沉到铺装下面穿模。
##   · 沙厚 6–11 cm，边缘压到地表以下 3 cm 并交给着色器做抖动淡出，沙自然消失在铺装里。
##   · 不覆盖坡道 / 台阶 / 墙根（它们不是平坦格）。
##
## 重跑会覆盖 `assets/baked/seabed_sand.bin` 与 `.json`（纯程序产物，没有手调内容）。
##
## 用法：Godot --headless --path godot --script res://tools/build_seabed_sand.gd

const REGION := "res://scenes/underwater/sunroom_region.tscn"
const OUT_BIN := "res://assets/baked/seabed_sand.bin"
const OUT_JSON := "res://assets/baked/seabed_sand.json"
const OUT_MASK := "res://assets/baked/seabed_sand_mask.bin"

## 1 m 采样网格：城市 240×240 m。
const HALF := 120.0
const CELL := 1.0
## 可行走高度带（世界 y）。城市在 y = -23..+26，玩家只在下层街道与外侧路面活动。
const BAND_LOW := -24.0
const BAND_HIGH := -14.0
## 平坦判据：3×3 邻域内存在的格子高差不超过这个值。
## 实测选型（tools/_probe_sand_options.gd）：0.35 → 0.06 只掉 12% 面积
## （33,628 → 29,696 m²），但格内高差从 0.35 m 降到 0.06 m，沙面不再穿模露铺装。
const FLAT_RANGE := 0.06
const FLAT_MIN_PRESENT := 5
## 沙层网格边长（米）。
const SAND_CELL := 2.0
## 沙层分块边长（米）。48 m → 城市 5×5 = 25 块，每块一个 MeshInstance3D 供引擎视锥剔除。
const CHUNK := 48.0
## 沙厚（米）。必须大于格内残余高差（0.06 m）+ 一点余量，否则沙面会被铺装顶穿。
const THICKNESS_MIN := 0.09
const THICKNESS_MAX := 0.14
## 边缘把沙层压到地表以下这么多（米），交给着色器抖动淡出。
const EDGE_SINK := 0.03
## 离非平坦区多远算「内部」（米）。
## ⚠️ 定这个值要看**街道实际宽度**，不能凭感觉。实测（tools/_probe_sand_field.gd）：
## 平坦格 29,696 个里离墙根 ≥6 m 的只有 4,312 个（21%）—— 旧城街道本来就窄。
## EDGE_FADE = 5.0 时 79% 的地面落在边缘带里，沙斑只剩零星几块。
## 2.0 → 离墙根 2 m 外全是内部，边缘带只占贴近墙根那一圈。
const EDGE_FADE := 2.0
## 沙斑的低频噪声波长（米）与覆盖率下限。
const PATCH_WAVELENGTH := 14.0
const PATCH_KEEP := 0.18

const MAGIC := 0x53414E44  # "SAND"

## 兜底抬升的射线范围（米）。
## ⚠️ 别随手加大 LIFT_REACH_UP：实测典型埋深只有 0.13 m，+0.6 已够；
## 抬到 3.0 会把沙面直接抬到上方架空平台 / 骑楼顶面，沙层变成浮在屋顶上的板。
const LIFT_REACH_UP := 0.6
const LIFT_REACH_DOWN := 0.8

## 兜底抬升的统计（落盘前打印，用来确认这一步真的执行到了）。
var _lift_miss := 0
var _lift_raised := 0
var _lift_worst := 0.0


## 一块沙层的几何。
## ⚠️ 必须用带类型成员的内部类，不能用 Dictionary 装 PackedArray：
## Godot 4 里从 Dictionary 读出的 PackedArray 是**值拷贝**，
## `chunk["vertices"].append()` 追加到的是临时副本，原数组永远是空的。
class Chunk:
	var vertices := PackedVector3Array()
	var custom := PackedColorArray()
	var indices := PackedInt32Array()


func _init() -> void:
	call_deferred("run")


func run() -> void:
	# 烘焙器会实例化整个区域来读地表，SeabedSand 节点随之 _ready → 读上一轮的旧产物。
	# 期间会刷出一条「遮罩缺失」警告（首次运行时遮罩还没落盘），不是失败。
	var scene: Node3D = (load(REGION) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 6:
		await physics_frame
	var surfaces: Array = scene.get("_surfaces")
	var space := scene.get_world_3d().direct_space_state

	# ---- 1) 1 m 高度图：每个格子记「最高朝上平面」的高度 ----
	var n := int(HALF * 2.0 / CELL)
	var height := PackedFloat32Array()
	height.resize(n * n)
	height.fill(NAN)
	var total_tris := 0
	for record in surfaces:
		var node: Node3D = record.node
		var mesh: Mesh = record.get("mesh", node.mesh if node is MeshInstance3D else null)
		var pose: Transform3D = record.get("pose", node.global_transform)
		if mesh == null:
			continue
		var faces := mesh.get_faces()
		total_tris += faces.size() / 3
		for i in range(0, faces.size(), 3):
			var a := pose * faces[i]
			var b := pose * faces[i + 1]
			var c := pose * faces[i + 2]
			var normal := (b - a).cross(c - a)
			var area := normal.length() * 0.5
			if area <= 0.0001:
				continue
			normal = normal / (area * 2.0)
			if normal.y < 0.85:
				continue
			var cy := (a.y + b.y + c.y) / 3.0
			if cy < BAND_LOW or cy > BAND_HIGH:
				continue
			var i0 := maxi(0, int(floor((minf(a.x, minf(b.x, c.x)) + HALF) / CELL)))
			var i1 := mini(n - 1, int(floor((maxf(a.x, maxf(b.x, c.x)) + HALF) / CELL)))
			var j0 := maxi(0, int(floor((minf(a.z, minf(b.z, c.z)) + HALF) / CELL)))
			var j1 := mini(n - 1, int(floor((maxf(a.z, maxf(b.z, c.z)) + HALF) / CELL)))
			for j in range(j0, j1 + 1):
				for ii in range(i0, i1 + 1):
					var plane_y := _plane_y(a, b, c, -HALF + (float(ii) + 0.5) * CELL, -HALF + (float(j) + 0.5) * CELL)
					if is_nan(plane_y):
						continue
					var index := j * n + ii
					if is_nan(height[index]) or plane_y > height[index]:
						height[index] = plane_y

	# ---- 2) 平坦判据 ----
	var flat := PackedByteArray()
	flat.resize(n * n)
	var flat_cells := 0
	for j in n:
		for i in n:
			var index := j * n + i
			if is_nan(height[index]):
				continue
			var low := INF
			var high := -INF
			var present := 0
			for dj in range(-1, 2):
				for di in range(-1, 2):
					var x := i + di
					var z := j + dj
					if x < 0 or z < 0 or x >= n or z >= n:
						continue
					var value := height[z * n + x]
					if is_nan(value):
						continue
					present += 1
					low = minf(low, value)
					high = maxf(high, value)
			if present >= FLAT_MIN_PRESENT and high - low <= FLAT_RANGE:
				flat[index] = 1
				flat_cells += 1

	# ---- 3) 到「非平坦格」的距离（米），用于边缘渐变 ----
	var distance := PackedFloat32Array()
	distance.resize(n * n)
	for index in n * n:
		distance[index] = 0.0 if flat[index] == 0 else INF
	# ⚠️ chamfer 每一遍只能向外传一格，所以遍数必须覆盖 EDGE_FADE。
	# 早先写死 `for _pass in 2`（`reach` 算出来却没用上），距离场实际只传了 2 m ——
	# EDGE_FADE 改成多少都不影响结果，边缘带永远只有 1 格宽，沙斑轮廓只能沿网格走。
	var passes := int(EDGE_FADE / CELL) + 1
	for _pass in passes:
		for j in n:
			for i in n:
				var index := j * n + i
				var best := distance[index]
				if best <= 0.0:
					continue
				for offset: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1)]:
					var x: int = i + offset.x
					var z: int = j + offset.y
					if x < 0 or z < 0 or x >= n or z >= n:
						best = minf(best, CELL)
						continue
					var other := distance[z * n + x]
					if other <= 0.0:
						best = minf(best, CELL)
					else:
						best = minf(best, other + (1.4142 if offset.x != 0 and offset.y != 0 else 1.0) * CELL)
				distance[index] = best
		for j in range(n - 1, -1, -1):
			for i in range(n - 1, -1, -1):
				var index := j * n + i
				var best := distance[index]
				if best <= 0.0:
					continue
				for offset: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
					var x: int = i + offset.x
					var z: int = j + offset.y
					if x < 0 or z < 0 or x >= n or z >= n:
						best = minf(best, CELL)
						continue
					var other := distance[z * n + x]
					if other <= 0.0:
						best = minf(best, CELL)
					else:
						best = minf(best, other + (1.4142 if offset.x != 0 and offset.y != 0 else 1.0) * CELL)
				distance[index] = best

	# ---- 4) 沙斑密度场：只用来算沙厚，不参与出网格 ----
	# ⚠️ 密度**不参与边缘形状**，也**不参与出不出网格**：形状完全交给 1 m 遮罩贴图，
	# 着色器按世界坐标采样 —— 与 2 m 网格彻底解耦。
	# ⚠️ 网格判据必须比着色器的 discard 阈值**宽得多**，否则网格边界就等于沙斑边界：
	# 早先两者都卡在 distance = 1.0，沙斑边缘直接露出网格直边（珊瑚脚下能看到）。
	# 现在网格铺满所有平坦格，着色器在 dist < 1.5 之外才按噪声撕边。
	var density := PackedFloat32Array()
	density.resize(n * n)
	var keep_cells := 0
	for j in n:
		for i in n:
			var index := j * n + i
			if flat[index] == 0:
				density[index] = 0.0
				continue
			# 沙厚：离墙根越近越薄。形状不靠它。
			var edge := clampf((distance[index] - CELL) / EDGE_FADE, 0.0, 1.0)
			density[index] = edge
			keep_cells += 1

	# ---- 5) 生成 2 m 沙层网格，按 CHUNK 分块 ----
	var cells := int(HALF * 2.0 / SAND_CELL)
	var chunks := {}
	var total_vertices := 0
	var total_indices := 0
	for cj in cells:
		for ci in cells:
			# 这个 2 m 格出不出，只看四角能不能求出高度（位置函数）。
			# ⚠️ **不再看密度**：网格必须铺满所有平坦格，比着色器的 discard 阈值宽得多，
			# 沙斑边缘才会落在网格**内部**。早先网格判据和着色器阈值都卡在 distance = 1.0，
			# 两者重合 → 沙斑边缘直接露出网格直边（珊瑚脚下能看到）。
			var wx := -HALF + (float(ci) + 0.5) * SAND_CELL
			var wz := -HALF + (float(cj) + 0.5) * SAND_CELL
			var points := PackedVector3Array()
			var samples: Array = []
			var valid := true
			for corner: Vector2 in [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]:
				var px: float = wx + (corner.x - 0.5) * SAND_CELL
				var pz: float = wz + (corner.y - 0.5) * SAND_CELL
				var sample: Dictionary = _corner_sample(height, density, distance, flat, n, px, pz)
				if is_nan(float(sample["y"])):
					valid = false
					break
				points.append(Vector3(px, float(sample["y"]), pz))
				samples.append(sample)
			if not valid:
				continue
			# ⚠️ 四角高度必须再对**物理碰撞体**兜底抬升一次。
			# 实测（tools/_probe_sand_gap.gd）：只靠 1 m 采样格的最高平面定高时，
			# 沙斑内部 84% 的顶点沙面**低于**铺装（最深 -0.495 m）—— 铺装三角面在格内是斜的，
			# 采样格中心的高度不代表格内最高点。沙面被铺装顶穿后，边界跟着铺装三角面走，
			# 画面上就是一条笔直的硬边（珊瑚脚下那条线）。
			# 用射线从上方贴面打下来拿真实地面，保证沙面一定浮在铺装之上。
			for k in points.size():
				var point := points[k]
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
					point + Vector3(0.0, LIFT_REACH_UP, 0.0), point + Vector3(0.0, -LIFT_REACH_DOWN, 0.0), 1))
				if hit.is_empty():
					_lift_miss += 1
					continue
				var floor_y: float = (hit["position"] as Vector3).y
				if floor_y + THICKNESS_MIN > point.y:
					_lift_raised += 1
					if floor_y - point.y > _lift_worst:
						_lift_worst = floor_y - point.y
				points[k].y = maxf(point.y, floor_y + THICKNESS_MIN)
			var key := Vector2i(int(floor(wx / CHUNK)), int(floor(wz / CHUNK)))
			if not chunks.has(key):
				chunks[key] = Chunk.new()
			var chunk: Chunk = chunks[key]
			var base: int = chunk.vertices.size()
			for k in 4:
				var sample: Dictionary = samples[k]
				chunk.vertices.append(points[k])
				# r = 到非平坦区的距离系数，g = 沙斑密度（着色器按它撕边缘），b/a 留空。
				chunk.custom.append(Color(float(sample["edge"]), float(sample["weight"]), 0.0, 1.0))
			# ⚠️ Godot 的正面是**顺时针**（与 OpenGL 相反）。四角按
			# (x-,z-) (x+,z-) (x+,z+) (x-,z+) 排，俯视下 0→1→2 才是顺时针；
			# 写成 0→2→1 会让整片沙面背对相机，被 cull_back 全部剔掉。
			chunk.indices.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))

	# 区块边界的顶点要合并（同一 chunk 内的重复顶点），否则法线/自定义数据会有缝。
	var merged_vertices := 0
	var merged_indices := 0
	var chunk_rows: Array = []
	var keys := chunks.keys()
	keys.sort_custom(func(a, b): return a.x < b.x if a.x == b.x else a.y < b.y)
	# 落盘前核对：用**同一个物理空间**复查最终顶点（weld 之后）。
	# ⚠️ 必须和兜底抬升用**同一条窄射线**（+0.6 / -0.8）才说明问题：
	# 宽射线（+3.0）会打到头顶的架空平台 / 骑楼顶面，把「头顶有东西」误判成「沙被埋」——
	# 玩家并不从正上方看，那种点渲染上没问题。
	# 窄射线下仍有被埋，才是真的没抬干净（weld 选了没抬的那个 / 兜底打空）。
	var verify_buried := 0
	var verify_worst := 0.0
	var verify_miss := 0
	var verify_samples: Array = []
	for key in keys:
		var chunk: Chunk = chunks[key]
		var welded := _weld(chunk.vertices, chunk.custom)
		var vertices: PackedVector3Array = welded["vertices"]
		var custom: PackedColorArray = welded["custom"]
		var remap: PackedInt32Array = welded["remap"]
		var indices := PackedInt32Array()
		for i in chunk.indices:
			indices.append(remap[i])
		# 法线：按实际几何算，沙面才会有起伏的明暗。
		var normals := _normals(vertices, indices)
		for vertex in vertices:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				vertex + Vector3(0.0, LIFT_REACH_UP, 0.0), vertex + Vector3(0.0, -LIFT_REACH_DOWN, 0.0), 1))
			if hit.is_empty():
				verify_miss += 1
				continue
			var gap := vertex.y - (hit["position"] as Vector3).y
			if gap < 0.0:
				verify_buried += 1
				verify_worst = minf(verify_worst, gap)
				if verify_samples.size() < 8:
					verify_samples.append([vertex, (hit["position"] as Vector3).y, gap])
		var box := AABB(vertices[0], Vector3.ZERO)
		for vertex in vertices:
			box = box.expand(vertex)
		merged_vertices += vertices.size()
		merged_indices += indices.size()
		chunk_rows.append({"key": [key.x, key.y], "vertices": vertices, "normals": normals,
			"custom": custom, "indices": indices,
			"aabb": [box.position.x, box.position.y, box.position.z, box.end.x, box.end.y, box.end.z]})

	# ---- 6) 落盘 ----
	# 边缘遮罩：1 m 分辨率的距离场，着色器按世界坐标采样。
	# ⚠️ 沙斑形状必须走**贴图**而不是顶点属性：1 m 的距离场经 2 m 顶点插值，
	# 等值线必然沿网格走，出来就是大段直线和直角（tools/_probe_sand_edge.gd 实测）。
	# 贴图采样与网格无关，轮廓完全由噪声 + 距离场决定。
	var mask := FileAccess.open(OUT_MASK, FileAccess.WRITE)
	if mask == null:
		push_error("无法写入 %s" % OUT_MASK)
		quit(1)
		return
	# 头：MAGIC、版本、边长（格数）、CELL（米）。之后是 n*n 个 float32 距离值。
	mask.store_buffer(PackedInt32Array([MAGIC, 1, n]).to_byte_array())
	var mask_body := PackedFloat32Array()
	mask_body.resize(n * n)
	for index in n * n:
		# 存「到非平坦区的距离」，不存归一化后的 edge：归一化会绑死 EDGE_FADE，
		# 着色器改了阈值就要重烘。距离是客观量，阈值留给着色器。
		mask_body[index] = distance[index] if not is_inf(distance[index]) else 999.0
	mask.store_buffer(mask_body.to_byte_array())
	mask.close()

	var file := FileAccess.open(OUT_BIN, FileAccess.WRITE)
	if file == null:
		push_error("无法写入 %s" % OUT_BIN)
		quit(1)
		return
	var header := PackedInt32Array([MAGIC, 1, chunk_rows.size()])
	file.store_buffer(header.to_byte_array())
	var index_rows: Array = []
	var offset := header.to_byte_array().size()
	for row in chunk_rows:
		var vertices: PackedVector3Array = row["vertices"]
		var normals: PackedVector3Array = row["normals"]
		var custom: PackedColorArray = row["custom"]
		var indices: PackedInt32Array = row["indices"]
		var body := PackedFloat32Array()
		body.resize(vertices.size() * 3 * 2 + custom.size() * 4 + indices.size())
		var cursor := 0
		for v in vertices:
			body[cursor] = v.x
			body[cursor + 1] = v.y
			body[cursor + 2] = v.z
			cursor += 3
		for nrm in normals:
			body[cursor] = nrm.x
			body[cursor + 1] = nrm.y
			body[cursor + 2] = nrm.z
			cursor += 3
		for c in custom:
			body[cursor] = c.r
			body[cursor + 1] = c.g
			body[cursor + 2] = c.b
			body[cursor + 3] = c.a
			cursor += 4
		for k in indices.size():
			body[cursor + k] = float(indices[k])
		var bytes := body.to_byte_array()
		file.store_buffer(bytes)
		index_rows.append({"key": row["key"], "aabb": row["aabb"],
			"vertex_count": vertices.size(), "index_count": indices.size(),
			"offset": offset, "bytes": bytes.size()})
		offset += bytes.size()
	file.close()

	var stats := {
		"version": 2,
		"source_scene": REGION,
		"city_triangles": total_tris,
		"walkable_flat_cells": flat_cells,
		"covered_cells": keep_cells,
		"sand_cells": chunk_rows.size(),
		"grid_cell_m": SAND_CELL,
		"chunk_m": CHUNK,
		"thickness_m": [THICKNESS_MIN, THICKNESS_MAX],
		"edge_sink_m": EDGE_SINK,
		"flat_range_m": FLAT_RANGE,
		"mask_path": OUT_MASK,
		"mask_cells": n,
		"mask_cell_m": CELL,
		"mask_half_m": HALF,
		"vertices": merged_vertices,
		"triangles": merged_indices / 3,
		"area_m2": float(keep_cells) * CELL * CELL,
		"chunks": index_rows,
	}
	var json := FileAccess.open(OUT_JSON, FileAccess.WRITE)
	json.store_string(JSON.stringify(stats, "  "))
	json.close()

	print("[sand] 城市全部三角面=%d" % total_tris)
	print("[sand] 兜底抬升：打空=%d  抬高=%d  最大抬高量=%.3f m" % [_lift_miss, _lift_raised, _lift_worst])
	print("[sand] 落盘前核对（窄射线 +%.1f m）：打空=%d  沙面低于铺装的顶点=%d  最深=%.3f m"
		% [LIFT_REACH_UP, verify_miss, verify_buried, verify_worst])
	for row: Array in verify_samples:
		var vertex: Vector3 = row[0]
		print("[sand]   被埋顶点=(%.0f, %.3f, %.0f)  铺装=%.3f  差=%.3f"
			% [vertex.x, vertex.y, vertex.z, row[1], row[2]])
	print("[sand] 平坦 1 m 格子=%d  沙斑覆盖格子=%d（%.0f m²）" % [flat_cells, keep_cells, float(keep_cells) * CELL * CELL])
	print("[sand] 沙层块数=%d  顶点=%d  三角面=%d" % [chunk_rows.size(), merged_vertices, merged_indices / 3])
	print("[sand] 沙层三角面 / 城市三角面 = %.2f%%" % (float(merged_indices / 3) / float(maxi(total_tris, 1)) * 100.0))
	print("[sand] 落盘 %s（%d 字节） 与 %s" % [OUT_BIN, offset, OUT_JSON])
	print("[sand] 边缘遮罩 %s（%d×%d 格，%.0f 字节）" % [OUT_MASK, n, n, 12 + n * n * 4])
	quit(0)


## 沙层顶点采样：返回该位置的 {"y": 高度, "edge": 边缘系数, "weight": 沙斑密度}。
##
## ⚠️ 三者**全部必须是位置函数**（只依赖 px/pz），不能按 2 m 格平均后再写进顶点：
## 顶点按位置合并（_weld），同一位置在相邻格若算出不同的 edge/weight，
## 合并后只留先到的那个，覆盖值就在格边界跳变 —— 沙斑边缘变成 2 m 方格硬边。
##
## 高度：取该点周围 1 m 邻域里「有沙」的最高采样 + 沙厚。取最高值而不是中心值：
## 平坦判据允许 0.06 m 的高差，中心值会让沙层局部沉到铺装下面穿模。
## 邻域里没有沙时 y 返回 NaN，由调用方退回本格自己的高度（顶点不能是 NaN）。
## edge / weight：对 1 m 采样场做双线性插值，同一位置怎么算都一样。
func _corner_sample(height: PackedFloat32Array, density: PackedFloat32Array,
		distance: PackedFloat32Array, flat: PackedByteArray, n: int, px: float, pz: float) -> Dictionary:
	# 只认平坦格：非平坦格（台阶、墙根、坡道）的地面高度不可比，
	# 把它们算进来会让沙面在台阶脚边突然抬高。
	var top := _flat_top(height, flat, n, px, pz, 2)
	if top == -INF:
		# 角点自己的 2×2 邻域里没有平坦格（本格的沙只占对角那一格）。
		# ⚠️ 兜底也必须是**位置函数**：早先退回「本格自己的最高地面」，
		# 相邻格共用角点时算出不同高度 → weld 键不同合并不上 → 网格裂缝。
		# 放宽到 4×4 邻域（4 m）仍然只依赖 px/pz，同一位置怎么算都一样。
		top = _flat_top(height, flat, n, px, pz, 4)

	var edge := clampf((_sample_bilinear(distance, n, px, pz) - CELL) / EDGE_FADE, 0.0, 1.0)
	var weight := clampf(_sample_bilinear(density, n, px, pz), 0.0, 1.0)
	if top == -INF:
		return {"y": NAN, "edge": edge, "weight": weight}

	var thickness := lerpf(THICKNESS_MIN, THICKNESS_MAX, weight)
	return {"y": top + lerpf(-EDGE_SINK, thickness, smoothstep(0.0, 0.55, edge)),
		"edge": edge, "weight": weight}


## 以 (px,pz) 所在 1 m 格为右下角、向外 `reach` 格的范围里，平坦格的最高地面。
## 没有平坦格时返回 -INF。
func _flat_top(height: PackedFloat32Array, flat: PackedByteArray, n: int,
		px: float, pz: float, reach: int) -> float:
	var top := -INF
	var i1: int = int(floor((px + HALF) / CELL))
	var j1: int = int(floor((pz + HALF) / CELL))
	for dz in range(-reach + 1, 1):
		for dx in range(-reach + 1, 1):
			var i: int = i1 + dx
			var j: int = j1 + dz
			if i < 0 or j < 0 or i >= n or j >= n:
				continue
			var index: int = j * n + i
			if flat[index] == 0 or is_nan(height[index]):
				continue
			top = maxf(top, height[index])
	return top


## 1 m 采样场上的双线性插值（采样格中心在 -HALF + (i + 0.5) * CELL）。
## 落在场外时只按场内权重归一化，不外推。
func _sample_bilinear(field: PackedFloat32Array, n: int, px: float, pz: float) -> float:
	var fx := (px + HALF) / CELL - 0.5
	var fz := (pz + HALF) / CELL - 0.5
	var i0 := int(floor(fx))
	var j0 := int(floor(fz))
	var tx := fx - float(i0)
	var tz := fz - float(j0)
	var sum := 0.0
	var total := 0.0
	for dj in 2:
		for di in 2:
			var i := i0 + di
			var j := j0 + dj
			if i < 0 or j < 0 or i >= n or j >= n:
				continue
			var w := (tx if di == 1 else 1.0 - tx) * (tz if dj == 1 else 1.0 - tz)
			sum += field[j * n + i] * w
			total += w
	return sum / total if total > 0.0 else 0.0


## 合并位置相同的顶点（区块内相邻格子共用角点），返回顶点、自定义数据与重映射表。
func _weld(vertices: PackedVector3Array, custom: PackedColorArray) -> Dictionary:
	var lookup := {}
	var out_vertices := PackedVector3Array()
	var out_custom := PackedColorArray()
	var remap := PackedInt32Array()
	remap.resize(vertices.size())
	for i in vertices.size():
		var v := vertices[i]
		var key := Vector3i(roundi(v.x * 1000.0), roundi(v.y * 1000.0), roundi(v.z * 1000.0))
		if lookup.has(key):
			remap[i] = int(lookup[key])
			continue
		var index := out_vertices.size()
		lookup[key] = index
		out_vertices.append(v)
		out_custom.append(custom[i])
		remap[i] = index
	return {"vertices": out_vertices, "custom": out_custom, "remap": remap}


func _normals(vertices: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		var face := (b - a).cross(c - a)
		for k in 3:
			normals[indices[i + k]] += face
	for i in normals.size():
		var v := normals[i]
		if v.length_squared() <= 1e-12:
			normals[i] = Vector3.UP
			continue
		v = v.normalized()
		# 沙面永远朝上：绕序与 cross 的朝向约定不一致时在这里兜住，
		# 否则法线朝下会让整片沙面在 uw_emission 里拿不到焦散、也照不到灯。
		normals[i] = v if v.y >= 0.0 else -v
	return normals


## 点 (px,pz) 在三角形 XZ 投影内则返回该点平面高度，否则返回 NaN。
## ⚠️ 哨兵必须用 NaN，不能用负数：真实海床高度本身就是负的（-17 m 左右）。
func _plane_y(a: Vector3, b: Vector3, c: Vector3, px: float, pz: float) -> float:
	var d := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
	if absf(d) < 1e-9:
		return NAN
	var u := ((b.z - c.z) * (px - c.x) + (c.x - b.x) * (pz - c.z)) / d
	var v := ((c.z - a.z) * (px - c.x) + (a.x - c.x) * (pz - c.z)) / d
	var w := 1.0 - u - v
	if u < 0.0 or v < 0.0 or w < 0.0:
		return NAN
	return u * a.y + v * b.y + w * c.y
