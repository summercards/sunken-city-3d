extends Node3D
## 仅由独立水下区域创建；不回写组件、网格或 Terrain3D 资源。

const STATIC_LAYER := 1
const VIEWER_RADIUS := 0.35
const VIEWER_HEIGHT := 1.6
const SWEEP_MARGIN := 0.001
const MAX_SLIDES := 8
const MAX_SWEEP_DISTANCE := 0.75
const MAX_SWEEP_STEPS := 2048
const MAX_MOTION_TESTS := 4096
const TERRAIN_FULL_GAME := 3

var stats: Dictionary = {}
var viewer: CharacterBody3D
var trace_enabled := false
var motion_trace: Array = []
var _region: Node3D
var _camera: Camera3D
var _mesh_faces: Dictionary = {}
var _shapes: Dictionary = {}
var _proxies: Array[StaticBody3D] = []


func setup(region: Node3D) -> void:
	_region = region
	_camera = region.get_node("Camera") as Camera3D
	stats = {"mesh_instances": 0, "multimesh_instances": 0, "triangles": 0,
		"unique_meshes": 0, "cached_shapes": 0, "proxy_count": 0,
		"empty_meshes": 0, "roles": {}, "assemblies": {}, "terrain_mode": TERRAIN_FULL_GAME}
	for assembly in region.get_node("ExistingModels/SunkenCity").get_children():
		_add_assembly(assembly, _city_role(assembly))
	var outer_city := region.get_node_or_null("ExistingModels/OuterCity")
	if outer_city != null:
		for district in outer_city.get_children():
			for assembly in district.get_children():
				_add_assembly(assembly, _city_role(assembly))
	var base := region.get_node_or_null("ExistingModels/SolarCabinBase")
	if base == null:
		base = region.get_node_or_null("ExistingModels/SolarCabinBase2")
	if base != null:
		_add_assembly(base, "solar_base")
	for assembly in region.get_node("Ecology/FacilityLights").get_children():
		_add_assembly(assembly, "facility_light")
	for assembly in region.get_node("Ecology/CoralClusters").get_children():
		_add_assembly(assembly, "coral")
	_setup_terrain(region.get_node("ExistingModels/SunkenSeabed"))
	stats["unique_meshes"] = _mesh_faces.size()
	stats["cached_shapes"] = _shapes.size()
	stats["proxy_count"] = _proxies.size()
	set_meta("collision_policy", "per_mesh_concave_backface_scaled_geometry")
	set_meta("collision_role_stats", stats.duplicate(true))
	set_meta("proxy_source_paths", PackedStringArray([
		"ExistingModels/SunkenCity", "ExistingModels/SolarCabinBase",
		"Ecology/FacilityLights", "Ecology/CoralClusters", "ExistingModels/SunkenSeabed"]))
	_region.set_meta("collision", true)
	_region.set_meta("collision_role_stats", stats.duplicate(true))
	_create_viewer()


func _city_role(assembly: Node) -> String:
	var key := str(assembly.get_meta("key", assembly.name))
	if key.begins_with("viaduct") or key.begins_with("stair_link"):
		return "city_bridge"
	if key in ["street_intact", "street_split", "junction", "canal_segment", "plaza_tile", "terrain_ramp", "subsided_terrace_slope"]:
		return "city_road"
	if key in ["corrosion_patch", "moss_patch", "kelp_clump"]:
		return "city_decoration"
	if key in ["car_sedan", "car_van", "tram_wreck", "scooter", "utility_pole", "leaning_pole", "cable_span", "street_lamp", "traffic_light", "vending", "bus_shelter", "sign_board", "rubble_cluster", "pump_cabinet", "bench"]:
		return "city_fixture"
	return "city_structure"


func _add_assembly(assembly: Node, role: String) -> void:
	var assemblies: Dictionary = stats["assemblies"]
	assemblies[role] = int(assemblies.get(role, 0)) + 1
	_add_meshes(assembly, assembly, role)


