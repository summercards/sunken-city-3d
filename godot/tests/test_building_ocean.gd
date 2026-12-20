extends SceneTree
const Catalog=preload("res://src/building/building_catalog.gd")
const Save=preload("res://src/save/save_game.gd")
var checks:=0
var failures:=0
var main: Node
func _init() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok: failures+=1;printerr("FAIL ",label)
func place_actor(point: Vector3) -> void:
	main.actor_controller.restore_pose({"mode":0,"player":[point.x,point.y,point.z]})

func finish() -> void:
	main.queue_free()
	await process_frame
	print("[building-ocean] %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func shot(name: String,center: Vector3) -> void:
	if DisplayServer.get_name()=="headless": return
	main.cam.follow_enabled=false
	main.cam.global_position=center+Vector3(-8,13,17)
	main.cam.look_at(center);main.cam.fov=38
	main.cam.make_current()
	main.water_node.update_surface(0.0,main.boat,center)
	# Retain the pose through deferred camera-panel/layout initialization too.
	for i in 20:
		main.cam.global_position=center+Vector3(-8,13,17);main.cam.look_at(center)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://outputs/ocean-build-"+name+".png")
	print("[ocean-shot] ",name," camera=",main.cam.global_position," target=",center," boat=",main.boat.global_position," player=",main.player.global_position," instances=",main.building.query().size())
func run() -> void:
	main=load("res://scenes/main.tscn").instantiate();root.add_child(main)
	current_scene=main;main._title_active=false;main._autosave_on=false;main.set_process(false);main.set_physics_process(false)
	main.boat.set_process(false);main.cam.set_process(false);main.interactor.set_process(false)
	var economy: Node=root.get_node("Economy");economy.set_process(false)
	await process_frame
	check(not main.navigation.allowed_area.has_area(),"ocean is not fenced by old sail bounds")
	check(main.navigation.is_open_water(500,500),"open sea beyond old hard boundary remains legal")
	# Manual steering replaced route planning. Check distant occupancy in the
	# same navigation index used by construction and the moving boat.
	check(main.navigation.is_open_water(750,500),"distant water remains open")
	main.cam.target=Vector3(500,1.48,500);main.cam._clamp_target()
	check(main.cam.target.x==500 and main.cam.target.z==500,"camera can follow distant construction")
	main._debug_teleport("zone5")
	var request: Dictionary={"kind":"platform_5x5","px":180.0,"pz":140.0,"turn":0,"py":0.0,"origin":"boat"}
	var center: Vector3=main.building_world.position_for(request)
	main.boat.place_at(center+Vector3(-10,-0.36,0),0)
	main.actor_controller.restore_pose({"mode":1})
	economy.inventory.set_count("wood",80)
	economy.inventory.set_count("soil",5)
	economy.inventory.set_count("lettuce_seed",1)
	var controller: Node=main.building_controller
	var initial: int=main.building.query().size()
	var wood: int=economy.inventory.count("wood")
	controller.open();controller.select_recipe("platform_5x5")
	check(not controller.book.visible,"recipe available aboard")
	check(main.building.can_place(request)=="","independent ocean foundation is legal")
	controller._request_build(request)
	check(main.building.query().size()==initial and economy.inventory.count("wood")==wood,"no remote building or payment")
	main.boat.place_at(center+Vector3(-4.9,-0.36,0),0)
	controller._request_build(request)
	check(main.building.query().size()==initial+1,"nearby stopped boat starts a platform")
	check(not main.boat.starts_sailing() and economy.inventory.count("wood")==wood-20,"stopped boat pays exactly once")
	controller.tick(6.0);controller.close()
	await physics_frame; await physics_frame
	var access=main.building_access
	check(access.berth_ids().is_empty(),"ordinary deck edges have no berth")
	var dock:={"kind":"workshop_dock","px":180.0,"pz":143.75,"py":0.0,"turn":0,"origin":"boat"}
	main.boat.place_at(center+Vector3(-4.9,-0.36,3.75),0)
	check(main._construction_in_reach(dock),"dock can be assembled from the side")
	var placed: Dictionary=main.building.begin(dock)
	check(placed.ok,"build authored dock "+str(placed))
	if not placed.ok:
		await finish()
		return
	var landing_id: String=access.dock_id(placed.id)
	check(access.landing_data(landing_id).is_empty(),"unfinished dock cannot board")
	main.building.tick(4.0)
	var berth: Node3D=access.landing_node(landing_id)
	check(is_instance_valid(berth),"finished dock has an authored berth")
	if not is_instance_valid(berth):
		await finish()
		return
	var park: Marker3D=berth.get_node("BoatPark")
	check(main.navigation.is_open_water(park.global_position.x,park.global_position.z),"berth parks in open water")
	main.boat.place_at(park.global_position,park.global_rotation.y)
	await physics_frame;await physics_frame
	main._surface_has_focus=true;main._boat_wait_for_neutral=false;main._boat_key_left=0.0
	check(main.actor_controller.transfer_berth(true),"parked boat disembarks")
	check(main.actor_controller.mode()==0 and main._current_landing()==berth,"actor uses new landing contract")
	check(main.player.global_position.distance_to(berth.stand_position())<.2,"actor stands on dock")
	check(absf(angle_difference(main.boat.rotation.y,park.global_rotation.y))<0.02,"vessel stays parallel to authored berth")
	await shot("landed",center)
	var second: Dictionary={"kind":"platform_5x5","px":185.0,"pz":140.0,"py":0.0,"turn":0}
	place_actor(center+Vector3(1.6,.01,0))
	var extension: Dictionary=main.building.begin(second)
	check(extension.ok,"isolated platform extends without a ring limit")
	if not extension.ok:
		await finish()
		return
	main.building.tick(6.0)
	var planted: Dictionary=main.building.begin({"kind":"planter_small","px":185.0,"pz":140.0,"turn":0,"support":extension.id})
	check(planted.ok,"compact planter on offshore platform "+str(planted))
	if not planted.ok:
		await finish()
		return
	main.building.tick(3.0)
	await physics_frame;await physics_frame
	var plot: String="dynamic/"+planted.id
	check(economy.farm.plant(plot,"lettuce").get("event")=="planted","offshore planter joins real farm")
	await shot("garden",center)
	var written: Dictionary=Save.write("user://offshore.json",main)
	check(written.ok,"offshore ashore world writes "+str(written.get("reason","")))
	var saved:=Save.read("user://offshore.json",main.save_registry)
	check(saved.ok and Save.restore(main,saved.snapshot).ok,"offshore world restores from disk")
	await physics_frame;await physics_frame
	check(root.get_node("GameState").landing_id==landing_id and main._current_landing()!=null,"dynamic landing identity survives restore")
	check(economy.farm.crop_of(plot)=="lettuce","crop survives restore")
	place_actor(center+Vector3(3.1,.01,-1))
	check(not main.building.can_remove(placed.id).is_empty(),"current berth protected after actor moves away")
	var blocked:={"kind":"platform_5x5","px":180.0,"pz":147.5,"turn":0,"py":0.0}
	check(not main.building.can_place(blocked).is_empty(),"occupied approach cannot be built over")
	berth=access.landing_node(landing_id)
	place_actor(berth.stand_position()+Vector3.UP*.01)
	await physics_frame;await physics_frame
	main._surface_has_focus=true;main._boat_wait_for_neutral=false;main._boat_key_left=0.0
	check(main.actor_controller.transfer_berth(false) and main.actor_controller.mode()==1,"return to boat through dynamic berth")
	check(not main.building.can_remove(placed.id).is_empty(),"occupied berth remains protected")
	main.boat.place_at(center+Vector3(-9,-.36,6),0)
	var before: int=economy.inventory.count("wood")
	check(main.building.remove(placed.id).ok and economy.inventory.count("wood")==before+10,"departed dock refunds exact cost")
	check(access.landing_node(landing_id)==null,"removed berth cannot be used again")
	# Atomic multi-material refund cannot partially fill one shared backpack slot.
	var inventory=preload("res://src/inventory/inventory.gd").new(1)
	inventory.set_count("wood",39)
	check(not inventory.add_all({"wood":2,"soil":1}) and inventory.count("wood")==39 and inventory.count("soil")==0,"full refund rejects without partial materials")
	check(inventory.add_all({"wood":1}) and inventory.count("wood")==40,"refund can fill existing stack")
	await finish()
