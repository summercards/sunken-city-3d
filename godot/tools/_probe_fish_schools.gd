extends SceneTree
## 家园海底鱼群实拍验收（必须带渲染）。
##
## ⚠️ 为什么单独一个工具：鱼是「看得见才算过」的资产。结构断言
## （tests/test_sunroom_ambience.gd）只能证明「1241 条鱼、朝向跟切线、落在包络内」——
## 椭球拼的鱼、被水膜洗白的颜色、整群挤成一团，全都能通过。
## 上一轮**正式场景里一张实拍都没有**，只有隔离场景里的朝向探针。
##
## 运行：python3 scripts/run_verification.py visual-sunroom-fish-schools
##   headless 是 dummy renderer：MultiMesh 读回恒等、也截不到图，所以必须 visual- 前缀。
##
## 产出 res://outputs/_probe_fish_schools/：
##   <路线>_close.png / <路线>_wide.png   二十二条路线各一张近景与群像
##   lod_0.png / lod_1.png / lod_2.png     同一群鱼在三档 LOD 距离下
##   diff_off.png                          像素差用的「关掉鱼群」对照图
##
## 判据（全部不依赖读回 MultiMesh）：
##   · 鱼真的被渲染 —— 同一机位开 / 关 FishPaths 的像素差
##   · 鱼没有穿进建筑 —— 逐条球体查询
##   · LOD 真的按距离分档 —— 相机在 9 / 36 / 110 m 时三档各占多数一次

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const OUT := "res://outputs/_probe_fish_schools"
## 冻结时刻：所有机位都用同一时刻，图的差别只来自机位。
const FREEZE_TIME := 3.7
const CLOSE_DISTANCE := 4.0
const WIDE_DISTANCE := 13.0
const LOD_DISTANCES: Array[float] = [9.0, 36.0, 110.0]
## LOD 取样用开阔水域的路线：110 m 外不会撞进楼里。
const LOD_ROUTE := "MidwaterSway"
const BODY_PROBE_RADIUS := 0.2
const PIXEL_EPSILON := 0.012
const MIN_PIXELS := 60

var checks := 0
var failures := 0
var _scene: Node3D
var _camera: Camera3D
var _paths: Node3D
var _emitters: Array = []
var _space: PhysicsDirectSpaceState3D
var _body_shape := SphereShape3D.new()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)
	print("[sunroom-fish-schools] ", label, " = ", ok)


func _init() -> void:
	call_deferred("run")


func _freeze_recursive(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)
	for child in node.get_children():
		_freeze_recursive(child)


## 冻住整个区域：像素差只能量到鱼，不能量到气泡 / 焦散 / 海草摆动。
func _freeze_world() -> void:
	_freeze_recursive(_scene)
	var atmosphere := _scene.get_node_or_null("Atmosphere")
	if atmosphere != null:
		atmosphere.set("autonomous", false)
		atmosphere.call("sample", 0.001)
	_scene.call("sample_underwater_optical_time", 0.001)


## 当前时刻下「没淡出」的鱼的世界变换。
## ⚠️ 不能用 MultiMesh 读回（headless 恒等），也不能只按 agent_world_positions 的下标对齐
## —— 那个数组跳过了淡出的鱼，与 agent_transforms 的下标对不上。
func _visible_world(emitter: Node) -> Array[Transform3D]:
	var agents: Array = emitter.get("_agents")
	var local: Array[Transform3D] = emitter.call("agent_transforms", FREEZE_TIME)
	var out: Array[Transform3D] = []
	for i in mini(agents.size(), local.size()):
		if float(emitter.call("_fade", agents[i], FREEZE_TIME)) <= 0.0:
			continue
		out.append(emitter.global_transform * local[i])
	return out


