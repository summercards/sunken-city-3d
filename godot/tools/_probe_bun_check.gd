extends SceneTree
const Support = preload("res://tests/avatar_customization_support.gd")
const Models = preload("res://src/avatar/avatar_hair_models.gd")
const Conform = preload("res://src/avatar/avatar_hair_conform.gd")
func _init() -> void: call_deferred("run")
func run() -> void:
	for style in ["side_bun", "twin_buns", "low_braid"]:
		var entry: Dictionary = Models.fit()[style]
		var source: Mesh = Models.mesh_for(style)
		var seat: Transform3D = Models.seat_for(entry)
		var vertices: PackedVector3Array = source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = source.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		var count := vertices.size()
		var head := PackedVector3Array()
		head.resize(count)
		for i in count: head[i] = seat * vertices[i]
		var adjacency: Array = []
		adjacency.resize(count)
		for i in count: adjacency[i] = PackedInt32Array()
		for i in range(0, indices.size(), 3):
			for j in 3:
				var a := indices[i + j]; var b := indices[i + (j + 1) % 3]
				adjacency[a].append(b); adjacency[b].append(a)
		var label := PackedInt32Array(); label.resize(count); label.fill(-1)
		var sizes: Array[int] = []
		for start in count:
			if label[start] != -1: continue
			var c := sizes.size(); sizes.append(0)
			var pending := [start]; label[start] = c
			while not pending.is_empty():
				var v: int = pending.pop_back(); sizes[c] += 1
				for n: int in adjacency[v]:
					if label[n] == -1: label[n] = c; pending.append(n)
		var shell := 0
		for c in sizes.size():
			if sizes[c] > sizes[shell]: shell = c
		var after := Conform.conformed(style)
		for c in sizes.size():
			if c == shell: continue
			var qmin := INF; var qmax := 0.0
			var bqmin := INF; var bqmax := 0.0
			var smin := INF; var smax := 0.0
			for i in count:
				if label[i] != c: continue
				var bq := Vector3(head[i].x/Support.RADII.x, head[i].y/Support.RADII.y, head[i].z/Support.RADII.z).length()
				var aq := Vector3(after[i].x/Support.RADII.x, after[i].y/Support.RADII.y, after[i].z/Support.RADII.z).length()
				bqmin = minf(bqmin, bq); bqmax = maxf(bqmax, bq)
				qmin = minf(qmin, aq); qmax = maxf(qmax, aq)
			# shell extent for comparison
			for i in count:
				if label[i] != shell: continue
				var sq := Vector3(head[i].x/Support.RADII.x, head[i].y/Support.RADII.y, head[i].z/Support.RADII.z).length()
				smin = minf(smin, sq); smax = maxf(smax, sq)
			print("[bun] %-10s comp%d n=%-4d q before=%.3f..%.3f after=%.3f..%.3f  shell q=%.3f..%.3f" % [
				style, c, sizes[c], bqmin, bqmax, qmin, qmax, smin, smax])
	quit(0)
