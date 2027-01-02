extends SceneTree
## Actual scene motor and V2 footprint counterexample. No player save or clock mutation.
const House = preload("res://scenes/buildables/courtyard_house.tscn")
const Motor = preload("res://src/player/character_motor.gd")
const Clock = preload("res://src/time/world_clock.gd")
const Policy = preload("res://src/building/building_lamp_policy.gd")
const World = preload("res://src/building/building_world.gd")
# Plan-space waypoints are in the original 20 m drawing. Motor constants stay in metres.
const PLAN := 1.25
var checks := 0
var failures := 0
var motor := Motor.new()
var house = House.instantiate()
var clock := Clock.new()
var screen: StaticBody3D

func _initialize() -> void: call_deferred("_run")

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", title)

func _walk(a: Vector3, b: Vector3, expect_pass: bool, name: String) -> void:
	motor.global_position = a
	motor.set_grounded_motion(true)
	for i in 2: motor.move_ground(Vector3.ZERO, 1.0/60.0)
	var hit := false
	var n := ceili(a.distance_to(b) / 0.025)
	for i in n:
		var result := motor.move_ground((b-a)/n, 1.0/60.0)
		hit = hit or result.blocked
	var distance := motor.global_position.distance_to(b)
	print("[walk] ", name, " miss=", snappedf(distance,0.001), " contact=",hit, " at ",motor.global_position)
	check(distance < .012 and not hit if expect_pass else distance > .04 and hit, name)
	check(motor.ground_contact, name + " supported")

func _ramp(start: Vector3, finish: Vector3, label: String) -> void:
	var a := start*PLAN
	var b := finish*PLAN
	motor.global_position = a + Vector3.UP*.002
	motor.set_grounded_motion(true)
	motor.move_ground(Vector3.ZERO,1.0/60.0)
	var direction := (b-a).normalized()
	direction.y = 0
	direction = direction.normalized()
	var supported := true
	var blocked := false
	var n := 0
	while (b-motor.global_position).dot(direction) > .012 and n<500:
		var motion := direction * minf(.038,(b-motor.global_position).dot(direction))
		var result := motor.move_ground(motion,1.0/60.0)
		supported = supported and motor.ground_contact
		blocked = blocked or result.blocked
		n += 1
		if result.moved.length() < .0001: break
	print("[ramp] ",label," end=", motor.global_position," gap=",motor.global_position.distance_to(b)," grounded=",supported," blocked=",blocked)
	check(supported and not blocked and motor.global_position.distance_to(b)<.018, label)

func _scale_routes() -> void:
	check(house.scale == Vector3.ONE and house.get_node("Model").scale == Vector3.ONE,"baked geometry at unit scale")
	var floor_shape: CollisionShape3D = house.get_node("Model/Sub_1F_StoneDeckSlabs/ActorBody/001_Support_Sub_1F_StoneDeckSlabs")
	check(is_equal_approx(floor_shape.shape.size.x,25.0),"25 metre foundation")
	check(is_equal_approx(Motor.BODY_RADIUS,.22) and is_equal_approx(Motor.BODY_HEIGHT,1.30),"unchanged player capsule")
	var a := Vector3(9.53,1.402,4.65)*PLAN
	var b := Vector3(7.18,1.402,4.65)*PLAN
	_walk(a,b,true,"through gate")
	_walk(b,a,true,"back through gate")
	for z in [3.61,5.63]:
		_walk(Vector3(9.49,1.402,z)*PLAN,Vector3(8.53,1.402,z)*PLAN,false,"gate side "+str(z))
	_walk(Vector3(4.34,1.402,3.9)*PLAN,Vector3(3.24,1.402,3.9)*PLAN,false,"pond edge")
	_walk(Vector3(-7.0,7.902,-2.53)*PLAN,Vector3(-7.0,7.902,-1.1)*PLAN,false,"roof edge")
	_walk(Vector3(-7.26,4.702,-7.73)*PLAN,Vector3(-6.8,4.702,-7.73)*PLAN,true,"between bed and stairs")
	for pair in [[Vector3(7.1,1.40,3.4),Vector3(7.1,1.48,1.32),"east doorway"],
			[Vector3(-4.71,1.40,1.25),Vector3(-5.94,1.48,1.25),"west doorway"],
			[Vector3(4.22,1.40,-.50),Vector3(5.92,1.48,-.50),"east courtyard"],
			[Vector3(-4.71,1.40,6.55),Vector3(-6.4,1.48,6.55),"kitchen"],
			[Vector3(-6.7,1.40,-2.30),Vector3(-6.7,1.48,-.34),"west passage"],
			[Vector3(-5.125,1.40,-2.33),Vector3(-5.125,1.48,-3.69),"stair approach"],
			[Vector3(5.54,1.48,-2.82),Vector3(5.54,1.48,-4.20),"east link"],
			[Vector3(.25,1.40,-2.45),Vector3(.25,1.48,-4.65),"hall doorway"],
			[Vector3(1.1,4.70,-4.47),Vector3(1.1,4.70,-2.55),"balcony doorway"],
			[Vector3(11.6,.76,4.65),Vector3(9.48,1.4,4.65),"dock"],
			[Vector3(-5.125,1.48,-3.68),Vector3(-5.125,4.7,-7.98),"indoor stair"],
			[Vector3(-.42,4.7,-2.59),Vector3(-5.1,7.9,-2.59),"rooftop stair"]]:
		_ramp(pair[0],pair[1],pair[2]+" up")
		_ramp(pair[1],pair[0],pair[2]+" down")

