extends SceneTree
## One-off: measure the imported hair meshes so the relaxed topology assertions
## in test_avatar_customization.gd state real facts instead of guesses.
const Models = preload("res://src/avatar/avatar_hair_models.gd")

func _init() -> void: call_deferred("run")

func run() -> void:
	var fit: Dictionary = Models.fit()
	for style in fit:
		var mesh: Mesh = Models.mesh_for(style)
		if mesh == null:
			print("[hair-mesh] %s MISSING" % style)
			continue
		var data: Array = mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var adjacency: Array = []
		adjacency.resize(vertices.size())
		for i in adjacency.size(): adjacency[i] = PackedInt32Array()
		var edges := {}
		var degenerate := 0
		for i in range(0, indices.size(), 3):
			var a := indices[i]; var b := indices[i + 1]; var c := indices[i + 2]
			if (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a]).length_squared() < 1e-15:
				degenerate += 1
			for j in 3:
				var first := indices[i + j]
				var second := indices[i + (j + 1) % 3]
				adjacency[first].append(second)
				adjacency[second].append(first)
				var edge := Vector2i(mini(first, second), maxi(first, second))
				edges[edge] = int(edges.get(edge, 0)) + 1
		# Connected components over vertex adjacency.
		var seen := {}
		var components := 0
		for start in vertices.size():
			if seen.has(start): continue
			components += 1
			var pending := [start]
			seen[start] = true
			while not pending.is_empty():
				var vertex: int = pending.pop_back()
				for neighbor in adjacency[vertex]:
					if not seen.has(neighbor):
						seen[neighbor] = true
						pending.append(neighbor)
		var boundary := {}
		var non_manifold := 0
		for edge in edges:
			if int(edges[edge]) > 2: non_manifold += 1
			if int(edges[edge]) == 1:
				boundary[edge.x] = int(boundary.get(edge.x, 0)) + 1
				boundary[edge.y] = int(boundary.get(edge.y, 0)) + 1
		var hem_vertices := 0
		var odd_hem := 0
		for key in boundary:
			hem_vertices += 1
			if int(boundary[key]) != 2: odd_hem += 1
		var unique := {}
		var sum := Vector3.ZERO
		for vertex in vertices:
			var key := Vector3(snappedf(vertex.x, 0.0001), snappedf(vertex.y, 0.0001), snappedf(vertex.z, 0.0001))
			if unique.has(key): continue
			unique[key] = true
			sum += key
		var expected: Dictionary = fit[style].source
		var matched := unique.size() == int(expected.unique_positions) \
			and absf(sum.x - float(expected.position_sum[0])) < 0.01 \
			and absf(sum.y - float(expected.position_sum[1])) < 0.01 \
			and absf(sum.z - float(expected.position_sum[2])) < 0.01
		print("[hair-mesh] %-10s surfaces=%d verts=%d indices=%d tris=%d components=%d degenerate=%d edges=%d nonmanifold=%d hem_vertices=%d odd_hem=%d unique=%d source_match=%s" % [
			style, mesh.get_surface_count(), vertices.size(), indices.size(), indices.size() / 3,
			components, degenerate, edges.size(), non_manifold, hem_vertices, odd_hem,
			unique.size(), str(matched)])
	quit(0)
