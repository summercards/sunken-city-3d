extends SceneTree
## 量「从玩家真实机位看出去，鱼在画面里怎么分布」—— 第四轮收尾的判据。
##
## ⚠️ 为什么要这支探针：`_probe_fish_schools.gd` 的近景机位是「相机距焦点鱼 4 m」，
## 那是**验收鱼模型本身**的机位（看鱼身、看朝向、看 LOD），不是玩家看水体的机位。
## 参考图 C（用户 2026-12-11）是**从海藻林里向上仰视**：上百条小鱼极度松散地
## 散布在整个水体里，前后层叠交错。用 4 m 近景去量「多不多」，问错了问题 ——
## 4 m 内本来就只有一群鱼。
##
## 本探针量两件事：
##   1. 全部路线的 y 区间 / 条数 / 群数 —— 鱼到底分布在哪几层水；
##   2. 从若干**玩家真实机位**看出去，画面里有几条鱼、按距离怎么分档。
##
## 视野角取 **74°**（用户参考图 HUD 上显示的「视野 74°」，Godot 的 `fov` 是竖直视角）。
##
## 用法：Godot --headless --path godot --script res://tools/_probe_fish_column.gd

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const FREEZE_TIME := 3.7
## 视野（竖直）。来自用户参考图 HUD 的「视野 74°」。
const FOV_DEG := 74.0
const ASPECT := 16.0 / 9.0
const NEAR := 0.3
## 距离分档（米）。用来读「前后层叠交错」—— 参考图里鱼是分层的，不是全挤在同一深度。
const BUCKETS: Array[float] = [10.0, 30.0, 60.0, 120.0]


func _init() -> void:
	call_deferred("run")


## 视野里一条鱼的判定：相机空间里 -Z 是前方。
## 返回该鱼的深度（> 0 且在视锥内才返回，否则 -1）。
func _depth_in_view(cam_xform: Transform3D, point: Vector3) -> float:
	var local := cam_xform.affine_inverse() * point
	var depth := -local.z
	if depth <= NEAR:
		return -1.0
	var half_v := tan(deg_to_rad(FOV_DEG) * 0.5)
	var half_h := half_v * ASPECT
	if absf(local.y) > depth * half_v:
		return -1.0
	if absf(local.x) > depth * half_h:
		return -1.0
	return depth


