extends Node
## Owns persistent land/room drops, consumed dive slots and the selected (still bag-owned) item.
## The assembly layer injects all player, time, room and inventory ports.
signal room_item_placed(item_id: String)

const Items = preload("res://src/inventory/item_db.gd")
const Body = preload("res://src/keepsakes/keepsake_body.gd")
const Pickup = preload("res://src/keepsakes/keepsake_pickup.gd")
const RoomUse = preload("res://src/keepsakes/keepsake_room_use.gd")
const Snapshot = preload("res://src/keepsakes/keepsake_snapshot.gd")
const BodyDimensions = preload("res://src/avatar/avatar_dimensions.gd")
const REACH := 2.2

var inventory: Inventory
var actor: Node3D
var room: Node3D
var shore_root: Node3D
var room_root: Node3D
var room_query: Callable
var carry_query: Callable
var enabled_query: Callable
var release_query: Callable
var room_decoration_query: Callable
var room_decoration_plan: Callable
var room_quick_place_plan: Callable
var day_query: Callable
var notify: Callable
var sea_level := 1.12

var _use_actions: Dictionary = {}

var _selected := ""
var _shown := ""
var _held_visual: Node3D
var _next_uid := 1
var _land: Dictionary = {}
var _taken: Dictionary = {}
var _home_taken: Dictionary = {}
var _submerged: Dictionary = {}
var _request := 0
var _busy := false
var _near_wait := 0.0

func configure(bag: Inventory, player: Node3D, world_parent: Node3D, interior: Node3D) -> void:
	inventory = bag
	actor = player
	room = interior
	shore_root = Node3D.new()
	shore_root.name = "OutdoorKeepsakes"
	world_parent.add_child(shore_root)
	if room != null:
		room_root = Node3D.new()
		room_root.name = "RoomKeepsakes"
		room.add_child(room_root)

func is_busy() -> bool:
	return _busy

func held_id() -> String:
	return _selected if inventory != null and inventory.count(_selected) > 0 else ""

func equip(id: String) -> Dictionary:
	if _busy or inventory == null or not Items.is_keepsake(id) or inventory.count(id) <= 0:
		return _rejected("这件收藏品不在背包里")
	if Items.collectible_mount(id) != "right_hand": return _rejected("这件收藏品不能拿在手上")
	if not carry_query.is_valid() or not bool(carry_query.call()):
		return _rejected("请站在岸上或房间里再拿出收藏品")
	_selected = id
	return {"ok": true}

## Main 注入真正的功能所有者；总表不能凭字符串执行命令。
func register_use_action(action_id: String, execute: Callable) -> bool:
	if action_id.is_empty() or not execute.is_valid() or _use_actions.has(action_id): return false
	_use_actions[action_id] = execute
	return true

func _registered_action(id: String, context: String) -> Dictionary:
	var action := Items.collectible_action(id, context)
	if action.is_empty(): return {}
	var execute: Callable = _use_actions.get(action.id, Callable())
	return action if execute.is_valid() else {}

func held_action(id: String) -> Dictionary:
	return _registered_action(id, "held_use")

func has_use_action(id: String) -> bool:
	return not held_action(id).is_empty()

func can_use_held(id: String) -> bool:
	return not _busy and not id.is_empty() and id == held_id() and _shown == id \
		and is_instance_valid(_held_visual) and _held_visual.is_visible_in_tree() \
		and str(actor.call("animation_state")) in ["idle", "walking"] \
		and carry_query.is_valid() and bool(carry_query.call()) and has_use_action(id)

func use_held(id: String) -> Dictionary:
	if not can_use_held(id): return _rejected("需在岸上或房间手持可用的收藏品")
	return _execute_use(held_action(id), id, null)

func _execute_use(action: Dictionary, id: String, body: RigidBody3D) -> Dictionary:
	var execute: Callable = _use_actions.get(action.get("id", ""), Callable())
	if not execute.is_valid(): return _rejected("这件收藏品没有可用功能")
	var result: Variant = execute.call(id, body)
	return result if result is Dictionary else _rejected("这件收藏品当前不能使用")

