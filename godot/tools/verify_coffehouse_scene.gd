extends SceneTree
## coffehouse 装配场景与规范阻挡的实测验收。
##
## 不看截图、不看节点存在与否，全部用物理与导航查询说话：
##   1. 结构：根脚本 / Visual 分组 / 实例数 / 碰撞体 / BlockerSet / 泊位齐备
##   2. 行走域：甲板与踏台的每个矩形，胶囊真能站上去、且不与实体重叠
##   3. 斜坡：从踏台面到甲板面连续，胶囊能站上去、坡度不超 CharacterMotor 的 48°
##   4. 阻挡：吧凳、吧台、净水桶、舷墙、舱体处胶囊确实被挡住；可达域内不被挡
##   5. 导航：GroundSpace 能在「泊位落脚点 ↔ 甲板各点」之间给出路径，船头必须拒绝
##   6. 船体接触：船壳水线以上 1.6 m 段确实挡船
##
## 采样点不手写：行走域与导航目标都从 WalkArea 自己的 rects 里取，
## 避免「脚本里写的点其实不在可达域内」这种假失败（第一版就踩过：
## 写的 (1.35,1.10) 离 4 号吧凳外沿只有 0.20 m，本来就该被挡）。
##
## 用法：godot --headless --path godot --script res://tools/verify_coffehouse_scene.gd

const SCENE := "res://scenes/facilities/coffehouse.tscn"
const MOTOR_SCENE_GROUND := 8192
const HULL_LAYER := 4096
const BODY_RADIUS := 0.22
const BODY_HEIGHT := 1.30
const DECK_TOP := 0.94
const PLATFORM_TOP := 0.35
## CharacterMotor.floor_max_angle = 48°；坡面法线 y 必须 >= cos(48°)。
const FLOOR_COS := 0.6691
## 胶囊落点与声明面高度的允许偏差：甲板木板顶实测 0.945（声明 0.94）。
const SUPPORT_TOL := 0.05

var _errors: PackedStringArray = []
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String, detail := "") -> void:
	_checks += 1
	if not ok:
		_errors.append("%s %s" % [label, detail])
		print("  FAIL %s %s" % [label, detail])


func _run() -> void:
	var packed := load(SCENE) as PackedScene
	if packed == null:
		push_error("[verify-cfh] 无法加载 %s" % SCENE)
		quit(2)
		return
	var root := packed.instantiate() as Node3D
	get_root().add_child(root)
	await process_frame
	await physics_frame
	await physics_frame

	_structure(root)
	_walk_areas(root)
	_ramp(root)
	_blocking(root)
	_navigation(root)
	_hull(root)

	print("[verify-cfh] checks=%d errors=%d" % [_checks, _errors.size()])
	for e in _errors:
		print("[verify-cfh] ERROR %s" % e)
	root.queue_free()
	quit(0 if _errors.is_empty() else 1)


## 1. 结构齐备性
func _structure(root: Node3D) -> void:
	print("--- structure ---")
	_check(root.get_script() != null, "根节点挂脚本")
	_check(root.get("asset_id") == "SEA-SCENE-CFH", "asset_id", str(root.get("asset_id")))
	_check(root.get("water_layer") == "amphibious", "water_layer", str(root.get("water_layer")))
	var visual := root.get_node_or_null("Visual")
	_check(visual != null, "Visual 存在")
	for group in ["Structure", "Furnishings", "Plants", "UnderwaterVisual"]:
		_check(visual.get_node_or_null(group) != null, "分组 %s" % group)
	var count := 0
	for group in ["Structure", "Furnishings", "Plants", "UnderwaterVisual"]:
		count += visual.get_node(group).get_child_count()
	_check(count == 64, "组件实例数", "got %d want 64" % count)
	_check(visual.get_node("UnderwaterVisual").get_meta("visual_only", false), "水下组标 visual_only")
	for node_name in ["ActorCollision", "HullContact", "Blockers", "WalkAreas"]:
		_check(root.get_node_or_null(node_name) != null, "节点 %s" % node_name)
	var landing := root.get_node_or_null("WalkAreas/Walk_coffehouse_platform/Landing_main")
	_check(landing != null, "Landing_main 存在")
	if landing != null:
		for child in ["BoatPark", "DockEdge"]:
			_check(landing.get_node_or_null(child) != null, "泊位 %s" % child)
		_check(landing.get_node_or_null("DockEdge/DockingArea") != null, "DockingArea 存在")
	var actor := root.get_node("ActorCollision") as StaticBody3D
	_check(actor.collision_layer == MOTOR_SCENE_GROUND, "角色实体层", str(actor.collision_layer))
	var hull := root.get_node("HullContact") as StaticBody3D
	_check(hull.collision_layer == HULL_LAYER, "船体接触层", str(hull.collision_layer))
	print("  instances=%d actor_layer=%d hull_layer=%d" % [count, actor.collision_layer, hull.collision_layer])


