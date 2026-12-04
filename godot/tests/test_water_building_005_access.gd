extends SceneTree

const Motor = preload("res://src/player/character_motor.gd")
const Acceptance = preload("res://tests/fixtures/berth_acceptance.gd")
const SCENE := "res://scenes/facilities/water_building_005.tscn"
const SITE := "World/SeaStructures/water_building_005"
const EPS := 0.03

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.set_physics_process(false)
	var site := main.get_node_or_null(SITE) as Node3D
	await physics_frame
	var zones := root.get_node_or_null("Zones")
	_check(site != null and site.scene_file_path == SCENE, "005 uses the authored facility scene")
	_check(site != null and main._zone_nodes.get("water_building_005") == site, "Main registers 005 as a scene-owned zone")
	_check(zones != null and zones.is_unlocked("water_building_005"), "005 is enabled in the default PlayScope")
	if site == null:
		_finish(main)
		return
	_check(site.get_node_or_null("OcclusionReveal") != null, "005 has the occlusion reveal component")
	var reveal := site.get_node("OcclusionReveal")
	_check(reveal.visual_path == NodePath("../Visual/Above") and FileAccess.get_file_as_string(SCENE).contains("palette_shell = true"), "reveal targets Above and keeps the shell palette")
	var berths: Array = site.landing_points()
	_check(berths.size() == 1, "005 has one authored berth")
	var berth := berths[0] as Node3D if not berths.is_empty() else null
	if berth == null:
		_finish(main)
		return
	var park := berth.get_node_or_null("BoatPark") as Marker3D
	var trigger := berth.get_node_or_null("DockEdge/DockingArea") as Area3D
	_check(park != null and trigger != null, "berth exposes boat park and hull trigger")
	_check(absf(site.to_local(berth.global_position).y - 2.0) < EPS, "stand is on the authored brick deck")
	var accepted := Acceptance.find(Acceptance.load_all(), str(main.get_path_to(site)))
	var dock_above: float = berth.global_position.y - Boat.WATER_LEVEL
	var park_above: float = park.global_position.y - Boat.WATER_LEVEL
	if Acceptance.is_accepted(accepted):
		# 用户手摆为准：泊位/停船位高出水面的量按登记值核对，不再要求贴水面。
		_check(Acceptance.dock_height_ok(accepted, dock_above),
			"dock height matches recorded acceptance: " + str(dock_above))
		_check(Acceptance.park_matches(accepted, park_above),
			"boat park height matches recorded acceptance: " + str(park_above))
	else:
		_check(absf(park_above) < EPS, "boat park is on the waterline")
	var ground: Node3D = berth.ground()
	_check(ground != null and ground.area_id == "water_building_005_dock", "berth owns the dock walk area")
	_check(zones.landings_of("water_building_005").size() == 1, "Zones receives the runtime berth snapshot")
	_check(site.get_node_or_null("Blockers") != null and site.get_node("Blockers").get_script() != null, "legacy water blockers remain registered")
	_check(site.get_node_or_null("Hull") != null, "legacy hull remains present")
	_check(_ray_support(site, Vector3(-2.2, 2.0, 1.4)), "physical first-floor support exists")
	_check(_ray_support(site, Vector3(-0.17, 2.0, 2.6)), "physical door threshold support exists")
	_check(not _ray_blocked(site, Vector3(-0.17, 2.0, 2.6), Vector3(-0.17, 2.0, 0.0)), "door centre remains open")
	var interior := site.get_node("WalkAreas/Walk_005_Interior") as Node3D
	_check(interior.contains_local(0.0, 0.0), "first-floor interior is a walkable area")
	var interior_goal := site.to_global(Vector3(-0.17, 2.008, 0.0))
	var route: Array[Vector3] = site.ground_space.native_route(berth.global_position, interior_goal)
	_check(not route.is_empty(), "dock and interior have a connected navigation route")
	main._title_active = false
	main._surface_has_focus = true
	main.actor_controller.restore_pose({"mode": 1})
	var boat: Boat = main.boat
	boat.place_at(park.global_position, park.global_rotation.y)
	for frame in 4:
		await physics_frame
	var pose := boat.global_transform
	var outward := Vector3(park.global_position.x - berth.global_position.x, 0, park.global_position.z - berth.global_position.z).normalized()
	var landing: Dictionary = {}
	var can_disembark := true
	if Acceptance.is_accepted(accepted):
		# 靠泊降级：不评船体净空、不要求 E 上岸，只核对交接确实仍不可用。
		landing = main._formal_berth_result(true)
		_check(not landing.has("point"), "005 disembark stays unavailable as recorded: " + str(landing))
		can_disembark = false
	else:
		_check(boat.hull_clear_at(pose) and not boat.test_move(pose.translated(outward * 6.0), -outward * 6.0), "boat clears the dock and the straight approach")
		landing = main._formal_berth_result(true)
		_check(landing.get("node") == berth and main._toggle_boat_by_key(), "formal E disembarks at 005: " + str(landing))
	await physics_frame
	if can_disembark:
		await _check_exterior_stair_walk(main, site, berth.global_position, true)
		await _walk_capsule(main, interior_goal)
	else:
		# 靠泊降级：没有合法下水起点，改为把角色放到首层室内合法站立面，
		# 仍验证室内行走面与楼层遮挡表现（这两项与靠泊无关）。
		print("[005] docking accepted-unavailable (dock_above=%+.3f m): 跳过下水与外梯物理行走，仅验室内行走面与楼层遮挡" % dock_above)
		main.actor_controller.restore_pose({"mode": 0,
			"player": [interior_goal.x, interior_goal.y + 0.02, interior_goal.z]})
		for _i in 24:
			await physics_frame
		# main.set_physics_process(false) 已在开头关掉，落地要靠控制器自己的 tick。
		for _i in 12:
			main.actor_controller.set_move_intent(Vector3.ZERO)
			main.actor_controller.tick(1.0 / Engine.physics_ticks_per_second)
		await _walk_capsule(main, interior_goal)
	await _check_reveal(main, site, reveal)
	if can_disembark:
		await _walk_capsule(main, berth.global_position)
		main._boat_key_left = 0.0
		main._boat_wait_for_neutral = false
		_check(main._toggle_boat_by_key() and main.actor_controller.mode() != 0, "formal E boards again from 005")
		await _check_boat_reveal(main, site, reveal)
	_finish(main)