func stow() -> void:
	_selected = ""
	_clear_hand()

func request_release(place: bool) -> void:
	_request = 2 if place else 1

func _physics_process(delta: float) -> void:
	if not is_instance_valid(actor) or not is_instance_valid(shore_root): return
	if inventory != null and inventory.count(_selected) <= 0: _selected = ""
	var indoors := _inside_room()
	var enabled := enabled_query.is_valid() and bool(enabled_query.call())
	var request := _request
	_request = 0
	_sync_context(indoors)
	_update_hand()
	if request != 0 and enabled:
		var result := _release_on_land(request == 2)
		_say(str(result.get("reason", "")))
	_near_wait -= delta
	var check_near := _near_wait <= 0.0
	if check_near: _near_wait = 0.10
	for row: Dictionary in _land.values():
		var body: RigidBody3D = row.body
		if not is_instance_valid(body) or not body.is_inside_tree(): continue
		var active: bool = (row.space == "room") == indoors
		if not active: continue
		if not row.placed and (not body.global_position.is_finite() or body.global_position.y < row.safe.y - 2.0 \
				or (row.space == "shore" and body.global_position.y < sea_level - 0.15)):
			body.global_transform = Transform3D(Basis.IDENTITY, row.safe)
			body.linear_velocity = Vector3.ZERO
			body.angular_velocity = Vector3.ZERO
			body.reset_physics_interpolation()
			body.sleeping = false
		if check_near: body.call("set_near", enabled and not row.placed and _can_reach(body))

func _sync_context(indoors: bool) -> void:
	shore_root.visible = not indoors
	for row: Dictionary in _land.values():
		var body: RigidBody3D = row.body
		if not is_instance_valid(body): continue
		var active: bool = (row.space == "room") == indoors
		var wanted := _space_layer(str(row.space), active)
		if body.collision_layer == wanted: continue
		body.collision_layer = wanted
		body.collision_mask = Body.LAND_MASK if active else 0
		body.freeze = bool(row.placed) or not active
		if not active: body.call("set_near", false)


## 房间里的已摆陈设额外占用角色阻挡层；岸上落物仍只是可拾取物品，不挡路。
func _space_layer(space: String, active: bool) -> int:
	if not active: return 0
	return (Body.ITEM_LAYER | Body.DECOR_LAYER) if space == "room" else Body.ITEM_LAYER

func _update_hand() -> void:
	var id := held_id() if carry_query.is_valid() and bool(carry_query.call()) else ""
	if Items.collectible_mount(id) != "right_hand": id = ""
	if id == _shown:
		if is_instance_valid(_held_visual): _held_visual.visible = str(actor.call("animation_state")) in ["idle", "walking"]
		return
	_clear_hand()
	if id.is_empty(): return
	var socket: Node3D = actor.get("item_socket")
	if socket == null: return
	var visual := Body.make_held(id)
	if visual == null: return
	socket.add_child(visual)
	_held_visual = visual
	_shown = id
	actor.call("set_carrying_keepsake", true)

func _clear_hand() -> void:
	if is_instance_valid(_held_visual):
		_held_visual.hide()
		_held_visual.queue_free()
	_held_visual = null
	_shown = ""
	if is_instance_valid(actor): actor.call("set_carrying_keepsake", false)

func _inside_room() -> bool:
	return is_instance_valid(room_root) and room_query.is_valid() and bool(room_query.call())

func _space_state() -> PhysicsDirectSpaceState3D:
	return shore_root.get_world_3d().direct_space_state

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _space_state().intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Body.LAND_MASK))

func _can_reach(body: RigidBody3D) -> bool:
	var origin := actor.global_position + Vector3.UP * 0.64
	var target: Vector3 = body.call("focus_point")
	if origin.distance_squared_to(target) <= REACH * REACH and _ray(origin, target).is_empty(): return true
	# A cabinet top can be above the waist. Test the real shoulder height instead of
	# ignoring the cabinet or widening the interaction radius.
	if not _inside_room(): return false
	var shoulder := actor.global_position + Vector3.UP * BodyDimensions.SHOULDER_Y
	return shoulder.distance_squared_to(target) <= REACH * REACH and _ray(shoulder, target).is_empty()

