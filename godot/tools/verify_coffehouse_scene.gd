extends SceneTree
## 组件级验收：用布局作预期，用实际碰撞、导航和挂点作实测。

const SCENE := "res://scenes/facilities/coffehouse.tscn"
const LAYOUT := "res://scenes/components/surface_collision/coffehouse_layout.json"
const DECK := "WalkAreas/Walk_coffehouse_deck"
const PLATFORM := "WalkAreas/Walk_coffehouse_platform"
const RAMP := "WalkAreas/Walk_coffehouse_ramp"
const LANDING := PLATFORM + "/Landing_main"
const STOOLS := ["bar_stool_025", "bar_stool_026", "bar_stool_027", "bar_stool_028"]
const Body = preload("res://src/avatar/avatar_dimensions.gd")
const Breeze = preload("res://src/ambient/coffehouse_breeze.gd")
const MOTOR_SCENE_GROUND := 8192
const HULL_LAYER := 4096
const FLOOR_COS := 0.6691 # CharacterMotor 的 48°
const SUPPORT_TOL := 0.05
const GEOM_TOL := 0.025

var _errors: PackedStringArray = []
var _checks := 0
var _layout: Dictionary


static func layout() -> Dictionary:
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	return value if value is Dictionary else {}


static func vec3(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


## 分析器用 -y_* 表示 Godot 的走向；允许布局直接发布明确的 Godot Z 字段。
static func ramp_z(data: Dictionary) -> Vector3:
	var r: Dictionary = data.get("ramp", {})
	if r.has("y_top") and r.has("y_flat") and r.has("y_foot"):
		return Vector3(-float(r["y_top"]), -float(r["y_flat"]), -float(r["y_foot"]))
	if r.has("z_flat"):
		return Vector3(float(r.get("z_top", INF)), float(r["z_flat"]), float(r.get("z_foot", INF)))
	return Vector3(float(r.get("top_z", INF)), float(r.get("flat_end_z", INF)), float(r.get("foot_z", INF)))


static func has_v002_ramp(data: Dictionary) -> bool:
	return data.get("ramp", {}).has("physical_x") and ramp_z(data).is_finite()


static func component(site: Node3D, prefix: String) -> Node3D:
	var visual := site.get_node_or_null("Visual")
	if visual == null:
		return null
	for group in visual.get_children():
		for node in group.get_children():
			if String(node.name).begins_with(prefix + "_"):
				return node as Node3D
	return null


static func mesh_bounds(node: Node3D, relative_to: Node3D) -> AABB:
	if node == null:
		return AABB()
	var bounds := AABB()
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.push_front(node)
	var inverse := relative_to.global_transform.affine_inverse()
	for child in meshes:
		var mesh := child as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var box: AABB = (inverse * mesh.global_transform) * mesh.mesh.get_aabb()
		bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
	return bounds


static func deck_point(deck: Node3D, center: Vector2) -> Vector3:
	var point := deck.to_global(Vector3(center.x, 0.0, center.y))
	point.y = deck.floor_y()
	return point


static func connected(ground: Node3D, start: Vector3, goal: Vector3) -> bool:
	# native_route 会附加原始目标；先确认目标本身就在声明的行走面上。
	if ground == null or not start.is_finite() or not goal.is_finite():
		return false
	var supported: Vector3 = ground.surface_point(goal, 0.09)
	if not supported.is_finite() or supported.distance_to(goal) > 0.09:
		return false
	var route: Array[Vector3] = ground.native_route(start, goal)
	return route.size() >= 2 and route.back().distance_to(goal) <= 0.02


static func bedroom_point(site: Node3D, deck_top: float) -> Vector3:
	# 取封闭舱壳内部，而不是家具中心，避免只验证床挡路。
	var box := mesh_bounds(component(site, "cabin_shell"), site)
	if box.size == Vector3.ZERO:
		return Vector3.INF
	var center := box.get_center()
	return site.to_global(Vector3(center.x, deck_top, center.z))


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String, detail := "") -> bool:
	_checks += 1
	if not ok:
		_errors.append("%s %s" % [label, detail])
		print("  FAIL %s %s" % [label, detail])
	return ok


