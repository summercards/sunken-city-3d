extends SceneTree
## 临时：查 BaseFootingGrove 的中心射线**法线**。
## 验收探针显示 floor_y=nan 且筛沙外/筛沙埋都是 0 —— 说明 rebuild() 从没跑到株位循环，
## 卡在 `_ground_at` 返回 {}。而裸射线明明打中 solar_base y=-21.9782。
## 两者只差 `normal.y < 0.85` 这一条拒绝，所以把法线打出来看。
const PATH := "res://scenes/underwater/sunroom_region.tscn"


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for frame in 12:
		await physics_frame
	var space := scene.get_world_3d().direct_space_state
	var patch := scene.get_node_or_null("SeaweedLayout/BaseFootingGrove") as Node3D
	var center: Vector3 = patch.get("center")
	var origin: Vector3 = patch.global_transform * center
	var probe_up: float = patch.get("probe_up")
	var probe_down: float = patch.get("probe_down")
	print("[normal] origin=%s probe_up=%.2f probe_down=%.2f" % [str(origin), probe_up, probe_down])
	print("[normal] 起点 y=%.4f 终点 y=%.4f" % [origin.y + probe_up, origin.y - probe_down])

	# 1) 逐条射线：一次只打一层，看每一层是什么、什么法线。
	var y := origin.y + probe_up
	for step in 8:
		var query := PhysicsRayQueryParameters3D.create(
			Vector3(origin.x, y, origin.z), Vector3(origin.x, origin.y - probe_down, origin.z), 1)
		query.collide_with_bodies = true
		query.collide_with_areas = false
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			print("[normal]   #%d 从 y=%.4f 往下：打空" % [step, y])
			break
		var body := hit["collider"] as Node
		var position: Vector3 = hit["position"]
		var normal: Vector3 = hit["normal"]
		print("[normal]   #%d 从 y=%.4f 往下：y=%.4f role=%s normal=(%.3f, %.3f, %.3f) normal.y=%.3f %s" % [
			step, y, position.y,
			str(body.get_meta("collision_role", "-")) if body != null else "?",
			normal.x, normal.y, normal.z, normal.y,
			"拒绝" if normal.y < 0.85 else "接受"])
		y = position.y - 0.01

	# 2) 直接问种植器：它的 _ground_at 返回什么。
	var ground: Dictionary = patch.call("_ground_at", space, origin, probe_up, probe_down)
	print("[normal] _ground_at -> %s" % ("空（被拒）" if ground.is_empty() else "y=%.4f" % (ground["position"] as Vector3).y))

	# 3) 同一坐标但从更低处起步（跳过 solar_base 顶面），看街面那一层。
	var low := Vector3(origin.x, origin.y, origin.z)
	var low_query := PhysicsRayQueryParameters3D.create(low, low - Vector3(0.0, probe_down, 0.0), 1)
	var low_hit := space.intersect_ray(low_query)
	if low_hit.is_empty():
		print("[normal] 从 origin 自身往下：打空")
	else:
		var low_body := low_hit["collider"] as Node
		var low_normal: Vector3 = low_hit["normal"]
		print("[normal] 从 origin 自身往下：y=%.4f role=%s normal.y=%.3f" % [
			(low_hit["position"] as Vector3).y,
			str(low_body.get_meta("collision_role", "-")) if low_body != null else "?",
			low_normal.y])

	# 4) solar_base 的世界 AABB，看这丛到底是不是整片落在基座里。
	for path in ["ExistingModels/SolarCabinBase", "ExistingModels/SolarCabinBase2"]:
		var base := scene.get_node_or_null(path) as Node3D
		if base == null:
			print("[normal] %s 不存在" % path)
			continue
		var box := AABB()
		var first := true
		var stack: Array[Node] = [base]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
				var b: AABB = (node as MeshInstance3D).global_transform * (node as MeshInstance3D).mesh.get_aabb()
				box = b if first else box.merge(b)
				first = false
			for child in node.get_children():
				stack.append(child)
		print("[normal] %s AABB pos=%s end=%s  visible=%s" % [path, str(box.position), str(box.end), str(base.visible)])
		print("[normal]   含 origin？ x:%s z:%s" % [
			str(box.position.x <= origin.x and origin.x <= box.end.x),
			str(box.position.z <= origin.z and origin.z <= box.end.z)])
	quit(0)