func _by_body(body: RigidBody3D) -> Dictionary:
	if not is_instance_valid(body): return {}
	var row: Dictionary = _land.get(int(body.get_meta("keepsake_uid", 0)), {})
	return row if row.get("body") == body else {}

func _land_available(body: RigidBody3D) -> bool:
	var row := _by_body(body)
	return not _busy and not row.is_empty() and not row.placed and body.is_inside_tree() and body.is_visible_in_tree() \
		and (row.space == "room") == _inside_room() and carry_query.is_valid() and bool(carry_query.call())

func collect_land(body: RigidBody3D) -> Dictionary:
	if not _land_available(body) or not _can_reach(body): return _rejected("请走近后拾取")
	var row := _by_body(body)
	var id: String = body.item_id
	_busy = true
	var reserve: Dictionary = inventory.begin_add_all({id: 1})
	if not reserve.get("ok", false):
		_busy = false
		return reserve
	_land.erase(int(row.uid))
	_retire_land_body(body)
	inventory.commit_add_all(reserve)
	_busy = false
	_say("已拾取：" + Items.label(id))
	return {"ok": true}

## Room decoration mode explicitly selects a placed item and calls this path.
## It does not depend on the normal post-close E pickup interaction.
func reclaim_room_decoration(body: RigidBody3D) -> Dictionary:
	var row := _by_body(body)
	if _busy or row.is_empty() or row.space != "room" or not _inside_room() \
			or not body.is_visible_in_tree() or not room_decoration_query.is_valid() or not room_decoration_query.call():
		return _rejected("这件摆件当前不能收回")
	if Items.collectible_supports(str(body.item_id)) and _pedestal_occupied(body):
		return _rejected("底座上还有摆件，先收回上面的")
	var id: String = body.item_id
	_busy = true
	var reserve: Dictionary = inventory.begin_add_all({id: 1})
	if not reserve.get("ok", false):
		_busy = false
		return reserve
	_land.erase(int(row.uid))
	_retire_land_body(body)
	inventory.commit_add_all(reserve)
	_busy = false
	_say("已收回：" + Items.label(id))
	return {"ok": true}


## 底座上是否还压着别的房间陈设：从对方实际底部向下打一条短射线。
func _pedestal_occupied(pedestal: RigidBody3D) -> bool:
	for row: Dictionary in _land.values():
		var other := row.get("body") as RigidBody3D
		if not is_instance_valid(other) or other == pedestal or str(row.get("space", "")) != "room": continue
		var bounds: AABB = other.placement_envelope().bounds
		var bottom: Vector3 = other.global_transform * Vector3(bounds.get_center().x, bounds.position.y + 0.01, bounds.get_center().z)
		var hit := _space_state().intersect_ray(
			PhysicsRayQueryParameters3D.create(bottom + Vector3.UP * 0.03, bottom - Vector3.UP * 0.12, Body.ITEM_LAYER))
		if hit.get("collider") == pedestal: return true
	return false


func _pose_clear(body: RigidBody3D, pose: Transform3D) -> bool:
	var collider := body.get_node("PhysicsCollision") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.transform = pose * collider.transform
	query.shape = collider.shape
	query.collision_mask = Body.LAND_MASK | Body.ITEM_LAYER
	query.margin = 0.012
	return _space_state().intersect_shape(query, 1).is_empty()

