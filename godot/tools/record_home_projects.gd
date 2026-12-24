extends "res://tools/record_ranch_life.gd"
## Isolated 24 fps Main recording. Reuse the ranch camera, input and frame writer.
const Save := preload("res://src/save/save_game.gd")
const Roof := preload("res://tests/home_roof_fixture.gd")

func _run() -> void:
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name",""))
	if not user.ends_with("/visual-home-projects-video") or DisplayServer.get_name()=="headless" or not "--nosave" in OS.get_cmdline_user_args():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.world_clock.paused = true
	main.weather_service.paused = true
	main.weather_service.set_weather("clear")
	await _watch(25)
	if main._title_active:
		main.title_camera.finish(main.cam)
		main._resume_after_avatar_or_title()
	await _watch(8)
	if OS.get_environment("DIY_GARDEN")=="1":
		await _garden()
		_done()
		return
	zone = main.get_node("World/SeaStructures/rooftop_ranch")
	var desk = zone.get_node("RepairPrompts/construction")
	var bag = root.get_node("Economy").inventory
	var service = main.ranch.service
	var book = main.building_controller.book
	var view = main.home_projects.pet_view
	var snapshot := Save.encode(main)
	snapshot.ranch.completed = service.AREAS + ["construction"]
	_check(Save.restore(main,snapshot).ok,"restored existing rooftop")
	bag.set_count("wood",8)
	bag.set_count("fish",5)
	main.restore_world_state({"mode":0,"player":[desk.global_position.x,desk.global_position.y,desk.global_position.z],"zone":"rooftop_ranch","landing":"main","boat":[]})
	root.add_child(camera)
	_view(0,29)
	_daylight()
	await _watch(8)
	await _hold(34)
	main.building_controller.open_keyboard()
	await _hold(47)
	await _click(book.get_node("HomeTab"))
	await _hold(65)
	var action = book.find_child("HomeAction1",true,false)
	await _click(action)
	if not _check(service.pet().built,"nest installed"):
		_done()
		return
	var origin: Vector3 = view.get_node("Nest").global_position
	var basis: Basis = zone.global_basis
	_look(origin+basis*Vector3(2.5,2.4,3.8),origin+basis*Vector3(0,0.63,0))
	await _hold(46)
	await _spot("construction")
	_check(book.home_active,"desk opens home projects")
	await _hold(48)
	await _click(action)
	_check(service.pet().fed and bag.count("fish")==4,"leave fish")
	await _hold(30)
	main.world_clock.wake_to_morning()
	_daylight()
	_check(service.pet().present,"next day")
	_look(origin+basis*Vector3(1.85,1.85,2.45),origin+basis*Vector3(0,0.72,0))
	await _hold(66)
	_look(origin+basis*Vector3(1.85,2.45,3.85),origin+basis*Vector3(-0.4,1.15,0))
	await _hold(145)
	main.set_physics_process(false)
	var roof_id := await Roof.build(main,bag,_show_part)
	if not _check(roof_id!="","house built"):
		_done()
		return
	var roof = main.building_world.node_for(roof_id)
	_look(roof.to_global(Vector3(-9,6,9)),roof.to_global(Vector3(0,-1.25,0)))
	await _hold(62)
	main.building_controller.open_keyboard()
	await _watch(3)
	await _click(book.get_node("HomeTab"))
	await _hold(60)
	await _click(action)
	_check(service.pet().roof==roof_id,"transferred")
	_look(roof.to_global(Vector3(-5,4,6)),roof.to_global(Vector3(0,-0.3,0)))
	await _hold(66)
	_look(roof.to_global(Vector3(2.6,2.0,3.2)),roof.to_global(Vector3(-0.6,0.92,0)))
	await _hold(105)
	_look(roof.to_global(Vector3(-7,5,7)),roof.to_global(Vector3(0,-1.1,0)))
	await _hold(42)
	_check(main.building.remove(roof_id).ok and service.pet().roof=="","safe return")
	await _hold(32)
	_look(origin+basis*Vector3(2.0,2.45,3.85),origin+basis*Vector3(-0.4,1.15,0))
	await _hold(72)
	_done()

func _show_part(part: Node3D, kind: String) -> void:
	if kind == "platform_5x5":
		var center: Vector3 = part.global_position
		_look(center+Vector3(-9,11,9),center+Vector3(0,3.5,0))
	await _hold(20)

func _daylight() -> void:
	main.world_clock.seconds = 10.0*3600.0
	main.world_clock.changed.emit(main.world_clock.query())

func _look(at: Vector3, target: Vector3) -> void:
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 42
	camera.global_position = at
	camera.look_at(target)
	camera.make_current()

func _done() -> void:
	print("[home-projects-video] %d checks, %d failures frames=%d" % [checks,failures,frames])
	quit(0 if failures==0 else 1)