func _check_exterior_stair_walk(main: Node3D, site: Node3D, berth_position: Vector3, walk_back := true) -> void:
	var actor: CharacterBody3D = main.player
	var approach := site.to_global(Vector3(-6.23, 2.0, 5.0))
	var landing := site.to_global(Vector3(-6.23, 7.137, -1.37))
	var residence := site.to_global(Vector3(-3.75, 7.137, -1.37))
	var space: Node3D = site.ground_space
	var reveal: Node3D = site.get_node("OcclusionReveal")
	var cam: Camera3D = main.cam
	cam.suspend_follow()
	cam.set_process(false)
	reveal.set_process(false)
	cam.global_position = site.to_global(Vector3(-15, 15, 15))
	var blend_samples := Vector2(1.0, 0.0)
	var captured_midway := false
	_check(not space.native_route(approach, residence).is_empty() and not space.native_route(residence, approach).is_empty(),
		"005 外梯、门口和二楼住宅的 WalkAreas 双向连通")
	if not walk_back:
		# 靠泊降级时没有合法的下水起点，物理上下梯这一步不评；结构与连通性上面已断言。
		# 用 print 记录而不是伪造通过。
		print("[005] docking accepted-unavailable: physical stair traverse skipped (no disembark start)")
		return
	await _walk_capsule(main, approach)
	var dt := 1.0 / Engine.physics_ticks_per_second
	var waypoints: Array[Vector3] = [landing, residence, landing, approach]
	var labels := ["上坡到转台", "穿门进入二楼", "出门回到转台", "下坡回到码头"]
	# 主场景里 005 有缩放，胶囊上坡时的水平速度也比平地低。
	var leg_budget := maxi(1, ceili(12.0 / dt))
	for leg in waypoints.size():
		var goal := waypoints[leg]
		var slope_bands := 0
		var continuous := true
		for frame in leg_budget:
			var before := actor.global_position
			var offset := goal - before
			var horizontal := Vector3(offset.x, 0.0, offset.z)
			if horizontal.length() < 0.10 and absf(offset.y) < 0.14 and actor.ground_contact:
				break
			main.actor_controller.set_move_intent(horizontal)
			main.actor_controller.tick(dt)
			var local := site.to_local(actor.global_position)
			continuous = continuous and before.distance_to(actor.global_position) < 0.15
			if local.z > -0.5 and local.z < 4.08 and (leg == 0 or leg == 3):
				var surface_y := lerpf(2.0, 7.137, (4.32 - local.z) / 5.18)
				if actor.ground_contact and absf(local.y - surface_y) < 0.12 and absf(local.x + 6.23) < 0.45:
					slope_bands |= 1 << clampi(int(local.y - 2.0), 0, 4)
			cam.look_at(actor.global_position + Vector3.UP)
			reveal.advance(dt)
			var blend: float = reveal.snapshot().story_progress
			if leg == 0 and blend > 0.03 and blend < 0.97:
				blend_samples = Vector2(minf(blend_samples.x, blend), maxf(blend_samples.y, blend))
				if not captured_midway and blend > 0.45 and DisplayServer.get_name() != "headless":
					captured_midway = true
					_hide_hud(main)
					await _shot("town05-stair-blend")
			await physics_frame
		main.actor_controller.set_move_intent(Vector3.ZERO)
		_check(actor.global_position.distance_to(goal) < 0.20 and actor.ground_contact and continuous,
			"005 玩家胶囊连续步行：%s，实际局部位置 %s" % [labels[leg], site.to_local(actor.global_position)])
		if leg == 0 or leg == 3:
			_check(slope_bands == 0b11111, "005 %s 时在坡面各高度带实际着地，采样掩码=%d" % [labels[leg], slope_bands])
		if leg == 1:
			var upper_state: Dictionary = reveal.snapshot()
			var upper_cut: Vector4 = reveal._story_values.get("story_floors", Vector4.ZERO)
			_check(upper_state.story_floor == 1 and upper_cut.w == 0.0 and upper_cut.x > 7.1 and upper_cut.y < 11.315,
				"in the residence the second floor stays while the rooftop is hidden")
			if DisplayServer.get_name() != "headless":
				await _shot("town05-second-floor")
	_check(blend_samples.x < 0.2 and blend_samples.y > 0.8, "the next storey fades in across the real exterior stair")
	if walk_back:
		await _walk_capsule(main, berth_position)

