extends SceneTree
## Real capsule crosses the soil. Leaving the open deck triggers the normal rescue.
const Catalog = preload("res://src/building/building_catalog.gd")
const Save = preload("res://src/save/save_game.gd")
var checks := 0
var failures := 0
var main: Node
var economy: Node
var area: Node3D

func _init() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok: failures += 1; printerr("FAIL ",label)

func settle() -> void:
	for i in 3:
		await physics_frame
		await process_frame

func walk_between(start: Vector3,target: Vector3,label: String) -> void:
	main.actor_controller.restore_pose({"mode":0,"player":[start.x,start.y,start.z]})
	# move_and_slide uses the active frame delta, so run the input sequence
	# on a fixed physics tick instead of the previous (variable) render delta.
	await physics_frame
	var direction: Vector3=(target-start).normalized()
	main.actor_controller.set_move_intent(direction)
	check(main.actor_controller.walking(),label+" walk starts")
	for i in 120:
		main.actor_controller.tick(1.0/60.0)
		if direction.dot(target-main.player.global_position)<0.15: break
	main.actor_controller.set_move_intent(Vector3.ZERO)
	for i in 60:
		main.actor_controller.tick(1.0/60.0)
		if not main.actor_controller.walking(): break
	check(main.actor_controller.state_id()=="ashore_idle" and main.player.global_position.distance_to(target)<0.1,
		label+" capsule reaches target: "+str(main.player.global_position))

func capture_standing(label: String,point: Vector3) -> void:
	if DisplayServer.get_name()=="headless": return
	var camera: Camera3D=main.cam
	var previous_transform: Transform3D=camera.global_transform
	var previous_fov: float=camera.fov
	var was_processing: bool=camera.is_processing()
	var was_following: bool=camera.follow_enabled
	camera.set_process(false);camera.follow_enabled=false
	var aim:=point+Vector3.UP*0.45
	for i in 8:
		camera.global_position=point+Vector3(-2.9,3.5,4.1)
		camera.look_at(aim);camera.fov=38.0;camera.make_current()
		await process_frame
	var viewport: Vector2=root.get_visible_rect().size
	var frame:=Rect2(viewport*0.05,viewport*0.9)
	check(frame.has_point(camera.unproject_position(main.player.global_position+Vector3.UP*0.65)),"render frames standing actor "+label)
	check(frame.has_point(camera.unproject_position(point)),"render frames actual planting cell "+label)
	await RenderingServer.frame_post_draw
	var path: String="res://outputs/planter-walk-"+label+".png"
	check(root.get_texture().get_image().save_png(path)==OK,"save original-render standing evidence "+label)
	print("[planter-walk-shot] ",path," player=",main.player.global_position," cell=",point)
	camera.global_transform=previous_transform;camera.fov=previous_fov
	camera.follow_enabled=was_following;camera.set_process(was_processing)