## 2. 行走域：每个矩形中心，胶囊真站得住、且不与实体交叠
func _walk_areas(root: Node3D) -> void:
	print("--- walk areas ---")
	var space := root.get_world_3d().direct_space_state
	for area_name in ["Walk_coffehouse_deck", "Walk_coffehouse_platform"]:
		var area := root.get_node("WalkAreas/" + area_name) as Node3D
		_check(area != null and area.get_script() != null, "%s 挂脚本" % area_name)
		if area == null:
			continue
		var surface_y: float = area.get("surface_y")
		_check(area.get("scene_collision") == true, "%s scene_collision" % area_name)
		_check(float(area.get("body_radius")) <= 0.0001, "%s body_radius=0" % area_name)
		var rects: Array = area.get("rects")
		_check(not rects.is_empty(), "%s 有矩形" % area_name)
		var area_total := 0.0
		var bad_support := 0
		var bad_overlap := 0
		var worst := 0.0
		for r: Rect2 in rects:
			area_total += r.size.x * r.size.y
			var world := area.to_global(Vector3(r.get_center().x, 0.0, r.get_center().y))
			# 支撑：让胶囊从面上方 0.15 m 自由下落，看它停在哪。
			# 不用单条射线 —— 甲板木板之间有实测 0.02~0.04 m 的真实板缝，
			# 射线会从缝里穿过去判成「无支撑」，而半径 0.22 的胶囊根本漏不下去。
			var landed := _capsule_rest_y(space, world.x, world.z, surface_y)
			var miss := absf(landed - surface_y)
			worst = maxf(worst, miss)
			if miss > SUPPORT_TOL:
				bad_support += 1
				continue
			# 不交叠：胶囊站在面上（留 3 cm 避开支撑面本身）不该碰到任何实体。
			if _capsule_hits(space, Vector3(world.x, surface_y + 0.03, world.z)):
				bad_overlap += 1
		_check(bad_support == 0, "%s 支撑面" % area_name,
			"unsupported rects=%d/%d worst=%.3f" % [bad_support, rects.size(), worst])
		_check(bad_overlap == 0, "%s 不与实体重叠" % area_name,
			"overlapping rects=%d/%d" % [bad_overlap, rects.size()])
		print("  %s rects=%d area=%.3f m2 unsupported=%d overlap=%d worst_miss=%.3f"
			% [area_name, rects.size(), area_total, bad_support, bad_overlap, worst])


