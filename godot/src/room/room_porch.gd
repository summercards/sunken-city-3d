extends Node3D
## 玄关（扩大的玻璃前厅）：木地板、两侧玻璃、玻璃顶与正面白框玻璃推拉门。
## 外观沿用房间外墙的奶白木框、浅色玻璃和木地板语言。外围阻挡是本脚本
## 生成的无网格 PorchGuard 全高静态体，不生成低矮可视栏杆。
const GLASS = preload("res://assets/materials/room/room_porch_glass.tres")
const FLOOR_HALF := 2.5
const FLOOR_BACK_Z := 2.66
const FLOOR_FRONT_Z := 5.38
const FRONT_Z := 5.30
const ROOF_Y := 2.75
const DOOR_TOP := 2.56
const DOOR_BASE := 0.05
const PANEL_BOTTOM := 0.06
const SLIDE_DISTANCE := 1.16
const FRAME_COLOR := Color(0.89, 0.86, 0.77, 1)

var _frame_mat: StandardMaterial3D
var _left_sliding: Node3D
var _right_sliding: Node3D
var _left_closed := 0.0
var _right_closed := 0.0
var _built := false

const GUARD_HEIGHT := 3.20
const GUARD_THICKNESS := 0.12

func _ready() -> void:
	_build()

func _build() -> void:
	if _built:
		return
	_built = true
	_frame_mat = StandardMaterial3D.new()
	_frame_mat.resource_name = "SEA_Room_Porch_Frame"
	_frame_mat.albedo_color = FRAME_COLOR
	_frame_mat.roughness = 0.5
	_frame_mat.metallic = 0.04
	_build_floor()
	_build_sides()
	_build_front_door()
	_build_roof()
	_build_guard()

func front_door_z() -> float:
	return FRONT_Z

func open_door(amount: float) -> void:
	if not _built:
		_build()
	var slide := clampf(amount, 0.0, 1.0)
	if is_instance_valid(_left_sliding):
		_left_sliding.position.x = _left_closed - SLIDE_DISTANCE * slide
	if is_instance_valid(_right_sliding):
		_right_sliding.position.x = _right_closed + SLIDE_DISTANCE * slide

func close_front_door() -> void:
	open_door(0.0)

func _build_floor() -> void:
	# Lengthwise wooden boards match the bedroom's plank language, without squashing
	# the bedroom texture into sixteen narrow stripes across the deeper foyer.
	var boards := 8
	var depth := FLOOR_FRONT_Z - FLOOR_BACK_Z
	var width := FLOOR_HALF * 2.0 / float(boards)
	var root := Node3D.new()
	root.name = "FloorPlanks"
	add_child(root)
	for index in boards:
		var wood := StandardMaterial3D.new()
		wood.resource_name = "SEA_Room_Porch_Board_%d" % index
		wood.albedo_color = Color(0.69, 0.51, 0.31, 1).lightened(0.06 if index % 2 == 0 else 0.0)
		wood.roughness = 0.86
		var x := -FLOOR_HALF + width * (float(index) + 0.5)
		var board := _box(root, "Board%d" % index, Vector3(width - 0.012, 0.045, depth), Vector3(x, -0.0225, (FLOOR_BACK_Z + FLOOR_FRONT_Z) * 0.5), wood)
		board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_sides() -> void:
	for entry in [[-1.0, "West"], [1.0, "East"]]:
		var side: float = entry[0]
		var tag: String = entry[1]
		var root := Node3D.new()
		root.name = "Side" + tag
		add_child(root)
		var x := side * (FLOOR_HALF + 0.045)
		var depth := FRONT_Z - FLOOR_BACK_Z
		var center_z := (FRONT_Z + FLOOR_BACK_Z) * 0.5
		var height := DOOR_TOP - DOOR_BASE
		var center_y := (DOOR_TOP + DOOR_BASE) * 0.5
		_glass(root, "SideGlass" + tag, Vector3(0.035, height, depth), Vector3(x, center_y, center_z))
		# Slim white bottom and top rails are part of the glazing, not visible blockers.
		_box(root, "SideSill" + tag, Vector3(0.12, 0.10, depth + 0.08), Vector3(x, 0.05, center_z))
		_box(root, "SideHead" + tag, Vector3(0.12, 0.14, depth + 0.08), Vector3(x, ROOF_Y - 0.07, center_z))
		for z in [FLOOR_BACK_Z + 0.06, center_z, FRONT_Z - 0.05]:
			_box(root, "SidePost%s_%d" % [tag, roundi(z * 100.0)], Vector3(0.12, ROOF_Y, 0.10), Vector3(x, ROOF_Y * 0.5, z))