func _run() -> void:
	_layout = layout()
	var packed := load(SCENE) as PackedScene
	if _check(packed != null and _layout.has("deck_top") and _layout.has("platform_top")
			and has_v002_ramp(_layout), "读取咖啡屋场景与 v002 碰撞布局", LAYOUT):
		var site := packed.instantiate() as Node3D
		root.add_child(site)
		await physics_frame
		await physics_frame
		_structure(site)
		_walk_areas(site)
		_ramp(site)
		_blocking(site)
		_navigation(site)
		_hull(site)
		await _breeze(site)
		root.remove_child(site)
		site.free()
	for error in _errors:
		print("[verify-cfh] ERROR %s" % error)
	print("[verify-cfh] checks=%d errors=%d" % [_checks, _errors.size()])
	quit(0 if _errors.is_empty() else 1)


func _structure(site: Node3D) -> void:
	_check(site.get_script() != null, "根节点挂脚本")
	_check(site.get("asset_id") == "SEA-SCENE-CFH", "asset_id")
	_check(site.get("water_layer") == "amphibious", "water_layer")
	_check(site.get_meta("asset_version", "") == "v003" and site.get_meta("layout_version", "") == _layout.get("version"),
		"v003 视觉总成保留 v002 物理布局")
	_check(site.transform.is_equal_approx(Transform3D.IDENTITY), "独立装配根保持水线原点且不缩放")
	var count := 0
	for group in ["Structure", "Furnishings", "Plants", "UnderwaterVisual"]:
		var node := site.get_node_or_null("Visual/" + group)
		if _check(node != null, "分组 " + group):
			count += node.get_child_count()
	_check(count == 64, "组件实例数", "%d/64" % count)
	var underwater := site.get_node_or_null("Visual/UnderwaterVisual")
	_check(underwater != null and underwater.get_meta("visual_only", false), "水下组标 visual_only")
	for node_name in ["ActorCollision", "HullContact", "Blockers", "WalkAreas", LANDING,
			LANDING + "/BoatPark", LANDING + "/DockEdge/DockingArea"]:
		_check(site.has_node(node_name), "节点 " + node_name)
	var actor := site.get_node_or_null("ActorCollision") as StaticBody3D
	var hull := site.get_node_or_null("HullContact") as StaticBody3D
	_check(actor != null and actor.collision_layer == MOTOR_SCENE_GROUND, "角色实体层")
	_check(hull != null and hull.collision_layer == HULL_LAYER, "船体接触层")


func _walk_areas(site: Node3D) -> void:
	var space := site.get_world_3d().direct_space_state
	for path in [DECK, PLATFORM]:
		var area := site.get_node_or_null(path) as Node3D
		if not _check(area != null and area.get_script() != null, path + " 挂脚本"):
			continue
		var local_y := float(_layout["deck_top"] if path == DECK else _layout["platform_top"])
		_check(absf(float(area.floor_y()) - site.to_global(Vector3.UP * local_y).y) <= GEOM_TOL,
			path + " 导航面高度")
		_check(area.get("scene_collision") == true and is_zero_approx(float(area.get("body_radius"))),
			path + " 使用实体碰撞及角色中心域")
		var rects: Array = area.get("rects")
		_check(not rects.is_empty(), path + " 有矩形")
		var unsupported := 0
		var blocked := 0
		for rect: Rect2 in rects:
			var point := deck_point(area, rect.get_center())
			if absf(_capsule_rest_y(space, point) - point.y) > SUPPORT_TOL:
				unsupported += 1
			elif _capsule_hits(space, point + Vector3.UP * 0.03):
				blocked += 1
		_check(unsupported == 0 and blocked == 0, path + " 矩形中心有支撑且无实体重叠",
			"rects=%d unsupported=%d blocked=%d" % [rects.size(), unsupported, blocked])


