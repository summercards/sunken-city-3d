extends "res://tools/record_harbor_home.gd"
## Isolated in-game demonstration. Every phase goes through the actual book.
const Plan = preload("res://src/building/estate_plan.gd")
const HEIGHT = Plan.Catalog.LAYER_HEIGHT
var center: Vector3
var cut
var economy
var mask: int

func _run() -> void:
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name",""))
	if not user.ends_with("/visual-estate") or DisplayServer.get_name()=="headless" or not "--nosave" in OS.get_cmdline_user_args():
		quit(2)
		return
	lean=OS.get_environment("ESTATE_PREVIEW")=="1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	main._autosave_on=false
	main.world_clock.paused=true
	main.weather_service.paused=true
	main.weather_service.set_weather("clear")
	await _watch(24)
	if main._title_active:
		main.title_camera.finish(main.cam)
		main._resume_after_avatar_or_title()
	await _watch(8)
	root.add_child(camera)
	economy=root.get_node("Economy")
	editor=main.building_controller
	main.journey.grant_all()
	bag=economy.inventory
	if not await _open_builder():
		quit(1)
		return
	await _watch(6)
	await _shot("builder",64)
	for button in main.npc_career_panel._buttons:
		if button.get_meta("career_command","")=="survey_cottage":
			button.pressed.emit()
			break
	if not _check(main.building.surveyor,"received surveyor"):
		quit(1)
		return
	await _shot("tool",48)
	if OS.get_environment("SURVEY_INTRO")=="1":
		print("[estate] %d checks, %d failures frames=%d"%[checks,failures,frames])
		quit(1 if failures else 0)
		return
	main._debug_teleport("zone5")
	main.actor_controller.restore_pose({"mode":0,"player":[28.8,1.49,20.925]})
	root.get_node("GameState").enter_zone("zone5")
	var p: Vector2=Plan.new(main.building._fixed["@starter/DeckSE"],0,false,0).origin
	center=Plan.Catalog.ORIGIN+Vector3(p.x,0,p.y)
	main.set_physics_process(false)
	cut=main.building_world.get_node("HomeCutaway")
	cut.set_exterior(true)
	mask=root.canvas_cull_mask
	_daylight()
	if OS.get_environment("WALK_IN")=="1":
		await _entry()
		print("[estate] %d checks, %d failures frames=%d"%[checks,failures,frames])
		quit(1 if failures else 0)
		return
	if OS.get_environment("BORROW_FILM")=="1":
		await _borrow_film()
		print("[estate] %d checks, %d failures frames=%d"%[checks,failures,frames])
		quit(1 if failures else 0)
		return
	await _assemble()
	if OS.get_environment("LIGHT_FILM")=="1" and not failures:
		lean=false
		clip="light"
		counter=0
		root.canvas_cull_mask=0
		var w=main.building_world
		var lamp=w._lamps[0]
		var bulb=lamp.get_node("WarmLamp")
		_look(center+Vector3(8,9,29),center+Vector3(0,4,-2))
		for hour in [16.8,17.7,18.0,19.5,21.0]:
			main.world_clock.seconds=hour*3600
			main.world_clock.changed.emit(main.world_clock.query())
			await _shot("dusk",32)
			_check(bulb.visible==(hour>=18),"automatic dusk")
		var unpowered_energy: float = bulb.light_energy
		w.change_ambience(w._panels[0])
		await _shot("solar",65,Vector3(-5,0,0))
		_check(bulb.light_energy > unpowered_energy * 1.12 and bulb.light_energy < unpowered_energy * 1.32, "subtle solar boost")
		_check(bulb.light_energy < 0.72 and bulb.light_specular <= 0.15 and bulb.light_color.b < 0.5, "warm lamp avoids harsh highlights")
		_look(center+Vector3(-6.65,2.35,-7.65),center+Vector3(-5.45,0.98,-10.25))
		for mode in [1,0,2]:
			w.change_ambience(lamp)
			await _shot("switch",38)
			_check(lamp.style_index==mode and bulb.visible==(mode!=1),"lamp mode")
		_look(center+Vector3(3,4,20),center+Vector3(0,2,7))
		await _shot("water",78,Vector3(-4,0,0))
		_look(center+Vector3(-9,8,30),center+Vector3(0,4,-1))
		for hour in [5.5,6.0,6.6,8.0]:
			main.world_clock.seconds=hour*3600
			main.world_clock.changed.emit(main.world_clock.query())
			await _shot("morning",32)
			_check(bulb.visible==(hour<6),"dawn")
	if not failures and OS.get_environment("STAGE_FILM")!="1":
		print("[harbor-build] frames=",counter)
		counter=0
		clip="home"
		await _tour()
	print("[estate] %d checks, %d failures frames=%d"%[checks,failures,frames])
	quit(1 if failures else 0)

