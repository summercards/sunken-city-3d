extends SceneTree
## 在正式 main.tscn 中验证登记、摆位、泊位、导航及实际发布的水面阻挡。

const Verify = preload("res://tools/verify_coffehouse_scene.gd")
const Blocking = preload("res://tools/verify_coffehouse_blocking.gd")
const Transfer = preload("res://src/navigation/berth_transfer.gd")
const SITE := "World/SeaStructures/coffehouse"
const ZONES := "res://assets/data/zones.json"
const MIN_STRUCT_GAP := 3.0
const POS_TOL := 0.01
var checks := 0
var errors := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> bool:
	checks += 1
	print(("  OK   " if ok else "  FAIL ") + message)
	if not ok:
		errors += 1
	return ok


func _rect_gap(a: Rect2, b: Rect2) -> float:
	var dx := maxf(maxf(a.position.x - b.end.x, b.position.x - a.end.x), 0.0)
	var dz := maxf(maxf(a.position.y - b.end.y, b.position.y - a.end.y), 0.0)
	if dx == 0.0 and dz == 0.0:
		return -minf(minf(a.end.x - b.position.x, b.end.x - a.position.x),
			minf(a.end.y - b.position.y, b.end.y - a.position.y))
	return Vector2(dx, dz).length()


func _footprint(node: Node3D, world: Node3D) -> Rect2:
	var box := Verify.mesh_bounds(node, world)
	return Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z))


func _ledger() -> Dictionary:
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(ZONES))
	if value is Array:
		for row: Dictionary in value:
			if row.get("id") == "coffehouse":
				return row
	return {}


func _run() -> void:
	var data := Verify.layout()
	if not _check(data.has("deck_top") and data.has("platform_top") and Verify.has_v002_ramp(data), "读取 v002 布局"):
		_finish()
		return
	var path := str(ProjectSettings.get_setting("application/run/main_scene"))
	var main := (load(path) as PackedScene).instantiate()
	# Capture the authored transform before any runtime registration. Creating a
	# second inactive Main would allocate unrelated services and leak them at exit.
	var authored_site := main.get_node_or_null(SITE) as Node3D
	if not _check(authored_site != null, "正式场景中有咖啡屋实例"):
		main.free()
		_finish()
		return
	var authored_transform := authored_site.transform
	root.add_child(main)
	main._autosave_on = false
	for i in 4:
		await physics_frame
	_check(not main.get("_title_active"), "跳过标题屏并从新开局验证")
	var site := main.get_node_or_null(SITE) as Node3D
	if _check(site != null, "主场景绑定 " + SITE):
		_placement(main, site, authored_transform)
		var landing := site.landing_point("main") as Node3D
		if _check(landing != null, "找到主泊位"):
			await _berth(main, landing, site, data)
			_navigation(site, landing.global_position, data)
			_water(main, site, landing, data)
	root.remove_child(main)
	main.free()
	_finish()


