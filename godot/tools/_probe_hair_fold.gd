extends SceneTree
## One-off: catch geometry damage the conform may have caused.
##
## A per-vertex displacement can fold a triangle: if one corner moves far and its
## neighbours do not, the face flips and with cull_disabled its backside renders,
## which shows up as a dark wedge stuck to the skin. This counts flipped faces and
## lists where they are, plus every vertex left inside the skull.
const Support = preload("res://tests/avatar_customization_support.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")
const Models = preload("res://src/avatar/avatar_hair_models.gd")
const Conform = preload("res://src/avatar/avatar_hair_conform.gd")

func _init() -> void: call_deferred("run")

func _positions(style: String, conformed: bool) -> PackedVector3Array:
	var entry: Dictionary = Models.fit()[style]
	var seat: Transform3D = Models.seat_for(entry)
	var mesh: Mesh = Models.mesh_for(style)
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var offset := PackedVector3Array()
	if conformed:
		offset = Conform.deltas(style)
	var result := PackedVector3Array()
	for i in vertices.size():
		result.append(seat * (vertices[i] + (offset[i] if conformed else Vector3.ZERO)))
	return result

func _face_normal(points: PackedVector3Array, a: int, b: int, c: int) -> Vector3:
	return (points[b] - points[a]).cross(points[c] - points[a])

func run() -> void:
	for option in Catalog.options("hair_style"):
		var style: String = option.id
		var mesh: Mesh = Models.mesh_for(style)
		var indices: PackedInt32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		var before := _positions(style, false)
		var after := _positions(style, true)
		var flipped := 0
		var slivers := 0
		var worst_dot := 1.0
		var at := Vector3.ZERO
		var inside := 0
		var inside_lowest := INF
		for i in range(0, indices.size(), 3):
			var a := indices[i]
			var b := indices[i + 1]
			var c := indices[i + 2]
			var n0 := _face_normal(before, a, b, c)
			var n1 := _face_normal(after, a, b, c)
			if n0.length_squared() < 1e-18 or n1.length_squared() < 1e-18:
				continue
			# A sliver's normal is numerically unstable, so its sign says nothing
			# about whether the face actually folded. Compare against the triangle's
			# own scale: area / (longest edge)^2.
			var longest := maxf(before[a].distance_to(before[b]),
				maxf(before[b].distance_to(before[c]), before[c].distance_to(before[a])))
			var thinness := n0.length() / maxf(1e-12, longest * longest)
			if thinness < 0.02:
				slivers += 1
				continue
			var dot := n0.normalized().dot(n1.normalized())
			if dot < 0.0:
				flipped += 1
				if dot < worst_dot:
					worst_dot = dot
					at = (after[a] + after[b] + after[c]) / 3.0
		for p in after:
			var q := Vector3(p.x / Support.RADII.x, p.y / Support.RADII.y, p.z / Support.RADII.z).length()
			if q < 1.0:
				inside += 1
				inside_lowest = minf(inside_lowest, q)
		print("[fold] %-10s flipped=%-3d slivers=%-3d worst_dot=%.3f at=(%.3f,%.3f,%.3f)  inside_skull=%-3d lowest_q=%.4f" % [
			style, flipped, slivers, worst_dot, at.x, at.y, at.z, inside, inside_lowest])
	quit(0)
