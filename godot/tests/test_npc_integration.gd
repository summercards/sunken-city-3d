extends SceneTree
## 正式 main 集成；只由隔离 runner 执行。另两个入口复用本脚本的夹具和断言。
const Ticket = preload("res://src/goals/return_ticket.gd")
const Ports = preload("res://src/npc/npc_world_ports.gd")
const Save = preload("res://src/save/save_game.gd")
const Codec = preload("res://src/npc/npc_save_codec.gd")
const Catalog = preload("res://src/npc/npc_catalog.gd")
const BuildingCatalog = preload("res://src/building/building_catalog.gd")
var marker := "npc-integration"
var checks := 0
var failures := 0
var main
var economy
var state
var zones
var world
var harbor
var provider
var roof_provider
var tunnel_site
var street_provider
var upper_provider
var authored_tunnel_transform := Transform3D.IDENTITY
var sea_provider
var sea_site
var garden_site
var garden_provider
var left_roof_provider
var authored_garden_transform := Transform3D.IDENTITY
var active_section := "启动"
var finished := false
var authored_sea_transform := Transform3D.IDENTITY
const NAMES := {"npc_luo_yan": "船老大", "npc_mu_he": "豆豆", "npc_ji_chen": "阿海",
	"npc_nan_zhi": "木头叔", "npc_bai_shi": "灯伯", "npc_hua_yi": "小花", "npc_bao_he": "阿店"}
var authored_roof_transform := Transform3D.IDENTITY
var authored_provider_transform := Transform3D.IDENTITY
var profile_before: Dictionary = {}
var slot_before: Dictionary = {}
var completions: Array = []
var actor_states: Array[String] = []
var held_keys: Dictionary = {}
var completed_sections: Array[String] = []

func _init() -> void:
	call_deferred("start_run")

func start_run() -> void:
	# 逻辑验证加倍采样频率并同步加倍模拟时速，物理步长仍为 1/60 秒。
	# 保留完整真实航路/碰撞/结算，不增大 runner 的 180 秒墙钟预算。
	if DisplayServer.get_name() == "headless":
		Engine.physics_ticks_per_second = 120
		Engine.time_scale = 2.0
		print("[npc-test-simulation] physics_hz=120 time_scale=2 step=1/60")
	# 脚本异常可能中断协程，不能只依赖 run 尾部清理或 runner 的 124。
	create_timer(170.0, true, false, true).timeout.connect(func():
		if finished: return
		check(false, "测试未收尾，最后阶段=" + active_section)
		if is_instance_valid(main) and main.is_inside_tree():
			printerr("[", marker, "-watchdog] actor=", main.actor_controller.snapshot(),
				" boat=", main.boat.global_position, " drive=", main.boat.drive_dir, " velocity=", main.boat.velocity,
				" npc=", world.world_snapshot())
		print("[%s] %d checks, %d failures" % [marker, checks, failures])
		quit(1))
	await run()

func section(label: String) -> void:
	active_section = label
	print("[", marker, "-section] ", label, " ticks=", Time.get_ticks_msec())

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [", marker, "] ", label)
	return ok

func frames(count := 2) -> void:
	for i in count:
		await physics_frame
		await process_frame

func until(predicate: Callable, seconds: float, label: String) -> bool:
	section("等待 " + label)
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if bool(predicate.call()): return true
		await frames(1)
	check(false, label)
	if main != null:
		printerr("[", marker, "-state] ", main.actor_controller.snapshot(), " player=", main.player.global_position,
			" zone=", state.current_zone, " target=", main.interactor.target, " blocked=", main.interactor.last_blocked,
			" toast=", main.hud._toast.text, " npc=", world.world_snapshot())
		printerr("[", marker, "-boat-state] position=", main.boat.global_position,
			" drive=", main.boat.drive_dir, " velocity=", main.boat.velocity,
			" still=", main.boat.is_still(), " shore=", main.boat.shore_contact(),
			" process_frames=", Engine.get_process_frames(), " physics_frames=", Engine.get_physics_frames(),
			" fps=", Engine.get_frames_per_second())
	return false

func send(code: int, pressed: bool, continuous := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	if continuous:
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		if pressed: held_keys[code] = true
		else: held_keys.erase(code)
	else:
		root.push_input(event, true)

func key(code: int) -> void:
	# Interactor 在物理帧轮询 E，Q 和对白按钮接收 viewport 事件。
	send(code, true, code == KEY_E)
	await frames(4 if code == KEY_E else 2)
	send(code, false, code == KEY_E)
	await frames()

func click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await process_frame

func equivalent(left: Variant, right: Variant) -> bool:
	# JSON将整数读为float；递归比数值，不把wire类型变化误报为owner被改写。
	if (left is int or left is float) and (right is int or right is float):
		return absf(float(left) - float(right)) <= 0.000001
	if left is Dictionary and right is Dictionary:
		if left.size() != right.size(): return false
		for field in left:
			if not right.has(field) or not equivalent(left[field], right[field]): return false
		return true
	if left is Array and right is Array:
		if left.size() != right.size(): return false
		for i in left.size():
			if not equivalent(left[i], right[i]): return false
		return true
	return left == right

func file_state(path: String) -> Dictionary:
	return {"exists": FileAccess.file_exists(path), "sha256": FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""}

func boot() -> bool:
	var args := OS.get_cmdline_user_args()
	if not check(bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false))
		and str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "")).begins_with("sea-verification/"),
		"必须在 Autoload 前由 runner 隔离 user 目录"): return false
	if not check(args.has("--skip-title") and args.has("--nosave") and not args.has("--full-world"),
		"必须使用默认正式范围、--skip-title、--nosave"): return false
	for arg in args:
		if not check(not (arg.begins_with("--load") or arg.begins_with("--savepath=") or arg == "--saveshot"
			or arg == "--capture" or arg == "--selftest"), "禁止主场景启动时隐式读写/另起截图：" + arg): return false
	slot_before = {"primary": file_state(Save.SLOT_PATH), "backup": file_state(Save.SLOT_PATH + ".bak")}
	var path := str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if not check(path == "res://scenes/main.tscn", "项目默认入口必须是正式 main.tscn"): return false
	var packed = load(path)
	if not check(packed is PackedScene, "正式 main 可以加载"): return false
	main = packed.instantiate()
	harbor = main.get_node_or_null("World/SeaStructures/rooftop_ranch")
	roof_provider = main.get_node_or_null("World/SeaStructures/rooftop_ranch/NpcStations")
	tunnel_site = main.get_node_or_null("World/SeaStructures/tunnel_floor_01")
	if not check(tunnel_site != null, "正式 main 包含隧道区 01"): return false
	street_provider = tunnel_site.get_node_or_null("StreetResidentStations")
	upper_provider = tunnel_site.get_node_or_null("UpperResidentStations")
	if not check(street_provider != null and upper_provider != null, "隧道区上下两层各有独立站点"): return false
	authored_tunnel_transform = tunnel_site.transform
	sea_site = main.get_node_or_null("World/SeaStructures/floating_shop")
	sea_provider = main.get_node_or_null("World/SeaStructures/floating_shop/Objects/NpcStations")
	garden_site = main.get_node_or_null("World/SeaStructures/neon_garden_quarter")
	garden_provider = main.get_node_or_null("World/SeaStructures/neon_garden_quarter/Visual/GardenBridge/NpcStations")
	left_roof_provider = main.get_node_or_null("World/SeaStructures/neon_garden_quarter/RoofNpcStations")
	if not check(harbor != null and roof_provider != null and sea_site != null and sea_provider != null,
		"正式 main 包含天台与浮店站点"): return false
	if not check(garden_site != null and garden_provider != null and left_roof_provider != null,
		"正式 main 包含菜园桥与独立左楼顶 provider"): return false
	authored_garden_transform = garden_site.transform
	authored_roof_transform = harbor.transform
	authored_provider_transform = roof_provider.transform
	authored_sea_transform = sea_site.transform
	# 入树前关闭，不能等 _ready、自动加载或第一帧过去后才关闭。
	main._autosave_on = false
	main._save_path = "user://npc-tests/automatic-disabled.json"
	root.add_child(main)
	current_scene = main
	economy = root.get_node("Economy")
	state = root.get_node("GameState")
	zones = root.get_node("Zones")
	economy.ticking = false
	main.world_clock.paused = true
	profile_before = main.avatar_profile.to_dict().duplicate(true)
	world = main.npc_world_presenter
	if not check(world != null, "真实 main 装配 NPC presenter"): return false
	provider = world._ports.residence()
	if not check(provider != null and provider == main.get_node_or_null("NpcAnchorHub"), "真实 main 注入聚合 NpcAnchorHub"): return false
	check(main._zone_nodes.get("sea_supply") == sea_site and sea_site.zone_id == "sea_supply", "sea_supply 指向作者 floating_shop，天台仍独立注册")
	check(main.get_node_or_null("World/SeaStructures/resident_harbor") == null
		and not main._zone_nodes.has("resident_harbor") and zones.get_zone("resident_harbor").is_empty()
		and zones.landing("resident_harbor", "main").is_empty(), "无 resident_harbor 实例、zone 定义或泊位绑定")
	main.interactor.completed.connect(func(spot, result): completions.append({"spot": spot, "result": result.duplicate(true)}))
	main.actor_controller.state_changed.connect(func(_previous, next): actor_states.append(next))
	await frames(8)
	check(not main._autosave_on and not main._title_active and not main.avatar_session.active()
		and not main.hud.narrative_active(), "skip-title 不触发创建角色/开场独白且自动存档关闭")
	check(equivalent(main.avatar_profile.to_dict(), profile_before), "启动不偷偷完成或替换玩家 profile")
	if not check(main._zone_nodes.get("rooftop_ranch") == harbor and harbor.zone_id == "rooftop_ranch", "正式 zone 注册指向现有天台实例"): return false
	var actual: Dictionary = harbor.landing_point("main").data()
	check(zones.landing("rooftop_ranch", "main") == actual, "Zones 泊位数据来自真实天台 TSCN，不用 JSON 旧坐标")
	check(world.service == main.npc_service and world.actors.size() == 7, "七人由正式唯一 NpcService 装配")
	check(main._zone_nodes.get("tunnel_floor_01") == tunnel_site and tunnel_site.transform.is_equal_approx(authored_tunnel_transform), "隧道按手摆场景注册")
	check_rooftop_anchors()
	return true

