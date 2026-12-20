extends SceneTree
const Save = preload("res://src/save/save_game.gd")
const Roof = preload("res://tests/home_roof_fixture.gd")
const SLOT = "user://roof_host.json"
var main
var checks := 0
var failures := 0

func _init() -> void: run.call_deferred()

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [home-projects] ",reason)

func visit(spot: Node3D, zone: String) -> void:
	var p := spot.global_position
	main.restore_world_state({"mode":0,"zone":zone,"landing":"main","boat":[],"player":[p.x,p.y,p.z]})
	await physics_frame
	await physics_frame

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name","")).begins_with("sea-verification/"):
		quit(2)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.world_clock.paused = true
	main.set_process(false)
	main.set_physics_process(false)
	for i in 4: await physics_frame
	var zone = main.get_node("World/SeaStructures/rooftop_ranch")
	var desk = zone.get_node("RepairPrompts/construction")
	var bag = root.get_node("Economy").inventory
	var service = main.ranch.service
	var project = main.home_projects
	var book = main.building_controller.book
	var pet = project.pet_view.get_node("Pet")
	main.journey.begin_new_journey()
	check(project.projects().is_empty() and not pet.visible,"locked")
	main.journey.unlock_for_npc("npc_nan_zhi")
	check(project.projects().is_empty(),"craft alone hides projects")
	main.journey.unlock_for_npc("npc_ji_chen")
	check(project.projects().size()==1 and project.projects()[0].id=="fishery","fishery only")
	main.journey.unlock_for_npc("npc_xiaoman")
	check(project.projects()[0].id=="repair","repair first")
	var old: Dictionary = Save.encode(main)
	var built := old.duplicate(true)
	built.ranch.completed = service.AREAS + ["construction"]
	built.progress.tasks.ranch = true
	check(Save.restore(main,built).ok and service.built() and not service.pet().built, "pre-bird save")
	main.building_controller.open()
	book.show_home()
	var projects: Array = project.projects().map(func(row): return row.id)
	check(book.home_active and projects == ["greenhouse","nest","fishery","grove"],"all four projects")
	var blueprint: Button = book.find_child("HomeAction3", true, false)
	check(blueprint != null and blueprint.is_visible_in_tree() and blueprint.get_meta("project") == "grove", "fourth entry opens the grove blueprint")
	check(not main.building_controller.guide.visible,"no demolition toolbar in cultivation")
	var escape := InputEventKey.new()
	escape.pressed = true
	escape.keycode = KEY_ESCAPE
	main.building_controller.handle_input(escape)
	check(not book.home_active and main.building_controller.guide.visible,"escape restores construction")
	book.show_home()
	bag.set_count("wood",4)
	check(not project.execute("nest").ok and bag.count("wood")==4,"no distant construction")
	main.building_controller.close()
	await visit(desk,"rooftop_ranch")
	desk.interact(main.player)
	check(book.home_active,"roof accesses same book")
	check(project.execute("greenhouse").ok and main.ranch.panel.visible and not main.building_controller.active,"open original workbench")
	await process_frame
	await process_frame
	check(main.hud._backdrop.visible and not main.hud.command_buttons.close.is_visible_in_tree(),"one shared backdrop and no duplicate close")
	check(main.ranch.panel.is_ancestor_of(root.gui_get_focus_owner()),"initial keyboard focus inside paper")
	var key := InputEventKey.new()
	key.keycode = KEY_RIGHT
	key.pressed = true
	root.push_input(key,true)
	check(main.ranch.panel.is_ancestor_of(root.gui_get_focus_owner()),"keyboard navigation stays on paper")
	key.keycode = KEY_ESCAPE
	root.push_input(key,true)
	await process_frame
	check(not main.ranch.panel.visible and not main.hud._backdrop.visible and not main.hud.menu.active,"escape restores world once")
	bag.set_count("wood",3)
	desk.interact(main.player)
	check(not project.execute("nest").ok and bag.count("wood")==3,"short wood")
	bag.set_count("wood",4)
	bag.set_count("fish",1)
	check(project.execute("nest").ok and bag.count("wood")==0 and project.pet_view.get_node("Nest").visible,"build a nest")
	check(not service.tend_bird("nest").ok,"no second charge")
	desk.interact(main.player)
	check(project.execute("feed").ok and bag.count("fish")==0 and not pet.visible,"feed")
	check(not service.tend_bird("feed").ok and service.query().water,"no repeat or water consumption")
	var waiting := Save.encode(main)
	check(Save.restore(main,waiting).ok and not pet.visible,"wait across save")
	main.world_clock.wake_to_morning()
	check(service.pet().present and pet.visible,"gull moves in")
	desk.interact(main.player)
	check(not project.execute("move_pet").ok,"no roof")
	main.building_controller.close()
	var plot := Roof.garden(main,bag)
	check(main.building.recipe_reason("water_barrel")!="" and main.building.recipe_reason("planter")=="","craft starts with planters")
	main.journey.tended()
	main.journey.gathered("plot",{"vegetable":2})
	check(main.building.recipe_reason("water_barrel")=="" and main.building.recipe_reason("wall_5m")!="","harvest opens tools")
	var bed: Dictionary = main.building.begin(plot)
	if not bed.ok:
		check(false,"new plot fails: "+bed.reason)
		quit(1)
		return
	check(main.building.recipe_reason("workshop_dock")!="","placement alone is not completion")
	main.building.tick(4.0)
	check(main.building.recipe_reason("workshop_dock")=="" and main.building.recipe_reason("wall_5m")!="","new bed opens dock before drawing")
	main.journey.came_ashore([{"id":"nutrient_mud","count":1}])
	check(main.tide_post.has_mail("plan_salt") and main.building.recipe_reason("wall_5m")=="" and main.building.recipe_reason("stool")!="","drawing opens frames")
	var frame := await Roof.build(main,bag,Callable(),true)
	if frame.is_empty():
		check(false,"build real workshop frame")
		quit(1)
		return
	var roof_id := await roof_from_book(bag)
	if roof_id.is_empty():
		check(false,"manual roof submission")
		quit(1)
		return
	check(main.building.recipe_reason("stool")=="" and main.tide_post.has_mail("chairs"),"completed roof opens furniture")
	check(roof_id!="" and main.building.row(roof_id).kind=="roof_flat_5x5","construct a real house")
	for i in 3: await physics_frame
	main.building_controller.open_keyboard()
	book.show_home()
	check(project.execute("move_pet").ok and service.pet().roof==roof_id,"move to player roof")
	var roof: Node3D = main.building_world.node_for(roof_id)
	check(pet.global_position.distance_to(roof.global_position)<4.0,"visual follows real roof")
	check(Save.write(SLOT,main).ok,"save companion on roof")
	var invalid := Save.encode(main)
	invalid.ranch.nest.roof = "missing"
	check(not Save.restore(main,invalid).ok and service.pet().roof == roof_id,"reject absent host")
	invalid.ranch.nest.roof = main.building.query()[0].id
	check(not Save.restore(main,invalid).ok,"reject non-roof")
	invalid.ranch.nest.fed_day = 9999
	check(not Save.restore(main,invalid).ok,"reject future feeding")
	check(main.building.remove(roof_id).ok and service.pet().roof=="" and pet.visible,"automatic return")
	check(pet.global_position.distance_to(project.pet_view.get_node("Nest").global_position)<5.0,"return visuals")
	var saved := Save.read(SLOT,main.save_registry)
	check(saved.ok and Save.restore(main,saved.snapshot).ok and service.pet().roof==roof_id,"restore roof and pet together")
	check(pet.global_position.distance_to(main.building_world.node_for(roof_id).global_position)<4.0,"rebind after restore")
	main.building_controller.open()
	book.show_home()
	check(project.execute("recall").ok and service.pet().roof=="","manual recall")
	check(Save.restore(main,old).ok and not pet.visible and not service.pet().built,"restore pre-repair slot")
	var landing: Node3D = main._zone_nodes.zone1.landing_point("salvage")
	var at: Vector3 = main.trade_board.global_position
	at.y = landing.stand_position().y
	at.z += 0.65
	main.actor_controller.restore_pose({"mode":0, "player":[at.x,at.y,at.z]})
	await physics_frame
	await physics_frame
	main.building_controller.open()
	book.show_home()
	check(project.execute("fishery").ok and main.hud._tab == "fishery_options","show same fishery costs")
	main.hud.close_card()
	bag.set_count("wood",100)
	bag.set_count("fish",50)
	check(main._upgrade_fishery().get("event") == "fishery_unlocked","upgrade fishery")
	main.world_clock.wake_to_morning()
	var harvest = main._fishery_harvest
	at = harvest.global_position
	at.y = landing.stand_position().y
	main.actor_controller.restore_pose({"mode":0, "player":[at.x,at.y,at.z]})
	await physics_frame
	await physics_frame
	main.building_controller.open()
	book.show_home()
	var amount: int = root.get_node("Economy").fishery.pending
	check(amount > 0 and project.execute("harvest").ok and bag.count("fish")==amount,"fishery uses existing harvest")
	print("[home-projects] %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func roof_from_book(bag: RefCounted) -> String:
	var editor = main.building_controller
	var book = editor.book
	var center := Roof.doorway(main)
	var height := Roof.Catalog.LAYER_HEIGHT
	var target := center + Vector3.UP*height
	var previous: int = main.building.query().size()
	var wood: int = bag.count("wood")
	await physics_frame
	editor.open_keyboard()
	book.category_buttons.structure.pressed.emit()
	check(book.cards.roof_flat_5x5.is_visible_in_tree(),"roof available on frame page")
	book.cards.roof_flat_5x5.pressed.emit()
	editor.keyboard_cursor = center
	editor.update_preview(Vector2.ZERO)
	var preview: Dictionary = editor.preview.duplicate()
	check(is_equal_approx(preview.py,height) and editor._hint_text=="","keyboard preview reaches wall tops from the floor")
	check(main._construction_in_reach(preview),"real adjoining deck can reach roof")
	var bad := preview.duplicate()
	bad.py += height
	check(not main._construction_in_reach(bad),"no second storey from the ground")
	bad = preview.duplicate()
	bad.kind = "table"
	check(not main._construction_in_reach(bad),"no upstairs objects from the ground")
	bad = preview.duplicate()
	bad.support = "@starter/DeckNE"
	check(not main._construction_in_reach(bad),"no false bearing")
	bad = preview.duplicate()
	bad.kind = "beam_5m"
	bad.py -= 0.2
	bad.pz -= 2.5
	bad.support = Roof.Assembly.bearing_ids(bad,main.building.query()).front()
	check(Roof.Assembly.reachable_from_below(bad,main.building.row(bad.support),0.0),"beam matches top by its upper edge")
	main.actor_controller.restore_pose({"mode":0,"player":[center.x-5.5,center.y,center.z]})
	check(not main._construction_in_reach(preview),"horizontal reach is unchanged")
	Roof.doorway(main)
	editor._ui_action("level")
	check(editor.manual_level and is_equal_approx(editor.build_level*height,height),"height button reaches finished wall tops")
	editor._ui_action("auto")
	var old: Camera3D = editor.camera
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.global_position = target+Vector3(-10,8,10)
	cam.look_at(target)
	editor.camera = cam
	editor.keyboard_mode = false
	var screen := cam.unproject_position(target)
	editor.update_preview(screen)
	check(is_equal_approx(editor.preview.py,height) and editor._hint_text=="","pointer targets the middle of the roof")
	check(main.building_world.position_for(editor.preview).distance_to(target)<0.01,"roof corners snap to the actual walls")
	await process_frame
	editor.submit_preview(screen)
	editor.camera = old
	cam.queue_free()
	editor.close()
	if main.building.query().size()!=previous+1: return ""
	var roof: Dictionary = main.building.query().back()
	check(roof.left>0 and bag.count("wood")==wood-10 and main.building.recipe_reason("table")!="","real payment and work before furnishing")
	main.building.tick(5.0)
	return str(roof.id)
