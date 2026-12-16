extends SceneTree
## 家园海底鱼群实拍验收（必须带渲染）。
##
## ⚠️ 为什么单独一个工具：鱼是「看得见才算过」的资产。结构断言
## （tests/test_sunroom_ambience.gd）只能证明「鱼总数、朝向跟切线、落在包络内」——
## 椭球拼的鱼、被水膜洗白的颜色、整群挤成一团，全都能通过。
## 上一轮**正式场景里一张实拍都没有**，只有隔离场景里的朝向探针。
##
## 运行：python3 scripts/run_verification.py visual-sunroom-fish-schools
##   headless 是 dummy renderer：MultiMesh 读回恒等、也截不到图，所以必须 visual- 前缀。
##
## 产出 res://outputs/_probe_fish_schools/：
##   <路线>_close.png / <路线>_wide.png   四十六条路线各一张近景与群像
##   lod_0.png / lod_1.png / lod_2.png     同一群鱼在三档 LOD 距离下
##   diff_off.png                          像素差用的「关掉鱼群」对照图
##
## 判据（全部不依赖读回 MultiMesh）：
##   · 鱼真的被渲染 —— 同一机位单独开 / 关被测路线的像素差
##   · 鱼没有穿进建筑 —— 验证静态碰撞生效后，逐路、逐鱼、跨时刻做球体查询
##   · LOD 真的按距离分档 —— 相机在 9 / 36 / 110 m 时焦点鱼依次落在近、中、远档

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
var _kelp_cache: Array = []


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
	_scene.call("sample_underwater_optical_time", FREEZE_TIME)
	preload("res://src/diving/uw_materials.gd").freeze_time(FREEZE_TIME)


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
	# 冻住动画，但按本机位实际水深刷新水下光照和雾。
	_scene.call("_update_underwater_view")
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
	# 水柱与街区 25 路，沙床及沿街 12 路，楼顶与海龟窗带 9 路。
	check(_emitters.size() == 46, "四十六条路线各挂一个发射器（%d）" % _emitters.size())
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
	# 第四轮（2026-12-11）：1241 → 1407。浅层五条改成「小群 + 群数翻倍 + 沿路径铺开」，
	# 条数仍然更多（用户要「多」），但群内不再挤成球、群间不再全是空水。
	# 第五轮（2026-12-11）：1407 → 1967。补三条中段水柱散兵层（y 13 / 40 / 50），
	# 填上「玩家身边 251 条、90 m 外 996 条、中间 64 m 只有 168 条」的缺口。
	# 第六轮（2026-12-11）：1967 → 2339。六条街道路线同样改「小群 + 沿路径铺开」——
	# `tools/_probe_fish_visible.gd` 实测玩家视野里「读得出是鱼」的只有 0–39 条、
	# 画面占用率 0–7.6%，而街区路线是唯一全程在玩家 10–20 m 内的。
	# 沙床和沿街增加 992 尾，楼顶和窗带再增加 857 尾。
	check(declared == 4188, "四十六条路线合计 %d 条鱼" % declared)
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
	var contacts := 0
	var samples := 0
	var focus_by_route := {}
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = _body_shape
	probe.collision_mask = 1
	# 正对照：禁用场景时若连刚体也一并停掉，所有鱼都会被误报为无接触。
	var surfaces: Array = _scene.get_node("RegionCollision").call("surface_samples", "solar_base", 1)
	if not surfaces.is_empty():
		probe.transform = Transform3D(Basis.IDENTITY, surfaces[0].position)
	check(not surfaces.is_empty() and not _space.intersect_shape(probe, 1).is_empty(),
		"同一颗检测球可以命中阳光房基座的真实三角面")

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

		# 拍摄时刻以外也要检查，部分鱼群只在经过电车或基座的某一小段擦墙。
		var touched := 0
		var first_hit := ""
		for t: float in [FREEZE_TIME, 0.0, 2.0, 13.8, 45.0, 120.0]:
			var positions: PackedVector3Array = emitter.agent_world_positions(t)
			samples += positions.size()
			for point in positions:
				probe.transform = Transform3D(Basis.IDENTITY, point)
				var hits := _space.intersect_shape(probe, 1)
				if hits.is_empty():
					continue
				touched += 1
				if first_hit.is_empty():
					var body := hits[0].collider as Node
					first_hit = "，首次 t=%.2f %s %s" % [t, point, body.get_meta("proxy_assembly_path", body.name)]
		contacts += touched
		check(touched == 0, "%s 六时刻鱼体接触 %d 次%s" % [route_name, touched, first_hit])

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

		# 仅隐藏正在验收的路线，不让邻近鱼带的像素替它通过。
		emitter.hide()
		var off_image := await _capture(eye, focus.origin, "diff_off" if rendered_routes == 0 else "")
		emitter.show()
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

	check(close_shots == _emitters.size(), "四十六条路线近景都出了图（%d / %d）" % [close_shots, _emitters.size()])
	check(wide_shots == _emitters.size(), "四十六条路线群像都出了图（%d / %d）" % [wide_shots, _emitters.size()])
	check(rendered_routes == _emitters.size(),
		"四十六条路线的鱼都真的被渲染出来（%d / %d，每张至少 %d 像素）" % [rendered_routes, _emitters.size(), MIN_PIXELS])
	check(contacts == 0, "六时刻累计 %d 个可见鱼体样本，静态接触 %d 次" % [samples, contacts])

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

	# ---- 玩家机位：与 `tools/_probe_fish_visible.gd` **同一套机位、同一个视野** ----
	#
	# ⚠️⚠️ 为什么上面 92 张 `<路线>_close/_wide` **不能**用来回答「多不多、范围大不大」：
	#   它们的机位是「相机距**焦点鱼** 4 m / 13 m」—— 那是**验收鱼模型本身**的机位
	#   （看鱼身、看朝向、看 LOD）。4 m 内本来就只有一群鱼。
	#   用户 2026-12-11 给的参考图 C 是「从海藻林里向上仰视，上百条小鱼极度松散地
	#   散布在整个水体里，前后层叠交错」—— 那是**玩家看水体**的机位。
	#
	# ⚠️⚠️ 2026-12-11 第六轮的教训：**实拍机位必须与可见性探针逐台相同**。
	#   上一轮两边各用一套机位（实拍 5 台 fov 55、可见性 7 台 fov 74），于是
	#   「模型报平视西读得出 76 条」与「实拍 player_street 只看得见几条」**根本不是同一台**，
	#   谁也证伪不了谁。这里统一成可见性探针那 7 台，视野也用玩家的 74°
	#   （`dive_runtime_controller.gd` 的 FOV；场景 Camera 的 fov=55 是静态占位）。
	#
	# ⚠️⚠️ **朝向也要解出来，不能拍脑袋写**：`street_north` 原本朝 -Z，建筑射线在
	#   14.5 m 处撞墙，12 圈螺旋外扩都找不到通畅视线。逐 15° 扫一圈方位角后，
	#   (18,-8,40) 只有 **yaw 45（东北）/ 285 / 300** 通畅 → 改朝东北，与 `street_west`
	#   夹角 135° 不重复。**实拍探针与可见性探针必须同步改，两边逐台同名同参数。**
	var player_views: Array = [
		["street_north", Vector3(18.0, -8.0, 40.0), Vector3(0.7071, 0.05, -0.7071)],
		["street_west", Vector3(18.0, -8.0, 40.0), Vector3(-1.0, 0.05, 0.0)],
		["street_lookup", Vector3(18.0, -8.0, 40.0), Vector3(0.0, 1.0, -1.0)],
		["over_street", Vector3(0.0, -6.0, 30.0), Vector3(0.0, 0.0, -1.0)],
		["over_street_lookup", Vector3(0.0, -6.0, 30.0), Vector3(0.0, 1.0, -0.4)],
		["dive_level", Vector3(0.0, 20.0, 0.0), Vector3(1.0, 0.0, 0.0)],
		["dive_down", Vector3(0.0, 20.0, 0.0), Vector3(0.3, -1.0, 0.2)],
	]
	var player_fov := 74.0
	var player_shots := 0
	var player_blind := 0
	for view in player_views:
		var wanted: Vector3 = view[1]
		var aim: Vector3 = view[2]
		var eye := _clear_eye_global(wanted, aim)
		# ⚠️ 找不到合格机位时**不能退回 wanted 硬拍** —— 上一轮 `player_lookup` /
		# `player_street` 就是这么拍出暗墙和巨藻叶片的，图出来了但读数全废。
		if is_inf(eye.x):
			player_blind += 1
			print("[sunroom-fish-schools] 玩家机位 %s 找不到合格机位（净空 / 视线 / 巨藻三项都过不了）"
				% String(view[0]))
			continue
		_camera.fov = player_fov
		await _capture(eye, eye + aim.normalized() * 10.0, "player_" + String(view[0]))
		player_shots += 1
		print("[sunroom-fish-schools] 玩家机位 %s eye=%s fov=%.0f" % [String(view[0]), str(eye), player_fov])
	check(player_shots == player_views.size(),
		"玩家机位都出了图（%d / %d，盲机位 %d）" % [player_shots, player_views.size(), player_blind])

	_finish()


