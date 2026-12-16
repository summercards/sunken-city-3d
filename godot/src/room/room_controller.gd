extends Node
## SEA-ROOM 进出房间的会话流程。
##
## 一次进出 = 同一枚圆形黑幕过场（SEA-SLEEP 那枚，只是**不写字**）：
## 合拢 → 全黑时换场景/换机位 → 向外打开。过场期间输入与行走全部锁住，
## 重复点击只执行一次（`busy`）。
##
## 分工：
##   · 床的摆放真值与「在不在屋里」—— `room_service`（唯一所有者）
##   · 房间几何、站位、剖切 —— `room_scene`
##   · 世界显隐、机位接管、时钟不动 —— 本文件
## 不碰时间、不碰经济、不写存档。

const BodyScale = preload("res://src/avatar/avatar_dimensions.gd")

signal entered
signal exited

var busy := false
var busy_query: Callable
var _generation := 0
var service: Node
var room: Node3D
## ActorController 是 RefCounted（不是 Node），这里不能标 Node 类型。
var actor_controller
var cam: Node3D
var curtain: CanvasLayer
var hud: Node
var state: Node
## 进屋时要收起来的世界节点（室外内容），出去时按原样恢复。
var outdoor_nodes: Array = []
## 出门后站回的位置（太阳房入口前的地毯边）。
var exit_position := Vector3.ZERO
var exit_yaw := 0.0

var _hidden: Array = []
var _outdoor_camera := {}
var _bed_wiring_ready := false


func _ready() -> void:
	call_deferred("_ensure_bedside_wiring")


func is_inside() -> bool:
	return service != null and bool(service.inside)


func enter(instant := false) -> void:
	if busy or (busy_query.is_valid() and busy_query.call()) or not is_instance_valid(room) or service == null:
		return
	if bool(service.inside):
		return
	_generation += 1
	var generation := _generation
	busy = true
	if not instant:
		await curtain.cover_blank()
	if generation != _generation: return
	_begin_inside()
	if generation != _generation: return
	if not instant:
		await curtain.uncover_blank()
	if generation != _generation: return
	busy = false
	entered.emit()


## 读档：世界位置已按室外恢复好，这里直接把人、场景和机位拉到室内，不再播过场。
## 和 `enter()` 的区别只有一点 —— 它不看 `service.inside` 的提前返回，因为
## 读档时那个标记本来就已经是 true 了。
func resync_inside() -> void:
	if service == null or not bool(service.inside):
		return
	cancel_transition()
	busy = true
	_begin_inside()
	busy = false
	# 读档只恢复现场；entered 只由实际进门完成发出，不代替玩家回访。


## 读档 / 回标题：世界已经由别处恢复好，这里只把**视觉**拉回室外 ——
## 不挪角色、不发信号、不改区块。和 `exit()` 的区别是它不负责「人怎么出去」。
##
## 读到屋外档时 `inside` 已经是 false，但室外节点仍须解除室内抑制。
func resync_outside() -> void:
	cancel_transition()
	if service == null:
		return
	room.set_active(false)
	_hide_outdoor(false)
	if cam.orbit_only: _restore_outdoor_camera()
	if hud != null:
		hud.set_room_mode(false)


## 开场可在完全遮黑、室外跟随已恢复、开圈尚未取焦点时交接一次机位。
func exit(instant := false, before_open := Callable()) -> void:
	if busy or (busy_query.is_valid() and busy_query.call()) or service == null or not bool(service.inside):
		return
	_generation += 1
	var generation := _generation
	busy = true
	if not instant:
		await curtain.cover_blank()
	if generation != _generation: return
	_begin_outside()
	if generation != _generation: return
	if not instant:
		if before_open.is_valid(): before_open.call()
		if generation != _generation: return
		await curtain.uncover_blank()
	if generation != _generation: return
	busy = false
	exited.emit()


func cancel_transition() -> void:
	_generation += 1
	if busy and is_instance_valid(curtain): curtain.cancel_blank()
	busy = false


func _exit_tree() -> void:
	cancel_transition()