func _build_front_door() -> void:
	var door := Node3D.new()
	door.name = "FrontDoor"
	add_child(door)
	var width := FLOOR_HALF * 2.0
	# Door opening between the two jambs is 4.76 m wide; four glass leaves close it.
	_box(door, "DoorHead", Vector3(width + 0.10, 0.14, 0.16), Vector3(0.0, DOOR_TOP + 0.07, FRONT_Z))
	_box(door, "DoorJambWest", Vector3(0.12, DOOR_TOP + 0.14, 0.16), Vector3(-FLOOR_HALF + 0.06, (DOOR_TOP + 0.14) * 0.5, FRONT_Z))
	_box(door, "DoorJambEast", Vector3(0.12, DOOR_TOP + 0.14, 0.16), Vector3(FLOOR_HALF - 0.06, (DOOR_TOP + 0.14) * 0.5, FRONT_Z))
	_box(door, "DoorTrackTop", Vector3(width - 0.24, 0.08, 0.12), Vector3(0.0, DOOR_TOP - 0.04, FRONT_Z))
	_box(door, "DoorTrackBottom", Vector3(width - 0.24, 0.05, 0.13), Vector3(0.0, 0.025, FRONT_Z))
	var outer_w := 1.16
	var inner_w := 1.22
	var outer_x := -1.80
	_make_panel(door, "LeftFixed", Vector3(outer_x, 0.0, FRONT_Z + 0.025), outer_w, false)
	_make_panel(door, "RightFixed", Vector3(-outer_x, 0.0, FRONT_Z + 0.025), outer_w, false)
	_left_sliding = _make_panel(door, "LeftSliding", Vector3(-0.61, 0.0, FRONT_Z - 0.025), inner_w, true)
	_right_sliding = _make_panel(door, "RightSliding", Vector3(0.61, 0.0, FRONT_Z - 0.025), inner_w, true)
	_left_closed = _left_sliding.position.x
	_right_closed = _right_sliding.position.x
	# Pull handles sit near the centre seam so the sliding direction reads clearly.
	_box(_left_sliding, "Handle", Vector3(0.035, 0.42, 0.075), Vector3(inner_w * 0.5 - 0.14, 1.22, -0.085))
	_box(_right_sliding, "Handle", Vector3(0.035, 0.42, 0.075), Vector3(-inner_w * 0.5 + 0.14, 1.22, -0.085))

func _make_panel(parent: Node3D, id: String, at: Vector3, width: float, sliding: bool) -> Node3D:
	var panel := Node3D.new()
	panel.name = id
	panel.position = at
	parent.add_child(panel)
	var height := DOOR_TOP - PANEL_BOTTOM
	var center_y := (DOOR_TOP + PANEL_BOTTOM) * 0.5
	var border := 0.075
	var bar_depth := 0.065
	_glass(panel, "Glass", Vector3(width - border * 2.0, height - border * 2.0, 0.028), Vector3(0.0, center_y, 0.0))
	_box(panel, "FrameTop", Vector3(width, border, bar_depth), Vector3(0.0, DOOR_TOP - border * 0.5, 0.0))
	_box(panel, "FrameBottom", Vector3(width, border, bar_depth), Vector3(0.0, PANEL_BOTTOM + border * 0.5, 0.0))
	_box(panel, "FrameWest", Vector3(border, height, bar_depth), Vector3(-width * 0.5 + border * 0.5, center_y, 0.0))
	_box(panel, "FrameEast", Vector3(border, height, bar_depth), Vector3(width * 0.5 - border * 0.5, center_y, 0.0))
	if not sliding:
		panel.set_meta("fixed_panel", true)
	return panel

func _build_roof() -> void:
	var depth := FLOOR_FRONT_Z - FLOOR_BACK_Z + 0.06
	var center_z := (FLOOR_BACK_Z + FLOOR_FRONT_Z) * 0.5
	_glass(self, "前厅玻璃顶", Vector3(FLOOR_HALF * 2.08, 0.035, depth), Vector3(0.0, ROOF_Y + 0.115, center_z))
	for entry in [[-FLOOR_HALF + 0.05, "西"], [FLOOR_HALF - 0.05, "东"]]:
		_box(self, "前厅檐口_" + str(entry[1]), Vector3(0.12, 0.15, depth), Vector3(float(entry[0]), ROOF_Y + 0.07, center_z))
	for z_entry in [[FLOOR_BACK_Z + 0.06, "后"], [FLOOR_FRONT_Z - 0.03, "前"]]:
		_box(self, "前厅檐口_" + str(z_entry[1]), Vector3(FLOOR_HALF * 2.0 + 0.12, 0.15, 0.12), Vector3(0.0, ROOF_Y + 0.07, float(z_entry[0])))
	var index := 0
	for x in [-FLOOR_HALF + 0.05, -0.84, 0.84, FLOOR_HALF - 0.05]:
		_box(self, "前厅顶椽_%d" % index, Vector3(0.095, 0.10, depth), Vector3(float(x), ROOF_Y + 0.075, center_z))
		index += 1

func _glass(parent: Node3D, id: String, size: Vector3, at: Vector3) -> MeshInstance3D:
	var mi := _box(parent, id, size, at, GLASS)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _box(parent: Node3D, id: String, size: Vector3, at: Vector3, material: Material = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = id
	mi.mesh = mesh
	mi.position = at
	if material != null:
		mi.set_surface_override_material(0, material)
	else:
		mi.set_surface_override_material(0, _frame_mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if material == null else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## Invisible full-height blockers for the foyer perimeter and the shell walls.
## No low visible curb: the glass DOOR itself is what the player sees.
func _build_guard() -> void:
	var guard := StaticBody3D.new()
	guard.name = "PorchGuard"
	guard.collision_layer = 8192
	guard.collision_mask = 0
	add_child(guard)
	var depth := FRONT_Z - FLOOR_BACK_Z
	var center_z := (FRONT_Z + FLOOR_BACK_Z) * 0.5
	var y := GUARD_HEIGHT * 0.5
	_add_guard(guard, "Front", Vector3(FLOOR_HALF * 2.0 + 0.24, GUARD_HEIGHT, GUARD_THICKNESS),
		Vector3(0.0, y, FRONT_Z))
	_add_guard(guard, "East", Vector3(GUARD_THICKNESS, GUARD_HEIGHT, depth + 0.12),
		Vector3(FLOOR_HALF + 0.06, y, center_z))
	_add_guard(guard, "West", Vector3(GUARD_THICKNESS, GUARD_HEIGHT, depth + 0.12),
		Vector3(-FLOOR_HALF - 0.06, y, center_z))

func _add_guard(parent: Node3D, id: String, size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.name = id
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	parent.add_child(shape)
