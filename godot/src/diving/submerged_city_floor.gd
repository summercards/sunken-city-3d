@tool
extends StaticBody3D
## The road meshes supply the pit walls and bottoms. Cut the original sand
## surface and its physics together, before the district binds its materials.
@export var cuts: Array[Rect2] = []:
	set(value):
		cuts = value
		if is_node_ready():
			_rebuild()

var _bed: BoxMesh
var _base: Shape3D


func _ready() -> void:
	_bed = $Mesh.mesh as BoxMesh
	_base = $Collision.shape
	_rebuild()


func _notification(what: int) -> void:
	# Keep the authored BoxMesh and BoxShape3D in the editable scene.
	if not Engine.is_editor_hint() or not is_node_ready():
		return
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		_restore()
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_rebuild()


func _restore() -> void:
	$Mesh.mesh = _bed
	$Collision.shape = _base


func _rebuild() -> void:
	if not _bed:
		return
	if cuts.is_empty():
		_restore()
		return
	var half_size := _bed.size * 0.5
	var faces := _surface(half_size)
	if faces.is_empty():
		push_error("Road openings cover the entire sand bed")
		_restore()
		return
	var normals := PackedVector3Array()
	normals.resize(faces.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	arrays[Mesh.ARRAY_NORMAL] = normals
	var sand := ArrayMesh.new()
	sand.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	sand.surface_set_material(0, _bed.material)
	var shell := ConcavePolygonShape3D.new()
	shell.backface_collision = true
	shell.set_faces(faces)
	$Mesh.mesh = sand
	$Collision.shape = shell


func _surface(half_size: Vector3) -> PackedVector3Array:
	var extent := Vector2(half_size.x, half_size.z)
	var bounds := Rect2(-extent, extent * 2.0)
	var xs: Array[float] = [-extent.x, extent.x]
	var holes: Array[Rect2] = []
	for rect in cuts:
		var hole := rect.abs().intersection(bounds)
		if not hole.has_area():
			continue
		holes.append(hole)
		for x: float in [hole.position.x, hole.end.x]:
			if not xs.has(x):
				xs.append(x)
	xs.sort()
	holes.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.y < b.position.y)
	var faces := PackedVector3Array()
	# Each band only needs the edges of cuts touching it. Keep identical
	# vertices on both sides of every seam, including at the end of a cut.
	for i in range(1, xs.size()):
		var left := xs[i - 1]
		var right := xs[i]
		var z := -extent.y
		for hole in holes:
			if hole.position.x >= right or hole.end.x <= left:
				continue
			if hole.position.y > z:
				_strip(faces, holes, left, right, z, hole.position.y, half_size.y)
			z = maxf(z, hole.end.y)
		if z < extent.y:
			_strip(faces, holes, left, right, z, extent.y, half_size.y)
	return faces


static func _edge(holes: Array[Rect2], x: float, start: float, end: float) -> Array[float]:
	var zs: Array[float] = [start, end]
	for hole in holes:
		if x < hole.position.x or x > hole.end.x:
			continue
		for z: float in [hole.position.y, hole.end.y]:
			if z > start and z < end and not zs.has(z):
				zs.append(z)
	zs.sort()
	return zs


static func _strip(faces: PackedVector3Array, holes: Array[Rect2], x0: float, x1: float,
		start: float, end: float, y: float) -> void:
	var left := _edge(holes, x0, start, end)
	var right := _edge(holes, x1, start, end)
	var i := 0
	var j := 0
	while i + 1 < left.size() or j + 1 < right.size():
		faces.append(Vector3(x0, y, left[i]))
		faces.append(Vector3(x1, y, right[j]))
		if j + 1 == right.size() or (i + 1 < left.size() and left[i + 1] <= right[j + 1]):
			i += 1
			faces.append(Vector3(x0, y, left[i]))
		else:
			j += 1
			faces.append(Vector3(x1, y, right[j]))