## 3. 斜坡：从踏台面到甲板面连续，胶囊站得上去
func _ramp(root: Node3D) -> void:
	print("--- ramp ---")
	var ramp := root.get_node_or_null("WalkAreas/Walk_coffehouse_ramp") as Node3D
	_check(ramp != null, "斜坡 WalkArea 存在")
	if ramp == null:
		return
	var tris: PackedVector3Array = ramp.get("surface_triangles")
	_check(tris.size() == 12, "斜坡四个三角形（顶段平板 + 鼻线坡面）",
		"got %d floats" % tris.size())
	_check(float(ramp.get("body_radius")) <= 0.0001, "斜坡 body_radius=0（走精确网格，不进 Recast）")
	var space := root.get_world_3d().direct_space_state
	# 坡面几何从 scene 的 surface_triangles 里读，不在本脚本另写一套常量：
	# 坡面是「顶段平板 + 鼻线坡面」两段，两段的期望高度不同，写死一套会假失败。
	var z_top := INF
	var z_foot := -INF
	var z_flat := INF
	for i in range(0, tris.size() - 2, 3):
		for p: Vector3 in [tris[i], tris[i + 1], tris[i + 2]]:
			z_top = minf(z_top, p.z)
			z_foot = maxf(z_foot, p.z)
			if absf(p.y - DECK_TOP) < 0.01 and p.z > z_top + 0.01:
				z_flat = minf(z_flat, p.z)
	# 沿 z 从坡脚到坡顶逐步采样：胶囊落点高度必须贴合坡面、坡度不超 48°、首尾接上两端面
	var steps := 14
	var prev_y := -INF
	var max_slope := 0.0
	var gaps := 0
	var not_climbable := 0
	var first_y := -INF
	var last_y := -INF
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var z := lerpf(z_foot, z_top, t)
		var expect := _ramp_expect(z, z_top, z_flat, z_foot)
		var ray := PhysicsRayQueryParameters3D.create(
			Vector3(1.35, 1.6, z), Vector3(1.35, 0.0, z), MOTOR_SCENE_GROUND)
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			gaps += 1
			continue
		var hit_y: float = (hit.position as Vector3).y
		var normal: Vector3 = hit.normal
		if normal.y < FLOOR_COS:
			not_climbable += 1
		if i == 0:
			first_y = hit_y
		if i == steps:
			last_y = hit_y
		if prev_y > -INF:
			var run := absf(z_foot - z_top) / float(steps)
			max_slope = maxf(max_slope, rad_to_deg(atan2(absf(hit_y - prev_y), run)))
		prev_y = hit_y
		_check(absf(hit_y - expect) <= 0.02, "斜坡采样高度",
			"z=%.2f got %.3f want %.3f" % [z, hit_y, expect])
	_check(gaps == 0, "斜坡无空洞", "gaps=%d" % gaps)
	_check(not_climbable == 0, "斜坡坡度可站", "unclimbable samples=%d" % not_climbable)
	_check(max_slope <= 48.0, "斜坡最大坡度", "max=%.1f deg" % max_slope)
	_check(absf(first_y - PLATFORM_TOP) <= 0.02, "斜坡底端接踏台面",
		"bottom=%.3f want %.2f" % [first_y, PLATFORM_TOP])
	_check(absf(last_y - DECK_TOP) <= 0.02, "斜坡顶端接甲板面",
		"top=%.3f want %.2f" % [last_y, DECK_TOP])
	# 鼻线校验：坡面必须不低于可见踏步顶面，否则角色脚会陷进踏步。
	# 踏步实测：低踏 z 2.16..2.50 顶 0.60；高踏 z 1.84..2.16 顶 0.90。
	for nose: Array in [[2.50, 0.60, "低踏外沿"], [2.16, 0.90, "高踏外沿"]]:
		var nz: float = nose[0]
		var ntop: float = nose[1]
		var ray_n := PhysicsRayQueryParameters3D.create(
			Vector3(1.35, 1.6, nz), Vector3(1.35, 0.0, nz), MOTOR_SCENE_GROUND)
		var hit_n := space.intersect_ray(ray_n)
		var got_n: float = (hit_n.position as Vector3).y if not hit_n.is_empty() else -INF
		_check(got_n >= ntop - 0.001, "鼻线 %s 坡面不低于踏步顶" % nose[2],
			"z=%.2f ramp=%.4f step_top=%.2f" % [nz, got_n, ntop])
	# 胶囊在坡面中点能真正站住（不是只靠射线说「有面」）。
	# 起点比坡面高 0.30 m：ConcavePolygonShape3D 从内部出发不报告碰撞，
	# 起点太贴近坡面时 cast_motion 会返回 INF（实测 +0.05 -> INF，+0.10 及以上 -> 0.720）。
	# 真正的通行能力另由 godot/tools/probe_ramp_walk.gd 用真实 CharacterBody3D 双向验证。
	var mid_z := (z_flat + z_foot) * 0.5
	var mid_expect := _ramp_expect(mid_z, z_top, z_flat, z_foot)
	var mid_rest := _capsule_rest_y(space, 1.35, mid_z, mid_expect, 0.30)
	_check(absf(mid_rest - mid_expect) <= 0.12, "坡面中点胶囊站得住",
		"rest=%.3f want %.3f" % [mid_rest, mid_expect])
	print("  ramp z %.2f->%.2f flat_to=%.2f gaps=%d unclimbable=%d max_slope=%.1f deg "
		% [z_foot, z_top, z_flat, gaps, not_climbable, max_slope]
		+ "bottom=%.3f top=%.3f mid_rest=%.3f" % [first_y, last_y, mid_rest])


