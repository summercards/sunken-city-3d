extends SceneTree
## 对**当前**碰撞体重新扫掠全部鱼群路线。
##
## ⚠️ 为什么要重扫：最初定路线时的扫掠是在 headless 下做的，而 headless 下
## MultiMesh 读回恒等 → 阳光房基座碰撞体丢光旋转/缩放（见 sunroom_region_collision.gd）。
## 也就是说**当初验证路线的碰撞体和游戏里不是同一套**。修好之后必须重扫。
const PATH := "res://scenes/underwater/sunroom_region.tscn"
const STEP := 0.5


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
	var paths := scene.get_node("FishPaths")

	var all_clear := true
	for route in paths.get_children():
		var path := route as Path3D
		var emitter: Node = route.get_node_or_null("Emitter")
		if path == null or emitter == null or path.curve == null:
			continue
		var curve: Curve3D = path.curve
		var length := curve.get_baked_length()
		var half_width := float(emitter.get("spread_width"))
		var offset: Vector3 = emitter.get("center_offset")

		# 中心线扫掠：半径 = 横向半宽 + 鱼身余量。
		var line_shape := SphereShape3D.new()
		line_shape.radius = half_width + 0.6
		var line_query := PhysicsShapeQueryParameters3D.new()
		line_query.shape = line_shape
		line_query.collision_mask = 1

		# 逐点查鱼身是否真的撞进去（半径 0.2 m）。
		var body_shape := SphereShape3D.new()
		body_shape.radius = 0.2
		var body_query := PhysicsShapeQueryParameters3D.new()
		body_query.shape = body_shape
		body_query.collision_mask = 1

		var blocked: Array[float] = []
		var body_blocked: Array[float] = []
		var steps := int(length / STEP)
		var y_min := INF
		var y_max := -INF
		for i in steps + 1:
			var along := length * float(i) / float(steps)
			var world := path.to_global(curve.sample_baked(along, true) + offset)
			y_min = minf(y_min, world.y)
			y_max = maxf(y_max, world.y)
			line_query.transform = Transform3D(Basis.IDENTITY, world)
			if not space.intersect_shape(line_query, 1).is_empty():
				blocked.append(along)
			body_query.transform = Transform3D(Basis.IDENTITY, world)
			if not space.intersect_shape(body_query, 1).is_empty():
				body_blocked.append(along)

		var status := "全程通畅"
		if not blocked.is_empty():
			status = "阻挡 %d 处（首个弧长 %.1f m，位置 %s）" % [
				blocked.size(), blocked[0], str(path.to_global(curve.sample_baked(blocked[0], true) + offset))]
			all_clear = false
		elif not body_blocked.is_empty():
			status = "中心线擦边 %d 处（首个弧长 %.1f m）" % [body_blocked.size(), body_blocked[0]]
		print("[sweep] %-14s 长 %6.1f m  扫掠半径 %.1f  y=%.1f..%.1f  %s" % [
			route.name, length, line_shape.radius, y_min, y_max, status])
		if not blocked.is_empty():
			# 打印被挡段的范围，方便定改哪几个控制点。
			var first := blocked[0]
			var last := blocked[0]
			for value in blocked:
				if value - last > 1.0:
					print("[sweep]     被挡段 %.1f..%.1f m  起点=%s 终点=%s" % [
						first, last, str(path.to_global(curve.sample_baked(first, true) + offset)), str(path.to_global(curve.sample_baked(last, true) + offset))])
					first = value
				last = value
			print("[sweep]     被挡段 %.1f..%.1f m  起点=%s 终点=%s" % [
				first, last, str(path.to_global(curve.sample_baked(first, true) + offset)), str(path.to_global(curve.sample_baked(last, true) + offset))])
	print("[sweep] 全部中心线通畅 = ", all_clear)
	quit(0 if all_clear else 1)
