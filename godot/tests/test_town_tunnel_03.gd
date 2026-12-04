extends SceneTree

const Transfer = preload("res://src/navigation/berth_transfer.gd")
const Acceptance = preload("res://tests/fixtures/berth_acceptance.gd")
const Motor = preload("res://src/player/character_motor.gd")
const Blocker = preload("res://src/world/blocker_set.gd")
const WalkAreaScript = preload("res://src/navigation/walk_area.gd")
const SCENE := "res://scenes/facilities/tunnel_floor_03.tscn"
const SITE := "World/SeaStructures/tunnel_floor_03"
const OUTPUT := "res://outputs/tunnel_floor_03"
const EPS := 0.002

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var main_source := load("res://scenes/main.tscn") as PackedScene
	if main_source == null:
		_check(false, "Main loads")
		_finish()
		return
	var main := main_source.instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	var west := main.get_node_or_null("World/SeaStructures/tunnel_floor_01") as Node3D
	var site := main.get_node_or_null(SITE) as Node3D
	if site == null or west == null:
		_check(false, "both town facilities are in Main")
		_finish()
		return
	_check(site.scene_file_path == SCENE, "03 uses its independent facility scene")
	# 位置以 main.tscn 的用户手摆为唯一真值：不再断言东西顺序、1:1 缩放或原点贴合水线，
	# 改为断言两条真实不变量——两栋的实体包围盒不重叠，且缩放均匀（防拖拽误拉）。
	_check(not _bounds(west).intersects(_bounds(site)), "03 and 01 do not overlap at their placed positions")
	var site_scale := site.global_basis.get_scale()
	_check(absf(site_scale.x - site_scale.y) < 0.02 and absf(site_scale.y - site_scale.z) < 0.02,
		"03 keeps a uniform scale: " + str(site_scale))
	_check(main._zone_nodes.get("tunnel_floor_03") == site, "Main registers 03")
	_check(root.get_node("Zones").is_unlocked("tunnel_floor_03"), "03 available from the full Main entry")
	_check_animation(site)
	main.set_physics_process(false)
	await _check_access(main, site)
	if DisplayServer.get_name() != "headless":
		main.world_clock.paused = true
		main.weather_service.paused = true
		for node in main.get_children():
			if node is CanvasLayer:
				node.hide()
		main.set_process(false)
		main.hover.hide_near_focus()
		await _shot(site, "town_context", Vector3(-30, 3.5, 1.5), Vector3(-1, 58, 64), 93.0)
		await _shot(site, "surface", Vector3(0, 5.3, 1.8), Vector3(-16, 16, 26), 31.0)
	current_scene = null
	root.remove_child(main)
	main.free()
	_finish()

func _bounds(node: Node) -> AABB:
	var result := AABB()
	var first := true
	for visual: VisualInstance3D in node.find_children("*", "VisualInstance3D", true, false):
		if not (visual is MeshInstance3D or visual is MultiMeshInstance3D):
			continue
		var box: AABB = visual.global_transform * visual.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result

