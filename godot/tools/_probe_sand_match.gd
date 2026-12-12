extends SceneTree
## 沙床与周围铺装的**色差扫描**：同一机位渲多组 tint_gain，量「沙面出屏色」与
## 「紧邻铺装出屏色」，找出与周围环境**匹配**的增益。
##
## ⚠️ 为什么不能沿用 `_probe_sand_tune.gd` 的结论：
##   那支的目标是「浅米色 TARGET (0.74, 0.66, 0.50)」，定出 tint_gain=(3.8, 1.8, 1.7)。
##   红通道推到 3.8 倍 —— 在 111 m 深的青绿水体里，这块沙面比周围铺装亮太多、暖太多，
##   实拍读成「贴上去的一块暖色补丁」（用户 2026-12-11 反馈：「沙床的材质和周围环境不匹配」）。
##   **目标本身错了**：沙面不该追求「在空气里好看的浅米色」，而该与同一水层里的铺装同调。
##
## 判据（不是「好不好看」，是可量化的匹配度）：
##   · 沙面与**紧邻**铺装的**明度差**（亮度比）—— 补丁感的主要来源；
##   · 沙面与紧邻铺装的**色相差**（红/绿比）—— 补丁感的第二来源；
##   · 沙面仍须**略亮于**铺装（它是沙，不是水泥），但不能亮到读成另一种东西。
##
## ⚠️⚠️ 俯视机位栽过四次，这一支的主要价值就是**机位与取样窗的自检**：
##   1. 第一版写死 `target + (0, 20, 16)` → 相机掉进一栋楼里，七组增益读数**完全相同**。
##   2. 第二版改成 12 方向射线求解，但 `maxf(best_reach - 2.0, 12.0)` 在 best_reach = 8.6
##      时给出 12 m —— 比可达距离还远 3.4 m，机位落在墙后，读数依旧全组相同。
##   3. 第三版去掉下限、改成选点要求「可达 ≥ 22 m」→ 选点可达 60 m（方向沿街道，射线没撞墙），
##      机位退到 58 m 落进建筑峡谷，沙斑只剩几个像素，读数还是全组相同。
##   4. 第四版把距离定死 12 m、按 target 的**屏幕投影**开取样窗 —— 机位站在墙外侧、
##      沙地铺满画面下半，投影窗却罩在墙上。差值自检勉强过线（0.0527）但读数不可信。
##   结论：**相机朝向不能决定取样窗**。取样窗必须由「开 / 关沙层两次实拍的差值图」决定 ——
##   有沙的像素差值大、没沙的像素差值为 0，墙挡住的地方两者都看不到沙。参照铺装取
##   「紧邻沙斑外圈且自身无沙」的像素，保证与沙面在同一距离上（水雾按视距衰减）。
##
## 用法：Godot --path godot --resolution 1600x900 --script res://tools/_probe_sand_match.gd
const PATH := "res://scenes/underwater/sunroom_region.tscn"
const OUT := "res://outputs/_probe_sand_match"

## 俯视机位离 target 的距离（米）。**定死**，不是「能退多远退多远」。
## 玩家第三人称机位约 8–14 m，取 12 m。
const FAR_DISTANCE := 12.0
## 机位沿视线方向至少要能退到 FAR_DISTANCE + FAR_CLEARANCE，否则这个点不适合做俯视机位。
const FAR_CLEARANCE := 2.0
## 俯视候选方向（仰角约 48°，与玩家的第三人称机位同量级）+ 近竖直方向。
const FAR_DIRS: Array[Vector3] = [
	Vector3(0.0, 0.74, 0.67), Vector3(0.0, 0.74, -0.67),
	Vector3(0.67, 0.74, 0.0), Vector3(-0.67, 0.74, 0.0),
	Vector3(0.48, 0.74, 0.48), Vector3(-0.48, 0.74, 0.48),
	Vector3(0.48, 0.74, -0.48), Vector3(-0.48, 0.74, -0.48),
	Vector3(0.0, 0.92, 0.39), Vector3(0.0, 0.92, -0.39),
	Vector3(0.39, 0.92, 0.0), Vector3(-0.39, 0.92, 0.0),
]
## 选点时最多实拍验证多少个候选点。
const MAX_VERIFY := 6
## 沙面至少要占画面这么大比例，否则这个机位不适合量测（沙斑只是远处一小块时，
## 参照铺装与沙面不在同一距离上，量出来的比值没有意义）。
const SAND_FRACTION_MIN := 0.03
## 分类用的分块边长（像素）。
const BLOCK := 8
## 块中心「有沙」的判据：开 / 关沙层两次实拍的差（r+g+b 绝对差之和）。
const SAND_BLOCK_MIN := 0.04
## 参照铺装取「离沙斑几块之外」的外圈 —— 紧邻的那一圈有 discard 毛边（沙与铺装混合）。
const RING_GAP := 2
## 参照铺装外圈取多宽（块）。
const RING_WIDTH := 4

