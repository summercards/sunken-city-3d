extends SceneTree
## One-off: find the vertices whose neighbouring faces disagree most after the
## conform. A spike that tears away from the bulk shows up as a vertex where the
## normals around it fan out, because it is the only thing holding a sheet.
const Support = preload("res://tests/avatar_customization_support.gd")
const Models = preload("res://src/avatar/avatar_hair_models.gd")
const Conform = preload("res://src/avatar/avatar_hair_conform.gd")

func _init() -> void: call_deferred("run")

func run() -> void:
	var style := "side_part"
	var entry: Dictionary = Models.fit()[style]
	var seat: Transform3D = Models.seat_for(entry)
	var source: Mesh = Models.mesh_for(style)
	var data: Array = source.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var count := vertices.size()
	var offset := Conform.deltas(style)
	var before := PackedVector3Array()
	var after := PackedVector3Array()
	for i in count:
		before.append(seat * vertices[i])
		after.append(seat * (vertices[i] + offset[i]))
	# Faces per vertex and the normal each contributes, before and after.
	var faces_of: Array = []
	faces_of.resize(count)
	for i in count:
		faces_of[i] = []
	for t in range(0, indices.size(), 3):
		for j in 3:
			faces_of[indices[t + j]].append(t)
	var result := []
	for i in count:
		var faces: Array = faces_of[i]
		if faces.size() < 3:
			continue
		# Spread of face normals around this vertex: 1 - |mean|.
		var mean_a := Vector3.ZERO
		var mean_b := Vector3.ZERO
		for t: int in faces:
			var a := indices[t]
			var b := indices[t + 1]
			var c := indices[t + 2]
			mean_a += (after[b] - after[a]).cross(after[c] - after[a]).normalized()
			mean_b += (before[b] - before[a]).cross(before[c] - before[a]).normalized()
		var spread_before := 1.0 - (mean_b / faces.size()).length()
		var spread_after := 1.0 - (mean_a / faces.size()).length()
		var grown := spread_after - spread_before
		if grown > 0.35 and offset[i].length() > 0.002:
			result.append([grown, i, spread_before, spread_after, offset[i].length(), after[i]])
	result.sort_custom(func(x, y): return float(x[0]) > float(y[0]))
	print("[tear] %s candidates=%d" % [style, result.size()])
	for k in mini(14, result.size()):
		var row: Array = result[k]
		print("[tear]   grown=%.3f v=%-4d spread %.3f>%.3f delta=%.4f at=(%.3f,%.3f,%.3f)" % [
			row[0], row[1], row[2], row[3], row[4], row[5].x, row[5].y, row[5].z])
	quit(0)
