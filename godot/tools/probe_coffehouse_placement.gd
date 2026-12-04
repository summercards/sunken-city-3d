extends SceneTree
## coffehouse 摆位净空探针（只读，不改场景、不写存档）。
##
## 目的：给「参考位」一个有据可查的选点依据。
##   1. 量出 main.tscn 里每个 SeaStructures 直属结构的世界 XZ 包围盒（真实几何，含缩放）。
##   2. 读 assets/baked/shore.json 的岸线形状（家园/栈桥所在）。
##   3. 对一组候选点算「到最近既有结构 / 最近岸线形状的净空」，
##      并按 coffehouse 自己的船体占地（9.6 x 4.4 m，scale 1）判是否够放。
##
## 用法：
##   /Applications/Godot.app/Contents/MacOS/Godot --headless --path godot \
##       --script res://tools/probe_coffehouse_placement.gd

const SHORE := "res://assets/baked/shore.json"
## coffehouse 船体占地（hull_shell bounds 9.595 x 4.407 m，Blender XY -> Godot XZ）。
const CFH_HALF_X := 4.80
const CFH_HALF_Z := 2.21
## 船停靠需要的水面余量（audit_facility_access.gd：BOAT_BEAM 1.4 + PARK_CLEARANCE 0.9）。
const BOAT_CLEAR := 3.0
## 候选点（世界 x, z）。y 固定为主场景水面 1.12。
const CANDIDATES := [
	Vector2(95.0, 60.0), Vector2(150.0, 100.0), Vector2(30.0, 110.0),
	Vector2(160.0, 60.0), Vector2(180.0, 40.0), Vector2(100.0, 30.0),
	Vector2(20.0, 60.0), Vector2(95.0, 90.0), Vector2(60.0, 110.0),
	Vector2(120.0, 120.0), Vector2(-20.0, 60.0), Vector2(170.0, 90.0),
	Vector2(110.0, 80.0), Vector2(85.0, 100.0), Vector2(140.0, 70.0),
]

var _boxes: Array = []   # [{name, rect: Rect2}]
var _shore: Array = []   # [Rect2]


func _init() -> void:
	call_deferred("run")


func _xz_bounds(root: Node3D) -> Rect2:
	var result := Rect2()
	var first := true
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null and mi.is_visible_in_tree():
				var box: AABB = mi.global_transform * mi.mesh.get_aabb()
				var r := Rect2(Vector2(box.position.x, box.position.z),
					Vector2(box.size.x, box.size.z))
				result = r if first else result.merge(r)
				first = false
		stack.append_array(n.get_children())
	return result


func _rect_gap(a: Rect2, b: Rect2) -> float:
	## 两个矩形之间的最短水平间隙；相交返回负值（穿透深度近似）。
	var dx := maxf(maxf(a.position.x - b.end.x, b.position.x - a.end.x), 0.0)
	var dz := maxf(maxf(a.position.y - b.end.y, b.position.y - a.end.y), 0.0)
	if dx == 0.0 and dz == 0.0:
		return -minf(minf(a.end.x - b.position.x, b.end.x - a.position.x),
			minf(a.end.y - b.position.y, b.end.y - a.position.y))
	return sqrt(dx * dx + dz * dz)


func run() -> void:
	var path := str(ProjectSettings.get_setting("application/run/main_scene", "res://scenes/main.tscn"))
	var scene: PackedScene = load(path)
	if scene == null:
		push_error("无法加载主场景")
		quit(2)
		return
	var main: Node = scene.instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame

	var structures: Node = main.get_node_or_null("World/SeaStructures")
	if structures == null:
		push_error("World/SeaStructures 不存在")
		quit(2)
		return

	print("=== 1. 既有结构世界 XZ 包围盒 ===")
	for child in structures.get_children():
		if not (child is Node3D):
			continue
		var node := child as Node3D
		var r := _xz_bounds(node)
		if r.size == Vector2.ZERO:
			print("  %-28s (无可见网格)" % node.name)
			continue
		var p := node.global_position
		var s := node.global_transform.basis.get_scale()
		print("  %-28s center=(%.2f, %.2f) size=(%.2f, %.2f) scale=%.3f"
			% [node.name, r.get_center().x, r.get_center().y, r.size.x, r.size.y, s.x])
		_boxes.append({"name": node.name, "rect": r})
	# 挂在香樟下的花港也要计入。
	for extra in main.find_children("*", "Node3D", true, false):
		var n := extra as Node3D
		if n.name == "pastel_flower_harbor":
			var r2 := _xz_bounds(n)
			print("  %-28s center=(%.2f, %.2f) size=(%.2f, %.2f)"
				% ["pastel_flower_harbor", r2.get_center().x, r2.get_center().y, r2.size.x, r2.size.y])
			_boxes.append({"name": "pastel_flower_harbor", "rect": r2})

	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SHORE))
	var shapes: Array = data["shapes"] if data is Dictionary and data.has("shapes") else []
	for s: Dictionary in shapes:
		var hx: float = s["hx"]
		var hz: float = s["hz"]
		_shore.append(Rect2(Vector2(float(s["x"]) - hx, float(s["z"]) - hz), Vector2(hx * 2.0, hz * 2.0)))
	print("=== 2. 岸线形状 %d 个（家园/栈桥/礁石） ===" % _shore.size())

	print("=== 3. 候选点净空（coffehouse 占地 %.2f x %.2f m，需 >= %.1f m） ==="
		% [CFH_HALF_X * 2.0, CFH_HALF_Z * 2.0, BOAT_CLEAR])
	var rows: Array = []
	for c: Vector2 in CANDIDATES:
		var rect := Rect2(Vector2(c.x - CFH_HALF_X, c.y - CFH_HALF_Z),
			Vector2(CFH_HALF_X * 2.0, CFH_HALF_Z * 2.0))
		var best_struct := INF
		var best_name := ""
		for entry: Dictionary in _boxes:
			var g := _rect_gap(rect, entry["rect"])
			if g < best_struct:
				best_struct = g
				best_name = entry["name"]
		var best_shore := INF
		for sr: Rect2 in _shore:
			best_shore = minf(best_shore, _rect_gap(rect, sr))
		var worst := minf(best_struct, best_shore)
		rows.append({"pos": c, "struct": best_struct, "name": best_name,
			"shore": best_shore, "worst": worst})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["worst"] > b["worst"])
	for row: Dictionary in rows:
		var ok: bool = float(row["worst"]) >= BOAT_CLEAR
		print("  (%7.1f, %7.1f)  结构净空 %7.2f (%s)  岸线净空 %7.2f  最紧 %7.2f  %s"
			% [row["pos"].x, row["pos"].y, row["struct"], row["name"],
				row["shore"], row["worst"], "OK" if ok else "太挤"])
	quit(0)