func _check_animation(site: Node3D) -> void:
	var player := site.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if player == null or not player.has_animation("construction"):
		_check(false, "the facility has a construction clip")
		return
	var clip := player.get_animation("construction")
	_check(absf(clip.length - 9.0) < EPS, "construction preserves its nine-second duration")
	_check(not player.is_playing(), "the complete building is shown on launch")
	var target_root := player.get_node(player.root_node)
	var animated_targets: Dictionary = {}
	for track in clip.get_track_count():
		var path := clip.track_get_path(track)
		var target := target_root.get_node_or_null(NodePath(path.get_concatenated_names())) as Node3D
		if target == null:
			_check(false, "animation track has a scene target " + str(path))
			continue
		animated_targets[target] = target.transform
	_check(animated_targets.size() >= 496, "all existing upper components have animation")
	player.play("construction")
	player.seek(0.001, true)
	var rising := 0
	for target: Node3D in animated_targets:
		var pose: Transform3D = animated_targets[target]
		if target.position.y > pose.origin.y + 1.0:
			rising += 1
	_check(rising > 0, "the construction clip begins above the finished poses")
	player.seek(clip.length * 0.5, true)
	var in_flight := 0
	for target: Node3D in animated_targets:
		if not target.transform.is_equal_approx(animated_targets[target]):
			in_flight += 1
	_check(in_flight > 0 and in_flight < animated_targets.size(), "components land in staggered order")
	player.seek(clip.length, true)
	_check(animated_targets.keys().all(func(target: Node3D) -> bool:
		return target.transform.is_equal_approx(animated_targets[target])), "all targets return to finished transforms")
	player.stop(true)
	player.play("construction")
	player.seek(0.001, true)
	_check(animated_targets.keys().any(func(target: Node3D) -> bool:
		var final: Transform3D = animated_targets[target]
		return target.position.y > final.origin.y + 1.0), "construction replays")
	player.seek(clip.length, true)
	player.stop(true)

func _check_access(main: Node3D, site: Node3D) -> void:
	var zones := root.get_node("Zones")
	var accepted := Acceptance.find(Acceptance.load_all(), str(main.get_path_to(site)))
	var dock_above: float = 0.0
	var berths: Array = site.landing_points()
	if berths.size() != 1:
		_check(false, "03 has exactly one authored landing")
		return
	var berth := berths[0] as Node3D
	dock_above = berth.global_position.y - Boat.WATER_LEVEL
	_check(zones.landings_of("tunnel_floor_03").size() == 1 and berth.ground().zone_id == site.zone_id,
		"03 owns the landing and its ground")
	_check(Acceptance.dock_height_ok(accepted, dock_above),
		"dock height matches " + ("recorded acceptance" if Acceptance.is_accepted(accepted) else "0.30 m")
		+ ": " + str(dock_above))
	var dock := berth.ground().get_parent() as Node3D
	var park := berth.get_node_or_null("BoatPark") as Marker3D
	var area := berth.get_node_or_null("DockEdge/DockingArea") as Area3D
	if park == null or area == null:
		_check(false, "dock has its boat position and hull detection area")
		return
	var positions: Array[Vector3] = [berth.global_position, park.global_position, area.global_position]
	var original := dock.position
	# dock.position 是父级局部量；父级带旋转或缩放时，世界位移是 basis * RIGHT 而不是 RIGHT。
	var shift: Vector3 = dock.get_parent().global_transform.basis * Vector3.RIGHT
	dock.position += Vector3.RIGHT
	_check(berth.global_position.is_equal_approx(positions[0] + shift)
		and park.global_position.is_equal_approx(positions[1] + shift)
		and area.global_position.is_equal_approx(positions[2] + shift),
		"the landing, boat position and detection area move with the dock")
	dock.position = original
	var boat: Boat = main.boat
	var actor: CharacterBody3D = main.player
	boat.place_at(park.global_position, park.global_rotation.y)
	for i in 4:
		await physics_frame
	var transfer := Transfer.new()
	var result := transfer.inspect(boat, actor, berth, true, true)
	if Acceptance.is_accepted(accepted):
		# 已登记为靠泊降级：不要求交接成功，只核对仍不可用；结构行走仍继续检查。
		_check(not result.has("point"), "03 docking stays unavailable as recorded: " + str(result))
	else:
		_check(result.has("point"), "hull can transfer to 03's dock " + str(result))
	var outward := park.global_position - berth.global_position
	outward.y = 0.0
	outward = outward.normalized()
	var boat_pose := Transform3D(Basis(Vector3.UP, park.global_rotation.y), boat.global_position)
	var approach := boat_pose.translated(outward * 6.0)
	# 靠泊已登记降级时不评船体净空：船在水面、码头在水下，这条没有意义。
	if not Acceptance.is_accepted(accepted):
		_check(boat.hull_clear_at(boat_pose) and boat.hull_clear_at(approach)
			and not boat.test_move(approach, -outward * 6.0, null), "the boat can approach and park clear of solids")
	if result.has("point"):
		var point: Vector3 = result.point
		main.actor_controller.restore_pose({"mode": 0, "player": [point.x, point.y, point.z]})
		await physics_frame
		_check(transfer.inspect(boat, actor, berth, false, true).has("point"), "the player can return to the parked boat")
	var ground: Node3D = site.ground_space
	var samples := [
		Vector3(-1.5, .30, 4.6), Vector3(1.55, .30, 2.27),
		Vector3(-7.36, .30, 7.6), Vector3(-7.36, 5.4, -3.95),
		Vector3(-5.96, 5.4, -2.53), Vector3(6.7, 5.4, -3.08),
		Vector3(7.2, 10.5, -2.98), Vector3(.2, 10.5, -1.1),
	]
	for point: Vector3 in samples:
		var world_point := site.to_global(point)
		var ray := PhysicsRayQueryParameters3D.create(world_point + Vector3.UP * .20,
			world_point - Vector3.UP * .20, Motor.SCENE_GROUND_LAYER)
		var hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
		_check(not hit.is_empty() and site.is_ancestor_of(hit.collider), "physical support for 03 at " + str(point))
	var path := [berth.global_position, site.to_global(samples[0]), site.to_global(samples[2]),
		site.to_global(samples[3]), site.to_global(samples[5]), site.to_global(samples[6]), site.to_global(samples[7])]
	for index in range(1, path.size()):
		_check(not ground.native_route(path[index - 1], path[index]).is_empty(), "03 walkway route segment %d" % index)
	# Test real character motion over the four inclined runs and their joins.
	await _walk_stair(main, site, [Vector3(-7.36, .30, 7.7), Vector3(-7.36, 2.85, 1.93),
		Vector3(-7.36, 5.4, -3.85)])
	await _walk_stair(main, site, [Vector3(6.90, 5.4, -3.04), Vector3(6.91, 7.95, 3.66),
		Vector3(8.66, 7.95, 3.66), Vector3(8.66, 10.5, -2.95)])

