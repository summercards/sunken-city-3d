extends SceneTree
## 鱼群路线自动求解：被挡的路线用栅格 A* 找净空通路 → RDP 抽稀 → Catmull-Rom 平滑成
## Curve3D → 用真实扫掠半径复核。输出可直接粘进 tools/build_fish_paths.gd 的条目，
## 并打印「路径叠在净空图上」的 ASCII 供人工复核形状。
##
## ⚠️ 背景：最初定路线时的扫掠是在 headless 的**错误碰撞体**上做的
## （MultiMesh 读回恒等 → 阳光房基座碰撞体丢光旋转/缩放）。修好之后重扫，
## 八条里有四条在当前碰撞体下被挡，所以必须重排。

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const HALF := 58.0
const CELL := 1.0
const GRID := int(HALF * 2.0 / CELL) + 1
## 扫掠半径 = 横向半宽 + CLEARANCE（鱼身余量）；A* 额外加 MARGIN，
## 给 Catmull-Rom 平滑时的外鼓留余地。
const CLEARANCE := 0.6
const MARGIN := 1.0
const RDP_EPSILON := 1.0
const VERIFY_STEP := 0.5

const SPECS := [
	{
		"name": "DeepColumn", "y": 31.0, "spread_width": 3.2, "closed": true,
		"waypoints": [Vector2(0, -40), Vector2(28, -28), Vector2(40, 0), Vector2(28, 28),
			Vector2(0, 40), Vector2(-28, 28), Vector2(-40, 0), Vector2(-28, -28)],
	},
	{
		"name": "MainStreet", "y": -8.0, "spread_width": 1.8, "closed": false,
		"waypoints": [Vector2(8, -50), Vector2(9, 52)],
	},
	# CrossStreet 试几组航点：它本该是「横向短街」，求解器要挑最短且不扭曲的那组。
	{
		"name": "CrossStreet", "y": -10.0, "spread_width": 1.6, "closed": false,
		"waypoints": [Vector2(30, -24), Vector2(-6, -24)],
	},
	{
		"name": "CrossStreet-B", "y": -10.0, "spread_width": 1.6, "closed": false,
		"waypoints": [Vector2(50, 34), Vector2(-20, 36)],
	},
	{
		"name": "CrossStreet-C", "y": -10.0, "spread_width": 1.6, "closed": false,
		"waypoints": [Vector2(48, 32), Vector2(-4, 32)],
	},
	{
		"name": "CrossStreet-D", "y": -10.0, "spread_width": 1.6, "closed": false,
		"waypoints": [Vector2(-16, 34), Vector2(40, 38)],
	},
	{
		"name": "NorthLoop", "y": -8.0, "spread_width": 1.6, "closed": true,
		"waypoints": [Vector2(8, 16), Vector2(20, 20), Vector2(36, 24), Vector2(36, 40),
			Vector2(8, 42), Vector2(-8, 32), Vector2(-8, 20)],
	},
	# ---- 12-10 新增：鱼种扩充后要加的两条中层路线 ----
	# 航点取自 tools/_probe_fish_space.gd 打出的净空图：
	#   y=22 净空 70%，中央 x -10..14 / z -14..26 被基座挡住 → 只能走外圈环；
	#   y=6  净空 69%，中央更大（x -10..22 / z -14..26）→ 同样走外圈。
	{
		"name": "JadeRing", "y": 22.0, "spread_width": 2.6, "closed": true,
		"waypoints": [Vector2(0, -48), Vector2(46, -40), Vector2(52, 0), Vector2(46, 40),
			Vector2(0, 48), Vector2(-46, 40), Vector2(-52, 0), Vector2(-46, -40)],
	},
	{
		"name": "EmeraldCanopy", "y": 6.0, "spread_width": 2.2, "closed": true,
		"waypoints": [Vector2(-40, -50), Vector2(40, -50), Vector2(52, -10), Vector2(46, 36),
			Vector2(0, 46), Vector2(-48, 30), Vector2(-52, -10)],
	},
	# ---- 街区层再补两条：一条给大鱼（宽街）、一条给迷你鱼（贴路面）----
	# ⚠️ 航点不能落在已有路线上：最初给 TetraLane 挑的 (10,-46)→(10,30) 与 MainStreet
	# 几乎重合、给 KingfishBroad 挑的 z=44 与 NorthLoop 同层重叠 —— 两条鱼群会叠在一起游。
	# 改用 _probe_fish_space.gd 打出的大块开阔地：
	#   y=-4  净空 53%，南侧 z 30..46、x -30..50 一整块开阔 → 大鱼；
	#   y=-17 净空 42%，南侧 z 34..46、x -50..10 开阔 → 迷你鱼贴路面。
	{
		"name": "KingfishBroad", "y": -4.0, "spread_width": 1.8, "closed": false,
		"waypoints": [Vector2(48, 40), Vector2(-26, 40)],
	},
	{
		"name": "TetraLane", "y": -17.0, "spread_width": 0.9, "closed": false,
		"waypoints": [Vector2(8, 42), Vector2(-46, 42)],
	},
	# ---- 手摆被挡的两条，改用求解器重解 ----
	# ⚠️ AngelfishCourt / GobyShallows 第一版是照着旧路线的形状手摆的，没跑求解器，
	# `_probe_fish_sweep.gd` 扫出 48 / 81 处被挡。航点取自 _probe_fish_space.gd 的净空图。
	{
		"name": "AngelfishCourt", "y": -8.0, "spread_width": 1.4, "closed": false,
		"waypoints": [Vector2(34, -44), Vector2(40, -4)],
	},
	{
		"name": "GobyShallows", "y": -18.0, "spread_width": 1.2, "closed": false,
		"waypoints": [Vector2(-34, -40), Vector2(-34, 8)],
	},
	# ---- 12-11 第五轮：中段水柱散兵层 ----
	# ⚠️ 为什么加：`tools/_probe_fish_column.gd` 实测从海床仰视时，视野里的鱼是
	#   0–10 m 8 条 / **10–30 m 0 条** / 30–60 m 14 条 / 60–120 m 934 条。
	#   鱼在垂直方向上分成互不相连的两团：玩家身边的街区层 251 条、90 m 外的浅层 996 条，
	#   **中间 64 m 的水柱只有 168 条**（EmeraldCanopy / JadeRing / DeepColumn / MidwaterSway
	#   四张薄片）。参考图 C 是「从海藻林里向上仰视，鱼在各个深度层叠交错」，缺的就是这一段。
	#
	# ⚠️ 高度必须与已有四条错开 ≥ 6 m（各自的 `spread_height` 约 1.3–1.6）：
	#   已有 y = 6 / 22 / 31 / 58.5–65 → 空档只有 13 / 40 / 50。
	# ⚠️ 只用**冷色**鱼：红光在水里被吸收得最狠，暖色下到 60 m 以下会被洗成暗褐
	#   （`fish_species.gd`）。所以中段放青 / 绿 / 蓝。
	{
		"name": "MidwaterShoal", "y": 13.0, "spread_width": 2.6, "closed": true,
		"waypoints": [Vector2(0, -44), Vector2(44, -36), Vector2(46, 0), Vector2(44, 36),
			Vector2(0, 44), Vector2(-44, 36), Vector2(-46, 0), Vector2(-44, -36)],
	},
	{
		"name": "CanopyDrift", "y": 40.0, "spread_width": 2.6, "closed": true,
		"waypoints": [Vector2(17, -40), Vector2(40, -17), Vector2(40, 17), Vector2(17, 40),
			Vector2(-17, 40), Vector2(-40, 17), Vector2(-40, -17), Vector2(-17, -40)],
	},
	{
		"name": "UpperColumn", "y": 50.0, "spread_width": 2.6, "closed": true,
		"waypoints": [Vector2(0, -48), Vector2(34, -34), Vector2(48, 0), Vector2(34, 34),
			Vector2(0, 48), Vector2(-34, 34), Vector2(-48, 0), Vector2(-34, -34)],
	},
]

