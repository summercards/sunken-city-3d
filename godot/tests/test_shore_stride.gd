extends SceneTree
## Production character + native collision. The last section replays E on the actual home deck.
var checks := 0
var failures := 0
var actor
var control = preload("res://src/player/actor_controller.gd").new()
var world := Node3D.new()
var camera: Camera3D
var visual := DisplayServer.get_name() != "headless"

func _initialize() -> void: call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [shore-stride] ",label)

func solid(size: Vector3, pos: Vector3, tilt := 0.0) -> void:
	var block := StaticBody3D.new()
	block.collision_layer = actor.SCENE_GROUND_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	block.add_child(shape)
	block.position = pos
	block.rotation.z = tilt
	world.add_child(block)
	if not visual: return
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = actor._mat(Color("#b4cec1"))
	var view := MeshInstance3D.new()
	view.mesh = mesh
	block.add_child(view)

func step(frames: int) -> void:
	for i in frames:
		await physics_frame
		var dt := 1.0 / Engine.physics_ticks_per_second
		control.tick(dt)
		actor._process(dt)

func place(pos: Vector3) -> void:
	control.restore_pose({"mode":0,"player":[pos.x,pos.y,pos.z]})
	actor.rotation = Vector3.ZERO
	await step(6)

func shot(label: String, view := Vector3(3.65,1.24,2.4), focus := Vector3(0,1.0,0)) -> void:
	if not visual: return
	camera.global_position = actor.global_position + focus + view
	camera.look_at(actor.global_position + focus)
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img.save_png("res://outputs/stride-"+label+".png") == OK, label+" rendered frame")

func stride(rate: int) -> void:
	Engine.physics_ticks_per_second = rate
	await place(Vector3(-7,0.01,0))
	control.set_move_intent(Vector3.BACK)
	await step(rate / 10)
	var initial: float = control.move_velocity.z
	check(initial > 1.85 and initial < 2.0, "100 ms acceleration at %d Hz" % rate)
	await step(rate * 7 / 10)
	check(absf(control.move_velocity.z-2.8)<0.003 and actor.ground_contact, "full grounded walk")
	var phase: float = actor.walk_phase()
	var start: float = actor.position.z
	await step(rate / 5)
	check(absf(actor.position.z-start-0.56)<0.015, "real walk displacement at %d Hz" % rate)
	check(absf(fposmod(actor.walk_phase()-phase,TAU)/0.20-14.08)<0.08, "walk cadence")
	if rate == 60: await shot("01-walk")
	control.set_sprint_held(true)
	await step(rate)
	phase = actor.walk_phase()
	start = actor.position.z
	await step(rate / 5)
	check(absf((actor.position.z-start)/0.20-4.0768)<0.015 and actor.run_blend()>0.99,"jog displacement and blend")
	check(absf(fposmod(actor.walk_phase()-phase,TAU)/0.20-16.192)<0.08, "jog cadence")
	if rate == 60: await shot("02-jog")
	control.set_move_intent(Vector3.FORWARD)
	control.set_sprint_held(false)
	await step(1)
	check(absf(actor.rotation.y)>0.1 and control.move_velocity.z>0, "shoulders turn before reverse travel")
	if rate == 60:
		await step(2)
		await shot("03-turn", Vector3(1.4,1.8,4.2))
		await step(3)
	else: await step(rate / 10-1)
	check(control.move_velocity.z<0, "reverse travel within 100 ms")
	await step(rate / 2)
	start = actor.position.z
	control.set_move_intent(Vector3.ZERO)
	var ticks := 0
	while control.walking() and ticks < rate:
		await step(1)
		ticks += 1
	var glide: float = start-actor.position.z
	print("[stride] Hz=",rate," start=",initial," stop=",float(ticks)/rate," glide=",glide)
	check(ticks <= ceili(rate*0.25) and glide > 0.085 and glide < 0.16, "short braking without snapping")
	check(control.state_id()=="ashore_idle" and not actor.sprinting() and actor.walk_speed_ratio==0, "stationary feet")
	await step(rate/3)
	check(absf(actor.left_leg.rotation.x)<0.03 and absf(actor.right_leg.rotation.x)<0.03,"both feet settle")
	if rate == 60: await shot("04-stop", Vector3(3.65,1.24,-2.4))