func _ramp(site: Node3D) -> void:
	var ramp := site.get_node_or_null(RAMP) as Node3D
	if not _check(ramp != null, "斜坡 WalkArea 存在"):
		return
	var spec: Dictionary = _layout["ramp"]
	var phys: Array = spec.get("physical_x", [])
	var nav: Array = spec.get("nav_x", spec.get("top_x", []))
	var noses: Array = spec.get("step_noses", [])
	var zs := ramp_z(_layout)
	var top := float(_layout["deck_top"])
	var foot := float(_layout["platform_top"])
	if not _check(phys.size() == 2 and nav.size() == 2 and zs.x < zs.y and zs.y < zs.z and top > foot,
			"斜坡布局有有效宽度及顶／平段／坡脚"):
		return
	_check(phys[0] < nav[0] and nav[1] < phys[1], "导航宽度严格收于实体宽度")
	_check(noses.size() == 6, "六道踏步鼻线", str(noses.size()))
	var tris: PackedVector3Array = ramp.surface_faces()
	_check(tris.size() == 12, "导航为四个三角形：平段＋连续坡面", str(tris.size()))
	_check(ramp.get("scene_collision") == true and is_zero_approx(float(ramp.get("body_radius"))),
		"斜坡使用实体碰撞及角色中心域")
	if not tris.is_empty():
		var box := AABB(site.to_local(tris[0]), Vector3.ZERO)
		for vertex in tris:
			var p := site.to_local(vertex)
			box = box.expand(p)
			_check(absf(p.y - _ramp_y(zs, top, foot, p.z)) <= GEOM_TOL, "导航斜坡顶点贴合声明", str(p))
		_check(absf(box.position.x - float(nav[0])) <= GEOM_TOL and absf(box.end.x - float(nav[1])) <= GEOM_TOL
			and absf(box.position.z - zs.x) <= GEOM_TOL and absf(box.end.z - zs.z) <= GEOM_TOL,
			"导航坡面宽度及首尾与布局一致", str(box))
	var center := (float(phys[0]) + float(phys[1])) * 0.5
	for i in range(21):
		var z := lerpf(zs.x, zs.z, float(i) / 20.0)
		_check_ramp_ray(site, center, z, _ramp_y(zs, top, foot, z), top)
	# 中线以外也要有同一物理坡面：在两边的物理宽度内、导航宽度外取样。
	var mid_z := (zs.y + zs.z) * 0.5
	var mid_y := _ramp_y(zs, top, foot, mid_z)
	for x in [(float(phys[0]) + float(nav[0])) * 0.5, (float(phys[1]) + float(nav[1])) * 0.5]:
		_check_ramp_ray(site, x, mid_z, mid_y, top)
	for nose: Array in noses:
		var z := float(nose[0])
		var hit := _down_ray(site, center, z, top)
		_check(not hit.is_empty() and site.to_local(hit.position).y >= float(nose[1]) - GEOM_TOL,
			"坡面不低于踏步鼻线", str(nose))
	var point := site.to_global(Vector3(center, mid_y, mid_z))
	var rest := _capsule_rest_y(site.get_world_3d().direct_space_state, point, 0.30)
	_check(absf(rest - point.y) <= 0.12, "坡面中点胶囊站得住", "rest=%.3f want=%.3f" % [rest, point.y])


func _ramp_y(zs: Vector3, top: float, foot: float, z: float) -> float:
	return lerpf(top, foot, clampf(inverse_lerp(zs.y, zs.z, z), 0.0, 1.0))


func _down_ray(site: Node3D, x: float, z: float, top: float) -> Dictionary:
	return _ray(site, Vector3(x, top + 0.30, z), Vector3(x, -0.1, z), MOTOR_SCENE_GROUND)


func _check_ramp_ray(site: Node3D, x: float, z: float, y: float, top: float) -> void:
	var hit := _down_ray(site, x, z, top)
	_check(not hit.is_empty() and absf(site.to_local(hit.position).y - y) <= GEOM_TOL
		and (hit.normal as Vector3).dot(site.global_basis.y.normalized()) >= FLOOR_COS,
		"实体坡高、连续性及可走法线", "x=%.3f z=%.3f y=%.3f hit=%s" % [x, z, y, hit.get("position")])


