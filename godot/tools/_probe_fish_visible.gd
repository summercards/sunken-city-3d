extends SceneTree
## 量「从玩家机位看出去，**真正看得见**的鱼有多少、铺没铺满画面」。
##
## ⚠️⚠️ 为什么要这支探针 —— `_probe_fish_column.gd` 的读数**不能**回答「多不多」：
## 它只数「在视锥内」，**没有任何可见性模型**。于是 2026-12-11 第五轮它报
## 「中层平视视野内 404 条」，而实拍 `player_midwater.png` 里只看得见十几条。
## 差的 390 条不是探针算错，是**算上了看不见的鱼**：
##
##   · 水体消光（`shaders/sunroom_underwater_fog.gdshader` 的屏幕水雾通道）：
##     透过率 = exp(-0.95 × pow(d × density, 1.8))，density ≈ 0.0253（海床机位）。
##     **30 m 剩 56% / 60 m 剩 13% / 100 m 剩 0.65%** —— 有效能见半径约 40 m。
##   · 屏幕尺寸：投影像素 = 体长 / 距离 × 597（74° 视野、900 px 高）。
##     0.24 m 的鱼 30 m 外 4.8 px、60 m 外 2.4 px、100 m 外 1.4 px（亚像素）。
##
## 两者相乘，一条鱼要「读得出来」必须**又近又大**。参考图 C（用户 2026-12-11）
## 是「从海藻林里向上仰视，上百条小鱼极度松散地散布在整个水体里」——
## 那些鱼全在**能见半径之内**。所以真正该问的是：
##   「玩家身边 40 m 的可见体积里有多少鱼、铺得开不开」，而不是「全场有多少条」。
##
## 本探针量三件事：
##   1. 每台机位**看得见**的鱼数（视锥内 × 像素尺寸够 × 对比度够）与按距离分档；
##   2. **画面占用率** —— 把屏幕切成 16×9 格，量「至少有一条可见鱼」的格子占几成。
##      这是「铺满水体」与「一颗孤立小球 + 大片空水」之间唯一的量化判据；
##   3. 玩家周围可见体积里的鱼密度（条 / 千立方米）。
##
## 用法：Godot --headless --path godot --script res://tools/_probe_fish_visible.gd

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const FREEZE_TIME := 3.7
## 玩家真实视野（竖直）。来源 `src/diving/dive_runtime_controller.gd` 的 `FOV`，
## HUD 上「视野 74°」显示的就是它（场景里 Camera 节点的 fov=55 是静态占位，别用）。
const FOV_DEG := 74.0
const ASPECT := 16.0 / 9.0
const NEAR := 0.3
## 截图分辨率高度。
## ⚠️⚠️ 必须与实拍**逐像素对齐**：实拍走 `run_verification.py`，产出是 **1280×720**，
## 不是 1600×900。屏幕高差 1.25 倍 → 同一个「8 px」门槛在实拍里实际是 10 px，
## 模型会系统性多报（2026-12-11 第六轮：`over_street` 模型报 35 条、实拍只数得出 ≈8 条，
## 差的就是这一档）。
const SCREEN_H := 720.0
## 画面分格：16×9 = 144 格，每格约 100×100 px。
const GRID_X := 16
const GRID_Y := 9
## 一条鱼要「读得出来」的最低门槛。
##   · 像素：低于 2.5 px 只会变成一个抖动的噪点，认不出是鱼；
##   · 对比度：透过率低于 0.20 时鱼与背景水色几乎同色，认不出是鱼。
const MIN_PIXELS := 2.5
const MIN_CONTRAST := 0.20
## 「读得出是鱼」的门（更严）。**这一档才是对参考图 C 的判据**。
##
## ⚠️⚠️ 门槛是从实拍反推的，不是拍脑袋定的：2026-12-11 round6 的
## `player_midwater.png` / `player_shallow.png` 里肉眼数得出 ≈ 12 / ≈ 40 条，
## 而只用上面那档松门槛时模型报 125 / 131 条 —— 差的那一百多条在真图里
## 就是「远处几个淡点」，眼睛不把它们当鱼。所以必须再设一档：
##   · 像素 ≥ 8 px：看得出鱼形（头尾、背腹），不只是个点；
##   · 对比度 ≥ 0.45：鱼色明显压得住背景水色。
## 这一档的读数应当与肉眼数的同量级 —— 那是模型可信的标志。
const READABLE_PIXELS := 8.0
const READABLE_CONTRAST := 0.45
## 距离分档（米）。
const BUCKETS: Array[float] = [10.0, 20.0, 30.0, 40.0, 60.0]
## 水面高度（与着色器 `water_level` 同值）。
const WATER_LEVEL := 101.587442