func _hide_hud(main: Node3D) -> void:
	for child in main.get_children():
		if child is CanvasLayer:
			child.visible = false

func _walk_capsule(main: Node3D, goal: Vector3) -> void:
	var actor: CharacterBody3D = main.player
	await physics_frame
	for frame in 320:
		var offset := goal - actor.global_position
		var horizontal := Vector3(offset.x, 0.0, offset.z)
		if horizontal.length() < 0.10 and absf(offset.y) < 0.14:
			break
		main.actor_controller.set_move_intent(horizontal)
		main.actor_controller.tick(1.0 / Engine.physics_ticks_per_second)
		if frame % 8 == 0:
			await physics_frame
	main.actor_controller.set_move_intent(Vector3.ZERO)
	_check(actor.global_position.distance_to(goal) < 0.30 and actor.ground_contact,
		"real capsule reaches 005 point " + str(goal) + " actual=" + str(actor.global_position))

func _ray_support(site: Node3D, local_point: Vector3) -> bool:
	var world_point := site.to_global(local_point)
	var query := PhysicsRayQueryParameters3D.create(world_point + Vector3.UP * 0.18,
		world_point - Vector3.UP * 0.18, Motor.SCENE_GROUND_LAYER)
	var hit := site.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and site.is_ancestor_of(hit.collider)

func _ray_blocked(site: Node3D, from_local: Vector3, to_local: Vector3) -> bool:
	var from := site.to_global(from_local + Vector3.UP * 0.75)
	var to := site.to_global(to_local + Vector3.UP * 0.75)
	var query := PhysicsRayQueryParameters3D.create(from, to, Motor.SCENE_GROUND_LAYER)
	var hit := site.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty()

func _check_reveal(main: Node3D, site: Node3D, reveal: Node3D) -> void:
	var cam: Camera3D = main.cam
	cam.set_process(false)
	cam.suspend_follow()
	cam.global_position = site.to_global(Vector3(5, 11, 16))
	cam.look_at(main.player.global_position + Vector3.UP)
	reveal.set_process(false)
	_check(reveal._subject == main.player and reveal._camera == cam, "Main injects the actual player and camera")
	# The live component may already have opened while we walked inside.
	reveal.configure_subject(null, cam)
	reveal.advance(1.0)
	var front := site.get_node("Visual/Above/首层 · 临街暖石灰墙与局部砖层") as MeshInstance3D
	var floor_mesh := site.get_node("Visual/Above/首层 · 厚楼板与浅色拼木") as MeshInstance3D
	var upper := site.get_node("Visual/Above/二层 · 暖灰边梁和承重楼板") as MeshInstance3D
	var original := front.get_surface_override_material(0)
	var floor_material := floor_mesh.get_surface_override_material(0)
	var above_material := upper.get_surface_override_material(0)
	var render := DisplayServer.get_name() != "headless"
	if render:
		for child in main.get_children():
			if child is CanvasLayer:
				child.visible = false
		await _shot("town05-interior-before")
	reveal.configure_subject(main.player, cam)
	reveal.advance(1.0)
	var ground_story: Dictionary = reveal.snapshot()
	var ground_cut: Vector4 = reveal._story_values.get("story_floors", Vector4.ZERO)
	_check(ground_story.story_mode == "room" and ground_story.story_floor == 0 and front.get_surface_override_material(0) != original, "the ground room exposes its own storey")
	_check(floor_mesh.get_surface_override_material(0) == floor_material and upper.get_surface_override_material(0) != above_material and ground_cut.w == 0.0, "solid floor and fully hidden upper storeys")
	if render:
		await _shot("town05-interior-after")
	reveal.configure_subject(null, cam)
	reveal.advance(1.0)
	_check(front.get_surface_override_material(0) == original and upper.get_surface_override_material(0) == above_material, "exact materials restore when the subject is released")
	reveal.configure_subject(main.player, cam)