var _space: PhysicsDirectSpaceState3D
var _shape := SphereShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _maps := {}
var _regions := {}
var _heap_keys := PackedFloat32Array()
var _heap_vals := PackedInt32Array()


func _init() -> void:
	call_deferred("run")


func _cell(v: float) -> int:
	return clampi(roundi((v + HALF) / CELL), 0, GRID - 1)


func _pos(index: int) -> float:
	return -HALF + float(index) * CELL


func _free_at(point: Vector3, radius: float) -> bool:
	_shape.radius = radius
	_query.shape = _shape
	_query.collision_mask = 1
	_query.transform = Transform3D(Basis.IDENTITY, point)
	return _space.intersect_shape(_query, 1).is_empty()


## 1 = 被挡，0 = 净空。
func _build_map(y: float, radius: float) -> PackedByteArray:
	var key := "%.2f|%.2f" % [y, radius]
	if _maps.has(key):
		return _maps[key]
	var map := PackedByteArray()
	map.resize(GRID * GRID)
	for iz in GRID:
		for ix in GRID:
			map[iz * GRID + ix] = 0 if _free_at(Vector3(_pos(ix), y, _pos(iz)), radius) else 1
	_maps[key] = map
	return map


## 贴墙惩罚：让通路尽量走通道中线，而不是贴着墙面蹭。
func _build_penalty(map: PackedByteArray) -> PackedFloat32Array:
	var penalty := PackedFloat32Array()
	penalty.resize(GRID * GRID)
	for iz in GRID:
		for ix in GRID:
			var count := 0.0
			for dz in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var qx: int = ix + dx
					var qz: int = iz + dz
					if qx < 0 or qz < 0 or qx >= GRID or qz >= GRID:
						continue
					if map[qz * GRID + qx] == 1:
						count += 1.0
			penalty[iz * GRID + ix] = count
	return penalty


