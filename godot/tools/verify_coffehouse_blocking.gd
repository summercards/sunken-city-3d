extends SceneTree
## 独立组件的水域占用、船体进场与双向泊位交接。

const Verify = preload("res://tools/verify_coffehouse_scene.gd")
const Transfer = preload("res://src/navigation/berth_transfer.gd")
const BlockerSet = preload("res://src/world/blocker_set.gd")
const BAND_HEIGHT := 1.6
var checks := 0
var errors := 0


static func covered(rects: Array, point: Vector3) -> bool:
	for rect: Rect2 in rects:
		if rect.has_point(Vector2(point.x, point.z)):
			return true
	return false


static func footprints(site: Node3D, data: Dictionary) -> Dictionary:
	var hull := Verify.mesh_bounds(Verify.component(site, "hull_shell"), site)
	var dock := Verify.mesh_bounds(Verify.component(site, "boarding_platform"), site)
	if hull.size == Vector3.ZERO or dock.size == Vector3.ZERO or not data.has("dock_outer_z"):
		return {}
	var foot := Verify.ramp_z(data).z
	var hull_xz := Rect2(Vector2(hull.position.x, hull.position.z), Vector2(hull.size.x, hull.size.z))
	# 台面以坡脚到码头边为准；边缘留半格，避免量化把同一次布置判成不同结果。
	var near_z := maxf(hull.end.z, foot) + 0.10
	var outer := float(data["dock_outer_z"])
	var low_dock := Rect2(Vector2(dock.position.x + 0.10, near_z), Vector2(dock.size.x - 0.20, outer - 0.10 - near_z))
	return {"hull": hull_xz, "dock": low_dock, "dock_visual": dock} if low_dock.has_area() else {}


static func coverage(rects: Array, site: Node3D, region: Rect2) -> float:
	var nx := maxi(1, ceili(region.size.x / 0.10))
	var nz := maxi(1, ceili(region.size.y / 0.10))
	var hits := 0
	for i in nx:
		for j in nz:
			var p := region.position + region.size * Vector2((i + 0.5) / nx, (j + 0.5) / nz)
			if covered(rects, site.to_global(Vector3(p.x, 0.0, p.y))):
				hits += 1
	return float(hits) / (nx * nz)


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> bool:
	checks += 1
	print(("  OK   " if ok else "  FAIL ") + message)
	if not ok:
		errors += 1
	return ok


func _run() -> void:
	var data := Verify.layout()
	if not _check(data.has("dock_outer_z") and data.has("dock_center_x") and data.has("platform_top")
			and Verify.has_v002_ramp(data), "读取 v002 码头布局"):
		_finish()
		return
	# 主场景提供正式船与角色；独立实例放在已发布水面包络之外，避免碰到主场景几何。
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main._autosave_on = false
	var site := (load(Verify.SCENE) as PackedScene).instantiate() as Node3D
	var water_y := Boat.WATER_LEVEL
	var far := Vector2.ZERO
	for item: Dictionary in main._water_shapes():
		far.x = maxf(far.x, float(item["x"]) + float(item["hx"]))
		far.y = maxf(far.y, float(item["z"]) + float(item["hz"]))
	site.position = Vector3(far.x + 40.0, water_y, far.y + 40.0)
	root.add_child(site)
	for i in 4:
		await physics_frame
	site.rebuild_blockers(water_y, BAND_HEIGHT)
	var rects: Array = site.water_block_rects
	var regions := footprints(site, data)
	_check(not main.get("_title_active"), "主场景已跳过标题屏")
	if _check(not rects.is_empty() and not regions.is_empty(), "水面阻挡与船壳／踏台的实测范围存在"):
		var hull_ratio := coverage(rects, site, regions.hull)
		var dock_ratio := coverage(rects, site, regions.dock)
		_check(hull_ratio >= 0.80, "船壳包络覆盖率 %.1f%%（≥80%%）" % (100.0 * hull_ratio))
		_check(dock_ratio >= 0.90, "舷外低踏台覆盖率 %.1f%%（≥90%%）" % (100.0 * dock_ratio))
		var dock: AABB = regions.dock_visual
		var center := float(data["dock_center_x"])
		_check(absf(dock.get_center().x - center) <= 0.04 and absf(dock.end.z - float(data.dock_outer_z)) <= 0.04,
			"踏台实体的中心及外沿与布局一致")
		var outside := site.to_global(Vector3(center, 0.0, float(data.dock_outer_z) + 0.60))
		_check(not covered(rects, outside), "踏台外沿之外为开阔水面")
	var underwater := site.get_node_or_null("Visual/UnderwaterVisual") as Node3D
	if _check(underwater != null and underwater.get_meta("visual_only", false), "龙骨在 visual_only 分组内"):
		_excluded(site, underwater, water_y, "水下龙骨")
	_excluded(site, Verify.component(site, "awning"), water_y, "awning")
	_check(Verify.component(site, "pergola_canopy") == null, "按用户要求移除的顶部布幔不在正式场景")
	# roof_slab 也包含落到甲板的承重柱；只独立测试高出阻挡带的屋面网格。
	var roof := Verify.component(site, "roof_slab")
	var roof_meshes := 0
	if roof != null:
		for child in roof.find_children("*", "MeshInstance3D", true, false):
			var mesh := child as MeshInstance3D
			if mesh.mesh != null and (mesh.global_transform * mesh.mesh.get_aabb()).position.y > water_y + BAND_HEIGHT:
				roof_meshes += 1
				_excluded(site, mesh, water_y, String(mesh.name))
	_check(roof_meshes > 0, "屋顶存在高于水面阻挡带的网格")
	await _berth(main, site, data, rects)
	root.remove_child(site)
	site.free()
	root.remove_child(main)
	main.free()
	_finish()


