extends Node3D
## 街道泥土堆、种子袋与沿支撑面爬行的海虫共用一个采集入口。
## 每日按节点 key 记录一次，交给 DiveSession 结算与保存。

const Items = preload("res://src/inventory/item_db.gd")
const REACH := 2.6
const WORM_REACH := 3.6
const PROPS := {
	"soil": preload("res://scenes/components/items/seabed_materials/v001/soil_pile.tscn"),
	"seed": preload("res://scenes/components/items/seabed_materials/v001/seed_cache.tscn"),
	"sea_worm": preload("res://scenes/underwater/sea_worm.tscn"),
}
## 世界展示尺寸：最长可见边。模型本身保持原尺寸，只缩放海底实例，
## 与收藏品「海底可辨认」的取景标准一致；背包物品数量与资产不变。
const DISPLAY_SPAN := {"soil": 1.04, "seed": .76}

var _layout: Node3D
var _map: Node3D
var _map_id: String
var _day := 1
var _enabled: Callable
var _taken: Callable
var _collect: Callable
var _notify: Callable
var _nodes: Array[Dictionary] = []
var _bodies: Array[Node3D] = []
var _near: Node3D
var _hint := ""
var _action := false
var _ready_done := false


func configure(map: Node3D, map_id: String, layout: Node3D, ports: Dictionary) -> void:
	_map = map
	_map_id = map_id
	_layout = layout
	_enabled = ports["enabled"]
	_taken = ports["taken"]
	_collect = ports["collect"]
	_notify = ports["notify"]


func pickup_positions() -> PackedVector3Array:
	var positions := PackedVector3Array()
	for marker: Marker3D in _layout.find_children("*", "Marker3D", true, false):
		positions.append(marker.global_position)
	return positions


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_action = false
		_set_near(null)


func suspend_interaction() -> void:
	_action = false
	_set_near(null)


func _can_interact() -> bool:
	return not get_tree().paused and _enabled.is_valid() and bool(_enabled.call())


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if queue_key(code): get_viewport().set_input_as_handled()


## 与收藏品同一把 G 键；测试可排入同一命令，目标在下一物理帧重验。
## 附近没有采集点时不吃掉 G，避免抢走同一帧的收藏品拾取。
func queue_key(code: int) -> bool:
	if code != KEY_G or not _can_interact() or not is_instance_valid(_near): return false
	_action = true
	return true


func _physics_process(_delta: float) -> void:
	if _layout == null:
		_layout = _map.get_node_or_null("MaterialLayout") if is_instance_valid(_map) else null
	if _layout == null: return
	if not _ready_done:
		_ready_done = true
		_spawn()
	if not _can_interact():
		suspend_interaction()
		return
	_set_near(_nearest())
	if _action:
		_action = false
		_collect_near()


func _spawn() -> void:
	for group in _layout.get_children():
		for child in group.get_children():
			var marker := child as Marker3D
			if marker == null: continue
			var item_id := str(marker.get_meta("item_id", ""))
			var key := str(marker.get_meta("key", marker.name)).to_lower()
			if not PROPS.has(item_id) or key.is_empty():
				push_warning("Invalid seabed material marker: %s" % str(marker.get_path()))
				continue
			_nodes.append({"key": key, "item_id": item_id, "amount": maxi(1, int(marker.get_meta("amount", 1))),
				"pose": marker.global_transform})
			if _taken.is_valid() and bool(_taken.call(_map_id, key)): continue
			var body := _make_prop(item_id, key)
			if body == null: continue
			if item_id == "sea_worm":
				body.set_meta("habitat", marker.get_meta("habitat"))
			body.transform = global_transform.affine_inverse() * marker.global_transform
			add_child(body)
			_bodies.append(body)


func matches_site(key: String, item_id: String, amount: int) -> bool:
	for row in _nodes:
		if row.key == key: return row.item_id == item_id and row.amount == amount
	return false


