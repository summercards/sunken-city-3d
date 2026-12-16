extends SceneTree
## 独立装载正式四区和六组站位；不把缺席的居民塞进旧天台夹具。
const Ticket = preload("res://src/goals/return_ticket.gd")
const Hub = preload("res://src/npc/npc_anchor_hub.gd")
const Presenter = preload("res://src/npc/npc_world_presenter.gd")
const Service = preload("res://src/npc/npc_service.gd")
const Ports = preload("res://src/npc/npc_world_ports.gd")
var checks := 0
var failures := 0
var clock := Clock.new()
var world
var shop
var roof
var hub
var service

class Clock extends RefCounted:
	var value := {"day": 1, "hour": 12.0, "weather": "clear"}
	func query() -> Dictionary: return value.duplicate()
	func enabled() -> bool: return not value.get("sleeping", false)

func _init() -> void: call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [npc-shop-site] ", label)

func settle() -> void:
	# Do not place a capsule inside the counter at the navigation vertex. Walk
	# to the actual resting pose before measuring unsolicited heave drift.
	for tick in 720:
		if world._routes.values().all(func(r): return r.path.is_empty()): break
		await physics_frame
		world._physics_process(1.0 / 60.0)
	for id in world.actors:
		var route: Dictionary = world._routes[id]
		check(route.path.is_empty() and not route.fallback and world.actor(id).visible, "实走落位 " + id + " " + route.reason)

func site(key: String, layout: String) -> Node3D:
	var node: Node3D = load("res://scenes/facilities/" + key + ".tscn").instantiate()
	var authored := layout.get_slice('[node name="' + key + '" parent="World/SeaStructures"',1).get_slice("\n\n",0)
	var found := false
	for line in authored.split("\n"):
		if line.begins_with("transform = "):
			node.transform = str_to_var(line.trim_prefix("transform = "))
			found = true
	check(found, "读取手摆根变换 " + key)
	root.add_child(node)
	return node