func check_rooftop_anchors() -> void:
	check(harbor.transform.is_equal_approx(authored_roof_transform)
		and roof_provider.transform.is_equal_approx(authored_provider_transform)
		and sea_site.transform.is_equal_approx(authored_sea_transform), "两个站点根及天台 NpcStations 保持 main 手动 transform")
	var anchors: Dictionary = roof_provider.anchor_snapshot()
	var area = harbor.get_node("WalkAreas/Walk_rooftop_ranch_access")
	var markers: Array = roof_provider.find_children("*", "Marker3D", true, false)
	check(markers.size() == 15, "天台三站台保留15个作者 Marker")
	check(anchors.size() == 15 and roof_provider.get_child_count() == 3, "天台15锚点全部有效")
	for site_provider in [garden_provider, left_roof_provider, street_provider, upper_provider, sea_provider]:
		var site_anchors: Dictionary = site_provider.anchor_snapshot()
		var site = site_provider.get_node(site_provider.zone_path)
		var deck = site.get_node(site_provider.walk_path)
		check(site_anchors.size() == 5, "独立派生面5锚点有效 " + str(site_provider.name))
		for point_marker: Marker3D in site_provider.find_children("*", "Marker3D", true, false):
			var station = point_marker.get_parent()
			var kind := str(point_marker.name).to_lower()
			var anchor_id := str(station.name) if kind == "home" else str(station.name) + "_" + kind
			if kind == "work": anchor_id = str(station.get_meta("work_anchor_id", anchor_id))
			if not check(site_anchors.has(anchor_id), "作者 Marker 可解析 " + anchor_id): continue
			var anchor: Dictionary = site_anchors[anchor_id]
			check(point_marker.global_position.distance_to(anchor.position) <= 0.05,
				"锚点无 height mismatch " + anchor_id)
			check(anchor.zone_id == site.zone_id and anchor.ground_space == site.ground_space
				and anchor.support_validated and anchor.ground == deck
				and deck.contains_position(anchor.position, 0.05), "锚点支撑于所属实际派生面 " + anchor_id)
			if site == tunnel_site:
				var street: bool = site_provider == street_provider
				check(anchor.npc_id == ("npc_nan_zhi" if street else "npc_hua_yi")
					and deck == tunnel_site.get_node("SecondFloor" if street else "UpperGreenFloor")
					and not floor_hit(anchor.position, site).is_empty(), "隧道居民楼层及实体支撑 " + anchor_id)
	check(sea_provider.anchor_snapshot().size() == 5, "浮店5锚点有效")
	check(provider.anchor_snapshot().size() == 40, "天台15 + 隧道两层10 + 浮店5 + 菜园桥5 + 左楼顶5 聚合40锚点")
	for point_marker: Marker3D in markers:
		var station = point_marker.get_parent()
		var kind := str(point_marker.name).to_lower()
		var anchor_id := str(station.name) if kind == "home" else str(station.name) + "_" + kind
		if kind == "work": anchor_id = str(station.get_meta("work_anchor_id", anchor_id))
		check(anchors.has(anchor_id) and anchors[anchor_id].position.distance_to(point_marker.global_position) < 0.05
			and roof_support(point_marker.global_position), "手摆 Marker 本身位于真实铺面且未被运行时吸附替代 " + anchor_id)
	var owners := {}
	for anchor in anchors.values():
		var point: Vector3 = anchor.position
		owners[anchor.npc_id] = true
		check(anchor.zone == "rooftop_ranch" and anchor.zone_id == "rooftop_ranch"
			and anchor.ground == area and anchor.ground_space == harbor.ground_space
			and harbor.area_at(point, 0.05) == area, "锚点复用原天台 ground/ground_space " + anchor.anchor_id)
		check(roof_support(point), "锚点位于真实天台铺面而非消防梯或水面 " + anchor.anchor_id)
		check(roof_provider.resolve_anchor(anchor.anchor_id) == anchor, "稳定ID解析回同一天台锚点 " + anchor.anchor_id)
	for id in Catalog.ids():
		check(Catalog.get_npc(id).display_name == NAMES[id] and world.actor(id).display_name == NAMES[id], "正式目录与世界姓名一致 " + id)
		if id == "npc_mu_he":
			# 日程仍指向霓虹花园，原天台站位复用给小满，不重复生产豆豆。
			var muhe_routes: Array = []
			for rule in Catalog.get_npc(id).get("schedule", []):
				muhe_routes.append(str(rule.anchor))
			check(not muhe_routes.has("anchor_planter") and muhe_routes.has("residence_garden_bridge_social")
				and muhe_routes.has("residence_garden_bridge_door") and not owners.has(id) and owners.has("npc_xiaoman"),
				"豆豆的日程锚点已指向霓虹花园菜园桥 " + id)
			continue
		check(owners.has(id) == (id in ["npc_ji_chen", "npc_bai_shi"]),
			"天台仅阿海、灯伯及小满保留站台 " + id)
	for anchor in sea_provider.anchor_snapshot().values():
		check(anchor.npc_id == "npc_bao_he" and anchor.zone_id == "sea_supply"
			and anchor.ground_space == sea_site.ground_space and anchor.support_frame == sea_site.get_node("Objects")
			and anchor.position.distance_to(anchor.ground.surface_point(anchor.position)) < 0.003,
			"阿店锚点复用浮店支撑 " + anchor.anchor_id)
	check(provider.home_labels().size() == 8, "七人及苗圃标签来自聚合 provider（天台3+隧道2+浮店1+菜园桥1+左楼顶1）")

func floor_hit(point: Vector3, site: Node3D) -> Dictionary:
	# 日程 Marker 要有所属楼板；不能假设每个标记同时是可恢复的玩家站位。
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.10, point - Vector3.UP * 0.10, 8192)
	var hit := root.world_3d.direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y <= 0.96 or not site.is_ancestor_of(hit.collider): return {}
	return hit

func solid_footing(point: Vector3, site: Node3D) -> bool:
	# 只测建筑层；正在站点上的居民不能被误当作楼板或障碍物。
	var hit := floor_hit(point, site)
	if hit.is_empty(): return false
	var space := root.world_3d.direct_space_state
	var capsule := main.player.get_node("BodyCollision") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule.shape
	# 西翼台阶和标注楼层略有高差，胶囊底面以实际命中的楼板为准。
	query.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 0.02) * capsule.transform
	query.collision_mask = 8192
	var blocked := space.intersect_shape(query, 1)
	if not blocked.is_empty(): print("[npc-capsule] point=", point, " hit=", hit, " blocker=", blocked[0].collider.get_path())
	return blocked.is_empty()