func _add_meshes(node: Node, assembly: Node, role: String) -> void:
	if node is MeshInstance3D:
		var visual := node as MeshInstance3D
		if visual.mesh != null:
			_add_proxy(visual.mesh, visual.global_transform, visual, assembly, role, -1)
	elif node is MultiMeshInstance3D:
		var visual := node as MultiMeshInstance3D
		var multi := visual.multimesh
		if multi != null and multi.mesh != null:
			var count := multi.instance_count
			if multi.visible_instance_count >= 0:
				count = mini(count, multi.visible_instance_count)
			# ⚠️ headless（dummy renderer）下 MultiMesh.get_instance_transform() 读回**恒等变换**，
			# 摆出来的碰撞体会丢掉全部旋转 / 缩放。实测（tools/_probe_collision_modes.gd）：
			# 阳光房基座 298 个构件全是 MultiMesh，headless 下 solar_base 碰撞体包围盒
			# z∈[-10.53, 28.32]，带渲染是 z∈[-12.57, 28.96] —— headless 的地面和游戏里不是同一个。
			# `sunny_bloom_visual.gd` 落盘时把真实姿态存在 `instance_transforms` meta 里，
			# 有它就优先用，保证 headless 与带渲染摆出同一套碰撞体。
			var authored: Variant = visual.get_meta("instance_transforms", null)
			var use_authored := authored is Array and (authored as Array).size() >= count
			for index in count:
				var local := Transform3D.IDENTITY
				if use_authored:
					local = (authored as Array)[index] as Transform3D
				else:
					local = multi.get_instance_transform(index)
				_add_proxy(multi.mesh, visual.global_transform * local, visual, assembly, role, index)
	for child in node.get_children():
		_add_meshes(child, assembly, role)


func _add_proxy(mesh: Mesh, pose: Transform3D, visual: Node, assembly: Node, role: String, instance_index: int) -> void:
	var mesh_id := mesh.get_instance_id()
	if not _mesh_faces.has(mesh_id):
		_mesh_faces[mesh_id] = mesh.get_faces()
	var faces: PackedVector3Array = _mesh_faces[mesh_id]
	if faces.is_empty():
		stats["empty_meshes"] += 1
		return
	# 物理刚体只带正交旋转；非均匀缩放/剪切烘入本区域形状，避免物理端丢失缩放。
	var rotation := pose.basis.orthonormalized()
	if rotation.determinant() < 0.0:
		rotation.x = -rotation.x
	var deformation := rotation.inverse() * pose.basis
	if deformation.is_equal_approx(Basis.IDENTITY):
		deformation = Basis.IDENTITY
	var shape_key := [mesh_id, deformation]
	if not _shapes.has(shape_key):
		var scaled_faces := PackedVector3Array()
		scaled_faces.resize(faces.size())
		for index in faces.size():
			scaled_faces[index] = deformation * faces[index]
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(scaled_faces)
		_shapes[shape_key] = shape
	var body := StaticBody3D.new()
	body.name = "Proxy%05d" % _proxies.size()
	body.collision_layer = STATIC_LAYER
	body.collision_mask = 0
	add_child(body)
	body.global_transform = Transform3D(rotation, pose.origin)
	var collider := CollisionShape3D.new()
	collider.name = "ExactMesh"
	collider.shape = _shapes[shape_key]
	body.add_child(collider)
	var source_path := str(_region.get_path_to(visual))
	body.set_meta("collision_role", role)
	body.set_meta("proxy_source_path", source_path)
	body.set_meta("proxy_source_scene", _source_scene(visual))
	body.set_meta("proxy_assembly_path", str(_region.get_path_to(assembly)))
	body.set_meta("proxy_mesh_resource", mesh.resource_path)
	body.set_meta("proxy_multimesh_index", instance_index)
	body.set_meta("collision_policy", "exact_triangles_backface")
	collider.set_meta("proxy_source_path", source_path)
	_proxies.append(body)
	stats["mesh_instances"] += 1
	stats["multimesh_instances"] += int(instance_index >= 0)
	stats["triangles"] += int(faces.size() / 3)
	var roles: Dictionary = stats["roles"]
	roles[role] = int(roles.get(role, 0)) + 1


