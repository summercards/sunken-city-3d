extends RefCounted
## Home-only presentation. Uses the same layer as the viewer, never the depth clamp.
const TRACKS = preload("res://src/diving/diver_touch_keys.gd").TRACKS
const HALF_HEIGHT := 0.8
const MAX_GAP := 1.6
const CONTACT := 0.046
var phase := "swim"
var _age := 0.0
var _weight := 0.0
var _gap := MAX_GAP
var _down := 0.0
var _impact := 0.0
var _incoming := 0.0
var _support := Vector3.INF
var _normal := Vector3.UP
var _previous := Vector3.INF
var _interaction := ""
var _time := 0.0
var _target := Vector3.INF
var _reach := 0.0
var _knee := 0.0
var _hand := Vector3.INF
var _last_frame := -1.0
var _arm_yaw := Vector2.ZERO
var _arm_adjusted := false
var _joints: Array[Node3D] = []
var _base: Array[Transform3D] = []


func interact(action: String, target_world: Vector3) -> void:
	if action not in ["pickup","open","air"] or not target_world.is_finite(): return
	_interaction = action
	_target = target_world
	_time = 0.0


func snapshot() -> Dictionary:
	return {"phase":phase, "phase_time":_age, "clearance":_gap, "support":_support,
		"down_speed":_down, "impact_speed":_impact, "weight":_weight, "interaction":_interaction,
		"reach":_reach, "target":_target, "knee_angle":_knee, "hand_world":_hand}


func _release_yaw() -> void:
	# Swimming keys pitch and spread only. Do not pass the previous reach yaw
	# back into the two-bone solve on the next frame.
	if not _arm_adjusted: return
	if is_instance_valid(_joints[2]) and is_instance_valid(_joints[3]):
		_joints[2].rotation.y = _arm_yaw.x
		_joints[3].rotation.y = _arm_yaw.y
	_arm_adjusted = false


func suspend() -> void:
	_release_yaw()
	_phase("swim")
	_weight = 0.0
	_incoming = 0.0
	_impact = 0.0
	_previous = Vector3.INF
	_support = Vector3.INF
	_gap = MAX_GAP
	_down = 0.0
	_last_frame = -1.0
	_interaction = ""
	_reach = 0.0
	_target = Vector3.INF


func _phase(next: String) -> void:
	phase = next
	_age = 0.0


func _clip(name: String, t: float) -> PackedFloat32Array:
	var keys: Array = TRACKS[name]
	var last := keys.size()-1
	var at := fposmod(t*30.0,float(last)) if name == "rest" else clampf(t*30.0,0.0,float(last))
	var before := floori(at)
	var after := mini(before+1,last)
	var result := PackedFloat32Array()
	result.resize(6)
	for i in 6:
		result[i] = lerpf(keys[before][i],keys[after][i],at-before)
	return result


func _probe(actor: Character, subject: Vector3, velocity: Vector3, dt: float) -> void:
	if _previous.is_finite() and subject.distance_to(_previous) > maxf(1.0,dt*10.0):
		_phase("swim")
		_weight = 0.0
		_incoming = 0.0
	_previous = subject
	var space := actor.get_world_3d().direct_space_state
	var floor_ray := PhysicsRayQueryParameters3D.create(subject,subject+Vector3.DOWN*(HALF_HEIGHT+MAX_GAP),1)
	var hit := space.intersect_ray(floor_ray)
	_gap = MAX_GAP
	_support = Vector3.INF
	if not hit.is_empty() and hit.normal.y > 0.70:
		_support = hit.position
		_normal = hit.normal
		_gap = maxf(0.0,subject.y-_support.y-HALF_HEIGHT)
	var horizontal := Vector2(velocity.x,velocity.z).length()
	_down = maxf(0.0,-velocity.y)
	_age += dt
	var close := _gap <= CONTACT and horizontal < 0.68 and velocity.y < 0.16
	var descending := _down > 0.12 and horizontal < 1.85
	if descending and _gap < MAX_GAP:
		_incoming = maxf(_incoming,_down)
	elif _gap > CONTACT:
		_incoming = move_toward(_incoming,0.0,dt*5.0)
	if phase in ["land","rest"]:
		if velocity.y > 0.16 or horizontal > 0.85 or _gap > 0.125:
			_phase("push")
		elif phase == "land" and _age >= 0.50:
			_phase("rest")
	elif close:
		_impact = _incoming
		_incoming = 0.0
		_phase("land" if _impact >= 0.12 else "rest")
	elif phase == "push" and _age < 0.43:
		pass
	elif descending and _gap < clampf(0.44+_down*0.33,0.44,1.52):
		if phase != "prepare": _phase("prepare")
	elif phase == "prepare" and descending and _gap < MAX_GAP:
		pass
	elif phase != "swim":
		_phase("swim")
	var influence := 1.0
	if phase == "swim": influence = 0.0
	if phase == "push": influence = 1.0-smoothstep(0.13,0.43,_age)
	if phase == "prepare": influence = 0.32+0.68*(1.0-smoothstep(0.0,1.28,_gap))
	# A low overhang should not pull a swimming head through the ceiling.
	if influence > 0.0:
		var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(subject,subject+Vector3.UP*1.45,1))
		if not top.is_empty():
			influence *= smoothstep(0.82,1.38,float(top.position.y)-subject.y)
	_weight = move_toward(_weight,influence,dt*6.75)