func _excluded(site: Node3D, node: Node3D, water_y: float, label: String) -> void:
	if not _check(node != null, label + " 有可测分组"):
		return
	# 单独派生该组；投影与船壳重叠时，直接查总阻挡无法证明它没贡献。
	var probe := BlockerSet.new()
	site.add_child(probe)
	probe.target_path = probe.get_path_to(node)
	probe.rebuild(water_y, BAND_HEIGHT)
	_check(probe.derived_tris == 0 and probe.rects_world.is_empty(), label + " 不产生水面阻挡")
	probe.free()


func _berth(main: Node, site: Node3D, data: Dictionary, rects: Array) -> void:
	var landing := site.landing_point("main") as Node3D
	if not _check(landing != null, "找到主泊位"):
		return
	var park := landing.get_node_or_null("BoatPark") as Marker3D
	var edge := landing.get_node_or_null("DockEdge") as Marker3D
	if not _check(park != null and edge != null and edge.get_node_or_null("DockingArea") is Area3D,
			"BoatPark、DockEdge、DockingArea 齐全"):
		return
	var stand := landing.global_position
	var shore := site.to_local(stand)
	var dock_edge := site.to_local(edge.global_position)
	var park_at := site.to_local(park.global_position)
	_check(absf(shore.y - float(data.platform_top)) <= 0.02 and absf(park_at.y) <= 0.01,
		"落脚点在踏台，停船点在水线")
	_check(park_at.z > dock_edge.z and dock_edge.z > shore.z and park_at.z - shore.z >= 2.0
		and absf(dock_edge.z - float(data.dock_outer_z)) <= 0.12, "沿 +Z 依次为落脚点、踏台边、停船位")
	var outward := park.global_position - edge.global_position
	outward.y = 0.0
	outward = outward.normalized()
	var clear := true
	for i in 13:
		clear = clear and not covered(rects, park.global_position + outward * (i * 0.50))
	_check(clear, "停船位及外侧 6 m 不被水面阻挡")
	var boat: Boat = main.boat
	var player: CharacterBody3D = main.player
	var transfer := Transfer.new()
	boat.place_at(park.global_position, park.global_rotation.y)
	for i in 4:
		await physics_frame
	_check(transfer.hull_at_berth(boat, landing), "正式船体触发 DockingArea")
	_check(boat.hull_clear_at(boat.global_transform), "停船位船体净空")
	var approach := boat.global_transform.translated(outward * 6.0)
	_check(boat.hull_clear_at(approach) and not boat.test_move(approach, -outward * 6.0), "完整船体可沿直线进场")
	var result := transfer.inspect(boat, player, landing, true, true)
	if _check(result.has("point"), "靠泊交接成功 " + str(result)):
		var at: Vector3 = result.point
		main.actor_controller.restore_pose({"mode": 0, "player": [at.x, at.y, at.z]})
		for i in 3:
			await physics_frame
		_check(transfer.inspect(boat, player, landing, false, true).has("point"), "站在踏台可返船")
		main.actor_controller.restore_pose({"mode": 1})
	boat.place_at(park.global_position + outward * 20.0, park.global_rotation.y)
	for i in 3:
		await physics_frame
	_check(not transfer.hull_at_berth(boat, landing) and not transfer.inspect(boat, player, landing, true, true).has("point"),
		"远离后泊位不触发且拒绝交接")


func _finish() -> void:
	print("[verify-cfh-blocking] checks=%d errors=%d" % [checks, errors])
	quit(0 if errors == 0 else 1)
