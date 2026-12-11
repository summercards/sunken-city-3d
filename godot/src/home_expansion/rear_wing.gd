@tool
extends Node3D
## Lv3 后翼：两个相邻、独立可走且独立承托的室内房间。
## 运行时原生生成真实地板、墙体、门洞和导航声明；家具复用既有房间模型。

const PLAN = preload("res://src/home_expansion/plan.gd")
const WALK_AREA = preload("res://src/navigation/walk_area.gd")
const FLOOR_SCENE = preload("res://scenes/components/room/floor_planks.tscn")
const SHELF_SCENE = preload("res://scenes/components/room/shelf.tscn")
const LAMP_SCENE = preload("res://scenes/components/room/table_lamp.tscn")
const TEA_TABLE_SCENE = preload("res://scenes/components/solar_cabin/coffee_table.tscn")
const STOOL_SCENE = preload("res://scenes/components/solar_cabin/stool.tscn")
const WORKBENCH_SCENE = preload("res://scenes/components/facilities/tunnel_floor_01/v006/workbench.tscn")

const LAND_LAYER := 8192
const FLOOR_Y := 0.0
const WALL_HEIGHT := 2.75
const WALL_THICKNESS := 0.14
const DOOR_HEIGHT := 2.15

var room: Node3D
var current_level := 1
var _built := false
var _layout: Dictionary = {}
var _room_width := 2.5
var _room_depth := 3.6
var _total_half_width := 2.5
var _walk_areas: Dictionary = {}
var _floor_bodies: Dictionary = {}
var _wall_bodies: Array[StaticBody3D] = []
var _wall_nodes: Array[Node3D] = []
var _roof: Node3D
var _door_centers: Array[Vector3] = []


func _ready() -> void:
	if not _built:
		_build()
	set_level(current_level)


func configure(owner_room: Node3D) -> void:
	room = owner_room
	if _built:
		_set_surface_heights()


func _build() -> void:
	_built = true
	_layout = PLAN.layout(3)
	var wing: Dictionary = _layout.rear_wing
	if wing.is_empty():
		visible = false
		return
	_room_width = float(wing.room_width)
	_room_depth = float(wing.front_z) - float(wing.back_z)
	_total_half_width = float(wing.width) * 0.5
	_door_centers.clear()
	for center: Vector3 in wing.door_centers:
		_door_centers.append(center)
	_build_visuals(wing)
	_build_floors(wing)
	_build_walls(wing)
	_build_walk_areas(wing)
	_build_fixed_furnishings(wing)
	_set_surface_heights()
	visible = false
	if room != null:
		room.rebuild_ground()


func _build_visuals(wing: Dictionary) -> void:
	var visual := Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	for entry in [["ReadingFloor", -_room_width * 0.5], ["CraftFloor", _room_width * 0.5]]:
		var floor_visual := FLOOR_SCENE.instantiate() as Node3D
		floor_visual.name = entry[0]
		floor_visual.position = Vector3(entry[1], -0.008, float(wing.back_z) + _room_depth * 0.5)
		floor_visual.scale = Vector3(_room_width / 5.32, 1.0, _room_depth / 5.32)
		visual.add_child(floor_visual)
	_roof = _box_visual(visual, "RearWingRoof", Vector3(_total_half_width * 2.0, 0.10, _room_depth),
		Vector3(0.0, WALL_HEIGHT, float(wing.back_z) + _room_depth * 0.5), Color("#6d4b35"))


func _build_floors(wing: Dictionary) -> void:
	var collisions := Node3D.new()
	collisions.name = "FloorSupport"
	add_child(collisions)
	for entry in [["reading_floor", -_room_width * 0.5], ["craft_floor", _room_width * 0.5]]:
		var id: String = entry[0]
		var center_x: float = entry[1]
		var body := StaticBody3D.new()
		body.name = id
		body.collision_layer = LAND_LAYER
		body.collision_mask = 0
		body.position = Vector3(center_x, FLOOR_Y - 0.07, float(wing.back_z) + _room_depth * 0.5)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(_room_width, 0.14, _room_depth)
		shape.shape = box
		body.add_child(shape)
		collisions.add_child(body)
		_floor_bodies[id] = body