## 一台机位看出去的鱼数与分档。返回 [总数, 各档数...]。
##
## ⚠️ 数组长度必须是 `1 + BUCKETS.size() + 1`（总数 + 各档 + 落在最后一档之外的）。
## 第一版写成 5 个元素，`out[BUCKETS.size() + 1]` 直接越界 —— 报错让协程中断、
## 进程不退，表现为 exit 137 + stdout 空（跑满超时），不是「探针慢」。
func _count_view(emitters: Array, cam_xform: Transform3D) -> Array:
	var out: Array = [0]
	for _i in BUCKETS.size() + 1:
		out.append(0)
	for emitter: Node in emitters:
		var positions: PackedVector3Array = emitter.call("agent_world_positions", FREEZE_TIME)
		var world_xform: Transform3D = emitter.global_transform
		for p in positions:
			var depth := _depth_in_view(cam_xform, world_xform * p)
			if depth < 0.0:
				continue
			out[0] = int(out[0]) + 1
			# ⚠️ GDScript 没有 `for ... else`：默认落在最后一档要用布尔标记。
			var placed := false
			for b in BUCKETS.size():
				if depth < BUCKETS[b]:
					out[b + 1] = int(out[b + 1]) + 1
					placed = true
					break
			if not placed:
				out[BUCKETS.size() + 1] = int(out[BUCKETS.size() + 1]) + 1
	return out


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 8:
		await physics_frame
	var space := scene.get_world_3d().direct_space_state
	var paths := scene.get_node("FishPaths")

	var emitters: Array = []
	var total := 0
	print("[column] ===== 路线分布（鱼在哪几层水）=====")
	for route in paths.get_children():
		var emitter: Node = route.get_node_or_null("Emitter")
		if emitter == null:
			continue
		emitters.append(emitter)
		var stats: Dictionary = emitter.call("statistics")
		var count := int(stats["count"])
		total += count
		var positions: PackedVector3Array = emitter.call("agent_world_positions", FREEZE_TIME)
		var y_min := INF
		var y_max := -INF
		for p in positions:
			var world: Vector3 = emitter.global_transform * p
			y_min = minf(y_min, world.y)
			y_max = maxf(y_max, world.y)
		print("[column] %-14s %4d 条 %3d 群  长 %6.1f m  y %6.1f..%6.1f" % [
			route.name, count, int(stats["school_count"]), float(stats["path_length"]), y_min, y_max])
	print("[column] 合计 %d 条 / %d 条路线" % [total, emitters.size()])

	# ---- 玩家真实机位 ----
	# 参考图 C 的构图：从海藻林里向上仰视。家园海底在 y ≈ -18，巨藻 20–32 m 高，
	# 所以「站在海床仰视」= 相机在 y -16 附近、视线朝上。
	#
	# ⚠️⚠️ 机位**不能写死坐标**：第一版把仰视机位写成 (0, -16, 0)，探针自己报
	# 「⚠️机位在碰撞体内」—— 相机在墙里时读数不可信（遮挡会让近处的鱼整个消失，
	# 于是 10–30 m 档读成 0）。所以每个机位都从期望点出发，**螺旋搜索到真正开阔的位置**
	# 再摆相机，并把实际落点打印出来。
	var probe_shape := SphereShape3D.new()
	probe_shape.radius = 0.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe_shape
	query.collision_mask = 1

	var views: Array = [
		["海床仰视（参考图 C 构图）", Vector3(0.0, -16.0, 0.0), Vector3(0.0, 1.0, 0.15)],
		["海床仰视 · 偏西北", Vector3(-30.0, -16.0, -20.0), Vector3(-0.2, 1.0, 0.1)],
		["海床平视 · 街心", Vector3(0.0, -14.0, 0.0), Vector3(0.0, 0.25, -1.0)],
		["阳光房基座下望", Vector3(0.0, 44.0, 0.0), Vector3(0.0, -1.0, 0.1)],
		["中层平视", Vector3(0.0, 60.0, 0.0), Vector3(1.0, 0.1, 0.0)],
		["浅层平视", Vector3(0.0, 80.0, 0.0), Vector3(1.0, 0.0, 0.0)],
	]
	print("")
	print("[column] ===== 各机位视野内的鱼（视野 %.0f°，%s）=====" % [FOV_DEG, "分档 0-10 / 10-30 / 30-60 / 60-120 / 120+ m"])
	for view in views:
		var label: String = view[0]
		var wanted: Vector3 = view[1]
		var aim: Vector3 = view[2]
		var eye := _clear_eye(space, query, wanted)
		var moved := eye.distance_to(wanted)
		var cam := Transform3D(Basis.looking_at(aim.normalized(), Vector3.UP), eye)
		var result := _count_view(emitters, cam)
		print("[column] %-26s %4d 条  [%3d / %3d / %3d / %3d / %3d]  机位 %s%s" % [
			label, int(result[0]), int(result[1]), int(result[2]), int(result[3]),
			int(result[4]), int(result[5]), str(eye),
			"（从 %s 挪开 %.1f m）" % [str(wanted), moved] if moved > 0.01 else ""])
	quit(0)


## 从 `wanted` 出发找一个真正开阔的机位（半径 0.6 m 的球不碰任何碰撞体）。
## 逐圈螺旋外扩（每圈 12 个方向），最多外扩 12 m。找不到就返回 `wanted`
## 并由调用方打印 —— 那种情况下的读数不可信。
func _clear_eye(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D, wanted: Vector3) -> Vector3:
	query.transform = Transform3D(Basis.IDENTITY, wanted)
	if space.intersect_shape(query, 1).is_empty():
		return wanted
	for ring in range(1, 13):
		var distance := float(ring)
		for step in 12:
			var angle := TAU * float(step) / 12.0
			var candidate := wanted + Vector3(cos(angle), 0.0, sin(angle)) * distance
			query.transform = Transform3D(Basis.IDENTITY, candidate)
			if space.intersect_shape(query, 1).is_empty():
				return candidate
	return wanted
