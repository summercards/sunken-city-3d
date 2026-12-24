extends RefCounted
## Full-scale twin-pontoon houseboat, built under the existing moving Model.
## The exact half-outline in metres is also the clearance contract for VesselFit.
const OUTLINE := [
	Vector2(1.96, -6.675), Vector2(2.73, -5.43),
	Vector2(2.73, 6.01), Vector2(2.31, 6.675)
]
const MATTE := preload("res://assets/materials/reference_skiff/matte.tres")
const GLASS := preload("res://assets/materials/reference_skiff/gloss.tres")
const METAL := preload("res://assets/materials/reference_skiff/metal.tres")
const SIDES := [-1.0, 1.0]
# Palette UV cells on sea_cozy_8x8, shared with the original yellow skiff.
const LINEN := 0
const PINE := 9
const OAK := 11
const TEAK := 13
const SKY := 16
const AQUA := 18
const SEA := 20
const NAVY := 23
const JADE := 38
const BRASS := 50
const GOLD := 51
const RED := 55
const INK := 56
const SILVER := 60
const WHITE := 63

var _builder := SurfaceTool.new()


func build(parent: Node3D) -> void:
	var ship := Node3D.new()
	ship.name = "Houseboat"
	var factor: Vector3 = preload("res://src/ship/vessel_catalog.gd").SIZE["cargo"]
	ship.scale = factor.inverse()
	parent.add_child(ship)
	var hull := Node3D.new()
	hull.name = "Hull"
	ship.add_child(hull)
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	_pontoons(hull)
	_deck(ship)
	_bridge(ship)
	_freight(ship)
	_guardrails(ship)
	var house := Node3D.new()
	house.name = "Deckhouse"
	house.set_script(preload("res://src/ship/houseboat_cutaway.gd"))
	_cabin(house)
	_roof(house)
	_rooftop(house)
	ship.add_child(house)


func _batch(parent: Node3D, label: String, material: Material = MATTE) -> void:
	_builder.set_material(material)
	_builder.index()
	var render := MeshInstance3D.new()
	render.mesh = _builder.commit()
	render.name = label
	parent.add_child(render)
	_builder.clear()
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)


func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: int) -> void:
	_builder.set_uv((Vector2(tint % 8, floori(tint / 8.0)) + Vector2.ONE * 0.5) * 0.125)
	_builder.set_normal((b - a).cross(c - a).normalized())
	for point: Vector3 in [a, c, b, a, d, c]:
		_builder.add_vertex(point)


# Hexagonal or octagonal pipes, also used for spars, brackets and trim.
func _pipe(a: Vector3, b: Vector3, r: float, tint: int, steps := 8) -> void:
	var axis := (b - a).normalized()
	var ref := Vector3.RIGHT if absf(axis.y) > 0.95 else Vector3.UP
	var arm := axis.cross(ref).normalized() * r
	var u := arm
	for i in steps:
		var v := arm.rotated(axis, TAU * (i + 1) / steps)
		_face(a + u, a + v, b + v, b + u, tint)
		_cap(a, a + v, a + u, tint)
		_cap(b, b + u, b + v, tint)
		u = v


func _cap(a: Vector3, b: Vector3, c: Vector3, tint: int) -> void:
	_builder.set_normal((b - a).cross(c - a).normalized())
	_builder.set_uv((Vector2(tint % 8, floori(tint / 8.0)) + Vector2.ONE * 0.5) * 0.125)
	_builder.add_vertex(a)
	_builder.add_vertex(c)
	_builder.add_vertex(b)


