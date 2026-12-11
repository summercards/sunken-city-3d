extends SceneTree
## 给家园海底海草选种植中心。
##
## ⚠️ 本探针**直接用生产种植器**（src/diving/seaweed_patch.gd）逐点试种，
## 不自己复刻「哪里有沙」的判据。上一版就是自己量遮罩面积（按 1.2 m 深度）选点，
## 结果选出的 SouthEastCorner 84 株里有 80 株站在 `city_structure` 的阳台 / 骑楼顶板上
## （比街面高 1.8–2.5 m），沙在下层街面 —— 草和沙根本不在同一层。
## 探针的模型和实际渲染不一致，就会选出这种点；试种读 `statistics()` 没有这种偏差。
##
## 判据：
##   · 试种 TRIAL_COUNT 株，至少种上 MIN_PLACED 株（种植器自己筛掉沙外 / 沙被埋 / 不同层的点）
##   · 实际株位里最近的一株离珊瑚 2.0–4.5 m 最好（草铺到珊瑚脚下，读成同一片礁区）
##   · 两丛之间至少隔 16 m
##   · 只种街面那一层（沙面 y ≤ -14），上方 5 m 无遮挡（不种进骑楼 / 桥下）
##   · |x|、|z| ≤ 84 —— 围挡把玩家挡在 85–96 m，城外种了也看不到
##
## 用法：Godot --headless --path godot --script res://tools/_probe_seaweed_sites.gd

const REGION := "res://scenes/underwater/sunroom_region.tscn"
const SAND_JSON := "res://assets/baked/seabed_sand.json"
const SAND_BIN := "res://assets/baked/seabed_sand.bin"
const PATCH_SCRIPT := "res://src/diving/seaweed_patch.gd"
const OUT := "res://outputs/_probe_seaweed_sites"

const REACH := 84.0
const PATCH_RADIUS := 5.5
## 试种株数与下限。attempts = count × 6，所以 placed 顶到 TRIAL_COUNT 就是「整盘可种」。
const TRIAL_COUNT := 60
const MIN_PLACED := 45
## 试种时被筛掉的株位上限（相对 TRIAL_COUNT 的倍数）。attempts = count × 6，
## 沙斑远小于圆盘时会靠 attempts 硬凑满 placed —— 那种点真正种 100 株时大半会被筛掉。
const MAX_REJECT_RATIO := 1.2
const GRID := 4.0
const SEED := 7711
## 与 seaweed_patch.gd 的默认值一致（也是着色器 discard 条件的安全侧），显式写出防默认值漂移。
const SAND_MIN_DEPTH := 2.0
## 株位离既有物件的最小距离（不压在收藏品 / 材料 / 珊瑚上）。
const CLEARANCE := 2.2

## 沙层顶点按 2 m 格子存（`grid_cell_m`），值 = 该格沙面高度。
var _sand_grid := {}
var _sand_cell := 2.0


func _init() -> void:
	call_deferred("run")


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
			var px := body[i * 3]
			var py := body[i * 3 + 1]
			var pz := body[i * 3 + 2]
			_sand_grid[Vector2i(roundi(px / _sand_cell), roundi(pz / _sand_cell))] = py
	return not _sand_grid.is_empty()


## 该点沙面高度；附近没有沙层顶点就返回 NaN。
func _sand_height_at(x: float, z: float) -> float:
	var key := Vector2i(roundi(x / _sand_cell), roundi(z / _sand_cell))
	if _sand_grid.has(key):
		return float(_sand_grid[key])
	# 顶点是 2 m 网格，落在两格之间时取四邻里最高的一个（和烘焙器的兜底同向）。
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


