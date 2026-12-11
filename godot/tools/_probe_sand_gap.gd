extends SceneTree
## 临时：量沙面相对铺装的高差，确认「直边」是不是铺装顶穿沙面（深度测试切出来的）。
## 口径：沿沙斑从内部走向墙根，每 0.25 m 打一条向下的物理射线拿铺装高度，
## 与沙层网格在同一点的高度比。
const PATH := "res://scenes/underwater/sunroom_region.tscn"
const OUT := "res://outputs/_probe_sand"


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 6:
		await physics_frame

	var sand: Node3D = scene.get_node("SeabedSand")
	var space := scene.get_world_3d().direct_space_state

	# 沙层顶点高度：建一张世界 XZ → 高度的表（沙层是规则 2 m 网格）。
	var grid := {}
	for child in sand.get_children():
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var arrays := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in verts:
			var p := mi.global_transform * v
			grid[Vector2i(roundi(p.x), roundi(p.z))] = p.y
	print("[gap] 沙层顶点=%d" % grid.size())

	# ⚠️ 只测沙斑**内部**（到墙根距离 ≥ 3 m），且射线起点贴近沙面：
	# 从沙面上方 2 m 往下打会先撞上露台/楼板，把「打到的东西」误当成铺装；
	# 边界上（z = ±120）的顶点高度是兜底值，也不该算进来。
	var mask_bytes := FileAccess.get_file_as_bytes("res://assets/baked/seabed_sand_mask.bin")
	var mask_header := mask_bytes.slice(0, 12).to_int32_array()
	var mask_cells: int = mask_header[2]
	var mask := mask_bytes.slice(12).to_float32_array()
	print("[gap] 遮罩 %d×%d" % [mask_cells, mask_cells])

	var above := 0
	var below := 0
	var below_worst := 0.0
	var samples := 0
	var rows: Array = []
	var skipped := 0
	for key: Vector2i in grid:
		var sand_y: float = grid[key]
		# 距离场查表：格中心在 -120 + (i + 0.5) * 1.0。
		var mi_x := clampi(int(floor(float(key.x) + 120.0)), 0, mask_cells - 1)
		var mi_z := clampi(int(floor(float(key.y) + 120.0)), 0, mask_cells - 1)
		if mask[mi_z * mask_cells + mi_x] < 3.0:
			skipped += 1
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(float(key.x), sand_y + 0.5, float(key.y)), Vector3(float(key.x), sand_y - 0.5, float(key.y)), 1))
		if hit.is_empty():
			continue
		var pave_y: float = (hit["position"] as Vector3).y
		var gap := sand_y - pave_y
		samples += 1
		if gap >= 0.0:
			above += 1
		else:
			below += 1
			below_worst = minf(below_worst, gap)
			if rows.size() < 10:
				rows.append([key, sand_y, pave_y, gap])
	print("[gap] 沙斑内部采样=%d（跳过边界 %d）  沙面高于铺装=%d  低于铺装=%d  最深穿模=%.3f m"
		% [samples, skipped, above, below, below_worst])
	for row: Array in rows:
		var key: Vector2i = row[0]
		print("[gap]   穿模点 xz=(%d,%d)  沙面 y=%.3f  铺装 y=%.3f  差=%.3f"
			% [key.x, key.y, float(row[1]), float(row[2]), float(row[3])])
	quit(0)
