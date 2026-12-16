extends SceneTree
## Home-only capture. Run visual-tideward through scripts/run_verification.py.
var region
var cam: Camera3D
var folder: String
var frame := 0
var film := OS.get_environment("TIDE_FILM") == "1"
var names := {}
var passed := 0
var entered := 0
var total := 0
func _init():
	call_deferred("run")

func run():
	folder = OS.get_environment("TIDE_OUT").path_join("frames" if film else "review")
	if OS.get_environment("TIDE_OUT").is_empty(): folder = ProjectSettings.globalize_path("res://outputs/tideward")
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(1280,720)
	region = load("res://scenes/underwater/sunroom_region.tscn").instantiate()
	root.add_child(region)
	cam = region.get_node("Camera")
	cam.make_current()
	region.get_node("RegionHUD").hide()
	for i in 15: await physics_frame
	for item in region.get_node("ExistingModels/SunkenCity").get_children():
		if not item.has_meta("door"):continue
		var id = item.scene_file_path.get_file().get_basename()
		var nm = str(item.name)
		if nm.begins_with("tall_"): nm = nm.substr(0,13)
		names[nm] = item
		if id == "c46":continue
		total += 1
		var door: Vector3 = item.get_meta("door")
		var box: AABB = item.get_child(0).get_child(0).mesh.get_aabb()
		var a = item.to_global(door + Vector3.BACK * (box.size.z/2 + 0.45))
		var b = item.to_global(door + Vector3.FORWARD * (box.size.z/2 + 0.45))
		var center = item.to_global(door)
		var valid = region.collision_runtime.try_set_viewer_position(a)
		if valid:
			region.dive_set_position(a)
			region.dive_move(b-a)
		if valid and region.dive_position().distance_to(b)<0.15 and min(a.y,b.y)>region.viewer_min_y:
			passed += 1
			entered += 1
		else:
			var ok = false
			for pt in [a,b]:
				if min(pt.y,center.y)<region.viewer_min_y:continue
				if not region.collision_runtime.try_set_viewer_position(pt):continue
				region.dive_set_position(pt)
				region.dive_move(center-pt)
				if region.dive_position().distance_to(center)<.15:ok=true
			if not ok:
				for dx in [0.0,1.25,-1.25,1.8,-1.8,2.34,-2.34,.64,-.64,2.8,-2.8]:
					for dy in [.85,1.54,-.75,1.94,-1.42,0.0]:
						for sign_z in [1.0,-1.0]:
							var entry: Vector3 = item.to_global(door+Vector3(dx,dy,sign_z*(box.size.z*.5+.25)))
							var inside: Vector3 = item.to_global(door+Vector3(dx*.6,dy,sign_z*box.size.z*.16))
							if min(entry.y,inside.y)<region.viewer_min_y:continue
							if not region.collision_runtime.try_set_viewer_position(entry):continue
							region.dive_set_position(entry)
							region.dive_move(inside-entry)
							if region.dive_position().distance_to(inside)<.12:
								ok=true
								print(nm," route ",entry," => ",inside)
								break
						if ok:break
					if ok:break
			if ok: entered+=1
			print("partial ",nm," ",id," center=",ok)
	print("ENTRY ",entered," through ",passed," total ",total)
	region.dive_set_position(Vector3.ZERO)
	if OS.has_environment("PATHS_FILM"):
		await exploration()
	elif OS.has_environment("SCALES_FILM") or OS.has_environment("SHOALS_FILM"):
		await fish_light_review()
	elif OS.has_environment("DAY_FILM"):
		await daylight()
	elif OS.has_environment("BLUE_FILM"):
		await blue()
	elif OS.has_environment("PEARL_FILM"):
		await pearl()
	elif OS.has_environment("LAGOON_FILM"):
		await lagoon()
	elif OS.has_environment("TIDE_TEST"):
		await still(Vector3(0,30,-34),Vector3(0,15,-72),"test")
	elif not film and not OS.has_environment("TIDE_SAMPLE"):
		for nm in names:
			var item = names[nm]
			if not nm.begins_with("tall_inner") and not nm.begins_with("tall_outer_0") and nm not in ["coffee_steps_instance_002","canal_shell_instance_002"]:continue
			var p: Vector3 = item.get_meta("door")
			await still(item.to_global(p+Vector3(3,2,18)),item.to_global(p+Vector3(0,1,5)),nm+"A")
			await still(item.to_global(p+Vector3(0,-.4,4)),item.to_global(p+Vector3(4,-.8,-2)),nm+"B")
		await still(Vector3(13,-18,-12),Vector3(19.3,-20,-10.2),"reef")
		await still(Vector3(8,-17,-39),Vector3(8,-20,-44),"reef2")
		await still(Vector3(36,58,-13),Vector3(6,28,-72),"city")
		await still(Vector3(-36,33,0),Vector3(-48,13,72),"city2")
	else: await tour()
	print("[tideward] ",total," lots, ",frame," frames")
	quit(0 if total==27 and entered==total else 1)

