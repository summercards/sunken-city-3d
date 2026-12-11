extends SceneTree
## 临时：直接量距离场与密度场在 1 m 采样格上的分布，确认边缘带实际宽度。
## ⚠️ 之前的结论都是间接推断（从烘焙产物的顶点 cover 反推），这次直接看源场。
const REGION := "res://scenes/underwater/sunroom_region.tscn"

const HALF := 120.0
const CELL := 1.0
const BAND_LOW := -24.0
const BAND_HIGH := -14.0
const FLAT_RANGE := 0.06
const FLAT_MIN_PRESENT := 5
const EDGE_FADE := 5.0


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var scene: Node3D = (load(REGION) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	var surfaces: Array = scene.get("_surfaces")

	var n := int(HALF * 2.0 / CELL)
	var height := PackedFloat32Array()
	height.resize(n * n)
	height.fill(NAN)
	for record in surfaces:
		var node: Node3D = record.node
		var mesh: Mesh = record.get("mesh", node.mesh if node is MeshInstance3D else null)
		var pose: Transform3D = record.get("pose", node.global_transform)
		if mesh == null:
			continue
		var faces := mesh.get_faces()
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

	# 精确的 BFS 距离变换（8 邻域），不依赖 chamfer 遍数。
	var distance := PackedFloat32Array()
	distance.resize(n * n)
	distance.fill(INF)
	var queue: Array[Vector2i] = []
	for j in n:
		for i in n:
			if flat[j * n + i] == 0:
				distance[j * n + i] = 0.0
				queue.append(Vector2i(i, j))
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		var base := distance[cell.y * n + cell.x]
		for dj in range(-1, 2):
			for di in range(-1, 2):
				if di == 0 and dj == 0:
					continue
				var x := cell.x + di
				var z := cell.y + dj
				if x < 0 or z < 0 or x >= n or z >= n:
					continue
				var step := 1.4142 if (di != 0 and dj != 0) else 1.0
				var index := z * n + x
				if base + step < distance[index]:
					distance[index] = base + step
					queue.append(Vector2i(x, z))

	# 距离分布（只看平坦格）。
	var bins := [0, 0, 0, 0, 0, 0, 0, 0]
	for index in n * n:
		if flat[index] == 0:
			continue
		var d := distance[index]
		if is_inf(d):
			bins[7] += 1
		else:
			bins[clampi(int(d), 0, 6)] += 1
	print("[fld] 平坦格=%d" % flat_cells)
	print("[fld] 距离分布（平坦格，米）[0,1,2,3,4,5,6,inf] = ", bins)
	# 密度（= edge）分布。
	var edge_bins := [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	for index in n * n:
		if flat[index] == 0:
			continue
		var e := clampf((distance[index] - CELL) / EDGE_FADE, 0.0, 1.0)
		edge_bins[clampi(int(e * 10.0), 0, 9)] += 1
	print("[fld] edge 分布（平坦格，分 10 档）= ", edge_bins)
	var full := 0
	var band := 0
	for index in n * n:
		if flat[index] == 0:
			continue
		var e := clampf((distance[index] - CELL) / EDGE_FADE, 0.0, 1.0)
		if e >= 0.98:
			full += 1
		elif e > 0.02:
			band += 1
	print("[fld] 内部(edge>=0.98)=%d  边缘带=%d  内部占比=%.0f%%" % [full, band, float(full) / float(maxi(full + band, 1)) * 100.0])
	quit(0)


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