## 从期望点出发找真正开阔的机位，逐圈螺旋外扩。
##
## ⚠️ 机位**不能写死坐标**：`tools/_probe_fish_column.gd` 第一版把仰视机位写成
## (0, -16, 0)，探针自己报「机位在碰撞体内」—— 相机在墙里时读数不可信。
##
## ⚠️⚠️ 2026-12-11 第六轮：**只查「半径 0.6 m 的球不碰」不够**，两处都踩过：
##   1. 视线朝上立刻撞楼板 —— `player_lookup` 实拍整张是暗墙。要再沿 `aim` 打一条
##      30 m 射线（`tools/_probe_fish_visible.gd` 的 `_eye_ok` 就是这么修的）。
##   2. **巨藻没有碰撞体**，射线查不出被挡 —— `player_street` 实拍整张是巨藻叶片。
##      必须单独读 `SeaweedLayout` 里 `kind == 1` 的丛，按「株位 + 株高」当圆柱查。
##      叶片宽度按 `width_ratio` 估不到，取丛半径 + 2 m 余量。
func _clear_eye_global(wanted: Vector3, aim: Vector3 = Vector3.ZERO) -> Vector3:
	var shape := SphereShape3D.new()
	shape.radius = 0.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	if _eye_ok(query, wanted, aim):
		return wanted
	for ring in range(1, 13):
		for step in 12:
			var angle := TAU * float(step) / 12.0
			var candidate := wanted + Vector3(cos(angle), 0.0, sin(angle)) * float(ring)
			if _eye_ok(query, candidate, aim):
				return candidate
	return Vector3(INF, INF, INF)