func roof_hub() -> Vector3:
	return harbor.get_node("RepairPrompts/east").global_position

func roof_support(point: Vector3) -> bool:
	return point.y > harbor.landing_point("main").stand_position().y + 2.0 \
		and harbor.area_at(point, 0.05) == harbor.get_node("WalkAreas/Walk_rooftop_ranch_access") \
		and solid_footing(point, harbor)

func landing_fixture(zone_id: String, feet := Vector3.INF) -> bool:
	var berth := zone_id if zone_id == "tunnel_floor_01" else "main"
	var landing: Dictionary = main._zone_nodes[zone_id].landing_point(berth).data()
	var stand: Array = [feet.x, feet.y, feet.z] if feet.is_finite() else landing.landStand.duplicate()
	var game := {"zone": zone_id, "landing": berth, "mode": 0, "far_sea": state.far_sea_unlocked,
		"boat": [landing.boatPark[0], landing.boatPark[1], landing.boatPark[2], landing.boatYaw], "player": stand}
	var reason: String = main.validate_world_state(game)
	if not check(reason == "", "岸上夹具通过正式世界验证 " + zone_id + "：" + reason):
		report_landing(zone_id)
		return false
	main.restore_world_state(game)
	var expected := Vector3(stand[0], stand[1], stand[2])
	return check(state.current_zone == zone_id and main.actor_controller.mode() == 0
		and main.player.global_position.distance_to(expected) < 0.05, "按已验证的站位恢复、不回退别处 " + zone_id)

func report_landing(zone_id: String) -> void:
	var berth := zone_id if zone_id == "tunnel_floor_01" else "main"
	var landing = main._zone_nodes[zone_id].landing_point(berth)
	var park: Node3D = landing.get_node("BoatPark")
	print("[npc-landing-probe] zone=", zone_id, " landing=", landing.data(),
		" feet=", main._berth_transfer.safe_feet(main.player, landing.stand_position(), 0.45, 0.45),
		" hull_clear=", main.boat.hull_clear_at(Transform3D(Basis(Vector3.UP, park.global_rotation.y), park.global_position)))

func aim(point: Vector3, distance := 22.0) -> void:
	main.cam.follow_enabled = false
	main.cam.pose_lock = true
	main.cam.target = point + Vector3.UP
	main.cam.dir = Vector3(0.22, 0.85, 1.0).normalized()
	main.cam.zoom_max = maxf(main.cam.zoom_max, distance)
	main.cam.distance = distance
	main.cam.apply_pose()

func walk_to(point: Vector3, label: String) -> bool:
	section("步行 " + label)
	var site = main._zone_nodes.get(state.current_zone)
	if not check(site != null, label + " 当前区块存在"): return false
	var area = site.area_at(point, 0.5)
	if not check(area != null, label + " 目标有实际支撑面"): return false
	var start: Vector3 = main.player.global_position
	var heave_start: float = sea_site.get_node("Objects").position.y
	var route: Array = site.ground_space.native_route(start, point)
	if not check(not route.is_empty(), label + " 有正式路线 " + str([start, point])): return false
	if site == harbor and absf(start.y - point.y) > 2.0:
		# 原生路径在上层出口贴着栏杆切角。按 v014 两段坡道的局部中线转向，
		# 仍要求起终点原生连通，并逐帧验证胶囊真正走完，反向同路下楼。
		var stairs: Node3D = harbor.get_node("Models/Access_Stairs_124")
		var turns: Array[Vector3] = []
		for local: Vector3 in [Vector3(-0.72, 0.10, 3.45), Vector3(-0.72, 0.281, 2.44),
			Vector3(-0.72, 1.73, -2.14), Vector3(0.72, 1.73, -2.14), Vector3(0.72, 3.19129, 2.38),
			Vector3(-2.5, 3.19129, 2.41), Vector3(-2.5, 3.19129, 3.51)]:
			turns.append(stairs.to_global(local))
		if start.y > point.y: turns.reverse()
		route = [start] + turns + [point]
	elif site == tunnel_site:
		var crossing: Node3D = site.get_node("StreetAndRail/rail_crossing_318")
		var stairs: Node3D = site.get_node("StreetAndRail/StairCoreWalkPatch")
		if crossing.to_local(start).x > 0.0 and crossing.to_local(point).x < 0.0:
			# 烘焙路线从轨床斜切台沿，又穿过店铺东墙。走平交道中心、西侧步道，
			# 绕到临街露台的实际门洞。这里只给转向点，所有位移仍由角色胶囊完成。
			var shop: Node3D = site.get_node("StreetAndRail/west_shop_267")
			route = [start, crossing.to_global(Vector3(6.5, 0.2, 0)), crossing.to_global(Vector3(-2.5, 0.2, 0)),
				shop.to_global(Vector3(4.05, 0, 4.49)), shop.to_global(Vector3(-1.25, 0.051, 4.49)), point]
		elif point.y - start.y > 2.0:
			# 西翼折返梯两侧均有实体栏杆。沿梯面中线转向，中途不停步、不改楼层。
			route = [start, stairs.to_global(Vector3(-0.82, 0.24, 2.65)), stairs.to_global(Vector3(-0.82, 2.79, -1.55)),
				stairs.to_global(Vector3(0.82, 2.79, -1.55)), stairs.to_global(Vector3(0.82, 5.34, 2.65)), point]
	# 只接管 Main 的按键采样，逐物理帧交给正式控制器；路线不直接写角色位置。
	var controller = main.actor_controller
	var processing: bool = main.is_physics_processing()
	main.set_physics_process(false)
	var delta := Engine.time_scale / float(Engine.physics_ticks_per_second)
	var supported := true
	var moved := false
	var max_step := 0.0
	var previous := start
	var index := 1
	var stalled := 0
	var deadline := Time.get_ticks_msec() + 40000
	while Time.get_ticks_msec() < deadline and stalled < 90:
		await physics_frame
		var intent := Vector3.ZERO
		while index < route.size():
			var offset: Vector3 = route[index] - previous
			if site == sea_site: offset.y += sea_site.get_node("Objects").position.y - heave_start
			var flat := Vector3(offset.x, 0.0, offset.z)
			if flat.length() < 0.14 and absf(offset.y) < 0.23:
				index += 1
				continue
			intent = flat
			break
		controller.set_move_intent(intent)
		moved = moved or controller.walking()
		controller.tick(delta)
		var now: Vector3 = main.player.global_position
		supported = supported and site.area_at(now, 0.55) != null
		max_step = maxf(max_step, now.distance_to(previous))
		stalled = stalled + 1 if Vector2(now.x - previous.x, now.z - previous.z).length() < 0.001 else 0
		previous = now
		if index == route.size() and not controller.walking(): break
	if index < route.size() and site == tunnel_site:
		var blockers := []
		for i in main.player.get_slide_collision_count():
			var collision: KinematicCollision3D = main.player.get_slide_collision(i)
			blockers.append([collision.get_collider().get_path(), collision.get_normal()])
		print("[npc-tunnel-block] local=", site.to_local(previous), " goal=", site.to_local(route[index]), " collisions=", blockers)
	controller.set_move_intent(Vector3.ZERO)
	main.set_physics_process(processing)
	check(moved or start.distance_to(point) < 0.14, label + " 正式 ActorController 接受移动")
	check(supported and max_step < 0.8, label + " 全程物理支撑且无瞬移")
	if site == sea_site: point.y += sea_site.get_node("Objects").position.y - heave_start
	return check(previous.distance_to(point) < 0.25 and controller.state_id() == "ashore_idle",
		label + " 实际到位，位置/航点序号/路线=" + str([previous, index, route]))

