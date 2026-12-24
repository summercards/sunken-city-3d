extends Node3D
## Coordinates in the seated driver's frame (+Z forward). Grip nodes own the
## contact points, so the mechanism and wrists cannot advance on separate clocks.
const TEAK := Color("975327")
const INK := Color("263f47")
const BRASS := Color("efb44c")
const ROPE := Color("fce0a3")
var winch_depth := 0.0
var kind: String
var wheel: Node3D
var left: Node3D
var right: Node3D
var rods: Array[MeshInstance3D] = []
var drive := 0.0
var steer := 0.0
var phase := 0.0
var lean := 0.0
var twist := 0.0
var roll := 0.0
var look := 0.0
var effort := 0.0

func _part(parent: Node3D, mesh: PrimitiveMesh, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.68
	mesh.material = mat
	part.mesh = mesh
	parent.add_child(part)
	return part

func _bar(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var tube := CylinderMesh.new()
	tube.radial_segments = 10
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = 1.0
	var part := _part(parent,tube,color)
	_align(part,a,b)
	return part

func _align(part: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b-a
	part.transform = Transform3D(Basis(Quaternion(Vector3.UP,d.normalized())).scaled_local(Vector3(1,d.length(),1)),(a+b)*0.5)

func _knob(parent: Node3D, color: Color) -> Node3D:
	var knob := SphereMesh.new()
	knob.radius = 0.062
	knob.height = 0.124
	knob.radial_segments = 12
	knob.rings = 6
	return _part(parent,knob,color)

func setup(model: Node3D, id: String) -> void:
	name = "Helm"
	kind = id
	model.add_child(self)
	position = model.get_node("RowingSeat").position
	basis = Basis(Vector3.UP,PI).scaled_local(model.scale.inverse())
	if id in ["storm","cargo"]:
		wheel = Node3D.new()
		add_child(wheel)
		var r := 0.275 if id == "storm" else 0.322
		wheel.position = Vector3(0,0.475,0.377)
		_bar(self,Vector3(0,-0.26,0.54),wheel.position,0.055,INK)
		var rim := TorusMesh.new()
		rim.inner_radius = r-0.027
		rim.outer_radius = r+0.027
		_part(wheel,rim,INK if id=="storm" else TEAK).rotation.x = PI/2.0
		_knob(wheel,BRASS)
		for i in 6:
			var end := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/6.0)*r
			_bar(wheel,Vector3.ZERO,end * (1.19 if id=="cargo" else 1.0),0.019,BRASS)
		left = _knob(wheel,INK)
		right = _knob(wheel,INK)
		left.position = Vector3(-r,0,0)
		right.position = Vector3(r,0,0)
	else:
		left = _knob(self,TEAK if id=="sail" else INK)
		right = _knob(self,BRASS)
		for i in 2:
			rods.append(_bar(self,Vector3.ZERO,Vector3.UP,0.026,INK))
		if id == "sail":
			rods.append(_bar(self,Vector3.ZERO,Vector3.UP,0.018,ROPE))
			rods.append(_bar(self,Vector3.ZERO,Vector3.UP,0.018,ROPE))
		if id == "swift":
			rods.append(_bar(self,Vector3.ZERO,Vector3.UP,0.032,BRASS))
	tick(0.0,0.0,0.0,0.0,0.0)

func tick(dt: float, speed: float, turn: float, power: float, wave_roll: float) -> void:
	var blend := 1.0-exp(-6.5*dt)
	drive = lerpf(drive,speed,blend)
	steer = lerpf(steer,clampf(turn,-1.0,1.0),blend)
	effort = lerpf(effort,power,blend)
	phase = fmod(phase+dt*(1.6+1.45*drive),TAU)
	var cycle := sin(phase)
	var sway := sin(phase*2.0)
	look = steer*0.38
	roll = -0.09*steer + wave_roll*0.36
	twist = 0.12*steer
	lean = 0.012*cycle
	match kind:
		"sail":
			var pull := drive*(0.5+0.5*cycle)
			left.position = Vector3(-0.31 + 0.12*steer,0.41,0.24+0.055*steer)
			right.position = Vector3(0.26+0.08*pull,0.59-0.20*pull,0.39-0.26*pull)
			_align(rods[0],Vector3(-0.43,-0.12,-0.40),left.position)
			_align(rods[1],Vector3(-0.43,-0.12,-0.40),Vector3(-0.45,-0.18,-1.1))
			var ring := get_node_or_null("../VesselOutfit/SheetEye") as Node3D
			var anchor := to_local(ring.global_position) if ring else Vector3(0,0.7,1.7)
			_align(rods[2],anchor,right.position)
			_align(rods[3],right.position,Vector3(0.49,-0.05,0.08))
			twist -= 0.22*pull
			lean += 0.10*drive-0.19*pull
			look += 0.15*pull
		"work":
			var throw := 0.13*drive+0.035*sway*drive
			left.position = Vector3(-0.32,0.425,0.20+throw-0.115*steer)
			right.position = Vector3(0.32,0.425-0.16*winch_depth,0.20+throw+0.115*steer+0.23*winch_depth)
			lean += 0.19*winch_depth
			look += 0.42*winch_depth
			twist += 0.24*winch_depth
			_align(rods[0],Vector3(-0.34,-0.09,0.23),left.position)
			_align(rods[1],Vector3(0.34,-0.09,0.23),right.position)
			lean += 0.115*drive
			twist -= 0.31*steer
		"swift":
			var center := Vector3(0,0.47,0.39)
			var span := Vector3(0.302,0.047*steer,0.133*steer)
			left.position = center-span
			right.position = center+span
			_align(rods[0],Vector3(0,-0.21,0.62),center)
			_align(rods[1],center-span*1.18,center+span*1.18)
			_align(rods[2],center+Vector3(0,0,-0.036)-span*0.49,center+Vector3(0,0,-0.036)+span*0.49)
			lean += 0.21*drive+0.075*effort
			roll -= 0.18*steer
			twist -= 0.41*steer
		"storm","cargo":
			var heavy := kind=="cargo"
			wheel.rotation.z = lerpf(wheel.rotation.z,steer*(0.92 if heavy else 0.62)+drive*(0.14*cycle+0.04*sway)-wave_roll*0.65,1.0-exp(-dt*(3.0 if heavy else 8.0)))
			roll += wheel.rotation.z * 0.27
			lean += 0.05*drive if heavy else 0.15*drive+absf(wave_roll)*0.21
			if heavy: look += 0.25*cycle*drive
			else: roll += wave_roll*0.43

func pose() -> Dictionary:
	return {"seat":global_transform.orthonormalized(),"left_grip":left.global_position,"right_grip":right.global_position,
		"helm":kind,"lean":lean,"twist":twist,"roll":roll,"look":look}
