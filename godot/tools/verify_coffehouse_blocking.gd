extends SceneTree
## coffehouse 水面阻挡与泊位几何专项验收（只读，不改场景、不写存档）。
##
## 两件事：
##   A. 水面阻挡 —— 独立实例化 coffehouse.tscn，按主场景水面 1.12 派生 BlockerSet，
##      核对：船壳占地被覆盖、**登船踏台伸出舷墙那一段被覆盖**、
##      水下龙骨（keel，visual_only）不产生阻挡、屋顶与顶棚（高出水线带）不产生阻挡。
##   B. 泊位几何 —— 用正式小船 + berth_transfer.inspect 走一遍：
##      BoatPark 在开阔水面、DockingArea 能被船体触发、交接成功、
##      远离时拒绝、站在踏台上能上船。
##
## 用法：
##   /Applications/Godot.app/Contents/MacOS/Godot --headless --path godot \
##       --script res://tools/verify_coffehouse_blocking.gd

const SCENE := "res://scenes/facilities/coffehouse.tscn"
const Transfer = preload("res://src/navigation/berth_transfer.gd")
const WATER_Y := 1.12
const BAND_HEIGHT := 1.6

## 局部坐标（Godot）下的实测包络，来自 asset_manifest.json bounds + layout origin。
const HULL_X := Vector2(-4.77, 4.82)
const HULL_Z := Vector2(-2.20, 2.20)
## 踏台伸出舷墙的一段：局部 z 2.20..3.44，x 0.45..2.25。
const PLATFORM_X := Vector2(0.45, 2.25)
const PLATFORM_OUTER_Z := 3.44
## 船壳外沿之外、踏台外沿之内 —— 这条带必须被阻挡。
const PROTRUSION_Z := Vector2(2.30, 3.30)
## 高出水线带顶（局部 y = 1.6）的屋顶范围，不该产生阻挡。
const ROOF_X := Vector2(-2.30, 4.50)
const ROOF_Z := Vector2(-1.95, 0.95)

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
	var packed: PackedScene = load(SCENE)
	if packed == null:
		push_error("无法加载 " + SCENE)
		quit(2)
		return
	var site: Node3D = packed.instantiate()
	## 关键 1：coffehouse 的**局部原点 y=0 就是水面**（Blender z=0 为水面），
	## 所以摆进主场景时节点 y 必须等于 WATER_LEVEL。放在 y=0 会让 BlockerSet 的
	## 水线带 [water-0.05, water+1.6] 整体错位 1.12 m，甲板（局部 y 0.70..0.94）
	## 会整块落在带下方被漏掉。
	## 关键 2：x/z 放到远海空域（1000, 1000）。放原点会与家园 Zone1 的 HullContact
	## 重叠，船体净空量的就不是 coffehouse 自己的几何。
	site.position = Vector3(1000.0, WATER_Y, 1000.0)
	root.add_child(site)
	for i in 10:
		await process_frame

	print("=== A. 水面阻挡（water_y=%.2f, band=%.2f） ===" % [WATER_Y, BAND_HEIGHT])
	site.rebuild_blockers(WATER_Y, BAND_HEIGHT)
	var rects: Array = site.water_block_rects
	_check(rects.size() > 0, "Blockers 派生出 %d 个矩形" % rects.size())
	if rects.is_empty():
		print("[verify-cfh-blocking] checks=%d errors=%d" % [checks, errors])
		quit(1)
		return
	var bounds := Rect2()
	for r: Rect2 in rects:
		bounds = r if bounds.size == Vector2.ZERO else bounds.merge(r)
	# rects 是**世界**坐标（BlockerSet 用 global_transform 派生）；site 放在 (1000, 1.12, 1000)，
	# 所以先换回局部坐标再与下面的局部包络常量比较。
	var origin := Vector2(site.position.x, site.position.z)
	print("  派生包络 local x %.2f..%.2f  z %.2f..%.2f"
		% [bounds.position.x - origin.x, bounds.end.x - origin.x,
			bounds.position.y - origin.y, bounds.end.y - origin.y])
	var local_rects: Array = []
	for r: Rect2 in rects:
		local_rects.append(Rect2(r.position - origin, r.size))

	# A1 船壳占地被覆盖（船头尖削，按 80% 覆盖率判，不要求 100%）。
	var hull_ratio := _coverage_ratio(local_rects, HULL_X, HULL_Z)
	_check(hull_ratio >= 0.80, "船壳占地覆盖率 %.1f%% (>= 80%%)" % (hull_ratio * 100.0))

	# A2 登船踏台伸出舷墙那一段必须被覆盖 —— 这是本次修复的目标。
	#    判据按 BlockerSet 的 cell=0.2 量化：踏台外沿局部 z=3.44，栅格边界在 3.40，
	#    所以最外 0.04 m 那一薄条必然落在栅格外 —— 阈值取 90%，
	#    剩下 10% 就是这条量化边，不是漏挡。
	var protrusion := _coverage_ratio(local_rects, PLATFORM_X, PROTRUSION_Z)
	_check(protrusion >= 0.90, "踏台伸出段（z %.2f..%.2f）覆盖率 %.1f%% (>= 90%%，cell=0.2 量化)"
		% [PROTRUSION_Z.x, PROTRUSION_Z.y, protrusion * 100.0])

	# A3 踏台外沿之外是开阔水面，不该有阻挡。
	var outside := Vector2(PLATFORM_X.x + 0.9, PLATFORM_OUTER_Z + 0.6)
	_check(not _covered(local_rects, outside), "踏台外沿之外 (%.2f, %.2f) 是开阔水面" % [outside.x, outside.y])

	# A4 水下龙骨（keel 在 UnderwaterVisual，标 visual_only）不产生水面阻挡。
	#    龙骨局部 z -1.31..1.31 完全在船壳 z -2.20..2.20 之内，无法用「有无阻挡」
	#    区分；改用派生统计：UnderwaterVisual 子树不该被扫到。
	var keel: Node = site.get_node_or_null("Visual/UnderwaterVisual")
	_check(keel != null and keel.get_meta("visual_only", false),
		"keel 所在 UnderwaterVisual 标了 visual_only（BlockerSet._scan 会跳过）")

	# A5 屋顶/顶棚高出水线带顶（局部 y > 1.6），不该在船壳外产生阻挡。
	#    船壳外、屋顶投影内、且不在踏台处的点：屋顶悬挑 x -2.38..-2.30 在船壳内，
	#    所以这里取船壳 z 范围之外的屋顶投影点。
	var roof_outside := Vector2(ROOF_X.x + 0.2, HULL_Z.y + 0.3)
	_check(not _covered(local_rects, roof_outside),
		"屋顶投影在船壳外 (%.2f, %.2f) 无悬空阻挡" % [roof_outside.x, roof_outside.y])

	print("=== B. 泊位几何 ===")
	var berth: Node3D = site.landing_point("main")
	_check(berth != null, "landing_point('main') 存在")
	if berth == null:
		print("[verify-cfh-blocking] checks=%d errors=%d" % [checks, errors])
		quit(1)
		return
	var park := berth.get_node("BoatPark") as Marker3D
	var edge := berth.get_node("DockEdge") as Marker3D
	var trigger := berth.get_node("DockEdge/DockingArea") as Area3D
	_check(park != null and edge != null and trigger != null, "BoatPark / DockEdge / DockingArea 齐全")

	var stand: Vector3 = berth.stand_position()
	var park_at: Vector3 = park.global_position
	var edge_at: Vector3 = edge.global_position
	print("  stand=(%.3f, %.3f, %.3f)  park=(%.3f, %.3f, %.3f)  edge=(%.3f, %.3f, %.3f)"
		% [stand.x, stand.y, stand.z, park_at.x, park_at.y, park_at.z, edge_at.x, edge_at.y, edge_at.z])
	_check(absf(stand.y - (WATER_Y + 0.35)) < 0.01, "落脚点高出水面 %.3f m（规范 0.30±0.03 的延伸：踏台面 0.35）"
		% (stand.y - WATER_Y))
	_check(absf(park_at.y - WATER_Y) < 0.01, "停船位在水面（%.3f）" % park_at.y)
	_check(park_at.z > edge_at.z and edge_at.z > stand.z, "泊位沿 +Z 依次为 落脚点 < 码头边 < 停船位")
	_check(park_at.z - stand.z >= 2.0, "停船位离落脚点 %.2f m（>= 2.0，船体半长）" % (park_at.z - stand.z))

	# B2 停船位不在阻挡里，且外侧 6 m 直线进场无阻挡（世界坐标，rects 本身是世界矩形）。
	_check(not _covered(rects, Vector2(park_at.x, park_at.z)), "停船位不在水面阻挡内")
	var approach_clear := true
	for step in range(1, 13):
		if _covered(rects, Vector2(park_at.x, park_at.z + 0.5 * float(step))):
			approach_clear = false
			break
	_check(approach_clear, "停船位外侧 6 m 直线进场无阻挡")

	# B3 正式小船 + 真实交接。
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	var main: Node = main_scene.instantiate()
	root.add_child(main)
	main._autosave_on = false
	for i in 30:
		await process_frame
	var boat: Boat = main.boat
	var player: CharacterBody3D = main.player
	var transfer := Transfer.new()

	boat.place_at(park_at, park.global_rotation.y)
	for frame in 4:
		await physics_frame
	_check(transfer.hull_at_berth(boat, berth), "船体进入 DockingArea 触发区")
	_check(boat.hull_clear_at(boat.global_transform), "停船位船体不与结构相交")
	var outward: Vector3 = boat.global_position - stand
	outward.y = 0.0
	outward = outward.normalized()
	var contact := KinematicCollision3D.new()
	_check(boat.hull_clear_at(boat.global_transform.translated(outward * 6.0))
		and not boat.test_move(boat.global_transform.translated(outward * 6.0), -outward * 6.0, contact),
		"外侧 6 m 直线进场不碰结构")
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

	boat.place_at(park_at + Vector3(0, 0, 20), park.global_rotation.y)
	for frame in 3:
		await physics_frame
	_check(not transfer.hull_at_berth(boat, berth), "远离 20 m 时不触发")

	root.remove_child(main)
	main.free()
	root.remove_child(site)
	site.free()
	print("[verify-cfh-blocking] checks=%d errors=%d" % [checks, errors])
	quit(0 if errors == 0 else 1)
