extends Node3D
## 当前海图的拾取、物理支撑与提示；只通过会话端口结算背包和每日槽。

const Items = preload("res://src/inventory/item_db.gd")
const Body = preload("res://src/keepsakes/keepsake_body.gd")
const OldMap = preload("res://src/diving/underwater_world.gd")
const HomeCollision = preload("res://src/diving/sunroom_region_collision.gd")
const Snapshot = preload("res://src/keepsakes/keepsake_snapshot.gd")
const STATIC_MASK := Body.WET_MASK
const SLOT_COUNT := Snapshot.SLOTS
const SAMPLES_PER_SLOT := 14
const MAX_DROPS := Snapshot.MAX_PER_DIVE
const REACH := 2.6
# Longest axis in metres, for world finds only. Condition, sale and room display are independent.
const FIND_SPANS := {
	"question_box": 1.36, "globe": 1.46, "vase": 1.28, "piggy_bank": .96,
	"mp3": .69, "radio": 1.19, "tea_kettle": 1.08, "mug": .72,
	"bottle": .89, "compass": .74, "toy_boat": 1.31, "toy_duck": .92,
	"camera": .94, "alarm_clock": .84, "lantern": 1.21, "seashell_frame": 1.01,
	"tin_box": .86, "book": .98, "spool": .78, "watering_can": 1.38
}

static func find_span(item_id: String) -> float:
	var key := str(Items.get_item(item_id).base_id).trim_prefix("keepsake_")
	return float(FIND_SPANS.get(key, 1.0))

const HOME_AIM_RADIUS := 0.15
const AUTHORED_GAP := 0.025
const PickupSpacing = preload("res://src/diving/dive_pickup_spacing.gd")
# 破损 / 完整百分点。电子件在抽取时直接排除完整。
const CONDITION_CHANCES := {
	"dive_home_seabed": Vector2i(33, 20), "dive_zone1": Vector2i(29, 26),
	"dive_zone2": Vector2i(26, 32), "dive_zone3": Vector2i(46, 18),
	"dive_zone4": Vector2i(53, 12), "dive_zone5": Vector2i(61, 9),
	"dive_sea_supply": Vector2i(43, 18), "dive_rooftop_ranch": Vector2i(32, 24),
	"dive_neon_garden_quarter": Vector2i(47, 17), "dive_resident_harbor": Vector2i(38, 22),
}
# 旧地图共享礁盆；前五处取近浅台地，余下是礁盆和各格网入水附近。
const BASIN_ANCHORS := [Vector2(-12, 2), Vector2(13, -7), Vector2(-12, -20), Vector2(13, 12), Vector2(-17, 25), Vector2(18, -30), Vector2(0, -12), Vector2(0, 15), Vector2(0, -27), Vector2(17, 27)]
# 家园格网的四个入口区附近均覆盖，不把十件物品堆在同一栋楼。
const HOME_ANCHORS := [Vector2(-32, 18), Vector2(0, 18), Vector2(32, 18), Vector2(-32, 46), Vector2(0, 46), Vector2(32, 46), Vector2(-32, 74), Vector2(0, 74), Vector2(32, 74), Vector2(0, 92)]

static var _mesh_shapes: Dictionary = {}
static var _pools: Dictionary = {}
static var _pools_ready := false

var _map: Node3D
var _controller: Node
var _map_id: String
var _home: bool
var _taken: Callable
var _collect: Callable
var _day_query: Callable
var _held: Callable
var _release: Callable
var _enabled: Callable
var _notify: Callable
var _day := 0
var _initialized := false
var _slots_pending: Array[int] = []
var _authored_pending: Array[Marker3D] = []
var _spacing := PickupSpacing.new()
var _bodies: Array[RigidBody3D] = []
var _restore_drops: Array[Dictionary] = []
var _support_count := 0
var _hint := ""
var _near: RigidBody3D
var _action := 0
var _tick := 0.0

func configure(map: Node3D, map_id: String, home: bool, ports: Dictionary, drops: Array[Dictionary]) -> void:
	_map = map
	_controller = map.get("dive_controller")
	_map_id = map_id
	_home = home
	_taken = ports["taken"]
	_collect = ports["collect"]
	_day_query = ports["day"]
	_held = ports["held"]
	_release = ports["release"]
	_enabled = ports["enabled"]
	_notify = ports["notify"]
	_restore_drops = drops.duplicate(true)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if not _home:
		var supports := Node3D.new()
		supports.name = "KeepsakeStaticSupport"
		add_child(supports)
		_add_legacy_meshes(_map.get_node("Regions"), supports)

