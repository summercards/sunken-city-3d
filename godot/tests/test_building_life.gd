extends SceneTree
## Main + real physical seat, furniture, projection and save. Run via run_verification.py.
const Catalog = preload("res://src/building/building_catalog.gd")
const Save = preload("res://src/save/save_game.gd")
var checks := 0
var failures := 0
var main: Node
var ids := {}

func _init() -> void: call_deferred("run")

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)
	return ok

func finish() -> void:
	print("[building-life] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func item(kind: String) -> Node3D:
	return main.building_world.node_for(ids[kind])

func use(kind: String, event: String) -> void:
	var result: Dictionary = item(kind).interact(main.interactor)
	check(result.get("event") == event, kind + " " + event + " " + str(result))

func run() -> void:
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name",""))
	if not user.begins_with("sea-verification/"):
		quit(2)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on = false
	main.set_process(false)
	main.set_physics_process(false)
	main.interactor.set_process(false)
	main.boat.set_process(false)
	var economy: Node = root.get_node("Economy")
	economy.set_process(false)
	await process_frame
	main._debug_teleport("zone5")
	main.actor_controller.restore_pose({"mode":0,"player":[22.725,1.49,19.5]})
	root.get_node("GameState").enter_zone("zone5")
	economy.inventory.set_count("wood",100)
	var support := ""
	for part in [["platform_5x5",0,0],["table",0,-0.55],["stool",0,0.55],["flower_pot",1.2,0.1],
			["lamp_post",-1.2,0.1],["oil_lamp",1.2,1.3]]:
		var result: Dictionary = main.building.begin({"kind":part[0],"px":0.725+part[1],
			"pz":-0.075+part[2],"py":0.0,"support":support,"turn":0})
		if not check(result.ok, str(part[0])+" build "+str(result)):
			finish()
			return
		ids[part[0]] = result.id
		if support == "": support = result.id
		else:
			check(not item(part[0]).can_interact(), "no ghost interaction")
			check(not main.building.set_ambience(result.id,1), "no ambience under construction")
		main.building.tick(10.0)
	var initial: Dictionary = main.building.to_dict()
	if not check(main._restore_building(initial), "load completed old layout without ambience"):
		finish()
		return
	var world = main.building_world
	var feet := item("stool").global_position + Vector3(0,0,0.78)
	main.actor_controller.restore_pose({"mode":0,"player":[feet.x,feet.y,feet.z]})
	for i in 4: await physics_frame
	var inventory: Dictionary = economy.inventory.all()
	var energy: float = economy.energy.current
	for kind in ["table","stool","flower_pot","oil_lamp","lamp_post"]:
		check(item(kind).is_in_group("interactable") and item(kind).has_node("InteractionTrigger"),"real interaction "+kind)
	var rev: int = world.revision
	use("table","tea")
	check(item("table").has_node("TableSetting/tea_kettle") and item("table").has_node("TableSetting/mug/Steam"),"real kettle and visible steam")
	use("table","reading")
	check(item("table").has_node("TableSetting/book") and item("table").has_node("TableSetting/compass"),"book and compass")
	use("table","table_cleared")
	check(not item("table").has_node("TableSetting"),"clear table")
	use("table","tea")
	use("flower_pot","flowers")
	use("oil_lamp","lamp_auto")
	use("lamp_post","lamp_auto")
	use("oil_lamp","lamp_off")
	use("lamp_post","lamp_off")
	check(not item("lamp_post").get_node("WarmLamp").visible and not item("oil_lamp").get_node("WarmLamp").visible, "both actual lights off")
	use("oil_lamp","lamp_on")
	check(item("oil_lamp").get_node("WarmLamp").visible, "lamp relit")
	check(world.revision==rev,"no navigation rebuild for cosmetic interaction")
	check(not main.building.set_ambience(ids.stool,1) and not main.building.set_ambience(ids.table,3),"reject unsupported styles")
	use("stool","home_seated")
	check(main._on_home_stool() and main._near_action().get("home",false),"stand action independent of coffeehouse unlock")
	check(main.player.global_basis.z.dot(Vector3.FORWARD)>0.99,"seated facing nearby table")
	check(item("table").interact(main.interactor).has("blocked"),"cannot rearrange from seat")
	main._activate_near_action()
	check(not main.actor_controller.is_bar_seated() and main.player.global_position.distance_to(feet)<0.12,"stand at original safe position")
	main.interactor.active = true
	main.interactor.update(0.1,false)
	check(main.actor_controller.interact_here(item("stool")), "menu action reaches the actual stool trigger")
	main.interactor.update(0.1,true)
	main.interactor.update(0.1,true)
	check(main._on_home_stool(), "single menu command sits down")
	main.interactor.update(0.1,false)
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_E
		event.physical_keycode = KEY_E
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	check(not main.actor_controller.is_bar_seated(), "E stands up without opening a new interaction")
	check(economy.energy.current==energy and economy.inventory.all()==inventory,"no free resources or stamina")
	var moved: Dictionary = main.building.move(ids.table, {"px":0.825})
	check(moved.ok and main.building.row(ids.table).get("ambience")==1, "moving preserves tea")
	var file := "user://building-life.json"
	var written: Dictionary = Save.write(file,main)
	if check(written.ok,"save furniture to disk "+str(written)):
		var disk: Dictionary = Save.read(file)
		check(disk.ok and Save.restore(main,disk.snapshot).ok,"restore furniture from disk")
		check(item("table").has_node("TableSetting/tea_kettle") and item("flower_pot").style_index==1 and not item("lamp_post").get_node("WarmLamp").visible,"table, flowers, lamp survive reload")
	check(main._restore_building(initial),"switch back to unstyled layout")
	check(not item("table").has_node("TableSetting") and item("flower_pot").style_index==0 and item("lamp_post").get_node("WarmLamp").visible,"no style transfer across layouts")
	var other_slot := initial.duplicate(true)
	for row in other_slot.instances:
		if row.id == ids.flower_pot: row.kind = "stool"
	check(main.building.from_dict(other_slot) and item("flower_pot").content_id == "stool", "same id and new kind rebuilds the projection")
	main.queue_free()
	await process_frame
	finish()