const SpeciesLib = preload("res://src/diving/fish_species.gd")

var _kelp_cache: Array = []
var _scene: Node3D


func _init() -> void:
	call_deferred("run")


## 屏幕水雾的透过率。**与 `shaders/sunroom_underwater_fog.gdshader` 同一算式**：
##   optical = pow(d × density, 1.8)；transmittance = exp(-0.95 × optical)
## 其中 density 随**相机所在水深**变化（`region_optical_depth`）。
## 取绿通道系数 0.95 作代表 —— 三个通道是 (1.43, 0.95, 0.80)，绿居中。
func _transmittance(distance_m: float, camera_depth: float) -> float:
	var density := lerpf(0.026, 0.012, smoothstep(65.0, 210.0, minf(camera_depth, 85.0)))
	var optical := pow(maxf(distance_m, 0.0) * density, 1.8)
	return exp(-0.95 * optical)


## 一条鱼在屏幕上的投影长度（像素）。74° 竖直视野下：
## 投影 = 体长 / 距离 × (屏幕高 / (2 × tan(fov/2)))
func _pixels(body_length: float, distance_m: float) -> float:
	return body_length / maxf(distance_m, 0.001) * SCREEN_H / (2.0 * tan(deg_to_rad(FOV_DEG) * 0.5))


## 相机空间里 -Z 是前方。返回 [深度, 屏幕归一化坐标 x, y]，不在视锥内则深度 = -1。
func _project(cam_xform: Transform3D, point: Vector3, fov_deg: float) -> Array:
	var local := cam_xform.affine_inverse() * point
	var depth := -local.z
	if depth <= NEAR:
		return [-1.0, 0.0, 0.0]
	var half_v := tan(deg_to_rad(fov_deg) * 0.5)
	var half_h := half_v * ASPECT
	if absf(local.y) > depth * half_v:
		return [-1.0, 0.0, 0.0]
	if absf(local.x) > depth * half_h:
		return [-1.0, 0.0, 0.0]
	# 归一化到 [-1, 1]（1 = 屏幕边缘）。
	return [depth, local.x / (depth * half_h), local.y / (depth * half_v)]