# 在当前日程落脚面找一对隔着交互边界的站位，不能从别的楼层借点。
func approach_points(id: String) -> Dictionary:
	var target: Dictionary = world._routes[id].get("target", {})
	if not check(not target.is_empty() and target.zone_id == Ticket.STOPS[id].zone, "交谈前有正确场地的日程目标 " + id): return {}
	var body: Node3D = world.actor(id)
	var site = main._zone_nodes[target.zone_id]
	var base: Vector3 = main.player.global_position - body.global_position
	base.y = 0.0
	if site == harbor: base = roof_hub() - body.global_position
	if base.length() < 0.1 or state.current_zone != target.zone_id: base = Vector3.BACK
	if site == tunnel_site: base = site.global_basis.x  # 两层从店内过道接近，避免受抵达 home 时的刹停方向影响。
	base.y = 0.0
	for i in 32:
		var direction := base.normalized().rotated(Vector3.UP, TAU * i / 32.0)
		var far_point: Vector3 = main._berth_transfer.safe_feet(main.player, body.global_position + direction * 3.5, 0.45, 0.45)
		if not far_point.is_finite() or not target.ground.contains_position(far_point, 0.05): continue
		var near_point: Vector3 = main._berth_transfer.safe_feet(main.player, body.global_position + direction * 1.7, 0.45, 0.45)
		if not near_point.is_finite() or not target.ground.contains_position(near_point, 0.05): continue
		if site.ground_space.native_route(far_point, near_point).is_empty(): continue
		return {"far": far_point, "near_offset": near_point - body.global_position}
	check(false, "无胶囊可站且同层连通的远近位置 " + id)
	return {}

func click_resident(id: String, fixture_start: bool) -> bool:
	await close_modals()
	var body = world.actor(id)
	var spot = body.get_node("NpcInteractable")
	var zone: String = Ticket.STOPS[id].zone
	var points := approach_points(id)
	if points.is_empty(): return false
	if fixture_start:
		# 对话专项按站点切换起点；只将其后的远→近段计作实走。
		if not landing_fixture(zone, points.far): return false
	elif not await walk_to(points.far, "从 home 退到交互范围外 " + id): return false
	aim(body.global_position, 13.0)
	await frames(6)
	if not check(state.current_zone == zone and main.player.is_on_floor() and main.actor_controller.state_id() == "ashore_idle",
		"交谈前在目标区实际站稳 " + id): return false
	check(body.is_visible_in_tree() and body.grounded_motion_enabled and spot.can_interact()
		and spot.is_in_group("interactable"), "正式 actor 注册可交谈 " + id)
	if not check(not main.interactor.is_within_reach(spot) and main._land_reach_reason(spot) != "", "远距拒绝交谈 " + id): return false
	if not await until(func(): return main.hover.reach_reason(spot) != "", 1.0, "远距悬停门禁刷新 " + id): return false
	var screen: Vector2 = main.cam.unproject_position(spot.focus_position() + Vector3.UP * 0.75)
	var denied: Dictionary = main.hover._pick(screen, true)
	if not check(denied.get("node") == spot and denied.get("barred", "") != "" and main.hover._pick(screen).get("node") != spot,
		"远距仅可命中拒绝提示 " + id + str(denied)): return false
	var before := completions.size()
	var start: Vector3 = main.player.global_position
	actor_states.clear()
	await click(screen)
	await frames(4)
	check(not world.is_modal() and completions.size() == before and not main.hud.world_actions.is_open()
		and not main.actor_controller.walking() and main.player.global_position.distance_to(start) < 0.05,
		"远点不自动走、不弹菜单、不提交 " + id)
	if not await walk_to(body.global_position + points.near_offset, "实际走近交谈 " + id): return false
	await frames(3)
	if not check(main.interactor.is_within_reach(spot) and main._land_reach_reason(spot) == "", "胶囊到达真实触发区 " + id): return false
	if not await until(func(): return main.hover.reach_reason(spot) == "", 1.0, "近距悬停门禁刷新 " + id): return false
	screen = main.cam.unproject_position(spot.focus_position() + Vector3.UP * 0.75)
	var hit: Dictionary = main.hover._pick(screen)
	print("[npc-click-probe] npc=", id, " point=", screen, " hit=", hit, " position=", body.global_position, " player=", main.player.global_position)
	if not check(root.get_visible_rect().has_point(screen) and hit.get("type") == "spot" and hit.get("node") == spot,
		"真实屏幕点击命中居民而非家具 " + id): return false
	await click(screen)
	if not await until(func(): return world.is_modal(), 5.0, "点击经 Interactor 直接交谈 " + id): return false
	check(not main.hud.world_actions.is_open(), "点击居民不弹物体气泡 " + id)
	check(completions.size() == before + 1 and completions.back().spot == spot
		and completions.back().result.get("npc_id") == id, "点击恰执行一次真实居民交互 " + id)
	check("strolling" in actor_states and "interacting" in actor_states and main.player.global_position.distance_to(start) > 0.15,
		"经过实际步行和 interacting 而非仅打开面板 " + id)
	return check(world.panel.panel_snapshot().npc_id == id and not main.shop_panel.is_open(), "先打开正确居民会话而非货架 " + id)

func key_resident(id: String) -> bool:
	var spot = world.actor(id).get_node("NpcInteractable")
	var offset: Vector3 = spot.focus_position() - main.player.global_position
	main.player.rotation.y = atan2(offset.x, offset.z)
	await frames(12)
	main.interactor.refresh_now()
	for attempt in 24:
		if main._near_action().get("node") == spot: break
		await key(KEY_Q)
	if not check(main._near_action().get("node") == spot and main.interactor.target == spot
		and main.interactor.is_within_reach(spot), "Q 选择居民且 E 不指向其它物件 " + id): return false
	var before := completions.size()
	await key(KEY_E)
	if not await until(func(): return world.is_modal(), 5.0, "实体 E 打开 " + id): return false
	check(completions.size() == before + 1 and completions.back().spot == spot
		and completions.back().result.get("npc_id") == id, "E 经 Interactor 恰执行一次 " + id)
	return check(world.panel.panel_snapshot().npc_id == id and world.panel._title.text.begins_with(NAMES[id])
		and main.hud.dialogue.panel.visible and not main.hud.world_actions.is_open(), "E 与点击保持同一对话入口及姓名 " + id)

func hail_resident(id: String) -> bool:
	# 无上楼通路：仅用船位夹具，不计为航程、登陆或职业入口。
	await close_modals()
	var body: Node3D = world.actor(id)
	var code := KEY_H if id == Ticket.GARDENER else KEY_J
	if not check(Ticket.HAIL_RADIUS.has(id) and body.is_visible_in_tree() and npc_supported(id), "隔水目标在实际站点 " + id): return false
	var water := Vector3.INF
	for i in 32:
		var candidate := body.global_position + Vector3.BACK.rotated(Vector3.UP, TAU * i / 32.0) * 13.0
		candidate.y = main.boat.WATER_LEVEL
		if main.navigation.is_geometric_water(candidate.x, candidate.z) and main.boat.hull_clear_at(Transform3D(Basis.IDENTITY, candidate)) \
			and main.props.nearest_crate(candidate, main.props.PICKUP_RADIUS).is_empty():
			water = candidate
			break
	if not check(water.is_finite(), "存在不占岸且无拾取物的停船水面 " + id): return false
	main.actor_controller.restore_pose({"mode": 1})
	main.boat.place_at(water, 0.0)
	main.cam.restore_follow(main.player)
	main.cam.apply_pose()
	await frames(18)
	if not await until(func(): return main._can_hail(id) and main._pick_phase == main.PICK_PHASE_IDLE, 8.0, "停稳可喊话 " + id): return false
	var service = main.npc_service
	var before: Dictionary = service.to_dict()
	await key(code)
	if not check(world.is_modal() and world.panel.session.npc_id == id, "H/J 选择正式居民 " + id): return false
	var intro: Dictionary = service.dialogue_state()
	for action in ["function", "vendor", "gifts", "requests", "chat", "relay", "program"]:
		check(not world.panel.session.command(action).ok and service.dialogue_state() == intro,
			"隔水对话拒绝操作且不中断初见 " + action + " " + id)
	await key(KEY_ESCAPE)
	check(not world.is_modal() and service.to_dict() == before and not service.has_talked(id), "取消初见不提交 " + id)
	await key(code)
	for index in 3:
		var page: Dictionary = service.dialogue_state()
		if not check(page.active and page.dialogue_id == id + "_intro" and page.total == 3 and page.index == index,
			"隔水初见三页 " + id + str(index)): return false
		if page.typing: await key(KEY_ENTER)
		check(not service.has_talked(id) and not service.dialogue_state().typing, "补全不结算 " + id)
		await key(KEY_ENTER)
	check(not world.is_modal() and service.has_talked(id) and service.to_dict().graph.affinity[id] == before.graph.affinity[id] + 16,
		"读完初见关闭，结算一次 " + id)
	var after: Dictionary = service.to_dict()
	await key(code)
	var daily: Dictionary = service.dialogue_state()
	if not check(world.is_modal() and world.panel.session.npc_id == id and daily.active and daily.total == 1,
		"隔水再谈只读一条日常 " + id): return false
	var lines: Array = Catalog.dialogue_for(id).daily.filter(func(entry): return entry.id == daily.dialogue_id)
	# A festival replaces the spoken text while retaining the resident's daily ID.
	var greeting: String = preload("res://src/npc/season_festivals.gd").greeting(id, main.world_clock.day)
	check(lines.size() == 1 and (daily.page.text == greeting if not greeting.is_empty()
			else daily.page.text == lines[0].text or daily.page.text in lines[0].variants)
		and main.hud.dialogue.line_label.text == daily.page.text and main.hud.dialogue.choice_buttons.is_empty(),
		"隔水日常为本人正式台词，没有额外入口 " + id)
	if not await finish_dialogue(): return false
	return check(not world.is_modal() and service.to_dict() == after and not main.npc_career_panel.is_open() and not main.shop_panel.is_open()
		and main.actor_controller.state_id() == "boat_idle" and main.boat.global_position.distance_to(water) < 0.05,
		"日常读完关掉、不重复计分、原船不漂移且不开放服务 " + id)