func _walk_stair(main: Node3D, site: Node3D, points: Array) -> void:
	var actor: CharacterBody3D = main.player
	var controller = main.actor_controller
	var origin := site.to_global(points[0] as Vector3)
	controller.restore_pose({"mode": 0, "player": [origin.x, origin.y + 0.02, origin.z]})
	await physics_frame
	for index in range(1, points.size()):
		var goal := site.to_global(points[index] as Vector3)
		for frame in 220:
			var offset := goal - actor.global_position
			var horizontal := Vector3(offset.x, 0, offset.z)
			if horizontal.length() < .075 and absf(offset.y) < .12:
				break
			controller.set_move_intent(horizontal)
			controller.tick(1.0 / Engine.physics_ticks_per_second)
			if frame % 8 == 0:
				await physics_frame
		controller.set_move_intent(Vector3.ZERO)
		for frame in 12:
			controller.tick(1.0 / Engine.physics_ticks_per_second)
		_check(actor.global_position.distance_to(goal) < .24 and actor.ground_contact,
			"capsule reaches local %s and settles at %s" % [points[index], site.to_local(actor.global_position)])

func _shot(site: Node3D, name: String, target: Vector3, offset: Vector3, size: float) -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = size
	camera.global_position = site.to_global(target + offset)
	camera.look_at(site.to_global(target))
	camera.make_current()
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var output := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(output)
	var img := root.get_texture().get_image()
	_check(img != null and not img.is_empty() and img.save_png(output.path_join(name + ".png")) == OK,
		"capture " + name)
	camera.queue_free()

func _check(condition: bool, detail: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", detail)

func _finish() -> void:
	print("[town-tunnel-03] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