## 扫描的增益。
const GAINS: Array[Vector3] = [
	Vector3(3.8, 1.8, 1.7),   # 上一轮标定（浅米色目标）—— 已知读成补丁
	Vector3(2.4, 1.6, 1.5),
	Vector3(2.0, 1.7, 1.5),
	Vector3(1.8, 1.4, 1.3),
	Vector3(1.6, 1.5, 1.3),
	Vector3(1.4, 1.2, 1.15),
	Vector3(1.2, 1.15, 1.0),
	Vector3(1.1, 1.05, 1.0),
	Vector3(1.0, 1.0, 1.0),
]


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
		printerr("[sm] 找不到沙层材质")
		quit(1)
		return

	# —— 冻住环境动画，量测才可比 ——
	scene.set_process(false)
	var atmosphere: Node = scene.get_node("Atmosphere")
	atmosphere.set("autonomous", false)
	atmosphere.call("sample", 0.001)
	scene.call("sample_underwater_optical_time", 0.001)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))

	var camera: Camera3D = scene.get_node("Camera")
	camera.make_current()
	var space := scene.get_world_3d().direct_space_state

	# —— 候选点：三顶点密度 ≥ 0.9 → 面积 ≥ 1.2 → 水平（与 _probe_sand_tune.gd 逐条一致）——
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
	print("[sm] 沙斑内部候选 %d 个" % candidates.size())

	# —— 选点：物理筛一遍，再**实拍**找「沙面占画面比例最大」的机位 ——
	# ⚠️ 物理筛选全过也**不等于**机位可用（第三 / 第四跑都是物理全过但读数不可信）。
	#   最后一道关必须是实拍：开 / 关沙层各渲一帧，按差值图分类沙面像素。
	var target := Vector3.ZERO
	var far_dir := Vector3(0.0, 0.74, 0.67).normalized()
	var found := false
	var verified := 0
	var best_fraction := 0.0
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
		# 近景机位视线（与 _probe_sand_tune.gd 的 close 一致）。
		var side_eye := centroid + Vector3(0.0, 1.5, 4.2)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(side_eye, centroid + Vector3(0.0, 0.05, 0.0), 1)).is_empty():
			continue
		# 俯视机位：固定 FAR_DISTANCE，把 12 个方向里视线通畅的全试一遍。
		var origin := centroid + Vector3(0.0, 0.3, 0.0)
		var clear_dirs: Array[Vector3] = []
		for candidate: Vector3 in FAR_DIRS:
			var dir := candidate.normalized()
			var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * (FAR_DISTANCE + FAR_CLEARANCE), 1)
			query.collide_with_bodies = true
			query.collide_with_areas = false
			if space.intersect_ray(query).is_empty():
				clear_dirs.append(dir)
		if clear_dirs.is_empty():
			continue
		verified += 1
		if verified > MAX_VERIFY:
			break
		for dir in clear_dirs:
			camera.global_position = origin + dir * FAR_DISTANCE
			camera.look_at(centroid)
			var pair := await _shoot_pair(sand)
			var classes := _classify(pair[0], pair[1])
			var fraction := float(classes["sand_count"]) / float(classes["block_count"])
			if fraction <= best_fraction:
				continue
			best_fraction = fraction
			target = centroid
			far_dir = dir
			found = fraction >= SAND_FRACTION_MIN
		print("[sm]   候选 %s 可用方向 %d 个  当前最好沙面占比 %.3f %s" % [
			str(centroid.snapped(Vector3(0.01, 0.01, 0.01))), clear_dirs.size(), best_fraction,
			"✅" if found else "（占比不够）"])
		if found:
			break
	if not found:
		printerr("[sm] ❌ 找不到沙面占比 ≥ %.0f%% 的俯视机位（实拍验证 %d 个候选点）"
			% [SAND_FRACTION_MIN * 100.0, mini(verified, MAX_VERIFY)])
		quit(1)
		return
	print("[sm] 选点 %s  俯视方向 %s  俯视距离 %.1f m（定死）  沙面占比 %.1f%%" % [
		str(target), str(far_dir.snapped(Vector3(0.01, 0.01, 0.01))), FAR_DISTANCE, best_fraction * 100.0])

	# —— 第一步：近景机位（与 _probe_sand_tune.gd 的 close 完全一致）——
	# ⚠️ 机位不同，定值没有意义：4.2 m 斜视定出的增益拿到 1.5 m 近景下红通道会高 0.12。
	camera.global_position = target + Vector3(0.0, 0.75, 1.5)
	camera.look_at(target)
	var frame := Vector2(root.get_texture().get_size())
	var sand_rect := Rect2(frame * Vector2(0.15, 0.50), frame * Vector2(0.70, 0.40))
	var paving_rect := Rect2(frame * Vector2(0.10, 0.06), frame * Vector2(0.80, 0.14))

	# ⚠️ 铺装色必须**关沙层量**，不能拿沙层开着时的画面上方当铺装 ——
	#   沙斑边缘的 discard 毛边会渗进取样窗。
	var near_pair := await _shoot_pair(sand)
	var paving_mean := _mean(near_pair[1], paving_rect)
	print("[sm] 近景 铺装出屏=(%.3f, %.3f, %.3f)  红/绿=%.2f  亮度=%.3f"
		% [paving_mean.r, paving_mean.g, paving_mean.b, paving_mean.r / maxf(paving_mean.g, 0.001), _luma(paving_mean)])
	# 关沙层时「沙面取样窗」里应当是铺装本身 —— 这就是沙面要匹配的目标。
	var under_mean := _mean(near_pair[1], sand_rect)
	print("[sm] 近景 沙面窗（关沙层=铺装）=(%.3f, %.3f, %.3f)  红/绿=%.2f  亮度=%.3f"
		% [under_mean.r, under_mean.g, under_mean.b, under_mean.r / maxf(under_mean.g, 0.001), _luma(under_mean)])
	# ⚠️ 近景机位下沙面窗里有没有沙，同样用差值图验一次。
	var near_classes := _classify(near_pair[0], near_pair[1])
	var near_fraction := float(near_classes["sand_count"]) / float(near_classes["block_count"])
	print("[sm] 近景 沙面占画面 %.1f%%" % (near_fraction * 100.0))

	var best := Vector3.ZERO
	var best_error := INF
	for gain: Vector3 in GAINS:
		material.set_shader_parameter("tint_gain", gain)
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var mean := _mean(image, sand_rect)
		var clipped := _clipped(image, sand_rect)
		var luma := _luma(mean)
		# 明度比（沙面 / 铺装）：1.0 = 完全一样亮；补丁感来自这个比值太大。
		var ratio := luma / maxf(_luma(under_mean), 0.001)
		# 色相差：红/绿比的差值（绝对值）。
		var hue_gap := absf(mean.r / maxf(mean.g, 0.001) - under_mean.r / maxf(under_mean.g, 0.001))
		# 匹配误差：明度比偏离 1.25（略亮）+ 色相差。
		var error := absf(ratio - 1.25) * 1.0 + hue_gap * 1.2
		print("[sm] 近景 tint_gain=(%.2f, %.2f, %.2f)  沙面=(%.3f, %.3f, %.3f)  红/绿=%.2f  亮度=%.3f  亮/铺装=%.2f  色相差=%.3f  误差=%.3f  过曝=%.1f%%"
			% [gain.x, gain.y, gain.z, mean.r, mean.g, mean.b, mean.r / maxf(mean.g, 0.001), luma, ratio, hue_gap, error, clipped * 100.0])
		if error < best_error and clipped < 0.01:
			best_error = error
			best = gain
		image.save_png("%s/close_%.1f_%.1f_%.1f.png" % [ProjectSettings.globalize_path(OUT), gain.x, gain.y, gain.z])
	print("[sm] 近景最匹配的增益=(%.2f, %.2f, %.2f)  误差=%.3f" % [best.x, best.y, best.z, best_error])

	# —— 第二步：**玩家机位**（第三人称俯视，固定 12 m）下重测同一组增益 ——
	#
	# ⚠️⚠️ 这一步是本探针存在的理由：用户 2026-12-11 的截图是**第三人称俯视**
	# （HUD 显示水深 111 m、视野 74°），沙斑只是画面里的一小块，周围全是青绿的建筑。
	# 近景机位下沙面铺满整个画面，「沙面 vs 铺装」的比值看起来没问题；
	# 而在俯视机位下，**水雾按视距衰减**会把远处铺装压成青绿，沙面因为反照率高出 3–4 倍
	# 反而顶穿水雾读成一块发亮的暖色补丁 —— 补丁感是**距离**放大的，不是近景能测出来的。
	var far_eye := target + Vector3(0.0, 0.3, 0.0) + far_dir * FAR_DISTANCE
	camera.global_position = far_eye
	camera.look_at(target)
	for i in 4:
		await process_frame
	print("[sm] 俯视机位 %s（方向 %s，距离 %.1f m）" % [
		str(far_eye.snapped(Vector3(0.01, 0.01, 0.01))), str(far_dir.snapped(Vector3(0.01, 0.01, 0.01))), FAR_DISTANCE])

	# —— 取样窗由**差值图**决定，不由相机朝向决定 ——
	var far_pair := await _shoot_pair(sand)
	var far_classes := _classify(far_pair[0], far_pair[1])
	var sand_blocks: Array[Vector2i] = far_classes["sand"]
	var ring_blocks: Array[Vector2i] = far_classes["ring"]
	print("[sm] 俯视 沙面块 %d 个（占 %.1f%%）  参照铺装块 %d 个" % [
		sand_blocks.size(), 100.0 * float(sand_blocks.size()) / float(far_classes["block_count"]), ring_blocks.size()])
	if sand_blocks.size() < 20 or ring_blocks.size() < 20:
		printerr("[sm] ❌ 俯视取样块不足（沙面 %d / 铺装 %d）—— 机位不可用。" % [sand_blocks.size(), ring_blocks.size()])
		quit(2)
		return
	var far_under := _mean_blocks(far_pair[1], sand_blocks)
	var far_ring_under := _mean_blocks(far_pair[1], ring_blocks)
	print("[sm] 俯视 沙面位置（关沙层=铺装）=(%.3f, %.3f, %.3f)  红/绿=%.2f  亮度=%.3f"
		% [far_under.r, far_under.g, far_under.b, far_under.r / maxf(far_under.g, 0.001), _luma(far_under)])
	print("[sm] 俯视 参照外圈（关沙层）=(%.3f, %.3f, %.3f)  红/绿=%.2f  亮度=%.3f"
		% [far_ring_under.r, far_ring_under.g, far_ring_under.b,
			far_ring_under.r / maxf(far_ring_under.g, 0.001), _luma(far_ring_under)])
	far_pair[1].save_png("%s/far_off.png" % ProjectSettings.globalize_path(OUT))

	var far_best := Vector3.ZERO
	var far_best_error := INF
	# ⚠️ 机位自检：「各组增益读数必须不同」是取样块里有沙的**唯一**可靠判据。
	var far_seen: Array[Color] = []
	for gain: Vector3 in GAINS:
		material.set_shader_parameter("tint_gain", gain)
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var mean := _mean_blocks(image, sand_blocks)
		var ring := _mean_blocks(image, ring_blocks)
		far_seen.append(mean)
		var luma := _luma(mean)
		var ring_luma := _luma(ring)
		var ratio := luma / maxf(ring_luma, 0.001)
		var hue_gap := absf(mean.r / maxf(mean.g, 0.001) - ring.r / maxf(ring.g, 0.001))
		var error := absf(ratio - 1.15) * 1.0 + hue_gap * 1.2
		print("[sm] 俯视 tint_gain=(%.2f, %.2f, %.2f)  沙面=(%.3f, %.3f, %.3f)  红/绿=%.2f  亮度=%.3f  | 周围铺装=(%.3f, %.3f, %.3f)  红/绿=%.2f  亮度=%.3f  | 亮/周围=%.2f  色相差=%.3f  误差=%.3f"
			% [gain.x, gain.y, gain.z, mean.r, mean.g, mean.b, mean.r / maxf(mean.g, 0.001), luma,
				ring.r, ring.g, ring.b, ring.r / maxf(ring.g, 0.001), ring_luma, ratio, hue_gap, error])
		if error < far_best_error:
			far_best_error = error
			far_best = gain
		image.save_png("%s/far_%.1f_%.1f_%.1f.png" % [ProjectSettings.globalize_path(OUT), gain.x, gain.y, gain.z])
	# —— 自检：全组相同就是取样块里没沙 ——
	var spread := 0.0
	for seen: Color in far_seen:
		spread = maxf(spread, absf(seen.r - far_seen[0].r) + absf(seen.g - far_seen[0].g) + absf(seen.b - far_seen[0].b))
	if spread < 0.02:
		printerr("[sm] ❌ 俯视读数作废：各组增益读数的最大差只有 %.4f —— 沙面取样块里没有沙。" % spread)
		quit(2)
		return
	print("[sm] 俯视机位自检通过：各组读数最大差 %.3f（> 0.02）" % spread)
	print("[sm] 俯视最匹配的增益=(%.2f, %.2f, %.2f)  误差=%.3f" % [far_best.x, far_best.y, far_best.z, far_best_error])
	quit(0)