func _add_legacy_meshes(node: Node, supports: Node3D) -> void:
	# 水草是柔软动画植被，不作为承托面；保留实体珊瑚和其它所有区块三角网。
	if str(node.name).begins_with("kelp_"): return
	if node is MeshInstance3D and node.mesh != null and node.is_visible_in_tree():
		var visual := node as MeshInstance3D
		var pose := visual.global_transform
		var orientation := pose.basis.orthonormalized()
		if orientation.determinant() < 0.0: orientation.x = -orientation.x
		var baked := orientation.inverse() * pose.basis
		if baked.is_equal_approx(Basis.IDENTITY): baked = Basis.IDENTITY
		var mesh: Mesh = visual.mesh
		# Cache authored immutable resources only. Runtime-generated closure meshes
		# must be released when this map leaves the tree.
		var key := mesh.resource_path
		var cached: Dictionary = _mesh_shapes.get(key, {})
		if not key.is_empty() and not _mesh_shapes.has(key): _mesh_shapes[key] = cached
		var shape: ConcavePolygonShape3D = cached.get(baked)
		if not cached.has(baked):
			if baked == Basis.IDENTITY:
				shape = mesh.create_trimesh_shape()
			else:
				var faces := mesh.get_faces()
				if not faces.is_empty():
					for i in faces.size(): faces[i] = baked * faces[i]
					shape = ConcavePolygonShape3D.new()
					shape.set_faces(faces)
			if shape != null: shape.backface_collision = true
			cached[baked] = shape
		if shape != null:
			var body := StaticBody3D.new()
			body.name = "Support%02d" % _support_count
			body.collision_layer = STATIC_MASK
			body.collision_mask = 0
			var collision := CollisionShape3D.new()
			collision.shape = shape
			body.add_child(collision)
			supports.add_child(body)
			body.global_transform = Transform3D(orientation, pose.origin)
			_support_count += 1
	for child in node.get_children(): _add_legacy_meshes(child, supports)

static func _rng(map_id: String, day: int, slot: int, stream: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("dive-keepsake-v1:%s:%d:%d:%s" % [map_id, day, slot, stream]).hash()
	return rng

static func _load_pools() -> void:
	if _pools_ready: return
	_pools_ready = true
	for base: String in Items.keepsake_ids():
		var item := Items.get_item(base)
		var dive: Dictionary = item.get("dive", {})
		var weights: Dictionary = dive.get("weights", {})
		for map_id: String in weights:
			var weight := int(weights[map_id])
			if weight <= 0 or not CONDITION_CHANCES.has(map_id): continue
			if not _pools.has(map_id): _pools[map_id] = {"rows": [], "total": 0}
			var pool: Dictionary = _pools[map_id]
			pool.rows.append({"base": base, "rank": int(dive.rank), "weight": weight, "electronic": item.electronic})
			pool.total += weight
	# rank 固定原抽样顺序；重排总表、改名称或换包装不会重摇同一天的槽。
	for pool: Dictionary in _pools.values():
		pool.rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.base < b.base if a.rank == b.rank else a.rank < b.rank)

static func has_pool(map_id: String) -> bool:
	_load_pools()
	return _pools.has(map_id)

## 可直接查询地图、日、槽的收藏品，不依赖场景或物理。
static func slot_item(map_id: String, day: int, slot: int) -> String:
	if slot < 0 or slot >= SLOT_COUNT or not has_pool(map_id): return ""
	var pool: Dictionary = _pools[map_id]
	var rng := _rng(map_id, day, slot, "item")
	var roll := rng.randi_range(1, pool.total)
	for item: Dictionary in pool.rows:
		if roll > int(item.weight):
			roll -= int(item.weight)
			continue
		var chances: Vector2i = CONDITION_CHANCES[map_id]
		var condition_roll := rng.randi_range(1, 100)
		var condition := "worn"
		if condition_roll <= chances.x: condition = "broken"
		elif not item.electronic and condition_roll > 100 - chances.y: condition = "intact"
		return Items.keepsake_id(item.base, condition)
	return ""