## 坡面在 z 处的期望高度：顶段平板恒为甲板面，坡面段线性降到踏台面。
func _ramp_expect(z: float, z_top: float, z_flat: float, z_foot: float) -> float:
	if z <= z_flat:
		return DECK_TOP
	var t := (z - z_flat) / (z_foot - z_flat)
	return lerpf(DECK_TOP, PLATFORM_TOP, t)


## 4. 阻挡：实体该挡的挡住、可达域内不该挡
func _blocking(root: Node3D) -> void:
	print("--- blocking ---")
	var space := root.get_world_3d().direct_space_state
	# 该被挡的点（Godot 局部 x,z，脚踩甲板面）。
	var solid: Array = [
		[Vector2(-1.20, 1.15), "1 号吧凳"],
		[Vector2(0.90, 1.15), "4 号吧凳"],
		[Vector2(-0.50, 0.30), "吧台正面"],
		[Vector2(2.30, 0.45), "舱门门扇"],
		[Vector2(3.50, 0.45), "舱体正面窗下"],
		[Vector2(0.00, -1.80), "背墙"],
		[Vector2(2.00, 2.05), "右舷墙"],
		[Vector2(-3.50, 1.75), "左舷墙（船头段）"],
	]
	for case: Array in solid:
		var p: Vector2 = case[0]
		var label: String = case[1]
		var blocked := _capsule_hits(space, Vector3(p.x, DECK_TOP + 0.03, p.y))
		_check(blocked, "阻挡 %s" % label, "at (%.2f, %.2f) blocked=%s want=true" % [p.x, p.y, blocked])
		print("  %-18s at (%.2f,%.2f) blocked=%s want=true %s"
			% [label, p.x, p.y, blocked, "OK" if blocked else "FAIL"])
	# 净水设备第四轮按用户要求挂到船尾横梁外侧，不再占甲板：
	#   1) 它原来在甲板上的位置 (3.55, 1.05) 现在必须空出来，否则就是没挪走；
	#   2) 挂点处（船尾外侧）不得有角色实体碰撞 —— 船外没有可行走面，
	#      留着只会在船外生成实体三角面。船壳本身已挡住来船。
	var vacated := _capsule_hits(space, Vector3(3.55, DECK_TOP + 0.03, 1.05))
	_check(not vacated, "净水桶原甲板位已腾空", "at (3.55, 1.05) blocked=%s want=false" % vacated)
	print("  %-18s at (3.55,1.05) blocked=%s want=false %s"
		% ["净水桶原位腾空", vacated, "OK" if not vacated else "FAIL"])
	# 船尾外侧挂点：Blender (5.08, -0.45, 0.50) -> Godot (x, z=-y) = (5.08, 0.45)。
	# 取整机中心高度做一次胶囊探测，脚下与身位都应在船外无实体。
	var hung := _capsule_hits(space, Vector3(5.08, 0.50 + 0.03, 0.45))
	_check(not hung, "船尾外挂点无角色实体", "at (5.08, 0.45) blocked=%s want=false" % hung)
	print("  %-18s at (5.08,0.45) blocked=%s want=false %s"
		% ["船尾外挂点", hung, "OK" if not hung else "FAIL"])
	# 不该被挡：可达域里最大的三个矩形中心（角色中心可站 = 已按 0.22 外扩过障碍）
	var deck := root.get_node("WalkAreas/Walk_coffehouse_deck") as Node3D
	var deck_rects: Array = deck.get("rects")
	var sorted_rects := deck_rects.duplicate()
	sorted_rects.sort_custom(func(a: Rect2, b: Rect2) -> bool:
		return a.size.x * a.size.y > b.size.x * b.size.y)
	for i in mini(3, sorted_rects.size()):
		var r: Rect2 = sorted_rects[i]
		var c := r.get_center()
		var blocked := _capsule_hits(space, Vector3(c.x, DECK_TOP + 0.03, c.y))
		_check(not blocked, "可达域矩形 %d 不被挡" % i,
			"center (%.2f, %.2f) blocked=%s want=false" % [c.x, c.y, blocked])
		print("  可达域矩形 %d        at (%.2f,%.2f) blocked=%s want=false %s"
			% [i, c.x, c.y, blocked, "OK" if not blocked else "FAIL"])


