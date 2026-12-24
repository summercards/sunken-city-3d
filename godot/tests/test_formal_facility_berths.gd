extends SceneTree

const Transfer = preload("res://src/navigation/berth_transfer.gd")
const Acceptance = preload("res://tests/fixtures/berth_acceptance.gd")
# 速度、转向和墙角脱困共用木舟航程内的开阔水面。
const MOTION_ORIGIN := Vector3(180.0, Boat.WATER_LEVEL, 180.0)
var count := 0
var failures := 0
var acceptance := {}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	acceptance = Acceptance.load_all()
	var boat: Boat = main.boat
	var player: CharacterBody3D = main.player
	var state := root.get_node("GameState")
	var transfer := Transfer.new()
	var supports := {
		"zone1/main": "World/Zones/Zone1HomeHarbor/Models/太阳能木屋/太阳能木屋-海上区域/栈桥-暖木/BoardHullContact",
		"zone1/salvage": "World/Zones/Zone1HomeHarbor/Models/绞盘打捞台/SurfaceCollision",
		"zone2/main": "World/Zones/Zone2YokohamaStation/Models/unit_03/SurfaceCollision",
		"zone5/main": "World/Zones/Zone5AquaPlatform/WorkshopStarter/Dock/SurfaceCollision",
		"sea_supply/main": "World/SeaStructures/floating_shop/Visual/Structure/deck_001/DeckCollision",
		"rooftop_ranch/main": "World/SeaStructures/rooftop_ranch/Models/Pier_Dock_123/Solid",
		"neon_garden_quarter/main": "World/SeaStructures/neon_garden_quarter/Visual/StairFoot/SurfaceCollision",
		"rooftop_arcade/main": "World/SeaStructures/rooftop_arcade/Visual/deck_surface_002/DeckCollision",
		"tunnel_floor_01/tunnel_floor_01": "World/SeaStructures/tunnel_floor_01/StreetAndRail/dock_117/Solid",
		"coffehouse/main": "World/SeaStructures/coffehouse/WalkAreas/Walk_coffehouse_platform",
	}
	var seen := []
	var zone_ids := ["zone1", "zone2", "zone5", "sea_supply", "rooftop_ranch", "neon_garden_quarter", "rooftop_arcade", "tunnel_floor_01", "coffehouse"]
	for id in zone_ids:
		var zone: Node3D = main._zone_nodes[id]
		for berth: Node3D in zone.landing_points():
			var key := str(id) + "/" + str(berth.landing_id)
			seen.append(key)
			_check_mount(key, berth, main.get_node_or_null(supports.get(key, "")))
			var park := berth.get_node("BoatPark") as Marker3D
			boat.place_at(park.global_position, park.global_rotation.y)
			for frame in 4: await physics_frame
			var result := transfer.inspect(boat, player, berth, true, true)
			_check_approach(key, boat, berth, park)
			# 用户手摆是位置唯一真值：已登记为「靠泊降级」的泊位不再要求交接成功，
			# 改为核对登记的高度与不可用状态；数值一旦变化即失败，提醒更新本表。
			var accepted := Acceptance.find(acceptance, str(main.get_path_to(zone)))
			var dock_above := berth.global_position.y - Boat.WATER_LEVEL
			if Acceptance.is_accepted(accepted):
				_check(Acceptance.dock_height_ok(accepted, dock_above) and not result.has("point"),
					key + " stays unavailable as recorded: dock_above=" + str(dock_above)
					+ " recorded=" + str(accepted.get("dock_above_water")) + " " + str(result))
			else:
				_check(result.has("point"), key + " " + str(result) + " stand " + str(berth.global_position) + " park " + str(park.global_position))
			if result.has("point"):
				# The live handoff is allowed during propulsion. The accepted action
				# itself stops and parks the hull, so the query must not require rest.
				boat.set_drive(Vector2(0.0, -1.0))
				await physics_frame
				var moving_result := transfer.inspect(boat, player, berth, true, false)
				_check(moving_result.has("point"), key + " accepts moving hull in trigger")
				boat.stop_drive()
				main.actor_controller.restore_pose({"mode": 0, "player": [result.point.x, result.point.y, result.point.z]})
				state.landing_id = berth.landing_id
				state.enter_zone(id)
				await physics_frame
				var boarding := transfer.inspect(boat, player, berth, false, true)
				_check(boarding.has("point"), key + " boards " + str(boarding) + " " + str(player.global_position) + " " + str(result.point))
				main.actor_controller.restore_pose({"mode": 1})
			boat.place_at(park.global_position + Vector3(0, 0, 20), park.global_rotation.y)
			for frame in 3: await physics_frame
			_check(not transfer.hull_at_berth(boat, berth), key + " rejects distant hull")
	_check(seen.size() == supports.size() and supports.keys().all(func(key): return key in seen), "all authored berths were checked")
	await _check_floating_berth(main._zone_nodes.sea_supply, boat, player)
	var fishery: Node3D = main._fishery_visual
	fishery.apply_upgrade(true)
	var salvage: Node3D = main._zone_nodes.zone1.landing_point("salvage")
	var fishery_park := salvage.get_node("BoatPark") as Marker3D
	boat.place_at(fishery_park.global_position, fishery_park.global_rotation.y)
	for frame in 4: await physics_frame
	var fishery_result := transfer.inspect(boat, player, salvage, true, true)
	_check(fishery_result.has("point"), "upgraded fishery landing " + str(fishery_result))
	for id in ["floating_rest_stop", "water_building_001"]:
		var site := main.get_node("World/SeaStructures/" + id) as Node3D
		_check(_sweep_decorative_hull(boat, site), id + " stops a boat hull sweep at its placed position")
	main.set_physics_process(false)
	await _check_cruise_speeds(boat)
	await _check_open_water_turn(boat)
	await _check_wall_release(main, boat)
	current_scene = null
	root.remove_child(main)
	main.free()
	print("[formal-facility-berths] %d checks, %d failures" % [count, failures])
	quit(0 if failures == 0 else 1)

