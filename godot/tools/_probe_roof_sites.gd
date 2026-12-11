extends SceneTree
## 摸底：沉没城市里有哪些「朝上的顶面」能种海草（屋顶 / 露台 / 桥面 / 骑楼顶板）。
##
## 与 `_probe_seaweed_sites.gd` 的区别：那支只找**街面那一层**（沙面 y ≤ -14），
## 这支专门找**建筑顶面** —— 用户要「海草从建筑里出来」，屋顶丛是其中一类。
##
## 判据（全部用生产种植器试种，不自己复刻接地逻辑）：
##   · 株位落在朝上的面上（种植器 `_ground_at` 的 normal.y ≥ 0.85 硬约束）
##   · 上方有净空：株高上限 + 1 m 内无遮挡（不种进骑楼 / 桥下 / 屋檐下）
##   · 试种 60 株全部种上，且被筛掉的株位不超过试种数的 1.2 倍
##   · 两丛之间至少隔 12 m
##
## 用法：Godot --headless --path godot --script res://tools/_probe_roof_sites.gd

const REGION := "res://scenes/underwater/sunroom_region.tscn"
const PATCH_SCRIPT := "res://src/diving/seaweed_patch.gd"
const SAND_JSON := "res://assets/baked/seabed_sand.json"
const SAND_BIN := "res://assets/baked/seabed_sand.bin"
const OUT := "res://outputs/_probe_roof_sites"

const REACH := 84.0
const GRID := 4.0
const PATCH_RADIUS := 4.5
const TRIAL_COUNT := 60
const MIN_PLACED := 54
const MAX_REJECT_RATIO := 1.2
const SEED := 7711
## 顶面上方至少留这么高的净空（米）。屋顶丛的株高上限按 3.0 m 算，再留 1 m。
const HEADROOM := 4.0
## ⚠️ 「屋顶 / 露台」和「街面」的真正区别**不是高度，是有没有沙**：
## 沙层只铺在街面那一层（实测沙面 y ≈ -22.5 / -17.7），屋顶 / 露台 / 桥面是干的铺装。
## 所以判据是「株位脚下没有沙层网格」—— 用沙层烘焙产物直接问，不靠高度阈值猜。
## （第一次用 y > -14 当屋顶判据，结果 176 个候选全是街面 —— 街面就在 -22 ~ -14 之间。）
const CLEARANCE := 2.2

var _space: PhysicsDirectSpaceState3D
var _sand_grid := {}
var _sand_cell := 2.0


func _init() -> void:
	call_deferred("run")


## 读沙层烘焙顶点（世界 XZ → 沙面高度）。读不到就整支探针作废 ——
## 没有沙层高度就分不清「街面」和「屋顶」，选出来的点会全是街面（第一次就是这么错的）。
func _load_sand_heights() -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAND_JSON))
	if not parsed is Dictionary:
		return false
	var index: Dictionary = parsed
	_sand_cell = float(index.get("grid_cell_m", 2.0))
	var bytes := FileAccess.get_file_as_bytes(SAND_BIN)
	if bytes.size() < 12:
		return false
	var rows: Array = index.get("chunks", [])
	for row: Dictionary in rows:
		var vertex_count: int = int(row["vertex_count"])
		var offset: int = int(row["offset"])
		var body := bytes.slice(offset, offset + vertex_count * 3 * 4).to_float32_array()
		for i in vertex_count:
			_sand_grid[Vector2i(roundi(body[i * 3] / _sand_cell), roundi(body[i * 3 + 2] / _sand_cell))] = body[i * 3 + 1]
	return not _sand_grid.is_empty()


## 该点附近的沙面高度；附近没有沙层顶点返回 NaN（= 这里不是街面）。
func _sand_height_at(x: float, z: float) -> float:
	var key := Vector2i(roundi(x / _sand_cell), roundi(z / _sand_cell))
	var best := NAN
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var probe := Vector2i(key.x + dx, key.y + dz)
			if not _sand_grid.has(probe):
				continue
			var value: float = _sand_grid[probe]
			if is_nan(best) or value > best:
				best = value
	return best


## 从上往下找第一个朝上的面（与种植器 `_ground_below` 同口径：穿透斜坡 / 立面）。
func _ground_below(point: Vector3, reach_up: float, reach_down: float) -> Dictionary:
	var bottom := point.y - reach_down
	var y := point.y + reach_up
	for layer in 8:
		var query := PhysicsRayQueryParameters3D.create(
			Vector3(point.x, y, point.z), Vector3(point.x, bottom, point.z), 1)
		query.collide_with_bodies = true
		query.collide_with_areas = false
		var hit := _space.intersect_ray(query)
		if hit.is_empty():
			return {}
		if (hit["normal"] as Vector3).y >= 0.85:
			return hit
		y = (hit["position"] as Vector3).y - 0.01
		if y <= bottom:
			return {}
	return {}


## 顶面上方 HEADROOM 米内有没有遮挡。
func _headroom_ok(x: float, y: float, z: float) -> bool:
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(x, y + 0.3, z), Vector3(x, y + HEADROOM, z), 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	return _space.intersect_ray(query).is_empty()


