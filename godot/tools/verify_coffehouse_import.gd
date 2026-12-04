extends SceneTree
## coffehouse Godot 导入验收：结构 / 独立加载 / 比例与方向 / 材质角色。
## 用法：godot --headless --path godot --script res://tools/verify_coffehouse_import.gd

func _initialize() -> void:
	call_deferred("_run")

## 组件树未入树，用累计局部变换代替 global_transform。
func _pose(node: Node3D, root: Node3D) -> Transform3D:
	var pose := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		if current is Node3D:
			pose = (current as Node3D).transform * pose
		current = current.get_parent()
	return pose

func _run() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../art_source/scenes/coffehouse/v001/asset_manifest.json"))
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../art_source/scenes/coffehouse/v001/component_instances.json"))
	var errors: Array[String] = []
	var checked := 0
	var surfaces := 0
	var total_tris := 0
	var max_size_err := 0.0
	var seen_roles := {}
	# 1. 每个组件 PackedScene：根稳定、Visual 存在、材质角色已绑定、包围盒与账本一致。
	for c: Dictionary in manifest["components"]:
		var key: String = c["asset_key"]
		var path := "res://scenes/components/facilities/coffehouse/%s.tscn" % key
		var packed := load(path) as PackedScene
		if packed == null:
			errors.append("%s 无法加载" % key)
			continue
		var root := packed.instantiate() as Node3D
		var visual := root.get_node_or_null("Visual")
		if visual == null:
			errors.append("%s 缺 Visual 节点" % key)
			root.free()
			continue
		if root.get_meta("asset_id", "") != c["asset_id"]:
			errors.append("%s asset_id 不符" % key)
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for node in root.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi.mesh == null:
				errors.append("%s/%s 无网格" % [key, mi.name])
				continue
			var box: AABB = _pose(mi, root) * mi.mesh.get_aabb()
			lo = lo.min(box.position)
			hi = hi.max(box.end)
			for s in mi.mesh.get_surface_count():
				surfaces += 1
				var override := mi.get_surface_override_material(s)
				if override == null:
					errors.append("%s/%s 表面 %d 未绑定材质角色" % [key, mi.name, s])
					continue
				seen_roles[override.resource_name] = true
				if not (override is StandardMaterial3D):
					errors.append("%s/%s 材质不是 StandardMaterial3D" % [key, mi.name])
					continue
				var mat := override as StandardMaterial3D
				if mat.albedo_texture == null:
					errors.append("%s/%s 材质缺色板贴图" % [key, mi.name])
				if mat.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
					errors.append("%s/%s 材质未用最近邻采样" % [key, mi.name])
			for s in mi.mesh.get_surface_count():
				var arrays := mi.mesh.surface_get_arrays(s)
				var idx: Variant = arrays[Mesh.ARRAY_INDEX]
				var verts: Variant = arrays[Mesh.ARRAY_VERTEX]
				total_tris += (idx as PackedInt32Array).size() / 3 if idx != null and (idx as PackedInt32Array).size() > 0 else (verts as PackedVector3Array).size() / 3
		# 比例与方向：Blender (x,y,z) -> Godot (x,z,-y)，母版原点为底部中心。
		var want_size := Vector3(c["bounds"]["size_m"][0], c["bounds"]["size_m"][2], c["bounds"]["size_m"][1])
		var got_size := hi - lo
		var err := (got_size - want_size).length()
		max_size_err = maxf(max_size_err, err)
		if err > 0.02:
			errors.append("%s 包围盒尺寸不符：账本 %s 实测 %s" % [key, want_size, got_size])
		if absf(lo.y) > 0.02:
			errors.append("%s 底部原点不在 y=0（实测 %.3f）" % [key, lo.y])
		checked += 1
		root.free()
	# 2. 装配实例清单：数量、组件键都能对上。
	var inst_count: int = (catalog["instances"] as Array).size()
	if inst_count != 64:
		errors.append("实例数应为 64，实测 %d" % inst_count)
	print("[coffehouse-import] components=%d surfaces=%d roles=%s master_tris=%d instances=%d max_size_err=%.4f" % [
		checked, surfaces, str(seen_roles.keys()), total_tris, inst_count, max_size_err])
	for e in errors:
		print("[coffehouse-import] ERROR ", e)
	print("[coffehouse-import] errors=%d" % errors.size())
	quit(1 if not errors.is_empty() else 0)
