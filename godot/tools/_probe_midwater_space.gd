extends SceneTree
## 扫「中段水柱」的净空，给第五轮的散兵层路线找落点。
##
## ⚠️ 为什么需要：`_probe_fish_column.gd` 实测从海床仰视时，视野里的鱼是
## 0–10 m 8 条 / **10–30 m 0 条** / 30–60 m 14 条 / 60–120 m 934 条 ——
## 鱼在垂直方向上分成互不相连的两团：玩家身边的街区层 251 条，
## 90 m 外的浅层 996 条，**中间 70 m 的水柱几乎是空的**（168 条）。
## 参考图 C 是「从海藻林里向上仰视，上百条小鱼在各个深度层叠交错」，
## 缺的就是这一段。
##
## 本探针在若干高度平面上扫球体净空，读出「哪些水平区域在该高度是开阔的」。
## 用法：Godot --headless --path godot --script res://tools/_probe_midwater_space.gd

const PATH := "res://scenes/underwater/sunroom_region.tscn"
## 扫的高度（米）。玩家在海床 y ≈ -18，浅层在 y 70–94。
## ⚠️ 第五轮补了 y = -4 / -1 两层：`_probe_fish_column.gd` 实测「海床仰视」时
## **10–30 m 档是 0 条** —— 街区层 8 条路线全在 y -19..-2，MidwaterShoal 在 y 13
## 正好落在这个空档之外（从海床 y-16 仰视，y 13 是 29 m 外）。
const HEIGHTS: Array[float] = [-4.0, -1.0, 0.0, 10.0, 20.0, 30.0, 36.0, 40.0, 44.0, 48.0, 52.0, 56.0, 62.0, 66.0]
## 扫掠半径（米）：等于散兵层的 `spread_width` + 鱼身余量。
##
## ⚠️ 默认 3.2（= 2.6 + 0.6）。可以用 `-- <半径> <高度...>` 覆盖，用来回答
## 「更宽的包络在哪些高度放得下」—— 参考图 C 的鱼是**铺满整个水体体积**的，
## 而现有 25 条路线的 `spread_width` 只有 2.6 m（半宽），鱼全住在一条细管里，
## 从任何机位看都是「一颗颗孤立的小球 + 中间全是空水」。
## ⚠️ 这个值直接等于 `_probe_fish_sweep.gd` 的扫掠半径 —— 改它等于改路线要重解。
const RADIUS := 3.2
const CELL := 6.0
const HALF_SPAN := 78.0


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 8:
		await physics_frame
	var space := scene.get_world_3d().direct_space_state

	var shape := SphereShape3D.new()
	shape.radius = RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1

	print("[mid] 半径 %.1f m 的球在每个高度平面上能自由活动的范围（x / z ∈ ±%.0f m，格 %.0f m）" % [
		RADIUS, HALF_SPAN, CELL])
	print("[mid] 记号：· = 通畅  # = 被挡  每行一个 z（北 = -Z 在上），每列一个 x（西 = -X 在左）")
	for height in HEIGHTS:
		var rows := PackedStringArray()
		var free_cells := 0
		var total_cells := 0
		var z := -HALF_SPAN
		while z <= HALF_SPAN + 0.01:
			var row := ""
			var x := -HALF_SPAN
			while x <= HALF_SPAN + 0.01:
				query.transform = Transform3D(Basis.IDENTITY, Vector3(x, height, z))
				var blocked := not space.intersect_shape(query, 1).is_empty()
				total_cells += 1
				if not blocked:
					free_cells += 1
				row += "#" if blocked else "·"
				x += CELL
			rows.append(row)
			z += CELL
		print("")
		print("[mid] ===== y = %.0f m  通畅 %d / %d 格（%.0f%%）=====" % [
			height, free_cells, total_cells, 100.0 * float(free_cells) / float(total_cells)])
		for row in rows:
			print("[mid]   ", row)
	quit(0)