func npc_press(action: String, id := "") -> bool:
	if action in ["profile", "topics", "events", "gifts", "requests", "relationships"]:
		if not await finish_dialogue(): return false
		if world.panel.session.section == "home":
			if action in ["events", "relationships"] and not await npc_press("profile"): return false
			if action == "topics":
				if not await npc_press("chat") or not await finish_dialogue(): return false
	for button: Button in world.panel._buttons:
		if button.get_meta("npc_action", "") == action and (id == "" or button.get_meta("npc_payload", {}).get("id", "") == id):
			if not check(not button.disabled, "NPC 按钮可用 " + action + " " + id): return false
			button.pressed.emit()
			await process_frame
			return true
	return check(false, "缺少实际 NPC 按钮 " + action + " " + id)

func career_press(command: String, event_id := "") -> bool:
	for button: Button in main.npc_career_panel._buttons:
		if button.get_meta("career_command", "") == command and (event_id == "" or button.get_meta("career_event", {}).get("id", "") == event_id):
			if not check(not button.disabled, "职业按钮可用 " + command): return false
			button.pressed.emit()
			await process_frame
			return true
	return check(false, "缺少实际职业按钮 " + command + " " + event_id)

## 业务/存档专项的 presenter 入口，不作为地理可达证据。
func open_npc(id: String) -> bool:
	await close_modals()
	return check(world.open_npc(id).get("ok", false), "正式 presenter 打开 " + id)

func close_modals() -> void:
	world.cancel_session()
	main.shop_panel.close()
	main.npc_career_panel.close()
	main.hud.world_actions.close(true)
	if main.hud.is_panel_open(): main.hud.toggle_panel()
	if main.building_controller.active: main.building_controller.close()
	await frames(2)

func finish_dialogue() -> bool:
	for step in 120:
		var dialogue: Dictionary = main.npc_service.dialogue_state()
		if not dialogue.active: return true
		if not dialogue.typing and dialogue.page.has("choices"):
			if not await npc_press("choice", dialogue.page.choices[0].id): return false
		else:
			if not await npc_press("advance"): return false
	return check(false, "对白必须有限步完成，不能静默跳过")

func open_career(id: String, action: String) -> bool:
	if not await open_npc(id): return false
	if not await finish_dialogue(): return false
	if not await npc_press("function"): return false
	var snapshot: Dictionary = main.npc_career_panel.panel_snapshot()
	return check(snapshot.open and snapshot.npc_id == id and snapshot.action_id == action
		and not world.is_modal() and main.hud._external_modal, "Main 路由至实际职业面板 " + action)

func buy(id: String, product_id: String, amount := 1) -> bool:
	if not await open_npc(id): return false
	if not await finish_dialogue(): return false
	if not await npc_press("vendor"): return false
	var shop_id: String = Catalog.get_npc(id).shop_id
	var panel = main.shop_panel
	var shop: Dictionary = main.shop_service.shop_snapshot(shop_id)
	if not check(panel.is_open() and panel._shop_id == shop_id and panel._title.text == shop.display_name
		and panel._title.is_visible_in_tree() and not main.hud.is_panel_open(), "flower/general 标题正确且不打开旧 HUD " + shop_id): return false
	check(panel._title.text == ("小花花店" if shop_id == "shop_flower" else "阿店海上商店"), "商店标题使用新姓名 " + shop_id)
	check(panel._inventory == economy.inventory and main.shop_service.inventory == economy.inventory, "商店使用真实同一个 Inventory")
	var found := false
	for button: Button in panel._product_buttons:
		if button.get_meta("product_id") == product_id:
			button.pressed.emit()
			found = true
	if not check(found, "正式商品存在 " + product_id): return false
	for i in amount - 1: panel._plus.pressed.emit()
	var quote: Dictionary = main.shop_service.quote(shop_id, product_id, amount)
	if not check(quote.ok and not panel._buy.disabled, "真实报价允许购买 " + product_id): return false
	var npc_before: Dictionary = main.npc_service.to_dict()
	var expected: Dictionary = economy.inventory.all()
	expected.coins = int(expected.get("coins", 0)) - int(quote.total_cost)
	expected[quote.item] = int(expected.get(quote.item, 0)) + amount
	panel._buy.pressed.emit()
	await process_frame
	check(economy.inventory.all() == expected, "购买精确扣瓶盖并给物品 " + product_id)
	check(main.npc_service.to_dict() == npc_before and panel._feedback.text.contains("已购入"), "购买不由 NPC 再扣款或加好感")
	await close_modals()
	return true

func run() -> void:
	if not await boot():
		await finish(); return
	section("travel")
	await travel()
	section("homes-and-interactions")
	await homes_and_interactions()
	section("transactions-and-stories")
	await transactions_and_stories()
	section("careers")
	await careers()
	for required in ["travel", "shore-homes", "five-click-e", "two-hails", "sea-supply-travel", "transactions-stories", "careers"]:
		check(required in completed_sections, "必测闭环完成 " + required)
	await finish()

func travel() -> void:
	if not landing_fixture("zone1"): return
	await frames(3)
	check(main._boat_key_action() == "board", "家园船壳触发区提供上船动作")
	await key(KEY_E)
	if not await until(func(): return main.actor_controller.state_id() == "boat_idle", 8.0, "真实 E 上船"): return
	if not await manual_sail_to("rooftop_ranch", "main", "手动划船到天台"): return
	if not await until(func(): return at_berth(harbor.landing_point("main")), 3.0, "船壳进入天台泊位触发区"): return
	await key(KEY_E)
	if not await until(func(): return main.actor_controller.mode() == 0 and not main.actor_controller.walking(), 8.0, "真实 E 从消防梯泊位上岸"): return
	var stand: Vector3 = harbor.landing_point("main").stand_position()
	check(main.player.global_position.distance_to(stand) < 0.3
		and harbor.area_at(main.player.global_position, 0.5) != null
		and state.current_zone == harbor.zone_id and main.player.global_position.y < roof_hub().y - 2.0, "E 上岸落在消防梯下平台，不直接落到屋顶")
	var roof := roof_hub()
	var route: Array = harbor.ground_space.native_route(main.player.global_position, roof)
	check(route.size() >= 4, "原 Walk_rooftop_ranch_access 路线经过消防梯和楼顶入口")
	if not await walk_to(roof, "从消防梯下平台真实爬至天台铺面"): return
	check(roof_support(main.player.global_position), "爬楼后角色踩在真实永久铺面")
	completed_sections.append("travel")

