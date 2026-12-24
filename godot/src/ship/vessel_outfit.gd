extends RefCounted
## Visual fittings only, in ReferenceSkiff local coordinates (-Z bow).
## Under Model so the rig inherits the existing hull's heave, pitch and roll.
const OUTBOARD := preload("res://scenes/components/reference_skiff/outboard.tscn")
const ROPE := preload("res://scenes/components/reference_skiff/rope_coil.tscn")
const MATTE := preload("res://assets/materials/reference_skiff/matte.tres")
const GLOSS := preload("res://assets/materials/reference_skiff/gloss.tres")
const METAL := preload("res://assets/materials/reference_skiff/metal.tres")
# Cells on the skiff's shared 8x8 palette, counted from the top left.
const CANVAS := 0
const HONEY := 9
const OAK := 11
const TEAK := 13
const ICE := 16
const AQUA := 18
const SEA := 20
const NAVY := 23
const JADE := 38
const BRASS := 50
const AMBER := 51
const ORANGE := 53
const RED := 55
const INK := 56
const SLATE := 58
const SILVER := 60
const WHITE := 63
const SIDES := [-1.0, 1.0]

var _mesh := SurfaceTool.new()


func apply(boat: Node3D, id: String) -> void:
	if not is_instance_valid(boat): return
	var model := boat.get_node_or_null("Model") as Node3D
	if model == null: return
	var previous := model.get_node_or_null("VesselOutfit")
	if previous != null:
		if previous.get_meta("vessel_id", "") == id: return
		var stored: Dictionary = previous.get_meta("stored", {})
		for path in stored:
			var part := model.get_node_or_null(path) as Node3D
			if part != null: part.visible = stored[path]
		model.remove_child(previous)
		previous.queue_free()
	model.scale = preload("res://src/ship/vessel_catalog.gd").SIZE.get(id,Vector3.ONE)
	if id not in ["sail", "work", "swift", "storm", "cargo"]: return
	var outfit := Node3D.new()
	outfit.name = "VesselOutfit"
	outfit.set_meta("vessel_id", id)
	# Store visibility on the installed outfit so even a new adapter can remove it.
	# Hide the pivots and their render children. The shared stroke sampler can
	# briefly show its pivots during boarding, even before the helm pose is bound.
	var hide_parts := ["OarL", "OarR", "OarL/OarLVisual", "OarR/OarRVisual",
		"Parts/oarlock_038", "Parts/oarlock_039", "Parts/luggage_033"]
	if id in ["storm","cargo"]:
		hide_parts.append_array(["Parts","NavigationLampPost","BowLantern","BoatLamp"])
	if id == "swift": hide_parts.append("Parts/outboard_032")
	if id in ["work", "cargo", "swift"]: hide_parts.append("Parts/rope_coil_043")
	if id in ["storm", "swift"]: hide_parts.append_array(["Parts/fender_034", "Parts/fender_035"])
	var hidden := {}
	for path in hide_parts:
		var part := model.get_node_or_null(path) as Node3D
		if part == null: continue
		hidden[path] = part.visible
		part.hide()
	outfit.set_meta("stored", hidden)
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		"sail": _sail(outfit)
		"work": _work(outfit)
		"swift": _swift(outfit)
		"storm": preload("res://src/ship/rescue_launch.gd").new().build(outfit)
		"cargo": preload("res://src/ship/houseboat.gd").new().build(outfit)
	model.add_child(outfit)


# Batch fixed fittings by material. No new per-frame scripts, lights or physics.
func _finish(root: Node3D, label: String, material: Material = MATTE) -> void:
	_mesh.set_material(material)
	_mesh.index()
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = _mesh.commit()
	root.add_child(part)
	_mesh.clear()
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)


func _reuse(root: Node3D, scene: PackedScene, label: String, p: Vector3) -> void:
	var part := scene.instantiate() as Node3D
	part.name = label
	part.set("instance_id", "boat/outfit/" + label)
	part.position = p
	root.add_child(part)