# Single chamfer around exposed corners. Use the underside of the same profile
# for the rafters, crates, hatches and window ledges.
func _box(p: Vector3, size: Vector3, tint: int, cut := 0.038) -> void:
	var x := size.x * 0.5
	var z := size.z * 0.5
	var y := Vector3.UP * size.y * 0.5
	var r := minf(cut, minf(x,z) * 0.68)
	var ring := PackedVector3Array([Vector3(-x+r,0,-z), Vector3(x-r,0,-z),
		Vector3(x,0,-z+r), Vector3(x,0,z-r), Vector3(x-r,0,z), Vector3(-x+r,0,z),
		Vector3(-x,0,z-r), Vector3(-x,0,-z+r)])
	for i in 8:
		var a := p + ring[i]
		var b := p + ring[(i + 1) % 8]
		_face(a - y, a + y, b + y, b - y, tint)
		_cap(p + y, b + y, a + y, tint)
		_cap(p - y, a - y, b - y, tint)


func _pontoons(hull: Node3D) -> void:
	# Each section gives station, half beam of one float and lift at the stem.
	var sections := [Vector3(-6.675,0.13,0.36), Vector3(-6.21,0.43,0.16),
		Vector3(-5.43,0.86,0.01), Vector3(-4.15,0.905,0), Vector3(5.72,0.905,0),
		Vector3(6.01,0.84,0), Vector3(6.52,0.51,0.04)]
	var contour := [Vector2(-0.58,-0.56), Vector2(0.58,-0.56),
		Vector2(0.91,-0.26), Vector2(1.0,0.15), Vector2(1.0,0.34),
		Vector2(0.90,0.48), Vector2(-0.90,0.48), Vector2(-1.0,0.34),
		Vector2(-1.0,0.15), Vector2(-0.91,-0.26)]
	var colours := [INK, NAVY, NAVY, GOLD, LINEN, TEAK, LINEN, GOLD, NAVY, NAVY]
	for s: float in SIDES:
		var last := PackedVector3Array()
		for section: Vector3 in sections:
			var ring := PackedVector3Array()
			for q: Vector2 in contour:
				var lift := section.z * (0.48 - q.y)
				ring.append(Vector3(s * 1.79 + q.x * section.y, q.y + lift, section.x))
			for i in ring.size():
				var j := (i + 1) % ring.size()
				var axis := Vector3(s * 1.79, 0.12, section.x)
				if not last.is_empty():
					_face(last[i], last[j], ring[j], ring[i], colours[i])
				if section == sections.front(): _cap(axis, ring[j], ring[i], NAVY)
				if section == sections.back(): _cap(axis, ring[i], ring[j], NAVY)
			last = ring
	_batch(hull, "Pontoons")


func _beam(z: float) -> float:
	for i in range(1, OUTLINE.size()):
		var a: Vector2 = OUTLINE[i-1]
		var b: Vector2 = OUTLINE[i]
		if z <= b.y: return lerpf(a.x, b.x, (z-a.y)/(b.y-a.y))
	return OUTLINE.back().x


func _deck(ship: Node3D) -> void:
	# Recessed footwell beneath the original steering seat.
	_box(Vector3(0,0.035,0.12), Vector3(2.23,0.22,3.73), TEAK)
	for i in 10:
		_box(Vector3(0,0.162,-1.51+i*0.36), Vector3(2.01,0.044,0.347), PINE)
	for i in 36:
		var z0 := -6.57 + i * 0.365
		var z1 := z0 + 0.354
		var x0 := _beam(z0) - 0.045
		var x1 := _beam(z1) - 0.045
		var gap := 0.97 if z0 >= -1.65 and z0 < 1.76 else 0.0
		for s: float in SIDES:
			var a := Vector3(s * gap, 0.53, z0)
			var b := Vector3(s * x0, 0.53, z0)
			var c := Vector3(s * x1, 0.53, z1)
			var d := Vector3(s * gap, 0.53, z1)
			if s < 0: _face(a, b, c, d, PINE if i % 4 else OAK)
			else: _face(d, c, b, a, PINE if i % 4 else OAK)
			var down := Vector3.DOWN * 0.24
			_face(a + down,b + down,c + down,d + down,TEAK)
			_face(a, a + down, b + down, b, OAK)
			_face(b, b + down, c + down, c, TEAK)
			_face(c, c + down, d + down, d, OAK)
			if gap > 0.0: _face(d, d + down, a + down, a, TEAK)
	for s: float in SIDES:
		for i in range(1, OUTLINE.size()):
			var a: Vector2 = OUTLINE[i-1]
			var b: Vector2 = OUTLINE[i]
			var start := Vector3(s*(a.x-0.10),0.49,a.y*0.986)
			var end := Vector3(s*(b.x-0.10),0.49,b.y*0.986)
			_pipe(start, end, 0.101, LINEN)
			_pipe(start-Vector3.UP*0.14, end-Vector3.UP*0.14, 0.066, NAVY)
		_box(Vector3(s*0.97,0.345,0.18),Vector3(0.14,0.41,3.34),TEAK)
	_box(Vector3(0,0.436,-6.55), Vector3(3.91,0.28,0.22), LINEN)
	_box(Vector3(0,0.436,6.555), Vector3(4.67,0.28,0.22), LINEN)
	_batch(ship, "PlankedDeck")


