extends "res://tools/record_ranch_life.gd"
## Run visual-round-home through scripts/run_verification.py. ROUND_HOME_PREVIEW=1
## retains only key frames. Temporary shots and save slots stay inside this test.
const Save := preload("res://src/save/save_game.gd")
const Transfer := preload("res://src/navigation/berth_transfer.gd")
const OUT := "res://outputs/round_home"
const TITLES := ["废弃天台", "给旧土留一块砖", "隔夜冒芽", "小树扎根", "漂流猫安家",
	"海鸟筑巢", "雏鸟出壳", "试飞归来"]
const CORE := Vector3(-1.075,0,-1.145)
const FRONT := CORE + Vector3(7,30,66)
const CENTER := CORE + Vector3(0,1,1.5)
var preview := OS.get_environment("ROUND_HOME_PREVIEW") == "1"
var garden
var service
var actor: CharacterBody3D
var title := Label.new()
var shots := []
var stage := 0

func _run() -> void:
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	if not user.ends_with("/visual-round-home") or DisplayServer.get_name()=="headless" or not "--nosave" in OS.get_cmdline_user_args():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.world_clock.paused = true
	main.weather_service.paused = true
	await _watch(24)
	if main._title_active:
		main.title_camera.finish(main.cam)
		main._resume_after_avatar_or_title()
	await _watch(8)
	zone = main.get_node("World/SeaStructures/rooftop_ranch")
	var home := zone.get_node("Models/RoundHome") as Node3D
	if not _check(home.find_children("*","MeshInstance3D",true,false).any(
			func(mesh): return mesh.is_visible_in_tree() and mesh.mesh!=null), "visible round building"):
		quit(1)
		return
	actor = main.player
	service = main.ranch.service
	garden = main.ranch.garden
	print("[round-home-origin] ",garden.global_transform)
	main.journey.begin_new_journey()
	for resident in ["npc_xiaoman", "npc_nan_zhi"]:
		main.journey.unlock_for_npc(resident)
	var bag = root.get_node("Economy").inventory
	for step in service.GROVE_STEPS:
		for id in step.cost: bag.set_count(id, bag.count(id) + step.cost[id])
	root.add_child(camera)
	camera.near = .035
	camera.fov = 37
	_caption()
	await _stages()
	if not failures:
		await _stairs()
	var file := FileAccess.open(OUT.path_join("shots.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"fps": FPS, "frames":frames, "preview":preview, "shots":shots}, "  "))
	file.close()
	print("[round-home-film] %d checks, %d failures frames=%d" % [checks,failures,frames])
	quit(1 if failures else 0)

func _caption() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 90
	root.add_child(overlay)
	title.set_meta("cozy_skip",true)
	title.position = Vector2(38,35)
	title.add_theme_font_size_override("font_size",27)
	title.add_theme_color_override("font_color",Color("fff8da"))
	var box := StyleBoxFlat.new()
	box.bg_color = Color("07202cd8")
	box.set_corner_radius_all(8)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	title.add_theme_stylebox_override("normal",box)
	overlay.add_child(title)

func _mark(label: String) -> void:
	title.text = label
	title.reset_size()
	shots.append({"label":label, "frame":frames})
	print("[round-home] ", frames, " ", label)

func _light(hour := 10.0) -> void:
	main.weather_service.set_weather("clear")
	main.world_clock.seconds = hour * 3600
	main.world_clock.changed.emit(main.world_clock.query())
	main.hud.hide()
	main.markers.hide()
	main.hover.hide()
	main.prompt.hide()

func _place(eye: Vector3, focus: Vector3) -> void:
	if eye == FRONT:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 36.0 * garden.global_basis.y.length()
	else:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.global_position = garden.to_global(eye)
	camera.look_at(garden.to_global(focus))
	camera.make_current()

func _overhead() -> void:
	# The tree's projected position and the rim are checked on the loaded game
	# geometry, without hiding any part of the building or cropping the image.
	_mark("S%d   ·   正上方俯视" % stage)
	var scale_y: float = garden.global_basis.y.length()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = (60 if stage==7 else 54) * scale_y
	camera.global_position = garden.to_global(CORE + Vector3.UP * 60)
	camera.look_at(garden.to_global(CORE), -garden.global_basis.z.normalized())
	camera.make_current()
	await _watch(4)
	var center := root.get_visible_rect().get_center()
	var sprout := camera.unproject_position(garden.to_global(garden.ROOT))
	_check(sprout.distance_to(center) < 1, "sprout at projected center "+str(sprout))
	var front := camera.unproject_position(garden.to_global(CORE + Vector3.BACK))
	_check(front.y > center.y and absf(front.x-center.x) < 1, "positive Z faces down")
	var drum := zone.get_node("Models/RoundHome/Envelope/Drum") as MeshInstance3D
	var rim := {}
	var in_frame := true
	for i in drum.mesh.get_surface_count():
		var vertices: PackedVector3Array = drum.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for v in vertices:
			var delta: Vector3 = garden.to_local(drum.to_global(v)) - CORE
			var radial := Vector2(delta.x,delta.z)
			if absf(radial.length()-21.3) < .1:
				rim[posmod(roundi(radial.angle()*96/TAU),96)] = true
				in_frame = in_frame and root.get_visible_rect().has_point(camera.unproject_position(drum.to_global(v)))
	_check(in_frame,"full rim in top shot")
	_check(rim.size()==96, "visible drum at 96 angles "+str(rim.size()))
	var hold := 66 if stage == 2 else 48
	for i in (1 if preview else hold): await _frame()
	if stage == 2:
		_mark("S2   ·   从圆心长出的幼苗")
		for i in (1 if preview else 64):
			var fraction := 1.0 if preview else smoothstep(0,1,float(i)/63)
			camera.size = lerpf(54.0,3.6,fraction)*scale_y
			await _frame()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE

func _map() -> void:
	# Use a fixed world camera here so the neighboring buildings give a scale
	# for changes to the ranch position. All close views move with the ranch.
	_mark("S7   ·   家园的海域位置")
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 102
	camera.global_position = Vector3(-68,105,7)
	camera.look_at(Vector3(-68,0,7),Vector3.FORWARD)
	camera.make_current()
	await _watch(4)
	for i in (1 if preview else 54): await _frame()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE

func _frame() -> void:
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	if not picture or picture.save_jpg(OUT.path_join("%05d.jpg"%frames),.95)!=OK:
		_check(false,"frame "+str(frames))
		return
	frames += 1

func _shot(label: String, eye: Vector3, focus: Vector3, count: int, drift := Vector3.ZERO) -> void:
	_mark("S%d   ·   %s" % [stage,label])
	_place(eye, focus)
	await _watch(3)
	for i in (1 if preview else count):
		var t := .5 if preview else float(i) / (count-1)
		_place(eye+drift*smoothstep(0,1,t),focus)
		await _frame()

func _reload(index: int) -> bool:
	var data := Save.read("user://roof%d.json"%index, main.save_registry)
	if not _check(data.ok, "read "+str(data.get("reason",""))): return false
	var save := Save.restore(main, data.snapshot)
	if not _check(save.ok, "restore "+str(save.get("reason",""))): return false
	_light()
	await _watch(5)
	var envelope: Node3D = zone.get_node("Models/RoundHome/Envelope")
	for key in ["Drum","Cistern","Rotor","DomeGlass","Storm","Ivy3","Ivy4","Ivy5","Ivy6","Ivy7"]:
		var expected := index > 0
		if key=="Drum": expected = true
		if key=="Storm": expected = index==0
		if key.begins_with("Ivy"): expected = index>=int(key[-1])
		var part := envelope.get_node_or_null(key) as MeshInstance3D
		_check(part!=null and part.mesh!=null and part.is_visible_in_tree()==expected,
			"S%d restored visibility for %s" % [index,key])
	return _check(garden.soil==mini(index,2) and garden.stage==maxi(0,index-2)
		and garden.deck.visible==(index>=3) and not main.ranch.busy() and not main.ranch.story.visible,
		"stage, soil, walkout, controls after load %d"%index)

func _stages() -> void:
	for i in TITLES.size():
		stage = i
		if i==1:
			# Use the same calendar day to repair all eight areas. Record the final
			# fixture drop in real time and verify that no support is still moving.
			for key in service.AREAS:
				if not _check(zone.play_repair(key),"start "+key): return
				var anim := zone.get_node("BuildingAnimation") as AnimationPlayer
				anim.advance(anim.get_animation(key).length+.1)
				if main.ranch.story.visible: main.ranch.story.finish()
				if not _check(zone.repair_progress(key)=="complete","repair "+key): return
			_light()
			_place(FRONT,CENTER)
			if not _check(zone.play_repair(service.BUILD),"start assembly"): return
			_mark("S1   ·   设施落装")
			for n in 180:
				if not zone.repairing(): break
				if preview and n%20: await process_frame
				else: await _frame()
			if not _check(service.built() and not zone.repairing(),"assembly complete"): return
		elif i==2:
			main.world_clock.wake_to_morning()
		elif i>=3:
			var sent: Dictionary = service.send_parcel(i-2)
			if not _check(sent.ok, "delivery "+str(sent)): return
			for d in service.GROVE_STEPS[i-3].days: main.world_clock.wake_to_morning()
			if i in [5,6]:
				for d in 3: main.world_clock.wake_to_morning()
		_light()
		await _watch(5)
		var saved := Save.write("user://roof%d.json"%i, main)
		if not _check(saved.ok,"write "+str(saved.get("reason",""))): return
		if not await _reload(i): return
		await _shot(TITLES[i], FRONT, CENTER, 54)
		if i in [0,2,7]: await _overhead()
		if i==0:
			# These angles are repeatable across editions, including sea level.
			var east := (zone.get_node("Models/FrontRails") as Node3D).transform
			await _shot("水线上的弧形窗带",CORE+Vector3(-4,.2,32),CORE+Vector3(0,-1.35,21.3),56)
			await _shot("码头和折返梯支撑",east*Vector3(10.4,-.5,18.8),east*Vector3(14,-1.4,8.6),56)
		if i in [0,1]:
			await _shot("破裂的天台" if i==0 else "补好裂口的天台",
				CORE+Vector3(-4,13,11),CORE+Vector3(0,0,1),62)
		if i in [0,1,4,6]:
			await _shot("迎海的回廊",Vector3(-39,28,-46),CORE,52,Vector3(7,-1,-5))
		var base: Vector3 = garden.ROOT
		var west: Transform3D = garden.deck.transform
		match i:
			1,2: await _shot(TITLES[i],base+Vector3(-1.27,1.52,2.02),base+Vector3.UP*.19,43)
			3:
				await _shot("小树抽枝",base+Vector3(3,2.4,7),base+Vector3.UP*1.2,51,Vector3(-2,0,-.8))
				await _shot("通向海边的木梯",west*Vector3(-21,7,23),west*Vector3(-8,-.2,5),61,west.basis*Vector3(4,0,-1))
			4:
				var cats: Vector3 = garden.cats.shot_target()
				await _shot("檐下多了两位住客",cats+west.basis*Vector3(-.25,.57,2.92),cats,54,west.basis*Vector3(.55,0,-.28))
			5,6:
				var nest: Vector3 = garden.anchor()
				garden.set_story(true)
				garden.watch_nest(nest)
				await _shot("巢里的蛋" if i==5 else "等它们张开翅膀",nest+Vector3(-.65,1.16,2.63),
					nest+Vector3.UP*.18,56,Vector3(.91,-.13,-.24))
				garden.set_story(false)
			7:
				await _map()
				await _shot("环形天台",Vector3(34,47,-52),CORE+Vector3.UP*1.9,88,Vector3(-17,2,-8))
				await _shot("迎风面",Vector3(-41,3,-31),Vector3(-8,2.3,-12),72,Vector3(9,3,-10))
				await _shot("根系藏进砖下",base+Vector3(-3.17,2.33,4.2),base+Vector3.UP*.69,66,Vector3(1.44,-.85,-.3))
				await _shot("临海木台",west*Vector3(-11,1.72,22),west*Vector3(-3,-1.6,9),68,west.basis*Vector3(8,-2.15,-.95))
				await _shot("树上人家",Vector3(11,9,30),base+Vector3.UP*7,72,Vector3(-8,-1,-2))
				_light(19.4)
				await _watch(15)
				await _shot("晚归的灯",Vector3(-14,14,59),CENTER+Vector3.UP*2,75,Vector3(10,-2,-1))

func _stairs() -> void:
	if not await _reload(0): return
	var berth: Node3D = zone.landing_point("main")
	var park := berth.get_node("BoatPark") as Node3D
	main.set_physics_process(false)
	main.boat.place_at(park.global_position,park.global_rotation.y)
	var transfer := Transfer.new()
	for i in 15:
		await physics_frame
		if transfer.hull_at_berth(main.boat,berth): break
	var boarding := transfer.inspect(main.boat,actor,berth,true,true)
	if not _check(boarding.has("point"),"berth "+str(boarding)): return
	var p: Vector3 = boarding.point
	main.restore_world_state({"mode":0,"zone":"rooftop_ranch","landing":"main","boat":[],"player":[p.x,p.y,p.z]})
	_check(actor.global_position.distance_to(p)<.1,"restore on original landing")
	_light()
	var rails := zone.get_node("Models/FrontRails") as Node3D
	var east := rails.transform
	_place(east*Vector3(16.1,6.4,19.3),east*Vector3(14.6,-1.3,8.5))
	_mark("S0   ·   读回初始存档，登上天台")
	await _watch(6)
	await _frame()
	var path := [Vector3(17.54,-3.09,8.97), Vector3(14.91,-2.91,8.97),
		Vector3(10.37,-1.461,8.97), Vector3(10.37,-1.461,7.53),
		Vector3(15.12,0,7.53), Vector3(15.12,0,5.65)]
	for goal in path:
		if not await _walk(east*goal): return
	actor.set_walking(false)
	for i in (1 if preview else 20): await _frame()
	_mark("S0   ·   沿折返梯回到码头")
	for j in range(path.size()-2,-1,-1):
		if not await _walk(east*path[j]): return
	actor.set_walking(false)
	_mark("S0   ·   向海侧持续移动，检查防坠")
	var start := actor.global_position
	var direction: Vector3 = rails.global_basis.z.normalized()
	actor.rotation.y = atan2(direction.x,direction.z)
	actor.set_walking(true)
	for tick in 36:
		actor.move_on_scene(direction*3.2,1./FPS)
		if preview:
			if tick%8==0: await _frame()
		else: await _frame()
	actor.set_walking(false)
	var lip := zone.get_node("Models/FrontRails/EdgeStops/PierLip") as CollisionShape3D
	var plane := lip.global_position - lip.global_basis.z * (lip.shape as BoxShape3D).size.z * .5
	var radius := (actor.get_node("BodyCollision").shape as CapsuleShape3D).radius
	var clearance := direction.dot(plane-actor.global_position) - radius
	_check(actor.is_on_floor() and absf(clearance)<.025 and absf(actor.global_position.y-start.y)<.1,
		"clearance from dock guard "+str(clearance))
	await _frame()
	if not await _reload(7): return
	await _terrace()
	if not failures: await _rear()
	await _shot("读回归巢存档",Vector3(-19,18,61),CENTER+Vector3.UP*1.7,70,Vector3(12,-3,1))

func _walk(goal: Vector3) -> bool:
	var target: Vector3 = garden.to_global(goal)
	for tick in 240:
		var diff := target - actor.global_position
		var planar := Vector3(diff.x,0,diff.z)
		if planar.length()<.065 and absf(diff.y)<.16:
			if preview: await _frame()
			return _check(true, "reached "+str(goal))
		actor.rotation.y = atan2(planar.x,planar.z)
		actor.set_walking(true)
		actor.move_on_scene(planar.limit_length(2.85/FPS)*FPS,1./FPS)
		if not preview: await _frame()
	return _check(false, "stuck at %s walking to %s" % [garden.to_local(actor.global_position),goal])


func _terrace() -> void:
	var west: Transform3D = garden.deck.transform
	var deck = garden.deck
	var route := [deck.head(-.49,19.87), deck.head(-.49), Vector3(-15.44,0,6.88),
		Vector3(-15.44,0,10.01), Vector3(-14.8,0,10.01), Vector3(-12,-1.58,10.01),
		Vector3(-5.2,-1.58,10.01), Vector3(-2.4,-3.12,10.01), Vector3(1,-3.12,10.01)]
	var start: Vector3 = deck.to_global(route[0])
	main.restore_world_state({"mode":0,"zone":"rooftop_ranch","landing":"main","boat":[],
		"player":[start.x,start.y,start.z]})
	actor.set_scene_ground(true)
	_mark("S7   ·   从天台经过猫窝，下到水边")
	_place(west*Vector3(-16,6,18),west*Vector3(-13,-.1,8.8))
	await _watch(4)
	if not _check(actor.global_position.distance_to(start)<.15,"on west walkway"): return
	if not _check(garden.cats.transform.is_equal_approx(west),"cat beds and deck aligned"): return
	for j in range(1,route.size()):
		if j==6: _place(west*Vector3(-7,3,22),west*Vector3(-6,-1.4,9.7))
		if not await _walk(west*route[j]): return
	actor.set_walking(false)
	_check(deck.supports_saved(actor.global_position) and actor.is_on_floor(),"sea terrace reachable")
	for i in (1 if preview else 12): await _frame()

func _rear() -> void:
	# The return route crosses the join between the original repairable
	# paving and the new slab, then presses into the outward-facing rail.
	var start: Vector3 = garden.to_global(Vector3(1,0,-5.6))
	main.restore_world_state({"mode":0,"zone":"rooftop_ranch","landing":"main","boat":[],
		"player":[start.x,start.y,start.z]})
	actor.set_scene_ground(true)
	_place(Vector3(5,7,-5),Vector3(1,.55,-9.8))
	_mark("S7   ·   走过修好的接缝")
	await _watch(4)
	if not _check(actor.global_position.distance_to(start)<.15,"spawn on repaired paving "+str(garden.to_local(actor.global_position))): return
	if not await _walk(Vector3(1,0,-9)): return
	_place(Vector3(5,10,-11),Vector3(1,.55,-13.5))
	if not await _walk(Vector3(1,0,-13)): return
	if not await _walk(Vector3(2,0,-17.8)): return
	_mark("S7   ·   沿圆弧护栏检查防坠")
	_place(Vector3(5,4,-16),Vector3(2,.45,-20))
	var walls: Node = zone.get_node("Models/RoundHome/SurfaceCollision/GuardRails")
	var direction: Vector3 = (garden.global_basis*Vector3(.18,0,-1)).normalized()
	actor.rotation.y = atan2(direction.x,direction.z)
	var hit := false
	for tick in 78:
		actor.move_on_scene(direction*3.25,1./FPS)
		for i in actor.get_slide_collision_count():
			if actor.get_slide_collision(i).get_collider() == walls: hit = true
		if not preview or tick%20==0: await _frame()
	actor.set_walking(false)
	_check(hit and actor.is_on_floor() and absf(actor.global_position.y-start.y)<.08,
		"physical contact with rear rail at "+str(garden.to_local(actor.global_position)))
	for i in (1 if preview else 18): await _frame()