func _blocking(site: Node3D) -> void:
	var space := site.get_world_3d().direct_space_state
	var top := float(_layout["deck_top"])
	for prefix in ["bar_counter", "cabin_door", "cabin_front", "back_wall", "bow_rail", "water_purifier"]:
		var box := mesh_bounds(component(site, prefix), site)
		if not _check(box.size != Vector3.ZERO, "组件探针 " + prefix):
			continue
		if prefix == "water_purifier":
			var hull := mesh_bounds(component(site, "hull_shell"), site)
			_check(box.get_center().x > hull.end.x, "净水设备挂在船尾外")
			_check(not _capsule_hits(space, site.to_global(box.get_center())), "船尾外挂点无角色实体")
			continue
		# 门框、窗下和弧形船头护栏的 AABB 中点不一定落在模型上；沿实体横向采样。
		var hit := false
		for ix in range(1, 12):
			for iz in range(1, 10):
				var p := Vector3(lerpf(box.position.x, box.end.x, float(ix) / 12.0), top + 0.03,
					lerpf(box.position.z, box.end.z, float(iz) / 10.0))
				if _capsule_hits(space, site.to_global(p)):
					hit = true
					break
			if hit:
				break
		_check(hit, "角色被组件挡住 " + prefix)


func _navigation(site: Node3D) -> void:
	var landing := site.get_node_or_null(LANDING) as Node3D
	var deck := site.get_node_or_null(DECK) as Node3D
	if not _check(landing != null and deck != null and site.ground_space != null, "泊位与 GroundSpace 已建立"):
		return
	var ground: Node3D = site.ground_space
	var from := landing.global_position
	var top := float(_layout["deck_top"])
	_check(ground.navigation_polygons > 0 and site.walk_areas.size() == 3, "三个 WalkArea 组成非空导航网格")
	_check(absf(site.to_local(from).y - float(_layout["platform_top"])) <= GEOM_TOL, "泊位落脚点在低位踏台")
	var rects: Array = deck.get("rects").duplicate()
	rects.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.get_area() > b.get_area())
	for i in mini(3, rects.size()):
		_check(connected(ground, from, deck_point(deck, rects[i].get_center())), "泊位通向甲板可达矩形 %d" % i)
	var bedroom := bedroom_point(site, top)
	_check(bedroom.is_finite() and ground.native_route(from, bedroom).is_empty(), "封闭卧室不能从泊位导航进入")
	var bench := component(site, "bow_bench")
	if _check(bench != null, "船头长凳存在"):
		var bow_x := site.to_local(bench.global_position).x
		var checked_bow := false
		for rect: Rect2 in rects:
			var point := deck_point(deck, rect.get_center())
			if site.to_local(point).x <= bow_x:
				checked_bow = true
				_check(connected(ground, from, point), "已声明可走的船头能从泊位导航到达", str(point))
		if not checked_bow:
			print("  船头未声明可走矩形，不强制开放或封闭")
	_seats(site, ground, from, top)