## 5. 导航：GroundSpace 能在泊位落脚点与甲板之间给出路径
func _navigation(root: Node3D) -> void:
	print("--- navigation ---")
	var areas: Array = []
	_collect_areas(root, areas)
	_check(areas.size() == 3, "WalkArea 数", "got %d want 3" % areas.size())
	var space_script: GDScript = load("res://src/navigation/ground_space.gd")
	var ground: Node3D = space_script.new()
	ground.name = "VerifyGroundSpace"
	root.add_child(ground)
	ground.configure(areas)
	print("  nav polygons=%d" % ground.navigation_polygons)
	_check(ground.navigation_polygons > 0, "导航网格非空")
	# 泊位落脚点 -> 甲板最大三个矩形中心。
	# native_route 有 ENDPOINT_TOLERANCE=0.25：端点离导航面超过 0.25 m 直接判空，
	# 所以目标必须取自可达矩形中心，而不是随手写的坐标。
	var landing := root.get_node("WalkAreas/Walk_coffehouse_platform/Landing_main") as Node3D
	var from := landing.global_position
	_check(absf(from.y - PLATFORM_TOP) <= 0.01, "泊位落脚点在踏台面上",
		"y=%.3f want %.2f" % [from.y, PLATFORM_TOP])
	var deck := root.get_node("WalkAreas/Walk_coffehouse_deck") as Node3D
	var deck_rects: Array = deck.get("rects")
	var sorted_rects := deck_rects.duplicate()
	sorted_rects.sort_custom(func(a: Rect2, b: Rect2) -> bool:
		return a.size.x * a.size.y > b.size.x * b.size.y)
	for i in mini(3, sorted_rects.size()):
		var r: Rect2 = sorted_rects[i]
		var c := r.get_center()
		var to := Vector3(c.x, DECK_TOP, c.y)
		var path: Array[Vector3] = ground.native_route(from, to)
		_check(not path.is_empty(), "导航 可达矩形 %d" % i, "empty path")
		if not path.is_empty():
			var last: Vector3 = path[path.size() - 1]
			_check(last.distance_to(to) <= 0.30, "导航终点 可达矩形 %d" % i,
				"dist=%.3f" % last.distance_to(to))
			print("  route -> 可达矩形 %d points=%d end_dist=%.3f" % [i, path.size(), last.distance_to(to)])
	# 船头不可达：导航必须拒绝，而不是给一条穿家具的路线
	var bow := Vector3(-3.00, DECK_TOP, 0.60)
	var bow_path: Array[Vector3] = ground.native_route(from, bow)
	_check(bow_path.is_empty(), "船头不可达", "got %d points" % bow_path.size())
	print("  route -> 船头(应拒绝) points=%d %s" % [bow_path.size(), "OK" if bow_path.is_empty() else "FAIL"])
	ground.queue_free()