func _begin_inside() -> void:
	_ensure_bedside_wiring()
	if not cam.orbit_only: _store_outdoor_camera()
	if _hidden.is_empty(): _hide_outdoor(true)
	room.set_active(true)
	room.set_camera(cam)
	room.service = service
	room.apply_layout()
	state.enter_zone("room")
	var at: Vector3 = room.entry_position()
	actor_controller.restore_pose({"mode": 0, "player": [at.x, at.y, at.z]})
	_apply_room_camera()
	if hud != null:
		hud.set_room_mode(true)
	service.inside = true


func _begin_outside() -> void:
	room.set_active(false)
	_hide_outdoor(false)
	state.enter_zone("zone1")
	var at := exit_position
	actor_controller.restore_pose({"mode": 0, "player": [at.x, at.y, at.z]})
	if is_instance_valid(actor_controller.actor):
		actor_controller.actor.rotation.y = exit_yaw
	_restore_outdoor_camera()
	if hud != null:
		hud.set_room_mode(false)
	service.inside = false


## 室内机位：绕房间转，而不是钉死一个角度。
##
## `orbit_only` 而不是 `pose_lock` —— 房间只有 5×5 米，玩家想看清床、窗、地毯、
## 门口，必须能自己转过去。所以这里放开**旋转与远近**（右键拖动 / 滚轮），
## 同时把视点钉在房间上（不允许平移）：平移一开，随手一拖镜头就飘出房间，
## 四周全是黑的，那不是自由而是迷路。
##
## `suspend_follow()` 仍然要调：房间里不该跟着角色跑，房间才是主体。
func _apply_room_camera() -> void:
	var pose: Dictionary = room.camera_pose()
	cam.pose_lock = false
	cam.orbit_only = true
	# 环绕的缩放区间是**世界米**，房间整体放大后要跟着放大 ——
	# 否则放大房间后，玩家一滚轮就能把镜头塞进床里。
	var zoom: Vector2 = room.orbit_zoom_range()
	cam.orbit_zoom_min = zoom.x
	cam.orbit_zoom_max = zoom.y
	cam.suspend_follow()
	cam.target = pose.target
	cam.distance = pose.distance
	cam.orbit_dir = pose.dir
	cam.refresh()
	cam.apply_pose()


func _store_outdoor_camera() -> void:
	if cam == null:
		return
	_outdoor_camera = {"target": cam.target, "distance": cam.distance,
		"orbit_dir": cam.orbit_dir, "fov": cam.cam_fov}


func _restore_outdoor_camera() -> void:
	cam.pose_lock = false
	cam.orbit_only = false
	# 缩放区间还给室外默认值（8–24 是室内基准，室外是 9–38）。
	cam.orbit_zoom_min = cam.ORBIT_ZOOM_MIN
	cam.orbit_zoom_max = cam.ORBIT_ZOOM_MAX
	if not _outdoor_camera.is_empty():
		cam.target = _outdoor_camera.target
		cam.distance = _outdoor_camera.distance
		cam.orbit_dir = _outdoor_camera.orbit_dir
		cam.refresh()
	cam.restore_follow(actor_controller.actor)
	cam.target = actor_controller.actor.global_position + Vector3.UP * BodyScale.CAMERA_FOCUS
	cam.apply_pose()


## 醒来在房间里：只挪角色与机位，不换场景（换场景在黑幕里由 sleep 自己完成时间与位置的语义）。
func wake_in_room() -> void:
	if service == null:
		return
	_ensure_bedside_wiring()
	if service.bedside_candidates().is_empty():
		actor_controller.notify("床边空间不足，已在安全的前厅入口醒来；请重新布置床铺")
	var at: Vector3 = room.wake_position()
	actor_controller.restore_pose({"mode": 0, "player": [at.x, at.y, at.z]})
	if is_instance_valid(actor_controller.actor):
		actor_controller.actor.rotation.y = service.facing_yaw()
	room.apply_layout()
	_apply_room_camera()


