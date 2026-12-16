extends RefCounted
## SEA home diver equipment. The original 21-bone character remains the pose owner.
## Tool visuals sample the actual right-hand socket. No input, collision, or catch logic.

const TRACKS = preload("res://src/diving/capture_motion.gd").TRACKS
const FLYING_FISH = preload("res://src/diving/flying_fish_motion.gd").TRACKS
const PACK = preload("res://scenes/components/items/tide_capture/v001/reef_pack.tscn")
const TOOLS = [
	preload("res://scenes/components/items/tide_capture/v001/reef_speargun.tscn"),
	preload("res://scenes/components/items/tide_capture/v001/tide_net.tscn"),
	preload("res://scenes/components/items/tide_capture/v001/echo_bell.tscn")]
var selected := -1
var aiming := false
var target := Vector3.INF
var _actor: Character
var _grip: Node3D
var _tools: Array[Node3D] = []
var _aim_weight := 0.0
var _held_weight := 0.0
var _event := ""
var _age := 0.0
var _swim_time := 0.0
var _base_frame := -1.0
var _body: Transform3D
var _shoulder: Vector3
var _elbow: Vector3
var _left: Vector3
var _head: Vector3
var _enamel := StandardMaterial3D.new()


func _finish(prefab: Node3D) -> void:
	for mesh: MeshInstance3D in prefab.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _enamel


func install(actor: Character) -> void:
	if is_instance_valid(_grip): return
	_actor = actor
	_enamel.vertex_color_use_as_albedo = true
	_enamel.roughness = 0.58
	_enamel.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_enamel.metallic = 0.0
	var pack := PACK.instantiate() as Node3D
	for part in actor.gear.get_children():
		if part is MeshInstance3D and part.mesh is CylinderMesh:
			pack.transform = part.transform
			part.hide()
			break
	_finish(pack)
	actor.gear.add_child(pack)
	_grip = Node3D.new()
	_grip.name = "CaptureGrip"
	actor.item_socket.add_child(_grip)
	for prefab: PackedScene in TOOLS:
		var tool := prefab.instantiate() as Node3D
		tool.name = str(tool.get_meta("asset_id"))
		_finish(tool)
		_grip.add_child(tool)
		tool.transform = (tool.get_node("HoldAnchor") as Marker3D).transform.affine_inverse()
		tool.visible = _tools.size() == selected
		_tools.append(tool)
	_grip.hide()


func select_tool(index: int, focus: bool, point: Vector3) -> void:
	aiming = focus
	var lowering := selected == 0 and index == 0 and not focus
	if lowering and _event == "cast": _event = ""  # Interrupted before impact.
	# Keep the last world point while the release fades back into swimming.
	if not lowering or _event != "reel": target = point
	index = index if index >= 0 and index < TOOLS.size() else -1
	if index == selected: return
	selected = index
	for i in _tools.size():
		_tools[i].visible = i == selected
	if _event != "hit":
		_event = "switch" if selected >= 0 else ""
		_age = 0.0


func trigger(action: String) -> void:
	if action not in ["cast", "caught", "reel", "hit"]: return
	if action != "hit" and (selected < 0 or (_event == "hit" and _age < 0.14)): return
	_event = action
	_age = 0.0


func effect_origin() -> Vector3:
	if selected >= 0 and selected < _tools.size() and is_instance_valid(_grip) and _grip.is_visible_in_tree():
		return (_tools[selected].get_node("Tip") as Marker3D).global_position
	if is_instance_valid(_actor):
		return _actor.global_position + Vector3.UP * 0.78
	return Vector3.INF


func suspend() -> void:
	if is_instance_valid(_grip): _grip.hide()
	_event = ""
	_age = 0.0
	_aim_weight = 0.0
	_held_weight = 0.0
	_base_frame = -1.0


func _frames(track: String) -> Array:
	if selected == 0 and FLYING_FISH.has(track): return FLYING_FISH[track]
	return TRACKS[track]