func still(p:Vector3,t:Vector3,label:String):
	cam.global_position=p
	cam.look_at(t)
	cam.fov=65
	for j in 3:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.95)
	frame+=1

var sample := OS.has_environment("TIDE_SAMPLE")
var shot_index := 0
var follow_school
var fish_clock:=0.0
var turtle_track := false
func clip(seconds:float,a:Vector3,b:Vector3,c:Vector3,d:Vector3,fov:float,actor:=false):
	var n := 5 if sample else roundi(seconds*24)
	var ctrl = region.dive_controller
	var start: Vector3 = a
	var end: Vector3 = b
	if actor:
		ctrl.debug_teleport(start)
		ctrl.character.set_diving(true)
		ctrl.character.visible=true
		ctrl.character.set_process(true)
		ctrl.velocity=(end-start)/seconds
		ctrl.update_character(0.0)
		region._diving=true
	else:
		region._diving=false
		ctrl.character.visible=false
	cam.fov=fov
	for j in range(n):
		var t:=float(j)/(n-1)
		var u:=lerpf(t,smoothstep(0.,1.,t),.55)
		var pos:=a.lerp(b,u)
		var target:=c.lerp(d,u)
		if actor:
			region.dive_move(pos-region.dive_position())
			ctrl.update_character(1./24.)
			pos=region.dive_position()
			cam.global_position=pos+target
			cam.look_at(pos+(end-start).normalized()*2.5+Vector3.UP*.65)
			if shot_index>=15 and not OS.has_environment("PATHS_FILM"):cam.look_at(end+Vector3(.4,-.36,-.74))
		else:
			cam.global_position=pos
			cam.look_at(target)
		if turtle_track:
			var turtles = region.get_node("UpperTurtles")
			turtles.sample_at(t*seconds-2.4)
			var lead: Vector3 = turtles.get_child(0).global_position
			cam.global_position = lead + pos
			cam.look_at(lead + target)
		if follow_school != null:
			fish_clock+=1./24.
			var pose:Transform3D=follow_school.global_transform*follow_school.agent_transforms(fish_clock)[0]
			cam.global_position=pose.origin+Vector3(1.12,.15,1.36)
			cam.look_at(pose.origin)
			follow_school.sample(fish_clock)
		if j==0 or sample:
			for tick in 3:await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var file:=("%02d_%d.jpg"%[shot_index,j]) if sample else ("%05d.jpg"%frame)
		var image:=root.get_texture().get_image()
		if sample and not OS.has_environment("DAY_FILM") and not OS.has_environment("PEARL_FILM") and not OS.has_environment("BLUE_FILM"):image.resize(480,270)
		if image.save_jpg(folder.path_join(file),.96)!=OK:quit(1); return
		frame+=1
	print("SHOT ",shot_index," end ",frame," calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	if actor:print("swim target error ",region.dive_position().distance_to(end))
	shot_index+=1

func shop(index:int,seconds:float,a:Vector3,b:Vector3,c:Vector3,d:Vector3,fov:float):
	var lot=names["tall_inner_%02d"%index]
	var p: Vector3=lot.get_meta("door")
	await clip(seconds,lot.to_global(p+a),lot.to_global(p+b),lot.to_global(p+c),lot.to_global(p+d),fov)

func tour():
	var ctrl=region.dive_controller
	ctrl.set_process(false)
	ctrl.set_physics_process(false)
	await clip(4,Vector3(-28,47,-11),Vector3(-5,38,-18),Vector3(-49,24,-75),Vector3(-39,22,-72),54)
	await clip(4,Vector3(6,21,34),Vector3(-6,17,40),Vector3(7,18,72),Vector3(-6,14,72),52)
	await shop(31,3.5,Vector3(-5,2,19),Vector3(1,.8,13),Vector3(0,1.1,5),Vector3(0,0,5),58)
	var lot=names.tall_inner_31
	var p:Vector3=lot.get_meta("door")
	await clip(9,lot.to_global(p+Vector3(0,-.4,11)),lot.to_global(p+Vector3(0,-.4,-9)),Vector3(-1.1,1.32,4.6),Vector3(-.7,1,3.8),62,true)
	await shop(31,3.5,Vector3(-.4,-.5,4),Vector3(1,-1.1,1),Vector3(4.2,-1,0),Vector3(4,-1.3,-2),59)
	await shop(24,4,Vector3(0,-.3,3),Vector3(.7,-1.1,-.3),Vector3(4,-1,0),Vector3(4,-1.6,-2),59)
	await shop(32,4,Vector3(-.2,-.36,4),Vector3(1,-1.2,.4),Vector3(5,-1,-1),Vector3(4,-1.4,-2),59)
	await shop(25,4,Vector3(0,-.7,3),Vector3(.3,-1,-1),Vector3(-5,-1,-1),Vector3(-4,-1,-2.5),61)
	await shop(26,4,Vector3(.3,-.6,4),Vector3(.15,-1,.3),Vector3(4,-1,0),Vector3(5,-1.4,-1),59)
	await shop(31,4,Vector3(.2,-.6,3),Vector3(-.45,-1,.1),Vector3(-4,-1,0),Vector3(-4,-1.5,-1),59)
	var laundry=names["tall_outer_06"]
	var mid:Vector3=laundry.get_meta("door")
	await clip(4,laundry.to_global(mid+Vector3(0,-.6,3.5)),laundry.to_global(mid+Vector3(.5,-1,.1)),laundry.to_global(mid+Vector3(-4,-1,0)),laundry.to_global(mid+Vector3(-4,-1.5,-1)),58)
	await shop(31,4,Vector3(-1.32,-.94,9.42),Vector3(-1.74,-1.65,8.1),Vector3(-3.38,-1.96,5.58),Vector3(-3,-2.34,5.24),52)
	await clip(4,Vector3(7.4,-17,-39.8),Vector3(9,-18,-41),Vector3(9,-20,-44),Vector3(10,-20,-45),59)
	for e in region.fish_emitters():
		if e.get_parent().name in ["SunsetShoal","TetraLane","LemonDart","AngelfishCourt"]:
			follow_school=e
			e.set_process(false)
			fish_clock=3.7
			await clip(3,Vector3.ZERO,Vector3.ZERO,Vector3.RIGHT,Vector3.RIGHT,50)
			follow_school=null
			e.set_process(true)
	var pickup=load("res://src/diving/seabed_materials.gd").new()
	pickup.name="SeabedMaterials"
	pickup.configure(region,"home",region.get_node("MaterialLayout"),{"enabled":func():return true, "taken":Callable(), "collect":Callable(),"notify":Callable()})
	region.add_child(pickup)
	for mat in [Vector3(60,-17.82,52),Vector3(44,-15.18,42)]:
		await clip(3,mat+Vector3(-.75,1.2,3.6),mat+Vector3(-.75,1,1.05),Vector3(-1.9,1.52,2.4),Vector3(-1.5,1.45,2.3),56,true)
		print("near ",pickup.pickup_hint())
	await clip(4,Vector3(-30,26,19),Vector3(-14,38,16),Vector3(-66,14,69),Vector3(-72,35,68),58)

func lagoon():
	region.dive_controller.set_process(false)
	region.dive_controller.set_physics_process(false)
	await clip(4,Vector3(6,21,34),Vector3(-6,17,40),Vector3(7,18,72),Vector3(-6,14,72),52)
	await clip(5,Vector3(13,-15,6),Vector3(12,-15,9),Vector3(9,-16,14),Vector3(10,-16,16),59)
	await clip(6,Vector3(7.7,-17,-39.4),Vector3(10,-17.9,-40.65),Vector3(9,-19,-44),Vector3(10,-19,-44),61)
	await clip(6,Vector3(59.7,-16.2,33.4),Vector3(60.45,-16.75,32.4),Vector3(60,-17.22,30),Vector3(60,-17.23,30),51)
	await clip(5,Vector3(83.8,-16.2,29.4),Vector3(84.3,-16.63,28.9),Vector3(84,-17.39,26),Vector3(84,-17.37,26),54)
	await clip(5,Vector3(6.9,-19.2,-40),Vector3(8.5,-20.45,-41.6),Vector3(8.67,-21.9,-44),Vector3(9,-22,-44.6),56)
	await clip(5,Vector3(16,-18,-6),Vector3(18,-19,-7),Vector3(19,-20,-11),Vector3(19,-21,-11),57)
	for label in ["LagoonGold","LagoonRose","PorchClowns","PierViolet","MarketCoral","StationGold","SunsetShoal"]:
		for e in region.fish_emitters():
			if e.get_parent().name != label:continue
			follow_school=e
			e.set_process(false)
			fish_clock=3.7
			print("follow ",label)
			await clip(4,Vector3.ZERO,Vector3.ZERO,Vector3.RIGHT,Vector3.RIGHT,55)
			follow_school=null
			e.set_process(true)
	await clip(5,Vector3(-30,26,19),Vector3(-14,38,16),Vector3(-66,14,69),Vector3(-72,35,68),58)

func pearl():
	region.dive_controller.set_process(false)
	region.dive_controller.set_physics_process(false)
	await clip(5,Vector3(7.8,-18.25,-38.6),Vector3(9.2,-19.45,-41.7),Vector3(9,-19.7,-47),Vector3(9,-20,-48),65)
	await clip(5,Vector3(7,-19.8,-39.4),Vector3(9,-20.84,-41.4),Vector3(9,-22,-44),Vector3(9,-21.3,-45.6),60)
	await clip(5,Vector3(59.6,-15.2,36),Vector3(60,-16.3,33),Vector3(60,-16.7,29),Vector3(60,-17,28),62)
	await clip(5,Vector3(84,-16,30.5),Vector3(84,-16.73,28.75),Vector3(84,-17,25),Vector3(84,-17.3,25.6),58)
	await clip(5,Vector3(8,-18,-41),Vector3(8,-15,-40),Vector3(10,-7,-48),Vector3(12,2,-49),68)
	await clip(5,Vector3(6,21,34),Vector3(-6,17,40),Vector3(7,18,72),Vector3(-6,14,72),52)
	await clip(5,Vector3(-1,12,-38),Vector3(-8,19,-41),Vector3(-14,46,-78),Vector3(-25,56,-75),68)
	await clip(5,Vector3(36,44,-38),Vector3(34,51,-37),Vector3(64,86,-50),Vector3(73,90,-43),61)
	await clip(5,Vector3(15,-17.4,-32),Vector3(17,-18.4,-28),Vector3(14,-20,-27),Vector3(12,-20,-23),61)
	await clip(5,Vector3(17,-18,-38),Vector3(12,-17,-37.5),Vector3(9,-19,-43),Vector3(9,-19,-44),64)
	await clip(5,Vector3(57,-15,27),Vector3(61,-15.8,26),Vector3(59,-16.5,33),Vector3(60,-15.4,36),63)
	await clip(5,Vector3(-15,72,43),Vector3(-22,78,38),Vector3(15,101,72),Vector3(15,108,59),61)

	await clip(5,Vector3(8.35,-18.1,-39),Vector3(9.2,-18.35,-44),Vector3(8.6,-20,-49),Vector3(9.6,-20,-54),65)
	await clip(5,Vector3(60,-16,29),Vector3(60,-16,34),Vector3(60,-15.8,38),Vector3(61,-13.6,41),68)
	await clip(6,Vector3(7,-16,-46),Vector3(10.5,-17,-45),Vector3(9,-20,-41),Vector3(11,-19,-40),60)
	await clip(6,Vector3(85,-15,31),Vector3(83.2,-15.3,28),Vector3(85,-16.25,24),Vector3(84,-16.1,21),63)
	await clip(6,Vector3(45,80,-37),Vector3(45,62,-37),Vector3(65,89,-53),Vector3(60,76,-53),62)

	await clip(5,Vector3(8.6,-17,-39.3),Vector3(9.1,-18.1,-42.6),Vector3(9,-20.6,-46),Vector3(10,-20.8,-50),63)
	await clip(6,Vector3(48,93,-27),Vector3(48,90,-27),Vector3(51.9,102,-29.6),Vector3(52.5,102,-30),56)
	await clip(6,Vector3(9,-17.2,-43),Vector3(10,-17.6,-44),Vector3(12,-20,-48),Vector3(14,-20,-47),55)

func blue():
	region.dive_controller.set_process(false)
	region.dive_controller.set_physics_process(false)
	await clip(6,Vector3(43,27,53),Vector3(19,24,51),Vector3(18,17,23),Vector3(14,23,25),65)
	await clip(6,Vector3(5,28,-34),Vector3(21,22,-30),Vector3(15,20,-11),Vector3(15,21,-10),64)
	await clip(5,Vector3(40,9,-22),Vector3(39,15,-29),Vector3(16,12,-9),Vector3(12,14,-9),62)
	await clip(5,Vector3(6,21,34),Vector3(-6,17,40),Vector3(7,18,72),Vector3(-6,14,72),52)
	await clip(6,Vector3(7.8,-17.6,-38.6),Vector3(9.2,-18,-42),Vector3(9,-20,-47),Vector3(9,-20,-48),64)
	await clip(5,Vector3(59.6,-15.2,36),Vector3(60,-16.3,33),Vector3(60,-16.7,29),Vector3(60,-17,28),62)
	await clip(5,Vector3(85,-15,31),Vector3(83.2,-15.3,28),Vector3(85,-16.25,24),Vector3(84,-16.1,21),63)
	await clip(5,Vector3(45,80,-37),Vector3(45,62,-37),Vector3(65,89,-53),Vector3(60,76,-53),62)
	await clip(5,Vector3(36,44,-38),Vector3(34,51,-37),Vector3(64,86,-50),Vector3(73,90,-43),61)
	for name in ["tall_inner_31","tall_inner_26","tall_outer_00","tall_inner_24"]:
		var item=names.get(name)
		if not item:item=region.get_node("ExistingModels/SunkenCity/tall_outer_00_slender_tower")
		var bounds=item.get_node("Visual").get_child(0).mesh.get_aabb()
		var p=Vector3(bounds.size.x*.31,bounds.end.y-3.75,bounds.size.z*.5)
		await clip(5,item.to_global(p+Vector3(2,1.2,6)),item.to_global(p+Vector3(-1,1,3.4)),item.to_global(p),item.to_global(p+Vector3(0,.4,0)),51)
	await clip(5,Vector3(-30,26,19),Vector3(-14,38,16),Vector3(-66,14,69),Vector3(-72,35,68),58)

	await clip(5,Vector3(60,-16.4,33.6),Vector3(60,-16.68,32.7),Vector3(60,-17.2,30),Vector3(61,-17.2,30),52)
	await clip(5,Vector3(8.5,-17.35,-40.6),Vector3(9,-17.9,-43.3),Vector3(10,-20,-48),Vector3(12,-20,-48),55)
	await clip(5,Vector3(8,-15,-46),Vector3(9,-16.9,-44),Vector3(11,-20,-41),Vector3(13,-21,-40),63)

func daylight():
	region.dive_controller.set_process(false)
	region.dive_controller.set_physics_process(false)
	if sample:
		var sun: DirectionalLight3D=region.get_node("SunRays")
		cam.global_position=Vector3(-85,83,84)
		cam.look_at(Vector3(-112,84,112))
		cam.fov=58
		for i in 5: await process_frame
		print("direct sun ",sun.light_energy," angle ",sun.global_basis.z," ambient ",region.get_node("WorldEnvironment").environment.ambient_light_energy)
		region.set_process(false)
		for state in [true,false]:
			sun.visible=state
			for tick in 5: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("sun_%s.png"%state))
		sun.visible=true
		region.set_process(true)
	await clip(5,Vector3(-87,74,87),Vector3(-89,87,89),Vector3(-112,86,112),Vector3(-112,92,112),58)
	await clip(5,Vector3(-86,71,15),Vector3(-91,83,20),Vector3(-112,78,37),Vector3(-112,82,37),54)
	await clip(7,Vector3(-92,74,104),Vector3(-95,74,102),Vector3(-102,73,104),Vector3(-102,73,104),49)
	await clip(7,Vector3(58,81,94),Vector3(53,81,94),Vector3(50,78.5,100),Vector3(48,78.5,101),53)
	await clip(6,Vector3(49,85,67),Vector3(45,84,68),Vector3(42,78,83),Vector3(42,78,83),51)
	await clip(7,Vector3(-70,76,47),Vector3(-73,74,49),Vector3(-78,74,54),Vector3(-80,75,55),39)
	await clip(7,Vector3(-76,73,49),Vector3(-74,74,49),Vector3(-80,74,55),Vector3(-83,74,53),45)
	await clip(7,Vector3(-86,62,63),Vector3(-84,64,61),Vector3(-76,78,54),Vector3(-74,80,53),57)
	await clip(7,Vector3(-82,68,58),Vector3(-84,70,56),Vector3(-78,74,54),Vector3(-78,75,54),49)
	region.get_node("UpperTurtles").set_process(false)
	region.get_node("UpperTurtles").sample_at(-3.6)
	region.get_node("UpperTurtles").set_process(true)
	await clip(7,Vector3(78,75,-33),Vector3(81,77,-30),Vector3(89,79,-38),Vector3(90,80,-35),42)
	region.get_node("UpperTurtles").set_process(false)
	turtle_track = true
	await clip(8,Vector3(-5,2,2.75),Vector3(-3.3,.6,1.0),Vector3(0,0,.25),Vector3(0,0,.35),37)
	turtle_track = false
	region.get_node("UpperTurtles").set_process(true)
	await clip(6,Vector3(8.5,-17.35,-40.6),Vector3(9,-17.9,-43.3),Vector3(10,-20,-48),Vector3(12,-20,-48),55)
	await clip(6,Vector3(60,-16.4,33.6),Vector3(60,-16.68,32.7),Vector3(60,-17.2,30),Vector3(61,-17.2,30),52)