func _check_boat_reveal(main: Node3D, site: Node3D, reveal: Node3D) -> void:
	var cam: Camera3D = main.cam
	cam.suspend_follow()
	cam.set_process(false)
	var boat: Boat = main.boat
	var deck := site.get_node("Visual/Above/水上 · 加宽不规则大砖铺面") as MeshInstance3D
	var front := site.get_node("Visual/Above/首层 · 临街暖石灰墙与局部砖层") as MeshInstance3D
	var deck_material := deck.get_surface_override_material(0)
	var front_material := front.get_surface_override_material(0)
	boat.place_at(site.to_global(Vector3(0, 2, -9)), 0)
	await physics_frame
	cam.global_position = site.to_global(Vector3(2.0, 12, 18))
	cam.look_at(main.player.global_position + Vector3.UP)
	if DisplayServer.get_name() != "headless":
		await _shot("town05-boat-before")
	await physics_frame
	await physics_frame
	var camera_pose := cam.global_transform
	reveal.advance(1.0)
	var cut: Dictionary = reveal.snapshot()
	var size: Vector2 = cut.radius_uv
	_check(cut.story_mode == "boat" and cut.boat_blocked and not cut.boat_hit.is_empty() and size.x >= 0.37 and size.y >= 0.45, "physics occlusion opens the wide building-sized window: " + str(cut.boat_hit))
	_check(cam.global_transform == camera_pose, "sightline query does not move the camera")
	_check(deck.get_surface_override_material(0) == deck_material and front.get_surface_override_material(0) != front_material, "the dock stays solid while geometry above it yields")
	if DisplayServer.get_name() != "headless":
		await _shot("town05-boat-after")
	cam.global_position = site.to_global(Vector3(0, 9, -18))
	cam.look_at(main.player.global_position + Vector3.UP)
	await physics_frame
	await physics_frame
	reveal.advance(1.0 / 60.0)
	_check(not reveal.snapshot().boat_blocked and reveal.snapshot().story_mode == "boat", "a brief ray miss does not flash the facade back")
	for frame in 9:
		await physics_frame
	reveal.advance(1.0)
	_check(reveal.snapshot().story_mode == "" and front.get_surface_override_material(0) == front_material, "sailing on the camera side restores the facade")
	await _row_past_building(main, site, reveal)

func _row_past_building(main: Node3D, site: Node3D, reveal: Node3D) -> void:
	var boat: Boat = main.boat
	var cam: Camera3D = main.cam
	var across := site.global_basis.x.normalized()
	var yaw := atan2(-across.x, -across.z)
	boat.place_at(site.to_global(Vector3(-8.1, 2, -10)), yaw)
	cam.global_position = site.to_global(Vector3(-8.1, 12, 18))
	cam.look_at(main.player.global_position + Vector3.UP)
	for frame in 3:
		await physics_frame
	# The brick deck extends past the facade: the old building envelope was
	# positive here even though the ray passes through open air.
	_check(not reveal.snapshot().boat_blocked, "a ray through the open waterside gap does not trigger on the footprint")
	boat.set_drive(Vector2(across.x, across.z), true)
	var dt := 1.0 / Engine.physics_ticks_per_second
	var hit_count := 0
	var lost_center_frames := 0
	var reached_exit := false
	for frame in ceili(10.0 / dt):
		await physics_frame
		var x := site.to_local(boat.global_position).x
		cam.global_position = site.to_global(Vector3(x, 12, 18))
		cam.look_at(main.player.global_position + Vector3.UP)
		reveal.advance(dt)
		if reveal.snapshot().boat_blocked:
			hit_count += 1
		if absf(x) < 2.0 and reveal.snapshot().story_mode != "boat":
			lost_center_frames += 1
		if x > 8.0:
			reached_exit = true
			break
	boat.stop_drive()
	for frame in 9:
		await physics_frame
		reveal.advance(dt)
	reveal.advance(1.0)
	_check(reached_exit and hit_count >= 15 and lost_center_frames == 0, "moving hull crosses the facade without losing the cutaway")
	_check(not reveal.snapshot().boat_blocked and reveal.snapshot().story_mode == "", "moving out beyond the facade clears the rays and restores the building")

func _shot(label: String) -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://outputs/" + label + ".png") == OK, "captured " + label)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", label)

func _finish(main: Node) -> void:
	current_scene = null
	root.remove_child(main)
	main.free()
	print("[water-building-005-access] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