func _sample(track: String, seconds: float, loop: bool) -> PackedFloat32Array:
	var frames := _frames(track)
	var last := frames.size() - 1
	var cursor := fposmod(seconds*30.0, float(last)) if loop else minf(seconds*30.0, float(last))
	var i := int(cursor)
	var a: Array = frames[i]
	var b: Array = frames[mini(last,i+1)]
	var row := PackedFloat32Array()
	row.resize(a.size())
	for j in row.size(): row[j] = lerpf(a[j], b[j], cursor - i)
	return row


func _mix(row: PackedFloat32Array, other: PackedFloat32Array, weight: float) -> void:
	for i in row.size(): row[i] = lerpf(row[i], other[i], weight)


func sample(dt: float) -> void:
	if not is_instance_valid(_grip): return
	_swim_time += dt * lerpf(0.66,1.32,clampf(_actor.swim_speed_ratio,0.0,1.0))
	_age += dt
	_aim_weight = move_toward(_aim_weight, 1.0 if aiming else 0.0, dt * 6.5)
	_held_weight = move_toward(_held_weight, 1.0 if selected >= 0 else 0.0, dt * 7.0)
	_grip.visible = selected >= 0
	if _held_weight <= 0.0 and _event.is_empty(): return
	var row := _sample("hold", _swim_time, true)
	_mix(row, _sample("aim",_swim_time,true),_aim_weight)
	var reaction := 0.0
	if not _event.is_empty():
		var duration := (float(_frames(_event).size()) - 1.0) / 30.0
		var enter := smoothstep(0.0, 0.065, _age)
		var leave := smoothstep(duration - 0.10, duration, _age)
		# These two clips share a pose at impact. Don't fade through idle between them.
		if selected == 0 and _event == "cast":
			leave = smoothstep(duration, duration + 0.10, _age)
			duration += 0.10
		elif selected == 0 and _event == "reel":
			enter = 1.0
		var blend := enter * (1.0 - leave)
		_mix(row,_sample(_event,_age,false),blend)
		if _event == "hit": reaction = blend
		if _age >= duration: _event = ""
	# Capture base transforms once per character sample. This also makes manual
	# review passes idempotent when the same swim frame is rendered twice.
	if _base_frame != _actor._t:
		_base_frame = _actor._t
		_body = _actor.body_pivot.transform
		_shoulder = _actor.right_arm.rotation
		_elbow = _actor.right_elbow.rotation
		_head = _actor.head_pivot.rotation
		_left = _actor.left_arm.rotation
	var weight := maxf(_held_weight, reaction) * (1.0 - 0.87 * _actor.swim_brace)
	var center := Vector3(0.0,0.78,0.0)
	var bank := Basis(Vector3.BACK,row[7]*weight)
	_actor.body_pivot.transform = _body * Transform3D(bank,center-bank*center)
	_actor.right_arm.rotation = _shoulder.lerp(Vector3(row[0],0.0,row[1]),weight)
	_actor.right_elbow.rotation = _elbow.lerp(Vector3(row[2],0.0,row[3]),weight)
	_actor.left_arm.rotation = _left + Vector3(row[4],0.0,row[5])*weight
	var aim_lift := 0.42 * (1.0 - smoothstep(0.52, 1.22, -_head.x))
	_actor.head_pivot.rotation = _head + Vector3(row[6]-aim_lift*_aim_weight,0.0,0.0)*weight
	_actor.sync_visual_pose()
	if selected < 0: return
	var hand := _actor.right_elbow.get_node("Hand") as Node3D
	var socket := hand.global_transform * _actor.item_socket.transform
	var travel := smoothstep(0.08, 0.75, _actor.swim_speed_ratio) * (1.0 - _actor.swim_brace)
	var forward := _actor.global_basis.z.lerp(_actor.body_pivot.global_basis.y.normalized(), travel).normalized()
	var aim := forward
	if target.is_finite() and target.distance_squared_to(socket.origin) > 0.01:
		aim = aim.lerp(socket.origin.direction_to(target),_aim_weight)
		if aim.length_squared() < 0.0001: aim = forward
		aim = aim.normalized()
	var up := Vector3.UP if absf(aim.y) < 0.995 else -_actor.global_basis.z
	var orientation := Basis.looking_at(aim,up) * Basis.from_euler(Vector3(row[8],0.0,-row[9] + 0.43))
	_grip.basis = socket.basis.inverse() * orientation
