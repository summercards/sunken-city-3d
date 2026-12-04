extends SceneTree
## 检查水建筑 005 预制体：节点树、材质覆盖、包围盒。

func _init() -> void:
	call_deferred("run")


func walk(node: Node, path: String, out: Array) -> void:
	var here := str(node.name) if path == "" else path + "/" + str(node.name)
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var over := -1
		if mi.mesh:
			over = 0
			for i in mi.mesh.get_surface_count():
				if mi.get_surface_override_material(i) == null:
					over += 0
				else:
					over += 1
		out.append([here, mi.mesh.get_surface_count() if mi.mesh else -1, over])
	for child in node.get_children():
		walk(child, here, out)


func run() -> void:
	var packed := load("res://scenes/facilities/water_building_005.tscn") as PackedScene
	if packed == null:
		print("[check] load failed")
		quit(1)
		return
	var inst := packed.instantiate()
	root.add_child(inst)
	await process_frame
	var out: Array = []
	walk(inst, "", out)
	print("[check] mesh nodes=%d" % out.size())
	var missing := 0
	for row in out:
		if row[2] < row[1]:
			missing += 1
			if missing <= 8:
				print("[check] 缺材质覆盖: %s (%d/%d)" % [row[0], row[2], row[1]])
	print("[check] 缺覆盖节点数=%d" % missing)

	var aabb := AABB()
	var first := true
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh:
				var box := mi.global_transform * mi.get_aabb()
				if first:
					aabb = box
					first = false
				else:
					aabb = aabb.merge(box)
		stack.append_array(n.get_children())
	print("[check] 世界包围盒 min=%s max=%s" % [aabb.position, aabb.end])
	print("[check] 根节点数量=%d children=%s" % [inst.get_child_count(),
		", ".join(inst.get_children().map(func(c): return str(c.name)))])
	quit(0)