func _source_scene(node: Node) -> String:
	var current := node
	while current != null and current != _region:
		if not current.scene_file_path.is_empty():
			return current.scene_file_path
		current = current.get_parent()
	return "res://src/ambient/sunroom_underwater_ecology.gd"


func _setup_terrain(terrain: Node) -> void:
	# Terrain3D 节点属性：0 Disabled / 1 DynamicGame / 2 DynamicEditor / 3 FullGame / 4 FullEditor。
	# 只改本区域实例，不触碰 data/material/assets，也不调用保存或生成高度图。
	terrain.set("collision_layer", STATIC_LAYER)
	terrain.set("collision_mask", 0)
	terrain.set("collision_mode", TERRAIN_FULL_GAME)
	terrain.set_meta("collision", true)
	terrain.set_meta("collision_role", "seabed")
	terrain.set_meta("proxy_source_path", "res://terrain/sunken_seabed")
	stats["terrain_source"] = "res://terrain/sunken_seabed"
	stats["terrain_regions"] = terrain.get("data").get_region_count()
	stats["terrain_vertex_spacing"] = terrain.get("vertex_spacing")


func _create_viewer() -> void:
	viewer = CharacterBody3D.new()
	viewer.name = "ViewerBody"
	viewer.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	viewer.collision_layer = 0
	viewer.collision_mask = STATIC_LAYER
	viewer.safe_margin = SWEEP_MARGIN
	viewer.set_meta("collision_role", "preview_viewer")
	add_child(viewer)
	var capsule := CapsuleShape3D.new()
	capsule.radius = VIEWER_RADIUS
	capsule.height = VIEWER_HEIGHT
	var collider := CollisionShape3D.new()
	collider.name = "ViewerCapsule"
	collider.shape = capsule
	viewer.add_child(collider)
	set_viewer_position(_camera.global_position)
	viewer.set_meta("spawn_validation", "pending")
	call_deferred("_validate_viewer_spawn", viewer.global_position)


func _validate_viewer_spawn(spawn_position: Vector3) -> void:
	# 等待新增静态形状与 Terrain3D 提交到物理空间，再验证真实出生净空。
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not viewer.global_position.is_equal_approx(spawn_position):
		viewer.set_meta("spawn_validation", "position_changed_before_validation")
		return
	if try_set_viewer_position(spawn_position):
		viewer.set_meta("spawn_validation", "valid")
	else:
		viewer.set_meta("spawn_validation", "rejected")
		_region.set_physics_process(false)
		push_error("独立水下预览出生点越界或胶囊净空不足；已停用预览移动，请调整 Camera 出生位置")


func try_set_viewer_position(world_position: Vector3) -> bool:
	if not world_position.is_finite():
		return false
	var local_position := _region.to_local(world_position)
	var bounds: Rect2 = _region.get("terrain_bounds")
	if local_position.x < bounds.position.x + 1.0 or local_position.x > bounds.end.x - 1.0:
		return false
	if local_position.z < bounds.position.y + 1.0 or local_position.z > bounds.end.y - 1.0:
		return false
	var min_floor: float = float(_region.call("viewer_floor_at", world_position.x, world_position.z)) if _region.has_method("viewer_floor_at") else float(_region.get("lowest_seabed_y")) + 0.8
	if local_position.y < min_floor or local_position.y > float(_region.get("water_level")) - VIEWER_HEIGHT * 0.5 - 0.02:
		return false
	var collider := viewer.get_node("ViewerCapsule") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = collider.shape
	var target_pose := viewer.global_transform
	target_pose.origin = world_position
	query.transform = target_pose * collider.transform
	query.margin = SWEEP_MARGIN
	query.collision_mask = STATIC_LAYER
	query.exclude = [viewer.get_rid()]
	query.collide_with_bodies = true
	query.collide_with_areas = false
	if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return false
	set_viewer_position(world_position)
	return true