func _luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


## 同一机位下开 / 关沙层各渲一帧，返回 [有沙, 无沙]。
func _shoot_pair(sand: Node3D) -> Array:
	sand.visible = true
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var with_sand := root.get_texture().get_image()
	sand.visible = false
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var without_sand := root.get_texture().get_image()
	sand.visible = true
	return [with_sand, without_sand]


## 按「开 / 关沙层的差值」把画面分块分类成沙面块与参照铺装块。
##
## ⚠️ 这是本探针的核心：**取样窗不能靠相机投影定**（第四跑就栽在投影窗罩住墙上）。
##   有沙的像素在开 / 关沙层时差值很大，没沙的像素差值为 0，被墙挡住的地方两者都看不到沙。
##   参照铺装取「离沙斑 RING_GAP 块之外、RING_WIDTH 块之内、且自身无沙」的块 ——
##   既避开 discard 毛边，又保证与沙面在同一距离上（水雾按视距衰减）。
func _classify(with_sand: Image, without_sand: Image) -> Dictionary:
	var width := with_sand.get_width()
	var height := with_sand.get_height()
	var bw := int(width / BLOCK)
	var bh := int(height / BLOCK)
	var sand_map := PackedByteArray()
	sand_map.resize(bw * bh)
	var sand: Array[Vector2i] = []
	for by in bh:
		for bx in bw:
			var x := bx * BLOCK + BLOCK / 2
			var y := by * BLOCK + BLOCK / 2
			var ca := with_sand.get_pixel(x, y)
			var cb := without_sand.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) >= SAND_BLOCK_MIN:
				sand_map[by * bw + bx] = 1
				sand.append(Vector2i(bx, by))
	# 参照外圈：离沙面 RING_GAP..RING_GAP+RING_WIDTH 块，且自身无沙。
	var ring: Array[Vector2i] = []
	for by in bh:
		for bx in bw:
			if sand_map[by * bw + bx] == 1:
				continue
			var near := 9999
			for dy in range(-RING_GAP - RING_WIDTH, RING_GAP + RING_WIDTH + 1):
				for dx in range(-RING_GAP - RING_WIDTH, RING_GAP + RING_WIDTH + 1):
					var nx := bx + dx
					var ny := by + dy
					if nx < 0 or ny < 0 or nx >= bw or ny >= bh:
						continue
					if sand_map[ny * bw + nx] == 1:
						near = mini(near, maxi(absi(dx), absi(dy)))
			if near > RING_GAP and near <= RING_GAP + RING_WIDTH:
				ring.append(Vector2i(bx, by))
	return {
		"sand": sand,
		"ring": ring,
		"sand_count": sand.size(),
		"block_count": bw * bh,
	}