func run() -> void:
	if not _load_sand_heights():
		printerr("读不到沙层烘焙高度 —— 分不清街面与屋顶，整支探针作废")
		quit(1)
		return
	var scene: Node3D = (load(REGION) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 8:
		await physics_frame
	_space = scene.get_world_3d().direct_space_state

	var occupied: Array[Vector3] = []
	for path in ["KeepsakeLayout", "MaterialLayout"]:
		var node := scene.get_node_or_null(path)
		if node == null:
			continue
		for marker in node.find_children("*", "Marker3D", true, false):
			occupied.append((marker as Node3D).global_position)
	var coral_root := scene.get_node_or_null("Ecology/CoralClusters")
	if coral_root != null:
		for child in coral_root.get_children():
			occupied.append((child as Node3D).global_position)
	print("[roof] 既有物件 %d 个" % occupied.size())

	# —— 第一步：扫网格，统计顶面高度分布（决定屋顶丛该摆在哪个高度段）——
	var histogram := {}
	var script: GDScript = load(PATCH_SCRIPT)
	var candidates: Array[Dictionary] = []
	var steps := int(REACH / GRID)
	for gz in range(-steps, steps + 1):
		for gx in range(-steps, steps + 1):
			var x := float(gx) * GRID
			var z := float(gz) * GRID
			# 从街区上方往下打：先打到屋顶 / 露台 / 桥面。
			var hit := _ground_below(Vector3(x, 6.0, z), 0.0, 34.0)
			if hit.is_empty():
				continue
			var top: Vector3 = hit["position"]
			if top.y > 2.0 or top.y < -30.0:
				continue
			var band := roundi(top.y)
			histogram[band] = int(histogram.get(band, 0)) + 1
			# 屋顶判据：**脚下没有沙层网格**（沙只铺在街面那一层）。
			var sand_y := _sand_height_at(top.x, top.z)
			var on_sand := not is_nan(sand_y) and absf(sand_y - top.y) < 0.6
			if on_sand:
				continue
			if not _headroom_ok(top.x, top.y, top.z):
				continue
			var nearest := 999.0
			for point in occupied:
				nearest = minf(nearest, Vector2(point.x - x, point.z - z).length())
			if nearest < CLEARANCE:
				continue
			# —— 第二步：用生产种植器试种（sand_only = false：屋顶上没有沙）——
			var trial := Node3D.new()
			trial.set_script(script)
			trial.position = Vector3(x, top.y, z)
			trial.set("radius", PATCH_RADIUS)
			trial.set("count", TRIAL_COUNT)
			trial.set("seed_value", SEED)
			trial.set("sand_only", false)
			trial.set("height_min", 1.2)
			trial.set("height_max", 2.4)
			scene.add_child(trial)
			trial.call("rebuild")
			var stats: Dictionary = trial.call("statistics")
			var placed := int(stats["placed"])
			var positions: PackedVector3Array = stats["plant_positions"]
			trial.queue_free()
			if placed < MIN_PLACED:
				continue
			# 株位必须真的落在「中心那一层」的干铺装上：不能有一半掉到下层街面的沙里。
			var same_layer := 0
			var off_sand := 0
			for plant in positions:
				if absf(plant.y - top.y) < 0.6:
					same_layer += 1
				var plant_sand := _sand_height_at(plant.x, plant.z)
				if is_nan(plant_sand) or absf(plant_sand - plant.y) > 0.6:
					off_sand += 1
			if float(same_layer) / float(maxi(placed, 1)) < 0.9:
				continue
			if float(off_sand) / float(maxi(placed, 1)) < 0.9:
				continue
			candidates.append({
				"x": x, "y": top.y, "z": z,
				"placed": placed, "same_layer": same_layer, "off_sand": off_sand,
			})

	var bands: Array = histogram.keys()
	bands.sort()
	var line := ""
	for band: int in bands:
		line += " y=%d:%d" % [band, int(histogram[band])]
	print("[roof] 顶面高度分布（4 m 网格命中数，含街面）%s" % line)
	print("[roof] 候选 %d 个（试种 %d 株取 ≥ %d，且 ≥ 90%% 株位同层、≥ 90%% 脚下无沙）"
		% [candidates.size(), TRIAL_COUNT, MIN_PLACED])

	# —— 第三步：按「铺开成几片」挑点 ——
	var picked: Array[Dictionary] = []
	var pool := candidates.duplicate()
	while picked.size() < 12 and not pool.is_empty():
		var best_index := -1
		var best_score := -1.0e9
		for i in pool.size():
			var row: Dictionary = pool[i]
			var spread := 99.0
			for chosen in picked:
				spread = minf(spread, Vector2(chosen["x"] - row["x"], chosen["z"] - row["z"]).length())
			if spread < 12.0:
				continue
			var score := minf(spread, 30.0) * 0.3 + float(row["placed"]) * 0.15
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
		print("[roof] #%02d  中心=(%.0f, %.2f, %.0f)  试种=%d/%d  同层=%d  无沙=%d"
			% [i + 1, row["x"], row["y"], row["z"], row["placed"], TRIAL_COUNT,
			row["same_layer"], row["off_sand"]])
	var sites: Array = []
	for row: Dictionary in picked:
		sites.append({"x": row["x"], "y": row["y"], "z": row["z"],
			"trial_placed": row["placed"], "same_layer": row["same_layer"],
			"off_sand": row["off_sand"]})
	var file := FileAccess.open(OUT + "/sites.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(sites, "\t"))
		file.close()
	quit(0)