func set_viewer_position(world_position: Vector3) -> void:
	viewer.global_position = world_position
	viewer.velocity = Vector3.ZERO
	_sync_preview_camera()


func _sync_preview_camera() -> void:
	# 潜水时相机由 DiveRuntimeController 独占；F6 预览仍跟随 ViewerBody。
	if _region != null and _region.has_method("uses_underwater_environment") and _region.call("uses_underwater_environment"):
		return
	if _camera != null and is_instance_valid(viewer):
		_camera.global_position = viewer.global_position


func viewer_motion_clearance(direction: Vector3, distance: float) -> float:
	distance = 0.0 if is_nan(distance) else maxf(0.0, distance)
	if distance <= 0.0 or not is_finite(distance) or not direction.is_finite():
		return distance
	if not is_instance_valid(viewer) or not viewer.is_inside_tree():
		return distance
	if not PhysicsServer3D.body_get_space(viewer.get_rid()).is_valid():
		return distance
	var axis := direction.normalized()
	var motion := axis * distance
	var pose := viewer.global_transform
	if axis == Vector3.ZERO or not motion.is_finite() or not pose.is_finite() or not (pose.origin + motion).is_finite():
		return distance
	# 从真实胶囊的 body 姿态试扫；引擎排除本体、沿用实际 mask 和移动余量。
	# 不报告单纯的重叠恢复，不套用 move_viewer 的深度/XZ 夹限。
	var hit := KinematicCollision3D.new()
	if not viewer.test_move(pose, motion, hit, viewer.safe_margin, false):
		return distance
	return clampf(hit.get_travel().dot(axis), 0.0, distance)