func _cache_base(actor: Character) -> void:
	if _joints.is_empty():
		_joints.assign([actor.body_pivot,actor.head_pivot,actor.left_arm,actor.left_elbow,
			actor.left_leg,actor.left_knee,actor.right_leg,actor.right_knee,
			actor.left_knee.get_node("Foot"),actor.right_knee.get_node("Foot")])
		_base.resize(_joints.size())
	_release_yaw()
	if _last_frame != actor._t:
		for i in _joints.size(): _base[i] = _joints[i].transform
		_last_frame = actor._t
	else:
		for i in _joints.size(): _joints[i].transform = _base[i]


func ground(actor: Character, subject: Vector3, velocity: Vector3, dt: float) -> void:
	_cache_base(actor)
	_probe(actor,subject,velocity,dt)
	if _weight <= 0.0: return
	var pose := _clip("push" if phase=="swim" else phase,0.43 if phase=="swim" else _age)
	if phase == "land":
		var light := _clip("rest",0.0)
		var force := lerpf(0.64,1.0,smoothstep(0.12,3.0,_impact))
		for i in pose.size(): pose[i] = lerpf(light[i],pose[i],force)
	var body := actor.body_pivot
	var previous := body.transform
	var center := Vector3(0.0,0.78,0.0)
	var axis := Basis(Vector3.RIGHT,pose[0])
	body.transform = previous.interpolate_with(Transform3D(axis,center-axis*center),_weight)
	actor.head_pivot.rotation.x = lerpf(actor.head_pivot.rotation.x,pose[4],_weight)
	actor.left_arm.rotation.z = lerpf(actor.left_arm.rotation.z,-pose[5],_weight)
	for i in 2:
		var sign_x := -1.0 if i == 0 else 1.0
		var hip := actor.left_leg if i == 0 else actor.right_leg
		var knee := actor.left_knee if i == 0 else actor.right_knee
		var foot := knee.get_node("Foot") as Node3D
		hip.rotation = hip.rotation.lerp(Vector3(pose[1],0,sign_x*0.11),_weight)
		knee.rotation = knee.rotation.lerp(Vector3(pose[2],0,0),_weight)
		foot.rotation = foot.rotation.lerp(Vector3(pose[3],sign_x*0.105,0),_weight)
	# Fit the lowest actual blade/heel to the measured plane. Never move the capsule.
	if _support.is_finite():
		var lift := -INF
		for i in [8,9]:
			for contact: Vector3 in [Vector3(0,-0.035,0),Vector3(0,-0.011,0.303)]:
				var p := _joints[i].to_global(contact)
				lift = maxf(lift,(_support-p).dot(_normal)/_normal.y)
		var settle := 1.0-smoothstep(CONTACT,0.23,_gap)
		body.position.y += clampf(lift,-0.36,0.28)*_weight*settle
	actor.sync_visual_pose()


func hands(actor: Character, dt: float, aiming: bool) -> void:
	var shoulder := actor.left_arm
	var elbow := actor.left_elbow
	var palm := elbow.get_node("Hand") as Node3D
	_knee = actor.left_knee.rotation.x
	_hand = palm.global_position
	if _interaction.is_empty(): return
	_time += dt
	var row := _clip(_interaction,_time)
	_reach = row[0]
	if _time >= (float(TRACKS[_interaction].size())-1.0)/30.0:
		_interaction = ""
		_reach = 0.0
		return
	# The left arm reaches with its actual segment lengths, independently of the tool.
	var origin := shoulder.global_position
	var face := actor.head_pivot.global_position + actor.head_pivot.global_basis.z*0.27
	var point := (_target + Vector3.UP * row[2]).lerp(face,row[3])
	var delta := point-origin
	if delta.length_squared() < 0.0001: return
	var direction := delta.normalized()
	var upper := origin.distance_to(elbow.global_position)
	var lower := elbow.global_position.distance_to(palm.global_position)
	var distance := clampf(delta.length(),absf(upper-lower)+0.01,(upper+lower)*row[1])
	var along := (upper*upper - lower*lower + distance*distance) / (2.0*distance)
	var pole := (Vector3.DOWN-actor.global_basis.x*row[5]).slide(direction)
	if pole.length_squared() < 0.0001: pole = actor.global_basis.z.slide(direction)
	var elbow_goal := origin + direction*along + pole.normalized()*sqrt(maxf(0,upper*upper-along*along))
	var upper_rotation := Quaternion(origin.direction_to(elbow.global_position),origin.direction_to(elbow_goal))
	var elbow_local := elbow.basis
	_arm_yaw = Vector2(shoulder.rotation.y,elbow.rotation.y)
	_arm_adjusted = true
	var original := shoulder.basis
	shoulder.global_basis = Basis(upper_rotation)*shoulder.global_basis
	var lower_rotation := Quaternion(elbow.global_position.direction_to(palm.global_position),
		elbow_goal.direction_to(origin+direction*distance))
	elbow.global_basis = Basis(lower_rotation)*elbow.global_basis
	shoulder.basis = _reach_rotation(original, shoulder.basis)
	elbow.basis = _reach_rotation(elbow_local, elbow.basis)
	actor.head_pivot.rotation.x += row[4]*(0.35 if aiming else 1.0)
	_hand = palm.global_position
	actor.sync_visual_pose()

# Avatar proportions scale individual limb bases. Only interpolate the rotations.
func _reach_rotation(rest: Basis, target: Basis) -> Basis:
	var start := rest.orthonormalized().get_rotation_quaternion()
	var end := target.orthonormalized().get_rotation_quaternion()
	return Basis(start.slerp(end, _reach).normalized()) * Basis.from_scale(rest.get_scale())