func run() -> void:
	var layout := FileAccess.get_file_as_string("res://scenes/main.tscn")
	roof = site("rooftop_ranch", layout)
	var stations = roof.get_node("NpcStations")
	var garden := site("neon_garden_quarter", layout)
	var tunnel := site("tunnel_floor_01", layout)
	shop = site("floating_shop", layout)
	shop.set_physics_process(false)
	shop.set_motion_time(0.0)
	await physics_frame
	hub = Hub.new()
	root.add_child(hub)
	var sea_stations = shop.get_node("Objects/NpcStations")
	hub.configure([stations, sea_stations, garden.get_node("RoofNpcStations"), garden.get_node("Visual/GardenBridge/NpcStations"),
		tunnel.get_node("StreetResidentStations"), tunnel.get_node("UpperResidentStations")])
	var anchors: Dictionary = hub.anchor_snapshot()
	check(stations.anchor_snapshot().size() == 15, "牧场两人及保留的旧站共15点")
	check(sea_stations.anchor_snapshot().size() == 5 and anchors.size() == 40, "浮店五锚点与其他五组共40点")
	check(not stations.has_node("residence_general_store"), "天台不留阿店五Marker")
	check(hub.home_labels().residence_general_store == "东南海上商店 · 阿店", "位置标签来自provider且不宣称住房")
	var names := ["豆豆", "阿海", "灯伯"]
	for index in stations.get_child_count():
		check(str(stations.get_child(index).get_meta("home_label")).contains(names[index]), "牧场站位名称 " + names[index])
	var home: Dictionary = anchors.residence_general_store
	for entry in sea_stations.anchor_snapshot().values():
		check(entry.ground == shop.walk_areas[0] and entry.zone_id == "sea_supply", "真实sea_supply Area " + entry.kind)
		check(entry.position.distance_to(entry.ground.surface_point(entry.position)) < 0.002, "五Marker落实际甲板 " + entry.kind)
		check(not entry.ground.path_between(home.position, entry.position).is_empty(), "柜台附近五点连通 " + entry.kind)
		var local: Vector3 = shop.to_local(entry.position)
		check(absf(local.x) > 0.45 and local.z < 0.0, "避开正门中轴及玩家通路 " + entry.kind)
		check(entry.position.distance_to(shop.get_node("Objects/SupplyCounter").global_position) < 2.0, "五点靠近现有Counter " + entry.kind)
	service = Service.new()
	var configured: Dictionary = service.configure(clock.query)
	check(configured.ok, "NPC服务注入独立时钟：" + str(configured.get("reason", "")))
	var ports := Ports.new()
	ports.configure(hub, clock.query, clock.enabled)
	ports.begin_batch()
	for row in service.roster():
		for rule in row.schedule:
			var target := ports.resolve(rule.anchor, row, {"hour":rule.from}, rule.action)
			check(target.get("zone_id") == Ticket.STOPS[row.id].zone, "常规和共享活动留在本站 " + row.id + "/" + rule.action)
	world = Presenter.new()
	root.add_child(world)
	check(world.configure(service, hub, clock.query, clock.enabled).ok, "Presenter注入聚合provider")
	world.set_physics_process(false)
	for row in service.roster():
		check(world.actor(row.id).visible, "七人正常出生不藏人 " + row.id)
		check(world._routes[row.id].target.get("zone_id") == Ticket.STOPS[row.id].zone, "七人当前场地 " + row.id)
	await settle()
	var durable: Dictionary = service.to_dict()
	var baseline: Dictionary = world.performance_metrics()
	var roof_metrics: Dictionary = stations.performance_metrics()
	var sea_metrics: Dictionary = sea_stations.performance_metrics()
	var revision: int = shop.ground_space.revision
	var local_actor: Vector3 = shop.get_node("Objects").to_local(world.actor("npc_bao_he").global_position)
	var start := Time.get_ticks_usec()
	var max_error := 0.0
	var roof_position: Vector3 = world.actor("npc_ji_chen").global_position
	for frame in 240:
		shop.set_motion_time((frame + 1) / 60.0)
		await physics_frame
		world._physics_process(1.0 / 60.0)
		var expected: Vector3 = shop.get_node("Objects").to_global(local_actor)
		max_error = maxf(max_error, expected.distance_to(world.actor("npc_bao_he").global_position))
		check(world.actor("npc_bao_he").get_node("NpcInteractable").global_position.distance_to(expected) < 0.003, "热点逐physics跟随支撑")
	check(max_error < 0.003, "连续升沉没有半秒跳变")
	check(world.actor("npc_ji_chen").global_position == roof_position, "海店heave不挪动天台角色")
	check(shop.ground_space.revision == revision, "heave不rebuild或rebake")
	check(world.performance_metrics().pathfinding == baseline.pathfinding, "240帧heave零新增pathfinding")
	check(world.performance_metrics().sync_executed == baseline.sync_executed, "heave不触发七人全量日程batch")
	check(stations.performance_metrics().support_projections == roof_metrics.support_projections, "静态天台15Marker缓存保留")
	check(sea_stations.performance_metrics().support_projections == sea_metrics.support_projections, "浮店局部Marker缓存不随heave失效")
	print("[npc-shop-site] heave240_usec=", Time.get_ticks_usec() - start, " max_error=", max_error, " metrics=", world.performance_metrics(), " roof=", stations.performance_metrics(), " sea=", sea_stations.performance_metrics())
	# 在途航点同量平移，不重新求路，也不逐帧重选目标。
	var route: Dictionary = world._routes.npc_bao_he
	route.path = [route.target.position + Vector3(0.4, 0, 0)]
	var waypoint: Vector3 = route.path[0]
	var origin: Vector3 = shop.get_node("Objects").global_position
	shop.set_motion_time(4.3)
	world._carry_supports()
	check(route.path[0].distance_to(waypoint + shop.get_node("Objects").global_position - origin) < 0.002, "在途路径刚性平移")
	route.path = []
	clock.value.hour = 8.0
	world.sync_world(clock.query())
	var paths_before_walk: int = world.performance_metrics().pathfinding
	var walked_before: float = route.distance_walked
	var walking_supported := true
	var max_step := 0.0
	var max_support_error := 0.0
	for frame in 90:
		shop.set_motion_time(4.3 + frame / 60.0)
		await physics_frame
		world._carry_supports()
		var previous: Vector3 = world.actor("npc_bao_he").global_position
		world._step("npc_bao_he", 1.0 / 60.0)
		var actual: Vector3 = world.actor("npc_bao_he").global_position
		var support: Vector3 = route.target.ground.surface_point(actual)
		walking_supported = walking_supported and support.is_finite() and absf(support.y - actual.y) < 0.01
		if support.is_finite(): max_support_error = maxf(max_support_error, absf(support.y - actual.y))
		var step := Vector2(actual.x - previous.x, actual.z - previous.z).length()
		if step > 2.0 / 60.0 + 0.001: print("[step] ", frame, " from=", previous, " to=",actual," distance=",step)
		max_step = maxf(max_step, step)
	print("[npc-shop-site] walk_error=", max_support_error, " walk_step=", max_step, " walked=", route.distance_walked - walked_before)
	check(walking_supported and world.actor("npc_bao_he").visible, "真实CharacterMotor在升沉甲板全程有支撑")
	check(route.distance_walked > walked_before + 0.2 and route.path.is_empty(), "阿店实际走到柜台附近目标而非瞬移")
	check(max_step <= 2.0 / 60.0 + 0.001, "升沉中行走仍限速2m/s")
	check(world.performance_metrics().pathfinding == paths_before_walk, "在途升沉不重新route")
	clock.value.hour = 12.0
	world.sync_world(clock.query())
	await settle()
	var paths_before_marker: int = world.performance_metrics().pathfinding
	var marker: Marker3D = sea_stations.get_node("residence_general_store/Work")
	marker.position.x -= 0.1
	world._physics_process(0.5)
	check(world.performance_metrics().pathfinding == paths_before_marker + 1, "局部Marker修改只重寻阿店路线")
	await settle()
	marker.set_meta("active", false)
	world._physics_process(0.5)
	check(world._routes.npc_bao_he.anchor_id == "residence_general_store" and world.actor("npc_bao_he").visible, "失效work回本店home而不是天台")
	marker.set_meta("active", true)
	world._physics_process(0.5)
	check(world._routes.npc_bao_he.anchor_id == "anchor_general_store", "work恢复回柜台")
	await settle()
	var sea_ground = shop.walk_areas[0]
	sea_ground.active = false
	world._physics_process(0.01)
	check(not world.actor("npc_bao_he").visible and not world.actor("npc_bao_he").get_node("NpcInteractable").can_interact(), "失支撑当帧隐藏角色与热点")
	shop.set_motion_time(5.5)
	world._physics_process(0.5)
	check(world.actor("npc_hua_yi").visible, "失海店支撑不隐藏小花")
	sea_ground.active = true
	world._physics_process(0.5)
	check(world.actor("npc_bao_he").visible, "支撑恢复重显阿店")
	await settle()
	var before: Vector3 = world.actor("npc_bao_he").global_position
	paused = true
	world._physics_process(0.01)
	check(world.actor("npc_bao_he").global_position == before and not world.actor("npc_bao_he").get_node("NpcInteractable").can_interact(), "暂停不移动且交互关闭")
	paused = false
	check(service.from_dict(durable).ok, "from_dict保留严格恢复")
	var executed: int = world.performance_metrics().sync_executed
	world.refresh_after_restore()
	check(world.performance_metrics().sync_executed == executed + 1, "恢复强制刷新日程")
	clock.value.hour = 22.0
	world.sync_world(clock.query())
	for row in service.roster():
		check(world._routes[row.id].target.kind == "rest", "各owner夜间rest " + row.id)
	check(service.to_dict() == durable, "站位和升沉不修改NpcState")
	world.free()
	hub.free()
	shop.free()
	roof.free()
	garden.free()
	tunnel.free()
	service = null
	print("[npc-shop-site] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
