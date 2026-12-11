extends SceneTree
## 给家园海底的**墙面海草丛**选种植中心。
##
## 与 `_probe_seaweed_sites.gd`（街面沙地丛）/ `_probe_roof_sites.gd`（屋顶丛）同构：
## **直接用生产种植器试种**，不自己复刻「哪面墙能长草」的判据。
## `tools/_probe_wall_sites.gd` 已经把三道净空判据的通过率量出来了（29051 次命中里
## 只有 5078 次过得了），但「选哪个中心点」必须问真实种植器 —— 它才知道
## 8 个方向 × 圆盘 × 高度档的组合在具体位置上能种出多少株。
##
## 判据：
##   · 试种 TRIAL_COUNT 株，至少种上 MIN_PLACED 株
##   · 株位离墙根的高度落在 [wall_min_height, wall_max_height] 内（种植器自己筛）
##   · 两丛之间至少隔 MIN_SPREAD 米，铺开成几片而不是连成一条绿墙
##   · |x|、|z| ≤ 84 —— 围挡把玩家挡在 85–96 m，城外种了也看不到
##   · 离既有物件（珊瑚 / 收藏品 / 材料 / 已有海草丛）≥ CLEARANCE
##
## 用法：Godot --headless --path godot --script res://tools/_probe_wall_patch_sites.gd

const REGION := "res://scenes/underwater/sunroom_region.tscn"
const PATCH_SCRIPT := "res://src/diving/seaweed_patch.gd"
const OUT := "res://outputs/_probe_wall_patch_sites"

const REACH := 84.0
const GRID := 6.0
const PATCH_RADIUS := 5.0
const TRIAL_COUNT := 40
const MIN_PLACED := 30
const MIN_SPREAD := 18.0
const CLEARANCE := 2.2
const SEED := 9107
## 墙根高度窗口（米）。与正式布置一致：贴地太近会和街面的丛叠成一坨。
const WALL_MIN := 0.6
const WALL_MAX := 9.0

var _space: PhysicsDirectSpaceState3D


func _init() -> void:
	call_deferred("run")