func move_viewer(displacement: Vector3, gear_floor := -INF) -> Vector3:
	if trace_enabled:
		motion_trace.clear()
	var start := viewer.global_position
	var local_target := _region.to_local(start + displacement)
	var bounds: Rect2 = _region.get("terrain_bounds")
	local_target.x = clampf(local_target.x, bounds.position.x + 1.0, bounds.end.x - 1.0)
	local_target.z = clampf(local_target.z, bounds.position.y + 1.0, bounds.end.y - 1.0)
	var world_req := _region.to_global(local_target)
	var min_floor: float = float(_region.call("viewer_floor_at", world_req.x, world_req.z)) if _region.has_method("viewer_floor_at") else float(_region.get("lowest_seabed_y")) + 0.8
	local_target.y = clampf(local_target.y, maxf(gear_floor, min_floor), float(_region.get("water_level")) - VIEWER_HEIGHT * 0.5 - 0.02)
	var requested := _region.to_global(local_target) - start
	var distance := requested.length()
	var step_count := mini(ceili(distance / MAX_SWEEP_DISTANCE), MAX_SWEEP_STEPS)
	var segment := requested.normalized() * minf(distance, MAX_SWEEP_DISTANCE)
	var motion_tests := 0
	for step in step_count:
		var segment_start := viewer.global_position
		var remaining := segment.limit_length(maxf(0.0, distance - step * MAX_SWEEP_DISTANCE))
		for slide in MAX_SLIDES:
			# 斜墙的切向分量也不能把角色带到限深以下。
			remaining.y = maxf(remaining.y, gear_floor - viewer.global_position.y)
			if remaining.length_squared() < 0.00000001 or motion_tests >= MAX_MOTION_TESTS:
				break
			motion_tests += 1
			var trace: Dictionary = {}
			if trace_enabled:
				trace = {"step": step, "slide": slide, "position": viewer.global_position, "request": remaining}
			# 凹珊瑚邻面处 native move_and_collide 的 recovery 可能超过独立扫掠首碰。
			# 先以同一胶囊限制本段安全长度，再执行物理移动；不靠终点净空替代连续检测。
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = (viewer.get_node("ViewerCapsule") as CollisionShape3D).shape
			query.transform = viewer.global_transform
			query.motion = remaining
			query.margin = SWEEP_MARGIN
			query.collision_mask = STATIC_LAYER
			query.exclude = [viewer.get_rid()]
			var fractions := get_world_3d().direct_space_state.cast_motion(query)
			var safe_fraction := float(fractions[0]) if fractions.size() == 2 else 1.0
			var clipped := safe_fraction < 0.99999
			var contact = viewer.move_and_collide(remaining, true, SWEEP_MARGIN) if clipped else null
			var safe_motion := remaining
			if clipped:
				safe_motion = remaining * maxf(0.0, safe_fraction - 0.002 / maxf(remaining.length(), 0.001))
			var segment_pose := viewer.global_transform
			var hit := viewer.move_and_collide(safe_motion, false, SWEEP_MARGIN)
			query.transform = viewer.global_transform
			query.motion = Vector3.ZERO
			query.margin = 0.0
			if viewer.global_position.y < gear_floor - 0.0001 or not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
				viewer.global_transform = segment_pose
				safe_motion = Vector3.ZERO
			if hit == null and contact != null: hit = contact
			if trace_enabled:
				trace["travel"] = viewer.global_position - segment_pose.origin
				trace["after"] = viewer.global_position
				trace["contact"] = {}
				trace["remainder"] = hit.get_remainder() if hit != null else Vector3.ZERO
				trace["slide_remainder"] = hit.get_remainder().slide(hit.get_normal()) if hit != null else Vector3.ZERO
				if hit != null:
					var source := hit.get_collider()
					trace["contact"] = {"point": hit.get_position(), "normal": hit.get_normal(),
						"collider": str((source as Node).get_path()) if source is Node else str(source),
						"source_path": str(source.get_meta("proxy_source_path", "")) if source is Node else ""}
				motion_trace.append(trace)
			if hit == null:
				break
			remaining = hit.get_remainder().slide(hit.get_normal())
		# 只在整段无进展时停止；法向被挡但切向能滑动的斜切仍推进下一段。
		if viewer.global_position.distance_squared_to(segment_start) < 0.00000001 or motion_tests >= MAX_MOTION_TESTS:
			break
	_sync_preview_camera()
	return viewer.global_position - start


func surface_samples(role: String, limit := 16, normal_axis := Vector3.ZERO, min_alignment := 0.8) -> Array[Dictionary]:
	# 测试按真实三角面获取世界坐标/法线；不是包围盒点，也不保证面外探针净空。
	var result: Array[Dictionary] = []
	for body in _proxies:
		if body.get_meta("collision_role") != role:
			continue
		var collider := body.get_child(0) as CollisionShape3D
		var shape := collider.shape as ConcavePolygonShape3D
		var faces := shape.get_faces()
		var best: Dictionary = {}
		for index in range(0, faces.size(), 3):
			var a := body.global_transform * faces[index]
			var b := body.global_transform * faces[index + 1]
			var c := body.global_transform * faces[index + 2]
			# Godot 三角面为顺时针，反向叉积得到视觉外法线。
			var cross_product := (c - a).cross(b - a)
			var area := cross_product.length() * 0.5
			if normal_axis != Vector3.ZERO and cross_product.normalized().dot(normal_axis.normalized()) < min_alignment:
				continue
			if area <= float(best.get("area", 0.0)):
				continue
			best = {"position": (a + b + c) / 3.0, "normal": cross_product.normalized(),
				"area": area, "triangle": PackedVector3Array([a, b, c]),
				"proxy_path": str(_region.get_path_to(body)),
				"source_path": body.get_meta("proxy_source_path"), "triangle_index": index / 3}
		if not best.is_empty():
			result.append(best)
		if result.size() >= limit:
			break
	return result