func _launch_plan(body: RigidBody3D, place: bool, indoors: bool) -> Dictionary:
	var from := actor.global_position
	var pivot: Node3D = actor.get("body_pivot")
	var forward := pivot.global_basis.z if is_instance_valid(pivot) else actor.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	if forward.is_zero_approx(): return {}
	var facing := Basis(Vector3.UP, atan2(forward.x, forward.z) + PI)
	var shoulder := from + Vector3.UP * 0.95
	# Release only toward a positively confirmed floor/shelf; check short choices before rejecting.
	for angle: float in [0.0, -0.36, 0.36]:
		var direction := forward.rotated(Vector3.UP, angle)
		for distance: float in ([1.18, 0.93, 0.72] if place else [1.60, 1.28, 0.94]):
			var aim := from + direction * distance
			if place:
				if not room_quick_place_plan.is_valid(): return {}
				var candidate: Dictionary = room_quick_place_plan.call(body, aim, facing)
				if not candidate.get("valid", false): continue
				var resting: Transform3D = candidate.pose
				if not _ray(shoulder, resting.origin + Vector3.UP * 0.10).is_empty(): continue
				return {"pose": resting, "safe": resting.origin, "velocity": Vector3.ZERO}
			var support := _ray(aim + Vector3.UP * 1.32, aim - Vector3.UP * 1.8)
			if support.is_empty() or support.normal.y < 0.74: continue
			var floor_point: Vector3 = support.position
			if not indoors and floor_point.y < sea_level - 0.05: continue
			var safe := floor_point + Vector3.UP * 0.034
			if not _pose_clear(body, Transform3D(facing, safe)): continue
			var start := from + direction * 0.57 + Vector3.UP * 0.92
			var pose := Transform3D(facing, start)
			if not _pose_clear(body, pose) or not _ray(shoulder, start).is_empty(): continue
			if not _ray(start + Vector3.UP * 0.10, safe + Vector3.UP * 0.08).is_empty(): continue
			return {"pose": pose, "safe": safe, "velocity": direction * 2.05 + Vector3.UP * 0.65}
	return {}

## Read-only catalogue; the editor neither owns nor reserves anything in the bag.
func decoration_items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if inventory == null: return result
	for id: String in inventory.ordered_ids():
		if Items.collectible_can(id, "place_room"):
			result.append({"id": id, "label": Items.label(id), "count": inventory.count(id)})
	return result

func decoration_problem(id: String) -> String:
	if _busy: return "正在整理物品，请稍后再试"
	if inventory == null or not Items.is_keepsake(id) or inventory.count(id) <= 0: return "这件收藏品已不在随身背包"
	if not Items.collectible_can(id, "place_room"): return "这件收藏品不支持房间摆放"
	if _land.size() >= Snapshot.MAX_LAND or _next_uid >= 1000000000: return "场景里放了太多收藏品，请先拾回几件"
	return ""

## Commit accepts a semantic point, not a pose asserted by the UI. Called in the physics step.
func place_room_decoration(id: String, surface: String, point: Vector2, yaw: float, pedestal_uid := 0) -> Dictionary:
	if not _inside_room() or not room_decoration_query.is_valid() or not room_decoration_query.call():
		return _rejected("只可在卧室装饰时摆放")
	var problem := decoration_problem(id)
	if not problem.is_empty(): return _rejected(problem)
	if not room_decoration_plan.is_valid(): return _rejected("找不到房间的装饰承托面")
	var pedestal: RigidBody3D = null
	if surface == "pedestal":
		var row: Dictionary = _land.get(pedestal_uid, {})
		pedestal = row.get("body") as RigidBody3D
		if not is_instance_valid(pedestal) or str(row.get("space", "")) != "room" \
				or not pedestal.has_meta("keepsake_uid") or not Items.collectible_supports(str(pedestal.item_id)):
			return _rejected("底座已经不在房间里，物品仍在背包")
	# 房间陈设与家园海底用同一展示尺寸；手持和其它海域仍是原模型。
	var body := Body.make(id, false, Body.display_span(id))
	if body == null: return _rejected("无法载入摆件，仍留在背包")
	var plan: Dictionary = room_decoration_plan.call(body, surface, point, yaw, pedestal)
	if not plan.get("valid", false):
		body.free()
		return _rejected(str(plan.get("reason", "这个位置不能摆放")))
	var pose: Transform3D = plan.pose
	var result := _commit_land(body, "room", pose, pose.origin, true)
	if result.ok: _say("已摆放：" + Items.label(id))
	return result

