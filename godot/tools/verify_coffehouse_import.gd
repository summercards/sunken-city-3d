extends SceneTree
## coffehouse Godot 导入验收：结构 / 独立加载 / 比例与方向 / 材质角色。
## 由隔离 runner 注入 SEA_SOURCE_ROOT；源资产不需要挂载进 res://。

const Verify = preload("res://tools/verify_coffehouse_scene.gd")
const SOURCE := "art_source/scenes/coffehouse"
const HULL_BASE := "res://assets/models/facilities/coffehouse/hull_shell/v002/hull_shell.glb"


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
	var assembly := load(Verify.SCENE) as PackedScene
	if assembly == null:
		print("[coffehouse-import] ERROR 无法加载实际装配场景")
		print("[coffehouse-import] errors=1")
		quit(1)
		return
	var site := assembly.instantiate() as Node3D
	var version := str(site.get_meta("asset_version", ""))
	var source_root := OS.get_environment("SEA_SOURCE_ROOT")
	var source := source_root.path_join(SOURCE).path_join(version)
	var manifest := _json(source.path_join("asset_manifest.json")) if not source_root.is_empty() else {}
	var catalog := _json(source.path_join("component_instances.json")) if not source_root.is_empty() else {}
	var plan := _json(source.path_join("component_plan.json")) if not source_root.is_empty() else {}
	var release := _json(source.path_join("export/%s/runtime_export_manifest.json" % version)) if not source_root.is_empty() else {}
	var errors: Array[String] = []
	if version.is_empty() or manifest.get("version") != version or catalog.get("version") != version \
			or plan.get("version") != version or release.get("components", []).size() != 50:
		print("[coffehouse-import] ERROR 缺少与正式装配版本对应的源和运行清单：", source)
		print("[coffehouse-import] errors=1")
		site.free()
		quit(1)
		return
	var data := Verify.layout()
	if site.get_meta("layout_version", version) != data.get("version") \
			or release.get("layout_version", version) != data.get("version"):
		errors.append("运行清单、场景和物理布局的版本不一致")
	_check_plan(plan, data, errors)
	var delivery := {}
	for row: Dictionary in release["components"]:
		delivery[row["asset_key"]] = row
	if delivery.size() != 50:
		errors.append("运行清单组件键必须唯一")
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
		var exported: Dictionary = delivery.get(key, {})
		var model_path := "res://" + str(exported.get("runtime_path", "")).trim_prefix("godot/")
		if str(exported.get("prefab", "")) != "godot/" + path.trim_prefix("res://") \
				or FileAccess.get_sha256(path) != exported.get("prefab_sha256", "") \
				or FileAccess.get_sha256(model_path) != exported.get("glb_sha256", ""):
			errors.append("逐件运行清单路径或哈希不符：" + key)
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
		if root.get_meta("asset_id", "") != c["asset_id"] or exported.get("asset_id") != c["asset_id"] \
				or root.get_meta("asset_version", "") != exported.get("version") \
				or c.get("package_version", version) != exported.get("version"):
			errors.append("%s 的 AssetID 或分件版本与清单不符" % key)
		if (visual as Node).scene_file_path != model_path:
			errors.append("%s 未实例化清单所列的实际 GLB" % key)
		if key == "hull_shell" and version == "v003":
			_check_hull_recolor(visual, plan["palette_revision"]["targets"],
				_json(source_root.path_join(str(plan["palette"]).get_basename() + ".json")), errors)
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
	if FileAccess.get_sha256(Verify.SCENE) != release["runtime_scene"].get("sha256", ""):
		errors.append("正式总成与运行清单的哈希不符")
	var visual_root := site.get_node_or_null("Visual")
	var instances: Array = catalog.get("instances", [])
	# By user request the two pergola cloth swags were taken off the café in
	# runtime; the v003 source keeps the component, the scene has 63 instances.
	var removed: Dictionary = {"pergola_canopy_018": true}
	for name: String in removed:
		var gone: Array = visual_root.find_children(name, "Node3D", true, false) if visual_root != null else []
		if gone.size() != 0:
			errors.append("运行态已移除实例仍出现在正式装配：" + name)
	var counts := {}
	var seen: Dictionary = {}
	for row: Dictionary in instances:
		var key: String = row["asset_key"]
		var name := "%s_%03d" % [key, int(row["instance_index"])]
		if not component_keys.has(key) or seen.has(name):
			errors.append("装配清单有未知组件或重复节点：" + name)
		seen[name] = true
		counts[key] = int(counts.get(key, 0)) + 1
		if removed.has(name):
			continue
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
	var runtime_count := inst_count - removed.size()
	if inst_count != 64 or runtime_count != 63 or counts != component_keys or not site.transform.is_equal_approx(Transform3D.IDENTITY) \
			or str(site.get_meta("instance_count", "")) != str(runtime_count) \
			or int(release["runtime_scene"].get("instance_count", -1)) != runtime_count:
		errors.append("实例数量、组件分布或设施根变换不符（源实例数 %d，运行 %d）" % [inst_count, runtime_count])
	site.free()
	print("[coffehouse-import] components=%d surfaces=%d roles=%s master_tris=%d instances=%d max_size_err=%.4f" % [
		checked, surfaces, str(seen_roles.keys()), total_tris, inst_count, max_size_err])
	for e in errors:
		print("[coffehouse-import] ERROR ", e)
	print("[coffehouse-import] errors=%d" % errors.size())
	quit(1 if not errors.is_empty() else 0)