func _count_view(
	emitters: Array,
	cam_xform: Transform3D,
	space: PhysicsDirectSpaceState3D,
	fov_deg: float,
	screen_h: float
) -> Dictionary:
	var out := {
		"in_frustum": 0, "big_enough": 0, "occluded": 0, "visible": 0, "readable": 0,
		"buckets": [], "readable_buckets": [], "cells": {}, "readable_cells": {}, "by_route": {},
	}
	for _i in BUCKETS.size() + 1:
		(out["buckets"] as Array).append(0)
		(out["readable_buckets"] as Array).append(0)
	var camera_depth := WATER_LEVEL - cam_xform.origin.y
	var eye := cam_xform.origin
	var focal := screen_h / (2.0 * tan(deg_to_rad(fov_deg) * 0.5))
	for emitter: Node in emitters:
		var species := String(emitter.get("species"))
		var body_length: float = SpeciesLib.get_species(species)["length"]
		var positions: PackedVector3Array = emitter.call("agent_world_positions", FREEZE_TIME)
		var world_xform: Transform3D = emitter.global_transform
		var route_name := String(emitter.get_parent().name)
		for p in positions:
			var world: Vector3 = world_xform * p
			var hit := _project(cam_xform, world, fov_deg)
			var depth: float = hit[0]
			if depth < 0.0:
				continue
			out["in_frustum"] = int(out["in_frustum"]) + 1
			var px := body_length / maxf(depth, 0.001) * focal
			var contrast := _transmittance(depth, camera_depth)
			# 读得出来 = 又大又够清楚。两个门槛任一不过就不算「看得见」。
			if px < MIN_PIXELS or contrast < MIN_CONTRAST:
				continue
			out["big_enough"] = int(out["big_enough"]) + 1
			# ⚠️⭐ 视锥内 ≠ 看得见，还有**遮挡**。街区建筑密集（`_probe_midwater_space.gd`
			# 实测 y=0 通畅率只有 25%），不加这一步读数会系统性偏高 ——
			# 鱼在楼后面照样落在视锥里、照样够大够清楚，但玩家根本看不见。
			var ray := PhysicsRayQueryParameters3D.create(eye, world, 1)
			var blocker := space.intersect_ray(ray)
			if not blocker.is_empty():
				out["occluded"] = int(out["occluded"]) + 1
				# 诊断：挡住它的东西离相机多远。**贴脸挡（< 1.5 m）说明机位本身
				# 不合格**（相机贴着墙 / 钻进海藻丛），不是鱼看不见 ——
				# 那种机位的读数要整个作废。
				var hit_distance := eye.distance_to(blocker["position"])
				out["nearest_block"] = minf(float(out.get("nearest_block", INF)), hit_distance)
				continue
			# ⚠️⚠️ 光查碰撞体**不够**：巨藻**没有碰撞体**（`_probe_fish_schools.gd`
			# 的 `player_street` 实拍整张是巨藻叶片，而射线一路通畅）。
			# 不补这一步，被巨藻挡住的鱼会被算成「看得见」，读数系统性偏高 ——
			# 2026-12-11 第六轮「平视西 读得出 76 条」就是这么虚高的。
			if not _kelp_free(eye, world):
				out["kelp_blocked"] = int(out.get("kelp_blocked", 0)) + 1
				continue
			out["visible"] = int(out["visible"]) + 1
			out["by_route"][route_name] = int(out["by_route"].get(route_name, 0)) + 1
			# 画面占用：这条鱼落进哪一格。
			var cx := clampi(int(floor((float(hit[1]) * 0.5 + 0.5) * GRID_X)), 0, GRID_X - 1)
			var cy := clampi(int(floor((1.0 - (float(hit[2]) * 0.5 + 0.5)) * GRID_Y)), 0, GRID_Y - 1)
			(out["cells"] as Dictionary)[cy * GRID_X + cx] = true
			# 「读得出是鱼」这一档：更大、对比更强（门槛来自实拍反推，见常量注释）。
			var is_readable := px >= READABLE_PIXELS and contrast >= READABLE_CONTRAST
			if is_readable:
				out["readable"] = int(out["readable"]) + 1
				(out["readable_cells"] as Dictionary)[cy * GRID_X + cx] = true
			# ⚠️ GDScript 没有 `for ... else`：默认落在最后一档要用布尔标记。
			var placed := false
			for b in BUCKETS.size():
				if depth < BUCKETS[b]:
					(out["buckets"] as Array)[b] = int((out["buckets"] as Array)[b]) + 1
					if is_readable:
						(out["readable_buckets"] as Array)[b] = int((out["readable_buckets"] as Array)[b]) + 1
					placed = true
					break
			if not placed:
				var last := BUCKETS.size()
				(out["buckets"] as Array)[last] = int((out["buckets"] as Array)[last]) + 1
				if is_readable:
					(out["readable_buckets"] as Array)[last] = int((out["readable_buckets"] as Array)[last]) + 1
	return out


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	_scene = scene
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 8:
		await physics_frame
	var space := scene.get_world_3d().direct_space_state
	var paths := scene.get_node("FishPaths")

	var emitters: Array = []
	for route in paths.get_children():
		var emitter: Node = route.get_node_or_null("Emitter")
		if emitter != null:
			emitters.append(emitter)

	var probe_shape := SphereShape3D.new()
	probe_shape.radius = 0.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe_shape
	query.collision_mask = 1

	# ---- 机位 ----
	# ⚠️ 机位**不能写死坐标**：写死的点可能落在墙里（`_probe_fish_column.gd` 第一版
	# 就踩过 —— 相机在墙里时遮挡会让近处的鱼整个消失，读数不可信）。
	# 所以每个机位都从期望点出发螺旋搜索到真正开阔的位置，并把实际落点打印出来。
	#
	# ⚠️ 机位必须与 `_probe_fish_schools.gd` 的 `player_views` **逐台相同**（连名字）：
	# 两边各用一套机位时「模型报 N 条」与「实拍只看得见几条」根本不是同一台，谁也证伪不了谁。
	#
	# ⚠️⚠️ 朝向也是求解出来的，不能拍脑袋写：这批机位原本有一台「平视北」，
	# 朝 -Z 的建筑射线在 14.5 m 处撞墙，12 圈螺旋外扩都找不到通畅视线。
	# 逐 15° 扫一圈方位角后，(18,-8,40) 只有 **yaw 45（东北）/ 285 / 300** 通畅，
	# 所以改朝东北 —— 与已有的「平视西」夹角 135°，不重复。
	var views: Array = [
		["street_north", Vector3(18.0, -8.0, 40.0), Vector3(0.7071, 0.05, -0.7071)],
		["street_west", Vector3(18.0, -8.0, 40.0), Vector3(-1.0, 0.05, 0.0)],
		["street_lookup", Vector3(18.0, -8.0, 40.0), Vector3(0.0, 1.0, -1.0)],
		["over_street", Vector3(0.0, -6.0, 30.0), Vector3(0.0, 0.0, -1.0)],
		["over_street_lookup", Vector3(0.0, -6.0, 30.0), Vector3(0.0, 1.0, -0.4)],
		["dive_level", Vector3(0.0, 20.0, 0.0), Vector3(1.0, 0.0, 0.0)],
		["dive_down", Vector3(0.0, 20.0, 0.0), Vector3(0.3, -1.0, 0.2)],
	]

	print("[visible] 可见性模型：像素 ≥ %.1f px 且对比度（雾透过率）≥ %.2f" % [MIN_PIXELS, MIN_CONTRAST])
	print("[visible] 视野 %.0f°（`dive_runtime_controller.gd` 的 FOV），屏幕 %d×%d px" % [
		FOV_DEG, int(SCREEN_H * ASPECT), int(SCREEN_H)])
	print("")
	print("[visible] 参考：玩家机位下 0.24 m 的鱼 —— 10 m %.1f px / 30 m %.1f px / 60 m %.1f px；"
		% [_pixels(0.24, 10.0), _pixels(0.24, 30.0), _pixels(0.24, 60.0)])
	print("[visible] 参考：海床机位的雾透过率 —— 10 m %.0f%% / 30 m %.0f%% / 60 m %.0f%% / 100 m %.0f%%"
		% [100.0 * _transmittance(10.0, 110.0), 100.0 * _transmittance(30.0, 110.0),
			100.0 * _transmittance(60.0, 110.0), 100.0 * _transmittance(100.0, 110.0)])
	print("")
	print("[visible] ===== 各机位：视锥内 → 够大够清楚 → 没被挡住 = 看得见 → 读得出是鱼 =====")
	print("[visible] 门槛：看得见 = ≥ %.1f px 且对比 ≥ %.2f；读得出 = ≥ %.0f px 且对比 ≥ %.2f（从实拍反推）" % [
		MIN_PIXELS, MIN_CONTRAST, READABLE_PIXELS, READABLE_CONTRAST])
	print("[visible] 分档 0-10 / 10-20 / 20-30 / 30-40 / 40-60 / 60+ m；占用率 = 144 格里至少有一条鱼的格子占比")
	for view in views:
		var label: String = view[0]
		var wanted: Vector3 = view[1]
		var aim: Vector3 = (view[2] as Vector3).normalized()
		var eye := _clear_eye(space, query, wanted, aim)
		# ⚠️ 找不到合格机位时**不能退回 wanted 硬算** —— 那正是废读数的来源
		# （`_probe_fish_schools.gd` 的 `player_street` 实拍整张是巨藻叶片）。
		if is_inf(eye.x):
			print("[visible] %-22s ⚠️ 找不到合格机位（净空 / 视线 / 巨藻三项都过不了）→ 读数作废" % label)
			continue
		var moved := eye.distance_to(wanted)
		var cam := Transform3D(Basis.looking_at(aim, Vector3.UP), eye)
		var result := _count_view(emitters, cam, space, FOV_DEG, SCREEN_H)
		var cells: Dictionary = result["cells"]
		var readable_cells: Dictionary = result["readable_cells"]
		var buckets: Array = result["buckets"]
		var readable_buckets: Array = result["readable_buckets"]
		print("[visible] %-22s 视锥内 %4d → 够大够清楚 %4d → 看得见 %4d → 读得出 %4d" % [
			label, int(result["in_frustum"]), int(result["big_enough"]),
			int(result["visible"]), int(result["readable"])])
		print("[visible]     读得出分档 [%3d / %3d / %3d / %3d / %3d / %3d]  占用率 %5.1f%%（%d / %d 格）  看得见占用率 %5.1f%%  机位 %s%s" % [
			int(readable_buckets[0]), int(readable_buckets[1]), int(readable_buckets[2]),
			int(readable_buckets[3]), int(readable_buckets[4]), int(readable_buckets[5]),
			100.0 * float(readable_cells.size()) / float(GRID_X * GRID_Y), readable_cells.size(), GRID_X * GRID_Y,
			100.0 * float(cells.size()) / float(GRID_X * GRID_Y),
			str(eye),
			"（从 %s 挪开 %.1f m）" % [str(wanted), moved] if moved > 0.01 else ""])
		var by_route: Dictionary = result["by_route"]
		if not by_route.is_empty():
			var parts := PackedStringArray()
			for key: String in by_route:
				parts.append("%s %d" % [key, int(by_route[key])])
			parts.sort()
			print("[visible]     贡献：", "  ".join(parts))
		var nearest := float(result.get("nearest_block", INF))
		if int(result["occluded"]) > 0:
			print("[visible]     建筑挡 %d 条，最近的遮挡物离相机 %.1f m%s" % [
				int(result["occluded"]), nearest,
				"  ⚠️ 贴脸挡（< 1.5 m）→ 这个机位不合格，读数作废" if nearest < 1.5 else ""])
		var kelp_blocked := int(result.get("kelp_blocked", 0))
		if kelp_blocked > 0:
			print("[visible]     巨藻挡 %d 条（巨藻没有碰撞体，射线查不出；这一步是补的）" % kelp_blocked)

	# ---- 与实拍对照：同一套机位 / 视野 / 分辨率，验证这个可见性模型可不可信 ----
	#
	# ⚠️⚠️ 这一段是本探针的**自我校验**，不能省：可见性模型是算出来的，
	# 算出来的东西必须先对上一张真图，否则后面拿它做判据就是自说自话。
	# 实拍来自 `tools/_probe_fish_schools.gd` 的 `player_views` —— 两边**逐台同名同参数**
	# （机位、aim、fov 74、1280×720），所以这里对的就是上面那 7 台本身，
	# 实拍文件名是 `player_<机位名>.png`。
	#
	# ⚠️ 2026-12-11 第六轮之前这一段对的是另外三台旧机位（`_nw` / `_midwater` / `_shallow`，
	# fov 55），与上面的 7 台不是一回事 —— 那时的「同量级」是拿两套口径凑出来的，不算校验。
	print("")
	print("[visible] ===== 与实拍对照（同一批机位，逐台同名）=====")
	print("[visible] 实拍文件：outputs/_probe_fish_schools/player_<机位名>.png")
	print("[visible] ⚠️ 肉眼数出的条数（2026-12-11 round8，1280×720）：")
	print("[visible]    street_west 数十条（散布，非聚团）；over_street ≈ 8 条；")
	print("[visible]    street_lookup 几乎看不到 —— 模型与肉眼同量级才算可信。")
	quit(0)