func _build_walls(wing: Dictionary) -> void:
	var collisions := Node3D.new()
	collisions.name = "WallBodies"
	add_child(collisions)
	var visual := get_node("Visual")
	var back_z: float = wing.back_z
	var front_z: float = _door_centers[0].z
	for entry in [["OuterWest", -_total_half_width], ["Divider", 0.0], ["OuterEast", _total_half_width]]:
		var end_z: float = front_z if entry[0] == "Divider" else float(wing.front_z) + 0.24
		var side_depth: float = end_z - back_z
		_add_wall(collisions, visual, entry[0], Vector3(entry[1], WALL_HEIGHT * 0.5, back_z + side_depth * 0.5),
			Vector3(WALL_THICKNESS, WALL_HEIGHT, side_depth))
	_add_wall(collisions, visual, "ReadingRear", Vector3(-_room_width * 0.5, WALL_HEIGHT * 0.5, back_z),
		Vector3(_room_width, WALL_HEIGHT, WALL_THICKNESS))
	_add_wall(collisions, visual, "CraftRear", Vector3(_room_width * 0.5, WALL_HEIGHT * 0.5, back_z),
		Vector3(_room_width, WALL_HEIGHT, WALL_THICKNESS))
	# 前墙分段，只留下两个与主卧相通的真实门洞。
	var first_left := -_total_half_width
	var first_right: float = _door_centers[0].x - float(wing.door_width) * 0.5
	_add_front_segment(collisions, visual, "FrontWest", first_left, first_right, front_z)
	var middle_left: float = _door_centers[0].x + float(wing.door_width) * 0.5
	var middle_right: float = _door_centers[1].x - float(wing.door_width) * 0.5
	_add_front_segment(collisions, visual, "FrontMiddle", middle_left, middle_right, front_z)
	var last_left: float = _door_centers[1].x + float(wing.door_width) * 0.5
	_add_front_segment(collisions, visual, "FrontEast", last_left, _total_half_width, front_z)
	for index in _door_centers.size():
		var center := _door_centers[index]
		var width: float = wing.door_width
		_add_door_frame(visual, "Door%d" % (index + 1), center, width)
		# The lintel is solid above the opening; the clear ground-level width is retained.
		_add_wall(collisions, visual, "FrontLintel%d" % index,
			center + Vector3(0, (DOOR_HEIGHT + WALL_HEIGHT) * 0.5, 0),
			Vector3(width, WALL_HEIGHT - DOOR_HEIGHT, WALL_THICKNESS))


func _add_front_segment(parent: Node3D, visual: Node3D, id: String, left: float, right: float,
		front_z: float) -> void:
	if right - left <= 0.001:
		return
	_add_wall(parent, visual, id, Vector3((left + right) * 0.5, WALL_HEIGHT * 0.5, front_z),
		Vector3(right - left, WALL_HEIGHT, WALL_THICKNESS))