func _tri(a: Vector3, b: Vector3, c: Vector3, cell: int) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-14: return
	_mesh.set_normal(normal.normalized())
	_mesh.set_uv((Vector2(cell % 8, floori(cell / 8.0)) + Vector2(0.5, 0.5)) / 8.0)
	# Clockwise faces in Godot. Skiff materials also light the back of the canvas.
	_mesh.add_vertex(a)
	_mesh.add_vertex(c)
	_mesh.add_vertex(b)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, cell: int) -> void:
	_tri(a, b, c, cell)
	_tri(a, c, d, cell)


# Rounded plan, bevels at the upper and lower edges.
func _block(p: Vector3, size: Vector3, cell: int, chamfer := 0.045) -> void:
	var h := size * 0.5
	var cut := minf(chamfer, minf(h.x, h.z) * 0.72)
	var edge := minf(h.y * 0.45, cut * 0.48)
	var ring := PackedVector3Array([
		Vector3(-h.x + cut, 0, -h.z), Vector3(h.x - cut, 0, -h.z),
		Vector3(h.x, 0, -h.z + cut), Vector3(h.x, 0, h.z - cut),
		Vector3(h.x - cut, 0, h.z), Vector3(-h.x + cut, 0, h.z),
		Vector3(-h.x, 0, h.z - cut), Vector3(-h.x, 0, -h.z + cut)])
	var up := Vector3.UP * h.y
	var side := Vector3.UP * (h.y - edge)
	var inset := Vector3(1.0 - edge / h.x, 1, 1.0 - edge / h.z)
	for i in 8:
		var a := p + ring[i]
		var b := p + ring[(i + 1) % 8]
		var c := p + ring[i] * inset
		var d := p + ring[(i + 1) % 8] * inset
		_quad(a - side, a + side, b + side, b - side, cell)
		_quad(a + side, c + up, d + up, b + side, cell)
		_quad(c - up, a - side, b - side, d - up, cell)
		_tri(p + up, d + up, c + up, cell)
		_tri(p - up, c - up, d - up, cell)


func _rod(a: Vector3, b: Vector3, radius: float, cell: int, sides := 8) -> void:
	var axis := (b - a).normalized()
	var ref := Vector3.RIGHT if absf(axis.y) > 0.9 else Vector3.UP
	var arm := axis.cross(ref).normalized() * radius
	var u := arm
	for i in sides:
		var v := arm.rotated(axis, TAU * float(i + 1) / sides)
		_quad(a + u, a + v, b + v, b + u, cell)
		_tri(a, a + v, a + u, cell)
		_tri(b, b + u, b + v, cell)
		u = v


# The cap rail flares outwards along the original gunwale.
func _trim(cell: int, radius := 0.045, level := 0.515) -> void:
	var stations := [Vector2(0.05, -2.89), Vector2(0.55, -2.3), Vector2(0.90, -1.75),
		Vector2(1.14, -1.0), Vector2(1.25, 0), Vector2(1.21, 1.0),
		Vector2(1.12, 1.85), Vector2(0.98, 2.39)]
	for sign_x: float in SIDES:
		var prev := Vector3.ZERO
		for station: Vector2 in stations:
			var p := Vector3(sign_x * station.x, level + maxf(0, -station.y) * 0.046, station.y)
			if prev != Vector3.ZERO: _rod(prev, p, radius, cell)
			prev = p


