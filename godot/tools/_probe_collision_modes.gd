extends SceneTree
## 临时：对比 headless / 带渲染下区域碰撞体的角色统计与 solar_base 覆盖范围。
##
## 目的：确认「headless 下 BaseFootingGrove 量到 city_road，带渲染量到 solar_base」
## 到底是不是 MultiMesh 读回恒等变换造成的。
## sunny_bloom_visual.gd 把构件全烘成 MultiMeshInstance3D，
## 而 sunroom_region_collision.gd 靠 multi.get_instance_transform(index) 摆碰撞体。
const PATH := "res://scenes/underwater/sunroom_region.tscn"
const CENTER := Vector3(20.0, -22.53, -12.0)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for frame in 6:
		await physics_frame

	print("[cmp] headless=%s" % str(DisplayServer.get_name() == "headless"))

	# 1) 碰撞体角色统计。
	var collision := scene.get_node_or_null("RegionCollision") as Node3D
	if collision == null:
		print("[cmp] RegionCollision 不存在")
		quit(0)
		return
	var stats: Dictionary = collision.get_meta("collision_role_stats", {})
	var roles: Dictionary = stats.get("roles", {})
	var assemblies: Dictionary = stats.get("assemblies", {})
	print("[cmp] roles=%s" % str(roles))
	print("[cmp] assemblies=%s" % str(assemblies))
	print("[cmp] mesh_instances=%s multimesh_instances=%s triangles=%s" % [
		str(stats.get("mesh_instances")), str(stats.get("multimesh_instances")), str(stats.get("triangles"))])

	# 2) solar_base 碰撞体的真实世界包围盒（按三角形算，不是节点 AABB）。
	var box := AABB()
	var first := true
	var base_count := 0
	for body in collision.get_children():
		if not (body is StaticBody3D):
			continue
		if str(body.get_meta("collision_role", "")) != "solar_base":
			continue
		base_count += 1
		var collider := body.get_child(0) as CollisionShape3D
		var shape := collider.shape as ConcavePolygonShape3D
		var faces := shape.get_faces()
		for index in range(0, faces.size(), 3):
			for corner in 3:
				var point: Vector3 = body.global_transform * faces[index + corner]
				if first:
					box = AABB(point, Vector3.ZERO)
					first = false
				else:
					box = box.expand(point)
	print("[cmp] solar_base 碰撞体 %d 个  三角形包围盒 pos=%s end=%s" % [base_count, str(box.position), str(box.end)])
	if not first:
		print("[cmp]   含 (20,-12)？ x:%s z:%s" % [
			str(box.position.x <= CENTER.x and CENTER.x <= box.end.x),
			str(box.position.z <= CENTER.z and CENTER.z <= box.end.z)])

	# 3) MultiMesh 读回是否恒等；有没有 instance_transforms 旁路。
	var identity_count := 0
	var multimesh_count := 0
	var meta_count := 0
	var samples := 0
	var stack: Array[Node] = [scene.get_node("ExistingModels")]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MultiMeshInstance3D:
			var visual := node as MultiMeshInstance3D
			var multi := visual.multimesh
			if multi != null and multi.instance_count > 0:
				multimesh_count += 1
				if visual.has_meta("instance_transforms"):
					meta_count += 1
				var readback: Transform3D = multi.get_instance_transform(0)
				if readback.is_equal_approx(Transform3D.IDENTITY):
					identity_count += 1
				if samples < 6:
					samples += 1
					print("[cmp]   mm %-34s n=%-4d 读回=%s 旁路meta=%s" % [
						str(visual.get_path()).get_slice("/", 2) + "/" + visual.name,
						multi.instance_count,
						"恒等" if readback.is_equal_approx(Transform3D.IDENTITY) else "origin=%s" % str(readback.origin),
						str(visual.has_meta("instance_transforms"))])
		for child in node.get_children():
			stack.append(child)
	print("[cmp] MultiMeshInstance3D %d 个：读回恒等 %d 个，有 instance_transforms 旁路 %d 个" % [
		multimesh_count, identity_count, meta_count])

	# 4) 现有城市网格是 MultiMesh 还是 MeshInstance3D。
	var city := scene.get_node("ExistingModels/SunkenCity")
	var city_mm := city.find_children("*", "MultiMeshInstance3D", true, false).size()
	var city_mi := city.find_children("*", "MeshInstance3D", true, false).size()
	print("[cmp] SunkenCity: MultiMeshInstance3D=%d  MeshInstance3D=%d" % [city_mm, city_mi])
	quit(0)