func homes_and_interactions() -> void:
	if state.current_zone != "rooftop_ranch" or main.actor_controller.mode() != 0 or not "travel" in completed_sections:
		check(false, "旅行失败不能用天台瞬移掩盖"); return
	if not await settle_schedules("七 NPC 真实日程落位"): return
	var roster: Array = main.npc_service.roster()
	var homes := 0
	var interactions := 0
	var hails := 0
	var visit_order := ["npc_ji_chen", "npc_bai_shi", "npc_bao_he", "npc_nan_zhi", "npc_hua_yi", Ticket.GARDENER, Ticket.CAPTAIN]
	roster.sort_custom(func(a, b): return visit_order.find(a.id) < visit_order.find(b.id))
	for npc: Dictionary in roster:
		var id: String = npc.id
		section("走访 " + id)
		await close_modals()
		check(npc_supported(id) and not world.world_snapshot().residents[id].fallback,
			"居民真实日程落位所属站点且无静默回退 " + id)
		if id == "npc_bao_he" and not await sail_to_supply(): continue
		if id == "npc_nan_zhi":
			# 浮店到隧道不计入两个实航段。从正式隧道泊位起步，之后全程实走至西翼。
			if not landing_fixture("tunnel_floor_01"): continue
			await frames(6)
		var anchors: Dictionary = provider.anchor_snapshot()
		var home_id: String = provider.canonical_anchor_for_npc(npc.home_anchor, npc)
		if not check(anchors.has(home_id) and anchors[home_id].npc_id == id, "聚合 provider 提供本人 home Marker " + id): continue
		var home: Dictionary = anchors[home_id]
		if Ticket.HAIL_RADIUS.has(id):
			if check(home.zone_id == garden_site.zone_id, "隔水居民归属花园 " + id) and await hail_resident(id): hails += 1
			continue
		var site = main._zone_nodes.get(home.zone_id)
		if not check(site != null and state.current_zone == home.zone_id, "玩家与 home 同属真实区块 " + id): continue
		if site == harbor and not await walk_to(roof_hub(), "回到牧场公共路径 " + id): continue
		if not check(not site.ground_space.route(main.player.global_position, home.position).is_empty(), "公共路径连通 home Marker " + id): continue
		if not await walk_to(home.position, "实际走至 home Marker " + id): continue
		homes += 1
		if not await click_resident(id, false): continue
		if not await finish_dialogue(): continue
		check(main.npc_service.npc_snapshot(id).runtime.last_talk_day == main.world_clock.day, "本人实际交谈结算 " + id)
		await close_modals()
		if not await key_resident(id): continue
		await close_modals()
		if id == "npc_bao_he": await verify_heave()
		interactions += 1
	if check(homes == 5, "牧场两人、浮店及隧道两层各自 home 实走到达"): completed_sections.append("shore-homes")
	if check(interactions == 5, "五位岸上居民均完成点击/实走/对白/E"): completed_sections.append("five-click-e")
	if check(hails == 2 and hails + interactions == 7, "两位停船喊话，与近距合计七人"): completed_sections.append("two-hails")
	await close_modals()

func settle_schedules(label: String, seconds := 40.0) -> bool:
	if not await until(func():
		for row in world.world_snapshot().residents.values():
			if row.remaining_waypoints > 0: return false
		return true, seconds, label): return false
	# 停步也可能是受阻清空了路径，必须等实际运动结束再核对目标和回退状态。
	check_current_schedules()
	return true

func check_current_schedules() -> void:
	var clock: Dictionary = main._npc_world_query()
	var anchors: Dictionary = provider.anchor_snapshot()
	for id in Catalog.ids():
		var npc: Dictionary = Catalog.get_npc(id)
		var available: Dictionary = anchors.duplicate()
		for rule in npc.schedule: available.erase(str(rule.anchor))
		for rule in npc.schedule:
			var canonical: String = provider.canonical_anchor_for_npc(str(rule.anchor), npc)
			if anchors.has(canonical): available[str(rule.anchor)] = anchors[canonical]
		var expected: Dictionary = main.npc_service.schedule_at(id, clock, available)
		if not check(expected.get("ok", false), "当前时钟/天气可解析日程 " + id): continue
		var route: Dictionary = world._routes.get(id, {})
		if not check(not route.get("fallback", true), "当前日程不 fallback " + id):
			print("[npc-schedule] ", clock, " expected=", expected, " actual=", world.world_snapshot().residents[id], " target=", route.get("target"))
		check(route.get("requested_anchor") == expected.get("requested_anchor")
			and route.get("action") == expected.get("action"), "实际意图匹配当前日程而非旧场地假设 " + id)
		var target: Dictionary = route.get("target", {})
		if not check(not target.is_empty(), "当前日程有真实目标 " + id): continue
		var canonical: String = provider.canonical_anchor_for_npc(str(expected.anchor_id), npc)
		if not check(target.get("anchor_id") == canonical and anchors.has(canonical), "当前日程锚点来自实际聚合 provider " + id): continue
		var body = world.actor(id)
		var point: Vector3 = anchors[canonical].position
		var offset: Vector3 = body.global_position - point
		check(body.is_visible_in_tree() and npc_supported(id) and Vector2(offset.x, offset.z).length() <= 0.035,
			"实际胶囊到达本人日程锚点 " + id + " 偏差=" + str(offset))
		if id == Ticket.GARDENER:
			# 日程 Marker 在畦土面；胶囊在同 XZ 处可能由木框而非土面托起。
			var feet := Ports.feet_on_scene(body, point)
			print("[npc-garden-support] anchor=", canonical, " offset=", offset, " feet=", feet, " body=", body.global_position)
			check(feet.is_finite() and absf(feet.y - body.global_position.y) <= 0.06, "豆豆脚底吻合畦边真实胶囊下扫")

func npc_site_position(id: String) -> Vector3:
	var body = world.actor(id)
	if id == "npc_bao_he": return sea_site.get_node("Objects").to_local(body.global_position)
	if id in ["npc_nan_zhi", "npc_hua_yi"]: return tunnel_site.to_local(body.global_position)
	if id in ["npc_mu_he", "npc_luo_yan"]:
		# 菜园桥与左楼顶共用作者根，但各自使用独立派生面。
		var garden: Node3D = main.get_node("World/SeaStructures/neon_garden_quarter")
		return garden.to_local(body.global_position)
	return harbor.to_local(body.global_position)

func npc_supported(id: String) -> bool:
	var body = world.actor(id)
	if id == Ticket.GARDENER:
		var deck = garden_site.get_node("Visual/GardenBridge/WalkGardenDeck")
		return deck.contains_position(body.global_position, 0.6)
	if id == Ticket.CAPTAIN:
		# 派生面承载路点，左楼顶实体层才承载角色。分别核对两面，不放宽 5 cm。
		var deck = garden_site.get_node("Visual/LeftBuilding/WalkLeftRoof")
		var projection: Vector3 = deck.surface_point(body.global_position)
		if not projection.is_finite() or not deck.contains_position(projection, 0.05): return false
		var feet := Ports.feet_on_scene(body, projection)
		return feet.is_finite() and feet.distance_to(body.global_position) <= 0.05 and not floor_hit(feet, garden_site).is_empty()
	if id in ["npc_nan_zhi", "npc_hua_yi"]:
		var floor_area = tunnel_site.get_node("SecondFloor" if id == "npc_nan_zhi" else "UpperGreenFloor")
		return floor_area.contains_position(body.global_position, 0.05) and solid_footing(body.global_position, tunnel_site)
	if id != "npc_bao_he": return roof_support(body.global_position)
	var area = sea_site.area_at(body.global_position, 0.05)
	return area != null and body.global_position.distance_to(area.surface_point(body.global_position)) < 0.01

func sail_to_supply() -> bool:
	await close_modals()
	if not await walk_to(harbor.landing_point("main").stand_position(), "原消防梯实走回船边"): return false
	if not check(main._boat_key_action() == "board", "天台泊位船壳触发区提供上船动作"): return false
	await key(KEY_E)
	if not await until(func(): return main.actor_controller.state_id() == "boat_idle", 8.0, "真实 E 从天台上船"): return false
	if not await manual_sail_to("sea_supply", "main", "手动划船到浮店"): return false
	if not await until(func(): return at_berth(sea_site.landing_point("main")), 3.0, "船壳进入浮店泊位触发区"): return false
	await key(KEY_E)
	if not await until(func(): return main.actor_controller.mode() == 0 and not main.actor_controller.walking(), 8.0, "真实 E 下船进入浮店甲板"): return false
	check(sea_site.area_at(main.player.global_position, 0.5) != null, "玩家有浮店实际甲板支撑")
	completed_sections.append("sea-supply-travel")
	return true

