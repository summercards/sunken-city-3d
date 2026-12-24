extends "res://tools/record_home_projects.gd"
## Two continuous frame sequences. Synthetic key presses and clicked Controls
## drive the book. Supply locations, stock and story milestones only in this
## isolated scene. Use the same placement and interaction owners as play.
const OUT := "res://outputs/harbor-home"
var room_center: Vector3
var furnishings := {}
var editor
var bag
var lean := false
var clip := "build"
var counter := 0

func _capture() -> void:
	var picture := root.get_texture().get_image()
	if not _check_frame(picture): return
	counter += 1
	frames += 1

func _check_frame(picture: Image) -> bool:
	if picture == null or picture.is_empty() or picture.save_jpg(OUT.path_join("%s%05d.jpg"%[clip,counter]),0.93) != OK:
		_check(false, "frame write")
		return false
	return true

func _shot(title: String, length: int, drift := Vector3.ZERO) -> void:
	print("[harbor-shot] ",clip," ",counter," ",title)
	var start := camera.global_position
	for i in length:
		if drift != Vector3.ZERO:
			camera.global_position = start + drift*smoothstep(0.0,1.0,float(i)/float(length))
		await process_frame
		if lean and i != int(length*0.65): continue
		await RenderingServer.frame_post_draw
		_capture()

func _run() -> void:
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name",""))
	if not user.ends_with("/visual-harbor-home") or DisplayServer.get_name()=="headless" or not "--nosave" in OS.get_cmdline_user_args():
		quit(2)
		return
	lean = OS.get_environment("HARBOR_PREVIEW") == "1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.world_clock.paused = true
	main.weather_service.paused = true
	main.weather_service.set_weather("clear")
	await _watch(24)
	if main._title_active:
		main.title_camera.finish(main.cam)
		main._resume_after_avatar_or_title()
	await _watch(8)
	editor = main.building_controller
	bag = root.get_node("Economy").inventory
	root.add_child(camera)
	_daylight()
	await _make_garden()
	if not failures: await _house()
	if not failures:
		print("[harbor-build] frames=", counter)
		counter = 0
		clip = "home"
		await _evening()
	print("[harbor-home] %d checks, %d failures frames=%d" % [checks,failures,frames])
	quit(1 if failures else 0)

func _make_garden() -> void:
	main.journey.begin_new_journey()
	main.journey.unlock_for_npc("npc_nan_zhi")
	var plot := Roof.garden(main,bag)
	var center := Roof.Catalog.ORIGIN+Vector3(plot.px,0,plot.pz)
	_look(center+Vector3(-5,6,7),center+Vector3(1,0.2,-0.6))
	bag.set_count("wood",12)
	bag.set_count("soil",6)
	await _watch(75)
	await _shot("garden",28)
	await _tap(KEY_K)
	var book = editor.book
	if not _check(book._visible_cards.size()==3 and book.get_node("HarborNote").visible and book.cards.platform_5x5.shortage,"fresh page with shortage"): return
	await _shot("postcard",95)
	if not await _click(book.cards.planter): return
	editor.keyboard_mode = true
	editor.manual_level = true
	editor.keyboard_cursor = center
	editor.update_preview(Vector2.ZERO)
	await _shot("planter",26)
	await _tap(KEY_ENTER)
	editor.close()
	await _shot("first bed",103)
	var first: String = editor._last_built_id
	if not _check(first!="" and bag.count("wood")==9 and main.building.row(first).left==0,"first bed"): return
	await _tap(KEY_K)
	await _shot("enabled",24)
	if not await _click(editor.view.buttons.extend): return
	if not _check(not editor._extension.is_empty() and editor._hint_text=="","edge ready "+editor._hint_text): return
	await _shot("edge",45)
	if not await _click(editor.view.buttons.place): return
	editor.close()
	await _shot("second bed",104)
	var second: String = editor._last_built_id
	if not _check(first!=second and bag.count("wood")==6,"second bed"): return
	await _tap(KEY_K)
	if not await _click(editor.view.buttons.undo): return
	if not _check(editor.demolition.confirmation_open(),"undo dialog"): return
	await _shot("undo",45)
	if not await _click(editor.demolition.yes_button): return
	editor.close()
	if not _check(main.building.row(second).is_empty() and bag.count("wood")==9,"undo refunded"): return
	await _shot("refund",28)
	main.journey.tended()
	main.journey.gathered("plot",{"vegetable":2})
	main.journey.found_in_attic()
	bag.set_count("wood",140)
	await _watch(55)

func _part(part: Node3D, kind: String) -> void:
	if kind=="platform_5x5":
		room_center=part.global_position
		_look(room_center+Vector3(-8,7,8),room_center+Vector3(0,2.4,0))
	await _shot(kind,22)

