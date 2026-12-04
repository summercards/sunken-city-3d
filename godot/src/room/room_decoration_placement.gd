extends RefCounted
## SEA-ROOM: the same bounded physical query is used by the preview and the committed item.
const RoomRules = preload("res://src/room/room_service.gd")
const Body = preload("res://src/keepsakes/keepsake_body.gd")
const Motor = preload("res://src/player/character_motor.gd")
const OCCUPIED := Body.LAND_MASK | Body.ITEM_LAYER | Motor.ACTOR_LAYER
const REST_GAP := 0.007
const CLEARANCE := 0.003

var room: Node3D
var camera: Camera3D
var surfaces: Dictionary
var _cutaway_walls: Array[RID] = []

func configure(interior: Node3D, view: Camera3D) -> void:
	room = interior
	camera = view
	surfaces = room.decoration_surfaces()
	var walls := surfaces.walls as StaticBody3D
	# This mesh includes the wall hidden by the cutaway. Ignore it for aiming ONLY;
	# the floor bounds and the final shape overlap still enforce the real walls.
	if is_instance_valid(walls): _cutaway_walls.append(walls.get_rid())

func screen_ray(screen: Vector2) -> PackedVector3Array:
	if not screen.is_finite(): return PackedVector3Array()
	var start := camera.project_ray_origin(screen)
	var end := start + camera.project_ray_normal(screen) * minf(camera.far, 150.0)
	return PackedVector3Array([start, end])

func mouse_candidate(body: RigidBody3D, ray: PackedVector3Array, yaw: float) -> Dictionary:
	if ray.size() != 2: return _invalid("请指向卧室地面或矮柜台面")
	var hit := _ray(ray[0], ray[1], OCCUPIED, _cutaway_walls)
	if hit.is_empty(): return _invalid("请指向卧室地面或矮柜台面")
	var local := room.to_local(hit.position)
	var point := Vector2(local.x, local.z)
	var owner: Object = hit.collider
	for id: String in ["floor", "shelf"]:
		if owner == surfaces[id].body and (hit.normal as Vector3).dot(room.global_basis.y.normalized()) > 0.95:
			return at(body, id, point, yaw)
	# Show a rejected silhouette on obstacles over the bedroom, not out in the void.
	var indoors: Rect2 = surfaces.floor.area
	var result := _invalid(_blocked_message(owner, local, indoors))
	if indoors.has_point(point) and local.y >= -0.05 and local.y < 1.8:
		result.pose = _pose(body, local, yaw)
	return result

func at(body: RigidBody3D, surface_id: String, point: Vector2, yaw: float) -> Dictionary:
	if surface_id not in ["floor", "shelf"] or not point.is_finite() or not is_finite(yaw):
		return _invalid("请先选择放置位置")
	var surface: Dictionary = surfaces[surface_id]
	var local := Vector3(point.x, float(surface.y), point.y)
	var support := room.to_global(local)
	var envelope: Dictionary = body.placement_envelope()
	var bounds: AABB = envelope.bounds
	var extent := (Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO) * bounds).grow(CLEARANCE)
	var scale_world := room.global_basis.get_scale().x
	var footprint := Rect2(point + Vector2(extent.position.x, extent.position.z) / scale_world,
		Vector2(extent.size.x, extent.size.z) / scale_world)
	if surface_id == "floor":
		for covering: AABB in surface.coverings:
			var outline := Rect2(Vector2(covering.position.x, covering.position.z), Vector2(covering.size.x, covering.size.z))
			if outline.intersects(footprint, true): local.y = maxf(local.y, covering.end.y)
	var pose := _pose(body, local, yaw)
	var area: Rect2 = surface.area
	var result := {"valid": false, "reason": "", "pose": pose, "point": point, "surface": surface_id,
		"target": str(surface.label)}
	if not area.encloses(footprint):
		result.reason = "摆件要完整放在%s内" % str(surface.label)
	elif surface_id == "floor" and RoomRules.door_clearance().intersects(footprint, true):
		result.reason = "请留出门口通道"
	else:
		var up := room.global_basis.y.normalized()
		var hit := _ray(support + up * 0.05, support - up * 0.05, Body.LAND_MASK)
		if hit.get("collider") != surface.body or (hit.normal as Vector3).dot(up) < 0.95 \
				or (hit.position as Vector3).distance_to(support) > 0.015:
			result.reason = "这里没有可用的承托面"
		else:
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = envelope.shape
			query.transform = pose.translated_local(bounds.get_center())
			query.collision_mask = OCCUPIED
			query.margin = CLEARANCE
			var overlaps := room.get_world_3d().direct_space_state.intersect_shape(query, 1)
			if overlaps.is_empty(): result.valid = true
			else: result.reason = _blocked_message(overlaps[0].collider, local, area)
	return result

func _pose(body: RigidBody3D, local: Vector3, yaw: float) -> Transform3D:
	var basis := room.global_basis.orthonormalized() * Basis(Vector3.UP, yaw)
	var bounds: AABB = body.placement_envelope().bounds
	return Transform3D(basis, room.to_global(local) + basis.y * (REST_GAP - bounds.position.y))

func _blocked_message(owner: Object, local: Vector3, indoors: Rect2) -> String:
	if owner is CollisionObject3D:
		if (owner.collision_layer & Motor.ACTOR_LAYER) != 0: return "这里有人站着"
		if (owner.collision_layer & Body.ITEM_LAYER) != 0: return "这里已有摆件，不能叠放"
	if not indoors.has_point(Vector2(local.x, local.z)) and local.y < 0.10: return "前厅不摆放，留给出入通行"
	return "这里被家具或墙占着"

func _ray(from: Vector3, to: Vector3, mask: int, exclude: Array[RID] = []) -> Dictionary:
	return room.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask, exclude))

func _invalid(reason: String) -> Dictionary:
	return {"valid": false, "reason": reason, "target": ""}
