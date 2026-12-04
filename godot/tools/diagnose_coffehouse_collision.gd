extends SceneTree
## 诊断：coffehouse 碰撞体的三角形朝向、射线/形状查询行为、导航区域连通性。
## 只打印事实，不做断言。

const SCENE := "res://scenes/facilities/coffehouse.tscn"
const ACTOR := 8192
const HULL := 4096
const DECK_TOP := 0.94


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var root := (load(SCENE) as PackedScene).instantiate() as Node3D
	get_root().add_child(root)
	for i in 4:
		await physics_frame
	var space := root.get_world_3d().direct_space_state

	print("=== 1. 碰撞体形状类型与三角面数 ===")
	for node_name in ["ActorCollision", "HullContact"]:
		var body := root.get_node(node_name) as StaticBody3D
		for child in body.get_children():
			var cs := child as CollisionShape3D
			if cs == null:
				continue
			var shape := cs.shape
			if shape is ConcavePolygonShape3D:
				var faces := (shape as ConcavePolygonShape3D).get_faces()
				var up := 0
				var down := 0
				var flat := 0
				for i in range(0, faces.size() - 2, 3):
					var n := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i])
					if n.length_squared() < 1e-12:
						continue
					var ny := n.normalized().y
					if ny > 0.5:
						up += 1
					elif ny < -0.5:
						down += 1
					else:
						flat += 1
				print("  %s/%s ConcavePolygon faces=%d up=%d down=%d vertical=%d backface=%s"
					% [node_name, cs.name, faces.size() / 3, up, down, flat,
						(shape as ConcavePolygonShape3D).backface_collision])
			else:
				print("  %s/%s %s" % [node_name, cs.name, shape.get_class()])

	print("=== 2. 射线查询（从甲板上方 0.6 往下打）===")
	var probes: Array = [
		["甲板中段", Vector2(1.35, 1.10)],
		["甲板舱前", Vector2(2.60, 1.10)],
		["吧台正面", Vector2(-0.50, 0.30)],
		["净水桶", Vector2(3.55, 1.05)],
		["吧凳", Vector2(-1.20, 1.15)],
		["船壳外", Vector2(0.0, 2.05)],
	]
	for p: Array in probes:
		var v: Vector2 = p[1]
		var ray := PhysicsRayQueryParameters3D.create(
			Vector3(v.x, DECK_TOP + 0.6, v.y), Vector3(v.x, DECK_TOP - 0.6, v.y), ACTOR)
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			# 反向再试，判断是否朝向敏感
			var ray_back := PhysicsRayQueryParameters3D.create(
				Vector3(v.x, DECK_TOP - 0.6, v.y), Vector3(v.x, DECK_TOP + 0.6, v.y), ACTOR)
			var hit_back := space.intersect_ray(ray_back)
			print("  %-10s (%.2f,%.2f) 向下=空 向上=%s" % [p[0], v.x, v.y,
				"命中 y=%.3f" % (hit_back.position as Vector3).y if not hit_back.is_empty() else "空"])
		else:
			var pos: Vector3 = hit.position
			var nrm: Vector3 = hit.normal
			print("  %-10s (%.2f,%.2f) 命中 y=%.3f normal=(%.2f,%.2f,%.2f) collider=%s"
				% [p[0], v.x, v.y, pos.y, nrm.x, nrm.y, nrm.z,
					(hit.collider as Node).name if hit.collider != null else "-"])

	print("=== 3. 射线 hit_from_inside=true 对比 ===")
	for p: Array in probes.slice(0, 3):
		var v: Vector2 = p[1]
		var ray := PhysicsRayQueryParameters3D.create(
			Vector3(v.x, DECK_TOP + 0.6, v.y), Vector3(v.x, DECK_TOP - 0.6, v.y), ACTOR)
		ray.hit_from_inside = true
		var hit := space.intersect_ray(ray)
		print("  %-10s from_inside=%s" % [p[0],
			"命中 y=%.3f normal.y=%.2f" % [(hit.position as Vector3).y, (hit.normal as Vector3).y]
			if not hit.is_empty() else "空"])

	print("=== 4. 形状查询：胶囊命中情况 ===")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.22
	capsule.height = 1.30
	var shape_cases: Array = [
		["净水桶", Vector2(3.55, 1.05)], ["吧凳", Vector2(-1.20, 1.15)],
		["吧台", Vector2(-0.50, 0.30)], ["舱门", Vector2(2.30, 0.45)],
		["空甲板", Vector2(1.35, 1.10)], ["舱前甲板", Vector2(2.60, 1.10)],
	]
	for c: Array in shape_cases:
		var v: Vector2 = c[1]
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule
		query.transform = Transform3D(Basis.IDENTITY,
			Vector3(v.x, DECK_TOP + 0.02 + 0.65, v.y))
		query.collision_mask = ACTOR
		var results: Array = space.intersect_shape(query, 4)
		var names: PackedStringArray = []
		for r: Dictionary in results:
			var col: Object = r.get("collider")
			if col != null:
				names.append(str((col as Node).name))
		print("  %-10s hits=%d %s" % [c[0], results.size(), ", ".join(names)])

	print("=== 5. 导航区域与连通性 ===")
	var areas: Array = []
	_collect(root, areas)
	var gs: Node3D = (load("res://src/navigation/ground_space.gd") as GDScript).new()
	gs.name = "DiagGroundSpace"
	root.add_child(gs)
	gs.configure(areas)
	print("  areas=%d nav_polygons=%d" % [areas.size(), gs.navigation_polygons])
	var map: RID = gs.get("_map")
	var meshes: Array = gs.get("_meshes")
	print("  regions=%d meshes=%d" % [gs.get("_regions").size(), meshes.size()])
	for i in meshes.size():
		var mesh: NavigationMesh = meshes[i]
		if mesh == null:
			continue
		var vs := mesh.get_vertices()
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for v in vs:
			lo = lo.min(v)
			hi = hi.max(v)
		print("    mesh[%d] polygons=%d verts=%d bbox=(%.2f,%.2f,%.2f)-(%.2f,%.2f,%.2f)"
			% [i, mesh.get_polygon_count(), vs.size(), lo.x, lo.y, lo.z, hi.x, hi.y, hi.z])
	# 逐点探测：这些点离导航网格多远
	var nav_points: Array = [
		["泊位落脚点", Vector3(1.35, 0.35, 2.90)],
		["踏台内缘", Vector3(1.35, 0.35, 2.55)],
		["斜坡中点", Vector3(1.35, 0.645, 2.17)],
		["登船口甲板", Vector3(1.35, 0.94, 1.70)],
		["甲板内", Vector3(1.35, 0.94, 1.10)],
	]
	for p: Array in nav_points:
		var pt: Vector3 = p[1]
		var closest := NavigationServer3D.map_get_closest_point(map, pt)
		print("  %-12s target=(%.2f,%.2f,%.2f) closest=(%.2f,%.2f,%.2f) dist=%.3f"
			% [p[0], pt.x, pt.y, pt.z, closest.x, closest.y, closest.z, closest.distance_to(pt)])
	# 两点路径
	for pair: Array in [
		["泊位->甲板内", Vector3(1.35, 0.35, 2.90), Vector3(1.35, 0.94, 1.10)],
		["踏台内缘->甲板内", Vector3(1.35, 0.35, 2.55), Vector3(1.35, 0.94, 1.10)],
		["甲板内->甲板内", Vector3(1.35, 0.94, 1.10), Vector3(2.60, 0.94, 1.10)],
	]:
		var a: Vector3 = pair[1]
		var b: Vector3 = pair[2]
		var path := NavigationServer3D.map_get_path(map, a, b, true, 1)
		print("  path %-18s points=%d" % [pair[0], path.size()])
	root.queue_free()
	quit(0)


func _collect(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child.has_method("surface_faces") and child.has_method("outlines"):
			out.append(child)
		_collect(child, out)