func _bridge(ship: Node3D) -> void:
	# Seat top in metres. Helm and the seated skeleton are attached by Boat.
	_pipe(Vector3(0,0.16,0.704),Vector3(0,0.52,0.704),0.122,INK,12)
	_box(Vector3(0,0.48,0.704),Vector3(0.91,0.10,0.65),TEAK,0.12)
	_box(Vector3(0,0.555,0.704),Vector3(0.86,0.095,0.61),JADE,0.12)
	_box(Vector3(0,0.69,1.04),Vector3(0.88,0.34,0.12),TEAK)
	_box(Vector3(0,0.75,0.97),Vector3(0.79,0.21,0.08),JADE)
	_box(Vector3(0,0.47,-0.38),Vector3(1.58,0.63,0.51),NAVY,0.09)
	_box(Vector3(0,0.815,-0.38),Vector3(1.65,0.09,0.58),TEAK,0.12)
	for s: float in SIDES:
		_pipe(Vector3(s*0.53,0.84,-0.40),Vector3(s*0.53,0.91,-0.40),0.148,BRASS,16)
		_pipe(Vector3(s*0.53,0.90,-0.40),Vector3(s*0.53,0.92,-0.40),0.115,SKY,16)
		_pipe(Vector3(s*0.53,0.93,-0.40),Vector3(s*0.58,0.93,-0.47),0.016,RED)
		_box(Vector3(s*1.72,0.68,0.33),Vector3(0.73,0.32,2.25),NAVY,0.1)
		for i in 3:
			var z := -0.35+i*0.68
			_box(Vector3(s*1.72,0.87,z),Vector3(0.68,0.10,0.61),JADE if s>0 else LINEN)
			_box(Vector3(s*1.38,0.82,z),Vector3(0.054,0.15,0.13),BRASS)
	_batch(ship, "OpenBridge")


func _freight(ship: Node3D) -> void:
	# Tie-downs leave the central hatch accessible from the helm.
	_box(Vector3(0,0.57,-3.70),Vector3(1.74,0.095,2.36),TEAK)
	for i in 6:
		_box(Vector3(-0.685+0.274*i,0.64,-3.70),Vector3(0.25,0.06,2.2),OAK)
	for s: float in SIDES:
		_box(Vector3(s*0.54,0.69,-3.70),Vector3(0.09,0.055,2.31),INK)
		_crate(Vector3(1.73*s,0.53,-4.48),1.02,OAK)
		_crate(Vector3(1.73*s,0.53,-3.34),1.02,PINE)
		_crate(Vector3(1.71*s,0.53,-2.30),0.82,JADE)
		_pipe(Vector3(s*1.40,0.51,-5.87),Vector3(s*1.40,0.93,-5.87),0.105,INK)
		_pipe(Vector3(s*1.40,0.91,-5.87),Vector3(s*1.40,0.99,-5.87),0.171,BRASS)
	_crate(Vector3(-1.73,1.55,-4.46),0.69,SEA)
	_pipe(Vector3(0,0.52,-5.59),Vector3(0,0.86,-5.59),0.26,TEAK,16)
	_pipe(Vector3(0,0.85,-5.59),Vector3(0,0.92,-5.59),0.33,BRASS,16)
	_pipe(Vector3(0,0.91,-5.59),Vector3(0,1.02,-5.59),0.11,INK,16)
	_batch(ship,"FreightAndCapstan")