func _heap_push(key: float, value: int) -> void:
	_heap_keys.append(key)
	_heap_vals.append(value)
	var i := _heap_keys.size() - 1
	while i > 0:
		var parent := (i - 1) >> 1
		if _heap_keys[parent] <= _heap_keys[i]:
			break
		var tk := _heap_keys[parent]
		_heap_keys[parent] = _heap_keys[i]
		_heap_keys[i] = tk
		var tv := _heap_vals[parent]
		_heap_vals[parent] = _heap_vals[i]
		_heap_vals[i] = tv
		i = parent


func _heap_pop() -> int:
	var top := _heap_vals[0]
	var last := _heap_keys.size() - 1
	var last_key := _heap_keys[last]
	var last_value := _heap_vals[last]
	_heap_keys.resize(last)
	_heap_vals.resize(last)
	var n := _heap_keys.size()
	if n > 0:
		_heap_keys[0] = last_key
		_heap_vals[0] = last_value
		var i := 0
		while true:
			var left := i * 2 + 1
			var right := left + 1
			var best := i
			if left < n and _heap_keys[left] < _heap_keys[best]:
				best = left
			if right < n and _heap_keys[right] < _heap_keys[best]:
				best = right
			if best == i:
				break
			var tk := _heap_keys[best]
			_heap_keys[best] = _heap_keys[i]
			_heap_keys[i] = tk
			var tv := _heap_vals[best]
			_heap_vals[best] = _heap_vals[i]
			_heap_vals[i] = tv
			i = best
	return top


## 离目标最近的可通行格。
## ⚠️ 必须吸附到**最大连通域**里：街区里散着十几个互不连通的口袋（楼间小天井），
## 只找「最近的可通行格」会把航点吸进口袋，A* 必然无路可走。
func _nearest_free(map: PackedByteArray, cell: Vector2i) -> Vector2i:
	var main := _largest_region(map)
	if main.is_empty():
		return Vector2i(-1, -1)
	var best := Vector2i(-1, -1)
	var best_d := INF
	for index in main:
		var cx := index % GRID
		var cz := index / GRID
		var d := float((cx - cell.x) * (cx - cell.x) + (cz - cell.y) * (cz - cell.y))
		if d < best_d:
			best_d = d
			best = Vector2i(cx, cz)
	return best


## 最大连通域的格索引列表。
func _largest_region(map: PackedByteArray) -> PackedInt32Array:
	if _regions.has(map):
		return _regions[map]
	var label := PackedInt32Array()
	label.resize(GRID * GRID)
	label.fill(-1)
	var best := PackedInt32Array()
	for start in GRID * GRID:
		if map[start] == 1 or label[start] >= 0:
			continue
		var stack: Array[int] = [start]
		label[start] = 1
		var cells := PackedInt32Array()
		while not stack.is_empty():
			var current: int = stack.pop_back()
			cells.append(current)
			var cx := current % GRID
			var cz := current / GRID
			for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = cx + offset.x
				var nz: int = cz + offset.y
				if nx < 0 or nz < 0 or nx >= GRID or nz >= GRID:
					continue
				var index := nz * GRID + nx
				if map[index] == 1 or label[index] >= 0:
					continue
				label[index] = 1
				stack.append(index)
		if cells.size() > best.size():
			best = cells
	_regions[map] = best
	return best


