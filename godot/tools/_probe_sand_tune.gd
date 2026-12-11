extends SceneTree
## 沙色逐通道增益的**实测扫描**：同一机位渲多组 tint_gain，量出屏色，
## 找出「红 > 绿 > 蓝」的浅米色对应的增益。
## ⚠️ 不能靠算：出屏色 = ACES(环境光 × 反照率 × tint_gain)，青色环境光把红压到绿的 0.77 倍，
## 解析反推会漏掉 tonemap 的肩部。必须真渲染扫描。
## 用法：Godot --path godot --resolution 1600x900 --script res://tools/_probe_sand_tune.gd
const PATH := "res://scenes/underwater/sunroom_region.tscn"
const OUT := "res://outputs/_probe_sand"
## 目标出屏色（sRGB）：浅米色。红 > 绿 > 蓝，蓝最低。
const TARGET := Vector3(0.74, 0.66, 0.50)

var checks := 0
var failures := 0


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
	var material: ShaderMaterial = null
	for child in sand.get_children():
		var mi := child as MeshInstance3D
		if mi != null and mi.material_override is ShaderMaterial:
			material = mi.material_override
			break
	if material == null:
		printerr("[tune] 找不到沙层材质")
		quit(1)
		return

	# ⚠️ 选点规则必须和验收探针（tools/_probe_sand.gd）**逐条一致**：
	# 选到的点不同 → 机位不同 → 量出的色完全不同，定值就没有意义。
	# 判据：三顶点密度 ≥ 0.9 → 面积 ≥ 1.2 → 水平 → 四周 3 m 内有沙 → 上方 1.4 m 无遮挡
	#       → 侧前方（+z 4.2 m）视线通畅。
	var camera: Camera3D = scene.get_node("Camera")
	var space := scene.get_world_3d().direct_space_state
	var grid := {}
	var candidates: Array = []
	for child in sand.get_children():
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var arrays := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for i in range(0, idx.size(), 3):
			if uvs[idx[i]].y < 0.9 or uvs[idx[i + 1]].y < 0.9 or uvs[idx[i + 2]].y < 0.9:
				continue
			var a := mi.global_transform * verts[idx[i]]
			var b := mi.global_transform * verts[idx[i + 1]]
			var c := mi.global_transform * verts[idx[i + 2]]
			var normal := (b - a).cross(c - a)
			var area := normal.length() * 0.5
			if area < 1.2:
				continue
			normal = normal / (area * 2.0)
			if absf(normal.y) < 0.98:
				continue
			var centroid := (a + b + c) / 3.0
			candidates.append(centroid)
			grid[Vector2i(int(floor(centroid.x / 1.5)), int(floor(centroid.z / 1.5)))] = true

	var target := Vector3.ZERO
	var found := false
	for centroid: Vector3 in candidates:
		var wide := true
		for offset: Vector3 in [Vector3(3.0, 0.0, 0.0), Vector3(-3.0, 0.0, 0.0), Vector3(0.0, 0.0, 3.0), Vector3(0.0, 0.0, -3.0)]:
			var want := centroid + offset
			if not grid.has(Vector2i(int(floor(want.x / 1.5)), int(floor(want.z / 1.5)))):
				wide = false
				break
		if not wide:
			continue
		var up_ray := PhysicsRayQueryParameters3D.create(centroid + Vector3(0.0, 0.1, 0.0), centroid + Vector3(0.0, 1.4, 0.0), 1)
		if not space.intersect_ray(up_ray).is_empty():
			continue
		var side_eye := centroid + Vector3(0.0, 1.5, 4.2)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(side_eye, centroid + Vector3(0.0, 0.05, 0.0), 1)).is_empty():
			continue
		target = centroid
		found = true
		break
	if not found:
		printerr("[tune] 找不到沙斑内部")
		quit(1)
		return
	print("[tune] 选点 %s" % str(target))

	# 冻住环境动画，量测才可比。
	scene.set_process(false)
	var atmosphere: Node = scene.get_node("Atmosphere")
	atmosphere.set("autonomous", false)
	atmosphere.call("sample", 0.001)
	scene.call("sample_underwater_optical_time", 0.001)

	# ⚠️ 机位与量测区域必须和验收探针（tools/_probe_sand.gd 的 close）**完全一致**：
	# 4.2 m 斜视定出的增益在 1.5 m 近景下红通道会高 0.12（实测 0.734 → 0.855），
	# 沙面直接读成赤陶。机位不同，定值就没有意义。
	camera.global_position = target + Vector3(0.0, 0.75, 1.5)
	camera.look_at(target)
	camera.make_current()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var probe_rect := Rect2(0.15, 0.50, 0.70, 0.40)

	# 第一轮结论：gain=(1,1,1) 出屏 (0.342,0.503,0.405)，红只有绿的 0.68 倍 —— 青色环境光压红。
	# 第二轮：红/绿比在 1.2 左右饱和（ACES 肩部），继续加红增益收益递减。
	var best := Vector3.ZERO
	var best_error := INF
	var rows: Array = []
	for gain: Vector3 in [
		Vector3(1.0, 1.0, 1.0),
		Vector3(2.0, 1.6, 1.5),
		Vector3(2.6, 1.7, 1.6),
		Vector3(3.2, 1.8, 1.7),
		Vector3(3.8, 1.8, 1.7),
		Vector3(4.4, 1.9, 1.8),
		Vector3(3.2, 1.5, 1.5),
		Vector3(3.8, 1.5, 1.5),
	]:
		material.set_shader_parameter("tint_gain", gain)
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var mean := _mean(image, probe_rect)
		var out := Vector3(mean.r, mean.g, mean.b)
		var error := (out - TARGET).length()
		var clipped := _clipped(image, probe_rect)
		rows.append([gain, out, error])
		print("[tune] tint_gain=(%.2f, %.2f, %.2f)  出屏=(%.3f, %.3f, %.3f)  红/绿=%.2f  距目标=%.3f  过曝=%.1f%%"
			% [gain.x, gain.y, gain.z, out.x, out.y, out.z, out.x / maxf(out.y, 0.001), error, clipped * 100.0])
		if error < best_error:
			best_error = error
			best = gain
	print("[tune] 最接近目标的增益=(%.2f, %.2f, %.2f)  误差=%.3f" % [best.x, best.y, best.z, best_error])
	print("[tune] 目标=(%.2f, %.2f, %.2f)" % [TARGET.x, TARGET.y, TARGET.z])
	quit(0)