func _release_on_land(place: bool) -> Dictionary:
	var id := held_id()
	if _busy or id.is_empty(): return _rejected("请先在背包里选一件收藏品拿在手上")
	if not release_query.is_valid() or not bool(release_query.call()): return _rejected("请站稳后再放下收藏品")
	var indoors := _inside_room()
	if place and not indoors: return _rejected("在房间里可以摆放收藏品，岸上按 T 丢出")
	if not Items.collectible_can(id, "place_room" if place else "throw"):
		return _rejected("这件收藏品不支持这项操作")
	if _land.size() >= Snapshot.MAX_LAND or _next_uid >= 1000000000: return _rejected("场景里放了太多收藏品，请先拾回几件")
	var body := Body.make(id, false, Body.display_span(id) if indoors else 0.0)
	if body == null: return _rejected("无法载入这件收藏品，仍留在背包")
	var plan := _launch_plan(body, place, indoors)
	if plan.is_empty():
		body.free()
		return _rejected("前方没有安全的支撑面，收藏品仍在背包")
	var result := _commit_land(body, "room" if indoors else "shore", plan.pose, plan.safe, place, plan.velocity)
	if result.ok: _say(("已摆放：" if place else "已丢出：") + Items.label(id))
	return result

func _commit_land(body: RigidBody3D, space: String, pose: Transform3D, safe: Vector3, placed: bool, speed := Vector3.ZERO) -> Dictionary:
	var id: String = body.item_id
	_busy = true
	var uid := _next_uid
	var previous := _selected
	_install(body, uid, space, pose, safe, placed)
	_next_uid += 1
	if _selected == id: _selected = ""
	var exchanged := inventory.exchange({id: 1}, {})
	if not exchanged.ok:
		_land.erase(uid)
		_next_uid = uid
		_retire_land_body(body)
		_selected = previous
		_busy = false
		return exchanged
	if previous == id: _clear_hand()
	if not placed:
		body.linear_velocity = speed
		body.angular_velocity = Vector3(1.8, 1.4, 0.65)
		actor.call("animate_keepsake_throw")
	_busy = false
	if placed and space == "room": room_item_placed.emit(id)
	return {"ok": true, "uid": uid}

func _retire_land_body(body: RigidBody3D) -> void:
	body.hide()
	body.collision_layer = 0
	body.collision_mask = 0
	body.queue_free()

func _install(body: RigidBody3D, uid: int, space: String, pose: Transform3D, safe: Vector3, placed: bool) -> void:
	var parent := room_root if space == "room" else shore_root
	body.top_level = true # Room parent is scaled; keep the rigid body in world metres.
	body.freeze = true
	body.set_meta("keepsake_uid", uid)
	parent.add_child(body)
	body.global_transform = pose
	body.reset_physics_interpolation()
	# 已摆物只能在装饰中收回；能否在日常近距使用由登记的能力和品相决定。
	if space != "room" or not placed:
		var trigger := Pickup.new()
		trigger.name = "PickupTrigger"
		trigger.id = "keepsake/%d" % uid
		trigger.label = Items.label(str(body.item_id))
		trigger.verb = "拾取"
		trigger.interaction_context = space
		trigger.focus_anchor = "node"
		trigger.focus_offset = Vector3.UP * float(body.call("height")) * 0.33
		trigger.focus_radius = REACH
		trigger.auto_radius = false
		trigger.available = func() -> bool: return _land_available(body) and _can_reach(body)
		trigger.pickup = collect_land.bind(body)
		body.add_child(trigger)
	else:
		_install_room_use(body, uid)
	_land[uid] = {"uid": uid, "body": body, "space": space, "safe": safe, "placed": placed}
	var active := (space == "room") == _inside_room()
	body.collision_layer = _space_layer(space, active)
	body.collision_mask = Body.LAND_MASK if active else 0
	body.freeze = placed or not active
	if not body.freeze: body.sleeping = false

