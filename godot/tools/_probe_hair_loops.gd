extends SceneTree
## One-off: find every boundary loop in each hair mesh and say what it is.
##
## The imported styles are shells with openings. Some openings are the face /
## hem the style is designed around; others are ear cutouts, and because this
## project's head is a bare ellipsoid with no ears, an ear cutout reads as a
## dark hole showing the inside of the hair. This separates the loops so the ear
## ones can be closed.
const Support = preload("res://tests/avatar_customization_support.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")
const Models = preload("res://src/avatar/avatar_hair_models.gd")

func _init() -> void: call_deferred("run")

func run() -> void:
	for option in Catalog.options("hair_style"):
		var style: String = option.id
		var entry: Dictionary = Models.fit()[style]
		var source: Mesh = Models.mesh_for(style)
		var seat: Transform3D = Models.seat_for(entry)
		var data: Array = source.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var count := vertices.size()
		var head := PackedVector3Array()
		head.resize(count)
		for i in count:
			head[i] = seat * vertices[i]
		var edges := {}
		var adjacency: Array = []
		adjacency.resize(count)
		for i in count:
			adjacency[i] = PackedInt32Array()
		for i in range(0, indices.size(), 3):
			for j in 3:
				var a := indices[i + j]
				var b := indices[i + (j + 1) % 3]
				adjacency[a].append(b)
				adjacency[b].append(a)
				var key := Vector2i(mini(a, b), maxi(a, b))
				edges[key] = int(edges.get(key, 0)) + 1
		# Group boundary vertices into loops over boundary edges only.
		var boundary := {}
		for key: Vector2i in edges:
			if int(edges[key]) == 1:
				boundary[key.x] = true
				boundary[key.y] = true
		var loop_of := {}
		var loops: Array = []
		for start in boundary:
			if loop_of.has(start):
				continue
			var id := loops.size()
			var members: Array[int] = []
			var pending := [start]
			loop_of[start] = id
			while not pending.is_empty():
				var v: int = pending.pop_back()
				members.append(v)
				for n: int in adjacency[v]:
					if boundary.has(n) and not loop_of.has(n):
						loop_of[n] = id
						pending.append(n)
			loops.append(members)
		print("[loop] %s loops=%d" % [style, loops.size()])
		for id in loops.size():
			var members: Array = loops[id]
			var centre := Vector3.ZERO
			var ymin := INF
			var ymax := -INF
			var xmin := INF
			var xmax := -INF
			var zmin := INF
			var zmax := -INF
			var qmin := INF
			var qmax := 0.0
			for v: int in members:
				var p := head[v]
				centre += p
				ymin = minf(ymin, p.y); ymax = maxf(ymax, p.y)
				xmin = minf(xmin, p.x); xmax = maxf(xmax, p.x)
				zmin = minf(zmin, p.z); zmax = maxf(zmax, p.z)
				var q := Vector3(p.x / Support.RADII.x, p.y / Support.RADII.y, p.z / Support.RADII.z).length()
				qmin = minf(qmin, q); qmax = maxf(qmax, q)
			centre /= maxf(1, members.size())
			# A loop hugging the side of the skull at ear height is an ear cutout.
			var lateral := absf(centre.x) > 0.16
			var mid_y := centre.y > -0.16 and centre.y < 0.08
			var mid_z := absf(centre.z) < 0.12
			var ear := lateral and mid_y and mid_z
			print("[loop]   #%d n=%-3d centre=(%.3f,%.3f,%.3f) x=%.3f..%.3f y=%.3f..%.3f z=%.3f..%.3f q=%.3f..%.3f %s" % [
				id, members.size(), centre.x, centre.y, centre.z,
				xmin, xmax, ymin, ymax, zmin, zmax, qmin, qmax,
				"EAR" if ear else ""])
	quit(0)