func terrain() -> void:
	await place(Vector3(0,0.01,0))
	control.set_move_intent(Vector3.RIGHT)
	await step(60)
	check(actor.is_on_wall() and actor.position.x < 1.0 and absf(control.move_velocity.x)<0.01,"wall does not store normal velocity")
	check(actor.gait_weight<0.01 and absf(actor.right_leg.rotation.x)<0.01, "no running in place against a wall")
	control.set_move_intent(Vector3(1,0,1))
	await step(30)
	check(actor.position.z > 0.55 and actor.position.x < 1.0, "slide tangentially along wall")
	control.set_move_intent(Vector3.LEFT)
	await step(1)
	check(control.move_velocity.x<0.0,"immediate release from wall")
	await place(Vector3(7,0.03,0))
	control.set_move_intent(Vector3.RIGHT)
	await step(55)
	check(actor.ground_contact and actor.position.y>0.50 and control.move_velocity.x>2.75, "walkable 18 degree incline retains uphill intent")

func check_farm_feet() -> void:
	# Measure the skinned shoes in actor space, not the invisible capsule or the rest rig.
	for length in [0.0, 0.5, 1.0]:
		actor.apply_avatar({"morphs":{"leg_length":length}})
		for clip in ["planting", "watering"]:
			actor.play_action(clip)
			var worst := 0.0
			for frame in 20:
				actor._process(0.055)
				for leg in ["leg.L", "leg.R"]:
					var sole := INF
					for point in actor.limb_skinning.deformed_points(leg, "foot"):
						sole = minf(sole, (actor.body_pivot.transform * point).y)
					worst = maxf(worst, absf(sole))
			print("[stride] shoe deviation ", clip, " leg=", length, " metres=", worst)
			check(worst < 0.016, "shoes stay on deck %s, leg %.1f" % [clip, length])
			actor.cancel_action("sample_complete")
	actor.apply_avatar({})
	actor._process(0.0)

func gestures() -> void:
	await place(Vector3(-6,0.01,0))
	var pose: Transform3D = actor.global_transform
	var bed := preload("res://scenes/buildables/cultivation_bed_model.tscn").instantiate()
	world.add_child(bed)
	bed.global_position = actor.to_global(Vector3(0,0,1.22))
	actor.play_farm_action("planted")
	actor._process(0.52)
	check(actor.right_knee.rotation.x>0.85 and actor.body_pivot.position.y< -0.075, "low planting gesture")
	await shot("05-plant",Vector3(4.1,1.15,2.1),Vector3(0,0.94,0.38))
	actor._process(0.59)
	check(actor.action_playback().is_empty(), "plant finishes at 1.1 seconds")
	var soil: Vector3 = bed.global_position + Vector3.UP*0.33
	actor.play_farm_action("watered",{"soil":soil})
	actor._process(0.17)
	var pour = actor._actions.watering
	check(is_instance_valid(pour.tool) and pour.tool.visible, "hand-held can visible only during action")
	if is_instance_valid(pour.tool):
		check(pour.drops.all(func(d): return not d.visible), "no drops before lift")
		actor._process(0.38)
		var hand: Marker3D = actor.right_elbow.get_node("Hand")
		check(pour.grip.global_position.distance_to(hand.global_position)<0.001 and pour.grip.global_basis.x.y< -0.50,"can follows grip and tips down")
		check(pour.drops.any(func(d): return d.visible) and actor.right_knee.rotation.x==0,"upright sweep pours water")
		await shot("06-water",Vector3(4.1,1.15,2.1),Vector3(0,0.94,0.38))
		actor._process(0.57)
		check(not pour.tool.visible and actor.action_playback().is_empty(),"no tool after normal finish")
		actor.play_farm_action("watered")
		actor._process(0.5)
		actor.play_farm_action("planted")
		check(not pour.tool.visible, "replacement clears water and prop immediately")
		actor.play_farm_action("watered")
		actor._process(0.5)
		control.set_move_intent(Vector3.RIGHT)
		check(not pour.tool.visible and actor.action_playback().is_empty(),"movement interrupts watering")
		control.cancel()
	bed.free()
	actor._process(0.02)
	actor.celebrate()
	actor._process(0.38)
	check(actor.right_arm.rotation.z>2.2 and actor.body_pivot.position.y>0.1,"cheer lifts both arms")
	await shot("07-cheer",Vector3(1.2,0.74,4.5),Vector3(0,1.15,0))
	actor.end_celebration()
	check(actor.global_transform.is_equal_approx(pose) and actor.body_pivot.position.is_zero_approx(),"presentation leaves the gameplay root at rest")

