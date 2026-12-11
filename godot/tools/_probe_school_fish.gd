extends SceneTree
## 一次性探针：读海底鱼模型（fish_mesh_library）的实测几何，供钓点黑影改造定口径。
const FishMeshes = preload("res://src/diving/fish_mesh_library.gd")

func _init() -> void:
	var mesh := FishMeshes.mesh(0)
	if mesh == null or mesh.get_surface_count() == 0:
		print("PROBE_FAIL: 网格为空")
		quit(1)
		return
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	print("verts=", verts.size(), " uvs=", uvs.size(), " cols=", cols.size())
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var s_lo := INF
	var s_hi := -INF
	var zone_counts := {}
	var ao_min := 1.0
	var ao_max := 0.0
	for i in verts.size():
		var v := verts[i]
		lo = lo.min(v)
		hi = hi.max(v)
		if i < uvs.size():
			s_lo = minf(s_lo, uvs[i].x)
			s_hi = maxf(s_hi, uvs[i].x)
		if i < cols.size():
			var z := roundi(cols[i].g * 100.0) / 100.0
			zone_counts[z] = int(zone_counts.get(z, 0)) + 1
			ao_min = minf(ao_min, cols[i].r)
			ao_max = maxf(ao_max, cols[i].r)
	print("lo=", lo, " hi=", hi)
	print("size=", hi - lo, " center=", (lo + hi) * 0.5)
	print("spine_s range=", s_lo, "..", s_hi)
	print("zones=", zone_counts)
	print("ao range=", ao_min, "..", ao_max)
	print("frame_error=", FishMeshes.frame_error())
	print("tris=", FishMeshes.triangle_counts())
	print("body_bounds=", FishMeshes.body_bounds())
	# 吻端 / 尾端在 z 上的位置，确认朝向
	var nose_z := 0.0
	var nose_n := 0
	var tail_z := 0.0
	var tail_n := 0
	for i in verts.size():
		if uvs[i].x < 0.02:
			nose_z += verts[i].z
			nose_n += 1
		elif uvs[i].x > 0.95:
			tail_z += verts[i].z
			tail_n += 1
	print("nose_z=", nose_z / maxf(1.0, float(nose_n)), " (n=", nose_n, ") tail_z=", tail_z / maxf(1.0, float(tail_n)), " (n=", tail_n, ")")
	# 三个 LOD 的面数
	for lod in 3:
		var m := FishMeshes.mesh(lod)
		var total := 0
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			total += (idx.size() if idx.size() > 0 else a[Mesh.ARRAY_VERTEX].size()) / 3
		print("lod", lod, " tris=", total)
	quit(0)