func _borrow_film() -> void:
	lean=false
	clip="borrow"
	counter=0
	main.cam.make_current()
	main.cam.restore_follow(main.player)
	main.cam.set_distance(22)
	var book=editor.book
	economy.energy.refill()
	bag.set_count("wood",0)
	bag.set_count("soil",0)
	bag.set_count("coins",0)
	await _watch(12)
	await _tap(KEY_K)
	if not await _click(book.estate_tab): return
	await _shot("borrow page",42)
	if not await _click(book.estate_page.submit): return
	if not _check(editor.survey!=null and editor.survey.visible,"borrow survey opens"): return
	await _tap(KEY_R)
	await _tap(KEY_R)
	await _tap(KEY_R)
	await _tap(KEY_R)
	if not await _click(editor.survey.accept): return
	await _shot("marked site",34)
	await _tap(KEY_K)
	if not await _click(book.estate_tab): return
	if not _check(book.estate_page.borrow.visible and not book.estate_page.submit.disabled,"borrow button available without materials"): return
	await _shot("borrow offer",38)
	if not await _click(book.estate_page.borrow): return
	if not _check(book.estate_page.confirming and book.estate_page.borrowing,"borrow confirmation"): return
	await _shot("borrow confirm",38)
	if not await _click(book.estate_page.confirm): return
	if not _check(main.building.work_left>0 and not main.building.estate_status().owed.is_empty(),"borrow starts work"): return
	_check(bag.count("wood")==0 and bag.count("soil")==0 and bag.count("coins")==0,"nothing taken upfront")
	var label: String=main.building.estate_status().stages[0]
	await _shot(label+" borrowed",52)
	await _shot(label+" borrowed",52)
	await _shot("borrow finished",42)
	if not _check(main.building.work_left<=0 and main.building.estate_status().stage==1 and not main.building.estate_status().owed.is_empty(),"first stage delivered with supplies owed"): return
	if not _check(not editor.active and editor.survey!=null and not editor.survey.visible,"borrow camera returned to follow"): return
	await process_frame
	await _tap(KEY_K)
	if not await _click(book.estate_tab): return
	if not _check(book.estate_page.repay.visible and not book.estate_page.repay.disabled and not book.estate_page.submit.visible,"owed page shows repayment only"): return
	await _shot("owed page",48)
	if not await _click(book.estate_page.repay): return
	if not _check(not main.building.estate_status().owed.is_empty() and book.estate_page.message.text.contains("还不够"),"short repayment blocked"): return
	await _shot("short repayment",42)
	var owed: Dictionary=main.building.estate_status().owed.duplicate(true)
	bag.set_count("wood",int(owed.get("wood",0)))
	bag.set_count("soil",int(owed.get("soil",0)))
	bag.set_count("coins",int(owed.get("coins",0)))
	await _watch(6)
	if not await _click(book.estate_page.repay): return
	if not _check(main.building.estate_status().owed.is_empty() and bag.count("wood")==0 and bag.count("coins")==0,"full repayment clears supplies owed"): return
	await _shot("repaid",42)
	var next: Dictionary=main.building.estate_status().cost.duplicate(true)
	bag.set_count("wood",int(next.get("wood",0)))
	bag.set_count("soil",int(next.get("soil",0)))
	bag.set_count("coins",int(next.get("coins",0)))
	await _watch(4)
	if not await _click(book.estate_page.submit): return
	if not _check(book.estate_page.confirming and not book.estate_page.borrowing,"next stage payable"): return
	await _shot("next stage",34)
	if not await _click(book.estate_page.confirm): return
	if not _check(main.building.work_left>0 and main.building.estate_status().stage==1,"next stage starts after repayment"): return
	await _shot("next foundations",48)
	await _shot("next finished",42)