## 过曝比例：任一通道顶到 1.0 的像素占比。增益推太高会烧成一片白，这个数必须接近 0。
func _clipped(image: Image, rect: Rect2) -> float:
	var x0 := int(rect.position.x * image.get_width())
	var x1 := int(rect.end.x * image.get_width())
	var y0 := int(rect.position.y * image.get_height())
	var y1 := int(rect.end.y * image.get_height())
	var hit := 0
	var count := 0
	for y in range(y0, y1, 2):
		for x in range(x0, x1, 2):
			var c := image.get_pixel(x, y)
			if c.r >= 0.995 or c.g >= 0.995 or c.b >= 0.995:
				hit += 1
			count += 1
	return float(hit) / float(maxi(count, 1))


func _mean(image: Image, rect: Rect2) -> Color:
	var x0 := int(rect.position.x * image.get_width())
	var x1 := int(rect.end.x * image.get_width())
	var y0 := int(rect.position.y * image.get_height())
	var y1 := int(rect.end.y * image.get_height())
	var sum := Vector3.ZERO
	var count := 0
	for y in range(y0, y1, 2):
		for x in range(x0, x1, 2):
			var c := image.get_pixel(x, y)
			sum += Vector3(c.r, c.g, c.b)
			count += 1
	return Color(sum.x / count, sum.y / count, sum.z / count, 1.0)
