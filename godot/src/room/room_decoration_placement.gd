extends RefCounted
## SEA-ROOM: the same bounded physical query is used by the preview and the committed item.
const RoomRules = preload("res://src/room/room_service.gd")
const Body = preload("res://src/keepsakes/keepsake_body.gd")
const Items = preload("res://src/inventory/item_db.gd")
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
	refresh_surfaces()

func refresh_surfaces() -> void:
	if room == null: return
	surfaces = room.decoration_surfaces()
	_cutaway_walls.clear()
	var walls := surfaces.walls as StaticBody3D
	# These bodies are ignored only by aiming rays; final shape overlap still enforces walls.
	if is_instance_valid(walls): _cutaway_walls.append(walls.get_rid())
	for wall: StaticBody3D in surfaces.get("wall_bodies", []):
		if is_instance_valid(wall): _cutaway_walls.append(wall.get_rid())

func surface_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in ["floor", "shelf", "reading_floor", "craft_floor"]:
		if surfaces.has(id): ids.append(id)
	return ids

func screen_ray(screen: Vector2) -> PackedVector3Array:
	if not screen.is_finite(): return PackedVector3Array()
	var start := camera.project_ray_origin(screen)
	var end := start + camera.project_ray_normal(screen) * minf(camera.far, 150.0)
	return PackedVector3Array([start, end])

func mouse_candidate(body: RigidBody3D, ray: PackedVector3Array, yaw: float) -> Dictionary:
	refresh_surfaces()
	if ray.size() != 2: return _invalid("请指向卧室地面或矮柜台面")
	var hit := _ray(ray[0], ray[1], OCCUPIED, _cutaway_walls)
	if hit.is_empty(): return _invalid("请指向卧室地面或矮柜台面")
	var local := room.to_local(hit.position)
	var point := Vector2(local.x, local.z)
	var owner: Object = hit.collider
	var up := room.global_basis.y.normalized()
	# 已摆的容器类收藏品可以当底座：只认朝上的顶面，落点抬到它的真实顶面。
	if owner is RigidBody3D and (hit.normal as Vector3).dot(up) > 0.90 \
			and Items.collectible_supports(str((owner as RigidBody3D).get("item_id"))):
		return on_pedestal(body, owner as RigidBody3D, hit.position as Vector3, yaw)
	for id: String in surface_ids():
		if owner == surfaces[id].body and (hit.normal as Vector3).dot(up) > 0.95:
			return at(body, id, point, yaw)
	# Show a rejected silhouette over any built room, not out in the void.
	var indoors: Rect2 = surfaces.floor.area
	for id: String in surface_ids():
		var area: Rect2 = surfaces[id].area
		if area.has_point(point):
			indoors = area
			break
	var result := _invalid(_blocked_message(owner, local, indoors))
	if indoors.has_point(point) and local.y >= -0.05 and local.y < 1.8:
		result.pose = _pose(body, local, yaw)
	return result

## A near-hand placement uses the surface physically hit from above, without cutaway exclusions.
func quick_at(body: RigidBody3D, aim: Vector3, facing: Basis) -> Dictionary:
	refresh_surfaces()
	var hit := _ray(aim + Vector3.UP * 1.32, aim - Vector3.UP * 0.38, OCCUPIED)
	if hit.is_empty() or (hit.normal as Vector3).dot(room.global_basis.y.normalized()) < 0.95:
		return _invalid("前方没有安全的支撑面")
	var local := room.to_local(hit.position)
	var point := Vector2(local.x, local.z)
	var direction := room.global_basis.orthonormalized().inverse() * facing.z
	var yaw := atan2(direction.x, direction.z)
	for id: String in surface_ids():
		if hit.collider == surfaces[id].body:
			return at(body, id, point, yaw)
	var pedestal := hit.collider as RigidBody3D
	if is_instance_valid(pedestal) and pedestal.freeze and not pedestal.has_node("PickupTrigger"):
		return on_pedestal(body, pedestal, hit.position, yaw)
	return _invalid("前方没有安全的支撑面")

func at(body: RigidBody3D, surface_id: String, point: Vector2, yaw: float, pedestal: RigidBody3D = null) -> Dictionary:
	refresh_surfaces()
	if surface_id == "pedestal":
		if not is_instance_valid(pedestal): return _invalid("请指向可承托的底座顶面")
		return _pedestal_plan(body, pedestal, point, yaw)
	if surface_id not in surface_ids() or not point.is_finite() or not is_finite(yaw):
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
		result.reason = "摆件要完整放在%s内%s" % [str(surface.label),
			"，可改放地面" if surface_id == "shelf" else ""]
	elif _blocks_door(footprint):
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