func _ground_at(point: Vector3, reach_up: float, reach_down: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		point + Vector3(0.0, reach_up, 0.0), point - Vector3(0.0, reach_down, 0.0), 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hit := _space.intersect_ray(query)
	if hit.is_empty():
		return {}
	if (hit["normal"] as Vector3).y < 0.85:
		return {}
	return hit


func run() -> void:
	var scene: Node3D = (load(REGION) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 8:
		await physics_frame
	_space = scene.get_world_3d().direct_space_state

	# 既有物件：珊瑚 / 收藏品 / 材料 / 已有海草丛 / 屋顶丛。
	var occupied: Array[Vector3] = []
	var coral_root := scene.get_node_or_null("Ecology/CoralClusters")
	if coral_root != null:
		for child in coral_root.get_children():
			occupied.append((child as Node3D).global_position)
	for path in ["KeepsakeLayout", "MaterialLayout"]:
		var node := scene.get_node_or_null(path)
		if node == null:
			continue
		for marker in node.find_children("*", "Marker3D", true, false):
			occupied.append((marker as Node3D).global_position)
	var layout := scene.get_node_or_null("SeaweedLayout")
	if layout != null:
		for patch in layout.get_children():
			occupied.append((patch as Node3D).global_position)
	print("[wsite] 既有物件 %d 个" % occupied.size())

	var script: GDScript = load(PATCH_SCRIPT)
	var candidates: Array[Dictionary] = []
	var steps := int(REACH / GRID)
	for gz in range(-steps, steps + 1):
		for gx in range(-steps, steps + 1):
			var x := float(gx) * GRID
			var z := float(gz) * GRID
			var nearest := 999.0
			for point in occupied:
				nearest = minf(nearest, Vector2(point.x - x, point.z - z).length())
			if nearest < CLEARANCE:
				continue
			# 中心点放在「该处街面高度 + 墙高窗口的中点」：
			# 墙面丛的株位高度是相对**中心点下方地面**算的，中心点摆太高会把窗口顶出墙顶。
			var ground := _ground_at(Vector3(x, -20.0, z), 30.0, 30.0)
			if ground.is_empty():
				continue
			var root_y: float = (ground["position"] as Vector3).y
			var trial := Node3D.new()
			trial.set_script(script)
			trial.position = Vector3(x, root_y, z)
			trial.set("radius", PATCH_RADIUS)
			trial.set("count", TRIAL_COUNT)
			trial.set("seed_value", SEED)
			trial.set("sand_only", false)
			trial.set("wall_attach", true)
			trial.set("wall_min_height", WALL_MIN)
			trial.set("wall_max_height", WALL_MAX)
			trial.set("height_min", 0.8)
			trial.set("height_max", 1.6)
			scene.add_child(trial)
			trial.call("rebuild")
			var stats: Dictionary = trial.call("statistics")
			var placed := int(stats["placed"])
			var positions: PackedVector3Array = stats["plant_positions"]
			var normals: PackedVector3Array = stats["plant_normals"]
			var rejected := int(stats["rejected_wall"])
			trial.queue_free()
			if placed < MIN_PLACED:
				continue
			# 株位的外法线必须真的「朝外」：水平分量足够大（不是打在天花板 / 屋檐底）。
			# 这是探针自己的复核 —— 种植器已经按倾角筛过，但这里量的是实际分布。
			var upright := 0
			var min_above := INF
			var max_above := -INF
			for i in positions.size():
				var n: Vector3 = normals[i]
				if Vector2(n.x, n.z).length() > 0.5:
					upright += 1
				var above := positions[i].y - root_y
				min_above = minf(min_above, above)
				max_above = maxf(max_above, above)
			if upright < int(placed * 0.9):
				continue
			candidates.append({
				"x": x, "y": root_y, "z": z,
				"placed": placed, "rejected": rejected, "upright": upright,
				"min_above": min_above, "max_above": max_above,
			})
	print("[wsite] 候选 %d 个（%.0f m 网格，试种 %d 株取 ≥ %d）"
		% [candidates.size(), GRID, TRIAL_COUNT, MIN_PLACED])

	# 构图打分：铺开成几片（间隔越大越好），试种种上的越多越好。
	var picked: Array[Dictionary] = []
	var pool := candidates.duplicate()
	while picked.size() < 10 and not pool.is_empty():
		var best_index := -1
		var best_score := -1.0e9
		for i in pool.size():
			var row: Dictionary = pool[i]
			var spread := 99.0
			for chosen in picked:
				spread = minf(spread, Vector2(chosen["x"] - row["x"], chosen["z"] - row["z"]).length())
			if spread < MIN_SPREAD:
				continue
			var score := minf(spread, 40.0) * 0.3 + float(row["placed"]) * 0.5
			if score > best_score:
				best_score = score
				best_index = i
		if best_index < 0:
			break
		picked.append(pool[best_index])
		pool.remove_at(best_index)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for i in picked.size():
		var row: Dictionary = picked[i]
		print("[wsite] #%02d  中心=(%.0f, %.2f, %.0f)  试种=%d/%d  筛掉=%d  朝外=%d  离墙根 %.1f~%.1f m"
			% [i + 1, row["x"], row["y"], row["z"], row["placed"], TRIAL_COUNT,
			row["rejected"], row["upright"], row["min_above"], row["max_above"]])
	var sites: Array = []
	for row: Dictionary in picked:
		sites.append({"x": row["x"], "y": row["y"], "z": row["z"],
			"trial_placed": row["placed"], "rejected": row["rejected"],
			"upright": row["upright"]})
	var file := FileAccess.open(OUT + "/sites.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(sites, "\t"))
		file.close()
	quit(0)
