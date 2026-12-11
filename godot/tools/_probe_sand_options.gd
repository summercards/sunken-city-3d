extends SceneTree
## 沙层参数选型：不同「平坦判据 / 网格边长」组合下还剩多少覆盖面积与三角面。
## 目的：找出「格内不穿模」与「覆盖面积」之间的可行点。
const PATH := "res://scenes/underwater/sunroom_region.tscn"
const HALF := 120.0
const CELL := 1.0
const BAND_LOW := -24.0
const BAND_HIGH := -14.0


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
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

	# 统计每个格子的「3×3 邻域高差」。
	var span := PackedFloat32Array()
	span.resize(n * n)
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
			span[index] = (high - low) if present >= 5 else NAN

	# 相邻格之间的最大高差（决定 1 m 网格的顶点能否盖住格内最低点）。
	for flat_range: float in [0.35, 0.22, 0.15, 0.10, 0.06]:
		var cells := 0
		for value in span:
			if not is_nan(value) and value <= flat_range:
				cells += 1
		print("[opt] 平坦判据 ≤ %.2f m → 覆盖 %d m²（占 0.35 判据的 %.0f%%）"
			% [flat_range, cells, float(cells) / 57600.0 * 100.0])
		for sand_cell: float in [2.0, 1.0]:
			var step := int(round(sand_cell / CELL))
			var quads := 0
			for cj in range(0, n, step):
				for ci in range(0, n, step):
					var ok := 0
					for dj in step:
						for di in step:
							var index := (cj + dj) * n + (ci + di)
							if index < n * n and not is_nan(span[index]) and span[index] <= flat_range:
								ok += 1
					if ok >= step * step - 1:
						quads += 1
			print("[opt]     沙层网格 %.0f m → %d 格 = %d 三角面（城市的 %.2f%%）"
				% [sand_cell, quads, quads * 2, float(quads * 2) / 2903296.0 * 100.0])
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