func _make_prop(item_id: String, key: String) -> Node3D:
	var scene: PackedScene = PROPS[item_id]
	if scene == null:
		push_warning("Missing seabed material prop for " + item_id)
		return null
	var body := scene.instantiate() as Node3D
	body.name = "Material_" + key
	body.set_meta("material_key", key)
	body.set_meta("material_item", item_id)
	if item_id == "sea_worm": return body # Walking rig already uses metres.
	var visual := body.get_node_or_null("Visual") as Node3D
	if visual != null:
		var span := maxf(float(DISPLAY_SPAN.get(item_id, 1.0)), 0.05)
		var size := _visual_size(visual)
		if size > 0.0:
			visual.scale = Vector3.ONE * (span / size)
			body.set_meta("display_span", span)
			# Keep the mesh in contact with the road after settling the soft bags.
			var slopes := {"seed_bridge": -.19, "seed_bridge_east": .12, "seed_far": -.28}
			if slopes.has(key):
				visual.rotation.z = slopes[key]
				var low := INF
				for part in visual.find_children("*", "MeshInstance3D", true, false):
					var pose: Transform3D = visual.transform * part.transform
					for surface in part.mesh.get_surface_count():
						for point: Vector3 in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
							low = minf(low, (pose*point).y)
				if is_finite(low): visual.position.y -= low + .035
	return body


func _visual_size(root: Node3D) -> float:
	var box := AABB()
	var found := false
	for child in root.get_children():
		var node := child as MeshInstance3D
		if node == null or node.mesh == null: continue
		box = node.mesh.get_aabb() if not found else box.merge(node.mesh.get_aabb())
		found = true
	return maxf(box.size.x, maxf(box.size.y, box.size.z)) if found else 0.0


func _nearest() -> Node3D:
	var origin: Vector3 = _map.call("dive_position")
	var best: Node3D
	var distance := INF
	for body in _bodies:
		if not is_instance_valid(body): continue
		var moving := body.has_method("pickup_position")
		var reach := WORM_REACH if moving else REACH
		var point: Vector3 = body.pickup_position() if moving else body.global_position + Vector3.UP * 0.22
		var d := origin.distance_squared_to(point)
		if d > reach * reach or d >= distance: continue
		# 隔着墙体或台阶时不提示，避免隔空采集。
		var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(origin, point, 1))
		if not hit.is_empty(): continue
		distance = d
		best = body
	return best


func _set_near(body: Node3D) -> void:
	if _near == body: return
	_near = body
	_hint = ""
	if body != null:
		var item := str(body.get_meta("material_item", ""))
		_hint = "[G] 抓海虫" if item == "sea_worm" else "[G] 采集 · " + Items.label(item)


func _collect_near() -> void:
	if not is_instance_valid(_near): return
	var key := str(_near.get_meta("material_key", ""))
	var item_id := str(_near.get_meta("material_item", ""))
	var amount := 1
	for row in _nodes:
		if row.key == key: amount = int(row.amount)
	var result: Dictionary = _collect.call(_map_id, key, item_id, amount)
	if not result.get("ok", false):
		_notify.call(str(result.get("reason", "现在无法采集")))
		return
	_bodies.erase(_near)
	_near.queue_free()
	_set_near(null)
	_notify.call("抓到一条海虫" if item_id == "sea_worm" else "已采集：%s ×%d" % [Items.label(item_id), amount])


func pickup_hint() -> String:
	return _hint if is_instance_valid(_near) and _can_interact() else ""


func pickup_anchor() -> Vector3:
	if pickup_hint().is_empty(): return Vector3.INF
	if _near.has_method("pickup_position"):
		return _near.pickup_position() + Vector3.UP * 0.62
	var span := float(_near.get_meta("display_span", 1.0))
	return _near.global_position + Vector3.UP * (0.85 * span)


func fixture_state() -> Dictionary:
	var rows: Array[String] = []
	for body in _bodies:
		if is_instance_valid(body): rows.append(str(body.get_meta("material_key", "")))
	return {"ready": _ready_done, "keys": rows, "hint": pickup_hint(), "near": _near != null,
		"near_key": str(_near.get_meta("material_key", "")) if is_instance_valid(_near) else ""}


func collect_key(key: String) -> bool:
	for body in _bodies:
		if is_instance_valid(body) and str(body.get_meta("material_key", "")) == key:
			_set_near(body)
			_collect_near()
			return true
	return false
