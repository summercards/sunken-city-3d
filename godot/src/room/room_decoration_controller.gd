extends Node
## SEA-ROOM: a transient editing session. The official keepsake service owns all writes.
const Placement = preload("res://src/room/room_decoration_placement.gd")
const ItemBody = preload("res://src/keepsakes/keepsake_body.gd")
const VALID_COLOR := Color("#50d2b0")
const BLOCKED_COLOR := Color("#ec8a75")
const CLICK_TOLERANCE := 11.0
const MOVE_KEYS := {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}

signal active_changed(active: bool)
signal command_requested(command: String)

var _room: Node3D
var _camera: Camera3D
var _view: Control
var _placement := Placement.new()
var _ports: Dictionary
var _open := false
var _item_id := ""
var _yaw := 0.0
var _surface := "floor"
var _point := Vector2.ZERO
var _screen := Vector2.INF
var _press_at := Vector2.INF
var _dragged := false
var _pending := {}
var _candidate := {}
var _catalog_refresh_queued := false
var _source: RigidBody3D
var _reclaim_target: RigidBody3D
var _ghost: Node3D
var _tint: StandardMaterial3D
var _markers: StandardMaterial3D
var _last_valid := false

func configure(room: Node3D, camera: Camera3D, view: Control, ports: Dictionary) -> void:
	_room = room
	_camera = camera
	_view = view
	_ports = ports
	_placement.configure(room, camera)
	_view.item_requested.connect(select)
	_view.rotate_requested.connect(_rotate)
	_view.place_requested.connect(_request_confirm)
	_view.catalog_requested.connect(_show_catalog)
	_view.close_requested.connect(close)
	_view.reclaim_requested.connect(_request_reclaim)
	set_physics_process(false)

func is_open() -> bool:
	return _open

func allows_camera() -> bool:
	return _open and not _item_id.is_empty()

func open() -> void:
	if _open or not _available(): return
	_open = true
	_placement.refresh_surfaces()
	_room.set_decoration_view(true)
	_show_catalog()
	set_physics_process(true)
	active_changed.emit(true)

func close() -> void:
	if not _open: return
	_open = false
	_reset_candidate()
	_reclaim_target = null
	_view.hide()
	_room.set_decoration_view(false)
	set_physics_process(false)
	active_changed.emit(false)

func _exit_tree() -> void:
	# The detached shape template has no scene parent to free it at shutdown.
	_release_preview()
	_open = false

func catalog_changed() -> void:
	if not _open or not _item_id.is_empty() or is_instance_valid(_reclaim_target) or _catalog_refresh_queued: return
	_catalog_refresh_queued = true
	_refresh_catalog.call_deferred()

func _refresh_catalog() -> void:
	_catalog_refresh_queued = false
	if _open and _item_id.is_empty(): _show_catalog()

func _show_catalog() -> void:
	if not _open: return
	_reset_candidate()
	_reclaim_target = null
	_view.show_catalog(_ports.items.call())

func _request_reclaim() -> void:
	if not _open or not is_instance_valid(_reclaim_target):
		_show_catalog()
		return
	if not _ports.reclaim.is_valid():
		_ports.notify.call("当前摆件不能收回")
		return
	var result: Dictionary = _ports.reclaim.call(_reclaim_target)
	if result.get("ok", false):
		_reclaim_target = null
		_show_catalog()
	else:
		_ports.notify.call(str(result.get("reason", "收回失败，物品留在原处")))

func _select_reclaim(body: RigidBody3D) -> void:
	if not _open or not is_instance_valid(body) or not _item_id.is_empty(): return
	if not body.has_meta("keepsake_uid"):
		return
	_reclaim_target = body
	_view.show_reclaim_target(str(_ports.label.call(str(body.get("item_id")))))

func _room_item_at(screen: Vector2) -> RigidBody3D:
	var ray := _placement.screen_ray(screen)
	if ray.size() != 2: return null
	var query := PhysicsRayQueryParameters3D.create(ray[0], ray[1], ItemBody.ITEM_LAYER)
	var hit := _room.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider") as RigidBody3D

func select(id: String) -> void:
	if not _open or not _available(): return
	var problem: String = _ports.problem.call(id)
	if not problem.is_empty():
		_ports.notify.call(problem)
		_show_catalog()
		return
	var source := ItemBody.make(id, false, ItemBody.display_span(id))
	if source == null:
		_ports.notify.call("无法预览这件收藏品，物品仍在背包")
		return
	_reset_candidate()
	_source = source
	_item_id = id
	_screen = Vector2.INF
	_surface = "floor"
	_point = (_placement.surfaces.floor.area as Rect2).get_center()
	_view.show_placement(str(_ports.label.call(id)))
	_make_preview()

