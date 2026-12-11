@tool
extends "res://src/world/zone_scene.gd"
## SEA-ROOM 房间壳。
##
## 复用海上区块的空间声明和泊位接口，
## 所以「在房间里点地面走路」「交互判定」「存档位置校验」都不需要另开一条通道 ——
## 房间只是又一个区块，`zone_id="room"`。
##
## 这里只管房间自己的几何关系：地板高度、入口/醒来站位、剖切、床铺布局落地。
## 过场与显隐归 `room_controller`；床的摆放真值归 `room_service`。
## 装饰只公布正式地板与指定柜面的形状/范围，不保存或者生成库存物件。

const CUTAWAY = preload("res://src/room/room_cutaway.gd")
const ROOM_RULES = preload("res://src/room/room_service.gd")
const HOME_PLAN = preload("res://src/home_expansion/plan.gd")
const REAR_WING_SCRIPT = preload("res://src/home_expansion/rear_wing.gd")
const SHELL_DEPTH := 5.0
const WALL_COLLISION_MESHES := ["WallWindow/Visual/后墙", "WallDoor/Visual/前墙",
	"WallEast/Visual/东墙", "WallWest/Visual/西墙", "Porch/Visual/前厅玻璃_东",
	"Porch/Visual/前厅玻璃_西", "Porch/Visual/前厅正面玻璃_右", "Porch/Visual/前厅正面玻璃_左"]

func _collision_mesh_paths(include_rear_wall := true) -> Array[String]:
	var paths: Array[String] = []
	for path: String in WALL_COLLISION_MESHES:
		if not include_rear_wall and path == "WallWindow/Visual/后墙": continue
		paths.append(path)
	return paths
var _rear_extension := 0.0
var _base_shell_poses := {}
var _base_floor_size := Vector3.ZERO
var _base_wall_shape: Shape3D
var _base_walk_rects: Array
var _base_window_light_z := 0.0
var rear_wing: Node3D
var _home_level := 1
var _cutaway_roofs: Array = []
var _cutaway_entries: Array = []

## 进入房间后玩家出现的位置：玻璃前厅里，正对着门。先站在这儿再走进屋。
const ENTRY_LOCAL := Vector3(0.0, 0.0, 3.25)
## 门内一步（醒来、从外面放回室内时的干净落点）。
const INNER_LOCAL := Vector3(0.0, 0.0, 1.95)

## 玻璃前厅的顶构件名（Blender 组件里的对象名）。它们和天花一样属于「顶面」，
## 相机从上方看时必须一起收起，否则斜玻璃顶会把整个室内挡掉。
const PORCH_ROOF_NAMES := ["前厅玻璃顶", "前厅檐口"]

## 前厅各件的朝外法线。前厅不是「一面墙」，是四片带法线的面：
## 正面（+Z）、东西两侧（±X）。它们和房间的墙走同一套规则 ——
## 相机在哪一侧就收哪一片。用「整排按 Z 阈值收」的写法在转镜头时会出错：
## 相机转到侧后方时，正面玻璃被收了、两侧玻璃却还在，
## 于是有一片半透明的暗玻璃斜插在房间中央（实测截图里就是这样）。
## 值 = [朝外法线, 该面到房间中心的距离]。距离必须按实际尺寸给 ——
## 剖切判据是「相机越过这面墙没有」，用房间墙的 2.5 米套到 1.8 米进深的前厅上，
## 侧玻璃就几乎永远收不掉。
##   · 正面在 z≈+2.70（前厅从 +2.66 到 +4.48，正面玻璃贴着靠内那一端）；
##   · 东西两侧玻璃在 x≈±1.72。
const PORCH_NORMALS := {
	"前厅正面玻璃": [Vector3(0.0, 0.0, 1.0), 2.70],
	"前厅门洞立框": [Vector3(0.0, 0.0, 1.0), 2.70],
	"前厅上圈梁": [Vector3(0.0, 0.0, 1.0), 2.70],
	"前厅立柱": [Vector3(0.0, 0.0, 1.0), 2.70],
	"前厅玻璃_东": [Vector3(1.0, 0.0, 0.0), 1.72],
	"前厅玻璃_西": [Vector3(-1.0, 0.0, 0.0), 1.72],
	# 侧圈梁是细长白杆，贴着玻璃内侧。不跟着收的话，镜头一低就从左下角
	# 斜着横过整个房间（实测截图里那根白条）。
	"前厅侧圈梁_172": [Vector3(1.0, 0.0, 0.0), 1.72],
	"前厅侧圈梁_-172": [Vector3(-1.0, 0.0, 0.0), 1.72],
}