func _add_wall(parent: Node3D, visual: Node3D, id: String, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = id + "Body"
	body.collision_layer = LAND_LAYER
	body.collision_mask = 0
	body.position = center
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	_wall_bodies.append(body)
	var mesh := _box_visual(visual, id, size, center, Color("#efe1c4"))
	_wall_nodes.append(mesh)


func _add_door_frame(parent: Node3D, id: String, center: Vector3, door_width: float) -> void:
	var jamb := Color("#8b5e3c")
	# Trim lies on the wall faces, outside the clear opening. Cutaway hides the overhead trim too.
	for side in [-1.0, 1.0]:
		var upright := _box_visual(parent, id + ("Left" if side < 0 else "Right"), Vector3(0.10, DOOR_HEIGHT, 0.02),
			center + Vector3(side * (door_width * 0.5 + 0.05), DOOR_HEIGHT * 0.5, 0.08), jamb)
		upright.set_meta("door_trim", true)
		_wall_nodes.append(upright)
	var header := _box_visual(parent, id + "Header", Vector3(door_width + 0.20, 0.12, 0.02),
		center + Vector3(0.0, DOOR_HEIGHT + 0.06, 0.08), jamb)
	header.set_meta("door_trim", true)
	_wall_nodes.append(header)


func _build_walk_areas(wing: Dictionary) -> void:
	var areas := Node3D.new()
	areas.name = "WalkAreas"
	add_child(areas)
	for entry in [["reading_floor", -_room_width * 0.5], ["craft_floor", _room_width * 0.5]]:
		var id: String = entry[0]
		var area := WALK_AREA.new()
		area.name = "Walk_" + id
		area.area_id = id
		area.zone_id = "room"
		area.scene_collision = true
		area.surface_y = FLOOR_Y
		area.span_min = 0.0
		area.span_max = 3.2
		# Each room has its own interior and a narrow connection only through its door.
		var x: float = entry[1]
		var rear: float = wing.back_z + WALL_THICKNESS * 0.5
		var front: float = _door_centers[0].z - WALL_THICKNESS * 0.5
		var width: float = wing.door_width - 0.10
		area.rects = [Rect2(x - _room_width * 0.5 + 0.08, rear, _room_width - 0.16, front - rear),
			Rect2(x - width * 0.5, front - 0.30, width, 0.85)]
		area.active = false
		areas.add_child(area)
		_walk_areas[id] = area


func _build_fixed_furnishings(wing: Dictionary) -> void:
	var furnishings := Node3D.new()
	furnishings.name = "Furnishings"
	add_child(furnishings)
	for entry in [["ReadingShelf", -1.72], ["CraftShelf", 1.72]]:
		var shelf := SHELF_SCENE.instantiate() as Node3D
		shelf.name = entry[0]
		shelf.position = Vector3(entry[1], 0.0, float(wing.back_z) + 0.72)
		shelf.rotation.y = PI
		shelf.scale = Vector3(0.78, 0.78, 0.78)
		furnishings.add_child(shelf)
		var lamp := LAMP_SCENE.instantiate() as Node3D
		lamp.name = entry[0] + "Lamp"
		lamp.position = shelf.position + Vector3(0.0, 0.62, 0.0)
		lamp.scale = Vector3.ONE * 0.78
		furnishings.add_child(lamp)
		var solid := StaticBody3D.new()
		solid.name = entry[0] + "Solid"
		solid.position = shelf.position + Vector3(0, 0.39 * 0.78, 0)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.53, 0.78, 1.56) * 0.78
		shape.shape = box
		solid.add_child(shape)
		furnishings.add_child(solid)
		var glow := OmniLight3D.new()
		glow.name = entry[0] + "WarmGlow"
		glow.position = lamp.position
		glow.light_color = Color("#ffad62")
		glow.light_energy = 0.75
		glow.omni_range = 3.0
		glow.omni_attenuation = 1.0
		glow.add_to_group("home_lamps")
		furnishings.add_child(glow)
	# Leave the entire middle aisle and both door approaches open. These are room
	# furnishings, not reusable work/sit interactions or extra inventory surfaces.
	var back := float(wing.back_z)
	_add_furniture(furnishings, "ReadingTeaTable", TEA_TABLE_SCENE,
		Vector3(-0.99, 0, back + 0.54), 0.72, 0.10, Vector3(1.20, 0.42, 0.65))
	_add_furniture(furnishings, "ReadingStool", STOOL_SCENE,
		Vector3(-0.60, 0, back + 1.20), 0.78, -0.20, Vector3(0.43, 0.48, 0.43))
	_add_furniture(furnishings, "CraftWorkbench", WORKBENCH_SCENE,
		Vector3(0.83, 0, back + 0.44), 0.48, 0.0, Vector3(2.78, 2.44, 1.06))


