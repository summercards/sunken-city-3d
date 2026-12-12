extends SceneTree
## 沙地苔藓**埋没诊断**：量每株苔藓的抬升量够不够露出沙面。
##
## ⚠️ 起因：实拍里大片沙斑上没有苔藓，只有沙斑边缘的铺装上有几块。
## 怀疑：苔藓贴在**株位地面**（铺装）上，而沙层浮在铺装之上 0.08–0.29 m，
## 着色器的防 z-fight 抬升量是按视距算的（近处 0.03 m、远处 0.25 m），
## 近处的苔藓抬 0.03 m 就会被沙埋掉。
##
## ⚠️ **留档，不删**。定量结论（沙层高出铺装 0.08–0.29 m / 中位 0.090 m，
## 4 丛 360 株里 357 株近处被埋）已写进 `docs/development/2026-12-11_kelp_and_moss.md`，
## 并被账本 `code_paths` 与 `seaweed_patch.gd` 注释引用 —— 删掉文件会让
## `check_feature_contracts.py` 报 `missing implementation`。
## 改苔藓落根方式或沙层烘焙后要重跑它复核。

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const Weed := preload("res://src/diving/seaweed_patch.gd")

const SITES := [
	Vector3(-8, -22.30, -64),   # MossSandNorthPlaza
	Vector3(-40, -22.30, -72),  # MossSandNorthWest
	Vector3(20, -22.53, -12),   # MossSandBaseFooting
	Vector3(56, -17.69, -84),   # MossSandNorthEastGate
]


func _init() -> void:
	call_deferred("run")


func _wait_frames(count: int) -> void:
	for i in count:
		await process_frame
	for i in 6:
		await physics_frame


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	await _wait_frames(8)
	var layout := scene.get_node_or_null("SeaweedLayout")
	if layout == null:
		quit(1)
		return
	# 沙层网格顶点（世界 XZ → y）。
	var grid := {}
	var cell := 2.0
	for child in scene.get_node("SeabedSand").get_children():
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v in verts:
			var p := mi.global_transform * v
			grid[Vector2i(roundi(p.x / cell), roundi(p.z / cell))] = p.y

	var index := 0
	for site in SITES:
		index += 1
		var patch: Node3D = Weed.new()
		patch.name = "_Diag%d" % index
		patch.position = site
		patch.set("kind", 2)
		patch.set("radius", 7.0)
		patch.set("count", 90)
		patch.set("seed_value", 8200 + index)
		patch.set("min_spacing", 0.55)
		patch.set("height_min", 0.5)
		patch.set("height_max", 1.4)
		patch.set("width_ratio", 1.0)
		patch.set("forms", PackedInt32Array([0, 1, 2, 3]))
		patch.set("sand_only", true)
		patch.set("sand_min_depth", 2.0)
		layout.add_child(patch)
	await _wait_frames(30)

	index = 0
	for site in SITES:
		index += 1
		var patch: Node3D = layout.get_node("_Diag%d" % index)
		var stats: Dictionary = patch.statistics()
		var positions: PackedVector3Array = stats["plant_positions"]
		var buried_near := 0
		var buried_far := 0
		var gaps: Array[float] = []
		for p in positions:
			var cx := floorf(p.x / cell) * cell
			var cz := floorf(p.z / cell) * cell
			var k0 := Vector2i(roundi(cx / cell), roundi(cz / cell))
			var k1 := Vector2i(roundi((cx + cell) / cell), roundi(cz / cell))
			var k2 := Vector2i(roundi((cx + cell) / cell), roundi((cz + cell) / cell))
			var k3 := Vector2i(roundi(cx / cell), roundi((cz + cell) / cell))
			if not (grid.has(k0) and grid.has(k1) and grid.has(k2) and grid.has(k3)):
				continue
			var u := (p.x - cx) / cell
			var v := (p.z - cz) / cell
			var sand_y: float
			if u >= v:
				sand_y = grid[k0] + (grid[k1] - grid[k0]) * u + (grid[k2] - grid[k1]) * v
			else:
				sand_y = grid[k0] + (grid[k2] - grid[k3]) * u + (grid[k3] - grid[k0]) * v
			var gap := sand_y - p.y
			gaps.append(gap)
			# 近处抬 0.03 m、远处抬 0.25 m（着色器 lift = mix(0.03, 0.25, smoothstep(8, 180, view_z))）。
			if gap > 0.03:
				buried_near += 1
			if gap > 0.29:
				buried_far += 1
		gaps.sort()
		var mid := gaps[gaps.size() / 2] if not gaps.is_empty() else NAN
		print("[diag] _Diag%d placed=%d  沙面高出株位地面 中位 %.3f m（最小 %.3f / 最大 %.3f）"
			% [index, positions.size(), mid, gaps[0] if not gaps.is_empty() else NAN,
			gaps[gaps.size() - 1] if not gaps.is_empty() else NAN])
		print("[diag]        近处（抬 0.03 m）会被沙埋的 %d / %d；远处（抬 0.29 m）仍被埋的 %d / %d"
			% [buried_near, positions.size(), buried_far, positions.size()])
	quit(0)
