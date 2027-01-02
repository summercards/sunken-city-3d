extends Node3D
## Coordinates match the local Blender assembly after Y/Z conversion.
## The existing 16 × 6 repair grid supplies its own floor. Never bridge a
## missing tile with the permanent annulus, including in the ruined state.
const Blockers := preload("res://src/world/blocker_set.gd")
const CENTER := Vector2(-1.075, -1.145)
const RADIUS := 21.3
const RAIL_R := 21.04
const TOP := 10.2
const STEP := TAU / 96.0
const FRONT := 9.0 * STEP
const WEST := -10.0 * STEP
const FRONT_GAP := asin(0.55 / RAIL_R)
const WEST_GAP := asin(1.55 / RAIL_R)
const ACTOR := 8192
const BOAT := 4096
# x, z, radius, height. These bases remain in place through all repair states.
const BASES := {
	"Dome": Vector4(7, -12.5, 3.5, 4.9),
	"Turbine": Vector4(-10, -12, 0.58, 7),
	"Cistern": Vector4(-6, -13, 1.95, 7),
	"Shelter": Vector4(-1, -16, 2.25, 3.2),
}

func _ready() -> void:
	var deck := _body("Roof", ACTOR)
	var floor_shape := ConcavePolygonShape3D.new()
	floor_shape.set_faces(_floor_faces())
	var floor_node := _shape(deck, "Floor", floor_shape, Vector3.ZERO)
	floor_node.set_meta("walk_surface", true)
	# The two stair mouths alone extend navigation through the outer rail.
	floor_node.set_meta("walk_faces", _floor_faces(true))
	for key: String in BASES:
		var base: Vector4 = BASES[key]
		var column := CylinderShape3D.new()
		column.radius = base.z
		column.height = base.w
		_shape(deck, key, column, Vector3(base.x, TOP + base.w * 0.5, base.y))
	_guard_rails(_body("GuardRails", ACTOR))
	_waterline(_body("Hull", BOAT))

func _edge(radius: float, angle: float) -> Vector2:
	return CENTER + Vector2(sin(angle), cos(angle)) * radius

func _floor_faces(navigation := false) -> PackedVector3Array:
	# Preserve the edges of each void by sampling segments more closely
	# than the distance to other boundaries before Delaunay triangulation.
	var points := PackedVector2Array()
	for i in range(-48, 48):
		var opening := absf(i * STEP - FRONT) <= FRONT_GAP or absf(i * STEP - WEST) <= WEST_GAP
		points.append(_edge(RAIL_R - 0.075 if navigation and not opening else RADIUS, STEP * i))
	var holes: Array[PackedVector2Array] = []
	var seam := PackedVector2Array([
		Vector2(-18.10,-7.77), Vector2(-5.55,-7.77), Vector2(-5.55,-6.87),
		Vector2(17.2,-6.87), Vector2(17.2,6.87), Vector2(-5.55,6.87),
		Vector2(-5.55,7.77), Vector2(-18.10,7.77)])
	for i in seam.size():
		var start := seam[i]
		var end := seam[(i+1)%seam.size()]
		var segments := ceili(start.distance_to(end) / 0.9)
		for j in segments:
			points.append(start.lerp(end, float(j)/segments))
	holes.append(seam)
	for base: Vector4 in BASES.values():
		var hole := PackedVector2Array()
		for i in 32:
			hole.append(Vector2(base.x, base.y) + Vector2.from_angle(i * TAU / 32.0) * base.z)
		points.append_array(hole)
		holes.append(hole)
	var indices := Geometry2D.triangulate_delaunay(points)
	var faces := PackedVector3Array()
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var b := points[indices[i+1]]
		var c := points[indices[i+2]]
		var centroid := (a + b + c) / 3.0
		if holes.any(func(hole): return Geometry2D.is_point_in_polygon(centroid, hole)):
			continue
		if (b - a).cross(c - a) < 0.0:
			var swap := b
			b = c
			c = swap
		for point: Vector2 in [a, b, c]:
			faces.append(Vector3(point.x, TOP, point.y))
	# Three matching, mitred 0.90 m ramps up to the raised west edge.
	var inner := [Vector3(-6.45,10.56,-6.87), Vector3(-17.2,10.56,-6.87),
		Vector3(-17.2,10.56,6.87), Vector3(-6.45,10.56,6.87)]
	var outer := [Vector3(-5.55,TOP,-7.77), Vector3(-18.10,TOP,-7.77),
		Vector3(-18.10,TOP,7.77), Vector3(-5.55,TOP,7.77)]
	for i in 3:
		faces.append_array(PackedVector3Array([inner[i], outer[i+1], outer[i],
			inner[i], inner[i+1], outer[i+1]]))
	faces.append_array(PackedVector3Array([inner[0], outer[0], Vector3(-5.55,TOP,-6.87),
		inner[3], Vector3(-5.55,TOP,6.87), outer[3]]))
	return faces

func _guard_rails(body: StaticBody3D) -> void:
	# Clip exactly at the bridge mouths. WestGate occupies the wider
	# opening until the cat staircase and its own rails are installed.
	_arc(body, WEST + WEST_GAP, FRONT - FRONT_GAP)
	_arc(body, FRONT + FRONT_GAP, TAU + WEST - WEST_GAP)

func _arc(body: StaticBody3D, start: float, end: float) -> void:
	var a := _edge(RAIL_R, start)
	for i in range(floori(start/STEP)+1, ceili(end/STEP)+1):
		var b := _edge(RAIL_R, minf(i * STEP, end))
		var section := BoxShape3D.new()
		section.size = Vector3(a.distance_to(b) + 0.012, 1.2, 0.15)
		var mid := (a+b) * 0.5
		var rail := _shape(body, "Rail%02d" % body.get_child_count(), section, Vector3(mid.x, TOP + 0.5, mid.y))
		rail.rotation.y = -(b-a).angle()
		a = b

func _waterline(body: StaticBody3D) -> void:
	# No hull collision is attached to the submerged storeys or roof overhangs.
	# Match the 96-sided drum. A single large cylinder missed hull sweeps
	# along its north normal, so partition the convex hull into 12 sectors.
	for i in 12:
		var sector := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for y: float in [-1.0, 1.0]:
			points.append(Vector3(0, y, 0))
			for j in 9:
				var angle := STEP * (i * 8 + j)
				points.append(Vector3(RADIUS * cos(angle), y, -RADIUS * sin(angle)))
		sector.points = points
		_shape(body, "Drum%02d" % i, sector, Vector3(CENTER.x, 7.2, CENTER.y))
	var blocks := Blockers.new()
	blocks.name = "Blockers"
	blocks.mode = "manual"
	# Local occupied water for driftables and placement. Actual hull contact
	# uses the shapes above, not the rectangular approximation.
	var depth := RADIUS / 32.0
	for i in range(-32, 32):
		var z := depth * i
		var reach := maxf(absf(z + depth * 0.5) - depth * 0.5, 0.0)
		var half_width := sqrt(RADIUS * RADIUS - reach * reach)
		blocks.manual_rects.append(Rect2(CENTER.x - half_width, CENTER.y + z, 2.0 * half_width, depth))
	add_child(blocks)

func _body(label: String, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = layer
	body.collision_mask = 0
	add_child(body)
	return body

func _shape(body: StaticBody3D, label: String, shape: Shape3D, p: Vector3) -> CollisionShape3D:
	var node := CollisionShape3D.new()
	node.name = label
	node.shape = shape
	node.position = p
	body.add_child(node)
	return node