func _placement(main: Node, site: Node3D, authored_transform: Transform3D) -> void:
	_check(site.get("zone_id") == "coffehouse" and main._zone_nodes.get("coffehouse") == site, "主场景登记正确实例")
	_check(site.is_visible_in_tree() and site.process_mode != Node.PROCESS_MODE_DISABLED, "默认游玩范围可见且启用")
	_check(site.get("asset_id") == "SEA-SCENE-CFH" and site.get_meta("asset_version", "") == "v003"
		and site.get_meta("layout_version", "") == "v002"
		and site.get("water_layer") == "amphibious" and site.get("water_layer_role") == "entity", "v003 资产、原布局及水层身份")
	var record := _ledger()
	_check(record.get("scene_binding") == SITE, "zones.json 区块绑定不变；origin 仅作参考")
	# Main 中手摆 transform 才是实际位置真值。核对运行态没有偷偷移动它，
	# 初放参考位与实摆的差异单独由 check_placed_positions.py 检查台账。
	_check(site.transform.is_equal_approx(authored_transform), "运行态保留正式 Main 手摆变换")
	_check(absf(site.global_position.y - Boat.WATER_LEVEL) <= 0.001, "本次可停靠状态下局部原点在海面")
	var own := _footprint(site.get_node("Visual") as Node3D, main as Node3D)
	_check(own.has_area(), "扩大后的实际美术包络非空")
	var worst_gap := INF
	var worst_name := ""
	for child in site.get_parent().get_children():
		if child == site or not child is Node3D:
			continue
		var other := _footprint(child as Node3D, main as Node3D)
		if not other.has_area():
			continue
		var gap := _rect_gap(own, other)
		if gap < MIN_STRUCT_GAP:
			# The union box of an entire street includes empty water between its
			# buildings. Keep the same 3 m clearance against every visible mesh.
			var parts: Array[Node] = child.find_children("*", "MeshInstance3D", true, false)
			if child is MeshInstance3D: parts.append(child)
			var nearest := INF
			for part: MeshInstance3D in parts:
				if not part.is_visible_in_tree() or part.mesh == null: continue
				var bounds: AABB = (main.global_transform.affine_inverse() * part.global_transform) * part.mesh.get_aabb()
				var footprint := Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))
				nearest = minf(nearest, _rect_gap(own, footprint))
			if is_finite(nearest): gap = nearest
		if gap < worst_gap:
			worst_gap = gap
			worst_name = String(child.name)
	_check(worst_gap >= MIN_STRUCT_GAP, "离最近既有海上结构 %s 净空 %.2f m" % [worst_name, worst_gap])


func _berth(main: Node, landing: Node3D, site: Node3D, data: Dictionary) -> void:
	var park := landing.get_node_or_null("BoatPark") as Marker3D
	if not _check(park != null, "实际 BoatPark 存在"):
		return
	_check(absf(park.global_position.y - Boat.WATER_LEVEL) <= 0.01
		and absf(site.to_local(landing.global_position).y - float(data.platform_top)) <= 0.02,
		"停船位在水面，落脚点在低踏台")
	var boat: Boat = main.boat
	var player: CharacterBody3D = main.player
	boat.place_at(park.global_position, park.global_rotation.y)
	for i in 4:
		await physics_frame
	var transfer := Transfer.new()
	_check(transfer.hull_at_berth(boat, landing) and boat.hull_clear_at(boat.global_transform), "主场景船体触发泊位且有净空")
	var result := transfer.inspect(boat, player, landing, true, true)
	if _check(result.has("point"), "主场景靠泊交接成功 " + str(result)):
		var point: Vector3 = result.point
		main.actor_controller.restore_pose({"mode": 0, "player": [point.x, point.y, point.z]})
		for i in 4:
			await physics_frame
		_check(transfer.inspect(boat, player, landing, false, true).has("point"), "实际踏台可返船")
		main.actor_controller.restore_pose({"mode": 1})


func _navigation(site: Node3D, stand: Vector3, data: Dictionary) -> void:
	var ground: Node3D = site.ground_space
	var deck := site.get_node_or_null(Verify.DECK) as Node3D
	if not _check(ground != null and deck != null, "主场景 GroundSpace 和甲板存在"):
		return
	var top := float(data.deck_top)
	_check(absf(float(deck.floor_y()) - site.to_global(Vector3.UP * top).y) <= 0.02, "甲板导航面符合布局的世界高度")
	var biggest := Rect2()
	for rect: Rect2 in deck.rects:
		if rect.get_area() > biggest.get_area():
			biggest = rect
	_check(biggest.has_area() and Verify.connected(ground, stand, Verify.deck_point(deck, biggest.get_center())), "泊位经坡道通到甲板")
	for stool: String in Verify.STOOLS:
		var marker := site.get_node_or_null("Visual/Furnishings/" + stool + "/Stand") as Marker3D
		_check(marker != null and Verify.connected(ground, stand, marker.global_position)
			and Verify.connected(ground, marker.global_position, stand), stool + " 主场景 Stand 可双向导航")
	var bedroom := Verify.bedroom_point(site, top)
	_check(bedroom.is_finite() and ground.native_route(stand, bedroom).is_empty(), "主场景拒绝从泊位导航进入封闭卧室")


