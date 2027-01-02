extends SceneTree
## Exercise the added roof and waterline in the formal scene with its hand-set transform.
const Save := preload("res://src/save/save_game.gd")
const Transfer := preload("res://src/navigation/berth_transfer.gd")
const DECK := 10.2
const CENTER := Vector2(-1.075, -1.145)
const RADIUS := 21.3
var checks := 0
var failures := 0
var main
var zone: Node3D
var home: Node3D
var actor: CharacterBody3D

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.set_physics_process(false)
	main.set_process(false)
	main.world_clock.paused = true
	actor = main.player
	zone = main.get_node("World/SeaStructures/rooftop_ranch")
	home = zone.get_node("Models/RoundHome")
	for i in 4: await physics_frame
	_check(zone.get_meta("asset_version") == "v017", "official round assembly")
	_check(not zone.has_node("Models/Frame_L2_slab"), "square shell retired")
	_check(zone.landing_points().size() == 1, "single original berth")
	var broken := Save.encode(main)
	_check_waterline()
	_check_foam()
	_check_boundary()
	_check_fixtures()
	_check_moved_berth(broken)
	_check_v016(broken)
	_check_fractures(broken)
	var next := broken.duplicate(true)
	next.ranch.completed = main.ranch.service.AREAS + ["construction"]
	next.progress.tasks.ranch = true
	_check(Save.restore(main, next).ok, "finished roof restored")
	_check_masks(next.ranch.completed)
	for i in 2: await physics_frame
	_check_boundary()
	_check_fixtures()
	if DisplayServer.get_name() != "headless":
		await _shore_shot()
	await _check_ramps()
	var path := [Vector2(1,-5.6),Vector2(1,-9),Vector2(1,-13),Vector2(2,-17.8),
		Vector2(-1,-20),Vector2(-7,-19),Vector2(-14,-14),Vector2(-18,-9),
		Vector2(-20,-5),Vector2(-20,3),Vector2(-17,9),Vector2(-10,14),
		Vector2(-3,18),Vector2(5,17),Vector2(11,13),Vector2(16,9),
		Vector2(18.3,4),Vector2(18.3,-6),Vector2(14,-12),Vector2(9,-17),
		Vector2(2,-18)]
	var begin := _world(path[0])
	main.restore_world_state({"zone":"rooftop_ranch", "landing":"main", "mode":0, "boat":[],
		"player":[begin.x, begin.y, begin.z]})
	actor.set_scene_ground(true)
	for i in 2: await physics_frame
	for spot: Vector2 in path:
		if not await _walk(spot): break
	var on_deck := Save.encode(main)
	_check(Save.restore(main, broken).ok, "restore ruin")
	_check(Save.restore(main, on_deck).ok and actor.global_position.distance_to(_world(path.back())) < .12,
		"saved footing on rear promenade")
	for i in 2: await physics_frame
	path.reverse()
	for spot: Vector2 in path:
		if not await _walk(spot): break
	_check(not zone.ground_space.native_route(zone.landing_point("main").global_position, _world(Vector2(0,-21))).is_empty(),
		"route from the berth to the far railing")
	current_scene = null
	root.remove_child(main)
	main.free()
	print("[round-home] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_masks(complete: Array) -> void:
	var count := 0
	for area: StringName in [&"west",&"center",&"east",&"tower_floor",&"greenhouse_floor"]:
		var slab: Node3D = home.fractured_floor(area)
		var repaired := complete.has(str(area))
		_check(slab is MeshInstance3D and slab.visible != repaired, "fractured slab mask " + area)
		for placement: Dictionary in zone.LAYOUT.data.placements:
			if placement.area != area or not str(placement.key).begins_with("deck_tile_"):
				continue
			var tile := zone.get_node("Models/"+str(placement.node)) as Node3D
			_check(tile.visible == repaired and (tile.get_node("Solid").collision_layer == 8192) == repaired,
				"original tile and support " + str(placement.node))
			count += 1
	_check(count == 49, "repair boundaries match 49 source tiles")

func _check_fractures(original: Dictionary) -> void:
	_check_masks([])
	var mixed := original.duplicate(true)
	mixed.ranch.completed = ["east", "tower_floor"]
	mixed.progress.tasks.ranch = true
	_check(Save.restore(main,mixed).ok, "restore mixed floor progress")
	_check_masks(mixed.ranch.completed)
	var animation := zone.get_node("BuildingAnimation") as AnimationPlayer
	var unlocked := original.duplicate(true)
	unlocked.progress.tasks.ranch = true
	_check(Save.restore(main,unlocked).ok,"enter the unrepaired roof")
	# Public saves reject busy scenes. Exercise the repair owner's slot-change
	# hook directly while the clip is playing, then load through Save at rest.
	for area: StringName in [&"west",&"center",&"east",&"tower_floor",&"greenhouse_floor"]:
		zone.restore_repairs([])
		_check(not zone.repairing(), "reset prior to " + area)
		var slab: Node3D = home.fractured_floor(area)
		var first: Node3D
		for entry: Dictionary in zone.LAYOUT.data.placements:
			if entry.area == area and str(entry.key).begins_with("deck_tile_"):
				first = zone.get_node("Models/"+str(entry.node))
				break
		if not _check(zone.play_repair(area), "play repair " + area):
			continue
		animation.advance(6.0/30.0)
		_check(slab.visible and not first.visible, "keep broken surface while lifting " + area)
		animation.advance(8.0/30.0)
		_check(not slab.visible and first.visible and first.get_node("Solid").collision_layer==0,
			"handoff before opening support " + area)
	zone.restore_repairs([])
	_check(Save.restore(main,original).ok,"restore the abandoned roof")
	_check_masks([])

func _world(point: Vector2) -> Vector3:
	return home.to_global(Vector3(point.x, DECK, point.y))

func _check_moved_berth(original: Dictionary) -> void:
	var berth: Node3D = zone.landing_point("main")
	var old_park := home.to_global(Vector3(17.54,6.80,12.58))
	for old: Vector3 in [Vector3(17.54,7.11,9.93),Vector3(10.37,8.74,8.97),Vector3(0,10.2,-26)]:
		var snapshot := original.duplicate(true)
		var feet := home.to_global(old)
		snapshot.game.mode = 0
		snapshot.game.zone = "rooftop_ranch"
		snapshot.game.landing = "main"
		snapshot.game.player = [feet.x,feet.y,feet.z]
		snapshot.game.boat = [old_park.x,Boat.WATER_LEVEL,old_park.z,home.global_rotation.y + PI/2.]
		var file := FileAccess.open("user://old-ranch.json",FileAccess.WRITE)
		file.store_string(JSON.stringify(snapshot))
		file.close()
		var result := Save.read_recoverable("user://old-ranch.json",main.save_registry,main._repair_world_pose)
		if not _check(result.ok and result.get("repaired",false), "migrate previous landing at %s" % old): continue
		_check(Save.restore(main,result.snapshot).ok and actor.global_position.distance_to(berth.global_position)<.1,
			"unsupported save relocated to new dock at %s" % old)
		_check(Transfer.planar(main.boat.global_position-berth.get_node("BoatPark").global_position)<.1,
			"saved boat follows shifted berth at %s" % old)
	_check(Save.restore(main,original).ok,"restore original slot")

func _check_v016(original: Dictionary) -> void:
	var berth: Node3D = zone.landing_point("main")
	var park := berth.get_node("BoatPark") as Marker3D
	var east := Vector3.RIGHT * 8.
	var old_park := park.global_position + east
	_check((zone.global_position + east).distance_to(Vector3(-76.98195,-79.10853,6.712494)) < .01,
		"entire tower moved eight world metres west")
	var submerged := zone.get_node("SubmergedLevels") as Node3D
	_check(home.global_transform.is_equal_approx(submerged.global_transform), "twenty lower floors move together")
	for here: Vector3 in [berth.global_position, _world(Vector2(18.3,4)), _world(Vector2(1,10))]:
		var old := here + east
		var snapshot := original.duplicate(true)
		snapshot.game.merge({"mode":0, "zone":"rooftop_ranch", "landing":"main",
			"boat":[old_park.x,Boat.WATER_LEVEL,old_park.z,park.global_rotation.y],
			"player":[old.x,old.y,old.z]},true)
		var file := FileAccess.open("user://old-ranch.json",FileAccess.WRITE)
		file.store_string(JSON.stringify(snapshot))
		file.close()
		var result := Save.read_recoverable("user://old-ranch.json",main.save_registry,main._repair_world_pose)
		if not _check(result.ok and Save.restore(main,result.snapshot).ok,"load previous berth %s" % here): continue
		_check(actor.global_position.distance_to(here) < .1 and
			Transfer.planar(main.boat.global_position - park.global_position) < .1, "berthed pair moved %s" % here)
		var again := Save.encode(main)
		_check(Save.restore(main,again).ok and actor.global_position.distance_to(here)<.1 and
			Transfer.planar(main.boat.global_position - park.global_position)<.1,"move only once %s" % here)
		snapshot.game.mode = 1
		snapshot.game.player = []
		_check(Save.restore(main,snapshot).ok and Transfer.planar(main.boat.global_position-old_park)<.1,
			"leave a freely sailing boat alone even at former park")
	_check(Save.restore(main,original).ok,"original world after v016 test")

func _check_ramps() -> void:
	for pair in [[Vector2(-15.7,8.4),Vector2(-15.7,5.62)],
			[Vector2(-15.7,-8.4),Vector2(-15.7,-5.62)],
			[Vector2(-19.1,5.65),Vector2(-16.,5.65)]]:
		var start := _world(pair[0])
		main.restore_world_state({"zone":"rooftop_ranch","landing":"main","mode":0,"boat":[],
			"player":[start.x,start.y,start.z]})
		actor.set_scene_ground(true)
		await physics_frame
		await _walk(pair[1],10.56)
		await _walk(pair[0])

func _check_boundary() -> void:
	var rails := home.get_node("SurfaceCollision/GuardRails")
	actor.set_scene_ground(true)
	actor.set_grounded_motion(true)
	# Press into both the joins and midpoints. The front opening feeds
	# an independently tested stair. WestGate is closed in these states.
	for i in range(-96,96):
		if i == 18: continue
		var radial := Vector2(sin(i * TAU / 192.),cos(i * TAU / 192.))
		var a := _world(CENTER + radial * 20.35)
		var b := _world(CENTER + radial * 22.35)
		_check(Transfer.new().safe_feet(actor, a, .2, .2).is_finite(), "footing inside arc %s" % i)
		var contact := KinematicCollision3D.new()
		_check(actor.test_move(Transform3D(Basis.IDENTITY, a+Vector3.UP*.015), b-a, contact)
			and (contact.get_collider() == rails or zone.is_ancestor_of(contact.get_collider())), "corner capsule sweep %s" % i)
		actor.global_position = a
		actor.velocity = Vector3.ZERO
		for tick in 24: actor.move_on_scene((b-a).normalized()*4.8,1./60.)
		var end := home.to_local(actor.global_position)
		_check(absf(end.y-DECK)<.06 and actor.is_on_floor() and Vector2(end.x,end.z).distance_to(CENTER)<21.04,
			"walk against arc %s stopped at %s" % [i,end])
		if abs(i-18)>7: _check(zone.area_at(b,.2) == null,"outside arc %s has no support" % i)

func _check_fixtures() -> void:
	var floor_body := home.get_node("SurfaceCollision/Roof")
	for fixture in ["Dome","Cistern","Turbine","Shelter"]:
		var piece := floor_body.get_node(fixture) as CollisionShape3D
		var origin := Vector2(piece.position.x, piece.position.z)
		_check(zone.area_at(_world(origin), .2) == null, "navigation excludes " + fixture)
		for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var outside: Vector2 = origin + direction * (piece.shape.radius + .65)
			var start := _world(outside) + Vector3.UP * .015
			var contact := KinematicCollision3D.new()
			_check(actor.test_move(Transform3D(Basis.IDENTITY, start), _world(origin)-_world(outside), contact)
				and contact.get_collider() == floor_body
				and floor_body.shape_owner_get_owner(floor_body.shape_find_owner(contact.get_collider_shape_index())) == piece,
				"collision with %s from %s" % [fixture, direction])

func _check_foam() -> void:
	_check(main._structure_shore_geometry(zone) == zone.get_node("Models"),
		"water contacts use model slices, independent of the placement rectangles")
	var live = main.water_node.shoreline
	var arc_samples := 0
	var stray_edges := 0
	for edge: Vector4 in live.segments:
		var a := home.to_local(Vector3(edge.x, Boat.WATER_LEVEL, edge.y))
		var b := home.to_local(Vector3(edge.z, Boat.WATER_LEVEL, edge.w))
		var radius := Vector2(a.x,a.z).distance_to(CENTER)
		if a.z > -8.0 or radius < RADIUS - .5 or radius > RADIUS + 1.:
			continue
		if absf(radius-RADIUS) < .08:
			arc_samples += 1
		if a.distance_to(b) > 1.42:
			stray_edges += 1
	_check(arc_samples >= 96 and not stray_edges,
		"curved waterline has %s contacts and %s oversized segments" % [arc_samples,stray_edges])

func _shore_shot() -> void:
	for child in main.get_children():
		if child is CanvasLayer: child.hide()
	main.weather_service.set_weather("clear")
	main.world_clock.seconds = 10*3600
	main.world_clock.changed.emit(main.world_clock.query())
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 40
	camera.global_position = home.to_global(Vector3(20, 33, -44))
	camera.look_at(home.to_global(Vector3(4, 9.6, -16)))
	camera.make_current()
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://outputs"))
	_check(root.get_texture().get_image().save_png("res://outputs/round-shore.png") == OK, "live waterline")
	camera.queue_free()

func _check_waterline() -> void:
	var hull := home.get_node("SurfaceCollision/Hull")
	var boat := main.boat as Boat
	for i in range(96):
		var direction := Vector2.from_angle(-TAU * i / 96.0)
		var start := _world(CENTER + direction * 28.)
		var end := _world(CENTER + direction * 19.)
		start.y = Boat.WATER_LEVEL
		end.y = start.y
		var contact := KinematicCollision3D.new()
		_check(boat.hull_clear_at(Transform3D(Basis.IDENTITY, start)), "water beyond hull %s" % direction)
		var hit := boat.test_move(Transform3D(Basis.IDENTITY, start), end-start, contact)
		_check(hit and (contact.get_collider() == hull or zone.get_node("Models/Pier_Dock_123").is_ancestor_of(contact.get_collider())), "boat hits true waterline %s (%s)" % [
			direction, contact.get_collider().get_path() if hit else "missed"])
		var xz := Vector2(end.x,end.z)
		_check(zone.water_block_rects.any(func(rect): return rect.has_point(xz)), "occupied water %s" % direction)

func _walk(point: Vector2, height := DECK) -> bool:
	var dt := 1.0 / Engine.physics_ticks_per_second
	for i in 1200:
		var offset := _world(point) - actor.global_position
		offset.y = 0
		if offset.length() < .065:
			return _check(absf(home.to_local(actor.global_position).y-height)<.06, "deck support at %s" % point)
		actor.move_on_scene(offset.limit_length(4.0*dt)/dt, dt)
		if i%12 == 0: await physics_frame
	return _check(false, "stopped at %s on route to %s" % [home.to_local(actor.global_position),point])

func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		printerr("FAIL [round-home] ", label)
		failures += 1
	return ok