func _tap(key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event,true)
		await _watch(3)

## Only supply the story events, materials and the camera. Construction,
## completion, mail, recipe filtering and button input go through real Main.
func _garden() -> void:
	var bag = root.get_node("Economy").inventory
	var editor = main.building_controller
	var book = editor.book
	main.journey.begin_new_journey()
	main.journey.unlock_for_npc("npc_nan_zhi")
	var plot := Roof.garden(main,bag)
	var center := Roof.Catalog.ORIGIN + Vector3(plot.px,0,plot.pz)
	root.add_child(camera)
	_daylight()
	_look(center + Vector3(-5,7,8),center + Vector3(1.0,0.3,-0.7))
	await _watch(8)
	await _hold(26)
	await _tap(KEY_K)
	if not _check(book.is_visible_in_tree() and book._visible_cards.size()==3 and book.cards.planter.visible and not book.cards.wall_5m.visible,"fresh garden recipes"): return
	await _hold(64)
	main.journey.tended()
	main.journey.gathered("plot",{"vegetable":2})
	if not await _click(book.category_buttons.decoration): return
	if not _check(book.cards.water_barrel.visible and not book.cards.workshop_dock.visible and main.building.recipe_reason("workshop_dock")!="","first harvest opens tools"): return
	await _hold(65)
	if not await _click(book.category_buttons.all): return
	if not await _click(book.cards.planter): return
	if not _check(editor.recipe=="planter","chose real planter card"): return
	editor.keyboard_mode = true
	editor.manual_level = true
	editor.keyboard_cursor = center
	editor.update_preview(Vector2.ZERO)
	await _hold(28)
	var previous: int = main.building.query().size()
	var soil: int = bag.count("soil")
	await _tap(KEY_ENTER)
	if not _check(main.building.query().size()==previous+1 and bag.count("soil")==soil-2,"new bed built with real soil"): return
	editor.close()
	await _hold(125)
	await _watch(80)
	var bed: Dictionary = main.building.query().back()
	if not _check(bed.kind=="planter" and bed.left==0 and main.building.recipe_reason("workshop_dock")=="","bed finished"): return
	await _tap(KEY_K)
	if not _check(book.cards.workshop_dock.is_visible_in_tree() and not book.cards.wall_5m.visible,"look underwater for a plan"): return
	await _hold(76)
	await _tap(KEY_ESCAPE)
	main.journey.came_ashore([{"id":"nutrient_mud","count":1}])
	await _hold(38)
	await _tap(KEY_L)
	if not _check(main.receiver.visible and main.tide_post.has_mail("plan_salt"),"salt drawing arrives"): return
	main.receiver.select_message("plan_salt")
	await _hold(37)
	await _tap(KEY_ENTER)
	if not _check(main.tide_post.to_dict().read.has("plan_salt"),"letter opened"): return
	await _hold(115)
	await _tap(KEY_ESCAPE)
	await _tap(KEY_ESCAPE)
	await _tap(KEY_K)
	if not _check(book.cards.window_wall_5m.is_visible_in_tree() and main.building.recipe_reason("table")!="","plans unlock windows"): return
	await _hold(71)
	await _tap(KEY_ESCAPE)
	main.set_physics_process(false)
	var frame := await Roof.build(main,bag,_show_part,true)
	if not _check(frame!="","floor and walls finished"): return
	var room := Roof.doorway(main)
	_look(room+Vector3(-9,10,9),room+Vector3(0,3.5,0))
	await _watch(51)
	await _hold(34)
	await _tap(KEY_K)
	if not await _click(book.category_buttons.structure): return
	await _hold(42)
	if not await _click(book.cards.roof_flat_5x5): return
	editor.keyboard_mode = true
	editor.keyboard_cursor = room
	editor.update_preview(Vector2.ZERO)
	await _hold(46)
	if not _check(editor.recipe=="roof_flat_5x5" and editor._hint_text=="" and is_equal_approx(editor.preview.py,Roof.Catalog.LAYER_HEIGHT),"green preview from the doorway"): return
	var wood: int = bag.count("wood")
	await _tap(KEY_ENTER)
	if not _check(bag.count("wood")==wood-10 and not main.tide_post.has_mail("chairs"),"player paid for the roof"): return
	editor.close()
	await _hold(134)
	var roof: Dictionary = main.building.query().back()
	if not _check(roof.kind=="roof_flat_5x5" and roof.left==0 and main.tide_post.has_mail("chairs"),"real roof welcomes chairs"): return
	await _watch(46)
	await _hold(23)
	await _tap(KEY_K)
	if not await _click(book.category_buttons.decoration): return
	if not _check(book.cards.stool.is_visible_in_tree() and book.cards.table.is_visible_in_tree(),"table and chairs now visible"): return
	await _hold(87)
	await _tap(KEY_ESCAPE)
	await _hold(35)