func _assemble() -> void:
	var book = editor.book
	main.cam.make_current()
	main.cam.restore_follow(main.player)
	main.cam.set_distance(22)
	await _watch(36)
	for i in main.building.estate_status().stages.size():
		economy.energy.refill()
		bag.set_count("wood",720 if i==0 else 300)
		bag.set_count("soil",0 if i==0 else 60)
		bag.set_count("coins",100)
		root.canvas_cull_mask=mask
		await _tap(KEY_K)
		if not await _click(book.estate_tab): return
		if i==0:
			await _shot("tool page",40)
			if not await _click(book.estate_page.submit): return
			if not _check(editor.survey!=null and editor.survey.visible,"outdoor survey"): return
			await _tap(KEY_R)
			await _tap(KEY_R)
			if not _check(editor.survey.accept.disabled,"red"): return
			await _shot("blocked",50)
			await _tap(KEY_R)
			await _tap(KEY_R)
			await _shot("valid",59)
			if not await _click(editor.survey.accept): return
			if not _check(main.building.awaiting_foundation(),"staked"): return
			main.cam.make_current()
			await _shot("reserve",62)
			main.cam.make_current()
			var edge: float=main.player.global_position.x+1.43
			for step in 36:
				main.actor_controller.set_move_intent(Vector3.RIGHT)
				main.actor_controller.tick(1.0/24.0)
				await process_frame
				await RenderingServer.frame_post_draw
				_capture()
			main.actor_controller.set_move_intent(Vector3.ZERO)
			_check(main.player.global_position.x<edge,"cannot walk through")
			await _tap(KEY_K)
			if not await _click(book.estate_tab): return
		if i in [0,3,8]: await _shot("plans",68 if i==0 else 38)
		if not await _click(book.estate_page.submit): return
		if i==0:
			await _shot("confirm",36)
			if not await _click(book.estate_page.cancel): return
			if not _check(main.building.estate_status().stage==0,"no charge on cancel"): return
			if not await _click(book.estate_page.submit): return
		if not await _click(book.estate_page.confirm): return
		if not _check(main.building.work_left>0,"commission %s "%i+book.estate_page.message.text): return
		_check(not editor.active and editor._film_phase==i,"live stage camera")
		var label: String=main.building.estate_status().stages[i]
		await _shot(label,52)
		var eye: Vector3=main.cam.global_position
		await _shot(label,68)
		_check(root.get_camera_3d()==main.cam and eye.distance_to(main.cam.global_position)>1 and absf(main.cam.global_basis.z.y)<0.75,"moving third person")
		await _shot("finish",32)
		if not _check(main.building.work_left<=0 and editor._film_phase<0,"phase finished"): return
	if OS.get_environment("STAGE_FILM")=="1": return
	root.canvas_cull_mask=0
	_look(center+Vector3(-4,16,24),center+Vector3(0,1,4))
	var farm=economy.farm
	var beds:=0
	for row in main.building.query():
		if row.kind!="planter" or not row.has("estate"): continue
		var crop: String=["lettuce","tomato","pumpkin","flower_sun","flower_coral","flower_blue"][floori(beds/6.0)%6]
		var id: String="dynamic/"+row.id
		economy.energy.refill()
		bag.set_count(farm.crops[crop].seed,2)
		var action: Dictionary=farm.plant(id,crop)
		if not _check(action.get("event")=="planted","plant "+crop+str(action)): return
		farm.refill()
		if not _check(not farm.water(id).has("blocked"),"water "+id): return
		farm.debug_set_growth(id,0.0,true)
		beds+=1
		if beds%6==0: await _shot("rows",10)
	_check(beds==48,"two gardens")
	await _shot("full bloom",38,Vector3(0,1,1.2))

func _pose(offset: Vector3) -> void:
	var pos:=center+offset
	main.actor_controller.cancel()
	main.actor_controller.restore_pose({"mode":0,"player":[pos.x,pos.y+0.015,pos.z]})
	main.player.reset_physics_interpolation()