func placement_plan(body: RigidBody3D, surface: String, point: Vector2, yaw: float, pedestal: RigidBody3D = null) -> Dictionary:
	return _placement.at(body, surface, point, yaw, pedestal)

func quick_placement_plan(body: RigidBody3D, aim: Vector3, facing: Basis) -> Dictionary:
	return _placement.quick_at(body, aim, facing)

func presentation() -> Dictionary:
	var state := _candidate.duplicate()
	state.merge({"open": _open, "item_id": _item_id, "yaw": _yaw, "valid": false, "target": ""})
	return state

## Capture pointer positions from the original viewport events. UI clicks never seed a world press.
func track_pointer(event: InputEvent) -> void:
	if not allows_camera(): return
	if event is InputEventMouseMotion:
		if not _view.is_ui_point(event.position): _screen = event.position
		if _press_at.is_finite() and _press_at.distance_to(event.position) >= CLICK_TOLERANCE: _dragged = true
	elif event is InputEventMouseButton:
		if event.pressed or _view.is_ui_point(event.position): _press_at = Vector2.INF

func handle_world_input(event: InputEvent) -> bool:
	if not _open: return false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if _view.is_ui_point(event.position): return true
		if _item_id.is_empty() and not event.pressed:
			_select_reclaim(_room_item_at(event.position))
			return true
		if not allows_camera(): return true
		if event.pressed:
			_press_at = event.position
			_dragged = false
		elif _press_at.is_finite():
			if not _dragged and _press_at.distance_to(event.position) < CLICK_TOLERANCE:
				_screen = event.position
				_request_confirm()
			_press_at = Vector2.INF
		return true
	return false