func _astar(map: PackedByteArray, from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var penalty := _build_penalty(map)
	var total := GRID * GRID
	var cost := PackedFloat32Array()
	cost.resize(total)
	cost.fill(INF)
	var parent := PackedInt32Array()
	parent.resize(total)
	parent.fill(-1)
	var closed := PackedByteArray()
	closed.resize(total)
	_heap_keys.clear()
	_heap_vals.clear()

	var start := from_cell.y * GRID + from_cell.x
	var goal := to_cell.y * GRID + to_cell.x
	cost[start] = 0.0
	_heap_push(0.0, start)
	var found := false
	while _heap_vals.size() > 0:
		var current := _heap_pop()
		if closed[current] == 1:
			continue
		closed[current] = 1
		if current == goal:
			found = true
			break
		var cx := current % GRID
		var cz := current / GRID
		for dz in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				if dx == 0 and dz == 0:
					continue
				var nx: int = cx + dx
				var nz: int = cz + dz
				if nx < 0 or nz < 0 or nx >= GRID or nz >= GRID:
					continue
				var index := nz * GRID + nx
				if map[index] == 1 or closed[index] == 1:
					continue
				var step := 1.4142 if (dx != 0 and dz != 0) else 1.0
				step *= 1.0 + penalty[index] * 0.35
				var next_cost := cost[current] + step
				if next_cost < cost[index]:
					cost[index] = next_cost
					parent[index] = current
					var h := Vector2(float(nx - to_cell.x), float(nz - to_cell.y)).length()
					_heap_push(next_cost + h, index)
	if not found:
		return []
	var out: Array[Vector2i] = []
	var walk := goal
	while walk >= 0:
		out.append(Vector2i(walk % GRID, walk / GRID))
		if walk == start:
			break
		walk = parent[walk]
	out.reverse()
	return out


## Ramer–Douglas–Peucker 抽稀。
func _rdp(points: Array[Vector3], epsilon: float) -> Array[Vector3]:
	if points.size() < 3:
		return points
	var first := points[0]
	var last := points[points.size() - 1]
	var worst := 0.0
	var index := 0
	for i in range(1, points.size() - 1):
		var d := _segment_distance(points[i], first, last)
		if d > worst:
			worst = d
			index = i
	if worst <= epsilon:
		return [first, last]
	var left := _rdp(points.slice(0, index + 1), epsilon)
	var right := _rdp(points.slice(index, points.size()), epsilon)
	var out: Array[Vector3] = []
	for i in left.size() - 1:
		out.append(left[i])
	for i in right.size():
		out.append(right[i])
	return out


func _segment_distance(point: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var length := ab.length()
	if length < 0.0001:
		return point.distance_to(a)
	var t := clampf((point - a).dot(ab) / (length * length), 0.0, 1.0)
	return point.distance_to(a + ab * t)


## Catmull-Rom → Bezier 手柄。
func _handles(points: Array[Vector3], closed: bool) -> Array:
	var out: Array = []
	var count := points.size()
	for i in count:
		var previous: Vector3 = points[i]
		var next: Vector3 = points[i]
		if closed:
			previous = points[(i - 1 + count) % count]
			next = points[(i + 1) % count]
		else:
			previous = points[maxi(i - 1, 0)]
			next = points[mini(i + 1, count - 1)]
		var tangent := (next - previous) / 6.0
		out.append([points[i], -tangent, tangent])
	return out


func _curve_from(points: Array[Vector3], closed: bool) -> Curve3D:
	var curve := Curve3D.new()
	var triples := _handles(points, closed)
	for triple: Array in triples:
		var position: Vector3 = triple[0]
		var in_handle: Vector3 = triple[1]
		var out_handle: Vector3 = triple[2]
		curve.add_point(position, in_handle, out_handle)
	# 闭合：把首点再接一次（切线沿用首点的切线）。
	if closed:
		var first: Array = triples[0]
		var last: Array = triples[triples.size() - 1]
		var first_position: Vector3 = first[0]
		var last_out: Vector3 = last[2]
		var first_out: Vector3 = first[2]
		curve.add_point(first_position, last_out, first_out)
	curve.bake_interval = 0.5
	return curve


func _verify(curve: Curve3D, radius: float) -> Array[float]:
	var blocked: Array[float] = []
	var length := curve.get_baked_length()
	var steps := int(length / VERIFY_STEP)
	for i in steps + 1:
		var along := length * float(i) / float(steps)
		if not _free_at(curve.sample_baked(along), radius):
			blocked.append(along)
	return blocked


func _ascii_overlay(map: PackedByteArray, curve: Curve3D, points: Array[Vector3]) -> void:
	var cell := 4
	var cells := int(HALF * 2.0 / float(cell)) + 1
	var grid: Array = []
	for iz in cells:
		var row := ""
		for ix in cells:
			var x := -HALF + ix * cell
			var z := -HALF + iz * cell
			row += "#" if map[_cell(z) * GRID + _cell(x)] == 1 else "."
		grid.append(row)
	var length := curve.get_baked_length()
	var steps := int(length / 0.5)
	for i in steps + 1:
		var p := curve.sample_baked(length * float(i) / float(steps))
		var ix := roundi((p.x + HALF) / float(cell))
		var iz := roundi((p.z + HALF) / float(cell))
		if ix >= 0 and iz >= 0 and ix < cells and iz < cells:
			grid[iz] = grid[iz].substr(0, ix) + "o" + grid[iz].substr(ix + 1)
	for p in points:
		var ix := roundi((p.x + HALF) / float(cell))
		var iz := roundi((p.z + HALF) / float(cell))
		if ix >= 0 and iz >= 0 and ix < cells and iz < cells:
			grid[iz] = grid[iz].substr(0, ix) + "C" + grid[iz].substr(ix + 1)
	var header := "        "
	for ix in cells:
		if ix % 5 == 0:
			header += "%-5d" % int(-HALF + ix * cell)
	print(header)
	for iz in cells:
		print("  z=%-4d %s" % [int(-HALF + iz * cell), grid[iz]])


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 8:
		await physics_frame
	_space = scene.get_world_3d().direct_space_state

	for spec: Dictionary in SPECS:
		var route_name := String(spec["name"])
		var y := float(spec["y"])
		var radius := float(spec["spread_width"]) + CLEARANCE
		var closed := bool(spec["closed"])
		var waypoints: Array = spec["waypoints"]
		var map := _build_map(y, radius + MARGIN)

		var cells: Array[Vector2i] = []
		var snapped := ""
		var unusable := ""
		for waypoint: Vector2 in waypoints:
			var wanted := Vector2i(_cell(waypoint.x), _cell(waypoint.y))
			var free := _nearest_free(map, wanted)
			if free.x < 0:
				unusable += " (%d,%d) 附近无净空" % [wanted.x, wanted.y]
				continue
			if free != wanted:
				snapped += " (%d,%d)→(%d,%d)" % [wanted.x, wanted.y, free.x, free.y]
			cells.append(free)
		if unusable != "":
			print("[solve] %s 航点不可用：%s" % [route_name, unusable])
			continue
		if cells.size() < 2:
			print("[solve] %s 航点不足" % route_name)
			continue

		var polyline: Array[Vector3] = []
		var legs := cells.size() if closed else cells.size() - 1
		var failed := false
		for i in legs:
			var from_cell := cells[i]
			var to_cell := cells[(i + 1) % cells.size()]
			var leg := _astar(map, from_cell, to_cell)
			if leg.is_empty():
				print("[solve] %s 第 %d 段无路可走（%s → %s）" % [route_name, i, str(from_cell), str(to_cell)])
				failed = true
				break
			for j in leg.size():
				if i > 0 and j == 0:
					continue
				polyline.append(Vector3(_pos(leg[j].x), y, _pos(leg[j].y)))
		if failed:
			continue

		var simplified := _rdp(polyline, RDP_EPSILON)
		if closed:
			# 闭合路线首尾同点，去掉尾部重复。
			if simplified.size() > 2 and simplified[0].distance_to(simplified[simplified.size() - 1]) < 0.5:
				simplified.remove_at(simplified.size() - 1)
		var curve := _curve_from(simplified, closed)
		var blocked := _verify(curve, radius)
		print("\n[solve] %s  y=%.1f  扫掠半径=%.1f  原始 %d 点 → 控制点 %d 个  曲线长 %.1f m  被挡 %d 处%s" % [
			route_name, y, radius, polyline.size(), simplified.size(), curve.get_baked_length(),
			blocked.size(), snapped])
		if not blocked.is_empty():
			print("[solve]   首个被挡弧长 %.1f m 位置 %s" % [blocked[0], str(curve.sample_baked(blocked[0]))])
		print("[solve]   控制点（位置 / 入手柄 / 出手柄）：")
		var triples := _handles(simplified, closed)
		var lines: Array[String] = []
		for triple: Array in triples:
			var p: Vector3 = triple[0]
			var h_in: Vector3 = triple[1]
			var h_out: Vector3 = triple[2]
			lines.append("\t\t\t[Vector3(%.1f, %.1f, %.1f), Vector3(%.1f, %.1f, %.1f), Vector3(%.1f, %.1f, %.1f)]," % [
				p.x, p.y, p.z, h_in.x, h_in.y, h_in.z, h_out.x, h_out.y, h_out.z])
		for line in lines:
			print(line)
		_ascii_overlay(_build_map(y, radius), curve, simplified)
	quit(0)
