extends SceneTree
## coffehouse 主场景级验收（只读，不改场景、不写存档）。
##
## 与 verify_coffehouse_scene.gd / verify_coffehouse_blocking.gd 的区别：
## 那两个把 coffehouse 单独实例化来量**组件局部**几何；本脚本跑**正式 main.tscn**，
## 量它在世界里的实际状态：
##   1. 结构登记 —— 节点在 World/SeaStructures 下、zone_id 登记进 _zone_nodes、
##      默认最小范围下没被 _apply_play_scope 隐藏/禁用。
##   2. 世界摆位 —— 变换与台账一致、Y 等于水面、占地不与任何既有结构或岸线相交。
##   3. 泊位与行走 —— 泊位交接成功、导航能到甲板可达域、踏台与斜坡连通。
##   4. 水面阻挡 —— 世界阻挡矩形覆盖船壳与踏台伸出段，且不挡停船位与进场水道。
##
## 用法：
##   /Applications/Godot.app/Contents/MacOS/Godot --headless --path godot \
##       --script res://tools/verify_coffehouse_main.gd

const Transfer = preload("res://src/navigation/berth_transfer.gd")
const WATER_Y := 1.12
const BAND_HEIGHT := 1.6
const LEDGER_POS := Vector3(95.0, 1.12, 60.0)
const POS_TOL := 0.01

## 局部包络（Godot 局部坐标），来自 asset_manifest.json bounds + layout origin。
const HULL_X := Vector2(-4.77, 4.82)
const HULL_Z := Vector2(-2.20, 2.20)
const PLATFORM_X := Vector2(0.45, 2.25)
const PROTRUSION_Z := Vector2(2.30, 3.30)
## 与其它 SeaStructures 的最小净空（米）。泊船要留船宽 1.4 + 余量 0.9。
const MIN_STRUCT_GAP := 3.0

var checks := 0
var errors := 0