func _can_interact() -> bool:
	return not get_tree().paused and _enabled.is_valid() and bool(_enabled.call()) \
		and is_instance_valid(_controller) and _controller.machine.current == "swim" \
		and not _controller.transition_frozen and not bool(_map.get_meta("underwater_surface_debug_open", false))

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_action = 0
		_set_near(null)

func suspend_interaction() -> void:
	_action = 0
	_set_near(null)

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if queue_key(code): get_viewport().set_input_as_handled()

## 测试可排入与真实键盘相同的命令；选择目标和物理查询均在下一物理帧重验。
## 附近没有可拾取物时不吃掉 G，避免抢走同一帧的泥土/种子采集。
func queue_key(code: int) -> bool:
	if code != KEY_G and code != KEY_T: return false
	if not _can_interact(): return false
	if code == KEY_T and (not _held.is_valid() or not _release.is_valid()): return false
	if code == KEY_G and not is_instance_valid(_near): return false
	_action = code
	return true

func _physics_process(delta: float) -> void:
	if not _can_interact():
		suspend_interaction()
		return
	if not _initialized:
		_initialized = true
		_day = int(_day_query.call())
		_queue_authored_sites()
		for slot in SLOT_COUNT: _slots_pending.append(slot)
	# The hand-placed items have priority; old daily slots still use their own seed and budget.
	if not _authored_pending.is_empty():
		for i in mini(4, _authored_pending.size()): _spawn_authored(_authored_pending.pop_front())
	else:
		# 固定槽顺序，入水点和当前角色位置不参与随机流或接触验收。
		for i in mini(2, _slots_pending.size()):
			var slot: int = _slots_pending.pop_front()
			_spawn_slot(slot)
	for i in mini(2, _restore_drops.size()):
		var saved: Dictionary = _restore_drops.pop_front()
		_restore_drop(saved)
	_recover_strayed_drops()
	_tick -= delta
	var action := _action
	_action = 0
	if action == KEY_G:
		# 提示中的刚体可能在漂移。只重验它的距离、视线和通路，失效时不改捡旁边的物件。
		_tick = 0.0
		if is_instance_valid(_near) and _nearest_reachable(_near) == _near:
			_pick_near()
		else:
			_set_near(null)
		return
	if action != 0 or _tick <= 0.0:
		_tick = 0.08
		_set_near(_nearest_reachable())
	if action == KEY_T: _throw_held()

## 固定点在游泳开放前由会话传入；不依赖开箱、采集或当日耗损状态。
func reserve_sites(positions: PackedVector3Array) -> void:
	for point in positions:
		_spacing.reserve(Vector2(point.x, point.z))

func _queue_authored_sites() -> void:
	if not _home or _map_id != Snapshot.HOME_MAP_ID: return
	var layout := _map.get_node_or_null("KeepsakeLayout")
	if layout == null: return
	var known := {}
	for group in layout.get_children():
		for child in group.get_children():
			var marker := child as Marker3D
			if marker == null: continue
			var id := str(marker.get_meta("item_id", ""))
			var item := Items.get_item(id)
			var base := str(item.get("base_id", ""))
			if base.is_empty() or not Items.is_keepsake(id) or known.has(base) or item.condition == "repaired" \
					or (item.electronic and item.condition == "intact"):
				push_warning("Invalid or duplicate home keepsake marker: %s" % str(marker.get_path()))
				continue
			known[base] = true
			var origin := marker.global_position
			_spacing.reserve(Vector2(origin.x, origin.z))
			if not bool(_taken.call(_map_id, Snapshot.AUTHORED_SLOT, base)): _authored_pending.append(marker)

func _make_find(item_id: String) -> RigidBody3D:
	if not _home or _map_id != Snapshot.HOME_MAP_ID: return Body.make(item_id, true)
	return Body.make(item_id, true, find_span(item_id))

func _spawn_authored(marker: Marker3D) -> void:
	if not is_instance_valid(marker): return
	var item_id := str(marker.get_meta("item_id", ""))
	var body := _make_find(item_id)
	if body == null: return
	body.call("rest_on_face", str(marker.get_meta("resting_face", "")))
	var plan := _authored_plan(body, marker.global_transform, str(marker.get_meta("room", "")))
	if not plan.has("pose"):
		push_warning("Home keepsake has no safe authored placement: %s (%s)" % [item_id, plan.reason])
		body.free()
		return
	body.set_meta("keepsake_authored_key", Items.get_item(item_id).base_id)
	body.set_meta("keepsake_group", str(marker.get_parent().name))
	body.set_meta("keepsake_stand", plan.stand)
	_add_body(body, plan.pose, Snapshot.AUTHORED_SLOT, true)