func _blocks_door(footprint: Rect2) -> bool:
	for clearance: Rect2 in room.room_door_clearances():
		if clearance.intersects(footprint, true): return true
	return false

func on_pedestal(body: RigidBody3D, pedestal: RigidBody3D, world_point: Vector3, yaw: float) -> Dictionary:
	if not pedestal.has_meta("keepsake_uid") or not Items.collectible_supports(str(pedestal.get("item_id"))):
		return _invalid("这件摆件不能当底座")
	var local := room.to_local(world_point)
	return _pedestal_plan(body, pedestal, Vector2(local.x, local.z), yaw)


## 把新摆件放到已摆底座的真实顶面上；顶面放不下就明说，不缩小、不另找位置。
func _pedestal_plan(body: RigidBody3D, pedestal: RigidBody3D, point: Vector2, yaw: float) -> Dictionary:
	if not point.is_finite() or not is_finite(yaw): return _invalid("请先选择放置位置")
	var ped_env: Dictionary = pedestal.placement_envelope()
	var ped_bounds: AABB = ped_env.bounds
	var top_world: Vector3 = pedestal.global_transform * Vector3(ped_bounds.get_center().x,
		ped_bounds.end.y, ped_bounds.get_center().z)
	var local_y := room.to_local(top_world).y
	var pose := _pose(body, Vector3(point.x, local_y, point.y), yaw)
	var target := _pedestal_label(pedestal)
	var result := {"valid": false, "reason": "", "pose": pose, "point": point, "surface": "pedestal",
		"target": target, "pedestal_uid": int(pedestal.get_meta("keepsake_uid", 0))}
	var footprint := _support_footprint(body, point, yaw)
	if _blocks_door(footprint):
		result.reason = "请留出门口通道"
		return result
	var inverse := pedestal.global_transform.affine_inverse()
	var half := Vector2(ped_bounds.size.x, ped_bounds.size.z) * 0.5
	for corner: Vector2 in [footprint.position, Vector2(footprint.end.x, footprint.position.y),
			footprint.end, Vector2(footprint.position.x, footprint.end.y)]:
		var at := inverse * room.to_global(Vector3(corner.x, local_y, corner.y))
		if absf(at.x) > half.x + 0.015 or absf(at.z) > half.y + 0.015:
			result.reason = "%s比这件摆件小，放不下" % target
			return result
	var up := room.global_basis.y.normalized()
	var support := room.to_global(Vector3(point.x, local_y, point.y))
	var hit := _ray(support + up * 0.06, support - up * 0.12, Body.ITEM_LAYER)
	if hit.get("collider") != pedestal:
		result.reason = "这件摆件的顶面不能承托"
		return result
	var envelope: Dictionary = body.placement_envelope()
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = envelope.shape
	query.transform = pose.translated_local(envelope.bounds.get_center())
	query.collision_mask = OCCUPIED
	query.margin = CLEARANCE
	var overlaps := room.get_world_3d().direct_space_state.intersect_shape(query, 1)
	if overlaps.is_empty(): result.valid = true
	else: result.reason = _blocked_message(overlaps[0].collider, room.to_local(pose.origin), surfaces.floor.area)
	return result


## 底座只承托摆件实际接地的碰撞轮廓，不用外侧装饰悬挑去要求更大的台面。
func _support_footprint(body: RigidBody3D, point: Vector2, yaw: float) -> Rect2:
	var collider := body.get_node("PhysicsCollision") as CollisionShape3D
	var bounds: AABB = AABB()
	if collider != null and collider.shape != null:
		bounds = collider.transform * collider.shape.get_debug_mesh().get_aabb()
	else:
		bounds = body.placement_envelope().bounds
	var extent := (Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO) * bounds).grow(CLEARANCE)
	var scale_world := room.global_basis.get_scale().x
	return Rect2(point + Vector2(extent.position.x, extent.position.z) / scale_world,
		Vector2(extent.size.x, extent.size.z) / scale_world)


func _pedestal_label(pedestal: RigidBody3D) -> String:
	var id := str(pedestal.get("item_id"))
	var item := Items.get_item(id)
	var base := str(item.get("base_id", ""))
	var name := Items.definition_label(base) if not base.is_empty() else Items.label(id)
	return name + "顶面"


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
