extends SceneTree
## 墙面海草丛的**可见性**验收：证明草真的从立面上被渲染出来，而不是只满足结构断言。
##
## ⚠️ 为什么不能复用 `_probe_seaweed_layout.gd` 的机位：那支找机位的判据是
## 「target 上下左右五条视线都通」，而墙面丛的 target 就在墙上 —— 从墙上往四周看必然被墙挡，
## 于是每丛都落到「全组合被挡，硬拍」，拍到的是墙的正面或屋里的天花板。
## 墙面丛必须**沿株位外法线退后**正对着墙看，才可能真的看到草。
##
## 判据（三层，缺一不可）：
##   1. **像素差**：同一机位拍两张（墙面丛全开 / 全关），统计绿色通道明显变化的像素数。
##      结构和断言全绿时，草可以一张实拍都没有 —— 必须用像素差证明它真被画出来。
##   2. **无穿模**：逐株从株位沿外法线退 0.25 m 做球体查询，有遮挡就是草长进了构件里。
##   3. **生长仰角**：逐株量实例基 Y 轴的仰角，低于 MIN_ELEVATION 的算「偏横」。
##      ⚠️ 这一层查的是**上一轮实拍查出来的真问题**：wall_lean = 0.55 时全部 314 株
##      仰角只有 39°，实拍读成「躺在平台上」，而命中面倾角全部 ≥ 45°（没有一株打在朝上的面上）——
##      结构断言与穿模查询全绿也查不出。改用 0.35 后仰角 62°、偏横 0 株
##      （tools/_probe_wall_growth.gd 的 A/B 实拍）。
##      ⚠️ **贴地苔藓丛（`kind == 2`）豁免这一层**：它本来就该平躺在面上，仰角必然接近 0°。
##      实测 3 丛墙面苔藓 178 / 180 株被判「偏横」—— 读成「躺在墙上」正是它的设计意图，
##      拿立生海草的判据去量它就是把正确的东西判红。苔藓改查**完全贴着面**
##      （生长方向 == 命中面法线，夹角 < 1°）。
##
## 用法：Godot --path godot --resolution 1600x900 --script res://tools/_probe_wall_visible.gd -- --skip-title
## ⚠️ 不能带 --headless：`await RenderingServer.frame_post_draw` 在 headless 下永远等不到。

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const OUT := "res://outputs/_probe_wall_visible"
## 机位沿外法线水平分量退后的距离（米）。
const STAND_BACK := 7.0
## 机位比株位重心高多少（米）。
const LIFT := 1.2
## 像素差判据：至少这么多像素在开关草之间明显变化。
const MIN_DIFF_PIXELS := 400
## 单个像素算「明显变化」的阈值（0–255，任一通道）。
const DIFF_THRESHOLD := 18
## 穿模检查：株位沿外法线退这么远做球体查询（米）。
## 半径 0.20 / 球心 0.25 → 覆盖外侧 [0.05, 0.45]。
## ⚠️ 种植器的 A 球（`wall_clearance = 0.24` / 球心 0.26 → [0.02, 0.50]）**严格包住**这一枪，
## 所以这里红 = 种植器真的漏了，不是探针比种植器严。
## 上一轮（2026-12-10）这里红过 1 株，根因是种植器当时用的相切贴墙球（假阳性 60.2%）
## 把整丛打空、只剩零星株位；那一枪已删（见 seaweed_patch.gd 的 `wall_clearance`）。
const PENETRATION_RADIUS := 0.2
const PENETRATION_STEP := 0.25
## 生长仰角低于它算「偏横」（度）。45° 以上才读成「往上长」。
## ⚠️ 量的是**实例基的 Y 轴**（`plant_up_dirs`），不是命中面法线 —— 见文件头的第 3 层判据。
## ⚠️ 只对**立生海草**（长海带 / 巨藻）生效；贴地苔藓（kind == 2）豁免，见文件头第 3 层。
const MIN_ELEVATION := 45.0
## 贴地苔藓（kind == 2）的判据：生长方向与命中面法线的夹角余弦必须 ≥ 这个值。
## 苔藓不平躺就是错的（法线跟面走），所以这一层比立生海草更严 —— 近似要求两者同向。
const MOSS_FLUSH_DOT := 0.999