func run() -> void:
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on=false;main.set_process(false);main.set_physics_process(false)
	main.boat.set_process(false);main.interactor.set_process(false)
	economy=root.get_node("Economy");economy.set_process(false)
	await settle()
	main._debug_teleport("zone5")
	root.get_node("GameState").enter_zone("zone5")
	area=main.building_world.area
	main.interactor.set_interaction_context("shore")
	var dock=main._zone_nodes.zone5.landing_point("main")
	var park: Marker3D=dock.get_node("BoatPark")
	main.boat.place_at(park.global_position,park.global_rotation.y)
	var berth: Vector3=dock.stand_position()
	economy.inventory.set_count("wood",200)
	economy.inventory.set_count("soil",40)
	economy.inventory.set_count("lettuce_seed",10)
	var starter: Array=[]
	for plot: Node3D in main.farm_field.plots:
		if str(plot.zone_id)=="zone5" and str(plot.plot_id).begins_with("dynamic/"): starter.append(plot)
	check(starter.size()==6,"all six starter planting cells remain registered")
	for plot: Node3D in starter:
		var center: Vector3=plot.global_position
		center.y=Catalog.ORIGIN.y
		check(area.contains_position(center),"starter planting cell centre is walkable "+str(plot.plot_id))
		await walk_between(center-Vector3(0.55,0,0),center+Vector3(0.55,0,0),"cross empty starter "+str(plot.plot_id))
	if starter.is_empty():
		finish();return
	var mature: Node3D=starter[0]
	check(mature.perform("plant","lettuce").get("event")=="planted","starter crop can still be planted")
	for day in 3:
		economy.farm.water(mature.plot_id)
		main.world_clock.rest_to_morning()
	check(economy.farm.phase(mature.plot_id)=="ready","starter crop reaches its original maturity rule")
	var crop_before: Dictionary=economy.farm.state(mature.plot_id)
	var count_before: int=economy.count("vegetable")
	var center: Vector3=mature.global_position;center.y=Catalog.ORIGIN.y
	await walk_between(center-Vector3(0.55,0,0),center+Vector3(0.55,0,0),"cross mature starter crop")
	check(economy.farm.state(mature.plot_id)==crop_before and economy.count("vegetable")==count_before,
		"walking on mature vegetables neither tramples nor auto-harvests")
	main.actor_controller.restore_pose({"mode":0,"player":[center.x,center.y,center.z]})
	await capture_standing("starter-mature",center)
	main.hud.world_actions.close(true)
	main._open_spot_bubbles(mature)
	check(main.hud.world_actions.active,"mature planting cell still opens explicit action menu")
	main.hud.world_actions.close(true)
	check(main.interactor.candidates().has(mature),"mature planting cell remains reachable through physical trigger")
	main.actor_controller.cancel()
	check(mature.perform("harvest").get("event")=="harvested" and economy.count("vegetable")==count_before+2,
		"explicit harvest retains original yield")
	main.actor_controller.restore_pose({"mode":0,"player":[berth.x,berth.y,berth.z]})
	var request:=Catalog.snap_foundation("platform_5x5",Vector2(10.725,4.925),0,main.building.layout())
	var built: Dictionary=main.building.begin(request)
	check(built.ok,"support board can be built "+str(built))
	if not built.ok:
		finish();return
	main.building.tick(6.0)
	var deck: Dictionary=main.building.row(built.id)
	var deck_center: Vector3=main.building_world.position_for(deck)
	var plant_rows: Array=[]
	for index in 2:
		var point: Vector3=deck_center+Vector3(0,0,-1 if index==0 else 1)
		var kind: String="planter" if index==0 else "planter_small"
		var result: Dictionary=main.building.begin({"kind":kind,"support":deck.id,"px":point.x-Catalog.ORIGIN.x,"pz":point.z-Catalog.ORIGIN.z,"turn":0})
		check(result.ok,"DIY planting cell builds "+kind)
		if not result.ok: continue
		main.building.tick(4.0)
		plant_rows.append(main.building.row(result.id))
	await settle()
	for row: Dictionary in plant_rows:
		var plot: Node3D=main.farm_field.find("dynamic/"+str(row.id))
		check(plot!=null,"DIY farm registration remains available "+str(row.kind))
		if plot==null: continue
		var point: Vector3=main.building_world.position_for(row)
		check(area.contains_position(point),"DIY planting cell does not carve navigation hole "+str(row.kind))
		check(plot.perform("plant","lettuce").get("event")=="planted","DIY cell remains plantable "+str(row.kind))
		check(plot.perform("water").get("event")=="watered","DIY cell remains waterable "+str(row.kind))
		var state: Dictionary=economy.farm.state(plot.plot_id)
		await walk_between(point-Vector3(0.65,0,0),point+Vector3(0.65,0,0),"cross DIY "+str(row.kind))
		check(economy.farm.state(plot.plot_id)==state,"crossing preserves crop/water/growth "+str(row.kind))
		check(main.interactor.candidates().has(plot),"DIY planting trigger remains reachable "+str(row.kind))
		main.actor_controller.cancel()
		main.actor_controller.restore_pose({"mode":0,"player":[point.x,point.y,point.z]})
		if row.kind=="planter": await capture_standing("diy-planter",point)
		var snapshot: Dictionary=Save.encode(main)
		var written: Dictionary=Save.write("user://walk-on-"+str(row.kind)+".json",main)
		check(written.ok,"standing on planting cell can save "+str(row.kind)+": "+str(written.reason))
		main.actor_controller.restore_pose({"mode":0,"player":[berth.x,berth.y,berth.z]})
		var restored: Dictionary=Save.restore(main,snapshot)
		check(restored.ok and main.player.global_position.distance_to(point)<0.02,
			"standing on planting cell restores at same position "+str(row.kind))
		await settle()
	# The deck now has an open edge. Crossing it must leave physical support
	# and trigger Main's fall recovery; soil must never extend the walking area.
	var outside:=deck_center+Vector3.RIGHT*4.0
	check(not area.contains_position(outside),"ocean outside support is not walkable")
	var edge_start:=deck_center+Vector3.RIGHT*1.5
	main.actor_controller.restore_pose({"mode":0,"player":[edge_start.x,edge_start.y,edge_start.z]})
	var over_edge: Dictionary=main.player.move_ground(outside-edge_start,1.0/60.0)
	check(not over_edge.grounded and main.player.global_position.x>deck_center.x+2.5,"outside the deck the capsule has no support")
	await physics_frame
	for frame in 180:
		main._physics_process(1.0/60.0)
		if main.actor_controller.mode()==1: break
	check(main.actor_controller.mode()==1,"falling from the new deck returns the player to the boat")
	finish()

func finish() -> void:
	main.queue_free()
	await process_frame
	print("[walk-on-planters] %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
