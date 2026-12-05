extends SceneTree
## coffehouse Godot 导入验收：结构 / 独立加载 / 比例与方向 / 材质角色。
## 由隔离 runner 注入 SEA_SOURCE_ROOT；源资产不需要挂载进 res://。

const Verify = preload("res://tools/verify_coffehouse_scene.gd")
const SOURCE := "art_source/scenes/coffehouse/v002"


func _json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _blender_to_godot(values: Array) -> Vector3:
	return Vector3(values[0], values[2], -float(values[1]))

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
	var source_root := OS.get_environment("SEA_SOURCE_ROOT")
	var source := source_root.path_join(SOURCE)
	var manifest := _json(source.path_join("asset_manifest.json")) if not source_root.is_empty() else {}
	var catalog := _json(source.path_join("component_instances.json")) if not source_root.is_empty() else {}
	var plan := _json(source.path_join("component_plan.json")) if not source_root.is_empty() else {}
	var errors: Array[String] = []
	if manifest.get("version") != "v002" or catalog.get("version") != "v002" or plan.get("version") != "v002":
		print("[coffehouse-import] ERROR SEA_SOURCE_ROOT 必须指向含 v002 源清单及计划的仓库：", source)
		print("[coffehouse-import] errors=1")
		quit(1)
		return
	_check_plan(plan, Verify.layout(), errors)
	var component_keys := {}
	var checked := 0
	var surfaces := 0
	var total_tris := 0
	var max_size_err := 0.0
	var seen_roles := {}
	# 1. 每个组件 PackedScene：根稳定、Visual 存在、材质角色已绑定、包围盒与账本一致。
	for c: Dictionary in manifest["components"]:
		var key: String = c["asset_key"]
		if component_keys.has(key):
			errors.append("重复组件键：" + key)
		component_keys[key] = int(c["instance_count"])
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
		if root.get_meta("asset_id", "") != c["asset_id"] or root.get_meta("asset_version", "") != "v002":
			errors.append("%s asset_id 或 v002 版本不符" % key)
		if not root.transform.is_equal_approx(Transform3D.IDENTITY):
			errors.append("%s 组件根存在额外变换" % key)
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
		var a := _blender_to_godot(c["bounds"]["min_m"])
		var b := _blender_to_godot(c["bounds"]["max_m"])
		if key == "boarding_platform":
			var ramp_plan: Dictionary = plan["layout_revision"]["ramp"]
			if absf((hi.x - lo.x) - float(ramp_plan["platform_width"])) > 0.02:
				errors.append("导入后的低踏台实体宽度与 v002 计划不符")
			var treads := visual.find_children("*boarding*step*tread*", "MeshInstance3D", true, false)
			if treads.size() != int(ramp_plan["step_count"]):
				errors.append("实际导入踏步数与源计划不符：%d" % treads.size())
		var err := maxf(lo.distance_to(a.min(b)), hi.distance_to(a.max(b)))
		max_size_err = maxf(max_size_err, err)
		if err > 0.02:
			errors.append("%s 包围盒轴向或位置不符：误差 %.3f，实测 %s → %s" % [key, err, lo, hi])
		if absf(lo.y) > 0.02:
			errors.append("%s 底部原点不在 y=0（实测 %.3f）" % [key, lo.y])
		checked += 1
		root.free()
	# 2. 源装配实例与实际 Godot 组件实例一一对应。
	var assembly := load(Verify.SCENE) as PackedScene
	if assembly == null:
		errors.append("无法加载实际装配场景")
		for e in errors:
			print("[coffehouse-import] ERROR ", e)
		print("[coffehouse-import] errors=%d" % errors.size())
		quit(1)
		return
	var site := assembly.instantiate() as Node3D
	var visual_root := site.get_node_or_null("Visual")
	var instances: Array = catalog.get("instances", [])
	var counts := {}
	var seen: Dictionary = {}
	for row: Dictionary in instances:
		var key: String = row["asset_key"]
		var name := "%s_%03d" % [key, int(row["instance_index"])]
		if not component_keys.has(key) or seen.has(name):
			errors.append("装配清单有未知组件或重复节点：" + name)
		seen[name] = true
		counts[key] = int(counts.get(key, 0)) + 1
		var matches: Array = visual_root.find_children(name, "Node3D", true, false) if visual_root != null else []
		if matches.size() != 1:
			errors.append("实际装配实例缺失或不唯一：" + name)
			continue
		var pose := _pose(matches[0] as Node3D, site)
		if pose.origin.distance_to(_blender_to_godot(row["position_m"])) > 0.02:
			errors.append("实际装配实例原点与源装配不一致：" + name)
		# Transform3D 的轴方向也属于装配真值。只检查原点会漏掉旋转 90°
		# 的净水设备、墙挂物及其非对称几何。
		var mat: Array = row["matrix_world"]
		var x_axis := _blender_to_godot([mat[0][0], mat[1][0], mat[2][0]])
		var y_axis := _blender_to_godot([mat[0][2], mat[1][2], mat[2][2]])
		var z_axis := -_blender_to_godot([mat[0][1], mat[1][1], mat[2][1]])
		var expected_basis := Basis(x_axis, y_axis, z_axis)
		if not pose.basis.is_equal_approx(expected_basis):
			errors.append("实际装配轴向与源装配不一致：%s 实测 %s 预期 %s" % [name, pose.basis, expected_basis])
	var inst_count := instances.size()
	if inst_count != 64 or counts != component_keys or not site.transform.is_equal_approx(Transform3D.IDENTITY):
		errors.append("实例数量、组件分布或设施根变换不符（实例数 %d）" % inst_count)
	site.free()
	print("[coffehouse-import] components=%d surfaces=%d roles=%s master_tris=%d instances=%d max_size_err=%.4f" % [
		checked, surfaces, str(seen_roles.keys()), total_tris, inst_count, max_size_err])
	for e in errors:
		print("[coffehouse-import] ERROR ", e)
	print("[coffehouse-import] errors=%d" % errors.size())
	quit(1 if not errors.is_empty() else 0)


