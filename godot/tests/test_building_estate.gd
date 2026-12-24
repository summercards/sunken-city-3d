extends "res://tests/test_building_life.gd"
const Surface = preload("res://src/building/assembly_surfaces.gd")
const Plan = preload("res://src/building/estate_plan.gd")

func finish() -> void:
	print("[building-estate] %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name","")).ends_with("/building-estate"):
		quit(2)
		return
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on=false
	main.set_process(false)
	main.set_physics_process(false)
	main.interactor.set_process(false)
	main.boat.set_process(false)
	var economy: Node=root.get_node("Economy")
	economy.set_process(false)
	await process_frame
	main._debug_teleport("zone5")
	main.actor_controller.restore_pose({"mode":0,"player":[22.725,1.49,19.5]})
	root.get_node("GameState").enter_zone("zone5")
	verify_headings()
	verify_borrowing(main)
	var service=main.building
	var bag=economy.inventory
	var original: Dictionary=service.to_dict()
	bag.set_count("wood",300)
	check(not service.commission_estate(0).ok and service.to_dict()==original,"selection required")
	check(service.measure(0).mark.is_empty(),"tool required")
	var access: Callable=service._recipe_access
	var journey=main.journey
	journey.begin_new_journey()
	journey.unlock_for_npc("npc_nan_zhi")
	journey.gathered("plot",{"vegetable":1})
	journey.built_piece("planter")
	service.set_recipe_access(journey.recipe_access_reason)
	check(not service.take_surveyor().ok and service.recipe_reason("platform_5x5")=="","drawing required only for commission")
	journey.found_in_attic()
	check(service.take_surveyor().ok,"recover drawing")
	journey.grant_all()
	service.set_recipe_access(access)
	var near: Dictionary=service._fixed["@starter/DeckNE"]
	var feet:=Catalog.ORIGIN+Vector3(near.px,0.01,near.pz)
	main.actor_controller.restore_pose({"mode":0,"player":[feet.x,feet.y,feet.z]})
	var blocked: Dictionary=service.measure(2)
	check(blocked.reason!="" and not service.stake(blocked.mark).ok,"red blocked survey")
	var report: Dictionary=service.measure(0)
	print("[survey] ",report)
	if not check(report.reason=="" and service.stake(report.mark).ok,"stake free edge"):
		finish()
		return
	var marked: Dictionary=service.to_dict()
	service.tick(30)
	check(service.to_dict()==marked and service.work_left==0 and service.estate_status().stage==0,"staking starts no work")
	check(main.building_world.get_node("FoundationMarker").get_child_count()>30,"timber fence present")
	check(main._restore_building(marked) and service.site_reserved() and main.building_world.has_node("FoundationMarker"),"restore marked foundation")
	check(not service.stake(report.mark).ok,"no restake")
	check("预留" in service.geometry_reason(Plan.new(service._fixed["@starter/DeckSE"],1).rows.front()),"future tiles reserved")
	bag.set_count("wood",720)
	bag.set_count("coins",0)
	check(not service.commission_estate(0).ok and bag.count("wood")==720 and service.to_dict()==marked,"currency shortage atomic")
	check(service.can_remove(near.id)!="","locked anchor")
	await physics_frame
	var ray:=PhysicsRayQueryParameters3D.create(feet+Vector3.UP,feet+Vector3.UP+Vector3.RIGHT*6,8192)
	check(not main.player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"physical barrier")
	for index in service.estate_status().stages.size():
		var info: Dictionary=service.estate_status()
		bag.set_count("coins",int(info.cost.coins))
		bag.set_count("wood",int(info.cost.get("wood",0)))
		bag.set_count("soil",int(info.cost.get("soil",0)))
		var start := Time.get_ticks_msec()
		var tx: Dictionary=service.commission_estate(index)
		print("phase ",index," ",info.cost," ",tx.reason," ms=",Time.get_ticks_msec()-start)
		if not check(tx.ok, "phase %d "%index+tx.reason):
			finish()
			return
		check(bag.count("coins")==0 and bag.count("wood")==0 and bag.count("soil")==0,"paid")
		check(not service.commission_estate(index).ok,"reject replay")
		check(service.site_reserved() and not service.commission_estate(index+1).ok,"wait for work")
		if index==0:
			check(tx.ids.size()==36 and info.cost.wood==720,"all 35 tiles plus bridge")
			service.tick(2)
			check(main._restore_building(service.to_dict()) and service.work_left>0,"resume paid construction")
			service.tick(3.9)
			await physics_frame
			check(service.awaiting_foundation() and main.building_world.has_node("FoundationMarker"),"keep fence until timer ends")
			check(not main.player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"blocked until first completion")
		service.tick(7)
		await process_frame
		if index<7:
			check(not service.awaiting_foundation() and not main.building_world.has_node("FoundationMarker"),"walkable after first phase")
			check(service.site_reserved(),"still reserved")
		if index==0:
			check(main._restore_building(service.to_dict()) and not service.awaiting_foundation(),"walkable after reload")
			await physics_frame
			check(main.player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"approach clear")
			check("预留" in service.geometry_reason(Plan.new(service._fixed["@starter/DeckSE"],1).rows.front()),"protect next stage")
		if index==2:
			check(main._restore_building(service.to_dict()) and service.estate_status().stage==3,"resume after garden")
	check(service.estate_status().done and not main.building_world.has_node("FoundationMarker"),"finished")
	var pieces: Array=service.layout()
	var center: Vector2=Plan.new(service._fixed["@starter/DeckSE"],0).origin
	var parts:=Surface.records(pieces)
	var groups:=Surface.groups(parts)
	var start:=Surface.point_groups(parts,groups,Vector3(0.725,0,4.925))
	for target in [Vector3(-5,0,-5),Vector3(0,0,-5),Vector3(5,0,-5),Vector3(-5,1,-5),Vector3(0,1,-5),Vector3(5,1,-5),Vector3(5,1,0),Vector3(5,2,-9),Vector3(10,2,-10)]:
		var at:=Vector3(center.x+target.x,target.y*Catalog.LAYER_HEIGHT,center.y+target.z)
		check(Surface.point_groups(parts,groups,at).any(func(id):return start.has(id)),"reachable "+str(target))
	var beds: Array=[]
	for row in pieces:
		if row.kind=="planter" and row.has("estate"):
			beds.append("dynamic/"+row.id)
			check(not main.building_world.node_for(row.id).get_meta("approach_points").is_empty(),"approach "+row.id)
	check(beds.size()==48,"garden size")
	var farm=economy.farm
	bag.set_count(farm.crops.lettuce.seed,48)
	for bed in beds:
		economy.energy.refill()
		var planted: Dictionary=farm.plant(bed,"lettuce")
		if not check(planted.get("event")=="planted","sow "+bed+str(planted)): break
	await create_timer(5.0).timeout
	await verify_house(economy)
	var final: Dictionary=Save.encode(main)
	check(Save.restore(main,final).ok,"save restore")
	check(service.row(ids.window_wall_5m).get("paint",0)==2 and service.row(ids.window_wall_5m).get("ambience",0)==1,"paint and curtains restored")
	check(service.row(ids.cottage_solar).get("ambience",0)==1,"panel state restored")
	check(service.estate_status().done and farm.state(beds.front()).crop=="lettuce","restored crop + phase")
	var day: int=main.world_clock.day
	var slept: Dictionary=await approach("cottage_bed",Vector3(1.0,0,0))
	if check(slept.get("event")=="bed_rest" and main.sleep_cycle.busy,"bed starts sleep"):
		await main.sleep_cycle.woke
		check(main.world_clock.day==day+1 and main.player.global_position.distance_to(item("cottage_bed").global_position)<1.5 and main.actor_controller.state_id()!="sleeping","wake beside own bed")
	check(main._restore_building(original) and service.estate_status().stage==0,"old estate-free slot")
	finish()

