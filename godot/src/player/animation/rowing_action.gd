extends RefCounted
## The seat and real oar grips own the pose targets, including at rest.
const Dimensions = preload("res://src/avatar/avatar_dimensions.gd")
func sample(a, _delta: float) -> void:
	var rowing := Vector2(a._t*3.4,1.0)
	if a.rowing_query.is_valid(): rowing=a.rowing_query.call()
	var seat := Transform3D(a.global_basis,a.global_position)
	var contacts := {}
	if a.rowing_pose_query.is_valid():
		contacts=a.rowing_pose_query.call()
		seat=contacts.seat
	var local_seat: Transform3D=a.global_transform.affine_inverse()*seat
	var power := float(contacts.get("power", 0.0))
	# Follow the wider grip arc with the shoulders, without extending the arms.
	var extra_sweep := float(contacts.get("extra_sweep", 0.0))
	var regular_lean := 0.055 - 2.5 * extra_sweep
	var lean := (0.035 + sin(rowing.x) * lerpf(regular_lean, -0.12, power)) * rowing.y
	var body_basis := local_seat.basis*Basis(Vector3.RIGHT,lean)
	if contacts.has("helm"):
		lean = contacts.lean
		var roll: float = contacts.roll
		body_basis = local_seat.basis * Basis.from_euler(Vector3(lean,contacts.twist,roll))
		a.head_pivot.rotation = Vector3(-lean * 0.55,contacts.look,-roll * 0.65)
	else:
		a.head_pivot.rotation = Vector3.ZERO
	var hip_height: float=a._avatar_factors.hip_y
	a.body_pivot.basis=body_basis
	# Rotate about the pelvis, so boat roll does not lift the seat. The 5cm of
	# clearance between bench top and pelvis underside follows the body scale.
	a.body_pivot.position=local_seat.origin+local_seat.basis*Vector3(0,0.05*Dimensions.SCALE,0)-body_basis*Vector3(0,hip_height,0)
	for pair in [[a.left_leg,a.left_knee],[a.right_leg,a.right_knee]]:
		pair[0].rotation=Vector3(-1.50-lean,0,0)
		pair[1].rotation=Vector3(1.52,0,0)
	for side in [-1,1]:
		var arm: Node3D=a.left_arm if side<0 else a.right_arm
		var elbow: Node3D=a.left_elbow if side<0 else a.right_elbow
		var target: Vector3=contacts["left_grip" if side<0 else "right_grip"] if not contacts.is_empty() else a.body_pivot.to_global(Vector3(side*0.27,hip_height+0.24,0.18)*Dimensions.SCALE)
		pose_arm(arm,elbow,a.body_pivot.to_local(target),side,float(a._avatar_factors.arm_length),contacts.has("helm"))

func pose_arm(arm: Node3D, elbow: Node3D, target: Vector3, side: int, length_scale: float, driving := false) -> void:
	var upper := Dimensions.UPPER_ARM*length_scale
	var lower := Dimensions.LOWER_ARM*length_scale
	var offset := target-arm.position
	var distance := maxf(offset.length(),0.0001)
	var direction := offset/distance
	var axis := Vector3(side*1.15,-1.0,-0.8) if driving else Vector3(side*2.0,-0.2,1.0)
	var bend := (axis-direction*axis.dot(direction)).normalized()
	var along := clampf((distance*distance+upper*upper-lower*lower)/(2.0*distance),0.0,upper)
	var joint := arm.position+direction*along+bend*sqrt(maxf(0.0,upper*upper-along*along))
	elbow.position=Vector3(0,-upper,0)
	elbow.get_node("Hand").position=Vector3(0,-lower,0)
	# Both segments share one hinge axis. Independent down-to-direction shortest
	# arcs introduced an axial roll at the elbow even when the wrist hit its mark.
	var hinge := direction.cross(bend).normalized()
	var upper_y := -(joint-arm.position).normalized()
	var lower_y := -(target-joint).normalized()
	arm.basis=Basis(hinge,upper_y,hinge.cross(upper_y)).orthonormalized()
	var forearm := Basis(hinge,lower_y,hinge.cross(lower_y)).orthonormalized()
	elbow.basis=arm.basis.transposed()*forearm