func _add_furniture(parent: Node3D, id: String, scene: PackedScene, at: Vector3,
		factor: float, yaw: float, dimensions: Vector3) -> void:
	var visual := scene.instantiate() as Node3D
	visual.name = id
	visual.position = at
	visual.scale = Vector3.ONE * factor
	visual.rotation.y = yaw
	parent.add_child(visual)
	var size := dimensions * factor
	var solid := StaticBody3D.new()
	solid.name = id + "Solid"
	solid.position = at + Vector3.UP * size.y * 0.5
	solid.rotation.y = yaw
	solid.collision_layer = 0
	solid.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	solid.add_child(shape)
	parent.add_child(solid)


func _box_visual(parent: Node, id: String, size: Vector3, center: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	var node := MeshInstance3D.new()
	node.name = id + "Visual"
	node.mesh = mesh
	node.material_override = material
	node.position = center
	parent.add_child(node)
	return node


func _set_surface_heights() -> void:
	var y := room.global_position.y if is_instance_valid(room) else global_position.y
	for area in _walk_areas.values():
		area.surface_y = y
	if is_instance_valid(room):
		room.rebuild_ground()


func set_level(level: int) -> void:
	current_level = clampi(level, 1, 3)
	var enabled := current_level >= 3
	visible = enabled
	for area in _walk_areas.values():
		area.active = enabled
	set_room_active(is_instance_valid(room) and room.visible)

func set_room_active(on: bool) -> void:
	var layer := LAND_LAYER if on and current_level >= 3 else 0
	for body: StaticBody3D in find_children("*", "StaticBody3D", true, false):
		body.set_deferred("collision_layer", layer)


func wall_bodies() -> Array[StaticBody3D]:
	return _wall_bodies.duplicate()


func floor_surface(id: String) -> Dictionary:
	if current_level < 3 or id not in _floor_bodies or id not in _walk_areas:
		return {}
	var area: Rect2 = _walk_areas[id].rects.front()
	var label := "阅读室地面" if id == "reading_floor" else "手作间地面"
	return {"body": _floor_bodies[id], "area": area, "y": 0.0, "label": label, "coverings": []}


func door_clearances() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if current_level < 3:
		return result
	var depth := float(_layout.rear_wing.door_clearance_depth)
	var width := float(_layout.rear_wing.door_width)
	for center in _door_centers:
		result.append(Rect2(Vector2(center.x - width * 0.5, center.z - depth), Vector2(width, depth * 2.0)))
	return result


func cutaway_entries() -> Array:
	var result: Array = []
	for node in _wall_nodes:
		if not is_instance_valid(node):
			continue
		var label := String(node.name)
		var normal := Vector3.FORWARD
		var offset := 0.0
		if label.begins_with("OuterWest"):
			normal = Vector3.LEFT; offset = _total_half_width
		elif label.begins_with("OuterEast"):
			normal = Vector3.RIGHT; offset = _total_half_width
		elif label.begins_with("Divider"):
			normal = Vector3.RIGHT; offset = 0.0
		elif label.begins_with("Front"):
			normal = Vector3.BACK; offset = _door_centers[0].z
		else:
			normal = Vector3.FORWARD; offset = absf(float(_layout.rear_wing.back_z))
		var partition := label.begins_with("Front") or label.begins_with("Divider") or node.has_meta("door_trim")
		if partition:
			node.set_meta("full_height_scale", node.scale.y)
			node.set_meta("full_height_center", node.position.y)
		result.append({"node": node, "normal": normal, "offset": offset, "interior_partition": partition,
			"overhead_hide": label.begins_with("FrontLintel") or (node.has_meta("door_trim") and label.contains("Header"))})
	return result


func roof_nodes() -> Array:
	return [_roof] if is_instance_valid(_roof) else []