func _authored_plan(body: RigidBody3D, authored: Transform3D, room: String) -> Dictionary:
	if not authored.is_finite(): return {"reason": "invalid marker transform"}
	# Check the exact authored column and level. Never fall through to a different storey.
	var point := authored.origin
	var hit := _static_ray(point + Vector3.UP * 0.55, point - Vector3.UP * 0.18)
	if not _site_hit(hit, 0.92, room): return {"reason": "marker is not above its designated surface"}
	var support: Vector3 = hit.position
	if absf(support.y - point.y) > 0.17: return {"reason": "street support outside the authored level tolerance"}
	var normal: Vector3 = hit.normal
	if authored.basis.z.slide(normal).is_zero_approx(): return {"reason": "invalid marker facing"}
	var envelope: Dictionary = body.placement_envelope()
	var bounds: AABB = envelope.bounds
	var pose := _seated_pose(support, normal, authored.basis, bounds, AUTHORED_GAP)
	if not _envelope_supported(pose, bounds, true, room):
		return {"reason": "an edge overhangs the street or intersects a step"}
	if not _envelope_clear(pose, envelope): return {"reason": "item envelope overlaps the scene"}
	var target: Vector3 = body.call("focus_at", pose)
	var stand := _authored_stand(target)
	return {"pose": pose, "stand": stand} if stand.is_finite() else {"reason": "no clear swimming position above the item"}

func _seated_pose(support: Vector3, normal: Vector3, facing: Basis, bounds: AABB, gap: float) -> Transform3D:
	var front_axis := facing.z.slide(normal).normalized()
	var basis := Basis(normal.cross(front_axis).normalized(), normal, front_axis)
	return Transform3D(basis, support + Vector3.UP * ((gap - bounds.position.y) / normal.y))

func _envelope_supported(pose: Transform3D, bounds: AABB, fixed_site: bool, room := "") -> bool:
	# Check the enlarged visible footprint, not just the centre ray or the primitive collider.
	for x: float in [bounds.position.x, bounds.end.x]:
		for z: float in [bounds.position.z, bounds.end.z]:
			var edge := pose * Vector3(x, bounds.position.y, z)
			var hit := _static_ray(edge + Vector3.UP * 0.18, edge - Vector3.UP * 0.22)
			if hit.is_empty() or float(hit.normal.y) < 0.87 or absf(edge.y - float(hit.position.y)) > 0.11: return false
			if fixed_site and not _site_hit(hit, 0.87, room): return false
	return true

func _envelope_clear(pose: Transform3D, envelope: Dictionary) -> bool:
	var bounds: AABB = envelope.bounds
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = envelope.shape
	query.transform = pose.translated_local(bounds.get_center())
	query.collision_mask = STATIC_MASK | Body.ITEM_LAYER
	query.margin = 0.008
	return _space().intersect_shape(query, 1).is_empty()

func _site_hit(hit: Dictionary, slope: float, room: String) -> bool:
	var collider := hit.get("collider") as StaticBody3D
	if not is_instance_valid(collider) or float(hit.normal.y) < slope: return false
	var role: String = collider.get_meta("collision_role", "")
	if room.is_empty(): return role == "city_road"
	# Require the named explorable building at the authored floor, including all four corners.
	var assembly := _map.get_node_or_null(NodePath(str(collider.get_meta("proxy_assembly_path", ""))))
	return role == "city_structure" and assembly != null and assembly.name == room and assembly.has_meta("door")

func _authored_stand(target: Vector3) -> Vector3:
	# Only the swimmer's centre is height-clamped. A low set of items can be reached
	# from open water above without lowering the viewer or modifying collision.
	var stand := Vector3(target.x, maxf(target.y + 1.12, float(_map.get("viewer_min_y")) + 0.10), target.z)
	if stand.distance_squared_to(target) >= REACH * REACH or not _stand_clear(stand): return Vector3.INF
	if not _static_ray(stand, target).is_empty() or not _static_ray(stand, stand + Vector3.UP * 2.0).is_empty(): return Vector3.INF
	return stand

