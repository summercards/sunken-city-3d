extends SceneTree
## 决定性判据：海草脚下到底看不看得见沙。
##
## 两个高度都是现成的数，不需要射线：
##   · 株位地面 y = 种植器 `_plant_positions`（它打的就是玩家踩的真实碰撞）
##   · 沙面 y    = 沙层网格按三角形插值
## 沙面 > 株位地面，且着色器不在该点 discard → 沙可见。
##
## ⚠️ 上一版探针用射线判「沙被铺装埋」是错的：从沙面上方往下打会撞到头顶
## `city_structure` 的**朝下面**（阳台 / 骑楼底板，`backface_collision=true`），
## 把「头顶有东西」误判成「沙被埋」。玩家并不从正上方看，那种点渲染上没问题。
const PATH := "res://scenes/underwater/sunroom_region.tscn"
const MASK := "res://assets/baked/seabed_sand_mask.bin"
const SAND_CELL := 2.0
## 与 shaders/seabed_sand.gdshader 的 uniform 默认值一致；改着色器要同步改这里。
const EDGE_WIDTH := 2.0
const EDGE_NOISE := 1.1

var _grid := {}
var _mask := PackedFloat32Array()
var _cells := 0


func _init() -> void:
	call_deferred("run")


## —— 以下逐字复现 seabed_sand.gdshader ——
func sand_hash(p: Vector2) -> float:
	var q := Vector2(fposmod(p.x * 123.34, 1.0), fposmod(p.y * 456.21, 1.0))
	var d := q.dot(q + Vector2(45.32, 45.32))
	q = q + Vector2(d, d)
	return fposmod(q.x * q.y, 1.0)


func sand_value(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	f = f * f * (Vector2(3.0, 3.0) - f * 2.0)
	var a := sand_hash(i)
	var b := sand_hash(i + Vector2(1.0, 0.0))
	var c := sand_hash(i + Vector2(0.0, 1.0))
	var d := sand_hash(i + Vector2(1.0, 1.0))
	return lerpf(lerpf(a, b, f.x), lerpf(c, d, f.x), f.y)


func _load_sand_grid(sand: Node3D) -> void:
	for child in sand.get_children():
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v in verts:
			var p := mi.global_transform * v
			_grid[Vector2i(roundi(p.x), roundi(p.z))] = p.y


## 沙层网格在 (x,z) 处的高度；按 0→2 对角线剖分。角点缺失返回 NAN。
func _sand_y(x: float, z: float) -> float:
	var cx := floorf(x / SAND_CELL) * SAND_CELL
	var cz := floorf(z / SAND_CELL) * SAND_CELL
	var k0 := Vector2i(roundi(cx), roundi(cz))
	var k1 := Vector2i(roundi(cx + SAND_CELL), roundi(cz))
	var k2 := Vector2i(roundi(cx + SAND_CELL), roundi(cz + SAND_CELL))
	var k3 := Vector2i(roundi(cx), roundi(cz + SAND_CELL))
	if not (_grid.has(k0) and _grid.has(k1) and _grid.has(k2) and _grid.has(k3)):
		return NAN
	var h0: float = _grid[k0]
	var h1: float = _grid[k1]
	var h2: float = _grid[k2]
	var h3: float = _grid[k3]
	var u := (x - cx) / SAND_CELL
	var v := (z - cz) / SAND_CELL
	if u >= v:
		return h0 + (h1 - h0) * u + (h2 - h1) * v
	return h0 + (h2 - h3) * u + (h3 - h0) * v


func _dist_bilinear(x: float, z: float) -> float:
	var fx := x + 120.0 - 0.5
	var fz := z + 120.0 - 0.5
	var i0 := int(floor(fx))
	var j0 := int(floor(fz))
	var tx := fx - float(i0)
	var tz := fz - float(j0)
	var sum := 0.0
	var total := 0.0
	for dj in 2:
		for di in 2:
			var i := clampi(i0 + di, 0, _cells - 1)
			var j := clampi(j0 + dj, 0, _cells - 1)
			var w := (tx if di == 1 else 1.0 - tx) * (tz if dj == 1 else 1.0 - tz)
			sum += _mask[j * _cells + i] * w
			total += w
	return sum / total if total > 0.0 else 0.0


func _shader_discards(x: float, z: float) -> bool:
	var q := Vector2(x, z)
	var dist := _dist_bilinear(x, z)
	var jitter := (sand_value(q * 0.67) - 0.5) * 1.4 + (sand_value(q * 3.3) - 0.5) * 0.6
	return dist < 1.0 or dist + jitter * EDGE_NOISE < EDGE_WIDTH


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 6:
		await physics_frame
	_load_sand_grid(scene.get_node("SeabedSand"))

	var mask_bytes := FileAccess.get_file_as_bytes(MASK)
	_cells = mask_bytes.slice(0, 12).to_int32_array()[2]
	_mask = mask_bytes.slice(12).to_float32_array()

	var grand_visible := 0
	var grand_total := 0
	var layout := scene.get_node("SeaweedLayout")
	for patch in layout.get_children():
		var node := patch as Node3D
		var stats: Dictionary = patch.statistics()
		var positions: PackedVector3Array = stats["plant_positions"]
		var visible_count := 0
		var discard_count := 0
		var under_count := 0
		var no_mesh := 0
		var worst_under := 0.0
		var best_over := 0.0
		for point in positions:
			var sand_y := _sand_y(point.x, point.z)
			if is_nan(sand_y):
				no_mesh += 1
				continue
			if _shader_discards(point.x, point.z):
				discard_count += 1
				continue
			var gap := sand_y - point.y
			if gap >= 0.0:
				visible_count += 1
				best_over = maxf(best_over, gap)
			else:
				under_count += 1
				worst_under = minf(worst_under, gap)
		grand_visible += visible_count
		grand_total += positions.size()
		print("[foot] %-22s 株数=%-4d 脚下沙可见=%-4d(%.0f%%) 着色器丢=%-4d 沙面低于株位地面=%-4d 无沙网格=%-4d 最高浮出=%.3f 最深低于=%.3f"
			% [node.name, positions.size(), visible_count,
			100.0 * visible_count / maxf(float(positions.size()), 1.0),
			discard_count, under_count, no_mesh, best_over, worst_under])
	print("[foot] 全部八丛：%d / %d 株脚下有可见的沙（%.0f%%）"
		% [grand_visible, grand_total, 100.0 * grand_visible / maxf(float(grand_total), 1.0)])
	quit(0)