func _seats(site: Node3D, ground: Node3D, landing: Vector3, top: float) -> void:
	var expected := {}
	for row: Dictionary in _layout.get("seats", []):
		expected[int(row["index"])] = row
	_check(expected.size() == STOOLS.size(), "布局声明四个独立座位")
	var furnishings := site.get_node("Visual/Furnishings")
	var actual: Array[String] = []
	for child in furnishings.get_children():
		if String(child.name).begins_with("bar_stool_"):
			actual.append(String(child.name))
	actual.sort()
	_check(actual == STOOLS, "吧凳节点名称精确为 025–028", str(actual))
	var space := site.get_world_3d().direct_space_state
	for i in STOOLS.size():
		var name: String = STOOLS[i]
		var seat := furnishings.get_node_or_null(name + "/Seat") as Marker3D
		var stand := furnishings.get_node_or_null(name + "/Stand") as Marker3D
		if not _check(seat != null and stand != null and expected.has(i + 25), name + " 有独立 Seat/Stand 挂点及布局"):
			continue
		var spec: Dictionary = expected[i + 25]
		var feet := stand.global_position
		_check(site.to_local(seat.global_position).distance_to(vec3(spec["seat_local"])) <= GEOM_TOL
			and site.to_local(feet).distance_to(vec3(spec["stand_local"])) <= GEOM_TOL, name + " 挂点落在布局声明处")
		var center := site.to_local(seat.global_position)
		var inward := seat.global_position - feet
		inward.y = 0.0
		_check(inward.length() > Body.BODY_RADIUS and seat.global_basis.z.normalized().dot(inward.normalized()) >= 0.99,
			name + " Stand 与 Seat 分离且坐姿朝向吧台")
		_check(_capsule_hits(space, site.to_global(Vector3(center.x, top + 0.03, center.z))), name + " 凳体确实阻挡站立角色")
		_check(absf(_capsule_rest_y(space, feet) - feet.y) <= SUPPORT_TOL
			and not _capsule_hits(space, feet + Vector3.UP * 0.03), name + " Stand 真实支撑且不重叠")
		_check(connected(ground, landing, feet) and connected(ground, feet, landing), name + " Stand 可双向导航")
	var barista := site.get_node_or_null("BaristaStand") as Marker3D
	var point: Array = _layout.get("barista_local_godot", [])
	if _check(barista != null and point.size() == 3, "BaristaStand 挂点及布局"):
		_check(site.to_local(barista.global_position).distance_to(vec3(point)) <= GEOM_TOL
			and absf(_capsule_rest_y(space, barista.global_position) - barista.global_position.y) <= SUPPORT_TOL
			and not _capsule_hits(space, barista.global_position + Vector3.UP * 0.03), "咖啡师站在正确的甲板点且无穿模")


func _hull(site: Node3D) -> void:
	var box := mesh_bounds(component(site, "hull_shell"), site)
	if not _check(box.size != Vector3.ZERO, "船壳可见几何包络"):
		return
	var center := box.get_center()
	for h in [0.30, 1.20]:
		var to := Vector3(center.x, h, center.z)
		for z in [box.position.z - 0.5, box.end.z + 0.5]:
			_check(not _ray(site, Vector3(center.x, h, z), to, HULL_LAYER).is_empty(), "船中左右舷挡船", "y=%.2f z=%.2f" % [h, z])
	for x in [box.position.x - 0.5, box.end.x + 0.5]:
		_check(not _ray(site, Vector3(x, 0.30, center.z), Vector3(center.x, 0.30, center.z), HULL_LAYER).is_empty(), "船头／船尾挡船", str(x))
	_check(_ray(site, Vector3(center.x, -0.6, box.end.z + 0.5), Vector3(center.x, -0.6, center.z), HULL_LAYER).is_empty(), "水线以下无船体接触")


func _named_mesh(part: Node3D, name_prefix: String) -> MeshInstance3D:
	for child in part.find_children("*", "MeshInstance3D", true, false):
		if String(child.name).replace("_", " ").begins_with(name_prefix):
			return child as MeshInstance3D
	return null