const WALLS := {
	"Shell/WallWindow": Vector3(0.0, 0.0, -1.0),
	"Shell/WallDoor": Vector3(0.0, 0.0, 1.0),
	# 门框与门扇跟着前墙一起收：前墙藏起来之后，光留一圈门框就是悬在空中的白框。
	"Shell/Door": Vector3(0.0, 0.0, 1.0),
	"Shell/WallEast": Vector3(1.0, 0.0, 0.0),
	"Shell/WallWest": Vector3(-1.0, 0.0, 0.0),
}

var service: Node
var camera: Camera3D
## 角色位置查询（`func() -> Node3D`），传给剖切。见 `set_actor_query`。
var actor_query: Callable
## 每个碰撞体自己的层/掩码，进出房间时整体开关（见 set_active）。
var _bodies: Array = []
## 房间里的可交互物（床）。必须在进屋时明确登记 —— 只遍历「已经在组里」的节点
## 会把已经退出组的那些永远留在组外，床就再也点不到了。
var _interactables: Array = []
var bed: Node3D
var _cutaway: Node3D
var sun_source: DirectionalLight3D
@onready var _window_sun := get_node_or_null("Lights/WindowSun") as SpotLight3D


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or _window_sun == null or not is_instance_valid(sun_source):
		return
	# Position and direction are authored at the opening; energy and colour follow the world sun.
	_window_sun.light_energy = sun_source.light_energy * 2.8 if sun_source.is_visible_in_tree() else 0.0
	_window_sun.light_color = sun_source.light_color


func _ready() -> void:
	if rear_wing == null:
		rear_wing = REAR_WING_SCRIPT.new()
		rear_wing.name = "RearWing"
		add_child(rear_wing)
		rear_wing.configure(self)
	# 站立面高度直接取本节点的世界高度：房间摆在世界哪个位置都可以，
	# 不用在场景文件和装配文件里各写一遍同一个数字（两处不一致时最难查）。
	var areas := get_node_or_null("WalkAreas")
	if areas != null:
		for child in areas.get_children():
			if "surface_y" in child:
				child.surface_y = global_position.y
	super._ready()
	bed = get_node_or_null("Furnishings/Bed")
	for body in find_children("*", "CollisionObject3D", true, false):
		if is_instance_valid(rear_wing) and rear_wing.is_ancestor_of(body): continue
		_bodies.append({"node": body,
			"layers": Vector2i(body.collision_layer, body.collision_mask)})
	for node in find_children("*", "", true, false):
		if node.has_method("focus_position") and node.has_method("interact"):
			_interactables.append(node)
	_cutaway = get_node_or_null("Cutaway")
	if _cutaway != null and not Engine.is_editor_hint():
		var entries: Array = []
		for path in WALLS:
			var wall := get_node_or_null(path)
			if wall != null:
				entries.append({"node": wall, "normal": WALLS[path]})
		var roofs: Array = []
		var ceiling := get_node_or_null("Shell/Ceiling")
		if ceiling != null:
			roofs.append(ceiling)
		var porch := get_node_or_null("Shell/Porch")
		if porch != null:
			for node in porch.find_children("*", "Node3D", true, false):
				var label := String(node.name)
				# The former decorative skirt is replaced by the visible, solid PorchGuard.
				if label == "前厅裙墙":
					node.hide()
					continue
				if label.begins_with("前厅顶椽"):
					roofs.append(node)
					continue
				var is_roof := false
				for prefix in PORCH_ROOF_NAMES:
					if label.begins_with(prefix):
						roofs.append(node)
						is_roof = true
						break
				if is_roof:
					continue
				for prefix in PORCH_NORMALS:
					if label.begins_with(prefix):
						var face: Array = PORCH_NORMALS[prefix]
						entries.append({"node": node, "normal": face[0], "offset": face[1],
							"margin": CUTAWAY.PORCH_MARGIN, "porch": true})
						break
		if is_instance_valid(rear_wing):
			entries.append_array(rear_wing.cutaway_entries())
			roofs.append_array(rear_wing.roof_nodes())
		_cutaway.configure(camera, entries, roofs, 2.75)
		_cutaway.actor_query = actor_query
		_cutaway_roofs = roofs
		_cutaway_entries = entries
	if not Engine.is_editor_hint():
		for key in ["Floor", "Ceiling", "WallEast", "WallWest", "WallWindow"]:
			_base_shell_poses[key] = get_node("Shell/" + key).transform
		var floor_shape := get_node("Shell/Floor/RoomFloorCollision/Shape") as CollisionShape3D
		_base_floor_size = (floor_shape.shape as BoxShape3D).size
		floor_shape.shape = floor_shape.shape.duplicate()
		_base_wall_shape = (get_node("Shell/WallCollision/Mesh") as CollisionShape3D).shape
		_base_walk_rects = get_node("WalkAreas/Walk_room_floor").rects.duplicate()
		_base_window_light_z = _window_sun.position.z


