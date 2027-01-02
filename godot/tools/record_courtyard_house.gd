extends "res://tools/record_ranch_life.gd"
## Isolated Main, real WorldClock, DaylightRig, water and CharacterMotor.
const House = preload("res://scenes/buildables/courtyard_house.tscn")
const Traveller = preload("res://src/player/character.gd")
const DIR := "res://outputs/courtyard"
# World-space route anchors reference the original 20 m plan. The actor and
# comparison lenses stay at game size, even when the building changes.
const PLAN := preload("res://src/building/courtyard_house.gd").PLAN_SCALE
var home = House.instantiate()
var character := Traveller.new()
var center := Vector3(-38,0,112)
var sample := OS.get_environment("YARD_SAMPLE") == "1"
var data := []

func _time(hour: float) -> void:
	main.world_clock.seconds = hour * 3600.0
	main.world_clock.changed.emit(main.world_clock.query())

func _courtyard_view(at: Vector3, target: Vector3, fov: float) -> void:
	camera.global_position = center + at
	camera.look_at(center + target)
	camera.fov = fov
	camera.make_current()

func _frame(id: String, hour: float) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	frames += 1
	_check(image.save_jpg(DIR.path_join("%04d.jpg" % frames),0.95)==OK, "frame")
	var count := 0
	for i in home._bulbs.size():
		var lit: bool = home._bulbs[i].visible
		if lit: count += 1
		_check(lit == home._shades[i].emission_enabled, "shade mismatch")
	_check(is_equal_approx(main.daylight_rig.hour(),hour),"Main world clock synchronization")
	_check(count==(9 if hour>=18.0 or hour<6.0 else 0),id+" hour "+str(hour)+" lit "+str(count))
	data.append([id,hour,count])

func _scene(id: String, start: Vector3, finish: Vector3, focus: Vector3, fov: float, a: float, z: float, length: int) -> void:
	print("[take] ",id," ",frames)
	for i in (3 if sample else length):
		var p := float(i)/(2 if sample else length-1)
		var h := lerpf(a,z,p)
		if not sample and id in ["dusk", "dawn"]:
			var boundary := 18.0 if id == "dusk" else 6.0
			var frame := 28 if id == "dusk" else 48
			if i < frame:
				h = lerpf(a, boundary-1.0/3600.0, minf(1.0, float(i)/(frame-6)))
			else:
				h = lerpf(boundary, z, maxf(0.0, float(i-frame-6)/(length-frame-7)))
		_time(h)
		_courtyard_view(start.lerp(finish,smoothstep(0,1,p))*PLAN,focus*PLAN,fov)
		if i==0: await _watch(3)
		await _frame(id,h)

func _scale_reference(id: String, anchor: Vector3, offset: Vector3, aim: Vector3, yaw: float) -> void:
	var foot := anchor*PLAN + Vector3.UP*.002
	character.global_position = center + foot
	character.set_scene_ground(true)
	character.set_grounded_motion(true)
	character.set_preview_yaw(yaw)
	character.set_walking(false)
	character.show()
	_time(15.0)
	_courtyard_view(foot + offset, foot + aim, 55.0 if id=="divider" else 49.0)
	await _watch(4)
	for i in 3:
		await physics_frame
		character.move_ground(Vector3.ZERO,1.0/24.0)
	_check(character.ground_contact and character.global_position.distance_to(center+foot)<.015, id+" reference support")
	for i in (1 if sample else 36):
		await _frame(id,15.0)
	character.hide()