func _collect_areas(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child.has_method("surface_faces") and child.has_method("outlines"):
			out.append(child)
		_collect_areas(child, out)


## 6. 船体接触：水线以上 1.6 m 段挡船
func _hull(root: Node3D) -> void:
	print("--- hull contact ---")
	var space := root.get_world_3d().direct_space_state
	# 从船外横向打向船中线：船中、船头、船尾、左右舷各一处
	var hits := 0
	var probes: Array = [
		[Vector3(0.0, 0.30, 4.0), Vector3(0.0, 0.30, 0.0), "左舷船中"],
		[Vector3(0.0, 0.30, -4.0), Vector3(0.0, 0.30, 0.0), "右舷船中"],
		[Vector3(-6.0, 0.30, 0.0), Vector3(0.0, 0.30, 0.0), "船头"],
		[Vector3(6.0, 0.30, 0.0), Vector3(0.0, 0.30, 0.0), "船尾"],
		[Vector3(0.0, 1.20, 4.0), Vector3(0.0, 1.20, 0.0), "左舷舷墙高"],
	]
	for probe: Array in probes:
		var a: Vector3 = probe[0]
		var b: Vector3 = probe[1]
		var ray := PhysicsRayQueryParameters3D.create(a, b, HULL_LAYER)
		if not space.intersect_ray(ray).is_empty():
			hits += 1
		else:
			print("  miss %s" % probe[2])
	_check(hits == probes.size(), "船体接触挡船", "hits=%d/%d" % [hits, probes.size()])
	# 水线以下不该有船体接触（避免把船底也算进去）
	var deep := PhysicsRayQueryParameters3D.create(Vector3(0, -0.6, 4.0), Vector3(0, -0.6, 0), HULL_LAYER)
	_check(space.intersect_ray(deep).is_empty(), "水线以下无船体接触")
	print("  hull hits=%d/%d" % [hits, probes.size()])


## 胶囊（半径 0.22 / 高 1.30）底面放在 feet 处，是否与场景实体相交。
func _capsule_hits(space: PhysicsDirectSpaceState3D, feet: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = BODY_RADIUS
	shape.height = BODY_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	# CapsuleShape3D 的 origin 在胶囊中心：底面在 feet 时中心抬高 height/2。
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * BODY_HEIGHT * 0.5)
	query.collision_mask = MOTOR_SCENE_GROUND
	return not space.intersect_shape(query, 1).is_empty()


## 让胶囊从 expect_y 自由下落，返回它实际停住的高度；无支撑返回 INF。
##
## 判据与真实角色一致（整只胶囊扫掠），不受甲板木板 0.02~0.04 m 板缝影响 ——
## 射线会从缝里穿过去判成「无支撑」，半径 0.22 的胶囊漏不下去。
##
## 起点必须明显高于 expect_y：ConcavePolygonShape3D 从**内部**出发不报告碰撞，
## 起点只高出 0.05 m 时 cast_motion 返回 INF（实测：+0.05 -> INF，
## +0.10 及以上 -> 0.720）。所以 start_offset 默认 0.15、下落距离 0.60。
func _capsule_rest_y(space: PhysicsDirectSpaceState3D, x: float, z: float,
		expect_y: float, start_offset := 0.15) -> float:
	var shape := CapsuleShape3D.new()
	shape.radius = BODY_RADIUS
	shape.height = BODY_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	var start := expect_y + start_offset
	query.transform = Transform3D(Basis.IDENTITY, Vector3(x, start + BODY_HEIGHT * 0.5, z))
	query.collision_mask = MOTOR_SCENE_GROUND
	var drop := start_offset + 0.45
	query.motion = Vector3.DOWN * drop
	var motion := space.cast_motion(query)
	var safe: float = motion[0]
	if safe >= 0.999:
		return INF
	return start - drop * safe
