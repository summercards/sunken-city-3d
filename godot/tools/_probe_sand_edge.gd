extends SceneTree
## 临时：量沙层网格里 cover（密度）沿「网格边界向内」的变化，确认边缘带到底有多宽。
func _init() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/baked/seabed_sand.json"))
	var index: Dictionary = parsed
	var bytes := FileAccess.get_file_as_bytes("res://assets/baked/seabed_sand.bin")
	var rows: Array = index["chunks"]
	# 统计每个顶点的 cover，以及「有多少三角面的三个顶点 cover 不全为 0 也不全为 1」。
	var histogram := [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	var edge_tris := 0
	var full_tris := 0
	var thin_edge := 0
	var total := 0
	for row: Dictionary in rows:
		var vc: int = int(row["vertex_count"])
		var ic: int = int(row["index_count"])
		var body := bytes.slice(int(row["offset"]), int(row["offset"]) + int(row["bytes"])).to_float32_array()
		var cover := PackedFloat32Array()
		cover.resize(vc)
		var cursor := vc * 6
		for i in vc:
			cover[i] = body[cursor + i * 4 + 1]
		var idx_base := vc * 6 + vc * 4
		for t in range(0, ic, 3):
			var a := cover[int(body[idx_base + t])]
			var b := cover[int(body[idx_base + t + 1])]
			var c := cover[int(body[idx_base + t + 2])]
			var low := minf(a, minf(b, c))
			var high := maxf(a, maxf(b, c))
			total += 1
			if high <= 0.02:
				continue
			if low >= 0.98:
				full_tris += 1
			else:
				edge_tris += 1
				# 边缘带宽度 = high - low。太窄（< 0.25）意味着从有沙到无沙只跨了不到半格，
				# 着色器在这点宽度里撕不出不规则形状，出来就是直边。
				if high - low < 0.25:
					thin_edge += 1
		for i in vc:
			histogram[clampi(int(cover[i] * 10.0), 0, 9)] += 1
	print("[edge] 三角面=%d  全沙=%d  边缘带=%d  其中过窄(<0.25)=%d（占边缘带 %.0f%%）"
		% [total, full_tris, edge_tris, thin_edge, float(thin_edge) / float(maxi(edge_tris, 1)) * 100.0])
	print("[edge] 顶点 cover 分 10 档 = ", histogram)
	quit(0)