func _walk_route(id: String, start: Vector3, end: Vector3, eye: Vector3, aim: Vector3) -> void:
	var target := center + end * PLAN
	var direction := (end - start).normalized()
	direction.y = 0
	direction = direction.normalized()
	character.position = center + start * PLAN + Vector3.UP * .002
	character.set_grounded_motion(true)
	character.set_preview_yaw(atan2(direction.x,direction.z))
	character.set_walking(true)
	character.walk_speed_ratio = .8
	character.show()
	_time(15.0)
	_courtyard_view(eye * PLAN, aim * PLAN, 49.0)
	await _watch(4)
	var grounded := true
	var blocked := false
	var i := 0
	while (target-character.position).dot(direction) > .012 and i < 160:
		await physics_frame
		var step := minf(.11,(target-character.position).dot(direction))
		var result := character.move_ground(direction*step,1.0/24.0)
		grounded = grounded and character.ground_contact
		blocked = blocked or result.blocked
		if id == "climb":
			var t := smoothstep(4.7,7.9,(character.position.y-center.y)/PLAN)
			var look := Vector3(-.7,5.9,-2.59).lerp(Vector3(-4.52,8.35,-2.59),t)
			var at := Vector3(-1.02,6.9,3.25).lerp(eye,t)
			_courtyard_view(at*PLAN,look*PLAN,49.0)
		if not sample or i%16 == 0: await _frame(id,15.0)
		i += 1
		if result.moved.length() < .0001: break
	character.set_walking(false)
	print("[route] ", id," frames=",i," miss=",character.position.distance_to(target)," grounded=",grounded," blocked=",blocked)
	_check(grounded and not blocked and character.position.distance_to(target)<.02,id+" traverse")
	for j in (1 if sample else 10): await _frame(id,15.0)
	character.hide()

func _screen_walk() -> void:
	const pos := Vector3(-6.49,4.702,-4.03)
	character.position = center + pos*PLAN
	character.set_scene_ground(true)
	character.set_grounded_motion(true)
	character.show()
	_courtyard_view(Vector3(-7.53,7.38,-2.03)*PLAN,Vector3(-7.24,5.52,-5.19)*PLAN,55)
	_time(16.5)
	await _watch(4)
	for segment in [Vector3.FORWARD*2.22,Vector3.BACK*1.82,Vector3.LEFT*.71]:
		var n := 33 if segment.length()>1.0 else 18
		var step: Vector3 = segment * PLAN
		var begin := character.position
		character.set_walking(true)
		character.walk_speed_ratio = .76
		character.set_preview_yaw(atan2(step.x,step.z))
		for i in n:
			await physics_frame
			character.move_ground(step/n,1.0/24.0)
			if not sample or i==n-1: await _frame("screen",16.5)
		_check((character.position-begin).distance_to(step)<.02,"clear screen path "+str(character.position-center))
	var leaf := home.get_node("Model/Int2F_BambooScreen_West/ActorBody").get_child(0) as CollisionShape3D
	var destination := leaf.global_position
	destination.y = character.global_position.y
	var toward := character.global_position.direction_to(destination)
	character.set_preview_yaw(atan2(toward.x,toward.z))
	var contact := false
	for i in 18:
		await physics_frame
		var motion: Dictionary = character.move_ground(toward*.032,1.0/24.0)
		contact = contact or motion.blocked
		if motion.blocked: character.set_walking(false)
		if not sample: await _frame("contact",16.5)
	var stop := (character.global_position - destination).dot(leaf.global_basis.z)
	print("[panel] normal clearance ",stop," contact ",contact)
	_check(contact and stop>=0.43 and stop<=0.445, "traveller stops at actual panel plane")
	character.set_walking(false)
	character.hide()

# Equal lens, daylight and world-space camera tracks for comparing atlas revisions.
func _detail(id: String, a: Vector3, b: Vector3, focus: Vector3, fov: float, hour := 15.0) -> void:
	await _scene(id, a / PLAN, b / PLAN, focus / PLAN, fov, hour, hour, 54)