func _anchor(slot: int) -> Vector2:
	return HOME_ANCHORS[slot] if _home else BASIN_ANCHORS[slot]

func _space() -> PhysicsDirectSpaceState3D:
	return get_world_3d().direct_space_state

func _static_ray(from: Vector3, to: Vector3) -> Dictionary:
	return _space().intersect_ray(PhysicsRayQueryParameters3D.create(from, to, STATIC_MASK))

func _spawn_slot(slot: int) -> void:
	var item_id := slot_item(_map_id, _day, slot)
	if item_id.is_empty(): return
	var body := _make_find(item_id)
	if body == null: return
	if _home and _map_id == Snapshot.HOME_MAP_ID:
		var rest := _rng(_map_id, _day, slot, "resting_face")
		body.call("rest_on_face", ["", "", "side", "left", "back"][rest.randi_range(0,4)])
	var rng := _rng(_map_id, _day, slot, "position")
	var anchor := _anchor(slot)
	for sample in SAMPLES_PER_SLOT:
		var radius := rng.randf_range(0.35, (10.0 if _home else 4.0) + float(sample) * 0.55)
		var xz := anchor + Vector2.from_angle(rng.randf_range(0.0, TAU)) * radius
		if sample == SAMPLES_PER_SLOT - 1: xz = anchor
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		if not _spacing.allows(xz): continue
		var ground := _ground_pose(body, xz, basis, true)
		if ground.is_empty(): continue
		# 同日已取的槽仍按原序占位，不能让后面的槽补进空位或重摇。
		_spacing.reserve(xz)
		if bool(_taken.call(_map_id, slot)): break
		_add_body(body, ground.pose, slot)
		return
	body.free()

func _swim_center_in_bounds(point: Vector3) -> bool:
	if _home:
		var bounds: Rect2 = _map.get("terrain_bounds")
		return bounds.has_point(Vector2(point.x, point.z)) and point.y >= float(_map.get("viewer_min_y")) \
			and point.y <= float(_map.call("dive_water_level")) - 0.82
	return point.y >= OldMap.MOVE_MIN_Y and point.y <= OldMap.MOVE_MAX_Y and not bool(_map.call("blocked", point))

func _capsule_query(point: Vector3, motion: Vector3) -> PhysicsShapeQueryParameters3D:
	var capsule := CapsuleShape3D.new()
	capsule.radius = HomeCollision.VIEWER_RADIUS
	capsule.height = HomeCollision.VIEWER_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = STATIC_MASK
	query.transform = Transform3D(Basis.IDENTITY, point)
	query.motion = motion
	return query

func _stand_clear(point: Vector3) -> bool:
	return _swim_center_in_bounds(point) and _space().intersect_shape(_capsule_query(point, Vector3.ZERO), 1).is_empty()

func _ground_pose(body: RigidBody3D, xz: Vector2, basis: Basis, random_slot := false, ceiling := INF) -> Dictionary:
	var water := float(_map.call("dive_water_level"))
	var top := Vector3(xz.x, minf(water - 0.05, ceiling), xz.y)
	var low_y := float(_map.get("viewer_min_y")) - 2.0 if _home else (-76.0 if random_slot else OldMap.MOVE_MIN_Y - 3.0)
	var bottom := Vector3(xz.x, low_y, xz.y)
	var height := _height(body)
	# 真地面不一定在第一层（例如近水面屋檐）；有限次数下探。
	for i in 4:
		if top.y <= bottom.y: break
		var hit := _static_ray(top, bottom)
		if hit.is_empty(): break
		var floor_point: Vector3 = hit["position"]
		var normal: Vector3 = hit["normal"]
		top = floor_point - Vector3.UP * 0.035
		if normal.y < (0.92 if random_slot else 0.86): continue
		if random_slot and _home:
			var home_plan := _home_daily_plan(body, floor_point, normal, basis, water)
			if not home_plan.is_empty(): return home_plan
			continue
		var stand := floor_point + Vector3.UP * maxf(1.08 if _home else 1.55, height + 0.42)
		if not _stand_clear(stand): continue
		if not _static_ray(stand, floor_point + Vector3.UP * (height * 0.45)).is_empty(): continue
		var collider := body.get_node("PhysicsCollision") as CollisionShape3D
		var size := collider.shape.get_debug_mesh().get_aabb().size
		var radius := maxf(size.x, size.z) * 0.62 + (0.14 if random_slot else 0.02)
		if not _footprint_supported(floor_point, clampf(radius, 0.12, 0.49), random_slot): continue
		var pose := Transform3D(basis, floor_point + Vector3.UP * 0.055)
		if not _body_clear(body, pose): continue
		return {"pose": pose}
	return {}