func at_berth(landing: Node3D) -> bool:
	var result: Dictionary = main._formal_berth_result(true)
	return main._berth_transfer.hull_at_berth(main.boat, landing) and result.has("point") and result.get("node") == landing

func steer(direction: Vector3) -> void:
	# 输入是真实 Main 采样的镜头相对轴；不写船速、航向、航行状态或坐标。
	var axes := [&"move_left", &"move_right", &"move_forward", &"move_back"]
	var vectors := [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
	for i in axes.size():
		var strength: float = direction.dot(main._camera_relative(vectors[i]))
		if strength > 0.001: Input.action_press(axes[i], strength)
		else: Input.action_release(axes[i])

func manual_sail_to(zone_id: String, landing_id: String, label: String) -> bool:
	section(label)
	var landing: Node3D = main._zone_nodes[zone_id].landing_point(landing_id)
	var park: Vector3 = landing.get_node("BoatPark").global_position
	var start: Vector3 = main.boat.global_position
	var course: Array[Vector3] = []
	if zone_id == "sea_supply":
		# 过南侧开阔水面绕过海上街机和花房，按浮店实际泊位转入。
		var outer := park + Vector3.BACK * 11.0
		course.append(Vector3(start.x + 30.0, start.y, outer.z))
		course.append(outer)
	course.append(park)
	var max_step := 0.0
	var previous := start
	var last_progress := start
	var stalled := 0
	var index := 0
	var deadline := Time.get_ticks_msec() + 110000
	main.cam.restore_follow(main.boat)
	send(KEY_SHIFT, true, true)
	while Time.get_ticks_msec() < deadline and stalled < 240 and not at_berth(landing):
		var offset := course[index] - previous
		offset.y = 0.0
		if index < course.size() - 1 and offset.length() < 3.0:
			index += 1
			continue
		steer(offset.normalized())
		await physics_frame
		var now: Vector3 = main.boat.global_position
		max_step = maxf(max_step, now.distance_to(previous))
		previous = now
		stalled += 1
		if now.distance_to(last_progress) > 0.35:
			last_progress = now
			stalled = 0
	steer(Vector3.ZERO)
	send(KEY_SHIFT, false, true)
	var contact = main.boat.shore_contact()
	print("[npc-sail] ", label, " from=", start, " via=", course, " actual=", previous,
		" max_step=", max_step, " contact=", contact.get_path() if is_instance_valid(contact) else "none", " berth=", main._formal_berth_result(true))
	if not check(at_berth(landing), label + " 实际进入目标泊位船壳触发区"): return false
	return check(max_step < 0.3 and main.boat.global_position.distance_to(start) > 3.0 and "sailing" in actor_states,
		label + " 使用手动方向与船壳扫掠实际位移，不传送")

func verify_heave() -> void:
	var frame: Node3D = sea_site.get_node("Objects")
	var body = world.actor("npc_bao_he")
	var local: Vector3 = frame.to_local(body.global_position)
	var roof_positions := {}
	for id in Catalog.ids():
		if id != "npc_bao_he": roof_positions[id] = world.actor(id).global_position
	var low := INF
	var high := -INF
	var max_error := 0.0
	var hotspot_error := 0.0
	var supported := true
	for sample in 480:
		await frames(1)
		low = minf(low, frame.position.y)
		high = maxf(high, frame.position.y)
		max_error = maxf(max_error, frame.to_global(local).distance_to(body.global_position))
		hotspot_error = maxf(hotspot_error, body.get_node("NpcInteractable").global_position.distance_to(body.global_position))
		supported = supported and npc_supported("npc_bao_he")
	check(sea_site.motion_enabled and is_equal_approx(sea_site.heave_amplitude + sea_site.secondary_amplitude, 0.145)
		and high - low > 0.15, "原0.145m升沉保持开启且实际观测到运动")
	check(max_error < 0.01 and hotspot_error < 0.003 and supported, "阿店角色与热点连续随支撑且脚不穿甲板")
	for id in roof_positions: check(world.actor(id).global_position.distance_to(roof_positions[id]) < 0.003, "浮店升沉不改变六人原站位 " + id)
	print("[npc-heave] range=", high - low, " actor_error=", max_error, " hotspot_error=", hotspot_error)

func transactions_and_stories() -> void:
	await close_modals()
	check(economy.inventory.add_all({"coins": 1000, "wood": 30, "parts": 20, "rope": 20, "seed": 10, "glass": 10, "shell": 10}), "真实 Inventory 测试资源夹具")
	var bought := await buy("npc_hua_yi", "flower_bundle")
	bought = await buy("npc_bao_he", "general_soil", 2) and bought
	if not await open_npc("npc_hua_yi"): return
	var count: int = economy.inventory.count("flower_bundle")
	var affinity: int = main.npc_service.npc_snapshot("npc_hua_yi").runtime.affinity
	var other: Dictionary = main.npc_service.npc_snapshot("npc_bao_he").runtime
	if not await npc_press("gifts"): return
	if not await npc_press("gift", "flower_bundle"): return
	check(economy.inventory.count("flower_bundle") == count, "礼物确认前不扣库存")
	if not await npc_press("confirm"): return
	check(economy.inventory.count("flower_bundle") == count - 1
		and main.npc_service.npc_snapshot("npc_hua_yi").runtime.affinity == affinity + 40
		and main.npc_service.npc_snapshot("npc_bao_he").runtime == other, "礼物仅由 Inventory 扣一次、好感给花序且不串经营者")
	await close_modals()
	var fixture: Dictionary = main.npc_service.to_dict()
	for id in Catalog.ids():
		fixture.graph.met[id] = true
		fixture.graph.affinity[id] = 500
	if not check(main.npc_service.from_dict(fixture).ok, "仅用 strict durable 快照设置剧情前置"): return
	var finished_events := 0
	var delivered := 0
	for event in Catalog.events():
		if event.kind != "personal" or event.conditions.has("events"): continue
		var id: String = event.npc_ids[0]
		if not await open_npc(id): continue
		var inventory_before: Dictionary = economy.inventory.to_dict()
		if not await npc_press("events"): continue
		if not await npc_press("event", event.id): continue
		if not await finish_dialogue(): continue
		check(economy.inventory.to_dict() == inventory_before, "剧情记录不冒充经济结算 " + event.id)
		var durable: Dictionary = main.npc_service.to_dict()
		check(durable.seen_events.has(event.id) and not durable.seen_events[event.id].choices.is_empty(), "真实剧情选择持久提交 " + event.id)
		if not await npc_press("back"): continue
		if not check(world.panel.panel_snapshot().section == "home", "剧情列表经实际返回按钮回主页 " + event.id): continue
		for request_id in event.effects.requests:
			var request: Dictionary = Catalog.get_request(request_id)
			var graph_before: Dictionary = main.npc_service.to_dict().graph
			var expected: Dictionary = economy.inventory.all()
			for item in request.costs: expected[item] = int(expected.get(item, 0)) - int(request.costs[item])
			if not await npc_press("requests"): continue
			if not await npc_press("request", request_id): continue
			if not await npc_press("confirm"): continue
			check(economy.inventory.all() == expected, "请求精确扣真实 Inventory " + request_id)
			var after: Dictionary = main.npc_service.to_dict()
			check(after.request_states[request_id].status == "completed", "请求由 NPC owner 完成 " + request_id)
			for npc_id in Catalog.ids():
				check(after.graph.affinity[npc_id] == graph_before.affinity[npc_id] + (40 if npc_id == request.npc_id else 0), "请求好感只给正确所有者 " + request_id + "/" + npc_id)
			delivered += 1
		finished_events += 1
	if check(bought and finished_events == 7 and delivered == 7, "两商店购买、礼物和七人剧情请求均执行"): completed_sections.append("transactions-stories")
	await close_modals()

func build_support_platform() -> String:
	# 平台与固定底板真实共边，培养土以其稳定ID为support；不放宽生产承载校验。
	var extent: Vector2 = BuildingCatalog.RECIPES.platform_5x5.footprint
	var request := {}
	var reason := "无完工平台"
	for row in BuildingCatalog.platform_rows_at_level(main.building.layout(), 0.0):
		var rect := BuildingCatalog.footprint_rect(row)
		for side: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN]:
			var center := rect.get_center() + side * (rect.size + extent) * 0.5
			request = {"kind": "platform_5x5", "px": center.x, "pz": center.y, "py": 0.0, "turn": 0, "support": ""}
			reason = main.building.can_place(request)
			if reason == "": break
		if reason == "": break
	if not check(reason == "", "正式初始底板存在合法共边位置：" + reason): return ""
	var result: Dictionary = main.building.begin(request)
	if not check(result.get("ok", false), "正式承载平台开工：" + str(result)): return ""
	var id := str(result.id)
	if not await until(func(): return not main.building.row(id).is_empty() and float(main.building.row(id).left) <= 0.0, 15.0, "正式承载平台实际完工"): return ""
	if not check(main.building_world.node_for(id) != null, "承载平台已有真实世界投影"): return ""
	return id