var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)
	print("[wv] ", label, " = ", ok)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 20:
		await physics_frame
		await process_frame

	var layout := scene.get_node_or_null("SeaweedLayout")
	check(layout != null, "正式场景里挂了 SeaweedLayout")
	if layout == null:
		print("[wv] %d checks, %d failures" % [checks, failures])
		quit(1)
		return
	var wall_patches: Array = []
	for patch: Node3D in layout.get_children():
		if bool(patch.get("wall_attach")):
			wall_patches.append(patch)
	check(wall_patches.size() > 0, "有墙面丛（%d）" % wall_patches.size())

	var camera: Camera3D = scene.get_node("Camera")
	scene.set_process(false)
	var atmosphere: Node = scene.get_node("Atmosphere")
	atmosphere.set("autonomous", false)
	atmosphere.call("sample", 0.001)
	scene.call("sample_underwater_optical_time", 0.001)
	var space := scene.get_world_3d().direct_space_state
	var sphere := SphereShape3D.new()
	sphere.radius = PENETRATION_RADIUS

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var total_diff := 0
	var total_penetrating := 0
	var total_plants := 0
	var total_flat := 0
	for patch: Node3D in wall_patches:
		var stats: Dictionary = patch.statistics()
		var positions: PackedVector3Array = stats["plant_positions"]
		var normals: PackedVector3Array = stats["plant_normals"]
		var up_dirs: PackedVector3Array = stats["plant_up_dirs"]
		if positions.is_empty():
			check(false, "%s 有株位" % patch.name)
			continue
		# —— 生长方向判据：立生海草量**仰角**，贴地苔藓量**是否贴着面** ——
		#
		# ⚠️ 两者不能共用一个判据：苔藓（kind == 2）本来就该平躺在面上，仰角必然接近 0°，
		# 拿立生海草的 MIN_ELEVATION 去量它就是把正确的东西判红
		# （实测 3 丛墙面苔藓 178 / 180 株被判「偏横」）。
		var patch_kind := int(patch.get("kind"))
		var flat_count := 0
		var min_elevation := 90.0
		var lifted_count := 0
		var min_flush := 1.0
		for i in up_dirs.size():
			var elevation := rad_to_deg(asin(clampf(up_dirs[i].y, -1.0, 1.0)))
			min_elevation = minf(min_elevation, elevation)
			if elevation < MIN_ELEVATION:
				flat_count += 1
			if i < normals.size():
				var flush := up_dirs[i].dot(normals[i])
				min_flush = minf(min_flush, flush)
				if flush < MOSS_FLUSH_DOT:
					lifted_count += 1
		if patch_kind != 2:
			total_flat += flat_count
		# 株位重心 + 平均外法线 → 机位沿法线水平分量退后，正对墙面。
		var centroid := Vector3.ZERO
		var mean_normal := Vector3.ZERO
		for i in positions.size():
			centroid += positions[i]
			mean_normal += normals[i]
		centroid /= float(positions.size())
		mean_normal /= float(positions.size())
		var flat := Vector3(mean_normal.x, 0.0, mean_normal.z)
		if flat.length() < 0.01:
			check(false, "%s 的平均外法线有水平分量（%s）" % [patch.name, str(mean_normal)])
			continue
		flat = flat.normalized()
		var eye := centroid + flat * STAND_BACK + Vector3(0.0, LIFT, 0.0)
		# 机位自己不能钻进墙里：退后 7 m 可能撞到对面的墙。
		var probe := PhysicsShapeQueryParameters3D.new()
		probe.shape = sphere
		probe.collision_mask = 1
		probe.transform = Transform3D(Basis.IDENTITY, eye)
		if not space.intersect_shape(probe, 1).is_empty():
			# 往前收一点再试。
			var found := false
			for step in 8:
				var candidate := centroid + flat * (STAND_BACK - 0.8 * float(step + 1)) + Vector3(0.0, LIFT, 0.0)
				probe.transform = Transform3D(Basis.IDENTITY, candidate)
				if space.intersect_shape(probe, 1).is_empty():
					eye = candidate
					found = true
					break
			if not found:
				print("[wv] %s 找不到有净空的机位，跳过抓图（结构判据仍要跑）" % patch.name)

		# —— 穿模检查：逐株沿外法线退一小步做球体查询 ——
		var penetrating := 0
		for i in positions.size():
			var probe2 := PhysicsShapeQueryParameters3D.new()
			probe2.shape = sphere
			probe2.collision_mask = 1
			probe2.transform = Transform3D(Basis.IDENTITY, positions[i] + normals[i] * PENETRATION_STEP)
			if not space.intersect_shape(probe2, 1).is_empty():
				penetrating += 1
		total_penetrating += penetrating
		total_plants += positions.size()

		# —— 像素差：开 / 关墙面丛各拍一张 ——
		camera.global_position = eye
		camera.look_at(centroid)
		camera.make_current()
		for node in wall_patches:
			(node as Node3D).set_process(true)
		for i in 16:
			await process_frame
		for node in wall_patches:
			(node as Node3D).call("_update_lod", true)
		await RenderingServer.frame_post_draw
		var with_weed := root.get_texture().get_image()
		if with_weed != null and not with_weed.is_empty():
			with_weed.save_png(OUT + "/%s_on.png" % patch.name)
		for node in wall_patches:
			(node as Node3D).visible = false
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var without := root.get_texture().get_image()
		if without != null and not without.is_empty():
			without.save_png(OUT + "/%s_off.png" % patch.name)
		for node in wall_patches:
			(node as Node3D).visible = true
		for i in 6:
			await process_frame

		var diff := 0
		if with_weed != null and without != null and not with_weed.is_empty() and not without.is_empty():
			var width := mini(with_weed.get_width(), without.get_width())
			var height := mini(with_weed.get_height(), without.get_height())
			for y in range(0, height, 2):
				for x in range(0, width, 2):
					var a := with_weed.get_pixel(x, y)
					var b := without.get_pixel(x, y)
					if absf(a.r - b.r) * 255.0 > DIFF_THRESHOLD \
							or absf(a.g - b.g) * 255.0 > DIFF_THRESHOLD \
							or absf(a.b - b.b) * 255.0 > DIFF_THRESHOLD:
						diff += 1
		total_diff += diff
		if patch_kind == 2:
			# 贴地苔藓：判「完全贴着面」，不判仰角（它本来就该平躺）。
			print("[wv] %-16s 株=%-3d 穿模=%-3d 翘起=%-3d 最小贴面余弦=%.4f 像素差=%-6d eye=%s"
				% [patch.name, positions.size(), penetrating, lifted_count, min_flush, diff, str(eye)])
			check(lifted_count == 0,
				"%s 每一株都完全贴着面（生长方向·命中面法线 < %.3f 的 %d / %d，最小余弦 %.4f）"
				% [patch.name, MOSS_FLUSH_DOT, lifted_count, positions.size(), min_flush])
		else:
			print("[wv] %-16s 株=%-3d 穿模=%-3d 偏横=%-3d 最小仰角=%.0f° 像素差=%-6d eye=%s"
				% [patch.name, positions.size(), penetrating, flat_count, min_elevation, diff, str(eye)])
			check(flat_count == 0,
				"%s 没有偏横的株位（仰角 < %.0f° 的 %d / %d，最小 %.0f°）"
				% [patch.name, MIN_ELEVATION, flat_count, positions.size(), min_elevation])
		check(penetrating == 0, "%s 没有株位穿进构件（%d / %d）" % [patch.name, penetrating, positions.size()])
		check(diff >= MIN_DIFF_PIXELS, "%s 开关草的像素差够大（%d ≥ %d）" % [patch.name, diff, MIN_DIFF_PIXELS])

	check(total_plants > 0, "墙面丛合计株数 %d" % total_plants)
	check(total_penetrating == 0, "墙面丛没有任何株位穿进构件（%d / %d）" % [total_penetrating, total_plants])
	# ⚠️ 合计只统立生海草的「偏横」；苔藓按上面那条「贴着面」单独判过了。
	check(total_flat == 0, "立生墙面丛没有偏横的株位（仰角 < %.0f° 的 %d 株）"
		% [MIN_ELEVATION, total_flat])
	check(total_diff >= MIN_DIFF_PIXELS * wall_patches.size(),
		"墙面丛合计像素差 %d（每丛至少 %d）" % [total_diff, MIN_DIFF_PIXELS])

	print("[wv] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