func _home_daily_plan(body: RigidBody3D, support: Vector3, normal: Vector3, facing: Basis, water: float) -> Dictionary:
	var envelope: Dictionary = body.placement_envelope()
	var pose := _seated_pose(support, normal, facing, envelope.bounds, 0.04)
	if not _envelope_supported(pose, envelope.bounds, false) or not _envelope_clear(pose, envelope): return {}
	var stand := _authored_stand(body.call("focus_at", pose))
	# Random finds still require an open swim column. Don't spawn a large object inside a closed floor.
	if not stand.is_finite() or not _static_ray(stand, Vector3(stand.x, water - 0.05, stand.z)).is_empty(): return {}
	return {"pose": pose}

func _footprint_supported(floor_point: Vector3, radius: float, natural: bool) -> bool:
	var probe_count := 8 if natural else 4
	for i in probe_count:
		var axis := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / probe_count)
		var point := floor_point + axis * radius
		var hit := _static_ray(point + Vector3.UP * 0.22, point - Vector3.UP * 0.28)
		if hit.is_empty(): return false
		var normal: Vector3 = hit["normal"]
		var at: Vector3 = hit["position"]
		if normal.y < (0.87 if natural else 0.77) or (natural and absf(at.y - floor_point.y) > 0.13): return false
	return true

func _height(body: RigidBody3D) -> float:
	return maxf(0.16, float(body.call("height")))

func _body_clear(body: RigidBody3D, pose: Transform3D) -> bool:
	for child in body.get_children():
		if not child is CollisionShape3D: continue
		var collision := child as CollisionShape3D
		if collision.shape == null or collision.disabled: continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = collision.shape
		query.transform = pose * collision.transform
		query.collision_mask = STATIC_MASK | Body.ITEM_LAYER
		query.margin = 0.015
		if not _space().intersect_shape(query, 1).is_empty(): return false
	return true

func _add_body(body: RigidBody3D, pose: Transform3D, slot: int, anchored := false) -> void:
	body.freeze = true
	body.continuous_cd = true
	body.set_meta("keepsake_slot", slot)
	add_child(body)
	body.global_transform = pose
	_bodies.append(body)
	# Explicitly anchored finds retain their authored pose. Daily and player drops stay physical.
	if not anchored:
		body.freeze = false
		body.sleeping = false

func _body_focus(body: RigidBody3D) -> Vector3:
	return body.call("focus_point")

func _old_swim_line(from: Vector3, to: Vector3) -> bool:
	var steps := maxi(1, ceili(from.distance_to(to) / 0.4))
	for i in range(1, steps + 1):
		if not _swim_center_in_bounds(from.lerp(to, float(i) / float(steps))): return false
	return true

func _nearest_reachable(only: RigidBody3D = null) -> RigidBody3D:
	var origin: Vector3 = _map.call("dive_position")
	var camera: Camera3D = _controller.get("camera")
	var nearest: RigidBody3D
	var best := INF
	var frame := camera.get_viewport().get_visible_rect() if is_instance_valid(camera) else Rect2()
	for body in _bodies:
		if not is_instance_valid(body) or body.is_queued_for_deletion(): continue
		if only != null and body != only: continue
		var target := _body_focus(body)
		var d := origin.distance_squared_to(target)
		if d >= REACH * REACH: continue
		var score := d
		if is_instance_valid(camera):
			if not camera.is_position_in_frustum(target): continue
			# Closely spaced home finds should be individually selectable by looking at them.
			if _home and frame.size.y > 0.0:
				var aim := camera.unproject_position(target).distance_to(frame.get_center()) / frame.size.y
				if aim < HOME_AIM_RADIUS: score = -1.0 + aim / HOME_AIM_RADIUS * 0.90 + d * 0.006
		if score >= best or not _static_ray(origin, target).is_empty(): continue
		if is_instance_valid(camera) and not _static_ray(camera.global_position, target).is_empty(): continue
		var stand := target
		stand.y = maxf(origin.y, target.y + 0.82)
		if not _stand_clear(stand): continue
		if not _home and not _old_swim_line(origin, stand): continue
		var travel := stand - origin
		if travel.length_squared() > 0.0004:
			var motion := _space().cast_motion(_capsule_query(origin, travel))
			if not motion.is_empty() and motion[0] < 0.999: continue
		nearest = body
		best = score
	return nearest