func approach(kind: String, offset: Vector3) -> Dictionary:
	var node: Node3D=item(kind)
	var feet:=node.global_position+offset
	main.actor_controller.restore_pose({"mode":0,"player":[feet.x,feet.y+0.01,feet.z]})
	await physics_frame
	await physics_frame
	var answer: Dictionary=node.interact(main.interactor)
	print("[use] ",kind," ",answer)
	return answer

func verify_house(economy: Node) -> void:
	var service=main.building
	var world=main.building_world
	var bed_count:=0
	var roofs:=0
	for row in service.query():
		if not ids.has(row.kind): ids[row.kind]=row.id
		if row.kind=="cottage_bed": bed_count+=1
		if str(row.get("estate","")).begins_with("thatch_"):
			roofs+=1
			check(world.node_for(row.id).has_node("Model/CottageTrim"),"thatch module")
		if row.get("estate","")=="grove":
			var wind=world.node_for(row.id).get_node("Model/WindGarden")
			check(wind._materials.size()>0 and wind.is_processing(),"plant workshop wind")
	check(bed_count==1 and roofs==4,"one bed, four roof sections")
	for kind in ["cottage_bed","cottage_sofa","cottage_kitchen","cottage_lantern","cottage_solar","cottage_purifier","cottage_paint"]:
		check(item(kind).has_node("SurfaceCollision") and item(kind).interaction_trigger()!=null,"body and trigger "+kind)
	var result: Dictionary=await approach("cottage_sofa",Vector3(0,0,0.89))
	check(result.get("event")=="home_seated" and main.actor_controller.is_bar_seated(),"sit on sofa")
	if main.actor_controller.is_bar_seated(): check(main.actor_controller.stand_from_bar(),"stand")
	economy.energy.refill()
	economy.energy.spend_return(30)
	var old: float=economy.energy.current
	economy.inventory.set_count("vegetable",1)
	result=await approach("cottage_kitchen",Vector3(0,0,1.1))
	check(result.get("event")=="hot_soup" and economy.inventory.count("vegetable")==0 and economy.energy.current==old+20,"soup cost and stamina")
	result=await approach("cottage_lantern",Vector3(0,0,0.85))
	check(result.get("event")=="lamp_off" and not item("cottage_lantern").get_node("WarmLamp").visible,"lamp off")
	main.world_clock.seconds=10*3600
	economy.farm.watering_can=0
	result=await approach("cottage_purifier",Vector3(0,0,1.1))
	check(result.has("blocked") and economy.farm.watering_can==0,"no power")
	result=await approach("cottage_solar",Vector3(0,0,1.25))
	check(result.get("event")=="solar_on","switch on")
	result=await approach("cottage_purifier",Vector3(0,0,1.1))
	check(result.get("event")=="desalinated" and economy.farm.watering_can>0,"purified")
	main.world_clock.seconds=21*3600
	result=await approach("cottage_purifier",Vector3(0,0,1.1))
	check(result.has("blocked"),"no power at night")
	main.world_clock.seconds=10*3600
	result=await approach("window_wall_5m",Vector3(0,0,-0.8))
	check(result.get("event")=="curtain_closed","draw curtains")
	var window: Node3D=item("window_wall_5m")
	var pane: MeshInstance3D=window.get_node("Model/part_65")
	check(pane.get_active_material(0).transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"transparent sea view")
	var curtains:=window.get_node("Model/CottageTrim/Drapery")
	check(curtains.find_child("DrapesClosed*",true,false).visible and not curtains.find_child("DrapesTied*",true,false).visible,"visible closed fabric")
	result=await approach("cottage_paint",Vector3(0,0,0.8))
	await process_frame
	var editor=main.building_controller
	if check(result.get("event")=="paint_open" and editor.paint_panel!=null and editor.paint_panel.visible,"paint panel"):
		editor.paint_panel.choose(2)
		check(editor.brush(ids.window_wall_5m),"paint selected wall")
		check(not editor.brush(ids.cottage_sofa),"structural only")
		check(not service.paint_piece(ids.cottage_bed,ids.window_wall_5m,1),"requires paint bucket")
		editor.close()
	economy.energy.refill()
	var source: Dictionary=service.row(ids.cottage_lantern)
	var other: Dictionary=service.row(ids.cottage_sofa)
	var blocked: Dictionary=service.move(source.id,{"px":other.px,"pz":other.pz})
	check(not blocked.ok and service.row(source.id).px==source.px,"cannot sink lantern into sofa")
	var moved: Dictionary=service.move(source.id,{"pz":source.pz+0.9,"turn":1})
	check(moved.ok and service.row(source.id).turn==1 and service.row(source.id).ambience==1 and not item("cottage_lantern").get_node("WarmLamp").visible,"move and rotate lantern while off "+str(moved))
	var bad: Dictionary=service.to_dict()
	bad.instances.back().paint=999
	check(not service.from_dict(bad),"reject invalid paint")