func _hull_meshes(root: Node) -> Dictionary:
	var result := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		result[String(mi.name).replace("_", " ")] = mi
	return result


func _check_hull_recolor(visual: Node, targets: Dictionary, palette: Dictionary, errors: Array[String]) -> void:
	var packed := load(HULL_BASE) as PackedScene
	if packed == null or palette.get("cells", []).size() != 64:
		errors.append("缺少船壳配色对照或共享色板字典")
		return
	var base := packed.instantiate()
	var before := _hull_meshes(base)
	var after := _hull_meshes(visual)
	var cells := {}
	for i in palette["cells"].size():
		var cell: Dictionary = palette["cells"][i]
		cells[cell["name"]] = int(cell["row"]) * 8 + int(cell["column"])
	var changed := 0
	for key: String in after:
		var old := before.get(key) as MeshInstance3D
		var current := after[key] as MeshInstance3D
		if old == null or old.mesh == null or current.mesh == null or old.mesh.get_surface_count() != 1 or current.mesh.get_surface_count() != 1:
			errors.append("船壳分件不一致：" + key)
			continue
		var a := old.mesh.surface_get_arrays(0)
		var b := current.mesh.surface_get_arrays(0)
		if a[Mesh.ARRAY_VERTEX] != b[Mesh.ARRAY_VERTEX] or a[Mesh.ARRAY_INDEX] != b[Mesh.ARRAY_INDEX] \
				or not _pose(old, base).is_equal_approx(_pose(current, visual)):
			errors.append("船壳换色改变了顶点、索引或节点姿态：" + key)
		var old_uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var new_uv: PackedVector2Array = b[Mesh.ARRAY_TEX_UV]
		if not targets.has(key):
			if old_uv != new_uv: errors.append("改变了非目标色格：" + key)
			continue
		var row: Array = targets[key]
		var old_cell: int = cells[row[0]]
		var new_cell: int = cells[row[1]]
		var valid := old_uv.size() == new_uv.size() and not new_uv.is_empty()
		var changed_uv := 0
		if valid:
			for uv in new_uv:
				var cell := floori(uv.y * 8.0) * 8 + floori(uv.x * 8.0)
				if cell == new_cell: changed_uv += 1
				elif cell != old_cell: valid = false
		valid = valid and changed_uv > 0 and ((changed_uv < new_uv.size()) if row.size() > 2 else (changed_uv == new_uv.size()))
		if valid: changed += 1
		else: errors.append("船壳目标色格不符：" + key)
	if after.size() != before.size() or changed != targets.size():
		errors.append("船壳换色目标数量不符")
	print("[coffehouse-import] hull_meshes=%d recolored=%d shared_palette=sea_cozy_8x8_512" % [after.size(), changed])
	base.free()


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