func _set_near(body: RigidBody3D) -> void:
	if _near == body: return
	if is_instance_valid(_near): _near.call("set_near", false)
	_near = body
	_hint = ""
	if is_instance_valid(_near):
		_near.call("set_near", true)
		_hint = "[G] 拾取 · %s" % Items.label(str(_near.get("item_id")))

func pickup_hint() -> String:
	return _hint if is_instance_valid(_near) and _can_interact() else ""

func pickup_anchor() -> Vector3:
	if pickup_hint().is_empty(): return Vector3.INF
	var bounds: AABB = _near.call("visual_bounds")
	var world_bounds: AABB = _near.global_transform * bounds
	var focus := _body_focus(_near)
	return Vector3(focus.x, maxf(world_bounds.end.y, focus.y) + 0.26, focus.z)

func _pick_near() -> void:
	if not is_instance_valid(_near): return
	var body := _near
	var item_id := str(body.get("item_id"))
	var slot := int(body.get_meta("keepsake_slot", -1))
	var result: Variant = _collect.call(_map_id, slot, item_id, str(body.get_meta("keepsake_authored_key", ""))) \
		if slot == Snapshot.AUTHORED_SLOT else _collect.call(_map_id, slot, item_id)
	if not result is Dictionary or not bool(result.get("ok", false)):
		_notify.call(str(result.get("reason", "无法拾取，物品留在原处")) if result is Dictionary else "无法拾取，物品留在原处")
		return
	_set_near(null)
	_bodies.erase(body)
	body.queue_free()
	var is_selected := _held.is_valid() and str(_held.call()) == item_id
	_notify.call("已拾取：%s%s" % [Items.label(item_id), " · T 丢出" if is_selected else ""])

func _throw_held() -> void:
	var item_id := str(_held.call())
	if not Items.collectible_can(item_id, "throw"):
		_notify.call("没有装备可丢出的道具")
		return
	var count := _restore_drops.size()
	for existing in _bodies:
		if is_instance_valid(existing) and int(existing.get_meta("keepsake_slot", 0)) == -1: count += 1
	if count >= MAX_DROPS:
		_notify.call("此海域暂存的丢出道具已满，请先拾回一些")
		return
	var camera: Camera3D = _controller.get("camera")
	if not is_instance_valid(camera): return
	var forward := -camera.global_basis.z
	forward.y = clampf(forward.y, -0.35, 0.25)
	forward = forward.normalized()
	var body: RigidBody3D = Body.make(item_id, true)
	if body == null: return
	var plan := _throw_plan(body, _map.call("dive_position"), forward)
	if plan.is_empty():
		body.free()
		_notify.call("前方没有安全落点，未丢出道具")
		return
	if not bool(_release.call(item_id)):
		body.free()
		_notify.call("道具仍在背包，未能丢出")
		return
	body.set_meta("keepsake_fallback", plan.fallback)
	_add_body(body, plan.pose, -1)
	body.linear_velocity = plan.direction * 2.5
	body.angular_velocity = camera.global_basis.x * 1.5
	_notify.call("已丢出：%s · 上浮后仍留在此海域" % Items.label(item_id))

func _throw_plan(body: RigidBody3D, origin: Vector3, forward: Vector3) -> Dictionary:
	# Try a shorter release or a slight sideways shift first when the diver is
	# hovering next to stairs or a broken ledge. Never jump floors on a miss.
	for angle: float in [0.0, -0.23, 0.23, -0.46, 0.46]:
		var direction := forward.rotated(Vector3.UP, angle)
		for distance: float in [1.25, 0.92, 0.62]:
			var point := origin + direction * distance
			if not _swim_center_in_bounds(point) or not _static_ray(origin, point).is_empty(): continue
			if not _home and not _old_swim_line(origin, point): continue
			var pose := Transform3D(Basis.IDENTITY, point)
			if not _body_clear(body, pose): continue
			var ground := _ground_pose(body, Vector2(point.x, point.z), Basis.IDENTITY, false, point.y - 0.015)
			if ground.is_empty(): continue
			var fallback: Transform3D = ground.pose
			if fallback.origin.y > point.y or not _static_ray(point, fallback.origin + Vector3.UP * 0.08).is_empty(): continue
			return {"pose": pose, "fallback": fallback, "direction": direction}
	return {}