# The same clock drives swimming and caustics in every material comparison.
func fish_light_review():
	region.set_physics_process(false)
	region.dive_controller.set_process(false)
	region.dive_controller.set_physics_process(false)
	region.dive_controller.character.visible = false
	region._diving = false
	for group in region.fish_emitters():
		group.set_process(false)
	if not cam.has_node("DiveLamp"):
		region._build_dive_lamp()
	var spot: SpotLight3D = cam.get_node("DiveLamp")
	spot.hide()
	var shots = [
		["SaffronWindows",Vector3(-2.9,.16,-2.7),48,5],
		["PorchClowns",Vector3(-3.5,.39,.67),43,6],
		["LagoonGold",Vector3(-2.25,.93,2.2),47,5],
		["SilverVortex",Vector3(-2.9,-4.41,2.01),55,6],
		["SouthClown",Vector3(2.22,.65,-1.98),45,5],
		["RoofButterflies",Vector3(-1.58,.35,1.38),45,5],
		["TurtleCurrent",Vector3(-1.58,.25,1.38),40,5],
		["SilverVeil",Vector3(1.6,.52,-1.06),48,6],
		["SouthSaffron",Vector3(-2.2,-.5,1.3),43,6],
		["SilverVortex",Vector3(1.36,.3,-1.76),51,6],
		["SaffronWindows",Vector3(1.19,.29,-.94),42,6],
		["PorchClowns",Vector3(-1.83,.2,.37),41,5],
		["LagoonGold",Vector3(-1.52,.3,1.3),42,5],
	]
	# SHOALS_FILM keeps the same shot order and clocks for previews and the final reel.
	# An optional fifth field is a fixed world target, with a short orbit for context.
	var scenic := OS.has_environment("SHOALS_FILM")
	if scenic:
		region.get_node("UpperTurtles").set_process(false)
		shots = [
			["EntryRing",Vector3(1.5,.32,-1.7),44,4], shots[4], shots[7], shots[3],
			["TurtleCurrent",Vector3(7.65,.85,-1.4),45,5,Vector3(89.3,79.5,-39.5)],
			["MarketCoral",Vector3(1.55,.4,3.7),51,5,Vector3(17.9,-12.5,43.1)],
			["LagoonRose",Vector3(-1.95,1.32,-3.6),52,4,Vector3(10.45,-17.72,-43.4)], shots[5],
		]
	elif not sample:
		shots = [shots[4],shots[7],shots[3],shots[8],shots[5],shots[11]]
	for shot in shots:
		var group = region.get_node("FishPaths/"+shot[0]+"/Emitter")
		var length_frames: int = int(shot[3])*24
		var count: int = 5 if sample else length_frames
		cam.fov = shot[2]
		for j in count:
			var u := float(j)/(count-1)
			var clock: float = 3.7 + u*(length_frames-1)/24.
			var anchor: Vector3 = shot[4] if shot.size() > 4 else (group.global_transform * group.agent_transforms(clock)[0]).origin
			if scenic:
				region.get_node("UpperTurtles").sample_at(clock - 6.0)
			var offset: Vector3 = shot[1]
			cam.global_position = anchor + offset.rotated(Vector3.UP, u*.34)
			cam.look_at(anchor)
			region.sample_fish(clock)
			spot.visible = shot[0] in ["LagoonGold","PorchClowns"] and u>.34
			region._clock = clock-1./24.
			region.MaterialLib.freeze_time(clock)
			if j == 0:
				for tick in 3: await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var file:=("%02d_%d.jpg"%[shot_index,j]) if sample else ("%05d.jpg"%frame)
			root.get_texture().get_image().save_jpg(folder.path_join(file),.96)
			frame+=1
		print("FISH ",shot[0]," end ",frame," lamp ",spot.is_visible_in_tree())
		shot_index+=1
	if sample:
		# Render only the real fish batches on black. First light with the sun,
		# then remove it as well to measure any residual self-illumination.
		region.set_process(false)
		var tank := SubViewport.new()
		tank.size = Vector2i(768,432)
		tank.own_world_3d = true
		tank.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(tank)
		var env := Environment.new()
		env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color.BLACK
		var lens := Camera3D.new()
		lens.environment = env
		tank.add_child(lens)
		lens.fov = 45
		lens.make_current()
		var sun := DirectionalLight3D.new()
		tank.add_child(sun)
		sun.global_basis = region.get_node("SunRays").global_basis
		var lamp: SpotLight3D = spot.duplicate()
		lens.add_child(lamp)
		for test in ["LagoonGold","SouthClown"]:
			var group = region.get_node("FishPaths/"+test+"/Emitter")
			var center: Vector3 = (group.global_transform*group.agent_transforms(3.7)[0]).origin
			cam.global_position = center + Vector3(1.63,.32,-1.28)
			cam.look_at(center)
			lens.global_transform = cam.global_transform
			region.sample_fish(3.7)
			region._update_underwater_view()
			region.MaterialLib.freeze_time(3.7)
			sun.light_energy = region.get_node("SunRays").light_energy
			sun.light_color = region.get_node("SunRays").light_color
			var batch: MultiMeshInstance3D = group.get_node("FishLod0")
			var clone := MultiMeshInstance3D.new()
			clone.multimesh = batch.multimesh
			clone.material_override = batch.material_override
			clone.extra_cull_margin = 8
			tank.add_child(clone)
			clone.global_transform = batch.global_transform
			for state in ["direct","lamp","off"]:
				sun.visible = state=="direct"
				lamp.visible = state=="lamp"
				for k in 5: await process_frame
				await RenderingServer.frame_post_draw
				var capture := tank.get_texture().get_image()
				capture.save_png(folder.path_join("%s_%s.png"%[test,state]))
				var maximum := 0.0
				for yy in range(0,capture.get_height(),2):
					for xx in range(0,capture.get_width(),2):
						maximum = maxf(maximum,capture.get_pixel(xx,yy).v)
				print("SCALES ",test," ",state," peak ",maximum)
				if (state=="off" and maximum>.005) or (state!="off" and maximum<.03):
					push_error("Unexpected illumination in "+test+" "+state)
					quit(1)
					return
			clone.free()
		tank.queue_free()