func _wood_details() -> void:
	await _detail("door",Vector3(14.84,3.46,6.98),Vector3(14.66,3.24,7.68),Vector3(11.21,3.29,6.16),46)
	await _detail("post",Vector3(-.71,3.32,1.0),Vector3(-2.22,3.45,.9),Vector3(-1.95,3.53,-1.9),57)
	await _detail("chairs",Vector3(-7.3,3.58,3.22),Vector3(-8.44,3.44,3.81),Vector3(-9.38,2.55,1.51),46)
	await _detail("desk",Vector3(-8.02,7.76,-5.15),Vector3(-8.52,7.49,-5.34),Vector3(-9.42,6.57,-3.78),49)
	await _detail("inside",Vector3(-6.52,7.78,-10.43),Vector3(-6.05,7.87,-10.12),Vector3(-6.42,4.75,-7.89),50)
	await _detail("handrail",Vector3(-6.45,7.59,-9.26),Vector3(-6.87,7.28,-8.96),Vector3(-6.45,4.83,-7.03),56)
	await _detail("outside",Vector3(1.51,7.66,-2.69),Vector3(.61,7.65,-2.49),Vector3(-3.88,8.03,-3.19),57)
	await _detail("balcony",Vector3(-1.18,8.11,1.8),Vector3(-2.54,8.36,1.19),Vector3(-3.36,8.21,-3.12),56)
	await _detail("evening",Vector3(16.4,3.55,6.56),Vector3(15.34,3.21,4.67),Vector3(11.0,3.43,5.8),51,19.25)

func _run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name","")).ends_with("/visual-courtyard-house") or not "--nosave" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	main._autosave_on=false
	main.world_clock.paused=true
	main.weather_service.paused=true
	main.weather_service.set_weather("clear")
	await _watch(20)
	if main._title_active:
		main.title_camera.finish(main.cam)
		main._resume_after_avatar_or_title()
	await _watch(6)
	main.set_physics_process(false)
	root.canvas_cull_mask=0
	root.add_child(camera)
	camera.near=.04
	center.y=main.get_node("World/Water").global_position.y
	home.position=center
	main.get_node("World").add_child(home)
	root.add_child(character)
	character.build()
	character.hide()
	print("[anchor] ",center)
	if OS.get_environment("YARD_UV") == "1":
		await _wood_details()
	else:
		await _scale_reference("entry",Vector3(8.85,1.40,4.65),Vector3(5,1.62,0.08),Vector3(0,1.57,0),PI/2)
		await _scale_reference("divider",Vector3(-6.53,4.70,-4.52),Vector3(.2,2.32,2.24),Vector3(-.59,1.01,-.5),.05)
		await _scale_reference("steps",Vector3(-.48,4.70,-2.59),Vector3(-1.62,3.65,7.25),Vector3(-1.44,2.04,0),-.55)
		await _walk_route("pier",Vector3(6.60,1.4,4.65),Vector3(11.68,.76,4.65),Vector3(16.9,3.85,5.76),Vector3(9.1,2.18,4.65))
		await _walk_route("hall", Vector3(.25,1.40,-2.18),Vector3(.25,1.48,-5.01),Vector3(-.18,3.06,.87),Vector3(.25,2.37,-3.55))
		await _screen_walk()
		await _walk_route("climb",Vector3(.76,4.7,-2.59),Vector3(-5.4,7.9,-2.59),Vector3(-1.84,10.92,4.95),Vector3(-2.57,7.12,-2.59))
		await _scene("dusk",Vector3(32,21,26),Vector3(24,18,33),Vector3(.6,4,0),34,17.25,19.75,96)
		await _scene("court",Vector3(2.56,3.58,7.85),Vector3(-.65,3.38,7.73),Vector3(-2.5,4.16,-2.43),53,21,21,72)
		await _scene("room",Vector3(-5.84,6.23,-2.03),Vector3(-6.48,6.14,-2.26),Vector3(-7.68,5.53,-6.15),53,21,21,60)
		await _scene("gate",Vector3(17,3.27,8),Vector3(16,2.64,4.08),Vector3(8.63,2.8,4.65),44,21,21,60)
		await _scene("dawn",Vector3(28,19,32),Vector3(32,20,28),Vector3(.6,4,0),34,5.25,6.75,96)
	var file := FileAccess.open(DIR.path_join("times.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	print("[courtyard-film] %d checks, %d failures frames=%d" % [checks,failures,frames])
	quit(1 if failures else 0)