func _install_room_use(body: RigidBody3D, uid: int) -> void:
	var item_id := str(body.item_id)
	var action := _registered_action(item_id, "room_use")
	if action.is_empty(): return
	var trigger := RoomUse.new()
	trigger.name = "UseTrigger"
	trigger.id = "keepsake_use/%d" % uid
	trigger.label = Items.label(item_id)
	trigger.verb = str(action.get("label", "使用"))
	trigger.interaction_context = "room"
	trigger.focus_anchor = "node"
	trigger.focus_offset = Vector3.UP * float(body.call("height")) * 0.33
	trigger.focus_radius = REACH
	trigger.auto_radius = false
	trigger.available = _room_use_available.bind(body)
	trigger.use = _use_room_item.bind(body)
	body.add_child(trigger)

func _room_use_available(body: RigidBody3D) -> bool:
	var row := _by_body(body)
	return not _busy and not row.is_empty() and row.space == "room" and row.placed and _inside_room() \
		and body.is_visible_in_tree() and enabled_query.is_valid() and bool(enabled_query.call()) \
		and not _registered_action(str(body.item_id), "room_use").is_empty() and _can_reach(body)

func _use_room_item(body: RigidBody3D) -> Dictionary:
	if not _room_use_available(body): return _rejected("请关闭装饰并靠近可用的收藏品")
	var id := str(body.item_id)
	var result := _execute_use(_registered_action(id, "room_use"), id, body)
	if result.get("ok", false): _say(str(result.get("message", "")))
	return result

func _day() -> int:
	return maxi(1, int(day_query.call())) if day_query.is_valid() else 1

func dive_taken(map_id: String, slot: int, home_key := "") -> bool:
	if slot == Snapshot.AUTHORED_SLOT:
		return map_id == Snapshot.HOME_MAP_ID and _home_taken.has(home_key)
	var row: Dictionary = _taken.get(map_id, {})
	return slot >= 0 and slot < Snapshot.SLOTS and int(row.get("day", 0)) == _day() and (int(row.get("mask", 0)) & (1 << slot)) != 0

func collect_dive(map_id: String, slot: int, item_id: String, home_key := "") -> Dictionary:
	if _busy or not Items.is_keepsake(item_id) or slot < Snapshot.AUTHORED_SLOT or slot >= Snapshot.SLOTS \
			or dive_taken(map_id, slot, home_key):
		return _rejected("无法拾取这件收藏品")
	# -1 是玩家自己的落物；固定点和每日槽都不能凭空生成已修复件。
	if slot != -1 and Items.get_item(item_id).condition == "repaired":
		return _rejected("修好的旧物不会自然刷新")
	if slot == Snapshot.AUTHORED_SLOT:
		var item := Items.get_item(item_id)
		if map_id != Snapshot.HOME_MAP_ID or home_key != item.base_id or _home_taken.size() >= Snapshot.MAX_HOME_AUTHORED \
				or (item.electronic and item.condition == "intact"):
			return _rejected("家园海底的定点收藏品无效")
	elif not home_key.is_empty():
		return _rejected("收藏品出处无效")
	_busy = true
	var reserve: Dictionary = inventory.begin_add_all({item_id: 1})
	if not reserve.get("ok", false):
		_busy = false
		return reserve
	if slot >= 0:
		var day := _day()
		var row: Dictionary = _taken.get(map_id, {})
		var bits := int(row.get("mask", 0)) if int(row.get("day", 0)) == day else 0
		_taken[map_id] = {"day": day, "mask": bits | (1 << slot)}
	elif slot == Snapshot.AUTHORED_SLOT:
		_home_taken[home_key] = true
	if held_id().is_empty() and Items.collectible_mount(item_id) == "right_hand": _selected = item_id
	inventory.commit_add_all(reserve)
	_busy = false
	return {"ok": true}

func release_dive(id: String) -> bool:
	if _busy or id.is_empty() or id != held_id() or not Items.collectible_can(id, "throw"): return false
	_busy = true
	_selected = ""
	var ok: bool = inventory.exchange({id: 1}, {}).ok
	if not ok: _selected = id
	_busy = false
	return ok

