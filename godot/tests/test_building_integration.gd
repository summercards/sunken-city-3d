extends SceneTree
const Catalog=preload("res://src/building/building_catalog.gd")
var checks:=0
var failures:=0
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok: failures+=1;printerr("FAIL ",label)
func _init() -> void: call_deferred("run")
func run() -> void:
	var main=load("res://scenes/main.tscn").instantiate();root.add_child(main)
	main._autosave_on=false;main.set_process(false);main.set_physics_process(false)
	var econ=root.get_node("Economy");econ.set_process(false)
	await process_frame
	check(main.props.crates.size()>6 and main.props.crates.size()<=54,"driftwood streams across the open sea within the active node budget")
	for c in main.props.crates:
		check(c.kind=="planks" and main.navigation.is_open_water(c.base.x,c.base.z),"timber pickup uses legal water")
	var crate: Dictionary=main.props.crates[0]
	var before: int=econ.count("wood")
	var amount: int=crate.wood_amount
	check(not main.props.collect_crate(crate).is_empty() and econ.count("wood")==before+amount,"pickup enters inventory with the bundle's actual yield")
	check(main.props.collect_crate(crate).is_empty(),"pickup cannot repeat")
	var sailing_crate: Dictionary=main.props.crates[0]
	var sailing_wood: int=econ.count("wood")
	main._title_active=false
	main.props.set_process(false);main.boat.set_process(false)
	# 远处浮木不会自动导航，只有玩家把船划近并停稳才可以打捞。
	var focus: Vector3=sailing_crate.root.global_position
	main.actor_controller.restore_pose({"mode":1})
	main.boat.place_at(focus+Vector3.RIGHT*20,0.0)
	main._handle_prop_click({"type":"crate","item":sailing_crate})
	check(not main.boat.starts_sailing() and main._pick_phase==main.PICK_PHASE_IDLE and econ.count("wood")==sailing_wood,"remote click cannot navigate or collect")
	main.boat.place_at(focus,0.0)
	main._handle_prop_click({"type":"crate","item":sailing_crate})
	check(main._pick_phase==main.PICK_PHASE_GATHERING and econ.count("wood")==sailing_wood,"nearby click starts gathering without instant reward")
	for i in 120: main._update_pickup_progress(1.0/60)
	check(econ.count("wood")==sailing_wood+int(sailing_crate.wood_amount),"gathering completion picks up the bundle's actual yield")
	var bag: Dictionary=econ.inventory.to_dict()
	econ.inventory.from_dict({"capacity":1,"counts":{"parts":30}})
	var population: int=main.props.crates.size()
	check(main.props.collect_crate(main.props.crates[0]).is_empty() and main.props.crates.size()==population,"full bag retains driftwood")
	check(main.hud.material_shop.buy_soil().has("blocked"),"full bag soil denied")
	econ.inventory.from_dict(bag);econ.inventory.set_count("coins",80)
	check(main.hud.material_shop.buy_soil().get("ok",false) and econ.count("coins")==76 and econ.count("soil")==1,"soil sale")
	econ.inventory.set_count("wood",40);econ.inventory.set_count("soil",8)
	check(main.hud.corner.buttons.has("craft"),"construction shortcut is registered")
	var starter: Array=main.building.query().duplicate(true)
	check(starter.size()==6,"six starter planters precede construction")
	main.building_controller.open()
	check(main.building_controller.book.visible,"construction book opens")
	main.building_controller.select_recipe("platform_5x5")
	check(not main.building_controller.book.visible,"boat can select an ocean foundation")
	main.building_controller.manual_level=true;main.building_controller.build_level=0.0
	main.cam.suspend_follow();main.cam.global_position=Catalog.ORIGIN+Vector3(365,25,366)
	main.cam.look_at(Catalog.ORIGIN+Vector3(350,0,350))
	main.building_controller.update_preview(main.cam.unproject_position(Catalog.ORIGIN+Vector3(350,0,350)))
	var sea_preview: Dictionary=main.building_controller.preview.duplicate(true)
	check(sea_preview.get("origin","")=="boat" and main.building.can_place(sea_preview)=="","new 5m ocean preview carries boat eligibility, not merely a snapped position")
	var shore_preview:=sea_preview.duplicate();shore_preview.origin="shore"
	check(main.building.can_place(shore_preview)!="","same remote 5m platform remains forbidden from shore")
	check(econ.count("wood")==40 and main.building.query()==starter,"ocean platform preview and cancellation do not charge or reserve")
	main.building_controller.close()
	main._debug_teleport("zone5")
	var landing=main._zone_nodes.zone5.landing_point("main")
	var park: Marker3D=landing.get_node("BoatPark")
	main.boat.place_at(park.global_position,park.global_rotation.y)
	var start:=Catalog.ORIGIN+Vector3(7.2,0.01,4.925)
	main.actor_controller.restore_pose({"mode":0,"player":[start.x,start.y,start.z]})
	main.interactor.set_interaction_context("shore")
	var candidate:=Catalog.snap_foundation("platform_5x5",Vector2(10.725,4.925),0,main.building.layout())
	var reason: String=main.building.can_place(candidate)
	check(reason=="","east extension offered "+reason)
	if reason!="": quit(1);return
	main.building_controller.open();main.building_controller.select_recipe("platform_5x5")
	main.building_controller.update_preview(main.cam.unproject_position(main.building_world.position_for(candidate)))
	check(not main.building_controller.book.visible and main.building_controller.focus_ghost!=null and main.building_controller.focus_ghost.visible,"selected five-metre platform has world ghost")
	var made: Dictionary=main.building.begin(candidate)
	check(made.ok and econ.count("wood")==20,"start paid work")
	main.building_controller.tick(1)
	check(main.building_controller.progress.size()==1,"world progress bar")
	var save=preload("res://src/save/save_game.gd")
	var pending: Dictionary=save.encode(main)
	check(save.restore(main,pending).ok,"restore unfinished work")
	main.building_controller.tick(5)
	var deck: Dictionary=main.building.row(made.id)
	var center: Vector3=main.building_world.position_for(deck)
	var area=main.building_world.area
	check(area.contains_world(center.x,center.z),"completed deck walkable")
	check(not area.path_between(landing.stand_position(),center).is_empty(),"cross seam route")
	check(not main.navigation.is_open_water(center.x,center.z),"boat blocks new deck")
	var request: Dictionary={"kind":"planter","support":deck.id,"px":center.x-Catalog.ORIGIN.x,"pz":center.z-Catalog.ORIGIN.z,"turn":0}
	var planted: Dictionary=main.building.begin(request)
	check(planted.ok,"build planter")
	main.building_controller.tick(4)
	var plot=main.farm_field.find("dynamic/"+planted.id)
	check(plot!=null and plot.use_action_menu,"registered interactive plot")
	check(area.contains_world(center.x,center.z),"planter soil remains walkable")
	# Physics projections made by construction/restoration become active on a
	# physics step. Manual controller ticks must use the same boundary as play.
	await physics_frame; await physics_frame
	var stand: Vector3=landing.stand_position()
	main.actor_controller.restore_pose({"mode":0,"player":[stand.x,stand.y,stand.z]})
	check(main._land_reach_reason(plot)!="","no remote planting from the dock")
	main.actor_controller.restore_pose({"mode":0,"player":[center.x,center.y,center.z]})
	await physics_frame
	check(main._land_reach_reason(plot)=="" and main.interactor.candidates().has(plot),"new plot is operable on its deck")
	econ.inventory.set_count("lettuce_seed",3)
	check(plot.perform("plant","lettuce").get("event")=="planted","dynamic plot plants")
	check(plot.perform("water").get("event")=="watered","dynamic plot waters")
	var saved: Dictionary=save.encode(main)
	var write_result: Dictionary=save.write("user://building.json",main)
	check(write_result.ok,"write built world: "+str(write_result.reason)+" pose="+str(main.capture_world_state()))
	main.building.from_dict(preload("res://src/building/building_service.gd").empty_snapshot())
	var restored: Dictionary=save.restore(main,saved)
	check(restored.ok,"candidate world validates after layout cleared: "+str(restored.reason))
	check(econ.farm.state("dynamic/"+planted.id).crop=="lettuce","crop restored after registration")
	var bad: Dictionary=saved.duplicate(true)
	for row: Dictionary in bad.building.instances:
		if row.id==planted.id: row.support="gone"
	var unchanged: Array=main.building.query().duplicate(true)
	check(not save.restore(main,bad).ok and main.building.query()==unchanged,"bad layout leaves live state")
	for day in 3:
		econ.farm.water("dynamic/"+planted.id);main.world_clock.rest_to_morning()
	check(econ.farm.phase("dynamic/"+planted.id)=="ready","three-day maturity")
	check(econ.farm.harvest("dynamic/"+planted.id).get("event")=="harvested","dynamic plot harvest")
	var legacy: Dictionary=saved.duplicate(true);legacy.version=3;legacy.erase("building")
	legacy.economy.farm.plots.erase("dynamic/"+planted.id)
	check(save.decode(JSON.stringify(legacy)).ok,"v3 migration")
	main.queue_free();await process_frame
	print("[building-integration] %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
