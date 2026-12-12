extends SceneTree
## One-off: show where the conform displacement actually lands.
##
## The conform is supposed to move the floating bulk and leave authored features
## (buns, braids, spikes) alone. Measuring displacement per connected component
## and per height band shows whether it does, and listing the worst-moved
## vertices names the damage when it does not.
const Support = preload("res://tests/avatar_customization_support.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")
const Models = preload("res://src/avatar/avatar_hair_models.gd")
const Conform = preload("res://src/avatar/avatar_hair_conform.gd")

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
		var offset := Conform.deltas(style)
		# Connected components over vertex adjacency.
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
		var label := PackedInt32Array()
		label.resize(count)
		label.fill(-1)
		var components := 0
		for start in count:
			if label[start] != -1:
				continue
			var pending := [start]
			label[start] = components
			while not pending.is_empty():
				var vertex: int = pending.pop_back()
				for neighbour: int in adjacency[vertex]:
					if label[neighbour] == -1:
						label[neighbour] = components
						pending.append(neighbour)
			components += 1
		print("[where] %s components=%d" % [style, components])
		for c in components:
			var members := 0
			var moved := 0.0
			var total := 0.0
			var qsum := 0.0
			var qmax := 0.0
			var ymin := INF
			var ymax := -INF
			var rmax := 0.0
			for i in count:
				if label[i] != c:
					continue
				members += 1
				var length := offset[i].length()
				total += length
				moved = maxf(moved, length)
				var q := Vector3(head[i].x / Support.RADII.x, head[i].y / Support.RADII.y, head[i].z / Support.RADII.z).length()
				qsum += q
				qmax = maxf(qmax, q)
				ymin = minf(ymin, head[i].y)
				ymax = maxf(ymax, head[i].y)
				rmax = maxf(rmax, Vector2(head[i].x, head[i].z).length())
			print("[where]   #%d n=%-4d mean_q=%.3f max_q=%.3f y=%.3f..%.3f r_max=%.3f  delta mean=%.4f max=%.4f" % [
				c, members, qsum / maxf(1, members), qmax, ymin, ymax, rmax,
				total / maxf(1, members), moved])
		# Worst-moved vertices, to name what the conform is damaging.
		var order: Array[int] = []
		for i in count:
			order.append(i)
		order.sort_custom(func(a: int, b: int) -> bool: return offset[a].length() > offset[b].length())
		for k in mini(6, count):
			var i: int = order[k]
			var p := head[i]
			var q := Vector3(p.x / Support.RADII.x, p.y / Support.RADII.y, p.z / Support.RADII.z).length()
			print("[where]   worst%d v=%-4d comp=%d head=(%.3f,%.3f,%.3f) q=%.3f delta=%.4f" % [
				k, i, label[i], p.x, p.y, p.z, q, offset[i].length()])
	quit(0)