## 只返回从真实床边到门板前的导航意图。旧档退到前厅时不倒穿关上的门。
func path_to_exit() -> Array:
	if busy or not is_inside(): return []
	var start: Vector3 = actor_controller.actor.global_position
	var forward: Vector3 = room.inner_position().direction_to(room.entry_position())
	var goal: Vector3 = room.to_global(Vector3(0, 0, DoorLeaf.HINGE.z)) - forward * 0.57
	if (goal - start).dot(forward) < 0.0: return []
	return room.bed.approach_path(start, goal)


## SEA-SCENE-BDR-008 在源文件中敞开 168°。四个活动件共用模型空间，
## 只在故事期间绕铰边反旋；不改门框、门槛、碰撞或资源本身。
class DoorLeaf:
	const HINGE := Vector3(-0.585, 0, 2.54)
	var _poses := {}

	func close_in(interior: Node3D) -> void:
		var model := interior.get_node("Shell/Door/Visual")
		for id in ["门扇", "门扇压条_34", "门扇压条_127", "门把手"]:
			var part := model.get_node(NodePath(id)) as Node3D
			_poses[part] = part.transform
		open_to(0.0)

	func open_to(amount: float) -> void:
		var rotation := Basis(Vector3.UP, deg_to_rad(168.0) * (1.0 - amount))
		var turn := Transform3D(rotation, HINGE - rotation * HINGE)
		for part in _poses:
			if is_instance_valid(part): part.transform = turn * _poses[part]

	func restore() -> void:
		for part in _poses:
			if is_instance_valid(part): part.transform = _poses[part]
		_poses.clear()


func _ensure_bedside_wiring() -> void:
	if service == null or room == null:
		return
	service.room_scale = room.global_basis.get_scale().x
	if not _bed_wiring_ready:
		if room.has_method("bed_approach_points"):
			service.route_query = func(start: Vector2, goal: Vector2) -> Array:
				var start_world := room.to_global(Vector3(start.x, 0.0, start.y))
				var goal_world := room.to_global(Vector3(goal.x, 0.0, goal.y))
				var area = room.area_at(start_world, 0.8)
				if area == null:
					return []
				var route: Array = room.ground_space.native_route(start_world, goal_world) if is_instance_valid(room.ground_space) else []
				for index in route.size():
					route[index] = room.to_local(route[index])
				return route
			service.changed.connect(_refresh_bedside_points)
			_bed_wiring_ready = true
	_refresh_bedside_points()


func _refresh_bedside_points() -> void:
	if room == null or service == null:
		return
	var bed: Node3D = room.get_node_or_null("Furnishings/Bed")
	if bed == null:
		return
	var points: Array = []
	for candidate: Dictionary in service.bedside_candidates():
		var local: Vector2 = candidate.point
		points.append(room.to_global(Vector3(local.x, service.bed_position.y, local.y)))
	bed.set_approach_points(points)
	bed.approach_path_query = func(start: Vector3, goal: Vector3) -> Array:
		var local_start := room.to_local(start)
		var local_goal := room.to_local(goal)
		var route: Array = service.bedside_path(Vector2(local_start.x, local_start.z), Vector2(local_goal.x, local_goal.z))
		for index in route.size():
			route[index] = room.to_global(route[index])
		return route


func _hide_outdoor(hidden: bool) -> void:
	if hidden:
		_hidden.clear()
		for node in outdoor_nodes:
			if not is_instance_valid(node):
				continue
			_hidden.append({"node": node, "visible": node.visible,
				"process": node.process_mode})
			node.visible = false
			# 光隐藏不够：有些环境节点会**按时段自己把 visible 设回来**
			# （鸟群 `set_hour` 就是）。它们认这个接口，进屋时被抑制，
			# 出门时解除 —— 否则「在屋里睡到天亮」会有一群海鸥穿过卧室。
			if node.has_method("set_interior_hidden"):
				node.set_interior_hidden(true)
	else:
		for entry in _hidden:
			var node = entry.node
			if not is_instance_valid(node):
				continue
			if node.has_method("set_interior_hidden"):
				# 时段消费者拥有可见性；旧屋外快照不能盖掉当前已恢复的时刻。
				node.set_interior_hidden(false)
			else:
				node.visible = bool(entry.visible)
			node.process_mode = int(entry.process)
		_hidden.clear()