func _house() -> void:
	main.set_physics_process(false)
	var frame := await Roof.build(main,bag,_part,true)
	if not _check(frame!="","frame assembled"): return
	Roof.doorway(main)
	await _watch(38)
	await _tap(KEY_K)
	var book=editor.book
	if not await _click(book.category_buttons.structure): return
	await _shot("frame cards",48)
	if not await _click(book.cards.roof_flat_5x5): return
	editor.keyboard_mode=true
	editor.keyboard_cursor=room_center
	editor.update_preview(Vector2.ZERO)
	await _shot("roof from the door",38)
	if not _check(editor._hint_text=="" and is_equal_approx(editor.preview.py,Roof.Catalog.LAYER_HEIGHT),"reach roof "+editor._hint_text): return
	await _tap(KEY_ENTER)
	editor.close()
	await _shot("top",150)
	if not _check(main.building.recipe_reason("table")=="","furniture unlocked"): return
	await _tap(KEY_K)
	if not await _click(book.category_buttons.decoration): return
	await _shot("furnishing cards",58)
	await _tap(KEY_ESCAPE)
	_stand(Vector3(0,0,1.33))
	_look(room_center+Vector3(-4.8,4.6,5.8),room_center+Vector3(0,0.8,0))
	await _watch(6)
	root.get_node("Economy").energy.refill()
	await _tap(KEY_K)
	if not await _click(book.cards.table): return
	editor.keyboard_mode=true
	editor.keyboard_cursor=room_center+Vector3(0,0,-0.55)
	editor.manual_level=true
	editor.build_level=0.0
	editor.update_preview(Vector2.ZERO)
	await _shot("table preview",30)
	if not _check(editor._hint_text=="","table valid "+editor._hint_text): return
	await _tap(KEY_ENTER)
	editor.close()
	await _shot("table",102)
	furnishings.table = editor._last_built_id
	if not _check(main.building.row(furnishings.table).get("kind")=="table","real table"): return
	for part in [["stool",0,0.55],["flower_pot",1.21,0.18],["lamp_post",-1.55,0.05],
			["oil_lamp",-1.46,1.04],["storage_crate",1.46,-1.54],["wind_chime",-1.92,-1.92]]:
		var req := {"kind":part[0],"px":room_center.x-Roof.Catalog.ORIGIN.x+part[1],
			"pz":room_center.z-Roof.Catalog.ORIGIN.z+part[2],"py":0.0,"turn":0,"support":""}
		var supports := Roof.Assembly.support_ids(req,main.building.layout())
		if not supports.is_empty(): req.support=supports[0]
		var result: Dictionary=main.building.begin(req)
		if not _check(result.ok,part[0]+" "+result.get("reason","")): return
		furnishings[part[0]]=result.id
		main.building.tick(10.0)
		await _shot(part[0],17)
	await _shot("room",42)

func _stand(offset: Vector3) -> void:
	var feet := room_center+offset
	main.actor_controller.restore_pose({"mode":0,"player":[feet.x,feet.y,feet.z]})

func _use(kind: String,event: String) -> bool:
	var node: Node3D=main.building_world.node_for(furnishings[kind])
	var result: Dictionary=node.interact(main.interactor)
	return _check(result.get("event","")==event,kind+" "+event+" "+str(result))

func _evening() -> void:
	Roof.doorway(main)
	# Keep the second sequence focused on the furnished room.
	root.canvas_cull_mask = 0
	_look(room_center+Vector3(-9,5.3,7.2),room_center+Vector3(0,2.6,0))
	await _watch(5)
	await _shot("outside",66,Vector3(0.7,-0.25,0.6))
	_stand(Vector3(0,0,1.33))
	_look(room_center+Vector3(-4.5,4.5,5.4),room_center+Vector3(0,0.9,0))
	await _watch(6)
	await _shot("inside",42)
	if not _use("flower_pot","flowers"): return
	_look(room_center+Vector3(3.2,2.15,3.3),room_center+Vector3(0.52,0.65,-0.08))
	await _shot("flowers",42)
	if not _use("table","tea"): return
	_look(room_center+Vector3(3.04,2.32,-2.96),room_center+Vector3(0,0.9,-0.25))
	await _shot("tea",60,Vector3(-0.23,-0.1,-0.21))
	if not _use("table","reading"): return
	await _shot("reading",54)
	if not _use("table","table_cleared"): return
	if not _use("table","tea"): return
	_look(room_center+Vector3(-3.15,2.1,-3.0),room_center+Vector3(0,0.77,0))
	if not _use("stool","home_seated"): return
	await _shot("seat",80,Vector3(0.34,-0.08,-0.33))
	await _tap(KEY_E)
	if not _check(not main.actor_controller.is_bar_seated(),"stood up"): return
	main.world_clock.seconds=18.7*3600
	main.world_clock.changed.emit(main.world_clock.query())
	await _watch(36)
	_look(room_center+Vector3(-3.9,3.4,4.0),room_center+Vector3(0,0.87,-0.1))
	if not _use("lamp_post","lamp_off"): return
	await _shot("lamplight",33)
	if not _use("lamp_post","lamp_on"): return
	await _shot("lit",42)
	if not _use("stool","home_seated"): return
	_look(room_center+Vector3(3.65,2.56,-3.3),room_center+Vector3(0,0.92,-0.06))
	await _shot("evening",85,Vector3(-0.55,-0.21,-0.4))