func _crate(base: Vector3, width: float, tint: int) -> void:
	var mid := base + Vector3.UP * width * 0.5
	_box(mid,Vector3.ONE * (width - 0.062),tint)
	for s: float in SIDES:
		_box(mid + Vector3.UP * s * (width*0.5-0.059),Vector3(width,0.118,width),TEAK)
		var end := mid + Vector3.RIGHT * s * (width*0.5-0.01)
		var diag := Vector3(0,0.44,0.44)*width
		_pipe(end-diag,end+diag,0.063,PINE,4)
		_box(mid + Vector3.BACK * s * (width*0.5-0.014),Vector3(width*0.34,0.18,0.04),LINEN)
		_box(mid + Vector3.RIGHT * s * width*0.31,Vector3(0.061,width+0.012,width+0.01),BRASS)


func _guardrails(ship: Node3D) -> void:
	for s: float in SIDES:
		# Leave the midships boarding gates open, with fenders fore and aft.
		for posts in [[-6.17,-5.15,-3.8,-2.5,-1.19],[1.30,2.72,4.30,5.83,6.18]]:
			var last := Vector3.ZERO
			for z: float in posts:
				var base := Vector3(s*(_beam(z)-0.22),0.5,z)
				var top := base + Vector3.UP * 0.72
				_pipe(base,top,0.046,WHITE)
				_pipe(top-Vector3.UP*0.08,top+Vector3.UP*0.04,0.067,BRASS)
				if last != Vector3.ZERO:
					_pipe(last,top,0.049,TEAK)
					_pipe(last-Vector3.UP*0.31,top-Vector3.UP*0.31,0.024,LINEN)
				last=top
		for z: float in [-4.92,-1.19,1.30,4.30]:
			var at := Vector3(s*2.63,0.51,z)
			_pipe(at+Vector3(-s*0.12,0.70,0),at,0.025,TEAK)
			_pipe(at-Vector3.UP*0.47,at+Vector3.UP*0.18,0.092,WHITE)
			_pipe(at-Vector3.UP*0.30,at+Vector3.UP*0.11,0.10,SEA)
		var lamp := Vector3(s*2.03,1.18,-6.17)
		_pipe(lamp-Vector3.UP*0.55,lamp+Vector3.UP*0.08,0.093,INK)
		_pipe(lamp+Vector3.UP*0.08,lamp+Vector3.UP*0.29,0.124,RED if s<0 else 27,12)
		_pipe(lamp+Vector3.UP*0.29,lamp+Vector3.UP*0.34,0.145,INK,12)
	# Stern swim ladder and transom cleats.
	for s: float in SIDES:
		_pipe(Vector3(s*0.39,-0.39,6.59),Vector3(s*0.39,0.95,6.59),0.042,SILVER)
		_pipe(Vector3(s*0.39,0.95,6.59),Vector3(s*0.39,0.53,6.26),0.042,SILVER)
	for i in 3:
		_pipe(Vector3(-0.39,-0.22+i*0.30,6.59),Vector3(0.39,-0.22+i*0.30,6.59),0.047,SILVER)
	_batch(ship, "RailsAndNavigationLights")