func verify_headings() -> void:
	# A single clear edge isolates quarter-turn assembly from world obstacles.
	for turn in 4:
		var isolated=preload("res://src/building/building_service.gd").new()
		var edge: Dictionary=Catalog.starter_rows().filter(func(r):return r.id=="@starter/DeckSE")[0]
		var feet:=Catalog.ORIGIN+Vector3(edge.px,0,edge.pz)
		isolated.configure({"eligibility":func():return "",
			"actor":func():return {"position":feet,"mode":0},
			"space_reason":func(_part):return "",
			"pay":func(_cost):return true},[edge])
		isolated.take_surveyor()
		var quote: Dictionary=isolated.measure(turn)
		if not check(isolated.stake(quote.mark).ok,"stake orientation "+str(turn)): continue
		for phase in 8:
			var result: Dictionary=isolated.commission_estate(phase)
			if not check(result.ok,"orientation %d phase %d "%[turn,phase]+result.reason): break
			isolated.tick(7)
		check(isolated.estate_status().done,"open "+str(turn))


func verify_borrowing(main_node: Node) -> void:
	var source := FileAccess.get_file_as_string("res://src/building/ui/estate_page.gd") + FileAccess.get_file_as_string("res://src/building/ui/building_book.gd")
	check(not source.contains("贷款") and not source.contains("借贷"), "borrowing uses story words, not loan copy")
	var book = main_node.building_controller.book
	check(book.estate_page.borrow.name == "EstateBorrow" and book.estate_page.repay.name == "EstateRepay", "estate page exposes borrow and repay controls")
	var service=preload("res://src/building/building_service.gd").new()
	var edge: Dictionary=Catalog.starter_rows().filter(func(r):return r.id=="@starter/DeckSE")[0]
	var feet:=Catalog.ORIGIN+Vector3(edge.px,0,edge.pz)
	var wallet := {"wood":0,"soil":0,"coins":0}
	var pay := func(cost: Dictionary) -> bool:
		for key in cost:
			if int(wallet.get(key,0)) < int(cost[key]): return false
		for key in cost:
			wallet[key] = int(wallet.get(key,0)) - int(cost[key])
		return true
	service.configure({"eligibility":func():return "",
		"actor":func():return {"position":feet,"mode":0},
		"space_reason":func(_part):return "",
		"pay":pay,"refund":func(_cost):return true},[edge])
	service.take_surveyor()
	var quote: Dictionary=service.measure(0)
	check(service.stake(quote.mark).ok,"borrow survey")
	var marked: Dictionary = service.to_dict()
	check(not service.commission_estate(0).ok and service.to_dict() == marked,"cannot pay without supplies")
	var first_cost: Dictionary = service.estate_status().cost.duplicate(true)
	var borrowed: Dictionary = service.commission_estate(0, true)
	check(borrowed.ok and borrowed.get("borrowed",false),"borrow first stage "+str(borrowed))
	check(wallet.wood == 0 and wallet.soil == 0 and wallet.coins == 0,"borrowing does not take supplies")
	check(service.estate_status().owed == first_cost,"full stage cost recorded as borrowed")
	check(not service.repay_estate().ok and not service.estate_status().owed.is_empty(),"cannot repay before delivery")
	check(not service.commission_estate(1,true).ok,"cannot borrow next during work")
	service.tick(7)
	wallet["wood"] = 100000
	wallet["soil"] = 1000
	wallet["coins"] = 1000
	var before: Dictionary = service.to_dict()
	check(not service.commission_estate(1).ok and not service.commission_estate(1,true).ok,"must repay before next stage")
	check(service.to_dict() == before and service.estate_status().stage == 1,"unpaid debt blocks stage without spending")
	var snapshot: Dictionary = service.to_dict()
	snapshot.starter_planters = true
	snapshot.starter_planters_packed = true
	check(snapshot.has("estate_borrowed") and snapshot.estate_borrowed.wood == first_cost.wood,"debt stored in snapshot")
	wallet["wood"] = int(first_cost.wood) - 1
	check(not service.repay_estate().ok and not service.estate_status().owed.is_empty(),"short repayment leaves debt")
	var restored = preload("res://src/building/building_service.gd").new()
	var restored_wallet := {"wood":100000,"soil":1000,"coins":1000}
	restored.configure({"eligibility":func():return "","actor":func():return {"position":feet,"mode":0},
		"space_reason":func(_part):return "","pay":func(cost:Dictionary)->bool:
			for key in cost:
				if int(restored_wallet.get(key,0))<int(cost[key]): return false
			return true},[edge])
	check(restored.from_dict(snapshot) and restored.estate_status().owed == first_cost,"debt survives restore")
	check(not service.to_dict().estate_borrowed.is_empty(),"debt survives validation")
	wallet["wood"] = int(first_cost.wood)
	wallet["soil"] = int(first_cost.get("soil",0))
	wallet["coins"] = int(first_cost.coins)
	var repaid: Dictionary = service.repay_estate()
	check(repaid.ok and service.estate_status().owed.is_empty(),"repay clears debt "+str(repaid))
	check(wallet.wood == 0 and wallet.coins == 0 and wallet.soil == 0,"repayment deducts exactly once")
	check(not service.repay_estate().ok,"cannot repay twice")
	var second: Dictionary = service.commission_estate(1, true)
	check(second.ok and wallet.wood == 0,"borrow next after clearing previous")
	service.tick(7)
	wallet["wood"] = 100000; wallet["soil"] = 1000; wallet["coins"] = 1000
	check(service.repay_estate().ok,"repay second")
	for i in range(2, 7):
		wallet["wood"] = 100000; wallet["soil"] = 1000; wallet["coins"] = 1000
		check(service.commission_estate(i).ok,"paid stage %d"%i)
		service.tick(7)
	var last_cost: Dictionary = service.estate_status().cost.duplicate(true)
	check(service.commission_estate(7, true).ok,"borrow closing stage")
	service.tick(7)
	check(service.estate_status().done and service.estate_status().owed == last_cost,"completed house may still owe borrowed supplies")
	wallet["wood"] = int(last_cost.wood); wallet["soil"] = int(last_cost.get("soil",0)); wallet["coins"] = int(last_cost.coins)
	check(service.repay_estate().ok and service.estate_status().owed.is_empty(),"clear final borrowed supplies")
	var bad: Dictionary = snapshot.duplicate(true)
	bad.estate_borrowed = {"wood": -5}
	check(preload("res://src/building/building_service.gd").validate_snapshot(bad,[edge]) != "","reject invalid borrowed record")