func _sail(root: Node3D) -> void:
	_trim(NAVY)
	var foot := Vector3(0, 0.56, -1.46)
	var head := Vector3(0, 4.89, -1.36)
	var boom := Vector3(0.04, 2.18, -1.42)
	var clew := Vector3(0.90, 2.46, 1.27)
	var bow := Vector3(0, 0.89, -2.68)
	_rod(foot, head, 0.074, TEAK, 12)
	_rod(boom, clew, 0.054, OAK)
	_rod(bow, head, 0.015, INK)
	for s: float in SIDES:
		_rod(Vector3(s * 1.08, 0.73, -1.04), head, 0.014, TEAK)
	_rod(clew, Vector3(0.85, 0.74, 2.10), 0.017, TEAK)
	for h: float in [0.66, 1.26, 2.14, 4.67, 4.86]:
		var at := foot.lerp(head, (h - foot.y) / (head.y - foot.y))
		_rod(at, at + Vector3.UP * 0.09, 0.094, BRASS, 12)
	var eye := Marker3D.new()
	eye.name = "SheetEye"
	eye.position = Vector3(0, 1.305, -1.34)
	root.add_child(eye)
	_rod(eye.position + Vector3.FORWARD * 0.07, eye.position, 0.045, BRASS)
	_rod(eye.position - Vector3.RIGHT * 0.12, eye.position + Vector3.RIGHT * 0.12, 0.026, TEAK)
	_tri(head, head - Vector3.UP * 0.31, head + Vector3(0.12, -0.08, 0.86), RED)
	_finish(root, "MastAndStays")
	# A raised boom clears the forward-facing helm.
	_cloth(boom, clew, Vector3(0.07, 4.68, -1.32), 0.36)
	_cloth(bow + Vector3.UP * 0.15, Vector3(-0.10, 1.32, -1.58), Vector3(-0.04, 4.19, -1.57), -0.24)
	_finish(root, "StripedCanvas")
	_reuse(root, ROPE, "SternCoil", Vector3(0.56, 0.604, 1.54))


func _cloth(a: Vector3, b: Vector3, head: Vector3, fullness: float) -> void:
	var previous := PackedVector3Array()
	for row in 17:
		var t := row / 16.0
		var points := PackedVector3Array()
		for col in 11:
			var x := col / 10.0
			var p := a.lerp(b, x).lerp(head, t)
			p.x += fullness * sin(PI * x) * (1.0 - t) * sin(PI * t + 0.24)
			points.append(p)
			if row > 0 and col > 0:
				var tint := RED if row in [2, 3, 13] else (15 if row == 1 else CANVAS)
				_quad(previous[col - 1], previous[col], p, points[col - 1], tint)
		previous = points


func _work(root: Node3D) -> void:
	_trim(INK, 0.09, 0.41)
	_trim(AMBER, 0.035)
	_block(Vector3(0, 0.69, 1.68), Vector3(2.15, 0.17, 0.78), SLATE)
	var pivot := Vector3(0.71, 0.76, 1.68)
	var elbow := Vector3(0.74, 2.65, 1.98)
	var tip := Vector3(1.18, 2.91, -0.87)
	_rod(pivot, pivot + Vector3.UP * 0.25, 0.29, INK, 16)
	_finish(root, "DavitBase")
	_rod(pivot, elbow, 0.156, AMBER)
	_rod(elbow, tip, 0.125, AMBER)
	_rod(pivot.lerp(elbow, 0.33), elbow.lerp(tip, 0.52), 0.075, SLATE)
	_rod(pivot.lerp(elbow, 0.33), pivot.lerp(elbow, 0.33).lerp(elbow.lerp(tip, 0.52), 0.56), 0.10, ORANGE)
	for pin: Vector3 in [elbow, tip]:
		_rod(pin - Vector3.RIGHT * 0.19, pin + Vector3.RIGHT * 0.19, 0.19, INK, 14)
		_rod(pin - Vector3.RIGHT * 0.21, pin + Vector3.RIGHT * 0.21, 0.09, BRASS, 12)
	var drum := Vector3(-0.30, 1.08, 1.64)
	_rod(drum - Vector3.RIGHT * 0.64, drum + Vector3.RIGHT * 0.64, 0.095, INK)
	for s: float in SIDES:
		var flange := drum + Vector3.RIGHT * s * 0.39
		_rod(flange - Vector3.RIGHT * 0.045, flange + Vector3.RIGHT * 0.045, 0.305, SEA, 16)
		_block(flange + Vector3(s * 0.105, -0.16, 0), Vector3(0.11, 0.39, 0.38), AMBER)
	for i in 9:
		var cable := drum + Vector3.RIGHT * (i - 4.5) * 0.077
		_rod(cable, cable + Vector3.RIGHT * 0.077, 0.225 if i % 2 else 0.215, HONEY, 16)
	var guide := elbow + Vector3.UP * 0.18
	_rod(drum + Vector3(0.22, 0.16, 0), guide, 0.023, TEAK)
	_rod(guide, tip + Vector3.UP * 0.16, 0.023, TEAK)
	var hook := tip - Vector3.UP * 1.22
	_rod(tip, hook, 0.02, TEAK)
	_block(hook, Vector3(0.15, 0.28, 0.21), BRASS)
	var end := hook - Vector3.UP * 0.12
	for i in 8:
		var next_point := end + Vector3(0, -0.063, 0).rotated(Vector3.RIGHT, -i * 0.56)
		_rod(end, next_point, 0.037, INK)
		end = next_point
	_finish(root, "DavitAndCableDrum")
	_rod(Vector3(0, 0.58, -1.48), Vector3(0, 0.92, -1.48), 0.17, OAK)
	_rod(Vector3(0, 0.91, -1.48), Vector3(0, 1.05, -1.48), 0.26, BRASS, 20)
	_rod(Vector3(0, 1.04, -1.48), Vector3(0, 1.06, -1.48), 0.21, NAVY, 20)
	_tri(Vector3(-0.06, 1.065, -1.43), Vector3(0, 1.065, -1.66), Vector3(0.06, 1.065, -1.43), RED)
	_finish(root, "BrassCompass", METAL)