func bedroom_depth_for_level(level: int) -> float:
	return (SHELL_DEPTH + float(HOME_PLAN.layout(level).rear_extension)) * uniform_scale()


## Project the completed construction tier. Keep the porch, furniture and room-local save frame fixed.
func set_home_upgrade_level(level: int) -> void:
	if not HOME_PLAN.released(level) or _base_shell_poses.is_empty(): return
	if level == _home_level: return
	var tier := level
	var layout := HOME_PLAN.layout(tier)
	var extension: float = layout.rear_extension
	_home_level = tier
	if is_instance_valid(rear_wing):
		rear_wing.set_level(tier)
	_rear_extension = extension
	var depth_ratio := 1.0 + extension / SHELL_DEPTH
	for key: String in _base_shell_poses:
		var part := get_node("Shell/" + key) as Node3D
		var pose: Transform3D = _base_shell_poses[key]
		if key == "WallWindow":
			pose.origin.z -= extension
		else:
			# Keep the original front plane at +2.5 m. Stretch only the envelope, not furniture.
			pose.basis = pose.basis.scaled(Vector3(1.0, 1.0, depth_ratio))
			pose.origin.z = pose.origin.z * depth_ratio - extension * 0.5
		part.transform = pose
	# Shrink the child's local depth to compensate for the floor root's visual stretch.
	var floor_shape := get_node("Shell/Floor/RoomFloorCollision/Shape") as CollisionShape3D
	var box := floor_shape.shape as BoxShape3D
	box.size = Vector3(_base_floor_size.x, _base_floor_size.y, (_base_floor_size.z + extension) / depth_ratio)
	var wall := get_node("Shell/WallCollision/Mesh") as CollisionShape3D
	if extension <= 0.0:
		wall.shape = _base_wall_shape
	else:
		var shell := get_node("Shell") as Node3D
		var inverse := shell.global_transform.affine_inverse()
		var faces := PackedVector3Array()
		var include_old_rear_wall: bool = layout.rear_wing.is_empty()
		for path: String in _collision_mesh_paths(include_old_rear_wall):
			var mesh := shell.get_node(path) as MeshInstance3D
			var pose := inverse * mesh.global_transform
			for vertex: Vector3 in mesh.mesh.get_faces(): faces.append(pose * vertex)
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		wall.shape = shape
	_window_sun.position.z = _base_window_light_z - extension
	_window_sun.visible = layout.rear_wing.is_empty()
	var walk := get_node("WalkAreas/Walk_room_floor")
	var rects := _base_walk_rects.duplicate()
	var floor_rect: Rect2 = rects[0]
	floor_rect.position.y -= extension
	floor_rect.size.y += extension
	rects[0] = floor_rect
	walk.rects = rects
	rebuild_ground(walk)
	if _cutaway != null:
		for entry: Dictionary in _cutaway.walls:
			if entry.node == get_node("Shell/WallWindow"):
				entry.offset = CUTAWAY.WALL_OFFSET + extension
				entry["disabled"] = not layout.rear_wing.is_empty()
		_cutaway.refresh()
		if visible and is_instance_valid(camera) and camera.orbit_only:
			var pose := camera_pose()
			var zoom := orbit_zoom_range()
			camera.target = pose.target
			camera.orbit_zoom_min = zoom.x
			camera.orbit_zoom_max = zoom.y
			camera.distance = pose.distance
			camera.orbit_dir = pose.dir
			camera.refresh()
			camera.apply_pose()