func _walk(direction: Vector3, distance: float, level: int, eye: Vector3, target: Vector3) -> void:
	var start: Vector3=main.player.global_position
	var elapsed:=0
	while (main.player.global_position-start).dot(direction)<distance and elapsed<220:
		main.actor_controller.set_move_intent(direction)
		main.actor_controller.tick(1.0/24.0)
		var at: Vector3=main.player.global_position
		_look(at+eye,at+target)
		await process_frame
		if not lean or elapsed%26==0:
			await RenderingServer.frame_post_draw
			_capture()
		elapsed+=1
	main.actor_controller.set_move_intent(Vector3.ZERO)
	for i in 10: main.actor_controller.tick(1.0/24.0)
	print("[route] ",start-center," -> ",main.player.global_position-center," frames ",elapsed)
	_check(elapsed<220 and absf(main.player.global_position.y-center.y-HEIGHT*level)<0.25,"walk "+str(level))

func _operate_cottage(kind: String, step: float, expected: String) -> void:
	for row in main.building.query():
		if row.kind!=kind: continue
		var node: Node3D=main.building_world.node_for(row.id)
		_pose(node.global_position-center+Vector3(0,0,step))
		await _watch(4)
		var answer: Dictionary=node.interact(main.interactor)
		_check(answer.get("event")==expected,kind+" "+str(answer))
		await _watch(4)
		return
	_check(false,"missing "+kind)

func _repaint() -> void:
	_look(center+Vector3(-3.6,3.1,5.6),center+Vector3(-3.2,2,-2.5))
	await _shot("window boxes",46,Vector3(1.1,0,0))
	_look(center+Vector3(-2,4.35,10),center+Vector3(-2,2.3,-2.5))
	await _operate_cottage("cottage_paint",0.8,"paint_open")
	root.canvas_cull_mask=mask
	var follow: Camera3D=editor.camera
	editor.camera=camera
	await _shot("paint",26)
	if not await _click(editor.paint_panel.swatches[2]): return
	_check(editor.paint_panel.selected==2,"coral swatch")
	for color in [2,0]:
		if color==0: await _tap(KEY_1)
		for x in [-6.92,1.84]:
			var point:=camera.unproject_position(center+Vector3(x,2.1,-2.5))
			var hit: Dictionary=editor._item_under_cursor(point)
			print("[paint] ",point," ",hit.get("kind")," ",hit.get("estate"))
			if not _check(hit.get("estate")=="coast","select siding "+str(hit)): continue
			for down in [true,false]:
				var event:=InputEventMouseButton.new()
				event.position=point
				event.global_position=point
				event.button_index=MOUSE_BUTTON_LEFT
				event.pressed=down
				root.push_input(event,true)
				await _watch(2)
			_check(main.building.row(hit.id).get("paint",0)==color,"brush "+str(color))
			await _shot("painted",23)
	await _tap(KEY_ESCAPE)
	editor.camera=follow
	root.canvas_cull_mask=0
	_check(not editor.active,"put away bucket")