func _swift(root: Node3D) -> void:
	_trim(NAVY, 0.065, 0.43)
	_trim(ICE, 0.035)
	# Low transom and matching pads keep the twin-engine boat compact.
	_block(Vector3(0, 0.62, 1.57), Vector3(1.88, 0.13, 0.55), NAVY, 0.15)
	for s: float in SIDES:
		_block(Vector3(0.46 * s, 0.72, 1.55), Vector3(0.85, 0.12, 0.52), WHITE, 0.12)
		var label := "PortMotor" if s < 0 else "StarboardMotor"
		_reuse(root, OUTBOARD, label, Vector3(0.15862 + s * 0.51, -0.45809, 2.41447))
		_block(Vector3(s * 0.51, 1.14, 2.57), Vector3(0.22, 0.045, 0.58), SEA)
		_block(Vector3(s * 0.51, 0.898, 2.57), Vector3(0.75, 0.088, 0.67), NAVY)
		# Pointed fairing and a tapered racing stripe under the wraparound glass.
		var nose := Vector3(0, 0.91, -2.69)
		var outer := Vector3(0.91 * s, 0.80, -1.55)
		var rear := Vector3(1.13 * s, 0.77, -0.39)
		var ridge := Vector3(0, 0.95, -0.39)
		_tri(nose, outer, ridge, WHITE)
		_tri(outer, rear, ridge, WHITE)
		_tri(nose + Vector3.UP * 0.01, ridge + Vector3.UP * 0.01, ridge.lerp(outer, 0.24) + Vector3.UP * 0.01, SEA)
		_rod(nose, outer, 0.05, AQUA)
		_rod(outer, rear, 0.05, AQUA)
	_finish(root, "TwinDriveFairing")
	var last_base := Vector3.ZERO
	var last_top := Vector3.ZERO
	for i in 13:
		var t := (i - 6) / 6.0
		var base := Vector3(t * 1.12, 0.94 - t*t*0.17, -1.36 + t*t*0.94)
		var top := Vector3(t * 0.99, 1.14 - t*t*0.23, -0.95 + t*t*0.60)
		if i > 0:
			_quad(last_base, base, top.lerp(base, 0.18), last_top.lerp(last_base, 0.18), SEA)
			_quad(last_top, top, top.lerp(base, 0.18), last_top.lerp(last_base, 0.18), ICE)
			_rod(last_base, base, 0.043, NAVY)
			_rod(last_top, top, 0.036, SILVER)
		if i in [0, 6, 12]: _rod(base, top, 0.036, SILVER)
		last_top = top
		last_base = base
	_finish(root, "SweptWindshield", GLOSS)