## 找一个能真的看清 target 的机位：自身有净空 + 中心视线通。
## 返回 Vector3(INF, INF, INF) 表示全组合被挡。
func _clear_eye(target: Vector3, preferred: Vector3, distance: float) -> Vector3:
	var clearance := SphereShape3D.new()
	clearance.radius = 1.2
	var flat := Vector3(preferred.x, 0.0, preferred.z)
	if flat.length() < 0.001:
		flat = Vector3(0.0, 0.0, 1.0)
	var direction := flat.normalized()
	for scale: float in [1.0, 0.75, 1.3]:
		for lift: float in [0.0, 1.2, 2.4]:
			for attempt: int in 24:
				var candidate: Vector3 = target \
					+ direction.rotated(Vector3.UP, deg_to_rad(15.0 * attempt)) * distance * scale \
					+ Vector3(0.0, lift, 0.0)
				var probe := PhysicsShapeQueryParameters3D.new()
				probe.shape = clearance
				probe.transform = Transform3D(Basis.IDENTITY, candidate)
				probe.collision_mask = 1
				if not _space.intersect_shape(probe, 1).is_empty():
					continue
				var ray := PhysicsRayQueryParameters3D.create(candidate, target, 1)
				if not _space.intersect_ray(ray).is_empty():
					continue
				return candidate
	return Vector3(INF, INF, INF)


## 相机就位后重摆全部鱼（LOD 是按「鱼到相机」的距离分的），等画面稳定再截。
func _capture(eye: Vector3, target: Vector3, file_name: String) -> Image:
	_camera.global_position = eye
	_camera.look_at(target)
	_camera.make_current()
	for emitter in _emitters:
		emitter.call("sample", FREEZE_TIME)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image != null and not image.is_empty() and file_name != "":
		image.save_png(OUT + "/" + file_name + ".png")
	return image