## 从 `wanted` 出发找一个真正开阔的机位。
## ⚠️ 只查「半径 0.6 m 的球不碰碰撞体」**不够** —— `_probe_fish_schools.gd` 的
## `player_lookup` 就是这么过的，实拍却整张是暗墙：视线朝上会立刻撞楼板。
## 所以还要沿 `aim` 打一条 30 m 的射线，被挡就继续螺旋外扩。
func _clear_eye(
	space: PhysicsDirectSpaceState3D,
	query: PhysicsShapeQueryParameters3D,
	wanted: Vector3,
	aim: Vector3
) -> Vector3:
	if _eye_ok(space, query, wanted, aim):
		return wanted
	for ring in range(1, 13):
		var distance := float(ring)
		for step in 12:
			var angle := TAU * float(step) / 12.0
			var candidate := wanted + Vector3(cos(angle), 0.0, sin(angle)) * distance
			if _eye_ok(space, query, candidate, aim):
				return candidate
	return Vector3(INF, INF, INF)


func _eye_ok(
	space: PhysicsDirectSpaceState3D,
	query: PhysicsShapeQueryParameters3D,
	point: Vector3,
	aim: Vector3
) -> bool:
	query.transform = Transform3D(Basis.IDENTITY, point)
	if not space.intersect_shape(query, 1).is_empty():
		return false
	var ray := PhysicsRayQueryParameters3D.create(point, point + aim * 30.0, 1)
	if not space.intersect_ray(ray).is_empty():
		return false
	# ⚠️ 机位自己的视线也不能穿过巨藻丛 —— 射线查不出（巨藻没有碰撞体）。
	return _kelp_free(point, point + aim * 30.0)


## 线段是否不碰任何巨藻丛（竖直圆柱）。
func _kelp_free(from: Vector3, to: Vector3) -> bool:
	for kelp in _kelp_columns():
		var centre: Vector3 = kelp[0]
		var radius: float = kelp[1]
		var bottom: float = kelp[3]
		var top: float = kelp[2]
		var d := Vector2(to.x - from.x, to.z - from.z)
		var f := Vector2(from.x - centre.x, from.z - centre.z)
		var a := d.dot(d)
		if a < 0.000001:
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
		var y0 := lerpf(from.y, to.y, t0)
		var y1 := lerpf(from.y, to.y, t1)
		if maxf(y0, y1) >= bottom and minf(y0, y1) <= top:
			return false
	return true


## 巨藻丛的「圆柱」近似：`[丛心, 半径, 顶端高度, 底端高度]`。
## ⚠️ 只能读 `_plant_positions`（headless 下 MultiMesh 读回恒等），而且巨藻**没有碰撞体**。
## ⚠️ 半径要**加半片叶子宽**：`width_ratio = 0.26`、株高最大 32 m → 叶片宽 8.3 m。
func _kelp_columns() -> Array:
	if not _kelp_cache.is_empty():
		return _kelp_cache
	if _scene == null:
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