func key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func wait_frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func deck() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on = false
	main._on_surface_focus_entered()
	var plot: Node3D = main.farm_field.find("home_plot")
	main.cam.set_process(false)
	var start := plot.global_position - plot.global_basis.z.normalized()*2.22
	var menu = main.hud.world_actions
	for how in ["turn","blur","menu","tap","hold"]:
		main.restore_world_state({"zone":"zone1","landing":"main","mode":0,"player":[start.x,start.y,start.z]})
		main.cam.global_position = start - plot.global_basis.z.normalized()*5 + Vector3.UP*4
		main.cam.look_at(plot.global_position)
		await wait_frames(7)
		key(KEY_W,true)
		await wait_frames(15)
		key(KEY_W,false)
		check(main.actor_controller.walking() and main.player.ground_contact and main.player.global_position.distance_to(start)>0.20,how+" runs on the real deck")
		key(KEY_E,true)
		check(main.interactor.has_stop_press() and not menu.active,how+" E waits for stop")
		if how != "hold": key(KEY_E,false)
		match how:
			"turn": key(KEY_S,true)
			"blur": main._on_surface_focus_exited()
			"menu": main.hud.open_tab("bag")
		await wait_frames(24)
		if how == "turn": key(KEY_S,false)
		if how == "blur": main._on_surface_focus_entered()
		if how == "menu": main.hud.close_card()
		if how == "hold": key(KEY_E,false)
		await wait_frames(16)
		if how in ["tap","hold"]:
			check(menu.active and menu.hint_label.text.contains(plot.plot_name) and menu.entries[0].id=="plant", how+" opens only the home bed choices")
		else: check(not menu.active,how+" cancels buffered action")
		check(not main.interactor.has_stop_press() and plot.farm_model.is_empty(plot.plot_id),how+" no stale action or false planting")
		if menu.active:
			key(KEY_ESCAPE,true)
			key(KEY_ESCAPE,false)
			await wait_frames(18)
	main.queue_free()
	await process_frame

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "")).begins_with("sea-verification/"):
		quit(2); return
	root.add_child(world)
	actor = preload("res://src/player/character.gd").new()
	world.add_child(actor)
	actor.build()
	actor.set_process(false)
	var boat := Node3D.new()
	world.add_child(boat)
	control.configure(actor,boat,world,null,{})
	solid(Vector3(24,0.20,28),Vector3(0,-0.10,0))
	solid(Vector3(0.2,2,5),Vector3(1.2,1,0))
	solid(Vector3(5.0,0.2,3.0),Vector3(9.38,0.68,0),deg_to_rad(18.0))
	if visual:
		camera = Camera3D.new()
		world.add_child(camera)
		camera.fov = 33.0
		camera.make_current()
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-53,28,0)
		sun.shadow_enabled = true
		world.add_child(sun)
	var original := Engine.physics_ticks_per_second
	for rate in [30,60,120]: await stride(rate)
	Engine.physics_ticks_per_second = 60
	check(actor.scale.is_equal_approx(Vector3.ONE) and actor.collision_mask==(actor.SCENE_GROUND_LAYER | actor.DECOR_LAYER),"unchanged player root and collision")
	await terrain()
	check_farm_feet()
	await gestures()
	Engine.physics_ticks_per_second = original
	world.queue_free()
	await process_frame
	await deck()
	print("[shore-stride] %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