## 房间在世界里的开关。
##
## 三件事必须一起做，缺一件都会在室外留下痕迹：
##   1. 隐藏几何并停掉处理；
##   2. 退出交互组 —— 否则站在甲板上会点得到 12 米高处的床；
##   3. **关掉碰撞层** —— 静态体的碰撞注册在物理服务器上，跟 `visible` 无关。
##      房间挂载在 `World/Interior`，它的地面碰撞体在屋外仍然存在；
##      以后只要有人在那个高度有可走面，就会撞到一层看不见的地板。
func set_active(on: bool) -> void:
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for node in _interactables:
		if not is_instance_valid(node):
			continue
		if on:
			if not node.is_in_group("interactable"):
				node.add_to_group("interactable")
		elif node.is_in_group("interactable"):
			node.remove_from_group("interactable")
	for body in find_children("*", "CollisionObject3D", true, false):
		for entry in _bodies:
			if entry.node == body:
				var layers: Vector2i = entry.layers
				body.set_deferred("collision_layer", layers.x if on else 0)
				body.set_deferred("collision_mask", layers.y if on else 0)
				break
	if is_instance_valid(rear_wing): rear_wing.set_room_active(on)
	if on and _cutaway != null:
		_cutaway.refresh()


func set_camera(cam: Camera3D) -> void:
	camera = cam
	if _cutaway != null:
		_cutaway.camera = cam
		_cutaway.refresh()


## 剖切要同时看角色站在墙的哪一侧（见 `room_cutaway.actor_query`）。
## 由 `room_controller` 注入 —— 房间自己不持有角色，也不该去猜。
func set_actor_query(query: Callable) -> void:
	actor_query = query
	if _cutaway != null:
		_cutaway.actor_query = query
		_cutaway.refresh()


func set_decoration_view(on: bool) -> void:
	if is_instance_valid(_cutaway):
		_cutaway.decoration_view = on
		_cutaway.refresh()


func room_door_clearances() -> Array[Rect2]:
	var result: Array[Rect2] = [ROOM_RULES.door_clearance()]
	if is_instance_valid(rear_wing):
		result.append_array(rear_wing.door_clearances())
	return result


