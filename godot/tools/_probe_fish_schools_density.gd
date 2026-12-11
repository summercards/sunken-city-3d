extends SceneTree
## 量化「成群度」：每群内部最近邻距离 / 群内最大间距 / 群与群的分离。
##
## ⚠️ 判据来自实拍：改群逻辑之前，最近邻 1.8–6.3 m（5–23 个体长），
## 拍出来是零散几条鱼而不是一群。成群要求**同群最近邻 < 3 个体长**。
const PATH := "res://scenes/underwater/sunroom_region.tscn"
const FREEZE_TIME := 3.7
const BODY_PROBE_RADIUS := 0.2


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
	var shape := SphereShape3D.new()
	shape.radius = BODY_PROBE_RADIUS

	var worst_nn := 0.0
	var worst_nn_ratio := 0.0
	var stuck := 0
	var total := 0
	for route in paths.get_children():
		var emitter: Node = route.get_node_or_null("Emitter")
		if emitter == null:
			continue
		var stats: Dictionary = emitter.call("statistics")
		var body := float(emitter.call("_body_length")) if emitter.get("_body_length") != null else 0.0
		var transforms: Array[Transform3D] = emitter.call("agent_transforms", FREEZE_TIME)
		var schools: PackedInt32Array = emitter.call("agent_schools")
		var agents: Array = emitter.get("_agents")
		var species: Dictionary = preload("res://src/diving/fish_species.gd").get_species(
			String(emitter.get("species")))
		var body_length := float(species["length"])
		var school_count := int(stats["school_count"])

		# 按群分组（只算没淡出的）。
		var members := {}
		for i in mini(transforms.size(), schools.size()):
			if float(emitter.call("_fade", agents[i], FREEZE_TIME)) <= 0.0:
				continue
			var world: Vector3 = emitter.global_transform * transforms[i].origin
			var key := schools[i]
			if not members.has(key):
				members[key] = []
			(members[key] as Array).append(world)

		var route_nn := 0.0
		var route_ratio := 0.0
		var line := ""
		for key in members:
			var points: Array = members[key]
			if points.size() < 2:
				continue
			var nn_sum := 0.0
			var span := 0.0
			for i in points.size():
				var best := INF
				for j in points.size():
					if i == j:
						continue
					best = minf(best, (points[i] as Vector3).distance_to(points[j]))
				nn_sum += best
				for j in range(i + 1, points.size()):
					span = maxf(span, (points[i] as Vector3).distance_to(points[j]))
			var nn := nn_sum / float(points.size())
			route_nn = maxf(route_nn, nn)
			route_ratio = maxf(route_ratio, nn / body_length)
			line += " 群%d(n=%d 近邻%.2fm=%.1f体长 跨度%.1fm)" % [key, points.size(), nn, nn / body_length, span]
		worst_nn = maxf(worst_nn, route_nn)
		worst_nn_ratio = maxf(worst_nn_ratio, route_ratio)

		# 穿模。
		var inside := 0
		for i in mini(transforms.size(), schools.size()):
			if float(emitter.call("_fade", agents[i], FREEZE_TIME)) <= 0.0:
				continue
			var probe := PhysicsShapeQueryParameters3D.new()
			probe.shape = shape
			probe.transform = Transform3D(Basis.IDENTITY, emitter.global_transform * transforms[i].origin)
			probe.collision_mask = 1
			if not space.intersect_shape(probe, 1).is_empty():
				inside += 1
		stuck += inside
		total += transforms.size()
		print("[school] %-14s 体长 %.2f m  %d 群  %s%s" % [
			route.name, body_length, school_count, line,
			"  ⚠️穿模 %d" % inside if inside > 0 else ""])

	print("\n[school] 全场最差群内最近邻 %.2f m = %.1f 体长；穿模 %d / %d 条" % [
		worst_nn, worst_nn_ratio, stuck, total])
	quit(0 if stuck == 0 and worst_nn_ratio < 3.0 else 1)
