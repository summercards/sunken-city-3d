extends SceneTree
## 复核「钓点间距拉开后」的两处量化隐患（2026-12-11 遗留未复核项）。
##
## 背景：`99b696b2` 把群内间距从写死米数改成**按体长反推**，群半径不再固定。
## `_school_point()` 里「两个钓点中心距 ≥ 9.0 m」这条约束是 r6 之前定的，
## 间距拉开之后两者是否还匹配，没复核过。
##
## 这里验两件事，全部走**引擎自己的代码**（不拿外部脚本复算当结论）：
##   A. 群视觉半径（群半径 + 巡游半径 + 半体长）vs 9.0 m 中心距 —— 确定性算式；
##   B. `Geometry.school_offsets()` 的互斥迭代在 3–6 条下是否真的收敛到 min_gap
##      —— 依赖随机序列，**必须用 GDScript 自己的 RandomNumberGenerator**。
##
## ⚠️ 互斥只作用于**静态地盘偏移**；每条鱼还绕自己的偏移做半径 r0 ∈ [orbit×0.55, orbit]
## 的巡游。min_gap 已经把 2×orbit 算进去了，所以偏移达标时任意时刻鱼身仍不相交 ——
## 这个推论成立的前提是互斥迭代真的收敛，下面 B 就是验这个前提。
##
## 用法：Godot --headless --path godot --script res://tools/_probe_school_spacing.gd


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var Geometry = load("res://src/ambient/animal_mesh.gd")
	var Visual = load("res://src/pickups/fish_school_visual.gd")
	var Catalog = load("res://src/fishing/fish_catalog.gd")
	var SPACING := 9.0

	# ---------------------------------------------------------------- A
	# 逐鱼种算视觉半径。`shadow_scale` 在 high=2.30 处封顶，体长 ≥ ~107 cm 的鱼
	# 全部共用同一套布局 —— 所以「多少种会重叠」这个数字要看清是不是被封顶抹平的。
	# ⚠️ `load()` 回来的是 Variant，`var probe := Visual.new()` 推断不出类型（Parse Error）。
	# 后面所有从它取的值都显式标类型。
	var probe = Visual.new()
	var rows: Array = Catalog.all()
	var worst := 0.0
	var worst_item := ""
	var overlapped := 0
	var capped := 0
	for row in rows:
		var item := str(row.item)
		var lmax := float(row.length_cm[1])
		var gs: float = Geometry.shadow_scale(lmax, Visual.SIZE_SCALE)
		if is_equal_approx(gs, 2.30):
			capped += 1
		var lay: Dictionary = probe._layout(gs)
		var spread: float = lay["spread"]
		var orbit: float = lay["orbit"]
		var body: float = gs * Visual.FISH_JITTER_MAX * Visual.MODEL_LENGTH_REF
		var extent := spread + orbit + body * 0.5
		if extent > worst:
			worst = extent
			worst_item = "%s(%.0fcm)" % [item, lmax]
		if extent * 2.0 - SPACING > 0.0:
			overlapped += 1
	print("[spacing] A 鱼种 %d 个，其中体长被 shadow_scale 封顶(2.30) 的 %d 个" % [rows.size(), capped])
	print("[spacing] A 最大视觉半径 %.2f m = %s" % [worst, worst_item])
	print("[spacing] A 两钓点按 %.1f m 中心距相邻时视觉重叠的鱼种：%d / %d（最大重叠 %.2f m）"
		% [SPACING, overlapped, rows.size(), worst * 2.0 - SPACING])
	probe.free()

	# ---------------------------------------------------------------- B
	# 互斥迭代收敛性。用最大那套布局（封顶体型）扫 3–6 条 × 400 个种子。
	# 判据同 `_probe_school_capacity.gd`：残余间距 < min_gap 就是穿插。
	var gs_max := 2.30
	var lay2: Dictionary = Visual.new()._layout(gs_max)
	var spread2: float = lay2["spread"]
	var gap2: float = lay2["min_gap"]
	for count in [3, 4, 5, 6]:
		var rng := RandomNumberGenerator.new()
		var trials := 400
		var bad_pairs := 0
		var worst_shortfall := 0.0
		var worst_rim := 0.0
		for t in trials:
			rng.seed = 100000 + t
			var pts: Array = Geometry.school_offsets(count, spread2, 0.78, gap2, rng)
			for i in pts.size():
				var pi: Vector3 = pts[i]
				worst_rim = maxf(worst_rim, Vector2(pi.x, pi.z).length())
				for j in range(i + 1, pts.size()):
					var pj: Vector3 = pts[j]
					var d := Vector2(pi.x - pj.x, pi.z - pj.z).length()
					if d < gap2 - 0.0001:
						bad_pairs += 1
						worst_shortfall = maxf(worst_shortfall, gap2 - d)
		print("[spacing] B %d 条 × %d 种子：残余穿插对 %d，最差欠距 %.3f m，实测最大外沿 %.2f m（声明群半径 %.2f）"
			% [count, trials, bad_pairs, worst_shortfall, worst_rim, spread2])

	# ---------------------------------------------------------------- C
	# A 只是「算式上限」。9.0 m 是 `_school_point()` 拒绝采样的**下限**，不是实际分布 ——
	# 真实生成的钓点中心距可能远大于它，不实测不能判 A 是不是真问题。
	# 这里直接读主场景真跑出来的 schools：相邻中心距 vs 两群外沿之和。
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var props = main.props
	var schools: Array = props.schools
	var min_centre := INF
	var worst_overlap := -INF
	var worst_pair := ""
	var overlapping_pairs := 0
	var total_pairs := 0
	for i in schools.size():
		var si: Dictionary = schools[i]
		var bi: Vector3 = si.base
		var ri: Node3D = si.root
		var li: Dictionary = ri._layout(ri._size_for(str(si.get("species", "")), float(si.get("length_cm", 0.0))))
		# 外沿口径与 `_probe_school_depth.gd` 一致：群半径 × 偏移抖动上限 + 巡游半径。
		var outer_i: float = float(li["spread"]) * 1.16 + float(li["orbit"])
		for j in range(i + 1, schools.size()):
			var sj: Dictionary = schools[j]
			var bj: Vector3 = sj.base
			var rj: Node3D = sj.root
			var lj: Dictionary = rj._layout(rj._size_for(str(sj.get("species", "")), float(sj.get("length_cm", 0.0))))
			var outer_j: float = float(lj["spread"]) * 1.16 + float(lj["orbit"])
			var d := Vector2(bi.x - bj.x, bi.z - bj.z).length()
			total_pairs += 1
			min_centre = minf(min_centre, d)
			var ov := outer_i + outer_j - d
			if ov > 0.0:
				overlapping_pairs += 1
			if ov > worst_overlap:
				worst_overlap = ov
				worst_pair = "%s(%.0fcm) / %s(%.0fcm) 中心距 %.2f m" % [
					str(si.get("species", "?")), float(si.get("length_cm", 0.0)),
					str(sj.get("species", "?")), float(sj.get("length_cm", 0.0)), d]
	print("[spacing] C 实测钓点 %d 个，最近一对中心距 %.2f m（拒绝采样下限 %.1f m）" % [schools.size(), min_centre, SPACING])
	print("[spacing] C 外沿相交的对数 %d / %d，最严重重叠 %.2f m —— %s"
		% [overlapping_pairs, total_pairs, worst_overlap, worst_pair])
	main.queue_free()
	await process_frame
	await process_frame

	# ---------------------------------------------------------------- D
	# C 只验了一次采样。钓点按 `cycle`（日次）重新撒点，主场景默认只跑当天那一次；
	# 换日之后最近一对会不会逼近 9.0 m 下限、进而外沿相交 —— 必须扫多个 cycle。
	# 直接问 `ocean_population` 要点（不建节点），再各自算外沿。
	var Ocean = load("res://src/pickups/ocean_population.gd")
	var pop = Ocean.new()
	# ⚠️ 外沿**按封顶体长那档**给（任何鱼种都不会超过它），所以这是保守上界。
	# ⚠️ `wood_count = 0`：`_make_base_cell` 里鱼与木共用 9.0 m 排斥位，
	# 木为 0 时鱼位只被鱼挤 → 比实际更密，同样是保守方向。
	var cap_visual = Visual.new()
	var lay3: Dictionary = cap_visual._layout(2.30)
	var cap_outer: float = float(lay3["spread"]) * 1.16 + float(lay3["orbit"])
	cap_visual.free()
	var schools_total := 0
	var overlap_total := 0
	var worst_ov := -INF
	var worst_info := ""
	var min_d := INF
	# cycle 从 1 扫到 40：`_make_cell` 的种子是 `slot + ":" + str(cycle)` 的 hash。
	for cyc in range(1, 41):
		pop.cycle = cyc
		pop.invalidate()
		# 船在原点格：RADIUS=1 → 周围 9 格，和主场景同一视野。
		var want: Dictionary = pop.desired(Vector2.ZERO, 0, 7, Callable())
		var pts: Array = []
		for slot in want:
			var target: Dictionary = want[slot]
			if not target.fish:
				continue
			pts.append([target.point, cap_outer, slot])
		schools_total += pts.size()
		for i in pts.size():
			for j in range(i + 1, pts.size()):
				var d: float = (pts[i][0] as Vector2).distance_to(pts[j][0])
				min_d = minf(min_d, d)
				var ov: float = float(pts[i][1]) + float(pts[j][1]) - d
				if ov > 0.0:
					overlap_total += 1
				if ov > worst_ov:
					worst_ov = ov
					worst_info = "cycle=%d %s / %s 中心距 %.2f m" % [cyc, str(pts[i][2]), str(pts[j][2]), d]
	print("[spacing] D 扫 cycle 1–40：共 %d 个钓点，最近一对中心距 %.2f m（封顶外沿 %.2f m）"
		% [schools_total, min_d, cap_outer])
	print("[spacing] D 按封顶外沿算，外沿相交 %d 对；最接近相交的一对余量 %+.2f m —— %s"
		% [overlap_total, -worst_ov, worst_info])

	# ---------------------------------------------------------------- E
	# D 是「每群都按最大鱼算」的最坏上界。真实鱼种由 `_fishing_catch_for` 走
	# `rng.randomize()` 现 roll，绝大多数是中小型 —— 外沿远小于封顶值。
	# 这里让**真场景**换日重撒 40 次，读每群真实预锁的 species / length_cm 再算。
	# ⚠️ 必须经 `sync_population` 换 cycle：它负责清掉上一日的节点，光改 ocean.cycle 不够。
	var main2 = load("res://scenes/main.tscn").instantiate()
	root.add_child(main2)
	await process_frame
	await process_frame
	var props2 = main2.props
	var e_schools := 0
	var e_overlap := 0
	var e_pairs := 0
	var e_worst := -INF
	var e_worst_info := ""
	var e_min := INF
	for cyc in range(1, 41):
		props2.sync_population({"day": cyc, "hour": 12.0}, main2.boat.position)
		await process_frame
		var list: Array = props2.schools
		var outers: Array = []
		for s in list:
			var sd: Dictionary = s
			var r: Node3D = sd.root
			var lay: Dictionary = r._layout(r._size_for(str(sd.get("species", "")), float(sd.get("length_cm", 0.0))))
			outers.append([float(lay["spread"]) * 1.16 + float(lay["orbit"]), sd])
		e_schools += outers.size()
		for i in outers.size():
			for j in range(i + 1, outers.size()):
				var bi: Vector3 = (outers[i][1] as Dictionary).base
				var bj: Vector3 = (outers[j][1] as Dictionary).base
				var d2 := Vector2(bi.x - bj.x, bi.z - bj.z).length()
				e_pairs += 1
				e_min = minf(e_min, d2)
				var ov2: float = float(outers[i][0]) + float(outers[j][0]) - d2
				if ov2 > 0.0:
					e_overlap += 1
				if ov2 > e_worst:
					e_worst = ov2
					var si2: Dictionary = outers[i][1]
					var sj2: Dictionary = outers[j][1]
					e_worst_info = "day=%d %s(%.0fcm) / %s(%.0fcm) 中心距 %.2f m" % [
						cyc, str(si2.get("species", "?")), float(si2.get("length_cm", 0.0)),
						str(sj2.get("species", "?")), float(sj2.get("length_cm", 0.0)), d2]
	print("[spacing] E 真场景 40 日：共 %d 个钓点（按真实预锁鱼种算外沿），最近一对中心距 %.2f m"
		% [e_schools, e_min])
	print("[spacing] E 外沿相交 %d / %d 对；最接近相交的一对余量 %+.2f m —— %s"
		% [e_overlap, e_pairs, -e_worst, e_worst_info])
	main2.queue_free()
	await process_frame
	await process_frame

	quit()
