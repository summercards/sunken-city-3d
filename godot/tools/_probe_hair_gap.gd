extends SceneTree
## One-off: locate where each hair style floats away from the skull.
##
## The global q_min already sits at 1.00-1.03, so "does it touch the head" is
## not the question. What reads as a helmet is local: a hem that hangs off the
## back of the neck, a fringe sheet lifting off the forehead, a body that is
## uniformly thick. This buckets every sample by height and by azimuth so the
## offending regions can be named, and it reports the hem ring separately
## because the hem is where an open shell shows its edge.
const Support = preload("res://tests/avatar_customization_support.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")
const Models = preload("res://src/avatar/avatar_hair_models.gd")

var actor

func _init() -> void: call_deferred("run")

func run() -> void:
	var world := Node3D.new(); root.add_child(world)
	actor = preload("res://src/player/character.gd").new()
	world.add_child(actor); actor.build()
	actor.set_process(false); actor.set_physics_process(false)
	actor._reset_action_pose()
	for option in Catalog.options("hair_style"):
		var style: String = option.id
		actor.apply_avatar(Support.profile({"hair_style": style, "hat": "none", "hair_accessory": "none"}))
		var head: Node3D = actor.head_pivot.get_node("AvatarHead")
		# Hem vertices, found on the source mesh by edge count.
		var entry: Dictionary = Models.fit()[style]
		var mesh: Mesh = Models.mesh_for(style)
		var data: Array = mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var edges := {}
		for i in range(0, indices.size(), 3):
			for j in 3:
				var a := indices[i + j]; var b := indices[i + (j + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				edges[key] = int(edges.get(key, 0)) + 1
		var hem := {}
		for key in edges:
			if int(edges[key]) == 1:
				hem[key.x] = true; hem[key.y] = true
		var seat: Transform3D = Models.seat_for(entry)
		# Buckets: height bands in head space.
		var bands: Array[float] = [-1.0, -0.20, -0.10, 0.0, 0.10, 0.20, 1.0]
		var lines: Array[String] = []
		for b in bands.size() - 1:
			var lo: float = bands[b]; var hi: float = bands[b + 1]
			var count := 0
			var qmin := INF; var qmax := 0.0; var qsum := 0.0
			var rmax := 0.0; var ymin := INF; var ymax := -INF
			for v in vertices:
				var p: Vector3 = seat * v
				if p.y < lo or p.y >= hi: continue
				count += 1
				var q := Vector3(p.x / Support.RADII.x, p.y / Support.RADII.y, p.z / Support.RADII.z).length()
				qmin = minf(qmin, q); qmax = maxf(qmax, q); qsum += q
				rmax = maxf(rmax, Vector2(p.x, p.z).length())
				ymin = minf(ymin, p.y); ymax = maxf(ymax, p.y)
			if count == 0: continue
			lines.append("  y[%.2f,%.2f) n=%-4d q=%.3f..%.3f mean=%.3f  r_max=%.3f" % [
				lo, hi, count, qmin, qmax, qsum / count, rmax])
		print("[hair-gap] %s  hem=%d" % [style, hem.size()])
		for line in lines: print("[hair-gap] %s" % line)
		# Hem ring geometry in head space.
		var hcount := 0
		var hy_min := INF; var hy_max := -INF
		var hq_min := INF; var hq_max := 0.0
		var hr_min := INF; var hr_max := 0.0
		for v in vertices:
			var p: Vector3 = seat * v
			# hem is keyed by index, so walk indices
			pass
		for i in hem:
			var p: Vector3 = seat * vertices[i]
			hcount += 1
			hy_min = minf(hy_min, p.y); hy_max = maxf(hy_max, p.y)
			var q := Vector3(p.x / Support.RADII.x, p.y / Support.RADII.y, p.z / Support.RADII.z).length()
			hq_min = minf(hq_min, q); hq_max = maxf(hq_max, q)
			var r := Vector2(p.x, p.z).length()
			hr_min = minf(hr_min, r); hr_max = maxf(hr_max, r)
		print("[hair-hem] %-10s n=%-3d y=%.3f..%.3f q=%.3f..%.3f r=%.3f..%.3f" % [
			style, hcount, hy_min, hy_max, hq_min, hq_max, hr_min, hr_max])
	quit(0)
