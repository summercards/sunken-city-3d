extends SceneTree
## 体检脚本假阳性取证（只读，不改任何场景 / 报告）。
##
## 要证明的两件事：
##   A. audit_facility_access.gd 用 `float(area.get("surface_y"))` 当世界高度，
##      而 walk_area.gd 的 floor_y() 在 local_surface_height=true 时返回
##      「节点 y + surface_y」。coffehouse 节点 y = WATER_LEVEL(1.12)，
##      所以脚本量的高度带整体低了 1.12 m —— 甲板那条带在世界里是空的。
##   B. 同一批 flag 在既有设施上普遍存在（rooftop_arcade 的 surface_y=0.086
##      同样是 local_surface_height=true），说明是脚本系统性局限。
##
## 顺带确认：audit 的 landings 全是空字典，是因为它调 water_navigation.gd
## 不存在的 plan_route_to / segment_clear 抛错中断（不是 coffehouse 的问题）。

const WATER_Y := 1.12

var main: Node
var errors := 0


func _init() -> void:
	call_deferred("run")


func _check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + msg)
	if not ok:
		errors += 1


func run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	if "_autosave_on" in main:
		main.set("_autosave_on", false)
	for i in 30:
		await process_frame

	var site: Node3D = main.get_node("World/SeaStructures/coffehouse")
	print("=== A. coffehouse 三个 WalkArea：脚本读的值 vs floor_y() ===")
	print("  节点 global_position.y = %.3f（= WATER_Y %.2f，局部原点 y=0 即水面）"
		% [site.global_position.y, WATER_Y])
	for area: Node3D in site.get("walk_areas"):
		var raw: float = float(area.get("surface_y"))
		var real: float = area.floor_y()
		var rel: bool = bool(area.get("local_surface_height"))
		print("  %-28s local_surface_height=%-5s surface_y=%-6.3f floor_y()=%-6.3f 差=%+.3f"
			% [area.get("area_id"), str(rel), raw, real, real - raw])
		_check(rel, "%s 开了 local_surface_height（surface_y 是局部标高）" % area.get("area_id"))
		_check(absf(real - (WATER_Y + raw)) < 0.001,
			"%s floor_y() = 水面 %.2f + 局部 %.3f = %.3f" % [area.get("area_id"), WATER_Y, raw, real])
		# 体检脚本的判据：sy - WATER_Y < 0.02 → surface_at_or_below_water
		_check(raw - WATER_Y < 0.02, "%s 脚本按 %+.3f 判「水面以下」（假阳性）" % [area.get("area_id"), raw - WATER_Y])
		_check(real - WATER_Y > 0.2, "%s 真实离水 %+.3f m（甲板/踏台都在水面之上）" % [area.get("area_id"), real - WATER_Y])

	print("=== B. 同一批 flag 在既有设施上普遍存在 ===")
	var rows: Array = []
	for holder: Node in [main.get_node("World/Zones"), main.get_node("World/SeaStructures")]:
		for child in holder.get_children():
			if not "walk_areas" in child:
				continue
			for area: Node3D in child.get("walk_areas"):
				var raw2: float = float(area.get("surface_y"))
				var rel2: bool = bool(area.get("local_surface_height"))
				if rel2:
					rows.append([str(child.name), str(area.get("area_id")), raw2, area.floor_y()])
	print("  开 local_surface_height=true 的既有 WalkArea（共 %d 条）:" % rows.size())
	for r: Array in rows:
		print("    %-24s %-30s surface_y=%-8.3f floor_y()=%-8.3f" % [r[0], r[1], r[2], r[3]])
	_check(rows.size() >= 3, "至少 3 条既有 WalkArea 也用相对写法（脚本同样会误判）")

	print("=== C. 体检脚本的 landings 为空：water_navigation.gd 缺方法 ===")
	var nav = load("res://src/navigation/water_navigation.gd").new()
	_check(nav.has_method("is_open_water"), "water_navigation 有 is_open_water")
	_check(nav.has_method("is_geometric_water"), "water_navigation 有 is_geometric_water")
	_check(not nav.has_method("plan_route_to"), "water_navigation 没有 plan_route_to（audit 调它 → 抛错中断）")
	_check(not nav.has_method("segment_clear"), "water_navigation 没有 segment_clear（audit 调它 → 抛错中断）")

	print("[probe-audit-fp] errors=%d" % errors)
	quit(0 if errors == 0 else 1)
