extends SceneTree
## Climb both flights with the same CharacterBody used by the main scene.
const Save := preload("res://src/save/save_game.gd")
const Deck := preload("res://src/facilities/grove_deck.gd")
var route := [Deck.head(-.49,19.87), Deck.head(-.49), Vector3(-15.44,0,6.88),Vector3(-15.44,0,10.01),
	Vector3(-14.8,0,10.01),Vector3(-12,-1.58,10.01),Vector3(-5.2,-1.58,10.01),
	Vector3(-2.4,-3.12,10.01),Vector3(1,-3.12,10.01)]
var checks := 0
var failures := 0
var main
var garden: Node3D
var zone: Node3D
var actor: CharacterBody3D

func _init() -> void: _run.call_deferred()

func check(ok: bool,label: String) -> bool:
	checks += 1
	if not ok:
		printerr("FAIL [grove-deck] ",label)
		failures += 1
	return ok

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.set_process(false)
	main.set_physics_process(false)
	main.world_clock.paused = true
	for i in 4: await physics_frame
	actor = main.player
	garden = main.ranch.garden
	zone = main.get_node("World/SeaStructures/rooftop_ranch")
	var deck: Node3D = garden.deck
	var gate := zone.get_node("Models/WestGate")
	check(deck.global_transform.is_equal_approx(garden.cats.global_transform)
		and deck.global_transform.is_equal_approx(garden.porch.global_transform)
		and deck.global_transform.is_equal_approx(garden.trellis.global_transform),"cat bed, supper and vine share the shore")
	check(gate.global_position.distance_to(deck.to_global(Deck.head(0,21.04)))<.02,"west gate meets the arc")
	var broken := Save.encode(main)
	var repaired := broken.duplicate(true)
	repaired.ranch.completed = main.ranch.service.AREAS + ["construction"]
	repaired.progress.tasks.ranch = true
	check(Save.restore(main,repaired).ok,"legacy completed roof")
	check(gate.visible and gate.get_node("Solid").collision_layer==8192 and not deck.visible,"no stairs before first project")
	var hull := Transform3D(Basis.IDENTITY,garden.deck.to_global(Vector3(0,-3.34,10.6)))
	check(main.boat.hull_clear_at(hull),"boat can pass the unbuilt quay")
	for stage in [1,4,5]:
		var candidate := repaired.duplicate(true)
		candidate.time.day = 22
		candidate.ranch.grove = {"stage":stage,"since":22,"batches":0 if stage==1 else 10}
		var result := Save.restore(main,candidate)
		if not check(result.ok,"project loaded "+str(result)): break
		for i in 2: await physics_frame
		check(deck.visible and not gate.visible and gate.get_node("Solid").collision_layer==0,"open the original rail")
		check(not deck.supports_saved(garden.deck.to_global(garden.cats.BED)),"cat room is not a player spawn point")
		check(garden.to_global(garden.cats.shot_target()).distance_to(deck.to_global(garden.cats.center()-Vector3.UP*.055))<.001,"cat camera tracks the deck")
		check(deck.get_node("GardenTurf").visible==(stage==5) and deck.get_node("WindowFlowers").visible==(stage>=4),"planting phase")
		for point in route:
			var pos: Vector3 = garden.deck.to_global(point)
			check(zone.area_at(pos,.31)!=null,"walk support "+str(point))
			if point.z>7: check(deck.supports_saved(pos),"saved deck "+str(point))
		check(not zone.ground_space.route(garden.deck.to_global(route[0]),garden.deck.to_global(route[-1])).is_empty(),"roof and dock share navigation")
		check(not main.boat.hull_clear_at(hull),"sea-level piles stop the boat")
		if stage == 5 and DisplayServer.get_name()!="headless":
			await _picture()
		if stage == 4:
			_guard_probes()
			continue
		var start: Vector3 = garden.deck.to_global(route[0])
		main.restore_world_state({"mode":0,"zone":"rooftop_ranch","landing":"main","boat":[],"player":[start.x,start.y,start.z]})
		actor.set_scene_ground(true)
		for i in 3: await physics_frame
		for pos in route:
			if not await _walk(pos): break
		if failures: break
		var at_sea := Save.encode(main)
		check(Save.restore(main,broken).ok,"unrepaired restore")
		check(gate.visible and not deck.visible and deck.get_node("TimberFooting").collision_layer==0 and deck.get_node("PierHull").collision_layer==0,"clear actor and boat solids")
		var loaded := Save.restore(main,at_sea)
		check(loaded.ok and actor.global_position.distance_to(garden.deck.to_global(route[-1]))<.18,"sea-level recovery "+str(loaded))
		for i in 2: await physics_frame
		for i in range(route.size()-1,-1,-1):
			if not await _walk(route[i]): break
		if failures: break
	print("[grove-deck] %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)

# Drive the same capsule used in play towards both edges of the angled link,
# the top turn, the middle landing, and the very low bumpers at the water.
func _guard_probes() -> void:
	var deck: Node3D = garden.deck
	var probes := [
		[Vector3(-15.97,0,9.42),Vector3.LEFT],
		[Vector3(-14.,0,8.1),Vector3.RIGHT],
		[Vector3(-15.71,0,10.61),Vector3.BACK],
		[Vector3(-7.5,-1.58,10.53),Vector3.BACK],
		[Vector3(-.7,-3.12,10.53),Vector3.BACK],
		[Vector3(1.94,-3.12,9.24),Vector3.RIGHT]]
	for sign_x: float in [-1.,1.]:
		var a := Deck.head(sign_x*1.55,21.)
		var b := Vector3(-14.95+sign_x*1.55,0,6.78)
		var direction := Vector3.UP.cross(b-a).normalized()*sign_x
		probes.append([(a+b)*.5-direction*.67,direction])
	for probe in probes:
		var start: Vector3 = probe[0]
		var at := deck.to_global(start)
		main.actor_controller.restore_pose({"mode":0,"player":[at.x,at.y,at.z]})
		actor.set_scene_ground(true)
		var direction: Vector3 = (deck.global_basis*probe[1]).normalized()
		for tick in 42: actor.move_on_scene(direction*4.8,1./60.)
		var foot := deck.to_local(actor.global_position)
		check(actor.is_on_floor() and start.distance_to(foot)<.9 and absf(foot.y-start.y)<.09,
			"west edge at %s held player at %s"%[start,foot])

func _walk(target: Vector3) -> bool:
	var goal: Vector3 = garden.deck.to_global(target)
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	for i in 480:
		var delta := goal-actor.global_position
		var horizontal := Vector3(delta.x,0,delta.z)
		if horizontal.length()<.065 and absf(delta.y)<.18:
			return check(true,"capsule follows landing")
		actor.move_on_scene(horizontal.limit_length(2.8*dt)/dt,dt)
		if i%10==0: await physics_frame
	return check(false,"stopped at %s on the way to %s" % [garden.deck.to_local(actor.global_position),target])

func _picture() -> void:
	main.hud.hide()
	if main._title_active:
		main.title_camera.finish(main.cam)
		main._resume_after_avatar_or_title()
	main.hud.hide()
	main.weather_service.set_weather("clear")
	main.world_clock.seconds = 9*3600
	main.world_clock.changed.emit(main.world_clock.query())
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 41
	camera.global_position = garden.deck.to_global(Vector3(-9,5,24))
	camera.look_at(garden.deck.to_global(Vector3(-7,-1.25,9.9)))
	camera.make_current()
	for i in 16: await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://outputs"))
	check(root.get_texture().get_image().save_jpg("res://outputs/terrace.jpg",.95)==OK,"terrace screenshot")
	camera.queue_free()
