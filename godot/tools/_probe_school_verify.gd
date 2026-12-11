extends SceneTree
## 一次性探针：验改造后的钓点黑影**真的建得出来**，且几何口径与设计一致。
##
## 断言式地量五件事（都是「结构断言全绿但画面是空的」那类坑）：
##   1. 网格真的是海底鱼模型（面数 647、UV.x 有脊椎参数、吻端在 -Z）；
##   2. 材质是剪影 ShaderMaterial，且**不透明**（透明会被水面 shader 整片抹掉）；
##   3. 逐实例参数真的写进去了（phase / rate 逐条不同）；
##   4. 朝向：吻端（-Z）真的指向游动方向 —— 网格朝向与旧 animal_mesh 相反，最容易搞反；
##   5. 沉深：每条鱼最高点真的在浪面下 3–5 m。
const FishVisual = preload("res://src/pickups/fish_school_visual.gd")
const FishMeshes = preload("res://src/diving/fish_mesh_library.gd")

const WATER_LEVEL := 1.12


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var failures := 0
	var checks := 0

	# ---- 1. 网格身份 ----
	var mesh := FishMeshes.mesh(0)
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	checks += 1
	if indices.size() / 3 != 647 or verts.size() != 371 or uvs.size() != verts.size():
		failures += 1
		print("FAIL 网格身份：tris=%d verts=%d uvs=%d" % [indices.size() / 3, verts.size(), uvs.size()])
	else:
		print("OK 网格身份：647 面 / 371 顶点 / UV 齐备")
	checks += 1
	if FishMeshes.frame_error() != "":
		failures += 1
		print("FAIL 帧约定：", FishMeshes.frame_error())
	else:
		print("OK 帧约定：吻端 -Z / 背 +Y / 体长 1 m")
	var bounds := FishMeshes.body_bounds()
	var center: Vector3 = bounds[0]
	var half: Vector3 = bounds[1]
	print("   body_bounds center=%s half=%s top_y=%.4f" % [str(center), str(half), center.y + half.y])

	# ---- 建一群 480 cm 鲸鲨 + 一群 4 cm 海蝴蝶 ----
	var cases := [
		{"species": "fish_whale_shark", "length_cm": 480.0, "count": 6},
		{"species": "fish_sea_butterfly", "length_cm": 4.0, "count": 3},
		{"species": "fish_moray", "length_cm": 100.0, "count": 4},
	]
	for case: Dictionary in cases:
		var species: String = case["species"]
		var length_cm: float = case["length_cm"]
		var count: int = case["count"]
		var root := FishVisual.new()
		root.position = Vector3(0, WATER_LEVEL, 0)
		get_root().add_child(root)
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261210
		root.build(rng, count, 0.0, species, length_cm)
		root.animate(0.0, null)
		print("--- %s %.0f cm × %d 条 ---" % [species, length_cm, count])

		# ---- 2. 材质 ----
		var first := root.fish[0] as MeshInstance3D
		var mat := first.material_override as ShaderMaterial
		checks += 1
		if mat == null or mat.shader == null or not mat.shader.resource_path.ends_with("fish_silhouette.gdshader"):
			failures += 1
			print("FAIL 材质不是剪影 ShaderMaterial：", first.material_override)
		else:
			print("OK 材质 = fish_silhouette.gdshader")
		# 判据必须先剥注释：着色器注释里就写着「不写 ALPHA」，直接 contains 会假阴性。
		checks += 1
		var code := mat.shader.code if mat != null and mat.shader != null else ""
		var stripped := ""
		for line in code.split("\n"):
			var cut := line.find("//")
			stripped += (line.substr(0, cut) if cut >= 0 else line) + "\n"
		if stripped.contains("ALPHA") or not stripped.contains("depth_draw_opaque"):
			failures += 1
			print("FAIL 着色器不是不透明（写了 ALPHA 或缺 depth_draw_opaque）")
		else:
			print("OK 着色器不透明：剥注释后无 ALPHA + 有 depth_draw_opaque")

		# ---- 3. 逐实例参数 ----
		var phases := {}
		var rates := {}
		for f in root.fish:
			var node := f as MeshInstance3D
			phases[node.get_instance_shader_parameter("phase")] = true
			rates[node.get_instance_shader_parameter("rate")] = true
		checks += 1
		if phases.size() != count or rates.size() < 2:
			failures += 1
			print("FAIL 逐实例参数没散开：phase %d 种 / rate %d 种（%d 条）" % [phases.size(), rates.size(), count])
		else:
			print("OK 逐实例参数散开：phase %d 种 / rate %d 种" % [phases.size(), rates.size()])

		# ---- 4. 朝向：吻端 -Z 必须指向游动方向 ----
		var worst_dot := 1.0
		for i in root.fish.size():
			var node := root.fish[i] as Node3D
			var m: Vector4 = root.motions[i]
			var o: Vector3 = root.offsets[i]
			var a: float = 0.0 * m.z + m.x
			var axis_ratio := 0.72 + 0.20 * sin(m.x * 1.7)
			var v := Vector3(-sin(a) * m.y, 0.0, cos(a) * m.y * axis_ratio)
			var nose := -node.global_basis.z.normalized()
			# 轨道速度为零（半径 0）时没有方向，跳过。
			if v.length() < 0.0001:
				continue
			worst_dot = minf(worst_dot, nose.dot(v.normalized()))
		checks += 1
		if worst_dot < 0.999:
			failures += 1
			print("FAIL 朝向：吻端没指向游动方向（最差 dot=%.4f）" % worst_dot)
		else:
			print("OK 朝向：吻端 -Z 指向游动方向（最差 dot=%.4f）" % worst_dot)

		# ---- 5. 沉深：最高点必须在浪面下 3–5 m ----
		var top_y := center.y + half.y
		var shallow := INF
		var deep := 0.0
		for f in root.fish:
			var node := f as MeshInstance3D
			var highest := node.global_position.y + top_y * node.scale.y
			var depth := WATER_LEVEL - highest
			shallow = minf(shallow, depth)
			deep = maxf(deep, depth)
		checks += 1
		if shallow < FishVisual.SUBMERGE_MIN - 0.001 or deep > FishVisual.SUBMERGE_MAX + 0.001:
			failures += 1
			print("FAIL 沉深越界：%.3f–%.3f m（要求 %.1f–%.1f）" % [shallow, deep, FishVisual.SUBMERGE_MIN, FishVisual.SUBMERGE_MAX])
		else:
			print("OK 沉深：最高点在浪面下 %.3f–%.3f m" % [shallow, deep])

		# ---- 6. 间距：实测最小中心距 ≥ 两条鱼身长之和 ----
		var min_pair := INF
		for i in root.fish.size():
			for j in range(i + 1, root.fish.size()):
				var pa: Vector3 = (root.fish[i] as Node3D).global_position
				var pb: Vector3 = (root.fish[j] as Node3D).global_position
				min_pair = minf(min_pair, Vector2(pa.x - pb.x, pa.z - pb.z).length())
		var max_body := 0.0
		for f in root.fish:
			max_body = maxf(max_body, (f as Node3D).scale.y)
		# 判据按 _layout 的理论口径，不只是「不叠」：
		#   地盘中心距 ≥ min_gap = 体长 + 2×轨道 + 余量；两条鱼相向游时各让出一个轨道半径，
		#   所以实际最近 ≥ 体长 + 余量。只判「≥ 体长」会漏掉「两条鱼擦身而过」的挤。
		var layout2: Dictionary = root._layout(root._size_for(species, length_cm))
		var floor_gap: float = max_body + FishVisual.GAP_MARGIN
		checks += 1
		if min_pair < floor_gap - 0.001:
			failures += 1
			print("FAIL 间距：最近 %.3f m < 理论下限 %.3f m（体长 %.3f + 余量 %.2f）"
				% [min_pair, floor_gap, max_body, FishVisual.GAP_MARGIN])
		else:
			print("OK 间距：最近 %.3f m ≥ 理论下限 %.3f m（体长 %.3f + 余量 %.2f，min_gap %.2f）"
				% [min_pair, floor_gap, max_body, FishVisual.GAP_MARGIN, float(layout2["min_gap"])])

		# ---- 7. 没有 Tail 节点 / 没有 profile meta（摆尾交给着色器）----
		checks += 1
		var stray := 0
		for f in root.fish:
			var node := f as Node3D
			if node.get_node_or_null("Tail") != null or node.has_meta("profile"):
				stray += 1
		if stray > 0:
			failures += 1
			print("FAIL 还有 %d 条鱼留着 Tail 节点或 profile meta" % stray)
		else:
			print("OK 无 Tail 节点 / 无 profile meta（摆尾走着色器）")

		root.queue_free()

	# ---- 8. 沉深分布：用户要「高低不一样」，必须真的散开 ----
	# 单个种子下三条鱼可能碰巧都落在一小段里（上面就出现过），所以扫 60 个种子看分布。
	var lo := INF
	var hi := 0.0
	var span_sum := 0.0
	var flat := 0
	var trials := 60
	for seed_i in trials:
		var probe := FishVisual.new()
		get_root().add_child(probe)
		var r := RandomNumberGenerator.new()
		r.seed = 1000 + seed_i
		probe.build(r, 5, 0.0, "fish_bream", 30.0)
		var d_lo := INF
		var d_hi := 0.0
		for m in probe.motions:
			var d: float = m.w
			d_lo = minf(d_lo, d)
			d_hi = maxf(d_hi, d)
		lo = minf(lo, d_lo)
		hi = maxf(hi, d_hi)
		span_sum += d_hi - d_lo
		# 5 条鱼全挤在 1 m 以内算「没散开」。
		if d_hi - d_lo < 1.0:
			flat += 1
		probe.queue_free()
	checks += 1
	var mean_span := span_sum / float(trials)
	if lo < FishVisual.SUBMERGE_MIN - 0.001 or hi > FishVisual.SUBMERGE_MAX + 0.001 or mean_span < 1.2 or flat > 2:
		failures += 1
		print("FAIL 沉深分布：全范围 %.2f–%.2f m，平均跨度 %.2f m，%d/%d 个种子没散开"
			% [lo, hi, mean_span, flat, trials])
	else:
		print("OK 沉深分布：全范围 %.2f–%.2f m，5 条平均跨度 %.2f m，%d/%d 个种子没散开"
			% [lo, hi, mean_span, flat, trials])

	print("[school-verify] %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