func _tour() -> void:
	_pose(Vector3(0,0,10))
	_look(center+Vector3(-15,27,39),center+Vector3(0,2,0))
	await _watch(6)
	await _shot("overview",88,Vector3(8,-2,-2))
	_look(center+Vector3(15,5,14),center+Vector3(3,1,7))
	await _shot("garden",62,Vector3(-4,1,1))
	_look(center+Vector3(3,11,20),center+Vector3(-1,6.8,-3.2))
	await _shot("coast",66,Vector3(-4,-1,1))
	await _repaint()
	_pose(Vector3(0,0,-6.1))
	cut.set_exterior(false)
	_look(center+Vector3(1.8,13,6),center+Vector3(0,1,-7.5))
	await _watch(3)
	await _shot("first floor",66,Vector3(-3,-1,-0.2))
	_look(center+Vector3(-2,3.3,-5.8),center+Vector3(-4,1,-10))
	await _operate_cottage("cottage_sofa",0.89,"home_seated")
	await _shot("reading",57,Vector3(-1,0,0))
	main.actor_controller.stand_from_bar()
	_look(center+Vector3(-6.65,2.35,-7.65),center+Vector3(-5.45,0.98,-10.25))
	await _operate_cottage("cottage_lantern",0.85,"lamp_off")
	await _shot("lantern off",27)
	await _operate_cottage("cottage_lantern",0.85,"lamp_on")
	await _shot("lantern on",29)
	_look(center+Vector3(3.5,3.0,-7.2),center+Vector3(5,1.2,-11.25))
	economy.energy.spend_return(30)
	bag.set_count("vegetable",1)
	await _operate_cottage("cottage_kitchen",1.1,"hot_soup")
	await _shot("kitchen",56,Vector3(0.8,0,0))
	cut.set_exterior(true)
	_look(center+Vector3(-3.7,2.55,-7.15),center+Vector3(-5,2.2,-2.6))
	_pose(Vector3(-4,0,-3.25))
	await _shot("drapery",32)
	await _operate_cottage("window_wall_5m",-0.8,"curtain_closed")
	await _shot("closed",38,Vector3(0.45,0,0))
	cut.set_exterior(false)
	_pose(Vector3(-10,0,3.8))
	await _watch(4)
	await _walk(Vector3.FORWARD,8,1,Vector3(-7,4.5,4.8),Vector3(0,1,0))
	_pose(Vector3(-6.3,HEIGHT,-8.25))
	_look(center+Vector3(-3.35,HEIGHT+4.6,-5.3),center+Vector3(-5,HEIGHT+0.84,-10))
	await _watch(4)
	await _shot("bedroom",60,Vector3(-0.9,0.2,0))
	_pose(Vector3(0,HEIGHT,-8))
	_look(center+Vector3(1.9,HEIGHT+3.7,-5.8),center+Vector3(0,HEIGHT+1,-10))
	await _watch(4)
	await _shot("study",44,Vector3(-0.9,0,0))
	_pose(Vector3(-5,HEIGHT,0))
	await _walk(Vector3.RIGHT,14.8,1,Vector3(2,3.1,7),Vector3(0.8,0.9,0))
	_pose(Vector3(10,HEIGHT,0))
	await _walk(Vector3.FORWARD,9,2,Vector3(7,4,4.5),Vector3(0,1.2,0))
	cut.set_exterior(true)
	_look(center+Vector3(7.7,HEIGHT*2+3.25,-7.1),center+Vector3(5,HEIGHT*2+0.8,-11.15))
	await _operate_cottage("cottage_solar",1.25,"solar_on")
	await _shot("solar",56,Vector3(-0.9,0,0))
	_look(center+Vector3(4.2,2.55,2.55),center+Vector3(6.15,1,-1.4))
	economy.farm.watering_can=0
	await _operate_cottage("cottage_purifier",1.1,"desalinated")
	await _shot("water",56,Vector3(0.8,0,0))
	_pose(Vector3(3.9,HEIGHT*2,-5.3))
	_look(center+Vector3(15,18,1),center+Vector3(6,11,-6))
	await _watch(3)
	await _shot("terrace",67,Vector3(-1,0,-1))
	for row in main.building.query():
		if row.kind=="stool" and row.py>HEIGHT*1.9 and row.px<center.x-Plan.Catalog.ORIGIN.x+5:
			var result: Dictionary=main.building_world.node_for(row.id).interact(main.interactor)
			_check(result.get("event")=="home_seated","tea overlooking the garden "+str(result))
			break
	main.world_clock.seconds=18.2*3600
	main.world_clock.changed.emit(main.world_clock.query())
	await _watch(25)
	_look(center+Vector3(3.3,13.2,-2.1),center+Vector3(5,11,-6))
	await _shot("sunset",55,Vector3(0.8,-0.2,-0.5))
	_look(center+Vector3(10,16,26),center+Vector3(0,3,-2))
	await _shot("night",86,Vector3(4,4,5))

const BUILDER := "npc_nan_zhi"
func _open_builder() -> bool:
	var world = main.npc_world_presenter
	var tunnel: Node3D = main.get_node("World/SeaStructures/tunnel_floor_01")
	world.sync_world({"day": int(main.world_clock.day), "hour": 8.0, "weather": "clear"}, true)
	var builder: Node3D = world.actor(BUILDER)
	var near := builder.global_position + tunnel.global_basis.x.normalized()
	root.get_node("GameState").enter_zone("tunnel_floor_01")
	main.actor_controller.restore_pose({"mode":0, "player":[near.x, near.y, near.z]})
	var focus:=builder.global_position+Vector3.UP*1.05+tunnel.global_basis.x.normalized()*0.5
	_look(focus-tunnel.global_basis.z.normalized()*2.5+tunnel.global_basis.x.normalized()*0.6+Vector3.UP*0.78,focus+Vector3.UP*0.18)
	await _watch(6)
	await _shot("woodworker",35)
	var spot := builder.get_node("NpcInteractable")
	var result: Dictionary = spot.interact(main.player)
	if not _check(result.get("event") == "npc_requested" and world.is_modal(), "talk through the formal tunnel builder interaction"):
		return false
	for step in 24:
		var line: Dictionary = main.npc_service.dialogue_state()
		if not line.active: break
		var action := "choice" if not line.typing and line.page.has("choices") else "advance"
		var payload := {"session_id": line.session_id}
		if action == "choice": payload.id = line.page.choices[0].id
		world.panel.session.command(action, payload)
	for choice: Button in main.hud.dialogue.choice_buttons:
		if choice.text == "造房子":
			choice.pressed.emit()
			return _check(main.npc_career_panel.is_open() and not world.is_modal(), "direct dialogue option opens the real quote")
	return _check(false, "造房子 dialogue option is visible")