func _mean_blocks(image: Image, blocks: Array[Vector2i]) -> Color:
	var sum := Vector3.ZERO
	var count := 0
	for block in blocks:
		var x := block.x * BLOCK + BLOCK / 2
		var y := block.y * BLOCK + BLOCK / 2
		var c := image.get_pixel(x, y)
		sum += Vector3(c.r, c.g, c.b)
		count += 1
	if count == 0:
		return Color(0.0, 0.0, 0.0, 1.0)
	return Color(sum.x / count, sum.y / count, sum.z / count, 1.0)


## ⚠️ rect 是**像素**坐标（frame 换算后的结果），不是比例。
func _clipped(image: Image, rect: Rect2) -> float:
	var hit := 0
	var count := 0
	for y in range(int(rect.position.y), int(rect.end.y), 2):
		for x in range(int(rect.position.x), int(rect.end.x), 2):
			var c := image.get_pixel(x, y)
			if c.r >= 0.995 or c.g >= 0.995 or c.b >= 0.995:
				hit += 1
			count += 1
	return float(hit) / float(maxi(count, 1))


## ⚠️ rect 是**像素**坐标（frame 换算后的结果），不是比例。
func _mean(image: Image, rect: Rect2) -> Color:
	var sum := Vector3.ZERO
	var count := 0
	for y in range(int(rect.position.y), int(rect.end.y), 2):
		for x in range(int(rect.position.x), int(rect.end.x), 2):
			var c := image.get_pixel(x, y)
			sum += Vector3(c.r, c.g, c.b)
			count += 1
	return Color(sum.x / count, sum.y / count, sum.z / count, 1.0)