## 一个候选机位是否合格：自身有净空 + 视线通 + **视线不穿过巨藻丛**。
##
## ⚠️⚠️ 2026-12-11 第六轮踩过三次，一次比一次深：
##   1. 只查「半径 0.6 m 的球不碰」→ `player_lookup` 实拍整张是暗墙（视线朝上撞楼板）。
##   2. 加了 aim 射线 + 「机位点不在巨藻丛里」→ `player_street` 实拍**仍然**整张是巨藻叶片：
##      eye=(-6,-14,0) 距 KelpCentre(-12,-22.62,-12) 水平 13.4 m，**不在丛里**，
##      但视线朝 -Z 走正好**穿过**那丛（x=-6 落在丛的 [-19,-5] 范围内）。
##      **只查点不查线，等于没查。**
##   3. 巨藻**没有碰撞体**，射线查不出被挡 —— 必须读 `_plant_positions` 自己算。
func _eye_ok(query: PhysicsShapeQueryParameters3D, point: Vector3, aim: Vector3) -> bool:
	query.transform = Transform3D(Basis.IDENTITY, point)
	if not _space.intersect_shape(query, 1).is_empty():
		return false
	if aim == Vector3.ZERO:
		return true
	var direction := aim.normalized()
	var ray := PhysicsRayQueryParameters3D.create(point, point + direction * 30.0, 1)
	if not _space.intersect_ray(ray).is_empty():
		return false
	return _kelp_free(point, point + direction * 30.0)


## 线段是否不碰任何巨藻丛（竖直圆柱）。
func _kelp_free(from: Vector3, to: Vector3) -> bool:
	for kelp in _kelp_columns():
		var centre: Vector3 = kelp[0]
		var radius: float = kelp[1]
		var bottom: float = kelp[3]
		var top: float = kelp[2]
		# 水平面上求线段进入 / 离开圆的参数区间。
		var d := Vector2(to.x - from.x, to.z - from.z)
		var f := Vector2(from.x - centre.x, from.z - centre.z)
		var a := d.dot(d)
		if a < 0.000001:
			# 视线竖直：只看端点是否在圆内。
			if f.length() < radius and from.y <= top and from.y >= bottom:
				return false
			continue
		var b := 2.0 * f.dot(d)
		var c := f.dot(f) - radius * radius
		var disc := b * b - 4.0 * a * c
		if disc < 0.0:
			continue
		var root := sqrt(disc)
		var t0 := maxf(0.0, (-b - root) / (2.0 * a))
		var t1 := minf(1.0, (-b + root) / (2.0 * a))
		if t0 > t1:
			continue
		# 区间内高度是否落在株高范围里（圆柱有顶有底，不能只判水平）。
		var y0 := lerpf(from.y, to.y, t0)
		var y1 := lerpf(from.y, to.y, t1)
		if maxf(y0, y1) >= bottom and minf(y0, y1) <= top:
			return false
	return true


## 巨藻丛的「圆柱」近似：`[丛心, 半径, 顶端高度, 底端高度]`。
## ⚠️ 只能读 `_plant_positions`（headless 下 MultiMesh 读回恒等），而且巨藻**没有碰撞体**。
##
## ⚠️ 半径要**加半片叶子宽**：`width_ratio = 0.26`、株高最大 32 m → 叶片宽 8.3 m，
## 叶片会伸出丛半径（7 m）之外约 4 m。只用丛半径会把「鱼在叶片后面」判成看得见。
func _kelp_columns() -> Array:
	if not _kelp_cache.is_empty():
		return _kelp_cache
	var layout := _scene.get_node_or_null("SeaweedLayout")
	if layout == null:
		return _kelp_cache
	for patch in layout.get_children():
		if int(patch.get("kind")) != 1:
			continue
		var positions: PackedVector3Array = patch.get("_plant_positions")
		if positions.is_empty():
			continue
		var centre := Vector3.ZERO
		for p in positions:
			centre += p
		centre /= float(positions.size())
		var radius := 0.0
		for p in positions:
			radius = maxf(radius, Vector2(p.x - centre.x, p.z - centre.z).length())
		var tall := maxf(float(patch.get("height_min")), float(patch.get("height_max")))
		var leaf := tall * float(patch.get("width_ratio")) * 0.5
		_kelp_cache.append([centre, radius + leaf, centre.y + tall, centre.y - 1.0])
	return _kelp_cache


func _finish() -> void:
	print("[sunroom-fish-schools] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