func _check(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("  OK   " + message)
	else:
		errors += 1
		print("  FAIL " + message)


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
	var dx := maxf(maxf(a.position.x - b.end.x, b.position.x - a.end.x), 0.0)
	var dz := maxf(maxf(a.position.y - b.end.y, b.position.y - a.end.y), 0.0)
	if dx == 0.0 and dz == 0.0:
		return -minf(minf(a.end.x - b.position.x, b.end.x - a.position.x),
			minf(a.end.y - b.position.y, b.end.y - a.position.y))
	return sqrt(dx * dx + dz * dz)


func _covered(rects: Array, point: Vector2) -> bool:
	for r: Rect2 in rects:
		if r.has_point(point):
			return true
	return false


func _coverage_ratio(rects: Array, x_range: Vector2, z_range: Vector2, step := 0.1) -> float:
	var total := 0
	var hit := 0
	var z := z_range.x + step * 0.5
	while z < z_range.y:
		var x := x_range.x + step * 0.5
		while x < x_range.y:
			total += 1
			if _covered(rects, Vector2(x, z)):
				hit += 1
			x += step
		z += step
	return float(hit) / float(maxi(total, 1))


func run() -> void:
	var path := str(ProjectSettings.get_setting("application/run/main_scene", "res://scenes/main.tscn"))
	var main: Node = (load(path) as PackedScene).instantiate()
	root.add_child(main)
	main._autosave_on = false
	for i in 40:
		await process_frame

	print("=== 1. 结构登记 ===")
	var site: Node3D = main.get_node_or_null("World/SeaStructures/coffehouse")
	_check(site != null, "World/SeaStructures/coffehouse 存在")
	if site == null:
		print("[verify-cfh-main] checks=%d errors=%d" % [checks, errors])
		quit(1)
		return
	_check(str(site.zone_id) == "coffehouse", "zone_id = %s" % str(site.zone_id))
	_check(main._zone_nodes.has("coffehouse"), "已登记进 _zone_nodes（%d 个区块）" % main._zone_nodes.size())
	_check(site.is_visible_in_tree(), "默认最小范围下可见（未被 _apply_play_scope 隐藏）")
	_check(site.process_mode != Node.PROCESS_MODE_DISABLED, "process_mode 未被禁用")
	_check(str(site.asset_id) == "SEA-SCENE-CFH", "asset_id = %s" % str(site.asset_id))
	_check(str(site.water_layer) == "amphibious" and str(site.water_layer_role) == "entity",
		"水层 %s / %s" % [str(site.water_layer), str(site.water_layer_role)])

	print("=== 2. 世界摆位 ===")
	var pos := site.global_position
	print("  global_position = (%.4f, %.4f, %.4f)" % [pos.x, pos.y, pos.z])
	_check(pos.distance_to(LEDGER_POS) <= POS_TOL, "与摆位台账一致（容差 %.2f m）" % POS_TOL)
	_check(absf(pos.y - WATER_Y) < 0.001, "Y 等于水面 %.2f（局部原点 y=0 即水面）" % WATER_Y)
	var scale := site.global_transform.basis.get_scale()
	_check(absf(scale.x - 1.0) < 0.001 and absf(scale.y - 1.0) < 0.001 and absf(scale.z - 1.0) < 0.001,
		"无缩放 (%.4f, %.4f, %.4f)" % [scale.x, scale.y, scale.z])

	var own := _xz_bounds(site)
	print("  世界占地 x %.2f..%.2f  z %.2f..%.2f"
		% [own.position.x, own.end.x, own.position.y, own.end.y])
	var worst_gap := INF
	var worst_name := ""
	for child in main.get_node("World/SeaStructures").get_children():
		if child == site or not (child is Node3D):
			continue
		var other := _xz_bounds(child as Node3D)
		if other.size == Vector2.ZERO:
			continue
		var g := _rect_gap(own, other)
		if g < worst_gap:
			worst_gap = g
			worst_name = str(child.name)
	_check(worst_gap >= MIN_STRUCT_GAP, "离最近既有结构 %s 净空 %.2f m (>= %.1f)"
		% [worst_name, worst_gap, MIN_STRUCT_GAP])

	print("=== 3. 泊位与行走 ===")
	var berth: Node3D = site.landing_point("main")
	_check(berth != null, "landing_point('main') 存在")
	if berth == null:
		print("[verify-cfh-main] checks=%d errors=%d" % [checks, errors])
		quit(1)
		return
	var park := berth.get_node("BoatPark") as Marker3D
	var park_at := park.global_position
	var stand: Vector3 = berth.stand_position()
	print("  stand=(%.3f, %.3f, %.3f)  park=(%.3f, %.3f, %.3f)"
		% [stand.x, stand.y, stand.z, park_at.x, park_at.y, park_at.z])
	_check(absf(park_at.y - WATER_Y) < 0.01, "停船位在水面")
	_check(absf(stand.y - (WATER_Y + 0.35)) < 0.01, "落脚点高出水面 %.3f m" % (stand.y - WATER_Y))

	var boat: Boat = main.boat
	var player: CharacterBody3D = main.player
	var transfer := Transfer.new()
	boat.place_at(park_at, park.global_rotation.y)
	for frame in 4:
		await physics_frame
	_check(transfer.hull_at_berth(boat, berth), "船体进入 DockingArea 触发区")
	_check(boat.hull_clear_at(boat.global_transform), "停船位船体不与任何结构相交")
	var result := transfer.inspect(boat, player, berth, true, true)
	_check(result.has("point"), "靠泊交接成功 " + str(result))
	if result.has("point"):
		main.actor_controller.restore_pose({"mode": 0,
			"player": [result.point.x, result.point.y, result.point.z]})
		for frame in 3:
			await physics_frame
		var boarding := transfer.inspect(boat, player, berth, false, true)
		_check(boarding.has("point"), "站在踏台上能上船 " + str(boarding))
		main.actor_controller.restore_pose({"mode": 1})

	# 导航：从泊位落脚点能走到甲板可达域的最大矩形中心。
	# 目标点 y 必须取 deck.floor_y()（WalkArea 自己的世界站立高度），不能手写：
	# local_surface_height=true 时它是「节点 y + surface_y」，手写局部值会差一个水面高度，
	# native_route 的 ENDPOINT_TOLERANCE=0.25 直接判空。
	var gs: Node3D = site.ground_space
	_check(gs != null, "GroundSpace 已建立")
	var deck: Node3D = site.get_node("WalkAreas/Walk_coffehouse_deck")
	var biggest := Rect2()
	for r: Rect2 in deck.rects:
		if r.get_area() > biggest.get_area():
			biggest = r
	var deck_y: float = deck.floor_y()
	_check(absf(deck_y - (WATER_Y + 0.94)) < 0.01,
		"甲板导航面世界高度 %.3f（= 水面 %.2f + 局部 0.94）" % [deck_y, WATER_Y])
	var goal_local := Vector3(biggest.position.x + biggest.size.x * 0.5, 0.0,
		biggest.position.y + biggest.size.y * 0.5)
	var goal := deck.to_global(Vector3(goal_local.x, deck_y - site.global_position.y, goal_local.z))
	var route: Array = gs.native_route(stand, goal)
	_check(route.size() >= 2, "泊位 -> 甲板可达域 导航路径 %d 点" % route.size())
	if route.size() >= 2:
		var end: Vector3 = route[route.size() - 1]
		_check(Vector2(end.x - goal.x, end.z - goal.z).length() < 0.30,
			"路径终点离目标 %.3f m" % Vector2(end.x - goal.x, end.z - goal.z).length())
	# 船头不可达域：导航必须拒绝，不能规划穿吧台。
	var bow := deck.to_global(Vector3(-4.0, deck_y - site.global_position.y, 0.0))
	var bow_route: Array = gs.native_route(stand, bow)
	_check(bow_route.is_empty(), "船头（不可达域）导航拒绝，points=%d" % bow_route.size())

	print("=== 4. 水面阻挡 ===")
	site.rebuild_blockers(WATER_Y, BAND_HEIGHT)
	var rects: Array = site.water_block_rects
	_check(rects.size() > 0, "世界阻挡矩形 %d 个" % rects.size())
	if rects.is_empty():
		print("[verify-cfh-main] checks=%d errors=%d" % [checks, errors])
		quit(1)
		return
	var origin := Vector2(pos.x, pos.z)
	var local_rects: Array = []
	for r: Rect2 in rects:
		local_rects.append(Rect2(r.position - origin, r.size))
	var hull_ratio := _coverage_ratio(local_rects, HULL_X, HULL_Z)
	_check(hull_ratio >= 0.80, "船壳占地覆盖率 %.1f%% (>= 80%%)" % (hull_ratio * 100.0))
	var protrusion := _coverage_ratio(local_rects, PLATFORM_X, PROTRUSION_Z)
	_check(protrusion >= 0.90, "踏台伸出段覆盖率 %.1f%% (>= 90%%)" % (protrusion * 100.0))
	_check(not _covered(rects, Vector2(park_at.x, park_at.z)), "停船位不在阻挡内")
	var approach_clear := true
	for step in range(1, 13):
		if _covered(rects, Vector2(park_at.x, park_at.z + 0.5 * float(step))):
			approach_clear = false
			break
	_check(approach_clear, "停船位外侧 6 m 直线进场无阻挡")

	# 阻挡已并进主场景的岸线形状集合（船开不进来）。
	var shapes: Array = main._water_shapes()
	var in_shore := false
	for s: Dictionary in shapes:
		var hx := float(s["hx"])
		var hz := float(s["hz"])
		var rect := Rect2(Vector2(float(s["x"]) - hx, float(s["z"]) - hz), Vector2(hx * 2.0, hz * 2.0))
		if rect.intersects(own.grow(-0.5)):
			in_shore = true
			break
	_check(in_shore, "coffehouse 阻挡已并进 _water_shapes（%d 个形状）" % shapes.size())

	root.remove_child(main)
	main.free()
	print("[verify-cfh-main] checks=%d errors=%d" % [checks, errors])
	quit(0 if errors == 0 else 1)