func decoration_surfaces() -> Dictionary:
	var walk := get_node("WalkAreas/Walk_room_floor")
	var floor_rect: Rect2 = walk.rects.front()
	var shelf := get_node("Furnishings/Shelf/DecorationSurface") as Marker3D
	var center := to_local(shelf.global_position)
	var half: Vector2 = shelf.get_meta("half_extents")
	var result := {"floor": {"body": get_node("Shell/Floor/RoomFloorCollision"), "area": floor_rect, "y": 0.0,
		"label": "卧室地面", "coverings": _rug_coverings()},
		"shelf": {"body": get_node("Furnishings/ShelfBlock"), "area": Rect2(Vector2(center.x, center.z) - half, half * 2.0),
			"y": center.y, "label": "矮柜台面"}, "walls": get_node("Shell/WallCollision"),
		"wall_bodies": [] as Array[StaticBody3D], "room_door_clearances": room_door_clearances()}
	if is_instance_valid(rear_wing):
		result.wall_bodies.append_array(rear_wing.wall_bodies())
		for id in ["reading_floor", "craft_floor"]:
			var surface: Dictionary = rear_wing.floor_surface(id)
			if not surface.is_empty(): result[id] = surface
	return result


## Rug layers are presentation over the same physical floor. Read their actual tops so small items
## sit on the textile instead of partly disappearing into it, without adding a step to walk across.
func _rug_coverings() -> Array[AABB]:
	var result: Array[AABB] = []
	var inverse := global_transform.affine_inverse()
	for mesh: MeshInstance3D in get_node("Furnishings/Rug").find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh != null: result.append((inverse * mesh.global_transform) * mesh.get_aabb())
	return result


func is_active() -> bool:
	return visible


## 固定机位：从玻璃前厅一侧斜上方看进屋里。
## 相机在房顶以上 → 天花收起；在南侧 → 前墙收起（见 room_cutaway）。
## 进房间时的默认机位。玩家之后可以右键拖动绕房间转、滚轮拉近拉远
## （见 `OrbitCam.orbit_only`），这里只定「一进来看到什么」。
##
## 视点与距离都按**建模尺寸**给，再乘整间房的 scale —— 房间放大时构图自动跟着走，
## 不会因为改了 scale 就变成「镜头贴脸」。
##
## 给前厅护栏和门口图标留出画面边距。
const CAMERA_TARGET_LOCAL := Vector3(0.0, 0.70, 0.72)
const CAMERA_DISTANCE := 15.5
const CAMERA_DIR := Vector3(0.06, 0.72, 0.69)
const CAMERA_ZOOM_MIN := 8.0
const CAMERA_ZOOM_MAX := 24.0


func camera_pose() -> Dictionary:
	return {
		"target": to_global(CAMERA_TARGET_LOCAL + Vector3.FORWARD * (_rear_extension * 0.5 + (1.8 if _home_level >= 3 else 0.0))),
		"distance": (CAMERA_DISTANCE + _rear_extension * 1.3 + (6.0 if _home_level >= 3 else 0.0)) * uniform_scale(),
		"dir": (Vector3(0.22, 0.88, 0.48) if _home_level >= 3 else CAMERA_DIR).normalized(),
	}


## 相机距离、缩放区间和角色净空使用同一个房间世界缩放。
func uniform_scale() -> float:
	return global_basis.get_scale().x


## 室内环绕缩放区间（世界米）。默认值按建模尺寸给，乘 scale 后使用。
func orbit_zoom_range() -> Vector2:
	var s := uniform_scale()
	return Vector2(CAMERA_ZOOM_MIN * s, (CAMERA_ZOOM_MAX + (8.0 if _home_level >= 3 else 0.0)) * s)


func entry_position() -> Vector3:
	return to_global(ENTRY_LOCAL)


func inner_position() -> Vector3:
	return to_global(INNER_LOCAL)


func wake_position() -> Vector3:
	if service == null:
		return inner_position()
	var local: Vector3 = service.bedside_point()
	return to_global(local)


func center_position() -> Vector3:
	return global_position + Vector3(0.0, 1.0, 0.0)


## 把布局状态落到场景上。床是唯一可搬动的家具，其余陈设固定。
func apply_layout() -> void:
	if bed == null or service == null:
		return
	bed.apply_layout(service.bed_position, service.bed_yaw)


## 床铺的交互点给一个「走得到」的站位：床侧空地，随床一起转。
func bed_approach_points() -> Array:
	if service == null:
		return []
	var local: Vector3 = service.bedside_point()
	return [to_global(local)]