func _check_mount(key: String, berth: Node3D, support: Node3D) -> void:
	if support == null:
		_check(false, key + " missing dock support")
		return
	var dock := support.get_parent() as Node3D
	var old := dock.transform
	var points: Array[Node3D] = [berth, berth.get_node("BoatPark"), berth.get_node("DockEdge/DockingArea"), support]
	var local_poses: Array[Transform3D] = []
	for point in points:
		local_poses.append(dock.global_transform.affine_inverse() * point.global_transform)
	dock.position += Vector3(2, 0.2, -1)
	dock.rotate_y(0.25)
	for i in points.size():
		_check(points[i].global_transform.is_equal_approx(dock.global_transform * local_poses[i]),
			key + " dock carries " + str(points[i].name))
	dock.transform = old

func _check_approach(key: String, boat: Boat, berth: Node3D, park: Marker3D) -> void:
	var pose := Transform3D(Basis(Vector3.UP, park.global_rotation.y), boat.global_position)
	var outward := pose.origin - berth.global_position
	outward.y = 0
	outward = outward.normalized()
	var contact := KinematicCollision3D.new()
	_check(boat.hull_clear_at(pose) and boat.hull_clear_at(pose.translated(outward * 6.0))
		and not boat.test_move(pose.translated(outward * 6.0), -outward * 6.0, contact),
		key + " clear park and straight approach")

func _check_floating_berth(shop: Node3D, boat: Boat, player: CharacterBody3D) -> void:
	shop.motion_enabled = false
	shop.set_motion_time(0.0)
	var berth: Node3D = shop.landing_point("main")
	var park := berth.get_node("BoatPark") as Marker3D
	var trigger := berth.get_node("DockEdge/DockingArea") as Area3D
	var starting_heights := Vector3(berth.global_position.y, park.global_position.y, trigger.global_position.y)
	for time in [1.7, 5.1]:
		shop.set_motion_time(time)
		var heights := Vector3(berth.global_position.y, park.global_position.y, trigger.global_position.y)
		_check((heights - starting_heights).is_equal_approx(Vector3.ONE * float(shop.motion_snapshot().heave)),
			"floating deck carries the whole berth at phase " + str(time))
		boat.place_at(park.global_position, park.global_rotation.y)
		for frame in 4: await physics_frame
		var result := Transfer.new().inspect(boat, player, berth, true, true)
		_check(result.has("point") and is_equal_approx(result.get("dock_position", Vector3.INF).y, Boat.WATER_LEVEL),
			"boat transfers on the waterline at phase " + str(time))
	shop.set_motion_time(0.0)
	shop.motion_enabled = true

func _check_cruise_speeds(boat: Boat) -> void:
	var origin := MOTION_ORIGIN
	var fps := Engine.physics_ticks_per_second
	boat.place_at(origin, 0.0)
	boat.set_drive(Vector2.ZERO, true)
	await physics_frame
	_check(boat.is_still() and not boat.driving(), "Shift alone does not move the boat")
	boat.set_drive(Vector2.UP)
	for frame in fps * 2: await physics_frame
	var regular := boat.velocity.length()
	boat.set_drive(Vector2.UP, true)
	for frame in fps: await physics_frame
	var boost := boat.velocity.length()
	boat.set_drive(Vector2.UP)
	for frame in fps: await physics_frame
	var resumed := boat.velocity.length()
	print("[rowing-speed] regular=", regular, " boost=", boost, " resumed=", resumed)
	_check(absf(regular - 3.9) < 0.02, "ordinary cruise matches the former Shift speed")
	_check(absf(boost - regular * 1.5) < 0.02, "Shift cruise stays exactly 50% faster")
	_check(absf(resumed - regular) < 0.02, "releasing only Shift returns to ordinary cruise")
	var original_berth_query := boat.berth_query
	boat.place_at(origin, 0.0)
	boat.berth_query = func(_at: Vector3) -> Vector3: return origin + Vector3.FORWARD * 0.9
	boat.set_drive(Vector2.UP, true)
	for frame in int(fps * 0.5): await physics_frame
	_check(absf(boat.velocity.length() - 0.8) < 0.02, "Shift cannot bypass the close-berth speed limit")
	boat.berth_query = original_berth_query
	boat.stop_drive()