func _cabin(house: Node3D) -> void:
	# Curved-corner lower plinth, framed tongue-and-groove cabin and double sill.
	_box(Vector3(0,1.81,3.94),Vector3(3.88,2.57,3.95),LINEN,0.15)
	_box(Vector3(0,0.96,3.94),Vector3(3.96,0.83,4.03),NAVY,0.15)
	_box(Vector3(0,0.64,3.94),Vector3(4.00,0.16,4.07),TEAK,0.15)
	_box(Vector3(0,1.38,3.94),Vector3(4.02,0.096,4.10),PINE,0.15)
	_box(Vector3(0,2.89,3.94),Vector3(3.98,0.16,4.04),OAK,0.12)
	for s: float in SIDES:
		for z: float in [2.055,5.825]:
			_box(Vector3(s*1.86,1.79,z),Vector3(0.21,2.51,0.21),TEAK)
		# Rear-facing windows and side bays with projecting cills.
		for z: float in [3.01,4.87]:
			_box(Vector3(s*1.96,2.10,z),Vector3(0.105,1.17,1.58),TEAK)
			_box(Vector3(s*2.00,1.49,z),Vector3(0.23,0.097,1.69),OAK)
			for j: float in SIDES:
				_box(Vector3(s*2.021,2.10,z+j*0.36),Vector3(0.046,0.995,0.641),AQUA)
				_box(Vector3(s*2.05,2.44,z+j*0.36),Vector3(0.021,0.22,0.636),SKY)
				_box(Vector3(s*2.05,1.77,z+j*0.36),Vector3(0.020,0.32,0.636),SEA)
		for z: float in [1.964,5.915]:
			var front := -1.0 if z < 4.0 else 1.0
			var center := Vector3(s*1.22,2.10,z)
			_box(center,Vector3(1.01,1.16,0.12),TEAK)
			_box(center+Vector3(0,0,front*0.067),Vector3(0.855,0.995,0.043),SEA)
			_box(center+Vector3(0,0.18,front*0.095),Vector3(0.844,0.63,0.023),AQUA)
			_box(center+Vector3(0,0.36,front*0.11),Vector3(0.844,0.26,0.021),SKY)
			_box(center+Vector3(0,0.22,front*0.128),Vector3(0.912,0.055,0.038),LINEN)
			_box(center+Vector3(0,-0.60,0),Vector3(1.16,0.105,0.31),OAK)
	# Wheelhouse door, brass-rimmed porthole, jambs and footstep.
	_box(Vector3(0,1.58,1.89),Vector3(1.20,2.13,0.19),TEAK)
	for i in 5:
		_box(Vector3((i-2)*0.198,1.53,1.78),Vector3(0.188,1.98,0.075),OAK)
	_box(Vector3(0,0.58,1.70),Vector3(1.28,0.14,0.32),TEAK)
	_box(Vector3(0.35,1.45,1.69),Vector3(0.19,0.055,0.12),BRASS)
	_pipe(Vector3(0,2,1.74),Vector3(0,2,1.67),0.316,BRASS,24)
	_pipe(Vector3(0,2,1.69),Vector3(0,2,1.66),0.247,SEA,24)
	_batch(house,"WindowsAndDoor",GLASS)
	_lifering(Vector3(0,2.02,6.065))
	_batch(house,"RescueRing")


func _lifering(p: Vector3) -> void:
	for i in 32:
		var a := Vector3.UP.rotated(Vector3.BACK, TAU * i / 32.0)
		var b := Vector3.UP.rotated(Vector3.BACK, TAU * (i+1) / 32.0)
		_pipe(p+a*0.457,p+b*0.457,0.125,WHITE if i%8<2 else RED)
		_pipe(p+a*0.614,p+b*0.614,0.024,PINE,6)


func _roofline(x: float) -> float:
	return 3.51 - 0.57 * pow(absf(x) / 2.20, 2.1)