func careers() -> void:
	if not await open_career("npc_luo_yan", "ship"): return
	var level: int = economy.ship.ship_level
	var expected: Dictionary = economy.inventory.all()
	for item in economy.ship.ship_cost(): expected[item] = int(expected.get(item, 0)) - int(economy.ship.ship_cost()[item])
	if not await career_press("prepare"): return
	if not await career_press("confirm"): return
	check(economy.ship.ship_level == level + 1 and economy.inventory.all() == expected, "船职业实际调用 ShipService 并精确付费")
	if not await open_career("npc_ji_chen", "salvage"): return
	var wood: int = economy.inventory.count("wood")
	var parts: int = economy.inventory.count("parts")
	if not await career_press("prepare"): return
	if not await career_press("confirm"): return
	check(economy.inventory.count("wood") == wood + 3 and economy.inventory.count("parts") == parts + 2
		and economy.salvage.salvage_cooldown_left(Save.now_seconds()) > 0.0, "打捞职业实际奖励和冷却来自 Salvage owner")
	if not await open_career("npc_mu_he", "cultivation"): return
	if not await career_press("shop_general"): return
	check(main.shop_panel.is_open() and main.shop_panel._shop_id == "shop_general", "种植职业买种路由真实商店")
	if not await open_career("npc_mu_he", "cultivation"): return
	if not await career_press("open_plant"): return
	check(main.hud.is_panel_open() and main.hud._tab == "plant", "种植职业打开正式种植页")
	await close_modals()
	# 土壤归建造 owner；种植归 Farm owner，不在 NPC 面板里自造种植算法。
	if not landing_fixture("zone5"): return
	var support_id: String = await build_support_platform()
	if support_id.is_empty(): return
	var soil: int = economy.inventory.count("soil")
	var center: Vector2 = BuildingCatalog.footprint_rect(main.building.row(support_id)).get_center()
	var request := {"kind": "planter_small", "px": center.x, "pz": center.y, "turn": 0, "support": support_id}
	var placed: Dictionary = main.building.begin(request)
	if not check(placed.get("ok", false), "正式建造端口用购得土壤制作培养土：" + str(placed)): return
	check(economy.inventory.count("soil") == soil - int(BuildingCatalog.RECIPES.planter_small.cost.soil), "土壤由 BuildingService 扣除")
	if not await until(func(): return not main.building.row(str(placed.id)).is_empty() and float(main.building.row(str(placed.id)).left) <= 0.0, 12.0, "培养土真实施工完成"): return
	var plot = main.farm_field.find("dynamic/" + str(placed.id))
	if not check(plot != null and plot.farm_model == economy.farm, "真实培养土完成后绑定同一个 Farm"): return
	var seed_id: String = economy.farm.crop_def("lettuce").seed
	check(economy.inventory.add(seed_id, 1).ok, "播种资源夹具")
	var seeds: int = economy.inventory.count(seed_id)
	# 培养土位于刚刚真实完工的平台上，按正式支撑取周围可站点。
	var feet := Vector3.INF
	for i in 16:
		var target: Vector3 = plot.global_position + Vector3.BACK.rotated(Vector3.UP, TAU * i / 16.0) * 1.5
		feet = main._berth_transfer.safe_feet(main.player, target, 0.45, 0.45)
		if feet.is_finite(): break
	if not check(feet.is_finite(), "新培养土周围有胶囊净空"): return
	if not landing_fixture("zone5", feet): return
	await frames(8)
	main.interactor.refresh_now()
	if not check(main.player.is_on_floor() and main.interactor.is_within_reach(plot), "玩家站在平台上、培养土在实际触发区内"): return
	main._queue_plot_action(plot, "plant", "lettuce")
	if not await until(func(): return economy.farm.crop_of(plot.plot_id) == "lettuce", 20.0, "正式培养土经近距 Interactor 执行播种"): return
	check(economy.inventory.count(seed_id) == seeds - 1, "实际世界培养土端口播种并扣种，不由 NPC 持有作物")
	if not await open_career("npc_nan_zhi", "building"): return
	if not await career_press("open_building"): return
	check(main.building_controller.active and main.building_controller.service == main.building, "建造职业路由真实 BuildingController")
	if not await replay_archive(true): return
	if not await replay_archive(): return
	completed_sections.append("careers")
	await close_modals()

func replay_archive(cancel_early := false) -> bool:
	if not await open_career("npc_bai_shi", "archive"): return false
	# 进入职业前可能刚刚听完灯伯本人的新故事，从职业页开始核对只读性。
	var service = main.npc_service
	var before: Dictionary = service.to_dict()
	var inventory: Dictionary = economy.inventory.to_dict()
	var records: Array = main.npc_career_panel.panel_snapshot().view.events
	var authors := {}
	for entry in service.list_events():
		if entry.completed: authors[entry.id] = entry.npc_ids[0]
	var listed := {}
	for row in records:
		if row.completed: listed[row.id] = row.npc_id
	if not check(listed == authors and listed.size() == records.size() and listed.get("route_1") == Ticket.CAPTAIN,
		"档案只收录已完成事件，并按事件原作者署名"): return false
	if not check(not authors.has("route_3") and not service.start_event("route_3", true).ok
		and not service.dialogue_state().active, "未完成事件不能发起回看"): return false
	if not await career_press("replay_event", "route_1"): return false
	var dialogue: Dictionary = service.dialogue_state()
	var panel: Dictionary = world.panel.panel_snapshot()
	print("[npc-archive-owner] event=route_1 expected=", Ticket.CAPTAIN, " actual=", panel.get("npc_id"), " replay=", dialogue.get("replay"))
	if not check(panel.get("npc_id") == Ticket.CAPTAIN and dialogue.active and dialogue.replay
		and dialogue.dialogue_id == "route_1" and not main.npc_career_panel.is_open(), "实际回看船老大的故事，而非档案员对话"): return false
	for action in ["function", "vendor", "gifts", "requests", "chat", "relay", "program"]:
		check(not world.panel.session.command(action).ok and service.dialogue_state() == dialogue,
			"档案回看拒绝远程操作且不中断本页 " + action)
	if cancel_early:
		await key(KEY_ESCAPE)
	elif not await finish_dialogue(): return false
	return check(not world.is_modal() and not service.dialogue_state().active and not main.npc_career_panel.is_open()
		and not main.shop_panel.is_open() and service.to_dict() == before and economy.inventory.to_dict() == inventory,
		"取消或读完回看即关，不启动远端服务、不重发请求、奖励或好感")

func finish() -> void:
	section("清理并退出")
	for code in held_keys.keys(): send(int(code), false, true)
	if main != null and is_instance_valid(main):
		if is_instance_valid(harbor) and is_instance_valid(provider):
			check(harbor.transform.is_equal_approx(authored_roof_transform)
				and roof_provider.transform.is_equal_approx(authored_provider_transform)
				and sea_site.transform.is_equal_approx(authored_sea_transform)
				and tunnel_site.transform.is_equal_approx(authored_tunnel_transform)
				and garden_site.transform.is_equal_approx(authored_garden_transform), "所有操作后天台、隧道、浮店、花园根及天台 provider 手动 transform 未被改写")
		check(not main._autosave_on, "结束时仍禁止自动存档")
		check(equivalent(main.avatar_profile.to_dict(), profile_before), "所有 NPC 操作均未改玩家 profile")
		main.queue_free()
		await process_frame
	if not slot_before.is_empty():
		check(file_state(Save.SLOT_PATH) == slot_before.primary and file_state(Save.SLOT_PATH + ".bak") == slot_before.backup, "默认玩家槽位及备份字节未动")
	print("[%s] %d checks, %d failures" % [marker, checks, failures])
	finished = true
	quit(0 if failures == 0 else 1)
