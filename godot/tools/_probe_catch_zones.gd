extends SceneTree
## 渔获模型分区实测：读 sea_fish.fbx 近景 LOD 的顶点色与 UV，
## 回答「渔获为什么近景看起来是一片纯色」。
##
## 背景：2026-12-11 目检 13-catch-closeup 时渔获轮廓正确（背鳍 / 尾鳍形状都在），
## 但眼睛、鳍色、背腹渐变全没读出来 —— 整条一片均匀粉色。着色器
## `fish_catch.gdshader` 靠 UV.y（绕体相位）做背腹渐变、靠顶点色 g 通道做鳍 / 眼分区，
## 两者只要有一个没进到 Godot 就是这个结果。这里直接把网格里的数据统计出来。
##
## 用法（不需要主场景，纯读网格）：
##   Godot --path godot --headless --script res://tools/_probe_catch_zones.gd


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var lib = load("res://src/diving/fish_mesh_library.gd")
	var mesh: Mesh = lib.mesh(0)
	print("[zones] mesh=%s surfaces=%d" % [str(mesh), mesh.get_surface_count()])
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	print("[zones] verts=%d uvs=%d colors=%d" % [verts.size(), uvs.size(), colors.size()])
	if uvs.is_empty():
		print("[zones] FAIL 没有 UV —— 背腹渐变无从谈起")
	if colors.is_empty():
		print("[zones] FAIL 没有顶点色 —— 鳍 / 眼分区无从谈起")
	if uvs.is_empty() or colors.is_empty():
		quit(1)
		return

	var uv_y_min := INF
	var uv_y_max := -INF
	var uv_x_min := INF
	var uv_x_max := -INF
	# 顶点色 g 通道按 0.05 一档直方图 —— 分区值应当聚成三簇：0（躯干）/ 0.5（鳍）/ 1（眼）。
	var hist := {}
	var r_min := INF
	var r_max := -INF
	var fin_count := 0
	var eye_count := 0
	var body_count := 0
	for i in verts.size():
		var uv := uvs[i]
		uv_x_min = minf(uv_x_min, uv.x)
		uv_x_max = maxf(uv_x_max, uv.x)
		uv_y_min = minf(uv_y_min, uv.y)
		uv_y_max = maxf(uv_y_max, uv.y)
		var c := colors[i]
		r_min = minf(r_min, c.r)
		r_max = maxf(r_max, c.r)
		var bucket := int(round(c.g * 20.0))
		hist[bucket] = int(hist.get(bucket, 0)) + 1
		if c.g > 0.75:
			eye_count += 1
		elif c.g > 0.25:
			fin_count += 1
		else:
			body_count += 1
	print("[zones] UV.x %.3f..%.3f  UV.y %.3f..%.3f" % [uv_x_min, uv_x_max, uv_y_min, uv_y_max])
	print("[zones] COLOR.r %.3f..%.3f" % [r_min, r_max])
	print("[zones] 分区：躯干 %d / 鳍 %d / 眼 %d（共 %d）" % [body_count, fin_count, eye_count, verts.size()])
	var keys := hist.keys()
	keys.sort()
	var line := ""
	for k in keys:
		line += "%.2f=%d  " % [float(k) / 20.0, int(hist[k])]
	print("[zones] COLOR.g 直方图：", line)

	# 眼睛到底有多大：眼球顶点在世界里的包围盒（按鱼身比例）。
	var eye_box := AABB()
	var first := true
	for i in verts.size():
		if colors[i].g > 0.75:
			eye_box = AABB(verts[i], Vector3.ZERO) if first else eye_box.expand(verts[i])
			first = false
	if not first:
		print("[zones] 眼部分区包围盒 size=%s center=%s" % [str(eye_box.size), str(eye_box.get_center())])
	var fin_box := AABB()
	first = true
	for i in verts.size():
		var g := colors[i].g
		if g > 0.25 and g <= 0.75:
			fin_box = AABB(verts[i], Vector3.ZERO) if first else fin_box.expand(verts[i])
			first = false
	if not first:
		print("[zones] 鳍分区包围盒 size=%s center=%s" % [str(fin_box.size), str(fin_box.get_center())])

	var bounds: Array = lib.body_bounds()
	print("[zones] body_bounds center=%s half=%s" % [str(bounds[0]), str(bounds[1])])
	quit(0)