# The upper flare can sit above the boat after the site is scaled. Measure the
# visible hull intersecting the actual world-space contact band, independently
# of BlockerSet. Return a local box for the same 10 cm coverage sampler.
func _contact_bounds(site: Node3D) -> Rect2:
	var hull := Verify.component(site, "hull_shell")
	var bounds := Rect2()
	var have_point := false
	var low := Plane(Vector3.DOWN, -Boat.WATER_LEVEL)
	var high := Plane(Vector3.UP, Boat.WATER_LEVEL + Blocking.BAND_HEIGHT)
	for part: MeshInstance3D in hull.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or not part.is_visible_in_tree(): continue
		var faces := part.global_transform * part.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var section := Geometry3D.clip_polygon(faces.slice(i, i+3), low)
			if section.size() < 3: continue
			for vertex in Geometry3D.clip_polygon(section, high):
				var p := site.to_local(vertex)
				var xz := Vector2(p.x, p.z)
				bounds = bounds.expand(xz) if have_point else Rect2(xz, Vector2.ZERO)
				have_point = true
	return bounds


func _water(main: Node, site: Node3D, landing: Node3D, data: Dictionary) -> void:
	# 读取主场景已经发布的形状；不手动重算以免掩盖主场景漏登记。
	var shapes: Array = main._water_shapes()
	var rects: Array = site.water_block_rects
	var regions := Blocking.footprints(site, data)
	if _check(not rects.is_empty() and not regions.is_empty(), "主场景生成了本设施水面阻挡"):
		var contact := _contact_bounds(site)
		var hull_ratio := Blocking.coverage(rects, site, contact) if contact.has_area() else 0.0
		var dock_ratio := Blocking.coverage(rects, site, regions.dock)
		print("  船壳全高包络覆盖 %.1f%%；世界船高带包络 %s" % [100.0 * Blocking.coverage(rects, site, regions.hull), contact])
		_check(hull_ratio >= 0.80 and dock_ratio >= 0.90, "船高带内船壳／低踏台覆盖率分别为 %.1f%%／%.1f%%" % [100.0 * hull_ratio, 100.0 * dock_ratio])
		var dock: Rect2 = regions.dock
		var center := dock.get_center()
		var point := site.to_global(Vector3(center.x, 0.0, center.y))
		_check(not main.navigation.is_geometric_water(point.x, point.z), "低踏台伸出段确实并入主场景水域导航")
		var published: Array[Rect2] = []
		for shape: Dictionary in shapes:
			if not shape.get("round", false):
				var half := Vector2(float(shape["hx"]), float(shape["hz"]))
				published.append(Rect2(Vector2(float(shape["x"]), float(shape["z"])) - half, half * 2.0))
		var missing := 0
		for rect: Rect2 in rects:
			if not published.any(func(candidate: Rect2) -> bool: return rect.is_equal_approx(candidate)):
				missing += 1
		_check(missing == 0, "实际设施阻挡矩形已并入 _water_shapes（缺失 %d）" % missing)
	var park := landing.get_node_or_null("BoatPark") as Marker3D
	var edge := landing.get_node_or_null("DockEdge") as Marker3D
	if not _check(park != null and edge != null, "进场路线有停船位和码头边挂点"):
		return
	var direction := park.global_position - edge.global_position
	direction.y = 0.0
	direction = direction.normalized()
	var clear := true
	for i in 13:
		var point := park.global_position + direction * (i * 0.50)
		clear = clear and main.navigation.is_geometric_water(point.x, point.z)
	_check(clear, "主场景水域含其它结构及岸线：停船位与外侧 6 m 直线进场均畅通")
	var boat: Boat = main.boat
	var approach := boat.global_transform.translated(direction * 6.0)
	_check(boat.hull_clear_at(approach) and not boat.test_move(approach, -direction * 6.0), "正式船体沿实际进场水道无实体碰撞")


func _finish() -> void:
	print("[verify-cfh-main] checks=%d errors=%d" % [checks, errors])
	quit(0 if errors == 0 else 1)
