extends SceneTree
## 巨藻丛**选点探针**：量家园海底区域内哪些位置头顶净空够 20–32 m 的株立着。
##
## ⚠️ 为什么必须先量：20–32 m 的巨藻在沉没城市里是「比楼还高」的东西，
## 街面上方随便一个骑楼 / 桥面 / 阳台底板 / 屋顶都会让它穿进去，
## 实拍读成「草从天花板里长出来」。用户口径是「至少 20 米起步，不然感受不出来」，
## 所以不能为了迁就净空把株高降回去 —— 只能挑净空够的地方种。
##
## 输出：每个候选点的净空高度、同层株位占比，供 `seaweed_layout.tscn` 摆节点用。
##
## ⚠️ **留档，不删**（不进 run_verification.py）。实测结论已写进
## `docs/development/2026-12-11_kelp_and_moss.md`，而这份数字（2511 个采样点 /
## 462 个净空合格 / 232 个水平也合格）被账本 `code_paths`、场景 tscn 注释、
## `_probe_kinds.gd` 与 `_probe_kelp_trial.gd` 当证据引用 —— 删掉文件会让
## `check_feature_contracts.py` 报 `missing implementation`，源码注释也会变成死引用。
## 重新摆丛位时直接重跑它。

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const Weed := preload("res://src/diving/seaweed_patch.gd")

## 扫描范围（世界坐标）。家园海底实测街面 y ≈ -22.5，城市 220×220 m。
const X_MIN := -100.0
const X_MAX := 100.0
const Z_MIN := -100.0
const Z_MAX := 100.0
const STEP := 4.0
## 从哪个高度往下找地面（街面附近）。
const PROBE_FROM_Y := -18.0
const PROBE_DOWN := 12.0
## 要求的净空（米）。株高上限 32 m，留 2 m 余量。
const NEED_HEADROOM := 34.0
## 株高上限对应的面片半宽（米）：32 m × width_ratio 0.26 / 2 ≈ 4.2 m。
const NEED_SIDE := 4.5


func _init() -> void:
	call_deferred("run")


func _wait_frames(count: int) -> void:
	for i in count:
		await process_frame
	for i in 6:
		await physics_frame


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	return space.intersect_ray(query)


func _reach(space: PhysicsDirectSpaceState3D, from: Vector3, direction: Vector3, length: float) -> float:
	var hit := _ray(space, from, from + direction * length)
	if hit.is_empty():
		return length
	return from.distance_to(hit["position"])


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	await _wait_frames(8)
	var space := scene.get_world_3d().direct_space_state

	var rows: Array[Dictionary] = []
	var total_ground := 0
	var x := X_MIN
	while x <= X_MAX:
		var z := Z_MIN
		while z <= Z_MAX:
			# 只看**街面那一层**：从 PROBE_FROM_Y 往下打，第一个朝上的面。
			var ground := _ray(space, Vector3(x, PROBE_FROM_Y, z), Vector3(x, PROBE_FROM_Y - PROBE_DOWN, z))
			if not ground.is_empty() and (ground["normal"] as Vector3).y >= 0.85:
				total_ground += 1
				var p: Vector3 = ground["position"]
				var up := _reach(space, p + Vector3(0.0, 0.2, 0.0), Vector3.UP, 60.0)
				if up >= NEED_HEADROOM:
					# 四周水平净空：四个正交方向各打 NEED_SIDE。
					var side_min := NEED_SIDE
					for d: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
						side_min = minf(side_min, _reach(space, p + Vector3(0.0, 1.5, 0.0), d, NEED_SIDE))
					rows.append({"x": x, "y": p.y, "z": z, "up": up, "side": side_min})
			z += STEP
		x += STEP

	print("[sites] 街面采样点 %d 个，其中头顶净空 ≥ %.0f m 的 %d 个（%.1f%%）"
		% [total_ground, NEED_HEADROOM, rows.size(), 100.0 * float(rows.size()) / maxf(1.0, float(total_ground))])

	# 按「四周净空也够」筛，再按净空高度降序排。
	var good: Array[Dictionary] = []
	for row: Dictionary in rows:
		if float(row["side"]) >= NEED_SIDE:
			good.append(row)
	good.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["up"]) > float(b["up"]))
	print("[sites] 四周水平净空也 ≥ %.1f m 的 %d 个" % [NEED_SIDE, good.size()])

	# 与现有海草丛的距离：巨藻丛不能压在现有 25 丛上（长海带 1.4–3.6 m，
	# 巨藻 20–32 m，叠在一起读成「草丛里莫名冒出几根柱子」）。
	var layout := scene.get_node_or_null("SeaweedLayout")
	var existing: Array[Vector3] = []
	if layout != null:
		for child in layout.get_children():
			if child is Node3D:
				existing.append((child as Node3D).global_position)
	print("[sites] 现有海草丛 %d 个" % existing.size())

	# 按 16 m 网格聚类：同一格里的合格点算一个「候选丛位」。
	# ⚠️ 丛位必须取**格内某个实测合格点**，不能取格内合格点的重心 ——
	# 重心可能落在不合格的位置上（头顶有骑楼 / 四周有墙），那是聚类算出来的点，
	# 不是射线验过的点。
	var clusters := {}
	for row: Dictionary in good:
		var key := Vector2i(floori(float(row["x"]) / 16.0), floori(float(row["z"]) / 16.0))
		if not clusters.has(key):
			clusters[key] = {"count": 0, "x": 0.0, "y": 0.0, "z": 0.0, "near": INF, "rows": []}
		var c: Dictionary = clusters[key]
		c["count"] = int(c["count"]) + 1
		c["x"] = float(c["x"]) + float(row["x"])
		c["y"] = float(c["y"]) + float(row["y"])
		c["z"] = float(c["z"]) + float(row["z"])
		(c["rows"] as Array).append(row)
		var p := Vector3(float(row["x"]), float(row["y"]), float(row["z"]))
		for e in existing:
			c["near"] = minf(float(c["near"]), Vector2(p.x - e.x, p.z - e.z).length())

	var cluster_keys: Array = clusters.keys()
	cluster_keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return int(clusters[a]["count"]) > int(clusters[b]["count"]))
	print("[sites] 候选丛位（16 m 网格聚类；丛位 = 格内离重心最近的**实测合格点**）：")
	for key: Vector2i in cluster_keys:
		var c: Dictionary = clusters[key]
		var n := float(c["count"])
		var centroid := Vector3(float(c["x"]) / n, float(c["y"]) / n, float(c["z"]) / n)
		var best: Dictionary = (c["rows"] as Array)[0]
		var best_d := INF
		for row: Dictionary in (c["rows"] as Array):
			var d := Vector3(float(row["x"]), float(row["y"]), float(row["z"])).distance_to(centroid)
			if d < best_d:
				best_d = d
				best = row
		print("[sites]   丛位 (%6.1f, %7.2f, %6.1f)  格内合格点 %2d 个  离最近现有丛 %5.1f m"
			% [float(best["x"]), float(best["y"]), float(best["z"]), int(c["count"]), float(c["near"])])

	# 净空分布直方图（帮助判断「20 m 起步」在多少地方可行）。
	var buckets := {}
	for row: Dictionary in rows:
		var key := int(floor(float(row["up"]) / 10.0)) * 10
		buckets[key] = int(buckets.get(key, 0)) + 1
	var keys: Array = buckets.keys()
	keys.sort()
	for key: int in keys:
		print("[sites] 头顶净空 %3d–%3d m：%d 个" % [key, key + 10, int(buckets[key])])

	quit(0)