func _roof(house: Node3D) -> void:
	# Segmented barrel roof with shallow standing seams and warm hardwood fascia.
	for i in 18:
		var x := -2.20 + 4.4*i/18.0
		var next_x := -2.20 + 4.4*(i+1)/18.0
		var a := Vector3(x,_roofline(x),1.57)
		var b := Vector3(next_x,_roofline(next_x),1.57)
		var span := Vector3.BACK * 4.67
		var drop := Vector3.DOWN * 0.15
		_face(a,a+span,b+span,b,JADE)
		_face(a+drop,b+drop,b+span+drop,a+span+drop,TEAK)
		_face(a,b,b+drop,a+drop,OAK)
		_face(a+span,a+span+drop,b+span+drop,b+span,OAK)
		# Close the arched gable at each end without covering the window.
		var left := Vector3(a.x,2.88,a.z)
		var right := Vector3(b.x,2.88,b.z)
		for z: float in [0.44,4.31]:
			var offset := Vector3.BACK * z
			_face(a+offset,b+offset,right+offset,left+offset,LINEN)
		if i%2 == 0: _pipe(a,a+span,0.036,37)
	for s: float in SIDES:
		_pipe(Vector3(s*2.20,2.89,1.55),Vector3(s*2.20,2.89,6.26),0.089,LINEN)
		_pipe(Vector3(s*2.08,2.88,5.80),Vector3(s*2.08,0.64,5.80),0.057,JADE)
	# Striped hood over the entrance, clear of the wheel and the seated driver's head.
	for i in 9:
		var a := Vector3(-1.44+i*0.32,2.83,1.90)
		var b := a + Vector3(0,-0.19,-0.51)
		var step := Vector3.RIGHT * 0.32
		var cell := LINEN if i%2==0 else GOLD
		_face(a,a+step,b+step,b,cell)
		_face(b,b+step,b+step-Vector3.UP*0.11,b-Vector3.UP*0.11,cell)
	_batch(house,"ArchedRoof")


func _rooftop(house: Node3D) -> void:
	# Timber rack, two belted trunks, a canvas roll, radio aerial and flue.
	for s: float in SIDES:
		_box(Vector3(s*0.76,3.48,4.41),Vector3(0.11,0.20,2.09),TEAK)
	for i in 5:
		_box(Vector3(0,3.60,3.65+i*0.38),Vector3(2.24,0.095,0.325),OAK)
	for i in 2:
		var x := -0.54 + i*1.06
		_box(Vector3(x,3.89,4.09),Vector3(0.98,0.49,0.84),SEA if i == 0 else GOLD,0.11)
		for s: float in SIDES:
			_box(Vector3(x+s*0.31,3.90,4.09),Vector3(0.082,0.53,0.867),TEAK)
			_box(Vector3(x+s*0.31,4.17,4.09),Vector3(0.102,0.03,0.10),BRASS)
	_pipe(Vector3(-0.925,3.91,4.97),Vector3(0.925,3.91,4.97),0.25,LINEN,16)
	for s: float in SIDES:
		_pipe(Vector3(s*0.49,3.91,4.97),Vector3(s*0.59,3.91,4.97),0.26,TEAK,16)
	_batch(house,"RoofLuggage")
	_pipe(Vector3(-1.31,3.20,5.58),Vector3(-1.31,4.42,5.58),0.172,INK,14)
	_pipe(Vector3(-1.31,4.05,5.58),Vector3(-1.31,4.26,5.58),0.18,RED,14)
	_pipe(Vector3(-1.31,4.40,5.58),Vector3(-1.31,4.50,5.58),0.245,INK,14)
	var mast := Vector3(1.41,3.18,2.57)
	_pipe(mast,mast+Vector3.UP*1.82,0.047,SILVER)
	_pipe(mast,mast+Vector3.UP*0.42,0.105,INK)
	_pipe(mast+Vector3(-0.47,1.26,0),mast+Vector3(0.47,1.26,0),0.032,SILVER)
	_batch(house,"RadioAndChimney",METAL)
	var flag := mast+Vector3.UP*1.78
	_cap(flag,flag-Vector3.UP*0.45,flag+Vector3(0.15,-0.14,1.12),RED)
	_batch(house,"Pennant")