func run() -> void:
	if not _load_sand_heights():
		printerr("读不到沙层烘焙高度")
		quit(1)
		return
	var scene: Node3D = (load(REGION) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 6:
		await physics_frame
	var space := scene.get_world_3d().direct_space_state

	var corals: Array[Vector3] = []
	var occupied: Array[Vector3] = []
	var coral_root := scene.get_node_or_null("Ecology/CoralClusters")
	if coral_root != null:
		for child in coral_root.get_children():
			var point := (child as Node3D).global_position
			corals.append(point)
			occupied.append(point)
	for path in ["KeepsakeLayout", "MaterialLayout"]:
		var node := scene.get_node_or_null(path)
		if node == null:
			continue
		for marker in node.find_children("*", "Marker3D", true, false):
			occupied.append((marker as Node3D).global_position)
	print("[site] 珊瑚 %d 簇，既有物件 %d 个，沙层顶点 %d 个"
		% [corals.size(), occupied.size(), _sand_grid.size()])

	var script: GDScript = load(PATCH_SCRIPT)
	var best: Array[Dictionary] = []
	var steps := int(REACH / GRID)
	for gz in range(-steps, steps + 1):
		for gx in range(-steps, steps + 1):
			var x := float(gx) * GRID
			var z := float(gz) * GRID
			# 地面高度必须从**沙层烘焙产物**读，不能用物理射线从高处往下打：
			# 家园海底的屋顶 / 桥面在 -12 ~ -2 m，街面在 -18.4 / -22.6 m，
			# 从 y=0 往下打会先打到屋顶。
			var sand_y := _sand_height_at(x, z)
			if is_nan(sand_y) or sand_y > -14.0:
				continue
			var nearest := 999.0
			for point in occupied:
				nearest = minf(nearest, Vector2(point.x - x, point.z - z).length())
			if nearest < CLEARANCE:
				continue
			# 上方 5 m 无遮挡（从沙面往上打，被挡就是有顶 / 骑楼 / 桥下）
			var up := PhysicsRayQueryParameters3D.create(
				Vector3(x, sand_y + 0.3, z), Vector3(x, sand_y + 5.0, z), 1)
			if not space.intersect_ray(up).is_empty():
				continue

			# 用生产种植器试种 —— 它的筛沙 / 查沙面高度 / 接地逻辑就是游戏里跑的那一套。
			var trial := Node3D.new()
			trial.set_script(script)
			trial.position = Vector3(x, sand_y, z)
			trial.set("radius", PATCH_RADIUS)
			trial.set("count", TRIAL_COUNT)
			trial.set("seed_value", SEED)
			trial.set("sand_only", true)
			trial.set("sand_min_depth", SAND_MIN_DEPTH)
			scene.add_child(trial)
			trial.call("rebuild")
			var stats: Dictionary = trial.call("statistics")
			var placed := int(stats["placed"])
			var positions: PackedVector3Array = stats["plant_positions"]
			var rejected_off_sand := int(stats["rejected_off_sand"])
			var rejected_buried := int(stats["rejected_buried"])
			trial.queue_free()
			if placed < MIN_PLACED:
				continue
			# 拒绝率太高说明沙斑远小于圆盘：60 株能种满，但那是把 attempts 拉满硬凑的，
			# 真正种 100 株时大半会被筛掉，草丛缩成沙斑那一小撮。
			# 实测 #03 筛沙外 212、#06 276（圆盘 95 m² 里只有一小块沙）。
			var rejected_total := rejected_off_sand + rejected_buried
			if float(rejected_total) > float(TRIAL_COUNT) * MAX_REJECT_RATIO:
				continue
			# 实际株位里最近的一株离珊瑚多远 —— 这才是「草铺到珊瑚脚下」的真实度量，
			# 比「中心离珊瑚多远」准（中心可能离得近但那一片全是铺装）。
			var coral_reach := 999.0
			for plant in positions:
				for point in corals:
					coral_reach = minf(coral_reach, Vector2(point.x - plant.x, point.z - plant.z).length())
			best.append({
				"x": x, "y": sand_y, "z": z,
				"placed": placed, "coral_reach": coral_reach,
				"rejected_off_sand": rejected_off_sand, "rejected_buried": rejected_buried,
			})
	print("[site] 候选 %d 个（%.0f m 网格，试种 %d 株取 ≥ %d）"
		% [best.size(), GRID, TRIAL_COUNT, MIN_PLACED])

	# 构图打分：
	#   · 草要铺到珊瑚脚下才像礁区 —— 最近一株离珊瑚 2.0–4.5 m 满分。
	#     再近（< 2 m）面片会糊进珊瑚里。
	#   · 两丛之间至少隔 16 m，铺开成几片而不是连成一条绿带。
	#   · 试种种上的越多越好（同样的半径能种出更成片的草）。
	var picked: Array[Dictionary] = []
	var pool := best.duplicate()
	while picked.size() < 8 and not pool.is_empty():
		var best_index := -1
		var best_score := -1.0e9
		for i in pool.size():
			var row: Dictionary = pool[i]
			var reach: float = row["coral_reach"]
			var composition := 0.0
			if reach >= 2.0 and reach <= 4.5:
				composition = 10.0
			else:
				composition = 10.0 - minf(absf(reach - 3.25), 30.0)
			var spread := 99.0
			for chosen in picked:
				spread = minf(spread, Vector2(chosen["x"] - row["x"], chosen["z"] - row["z"]).length())
			if spread < 16.0:
				continue
			var score := composition + minf(spread, 30.0) * 0.3 + float(row["placed"]) * 0.15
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
		print("[site] #%02d  中心=(%.0f, %.2f, %.0f)  试种=%d/%d  筛沙外=%d  筛沙埋=%d  最近株离珊瑚=%.1f m"
			% [i + 1, row["x"], row["y"], row["z"], row["placed"], TRIAL_COUNT,
			row["rejected_off_sand"], row["rejected_buried"], row["coral_reach"]])
	# 选中点写到 JSON，布置场景时直接照抄。
	var sites: Array = []
	for row: Dictionary in picked:
		sites.append({"x": row["x"], "y": row["y"], "z": row["z"],
			"trial_placed": row["placed"], "coral_reach": row["coral_reach"]})
	var file := FileAccess.open(OUT + "/sites.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(sites, "\t"))
		file.close()
	quit(0)