func _check_plan(plan: Dictionary, data: Dictionary, errors: Array[String]) -> void:
	var spec: Dictionary = plan.get("layout_revision", {})
	var scale: Array = spec.get("assembly_scale_xyz", [])
	var pivot: Array = spec.get("pivot_m", [])
	if scale.size() != 3 or pivot.size() != 3 or not Verify.vec3(scale).is_equal_approx(Vector3(1.68, 2.1, 1.68)) \
			or not Verify.vec3(pivot).is_zero_approx():
		errors.append("v002 源计划没有按指定长宽高比例绕水线原点变换")
	var ramp: Dictionary = data.get("ramp", {})
	if not Verify.has_v002_ramp(data):
		errors.append("缺少 v002 运行时坡道布局")
		return
	var planned: Dictionary = spec["ramp"]
	var zs := Verify.ramp_z(data)
	if not zs.is_equal_approx(Vector3(planned["top_z"], planned["flat_end_z"], planned["foot_z"])) \
			or ramp.get("nav_x", ramp.get("top_x")) != planned.get("nav_x") \
			or ramp.get("physical_x") != planned.get("physical_x") \
			or ramp.get("step_noses", []).size() != int(planned["step_count"]):
		errors.append("运行时坡道位置、宽度或踏步数与 v002 源计划不符")
	if absf(float(data.get("deck_top", INF)) - float(spec["deck_surface_m"])) > 0.001 \
			or absf(float(data.get("platform_top", INF)) - float(spec["platform_surface_m"])) > 0.001 \
			or absf(float(data.get("dock_center_x", INF)) - float(planned["center_x"])) > 0.001 \
			or absf(float(data.get("dock_outer_z", INF)) - float(planned["platform_outer_z"])) > 0.03:
		errors.append("甲板、低踏台或低踏台外沿与 v002 源计划不符")
	var seats: Array = data.get("seats", [])
	var seat_plan: Dictionary = spec["seat"]
	if seats.size() != 4 or data.get("barista_local_godot") != spec.get("barista_local_godot"):
		errors.append("运行时座位数量或咖啡师站点与计划不符")
	for seat: Dictionary in seats:
		var anchor: Array = seat["seat_local"]
		if absf(float(anchor[2]) + float(seat_plan["stool_center_blender_y"])) > 0.02:
			errors.append("吧凳中心线与 v002 源计划不符：" + str(seat["index"]))
