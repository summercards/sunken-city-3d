extends SceneTree
## Climb both flights with the same CharacterBody used by the main scene.
const Save := preload("res://src/save/save_game.gd")
const ROUTE := [Vector3(-15.44,.36,5.64),Vector3(-15.44,.36,10.01),
	Vector3(-14.8,.36,10.01),Vector3(-12,-1.58,10.01),Vector3(-5.2,-1.58,10.01),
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
	var gate := zone.get_node("Models/Rail_Section_067")
	var broken := Save.encode(main)
	var repaired := broken.duplicate(true)
	repaired.ranch.completed = main.ranch.service.AREAS + ["construction"]
	repaired.progress.tasks.ranch = true
	check(Save.restore(main,repaired).ok,"legacy completed roof")
	check(gate.visible and gate.get_node("Solid").collision_layer==8192 and not deck.visible,"no stairs before first project")
	var hull := Transform3D(Basis.IDENTITY,garden.to_global(Vector3(0,-3.34,10.6)))
	check(main.boat.hull_clear_at(hull),"boat can pass the unbuilt quay")
	for stage in [1,4,5]:
		var candidate := repaired.duplicate(true)
		candidate.time.day = 22
		candidate.ranch.grove = {"stage":stage,"since":22,"batches":0 if stage==1 else 10}
		var result := Save.restore(main,candidate)
		if not check(result.ok,"project loaded "+str(result)): break
		for i in 2: await physics_frame
		check(deck.visible and not gate.visible and gate.get_node("Solid").collision_layer==0,"open the original rail")
		check(not deck.supports_saved(garden.to_global(garden.cats.BED)),"cat room is not a player spawn point")
		check(deck.get_node("GardenTurf").visible==(stage==5) and deck.get_node("WindowFlowers").visible==(stage>=4),"planting phase")
		for point in ROUTE:
			var pos := garden.to_global(point)
			check(zone.area_at(pos,.31)!=null,"walk support "+str(point))
			if point.z>7: check(deck.supports_saved(pos),"saved deck "+str(point))
		check(not zone.ground_space.route(garden.to_global(ROUTE[0]),garden.to_global(ROUTE[-1])).is_empty(),"roof and dock share navigation")
		check(not main.boat.hull_clear_at(hull),"sea-level piles stop the boat")
		if stage == 5 and DisplayServer.get_name()!="headless":
			await _picture()
		if stage == 4: continue
		var start := garden.to_global(ROUTE[0])
		main.restore_world_state({"mode":0,"zone":"rooftop_ranch","landing":"main","boat":[],"player":[start.x,start.y,start.z]})
		actor.set_scene_ground(true)
		for i in 3: await physics_frame
		for pos in ROUTE:
			if not await _walk(pos): break
		if failures: break
		var at_sea := Save.encode(main)
		check(Save.restore(main,broken).ok,"unrepaired restore")
		check(gate.visible and not deck.visible and deck.get_node("TimberFooting").collision_layer==0 and deck.get_node("PierHull").collision_layer==0,"clear actor and boat solids")
		var loaded := Save.restore(main,at_sea)
		check(loaded.ok and actor.global_position.distance_to(garden.to_global(ROUTE[-1]))<.18,"sea-level recovery "+str(loaded))
		for i in 2: await physics_frame
		for i in range(ROUTE.size()-1,-1,-1):
			if not await _walk(ROUTE[i]): break
		if failures: break
	print("[grove-deck] %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)

func _walk(target: Vector3) -> bool:
	var goal := garden.to_global(target)
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	for i in 480:
		var delta := goal-actor.global_position
		var horizontal := Vector3(delta.x,0,delta.z)
		if horizontal.length()<.065 and absf(delta.y)<.18:
			return check(true,"capsule follows landing")
		actor.move_on_scene(horizontal.limit_length(2.8*dt)/dt,dt)
		if i%10==0: await physics_frame
	return check(false,"stopped at %s on the way to %s" % [garden.to_local(actor.global_position),target])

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
	camera.global_position = garden.to_global(Vector3(-9,5,24))
	camera.look_at(garden.to_global(Vector3(-7,-1.25,9.9)))
	camera.make_current()
	for i in 16: await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://outputs"))
	check(root.get_texture().get_image().save_jpg("res://outputs/terrace.jpg",.95)==OK,"terrace screenshot")
	camera.queue_free()