func _diff_pixels(a: Image, b: Image) -> int:
	if a == null or b == null or a.is_empty() or b.is_empty():
		return -1
	var left := a.duplicate() as Image
	var right := b.duplicate() as Image
	left.convert(Image.FORMAT_RGBA8)
	right.convert(Image.FORMAT_RGBA8)
	var da := left.get_data()
	var db := right.get_data()
	if da.size() != db.size():
		return -1
	var threshold := int(PIXEL_EPSILON * 255.0)
	var count := 0
	var i := 0
	var total := da.size()
	while i + 2 < total:
		if absi(int(da[i]) - int(db[i])) > threshold \
				or absi(int(da[i + 1]) - int(db[i + 1])) > threshold \
				or absi(int(da[i + 2]) - int(db[i + 2])) > threshold:
			count += 1
		i += 4
	return count


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_scene = (load(PATH) as PackedScene).instantiate()
	root.add_child(_scene)
	for i in 8:
		await process_frame
	for i in 6:
		await physics_frame

	_paths = _scene.get_node_or_null("FishPaths")
	check(_paths != null, "正式场景里挂了 FishPaths")
	_camera = _scene.get_node("Camera")
	if _paths == null:
		_finish()
		return

	# 等发射器建好三档 MultiMesh，也等海草 / 沙层建完（之后要冻住它们）。
	for i in 30:
		await physics_frame
		await process_frame

	_freeze_world()
	_space = _scene.get_world_3d().direct_space_state
	_body_shape.radius = BODY_PROBE_RADIUS

	_emitters = []
	for route in _paths.get_children():
		var emitter := route.get_node_or_null("Emitter")
		if emitter != null:
			_emitters.append(emitter)
	check(_emitters.size() == 22, "二十二条路线各挂一个发射器（%d）" % _emitters.size())
	if _emitters.is_empty():
		_finish()
		return

	var declared := 0
	var species_seen := {}
	var body_lengths := {}
	for emitter in _emitters:
		emitter.set("autonomous", false)
		var stats: Dictionary = emitter.call("statistics")
		declared += int(stats["count"])
		species_seen[String(stats["species"])] = true
		body_lengths[float(stats["body_length"])] = true
		var route_name: String = emitter.get_parent().name
		check(bool(stats["has_path"]) and float(stats["path_length"]) > 1.0,
			"%s 有可用曲线（长 %.1f m）" % [route_name, float(stats["path_length"])])
	check(declared == 1241, "二十二条路线合计 %d 条鱼" % declared)
	check(species_seen.size() == 17, "17 个鱼种全部出场（%d）" % species_seen.size())
	# 「种类多一些，主要是色彩和大小」—— 断言体长跨度真的拉开了，
	# 否则哪天有人把鱼种表改回清一色 0.3 m 也没人知道。
	var shortest := INF
	var longest := 0.0
	for length: float in body_lengths:
		shortest = minf(shortest, length)
		longest = maxf(longest, length)
	check(longest / shortest >= 6.0,
		"体长跨度够大（%.2f–%.2f m = %.1f 倍）" % [shortest, longest, longest / shortest])
	# 体型维度也必须真的生效：否则非等比缩放被误删时，等比假设会让高身鱼叠在一起。
	var shapes := {}
	for emitter in _emitters:
		var stats: Dictionary = emitter.call("statistics")
		shapes[str(stats["body_shape"])] = true
	check(shapes.size() >= 5, "体型档位多样（%d 种）" % shapes.size())

	var close_shots := 0
	var wide_shots := 0
	var rendered_routes := 0
	var stuck_fish := 0
	var focus_by_route := {}

	for emitter in _emitters:
		var route_name: String = emitter.get_parent().name
		var world: Array[Transform3D] = _visible_world(emitter)
		check(world.size() > 0, "%s 有没淡出的鱼（%d）" % [route_name, world.size()])
		if world.is_empty():
			continue

		# 焦点鱼：离鱼群重心最近的那条。
		var centroid := Vector3.ZERO
		for xform in world:
			centroid += xform.origin
		centroid /= float(world.size())
		var focus := world[0]
		for xform in world:
			if xform.origin.distance_to(centroid) < focus.origin.distance_to(centroid):
				focus = xform
		focus_by_route[route_name] = focus

		# 鱼有没有穿进建筑。
		var inside := 0
		for xform in world:
			var probe := PhysicsShapeQueryParameters3D.new()
			probe.shape = _body_shape
			probe.transform = Transform3D(Basis.IDENTITY, xform.origin)
			probe.collision_mask = 1
			if not _space.intersect_shape(probe, 1).is_empty():
				inside += 1
		stuck_fish += inside
		check(inside == 0, "%s 没有鱼穿进建筑（%d / %d）" % [route_name, inside, world.size()])

		# 机位站在焦点鱼的侧前方（垂直于行进方向），这样看到的是鱼身而不是鱼尾。
		var heading := -focus.basis.z.normalized()
		var side := heading.cross(Vector3.UP)
		if side.length() < 0.001:
			side = Vector3(1.0, 0.0, 0.0)
		side = side.normalized()

		var eye := _clear_eye(focus.origin, side, CLOSE_DISTANCE)
		var forced := is_inf(eye.x)
		if forced:
			eye = focus.origin + side * CLOSE_DISTANCE + Vector3(0.0, 0.6, 0.0)
		var on_image := await _capture(eye, focus.origin, "%s_close" % route_name)
		close_shots += 1

		# 像素差：同一机位关掉鱼群再拍一张，差值就是「鱼真的画出来了」。
		_paths.visible = false
		var off_image := await _capture(eye, focus.origin, "diff_off" if rendered_routes == 0 else "")
		_paths.visible = true
		var changed := _diff_pixels(on_image, off_image)
		if changed >= MIN_PIXELS:
			rendered_routes += 1
		print("[sunroom-fish-schools] %s 近景 eye=%s%s 鱼像素差=%d" % [
			route_name, str(eye), "（全组合被挡，硬拍）" if forced else "", changed])

		var far_eye := _clear_eye(focus.origin, side, WIDE_DISTANCE)
		if is_inf(far_eye.x):
			far_eye = focus.origin + side * WIDE_DISTANCE + Vector3(0.0, 1.2, 0.0)
		await _capture(far_eye, focus.origin, "%s_wide" % route_name)
		wide_shots += 1

	check(close_shots == _emitters.size(), "二十二条路线近景都出了图（%d / %d）" % [close_shots, _emitters.size()])
	check(wide_shots == _emitters.size(), "二十二条路线群像都出了图（%d / %d）" % [wide_shots, _emitters.size()])
	check(rendered_routes == _emitters.size(),
		"二十二条路线的鱼都真的被渲染出来（%d / %d，每张至少 %d 像素）" % [rendered_routes, _emitters.size(), MIN_PIXELS])
	check(stuck_fish == 0, "全部鱼都在建筑之外（穿模 %d 条）" % stuck_fish)

	# LOD：同一群鱼，相机在三档距离上各拍一张。
	#
	# ⚠️ 判据不能写成「三档各占一次多数」，也不能只看 `lod_visible` 的**总数**：
	# 鱼群紧凑之后，一条 260 m 的路线上同时有好几个群 —— 相机离焦点鱼 9 m 时，
	# 其余的群在 18 m 外，档位分布是 [9, 18, 1]，多数档是 1（中景）。这不是 LOD 没生效，
	# 而是「多数档」这个判据本身就问错了问题。
	# 正确口径：看**焦点鱼自己**落在哪一档（发射器的 `agent_lods`，与 sample() 同一套算式）。
	var lod_emitter: Node = null
	for emitter in _emitters:
		if String(emitter.get_parent().name) == LOD_ROUTE:
			lod_emitter = emitter
	if lod_emitter == null:
		lod_emitter = _emitters[0]
	var lod_route_name := String(lod_emitter.get_parent().name)
	var lod_focus: Transform3D = focus_by_route.get(lod_route_name, Transform3D.IDENTITY)
	var lod_heading := -lod_focus.basis.z.normalized()
	var lod_side := lod_heading.cross(Vector3.UP)
	if lod_side.length() < 0.001:
		lod_side = Vector3(1.0, 0.0, 0.0)
	lod_side = lod_side.normalized()
	# 焦点鱼在 `agent_transforms` 里的下标。
	var lod_agents: Array = lod_emitter.get("_agents")
	var lod_world: Array[Transform3D] = _visible_world(lod_emitter)
	var focus_index := 0
	var focus_local: Array[Transform3D] = lod_emitter.call("agent_transforms", FREEZE_TIME)
	for i in mini(lod_agents.size(), focus_local.size()):
		var candidate: Transform3D = lod_emitter.global_transform * focus_local[i]
		if candidate.origin.distance_to(lod_focus.origin) < 1e-4:
			focus_index = i
			break
	check(focus_index < lod_agents.size(), "找到焦点鱼的下标（%d / %d）" % [focus_index, lod_world.size()])
	var focus_lods: Array[int] = []
	for index in LOD_DISTANCES.size():
		var distance: float = LOD_DISTANCES[index]
		var eye := lod_focus.origin + lod_side * distance + Vector3(0.0, 1.0, 0.0)
		await _capture(eye, lod_focus.origin, "lod_%d" % index)
		var lods: PackedInt32Array = lod_emitter.call("agent_lods", FREEZE_TIME, eye)
		var focus_lod := int(lods[focus_index]) if focus_index < lods.size() else -1
		focus_lods.append(focus_lod)
		var distribution: Array = lod_emitter.call("statistics")["lod_visible"]
		print("[sunroom-fish-schools] LOD 相机距 %.0f m → 焦点鱼档位=%d  全路线分布 %s" % [
			distance, focus_lod, str(distribution)])
	check(focus_lods[0] == 0, "相机距 %.0f m 时焦点鱼用近景档（%d）" % [LOD_DISTANCES[0], focus_lods[0]])
	check(focus_lods[1] == 1, "相机距 %.0f m 时焦点鱼用中景档（%d）" % [LOD_DISTANCES[1], focus_lods[1]])
	check(focus_lods[2] == 2, "相机距 %.0f m 时焦点鱼用远景档（%d）" % [LOD_DISTANCES[2], focus_lods[2]])

	_finish()


func _finish() -> void:
	print("[sunroom-fish-schools] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