func exploration():
	region.dive_controller.set_process(false)
	region.dive_controller.set_physics_process(false)
	region.dive_controller.character.visible=false
	region._diving=false
	var exits := 0
	for item in region.get_node("ExistingModels/SunkenCity").get_children():
		if not item.has_meta("door"): continue
		var door: Vector3 = item.get_meta("door")
		var size: Vector3 = item.get_node("Visual").get_child(0).mesh.get_aabb().size
		var center: Vector3 = item.to_global(door)
		var both := 0
		for side in [-1.,1.]:
			var outer: Vector3 = item.to_global(door+Vector3(0,0,side*(size.z*.5+.45)))
			if not region.collision_runtime.try_set_viewer_position(outer): continue
			region.dive_set_position(outer)
			region.dive_move(center-outer)
			if region.dive_position().distance_to(center)>.15: continue
			region.dive_move(outer-center)
			if region.dive_position().distance_to(outer)<.15: both+=1
		print("ROOM ",item.name," ",item.get_meta("theme")," ",both," ",center," size ",size)
		if both>0: exits+=1
	print("RETURN ",exits)
	region.dive_set_position(Vector3.ZERO)
	if exits!=27:
		push_error("Not all rooms have a safe return")
		quit(1)
		return
	# Preview the actual pickups at the authored sites without granting inventory or saving.
	var finds = preload("res://src/keepsakes/dive_keepsakes.gd").new()
	var materials = preload("res://src/diving/seabed_materials.gd").new()
	var ports := {"enabled":func():return false, "taken":func(_m,_k):return false,
		"notify":Callable(),"collect":Callable(),"day":Callable(),"held":Callable(),"release":Callable()}
	finds.configure(region,"dive_home_seabed",true,ports,[])
	region.add_child(finds)
	finds.set_physics_process(false)
	for group in region.get_node("KeepsakeLayout").get_children():
		for marker in group.get_children():
			finds._spawn_authored(marker)
	materials.configure(region,"dive_home_seabed",region.get_node("MaterialLayout"),ports)
	region.add_child(materials)
	materials.set_physics_process(false)
	materials._spawn()
	print("SITES ",finds._bodies.size()," + ",materials._bodies.size())
	if finds._bodies.size()!=20 or materials._bodies.size()!=6:
		quit(1)
		return
	var space := cam.get_world_3d().direct_space_state
	for prop in materials._bodies:
		var point: Vector3 = prop.global_position
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*.7,point-Vector3.UP*.9,1))
		print("GROUND ",prop.name," ",point," ",hit.get("position"))
		if hit.is_empty() or absf(hit.position.y-point.y)>.06:
			quit(1)
			return
	if not cam.has_node("DiveLamp"): region._build_dive_lamp()
	cam.get_node("DiveLamp").visible=true
	for j in [25,26,27,28,24]:
		await shop(j,5,Vector3(-.45,-.64,11.2),Vector3(.35,-1.47,1.4),Vector3(0,-1,2.5),Vector3(0,-1.5,-5.5),69)
	for label in ["Globe","Book","Radio","TeaKettle","SeashellFrame","Lantern","Vase","Compass","SeedBridge","SoilLower","SeedFar"]:
		var mark = region.find_child(label,true,false)
		if not mark is Marker3D:
			push_error("Missing "+label)
			quit(1)
			return
		var pt: Vector3 = mark.global_position
		var delta := Vector3(1.1,1.96,-5.5) if pt.y>0 else Vector3(2.81,2.15,2.78)
		await clip(4,pt+delta,pt+Vector3(-delta.x*.44,1.29,delta.z*.65),pt+Vector3.UP*.42,pt+Vector3.UP*.32,51)
	var lot=names.tall_inner_25
	var p: Vector3=lot.get_meta("door")
	await clip(8,lot.to_global(p+Vector3(0,-.82,11)),lot.to_global(p+Vector3(0,-.82,-9)),Vector3(-1.25,1.34,-4.6),Vector3(-.75,1.12,-4.2),66,true)
	if OS.has_environment("DRIFT_FILM"):
		for street in ["vending_instance_002","DETAIL2_vending_021","DETAIL2_bench_015","sign_board_instance_002"]:
			var obj = region.get_node("ExistingModels/SunkenCity/"+street)
			var pt: Vector3 = obj.global_position
			await clip(4,pt+Vector3(-3.9,3.8,5.2),pt+Vector3(.8,2.5,4.9),pt+Vector3.UP*.56,pt+Vector3.UP*.56,54)
		for j in [26,28]:
			for x in [-1.,1.]:
				await shop(j,5,Vector3(0,-.9,4),Vector3(0,-1.58,.7),Vector3(x*4,-1.9,-1),Vector3(x*4,-1.84,-1.2),64)