## Called by IslandMenu's existing owned-input port (one dispatcher for keyboard modals).
func handle_key(event: InputEvent) -> bool:
	if not _open or not event is InputEventKey: return false
	var key: int = event.physical_keycode if event.physical_keycode else event.keycode
	if key in [KEY_ESCAPE, KEY_I]:
		close()
		return true
	if key in [KEY_F5, KEY_F9, KEY_X]:
		command_requested.emit({KEY_F5: "save", KEY_F9: "load_menu", KEY_X: "room_exit"}[key])
		return true
	if _item_id.is_empty():
		return key not in [KEY_TAB, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	if key == KEY_R:
		_rotate()
	elif key in MOVE_KEYS:
		_nudge(MOVE_KEYS[key], 0.03 if event.shift_pressed else 0.12)
	elif key == KEY_U:
		_placement.refresh_surfaces()
		var ids := _placement.surface_ids()
		var current := ids.find(_surface)
		_surface = ids[(current + 1) % ids.size()] if not ids.is_empty() else "floor"
		_point = (_placement.surfaces[_surface].area as Rect2).get_center()
		_screen = Vector2.INF
	elif key in [KEY_ENTER, KEY_KP_ENTER]:
		var focus := get_viewport().gui_get_focus_owner()
		if is_instance_valid(focus) and _view.is_ancestor_of(focus): return false
		_request_confirm()
	elif key in [KEY_TAB, KEY_SPACE, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_MINUS, KEY_EQUAL]:
		return false
	return true

func _rotate() -> void:
	if allows_camera(): _yaw = wrapf(_yaw + PI / 4.0, -PI, PI)

func _nudge(axis: Vector2, step: float) -> void:
	if _screen.is_finite() and _candidate.has("surface"):
		_surface = _candidate.surface
		_point = _candidate.point
	# 底座顶面靠鼠标指向；方向键微调回到地面，避免在没有底座上下文时假装还在上面。
	if _surface not in _placement.surfaces:
		_surface = "floor"
		_point = (_placement.surfaces.floor.area as Rect2).get_center()
	_screen = Vector2.INF
	var room_inverse := _room.global_basis.orthonormalized().inverse()
	var right := room_inverse * _camera.global_basis.x
	var ahead := room_inverse * -_camera.global_basis.z
	var move := Vector2(right.x, right.z).normalized() * axis.x - Vector2(ahead.x, ahead.z).normalized() * axis.y
	var area: Rect2 = _placement.surfaces[_surface].area.grow(0.15)
	_point = (_point + move * step).clamp(area.position, area.end)

func _request_confirm() -> void:
	if not allows_camera() or not _pending.is_empty(): return
	_pending = {"ray": _placement.screen_ray(_screen), "surface": _surface, "point": _point, "yaw": _yaw,
		"pedestal_uid": int(_candidate.get("pedestal_uid", 0))}

func _physics_process(_delta: float) -> void:
	if not _available():
		close()
		return
	if _item_id.is_empty(): return
	var request := _pending
	_pending = {}
	var ray: PackedVector3Array = request.ray if not request.is_empty() else _placement.screen_ray(_screen)
	var plan := _evaluate(ray, request.get("surface", _surface), request.get("point", _point), request.get("yaw", _yaw))
	if not request.is_empty() and plan.valid:
		var result: Dictionary = _ports.commit.call(_item_id, plan.surface, plan.point, request.yaw,
			int(request.get("pedestal_uid", 0)))
		if result.get("ok", false):
			close()
			return
		plan.valid = false
		plan.reason = str(result.get("reason", "没有摆放，物品仍在背包"))
		_ports.notify.call(plan.reason)
	_present(plan)

func _evaluate(ray: PackedVector3Array, surface: String, point: Vector2, yaw: float) -> Dictionary:
	var plan: Dictionary
	if not ray.is_empty():
		plan = _placement.mouse_candidate(_source, ray, yaw)
	elif surface == "pedestal":
		# 没有指针时不能凭 uid 假装还在底座上；回到地面重新指。
		plan = _placement.at(_source, "floor", (_placement.surfaces.floor.area as Rect2).get_center(), yaw)
	else:
		plan = _placement.at(_source, surface, point, yaw)
	var problem: String = _ports.problem.call(_item_id)
	if not problem.is_empty():
		plan.valid = false
		plan.reason = problem
	return plan

func _present(plan: Dictionary) -> void:
	_candidate = plan
	if plan.has("surface"):
		_surface = plan.surface
		_point = plan.point
	_view.show_candidate(plan)
	_ghost.visible = plan.has("pose")
	if _ghost.visible:
		_ghost.global_transform = plan.pose
		_ghost.reset_physics_interpolation()
	if _last_valid != plan.valid:
		_last_valid = plan.valid
		var color := VALID_COLOR if _last_valid else BLOCKED_COLOR
		_tint.albedo_color = Color(color, 0.70)
		_markers.albedo_color = VALID_COLOR.darkened(0.44) if _last_valid else BLOCKED_COLOR.darkened(0.42)

func _make_preview() -> void:
	var bounds: AABB = _source.placement_envelope().bounds
	var visual := _source.get_node("Visual") as Node3D
	_source.remove_child(visual)
	_ghost = Node3D.new()
	_ghost.name = "RoomDecorationPreview"
	_ghost.top_level = true
	_ghost.hide()
	_ghost.add_child(visual)
	_tint = StandardMaterial3D.new()
	_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tint.albedo_color = Color(BLOCKED_COLOR, 0.70)
	for mesh: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _tint
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_make_footprint(bounds)
	_room.add_child(_ghost)

func _make_footprint(bounds: AABB) -> void:
	_markers = StandardMaterial3D.new()
	_markers.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_markers.albedo_color = BLOCKED_COLOR.darkened(0.42)
	_markers.cull_mode = BaseMaterial3D.CULL_DISABLED
	var border := MeshInstance3D.new()
	var mesh := ImmediateMesh.new()
	var base := Vector3(bounds.get_center().x, bounds.position.y + 0.007, bounds.get_center().z)
	var half := Vector2(bounds.size.x, bounds.size.z) * 0.5 + Vector2.ONE * 0.065
	var contrast := _markers.duplicate() as StandardMaterial3D
	contrast.albedo_color = Color("#fff9e8")
	_brackets(mesh, base, half, 0.043, contrast)
	_brackets(mesh, base + Vector3.UP * 0.004, half - Vector2.ONE * 0.010, 0.022, _markers)
	border.mesh = mesh
	border.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.add_child(border)

func _brackets(mesh: ImmediateMesh, base: Vector3, half: Vector2, stroke: float, material: Material) -> void:
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			var corner := base + Vector3(x * half.x, 0, z * half.y)
			_strip(mesh, corner, Vector3(-x * 0.112, 0, 0), Vector3(0, 0, -z * stroke))
			_strip(mesh, corner, Vector3(0, 0, -z * 0.112), Vector3(-x * stroke, 0, 0))
	mesh.surface_end()

func _strip(mesh: ImmediateMesh, at: Vector3, a: Vector3, b: Vector3) -> void:
	for vertex: Vector3 in [at, at + a, at + b, at + a, at + a + b, at + b]:
		mesh.surface_add_vertex(vertex)

func _reset_candidate() -> void:
	_item_id = ""
	_yaw = 0.0
	_reclaim_target = null
	_pending = {}
	_candidate = {}
	_press_at = Vector2.INF
	_dragged = false
	_last_valid = false
	_release_preview()

func _release_preview() -> void:
	if is_instance_valid(_ghost):
		_ghost.hide()
		_ghost.queue_free()
	_ghost = null
	if is_instance_valid(_source): _source.free()
	_source = null

func _available() -> bool:
	return is_instance_valid(_room) and _room.is_inside_tree() and _room.is_visible_in_tree() and bool(_ports.available.call())