func _check_time(hour: float, expected: bool) -> void:
	clock.seconds = hour * 3600.0
	house._refresh(0.0)
	check(house._lattice != null and house._lattice.emission_enabled == expected,"exterior lattice only")
	for i in house._bulbs.size():
		var bulb: OmniLight3D = house._bulbs[i]
		check(bulb.visible == expected and (bulb.light_energy > 0.0) == expected, "point at %s" % hour)
		check(house._shades[i].emission_enabled == expected, "paper at %s" % hour)

func _run() -> void:
	var world := World.new()
	world.set_process(false)
	root.add_child(world)
	world.add_to_group("building_lamp_power")
	root.add_child(house)
	house.bind_clock(clock)
	screen = house.get_node("Model/Int2F_BambooScreen_West/ActorBody")
	root.add_child(motor)
	motor.set_scene_ground(true)
	motor.set_grounded_motion(true)
	await physics_frame
	check(house._bulbs.size()==9, "seven hanging and two bedside lights")
	check(screen.get_child_count()==3, "one proxy per leaf")
	_scale_routes()
	# V2 used one box. Project that layout onto the 25 m footprint for the negative control.
	var old := StaticBody3D.new()
	old.collision_layer = Motor.SCENE_GROUND_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0077,1.72,1.462)*PLAN
	shape.shape = box
	old.add_child(shape)
	old.position = Vector3(-7.3435,5.565,-4.9543)*PLAN
	root.add_child(old)
	screen.collision_layer=0
	await physics_frame
	var p := Vector3(-6.59,4.702,-4.43)*PLAN
	var q := Vector3(-7.16,4.702,-4.43)*PLAN
	_walk(p,q,false,"single box empty corner blocked")
	var p2 := Vector3(-8.43,4.702,-5.58)*PLAN
	var q2 := Vector3(-7.77,4.702,-5.58)*PLAN
	_walk(p2,q2,false,"single box opposite corner blocked")
	old.queue_free()
	screen.collision_layer = Motor.SCENE_GROUND_LAYER
	await physics_frame
	await physics_frame
	_walk(p2,q2,true,"V4 opposite corner outbound")
	_walk(q2,p2,true,"V4 opposite corner return")
	_walk(p,q,true,"V4 empty corner outbound")
	_walk(q,p,true,"V4 empty corner inbound")
	for x in [-8.53,-6.48]:
		var a := Vector3(x,4.702,-3.94)*PLAN
		var z := Vector3(x,4.702,-6.36)*PLAN
		_walk(a,z,true,"side %s forward" % x)
		_walk(z,a,true,"side %s back" % x)
	for leaf: CollisionShape3D in screen.get_children():
		var center := leaf.global_position
		center.y=4.702*PLAN
		check(is_equal_approx(leaf.get_meta("leaf_thickness"),0.07*PLAN) and is_equal_approx(leaf.shape.size.z,.07*PLAN+.36),"panel and face clearance")
		for signum in [-1,1]:
			var from: Vector3 = center + leaf.global_basis.z * (signum*.57)
			_walk(from,center,false,str(leaf.name)+" face %d"%signum)
			var stop := (motor.global_position - center).dot(leaf.global_basis.z)*float(signum)
			check(stop>=.430 and stop<=.445, "face clearance "+str(stop))
	# Both seams must be sealed. Move toward them from the free side.
	for i in 2:
		var leaf: CollisionShape3D = screen.get_child(i)
		var join := leaf.global_position + leaf.global_basis.x*.31*PLAN
		join.y=4.702*PLAN
		_walk(join+Vector3(.54,0,.44)*PLAN,join,false,"hinge %d"%i)
	_walk(Vector3(-8.45,1.482,-4.83)*PLAN,Vector3(-6.68,1.482,-4.83)*PLAN,true,"floor below screen")
	screen.get_parent().hide()
	_walk(Vector3(-7.0,4.702,-4.91)*PLAN,Vector3(-7.5,4.702,-5.04)*PLAN,false,"cutaway retains screen")
	screen.get_parent().show()
	var first_position: Vector3 = screen.get_parent().position
	screen.get_parent().position.x += 1.2*PLAN
	await physics_frame
	_walk(Vector3(-8.45,4.702,-4.43)*PLAN,Vector3(-7.56,4.702,-4.43)*PLAN,true,"old location clear after moving screen")
	screen.get_parent().position = first_position
	await physics_frame
	var other = House.instantiate()
	other.position.x = 80
	root.add_child(other)
	other.lamp_mode = Policy.Mode.OFF
	other._refresh(0.0)
	for t in [17.999,18.0,21.0,23.999,0.0,5.999,6.0,12.0]:
		_check_time(t,t>=18.0 or t<6.0)
		check(not other._shades[0].emission_enabled,"separate house material")
	house.lamp_mode=Policy.Mode.ALWAYS
	_check_time(10,true)
	house.lamp_mode=Policy.Mode.OFF
	_check_time(21,false)
	house.lamp_mode=Policy.Mode.AUTO
	_check_time(21,true)
	var lamp: OmniLight3D=house._bulbs[0]
	var energy:=lamp.light_energy
	var panel:=Node3D.new()
	panel.set_script(preload("res://src/building/kit_visual.gd"))
	panel.set("style_index",1)
	world.add_child(panel)
	world._panels.append(panel)
	panel.global_position=lamp.global_position+Vector3.RIGHT*29.9
	house._refresh(.5)
	check(is_equal_approx(lamp.light_energy,energy*1.22),"powered")
	panel.global_position+=Vector3.RIGHT*.2
	house._refresh(.5)
	check(is_equal_approx(lamp.light_energy,energy),"out of range")
	clock.wake_to_morning()
	house._refresh(.5)
	check(not lamp.visible,"wake-up extinguishes lamp")
	print("[courtyard-house] %d checks, %d failures" % [checks, failures])
	quit(0 if failures==0 else 1)