func _entry() -> void:
	main.cam.make_current()
	main.cam.restore_follow(main.player)
	main.cam.set_distance(22)
	var book=editor.book
	economy.energy.refill()
	bag.set_count("wood",720)
	bag.set_count("coins",30)
	await _watch(12)
	await _tap(KEY_K)
	if not await _click(book.estate_tab): return
	if not await _click(book.estate_page.submit): return
	if not _check(root.get_camera_3d()==main.cam and editor.survey.visible,"keep follow camera"): return
	await _shot("green",32)
	var start: Vector3=main.cam.dir
	await _tap(KEY_Q)
	_check(not main.cam.dir.is_equal_approx(start),"orbit")
	for step in 36:
		var motion:=InputEventMouseMotion.new()
		motion.relative=Vector2(6,0)
		motion.button_mask=MOUSE_BUTTON_MASK_RIGHT
		root.push_input(motion,true)
		await process_frame
		await RenderingServer.frame_post_draw
		_capture()
	await _tap(KEY_R)
	await _tap(KEY_R)
	_check(editor.survey.accept.disabled,"blocked")
	await _shot("red",42)
	await _tap(KEY_R)
	await _tap(KEY_R)
	await _shot("green",38)
	if not await _click(editor.survey.accept): return
	await _shot("marked",64)
	_check(main.building.estate_status().stage==0 and main.building.work_left==0 and main.building_world.has_node("FoundationMarker"),"only fence before payment")
	await _tap(KEY_K)
	if not await _click(book.estate_tab): return
	await _shot("quote",28)
	if not await _click(book.estate_page.submit): return
	if not await _click(book.estate_page.confirm): return
	editor.close()
	var start_x: float=main.player.global_position.x
	for step in 90:
		main.actor_controller.set_move_intent(Vector3.RIGHT)
		main.actor_controller.tick(1.0/24)
		await process_frame
		await RenderingServer.frame_post_draw
		_capture()
	main.actor_controller.set_move_intent(Vector3.ZERO)
	_check(main.player.global_position.x<start_x+1.5 and main.building.work_left>0 and main.building_world.has_node("FoundationMarker"),"barrier during works")
	await _shot("first phase",75)
	_check(not main.building.awaiting_foundation() and main.building.estate_status().stage==1,"open after first")
	var origin: Vector3=main.player.global_position
	for step in 96:
		main.actor_controller.set_move_intent(Vector3.RIGHT)
		main.actor_controller.tick(1.0/24)
		await process_frame
		await RenderingServer.frame_post_draw
		_capture()
	main.actor_controller.set_move_intent(Vector3.ZERO)
	print("[walk-in] ",origin," -> ",main.player.global_position)
	_check(main.player.global_position.x>origin.x+5,"walk across")
	await _shot("inside",24)
	_look(center+Vector3(-6,27,40),center)
	await _shot("all decks",54)
	var corner: Vector3=main.player.global_position
	for direction in [Vector3.BACK,Vector3.FORWARD]:
		for step in (101 if direction==Vector3.BACK else 145):
			main.actor_controller.set_move_intent(direction)
			main.actor_controller.tick(1.0/24)
			await process_frame
			await RenderingServer.frame_post_draw
			_capture()
		var offset: Vector3=main.player.global_position-corner
		print("[deck] ",offset)
		_check(offset.dot(direction)>3 and absf(offset.y)<0.3,"side deck reachable")
	main.actor_controller.set_move_intent(Vector3.ZERO)
