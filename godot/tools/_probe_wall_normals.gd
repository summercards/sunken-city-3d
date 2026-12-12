extends SceneTree
## 实测：水平射线打到城市网格时，`intersect_ray` 返回的法线朝向约定。
##
## 墙面附着要靠「水平射线打到墙面」找株位。沉没城市的碰撞体是
## `ConcavePolygonShape3D` 且 `backface_collision = true`，所以射线**会**打到背面
## （从建筑内部打到外壳）。要把「外立面」和「建筑内部」分开，就必须知道
## 命中背面时返回的法线是正的还是被翻向射线来向的 —— 这个约定不能猜。
##
## 判据设计（探针只负责把事实打出来）：
##   · 从开阔处朝建筑打一条水平射线，记录 normal·dir 的符号；
##   · 再从命中点沿「来向的反方向」退 0.3 m，用一个小球查净空 —— 退回去有空 = 外面，
##     退回去就撞 = 里面。两件事一起看就能确定约定。
##
## ⚠️ **留档，不删**。结论（427/427 恒迎着射线，**法线分不出外墙和内墙**）被
## `seaweed_patch.gd`、`seaweed_layout.tscn`、spec 与 `_probe_wall_sites.gd` 引用 ——
## 删掉会把这些注释变成死引用。改碰撞体设置后要重跑它复核。

const PATH := "res://scenes/underwater/sunroom_region.tscn"


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 8:
		await physics_frame
	var space := scene.get_world_3d().direct_space_state

	var sphere := SphereShape3D.new()
	sphere.radius = 0.2
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = sphere
	probe.collision_mask = 1

	var facing := 0
	var facing_backed_free := 0
	var facing_backed_stuck := 0
	var away := 0
	var away_backed_free := 0
	var away_backed_stuck := 0
	var miss := 0
	var examples := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	for i in 600:
		var angle := rng.randf() * TAU
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var height := rng.randf_range(-21.0, -3.0)
		var start := Vector3(rng.randf_range(-60.0, 60.0), height, rng.randf_range(-60.0, 60.0))
		# 起点自己得在空处，否则测的不是「从外面打过去」。
		probe.transform = Transform3D(Basis.IDENTITY, start)
		if not space.intersect_shape(probe, 1).is_empty():
			continue
		var query := PhysicsRayQueryParameters3D.create(start, start + dir * 30.0, 1)
		query.collide_with_bodies = true
		query.collide_with_areas = false
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			miss += 1
			continue
		var normal: Vector3 = hit["normal"]
		var point: Vector3 = hit["position"]
		# 从命中点沿来向退 0.3 m 查净空：空 = 命中点在物体外面；撞 = 在里面。
		probe.transform = Transform3D(Basis.IDENTITY, point - dir * 0.3)
		var free := space.intersect_shape(probe, 1).is_empty()
		if normal.dot(dir) < 0.0:
			facing += 1
			if free:
				facing_backed_free += 1
			else:
				facing_backed_stuck += 1
		else:
			away += 1
			if free:
				away_backed_free += 1
			else:
				away_backed_stuck += 1
		if examples < 6 and (normal.dot(dir) > 0.0):
			examples += 1
			print("[wall] 样例 normal·dir>0  normal=%s  命中点=%s  退 0.3 m %s" % [
				str(normal.snappedf(0.01)), str(point.snappedf(0.1)),
				"有空（在外面）" if free else "就撞（在里面）"])

	print("[wall] 命中 %d 次（打空 %d 次）" % [facing + away, miss])
	print("[wall] normal·dir < 0（法线迎着射线）：%d 条，其中退回去有空 %d / 就撞 %d"
		% [facing, facing_backed_free, facing_backed_stuck])
	print("[wall] normal·dir > 0（法线背着射线）：%d 条，其中退回去有空 %d / 就撞 %d"
		% [away, away_backed_free, away_backed_stuck])
	quit(0)