func _check_open_water_turn(boat: Boat) -> void:
	var origin := MOTION_ORIGIN
	for degrees in [90.0, 180.0]:
		boat.place_at(origin, 0.0)
		var target := Vector2.RIGHT.rotated(deg_to_rad(degrees - 90.0))
		boat.set_drive(target)
		var frames := 0
		while frames < 160:
			var bow := -boat.global_basis.z
			if Vector2(bow.x, bow.z).dot(target) >= cos(deg_to_rad(12.0)):
				break
			await physics_frame
			frames += 1
		print("[open-turn] degrees=", degrees, " seconds=", frames / float(Engine.physics_ticks_per_second))
		_check(frames <= (56 if degrees == 90.0 else 102), "open-water heading responds promptly from rest")

func _check_wall_release(main: Node3D, boat: Boat) -> void:
	var origin := MOTION_ORIGIN
	var wall := _wall(main, origin + Vector3(-0.25, 0, 0), Vector3(0.5, 4, 18))
	boat.place_at(origin + Vector3(1.61, 0, 0), 0.0)
	await physics_frame
	var start := boat.global_position
	boat.set_drive(Vector2(-1, -1), true)
	var clear := true
	for frame in 70:
		await physics_frame
		clear = clear and boat.hull_clear()
	print("[wall-release] slide=", boat.global_position - start, " yaw=", boat.global_rotation.y, " clear=", clear)
	_check(clear and start.z - boat.global_position.z > 0.6, "a blocked turn slides along the wall with the original steering input")
	_check(absf(boat.global_rotation.y) < 0.45, "sliding keeps the hull roughly parallel to the wall")

	_wall(main, origin + Vector3(4, 0, -3.41), Vector3(8, 4, 0.5))
	boat.place_at(origin + Vector3(1.61, 0, 0), 0.0)
	await physics_frame
	start = boat.global_position
	boat.set_drive(Vector2.DOWN)
	for frame in 210:
		await physics_frame
		clear = clear and boat.hull_clear()
	print("[wall-release] reverse=", boat.global_position - start, " yaw=", boat.global_rotation.y, " clear=", clear)
	_check(clear and boat.global_position.z > start.z + 1.0, "the hull backs out of a corner while its turn is blocked")
	boat.set_drive(Vector2.RIGHT)
	for frame in 150:
		await physics_frame
		clear = clear and boat.hull_clear()
	print("[wall-release] exit=", boat.global_position - start, " yaw=", boat.global_rotation.y, " clear=", clear)
	_check(clear and boat.global_position.x > start.x + 1.5 and -boat.global_basis.z.dot(Vector3.RIGHT) > 0.9,
		"the boat regains steering after clearing the corner")
	boat.place_at(origin + Vector3(1.61, 0, 0), 0.0)
	await physics_frame
	start = boat.global_position
	boat.set_drive(Vector2.UP)
	for frame in 74:
		await physics_frame
	_check(boat.hull_clear() and absf(boat.global_position.x - start.x) < 0.015 and boat.global_position.z > start.z - 0.07,
		"holding directly into the corner neither pushes through nor drifts sideways")
	wall.queue_free()

func _wall(parent: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 4096
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)
	body.global_position = at
	return body

func _sweep_decorative_hull(boat: Boat, site: Node3D) -> bool:
	var collider := site.get_node("HullCollision")
	var center := Vector3(site.global_position.x, boat.WATER_LEVEL, site.global_position.z)
	for direction in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var side: Vector3 = direction.cross(Vector3.UP)
		var yaw := atan2(-direction.x, -direction.z)
		for offset in [0.0, -3.0, 3.0, -6.0, 6.0]:
			var pose := Transform3D(Basis(Vector3.UP, yaw), center + side * offset - direction * 25.0)
			if not boat.hull_clear_at(pose):
				continue
			var contact := KinematicCollision3D.new()
			if boat.test_move(pose, direction * 28.0, contact) and contact.get_collider() == collider:
				return true
	return false

func _check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)