## 电包丢弃：把收藏品实体留在当前海域，随上浮保存成同一图的临时落物。
## 材料不是收藏品，没有水下包装，由调用方只做背包扣除。
func spawn_discard(item_id: String) -> bool:
	if not Items.is_keepsake(item_id) or not is_instance_valid(_map): return false
	var existing := _restore_drops.size()
	for body in _bodies:
		if is_instance_valid(body) and int(body.get_meta("keepsake_slot", 0)) == -1: existing += 1
	if existing >= MAX_DROPS: return false
	var body: RigidBody3D = Body.make(item_id, true)
	if body == null: return false
	var point: Vector3 = _map.call("dive_position") + Vector3.DOWN * 0.35
	if not _swim_center_in_bounds(point): point = _map.call("dive_position")
	var ground := _ground_pose(body, Vector2(point.x, point.z), Basis.IDENTITY, false, point.y + 0.05)
	var fallback: Transform3D = ground.get("pose", Transform3D(Basis.IDENTITY, point))
	body.set_meta("keepsake_fallback", fallback)
	_add_body(body, Transform3D(Basis.IDENTITY, point), -1)
	body.linear_velocity = Vector3(0.0, -0.4, 0.0)
	return true

func _recover_strayed_drops() -> void:
	var limit := float(_map.get("viewer_min_y")) if _home else OldMap.MOVE_MIN_Y
	for body in _bodies:
		if not is_instance_valid(body) or not body.has_meta("keepsake_fallback"): continue
		var point := body.global_position
		if point.is_finite() and point.y >= limit - 2.5: continue
		body.global_transform = body.get_meta("keepsake_fallback")
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.reset_physics_interpolation()
		body.sleeping = false

func _restore_drop(saved: Dictionary) -> void:
	var body: RigidBody3D = Body.make(str(saved["item_id"]), true)
	if body == null: return
	var fallback: Transform3D = saved["fallback"]
	var last: Vector3 = saved["last"]
	var ground := _ground_pose(body, Vector2(last.x, last.z), fallback.basis, false, last.y + 0.23)
	if not ground.is_empty():
		var settled: Transform3D = ground["pose"]
		# 尽量留在真实落点；不能把墙下、屋内的物品移到它头顶的屋面。
		if absf(settled.origin.y - last.y) < 2.0: fallback = settled
	body.set_meta("keepsake_fallback", fallback)
	_add_body(body, fallback, -1)

## 上浮时移交实际落物与承托回退点，由独立道具模块随海面存档保存。
func dropped_items() -> Array[Dictionary]:
	var result: Array[Dictionary] = _restore_drops.duplicate(true)
	for body in _bodies:
		if not is_instance_valid(body) or int(body.get_meta("keepsake_slot", 0)) != -1: continue
		result.append({"item_id": str(body.get("item_id")), "fallback": body.get_meta("keepsake_fallback"), "last": body.global_position})
	return result

func fixture_state() -> Dictionary:
	var rows: Array[Dictionary] = []
	for body in _bodies:
		if not is_instance_valid(body) or body.is_queued_for_deletion(): continue
		var row := {"slot": int(body.get_meta("keepsake_slot")), "item_id": str(body.get("item_id")), "body": body}
		if row.slot == Snapshot.AUTHORED_SLOT:
			row.merge({"authored_key": body.get_meta("keepsake_authored_key"), "group": body.get_meta("keepsake_group"),
				"stand": body.get_meta("keepsake_stand")})
		rows.append(row)
	return {"day": _day, "ready": _initialized and _authored_pending.is_empty() and _slots_pending.is_empty() and _restore_drops.is_empty(), "supports": _support_count,
		"pending": _slots_pending.duplicate(), "items": rows, "near": _near, "hint": pickup_hint()}