func _breeze(site: Node3D) -> void:
	var breeze := site.get_node_or_null("Visual/Breeze") as Breeze
	if not _check(breeze != null and breeze.is_processing(), "设施自带自动风动，不依赖 Main 插件"):
		return
	breeze.set_process(false)
	breeze.sample_at(0.0, 0.0)
	var site_node: Node3D = site.get_node("Visual")
	var anchors := [site, site.get_node("ActorCollision"), site.get_node("HullContact"), site.get_node(LANDING),
		site.get_node(LANDING + "/BoatPark"), site.get_node("BaristaStand"), component(site, "fender"),
		component(site, "water_purifier"), component(site, "deck_floor"), component(site, "hull_shell")]
	var fixed := []
	for anchor: Node3D in anchors:
		fixed.append(anchor.global_transform)
	var hardware := [
		["Furnishings/lantern_043", "lantern hanger"], ["Furnishings/hanging_cups_038", "cup rail"],
		["Structure/net_bag_024", "net bag hook"], ["Structure/flag_014", "flag hanger"],
		["Structure/awning_012", "awning front bar"], ["Structure/pergola_canopy_018", "pergola canopy tie"],
		["Structure/pergola_frame_017", "pergola top beam"], ["Plants/potted_plant_064", "potted plant pot"],
	]
	for pair: Array in hardware:
		var mesh := _named_mesh(site_node.get_node(pair[0]), pair[1])
		if _check(mesh != null and mesh.get_active_material(0) is StandardMaterial3D, "固定支架使用原材质：" + pair[1]):
			anchors.append(mesh)
			fixed.append(mesh.global_transform)
	var rigid := [
		["Furnishings/lantern_043", "lantern bottom plate", Vector3(0, .756, 0), .045, .145],
		["Furnishings/pendant_lamp_041", "pendant shade", Vector3(0, 1.596, 0), .045, .165],
		["Furnishings/pendant_lamp_042", "pendant shade", Vector3(0, 1.596, 0), .045, .165],
		["Furnishings/pendant_lamp_051", "pendant shade", Vector3(0, 1.2264, 0), .037, .135],
		["Furnishings/hanging_cups_038", "hanging cup 0", Vector3(-.3696, .2688, 0), .010, .042],
		["Furnishings/hanging_cups_038", "hanging cup 1", Vector3(0, .2688, 0), .010, .042],
		["Furnishings/hanging_cups_038", "hanging cup 2", Vector3(.3696, .2688, 0), .010, .042],
		["Structure/net_bag_024", "net bag content", Vector3(7.4592, 1.00048, -1.995), .025, .105],
	]
	var trajectories := []
	for entry: Array in rigid:
		var part := site_node.get_node(entry[0]) as Node3D
		var mesh := _named_mesh(part, entry[1])
		if not _check(mesh != null, "摆动实体：%s/%s" % [entry[0], entry[1]]):
			continue
		breeze.sample_at(0.0, 0.0)
		var tip := mesh.mesh.get_aabb().get_center()
		var start := part.to_local(mesh.to_global(tip))
		var pivot := mesh.to_local(part.to_global(entry[2]))
		var distance := 0.0
		var pivot_error := 0.0
		var track: Array[Vector3] = []
		for frame in 21:
			breeze.sample_at(frame * 0.24)
			var step := part.to_local(mesh.to_global(tip)) - start
			track.append(step)
			distance = maxf(distance, step.length())
			pivot_error = maxf(pivot_error, part.to_local(mesh.to_global(pivot)).distance_to(entry[2]))
		trajectories.append(track)
		_check(pivot_error < 0.0001 and distance >= entry[3] and distance <= entry[4],
			"挂点锁定、下端可见且摆幅受限：%s/%s" % [entry[0], entry[1]], "%.3f m" % distance)
	_check(trajectories.size() == 8 and trajectories[1] != trajectories[2] and trajectories[4] != trajectories[5]
		and trajectories[5] != trajectories[6], "相邻吊灯和吊杯各自错相")
	breeze.sample_at(0.0, 0.0)
	for i in range(1, 4):
		var part := site_node.get_node(rigid[i][0]) as Node3D
		var cord := _named_mesh(part, "pendant cord")
		if _check(cord != null, "吊灯使用实际绳网格：" + String(part.name)):
			var cord_box := mesh_bounds(cord, site)
			_check(cord_box.end.y >= 5.376 and cord_box.end.y < 5.40, "绳端到达屋板底面：" + String(part.name))

	var flex := [
		["Structure/flag_014", "flag cloth"], ["Structure/awning_012", "awning scallop"],
		["Structure/pergola_canopy_018", "pergola canopy sheet 0"], ["Structure/pergola_canopy_018", "pergola canopy sheet 1"],
		["Plants/coffee_bush_056", "coffee trunk"], ["Plants/coffee_bush_057", "coffee trunk"],
		["Plants/coffee_bush_058", "coffee trunk"], ["Plants/coffee_bush_059", "coffee trunk"],
		["Plants/vine_plant_049", "vine stem 0"], ["Plants/vine_plant_063", "vine stem 0"],
		["Plants/potted_plant_064", "potted plant leaf"],
	]
	var material_ids := {}
	for pair: Array in flex:
		var mesh := _named_mesh(site_node.get_node(pair[0]), pair[1])
		var mat := mesh.get_active_material(0) as ShaderMaterial if mesh != null else null
		if not _check(mat != null and mat.shader == Breeze.FLEX, "布面或根固定风动：" + pair[0] + "/" + pair[1]):
			continue
		breeze.sample_at(0.27)
		var a: Vector3 = mat.get_shader_parameter("offset")
		breeze.sample_at(2.46)
		var b: Vector3 = mat.get_shader_parameter("offset")
		_check(a.distance_to(b) > 0.005 and mesh.custom_aabb.encloses(mesh.mesh.get_aabb()), "可见位移和扩展裁切范围：" + pair[1])
		_check((mat.get_shader_parameter("palette") as Texture2D).resource_path.ends_with("sea_cozy_8x8_512.png"),
			"动效仍采样公共色板：" + pair[1])
		material_ids[mat.get_instance_id()] = true
	_check(material_ids.size() == flex.size(), "独立布面和植物不共写材质相位")
	var flag := site_node.get_node("Structure/flag_014") as Node3D
	var flag_cloth := _named_mesh(flag, "flag cloth")
	var flag_mark := _named_mesh(flag, "flag bean mark")
	_check(flag_cloth != null and flag_mark != null and flag_cloth.get_active_material(0) == flag_mark.get_active_material(0),
		"幡面与咖啡豆标共享同一变形，不分家")

	site.rebuild_blockers(site.global_position.y, 1.6)
	var moving: Array = site.water_block_rects.duplicate()
	breeze.sample_at(0.0, 0.0)
	site.rebuild_blockers(site.global_position.y, 1.6)
	_check(not moving.is_empty() and moving == site.water_block_rects, "风动前后占水矩形完全一致")
	var unchanged := true
	for i in anchors.size():
		unchanged = unchanged and (anchors[i] as Node3D).global_transform.is_equal_approx(fixed[i])
	_check(unchanged, "整个船体、泊位、实体及固定支座均不移动")

	var lantern := _named_mesh(site_node.get_node("Furnishings/lantern_043"), "lantern bottom plate")
	if lantern == null: return
	var pose := lantern.transform
	breeze.set_process(true)
	for i in 10: await process_frame
	_check(not pose.is_equal_approx(lantern.transform), "无人操作也会自动摆动")
	pose = lantern.transform
	site.hide()
	for i in 5: await process_frame
	_check(not breeze.is_processing() and pose.is_equal_approx(lantern.transform), "隐藏时不继续更新")
	site.show()
	paused = true
	for i in 5: await process_frame
	_check(pose.is_equal_approx(lantern.transform), "暂停时定格")
	paused = false
	for i in 8: await process_frame
	_check(breeze.is_processing() and not pose.is_equal_approx(lantern.transform), "恢复后沿原相位继续")


func _ray(site: Node3D, from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(site.to_global(from), site.to_global(to), mask)
	return site.get_world_3d().direct_space_state.intersect_ray(query)


func _capsule_query(feet: Vector3) -> PhysicsShapeQueryParameters3D:
	var shape := CapsuleShape3D.new()
	shape.radius = Body.BODY_RADIUS
	shape.height = Body.BODY_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * Body.BODY_HEIGHT * 0.5)
	query.collision_mask = MOTOR_SCENE_GROUND
	return query


func _capsule_hits(space: PhysicsDirectSpaceState3D, feet: Vector3) -> bool:
	return not space.intersect_shape(_capsule_query(feet), 1).is_empty()


func _capsule_rest_y(space: PhysicsDirectSpaceState3D, point: Vector3, start_offset := 0.15) -> float:
	# 整只胶囊扫掠不会误把木板缝当成跌落；从坡面上方开始，避免扫掠初始重叠。
	var query := _capsule_query(point + Vector3.UP * start_offset)
	var drop := start_offset + 0.45
	query.motion = Vector3.DOWN * drop
	var safe := space.cast_motion(query)[0]
	return INF if safe >= 0.999 else point.y + start_offset - drop * safe
