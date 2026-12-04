extends SceneTree

const Transfer = preload("res://src/navigation/berth_transfer.gd")
const Save = preload("res://src/save/save_game.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	var structures := main.get_node("World/SeaStructures")
	var zones := root.get_node("Zones")
	var state := root.get_node("GameState")
	var tunnel := structures.get_node_or_null("tunnel_floor_01") as Node3D
	if tunnel == null:
		printerr("FAIL tunnel missing from the sea structures in Main")
		quit(1)
		return
	_check(main._zone_nodes.get("tunnel_floor_01") == tunnel, "independent facility registration")
	_check(structures.get_node_or_null("town_harbor") == null and not main._zone_nodes.has("town"), "town is a planning area")
	_check(zones.is_unlocked("tunnel_floor_01"), "facility is enabled in the default scope")
	var street := tunnel.get_node("StreetAndRail")
	var deep := tunnel.get_node("Submerged") as Node3D
	_check(street.find_children("*", "Node3D", true, false).size() + deep.find_children("*", "Node3D", true, false).size() >= 415,
		"complete assembly and lower-floor supplements")
	_check(deep.get_child_count() > 95, "first-floor street and deep scenery are in the submerged group")
	_check(deep.find_children("*", "CollisionObject3D", true, false).is_empty(), "underwater pieces are visual only")
	var supplemental := tunnel.get_node("Submerged/SupplementalLowerGround")
	var lower_walls := tunnel.get_node("Submerged/LowerWalls")
	_check(supplemental.get_child_count() >= 23, "first-floor gaps and outer tile ring are filled")
	_check(lower_walls.get_child_count() >= 12, "lower building walls are restored around the footprints")
	_check(supplemental.find_children("*", "CollisionObject3D", true, false).is_empty()
		and lower_walls.find_children("*", "CollisionObject3D", true, false).is_empty(),
		"supplemental underwater repairs remain visual only")
	var collapsed := 0
	for tile: Node3D in supplemental.get_children():
		if tile.position.y < 0.0 or tile.rotation.x != 0.0 or tile.rotation.z != 0.0:
			collapsed += 1
	_check(collapsed >= 12, "outer tiles have varied slight collapse and tilt")
	var water_y := Boat.WATER_LEVEL
	var vertical_scale := tunnel.global_basis.y.length()
	_check(absf(tunnel.to_global(Vector3.UP * 5.59).y - water_y) < 0.001, "water datum at the second floor")
	_check(tunnel.get_node_or_null("FirstFloor") == null, "sunken first floor is not a shore walk area")
	_check(absf(tunnel.to_global(Vector3.UP * .30).y - water_y + 5.29 * vertical_scale) < .01, "first-floor street depth")
	var lowest := INF
	for piece: Node3D in deep.get_children():
		lowest = minf(lowest, piece.global_position.y)
	_check(absf(water_y - lowest - 15.0 * vertical_scale) < 0.02, "deep layout reaches 15 m scaled depth")
	var landing: Node3D = tunnel.landing_point("tunnel_floor_01")
	if landing == null:
		printerr("FAIL tunnel berth missing from facility registration")
		quit(1)
		return
	_check(landing.ground().zone_id == tunnel.zone_id and tunnel.get_node("SecondFloor").zone_id == tunnel.zone_id,
		"dock and railway walk areas belong to the facility")
	_check(zones.landings_of(tunnel.zone_id).size() == 1, "only the facility's berth is bound")
	var boat: Boat = main.boat
	var player: CharacterBody3D = main.player
	var park := landing.get_node("BoatPark") as Node3D
	boat.place_at(park.global_position, park.global_rotation.y)
	for i in 5:
		await physics_frame
	var transfer := Transfer.new()
	var result := transfer.inspect(boat, player, landing, true, true)
	_check(result.has("point"), "boat to second-floor dock " + str(result))
	_check(absf(landing.global_position.y - water_y - .30 * vertical_scale) < .01, "dock freeboard")
	if result.has("point"):
		var point: Vector3 = result.point
		main.actor_controller.restore_pose({"mode": 0, "player": [point.x, point.y, point.z]})
		await physics_frame
		_check(transfer.inspect(boat, player, landing, false, true).has("point"), "return to boat")
		state.enter_zone(tunnel.zone_id)
		state.landing_id = landing.landing_id
		var old_save: Dictionary = Save.encode(main)
		old_save.game.zone = "town"
		var restored: Dictionary = Save.restore(main, old_save)
		_check(restored.ok and state.current_zone == tunnel.zone_id and state.landing_id == landing.landing_id
			and player.global_position.distance_to(point) < .02, "legacy tunnel save preserves berth and footing " + str(restored))
		old_save.game.landing = "main"
		restored = Save.restore(main, old_save)
		_check(restored.ok and main.actor_controller.mode() == 1
			and Vector2(boat.global_position.x, boat.global_position.z).distance_to(Vector2(park.global_position.x, park.global_position.z)) < .02,
			"legacy town whitebox save resumes aboard " + str(restored))
	var space := player.get_world_3d().direct_space_state
	for sample in [Vector3(8,5.89,18.58), Vector3(8,5.89,15.4), Vector3(8,5.89,13.54),
			Vector3(8,5.89,12.28), Vector3(4.25,5.89,12.28), Vector3(2.55,5.89,12.28),
			Vector3(.85,5.916,12.28), Vector3(0,5.916,12.28), Vector3(-2.55,5.89,12.28),
			Vector3(-4.2,5.89,12.28), Vector3(-6.54,5.89,8.82)]:
		var target := tunnel.to_global(sample)
		var ray := PhysicsRayQueryParameters3D.create(target + Vector3.UP * .12, target - Vector3.UP * .13, 8192)
		var hit := space.intersect_ray(ray)
		_check(not hit.is_empty() and (hit.position as Vector3).distance_to(target) < .09, "support " + str(sample))
	_check(street.get_node_or_null("guard_126") == null, "marked dock-side railing and its collider are gone")
	for kept in ["guard_127", "fence_128", "fence_129"]:
		_check(street.has_node(kept + "/Solid"), "other dock and railway guards remain: " + kept)
	_check_cafe_collision(street, space)
	for id in ["street_deck_314", "street_deck_319", "street_deck_320"]:
		_check(_visual_top(street.get_node(id)) < 5.872, "street inset leaves a depth gap: " + id)
		_check(street.has_node(id + "/Solid"), "original street support remains: " + id)
	for id in ["ground_square_337", "ground_square_338"]:
		_check(_visual_top(deep.get_node(id)) < 0.284, "sunken plaza inset leaves a depth gap: " + id)
	var animation := tunnel.get_node("AnimationPlayer") as AnimationPlayer
	var clip := animation.get_animation("construction")
	for index in clip.get_track_count():
		var target := String(clip.track_get_path(index)).get_slice(":", 0)
		if not tunnel.has_node(target):
			_check(false, "orphaned construction track: " + target)
			break
	var piece := street.get_child(0) as Node3D
	var stairs := [street.get_node("RailStairFront"), street.get_node("RailStairTunnel")]
	var final_y := piece.position.y
	animation.play("construction")
	animation.seek(.1, true)
	_check(piece.position.y > final_y + 1.0, "construction begins above the completed pose")
	for stair in stairs:
		_check(stair.position.y > 9.0, "rail stair starts above the finished slot")
	animation.seek(8.5, true)
	_check(absf(piece.position.y - final_y) < .001, "construction returns to completed pose")
	for stair in stairs:
		_check(absf(stair.position.y - 5.269) < .001, "rail stair settles at the track bed")
	animation.stop(true)
	await _check_rail_escape(main, tunnel)
	await _check_night_lights(main, tunnel)
	if DisplayServer.get_name() != "headless":
		await _shot(tunnel, "rail_access_stairs", Vector3(0, 5.9, 12.28), Vector3(4, 7, 10), 13.0)
		await _shot(tunnel, "tunnel", Vector3(0, 11, 4), Vector3(38, 30, 56), 51.0)
		await _shot(tunnel, "rail_and_dock", Vector3(0, 9.1, 12), Vector3(19, 8, 40), 30.0)
		await _shot(tunnel, "submerged", Vector3(2, -1, 11), Vector3(24, 2, 32), 35.0, true)
	main.queue_free()
	await process_frame
	print("[town-tunnel] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _visual_top(piece: Node3D) -> float:
	var highest := -INF
	var visual := piece.get_node("Visual")
	for mesh: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		var bounds := mesh.get_aabb()
		for i in 8:
			highest = maxf(highest, piece.get_parent().to_local(mesh.to_global(bounds.get_endpoint(i))).y)
	return highest

func _check_cafe_collision(street: Node3D, space: PhysicsDirectSpaceState3D) -> void:
	var furniture := street.get_node("cafe_counter_282/FurnitureCollision") as StaticBody3D
	var posts := street.get_node("awning_blue_281/PostCollision") as StaticBody3D
	for body in [furniture, posts]:
		_check(body.collision_layer == 8192 and body.collision_mask == 0, "new solids are character-only")
		for shape: CollisionShape3D in body.get_children():
			var target := shape.global_position
			var ray := PhysicsRayQueryParameters3D.create(target + Vector3.UP * 0.035, target, 8192)
			ray.hit_from_inside = true
			var hit := space.intersect_ray(ray)
			_check(hit.get("collider") == body, "physical cafe fixture: " + String(shape.name))
	# A line between the counter and the table stays unobstructed, as does the
	# nearby outer walkway; the awning is not a room-sized invisible barrier.
	var cafe := furniture.get_parent() as Node3D
	for x in [0.0, 1.65]:
		var from := cafe.to_global(Vector3(x, 0.45, -0.27))
		var to := cafe.to_global(Vector3(x, 0.45, 0.30))
		var gap := PhysicsRayQueryParameters3D.create(from, to, 8192)
		_check(space.intersect_ray(gap).is_empty(), "cafe retains clear circulation at x=%s" % x)

func _check_night_lights(main: Node, tunnel: Node3D) -> void:
	var lamps := tunnel.get_node("InteriorNightLights").get_children()
	_check(lamps.size() == 6, "shop and residential interiors have six fixture lights")
	for phase in [[12.0, 0.0], [18.5, 0.5], [21.0, 1.0], [0.0, 1.0], [7.0, 0.0]]:
		main.daylight_rig.set_preview(phase[0])
		await process_frame
		await process_frame
		var correct := true
		for lamp: OmniLight3D in lamps:
			correct = correct and lamp.visible == (phase[1] > 0.0)
			if phase[1] == 0.5:
				correct = correct and lamp.light_energy > 1.0 and lamp.light_energy < 2.0
			elif phase[1] == 1.0:
				correct = correct and lamp.light_energy >= 2.5
			else:
				correct = correct and is_zero_approx(lamp.light_energy)
		_check(correct, "indoor fixture energy at hour %s" % phase[0])
	if DisplayServer.get_name() != "headless":
		for phase in [[14.0, "polish_day"], [19.5, "polish_night"]]:
			main.daylight_rig.set_preview(phase[0])
			await _shot(tunnel, phase[1], Vector3(0, 10.4, 11.5), Vector3(-23, 19, 34), 29.0)
	main.daylight_rig.clear_preview()

func _check_rail_escape(main: Node, tunnel: Node3D) -> void:
	main.set_physics_process(false)
	var controller = main.actor_controller
	var actor: CharacterBody3D = main.player
	var crossing := tunnel.to_global(Vector3(0, 5.916, 12.28))
	var walkway := tunnel.to_global(Vector3(3.6, 5.89, 12.28))
	var ground: Node3D = tunnel.ground_space
	for track_z in [8.5, 16.0]:
		var track := tunnel.to_global(Vector3(0, 5.269, track_z))
		_check(not ground.native_route(track, walkway).is_empty(), "route from rail bed to east walkway through stairs")
		controller.restore_pose({"mode": 0, "player": [track.x, track.y, track.z]})
		await physics_frame
		await _walk_to(controller, actor, crossing)
		await _walk_to(controller, actor, walkway)
		await _walk_to(controller, actor, crossing)
		await _walk_to(controller, actor, track)
	# Leave the actor next to the stairs for the close-up.
	await _walk_to(controller, actor, crossing)

func _walk_to(controller, actor: CharacterBody3D, goal: Vector3) -> void:
	var delta := 1.0 / Engine.physics_ticks_per_second
	for frame in 180:
		var offset := goal - actor.global_position
		var horizontal := Vector3(offset.x, 0.0, offset.z)
		if horizontal.length() < .09 and absf(offset.y) < .08:
			break
		controller.set_move_intent(horizontal)
		controller.tick(delta)
		if frame % 8 == 0:
			await physics_frame
	controller.set_move_intent(Vector3.ZERO)
	for frame in 12:
		controller.tick(delta)
	_check(actor.global_position.distance_to(goal) < .23 and actor.ground_contact,
		"walking capsule reaches %s and settles at %s" % [goal, actor.global_position])

func _shot(tunnel: Node3D, label: String, target: Vector3, offset: Vector3, size: float, underwater := false) -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = size
	camera.position = tunnel.to_global(target + offset)
	camera.look_at(tunnel.to_global(target))
	camera.make_current()
	var light: OmniLight3D
	if underwater:
		light = OmniLight3D.new()
		light.light_color = Color(0.39, 0.86, 1.0)
		light.omni_range = 68.0
		light.light_energy = 3.0
		root.add_child(light)
		light.global_position = tunnel.to_global(Vector3(4, -5.8, 15))
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var output := ProjectSettings.globalize_path("res://outputs/town_tunnel")
	DirAccess.make_dir_recursive_absolute(output)
	_check(root.get_texture().get_image().save_png(output.path_join(label + ".png")) == OK, "render " + label)
	camera.queue_free()
	if light:
		light.queue_free()

func _check(condition: bool, detail: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", detail)
