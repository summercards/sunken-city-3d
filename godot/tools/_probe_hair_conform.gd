extends SceneTree
## One-off: compare the fitted seat against the conformed style, per style.
##
## Reports what the conform actually bought (thickness, hem gap) and what it
## must not cost (skull penetration, either eye band, triangle budget, source
## digest). The digest check matters most: the conform rides in UV channels, so
## the vertex positions must still be the exported ones.
const Support = preload("res://tests/avatar_customization_support.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")
const Models = preload("res://src/avatar/avatar_hair_models.gd")
const Conform = preload("res://src/avatar/avatar_hair_conform.gd")

func _init() -> void: call_deferred("run")

func _stats(points: PackedVector3Array) -> Dictionary:
	var qmin := INF
	var qmax := 0.0
	var total := 0.0
	var over := 0
	for p in points:
		var q := Vector3(p.x / Support.RADII.x, p.y / Support.RADII.y, p.z / Support.RADII.z).length()
		qmin = minf(qmin, q)
		qmax = maxf(qmax, q)
		total += q
		if q > 1.35:
			over += 1
	return {"qmin": qmin, "qmax": qmax, "mean": total / maxf(1.0, points.size()), "over": over}

func _bands(points: PackedVector3Array) -> Array[int]:
	var narrow := 0
	var wide := 0
	for p in points:
		if p.y > -0.043 and p.y < 0.060:
			if absf(p.x) < 0.215 and p.z > 0.18:
				wide += 1
			var front := Support.RADII.z * sqrt(maxf(0.0, 1.0 - pow(p.x / Support.RADII.x, 2.0) - pow(p.y / Support.RADII.y, 2.0)))
			for spacing in [0.070, 0.105]:
				for side in [-1.0, 1.0]:
					if absf(p.x - side * spacing) < 0.034 and p.z >= front - 0.001:
						narrow += 1
	return [narrow, wide]

func run() -> void:
	for option in Catalog.options("hair_style"):
		var style: String = option.id
		var entry: Dictionary = Models.fit()[style]
		var source: Mesh = Models.mesh_for(style)
		var seat: Transform3D = Models.seat_for(entry)
		var vertices: PackedVector3Array = source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var before := PackedVector3Array()
		for v in vertices:
			before.append(seat * v)
		var after := Conform.conformed(style)
		var centroids := Conform.conformed_centroids(style)
		var a := _stats(before)
		var b := _stats(after)
		var c := _stats(centroids)
		var bands_before := _bands(before)
		var bands_after := _bands(after)
		var bands_centroids := _bands(centroids)
		# The runtime mesh must still carry the exported positions.
		var mesh: Mesh = Conform.mesh_for(style)
		var data: Array = mesh.surface_get_arrays(0)
		var runtime: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var same := runtime.size() == vertices.size()
		var worst := 0.0
		if same:
			for i in runtime.size():
				worst = maxf(worst, runtime[i].distance_to(vertices[i]))
		var offset := Conform.deltas(style)
		var moved := 0.0
		for d in offset:
			moved = maxf(moved, d.length())
		print("[conform] %-10s q  before min=%.3f mean=%.3f max=%.3f over1.35=%-4d | after min=%.3f mean=%.3f max=%.3f over1.35=%-4d" % [
			style, a.qmin, a.mean, a.qmax, a.over, b.qmin, b.mean, b.qmax, b.over])
		print("[conform] %-10s centroid min=%.3f mean=%.3f max=%.3f over1.35=%-4d  bands n/w before=%d/%d after=%d/%d centroids=%d/%d" % [
			style, c.qmin, c.mean, c.qmax, c.over,
			bands_before[0], bands_before[1], bands_after[0], bands_after[1],
			bands_centroids[0], bands_centroids[1]])
		print("[conform] %-10s positions_identical=%s worst=%.9f  max_delta=%.4f  uv1=%s uv2=%s" % [
			style, str(same and worst < 1e-6), worst, moved,
			str(data[Mesh.ARRAY_TEX_UV] != null), str(data[Mesh.ARRAY_TEX_UV2] != null)])
	quit(0)