func dive_drops(map_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Dictionary in _submerged.get(map_id, []):
		result.append({"item_id": row.item_id, "fallback": Snapshot.unpack_pose(row.fallback), "last": Snapshot.unpack_vector(row.last)})
	return result

func store_dive_drops(map_id: String, drops: Array[Dictionary]) -> void:
	if drops.is_empty():
		_submerged.erase(map_id)
		return
	var rows: Array[Dictionary] = []
	for row in drops:
		var fallback: Transform3D = row.fallback
		var last: Vector3 = row.last
		if not last.is_finite() or last.distance_squared_to(fallback.origin) > 1000000: last = fallback.origin
		rows.append({"item_id": row.item_id, "fallback": Snapshot.pack_pose(fallback), "last": Snapshot.pack_vector(last)})
	_submerged[map_id] = rows

func _local_pose(pose: Transform3D, interior: bool) -> Transform3D:
	if not interior: return pose
	return Transform3D(room.global_basis.orthonormalized().inverse() * pose.basis, room.to_local(pose.origin))

func _world_pose(pose: Transform3D, interior: bool) -> Transform3D:
	if not interior: return pose
	return Transform3D(room.global_basis.orthonormalized() * pose.basis, room.to_global(pose.origin))

func to_dict() -> Dictionary:
	var records: Array = []
	for row: Dictionary in _land.values():
		var body: RigidBody3D = row.body
		if not is_instance_valid(body): continue
		var position_now := body.global_transform
		if not position_now.is_finite(): position_now = Transform3D(Basis.IDENTITY, row.safe)
		var indoors: bool = row.space == "room"
		var safe: Vector3 = room.to_local(row.safe) if indoors else row.safe
		records.append({"uid": row.uid, "item_id": body.item_id, "space": row.space, "pose": Snapshot.pack_pose(_local_pose(position_now, indoors)),
			"safe": Snapshot.pack_vector(safe), "placed": row.placed})
	var data := {"version": 1, "next_uid": _next_uid, "land": records, "taken": _taken.duplicate(true), "submerged": _submerged.duplicate(true)}
	if not _home_taken.is_empty():
		var keys := _home_taken.keys()
		keys.sort()
		data.home_taken = keys
	return data

func from_dict(data: Dictionary) -> bool:
	if Snapshot.validate(data) != "": return false
	# Resolve all candidate visuals before discarding any live bodies.
	var prepared: Array[RigidBody3D] = []
	for row: Dictionary in data.land:
		var spans_room: bool = row.space == "room"
		var body := Body.make(str(row.item_id), false, Body.display_span(str(row.item_id)) if spans_room else 0.0) \
			if not spans_room or is_instance_valid(room_root) else null
		if body == null:
			for candidate in prepared: candidate.free()
			return false
		prepared.append(body)
	for row: Dictionary in _land.values():
		var body: RigidBody3D = row.body
		if is_instance_valid(body): _retire_land_body(body)
	_land.clear()
	_next_uid = int(data.next_uid)
	_taken = data.taken.duplicate(true)
	_home_taken.clear()
	for key: String in data.get("home_taken", []): _home_taken[key] = true
	_submerged = data.submerged.duplicate(true)
	_request = 0
	stow()
	for i in prepared.size():
		var row: Dictionary = data.land[i]
		var indoors: bool = row.space == "room"
		var safe := Snapshot.unpack_vector(row.safe)
		if indoors: safe = room.to_global(safe)
		_install(prepared[i], int(row.uid), str(row.space), _world_pose(Snapshot.unpack_pose(row.pose), indoors), safe, bool(row.placed))
	return true

func capture_runtime() -> Dictionary:
	return {"selected": held_id()}

func restore_runtime(data: Dictionary) -> void:
	_selected = str(data.get("selected", ""))

func fixture_state() -> Dictionary:
	var world: Array[RigidBody3D] = []
	var interior: Array[RigidBody3D] = []
	for row: Dictionary in _land.values():
		if not is_instance_valid(row.body): continue
		if row.space == "room": interior.append(row.body)
		else: world.append(row.body)
	return {"held": held_id(), "world": world, "room": interior}

func _rejected(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}

func _say(text: String) -> void:
	if not text.is_empty() and notify.is_valid(): notify.call(text)
