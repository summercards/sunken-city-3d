extends SceneTree
const Catalog=preload("res://src/building/building_catalog.gd")
const SHIFT:=Vector2(180,160)
var checks:=0
var failures:=0
var main
var econ
func _init() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok: failures+=1;printerr("FAIL ",label)
## Fixture builder. `origin` defaults to "boat" because these cases start a
## fresh test platform at an arbitrary spot; the on-foot join rule is covered by
## test_building_join.gd, which exercises the real approach path.
func build(kind: String,x: float,z: float,support: String="",height: float=0.0,origin: String="boat") -> String:
	# 这条用例要把 40 件挨个建一遍（SEA-ENERGY 之后每件 4 点体力，一天只有 100），
	# 它测的是承载与拼装，不是体力经济：每次放置前回满，体力本身由 test_energy.gd 验。
	if econ != null: econ.energy.refill()
	var result: Dictionary=main.building.begin({"kind":kind,"px":x+SHIFT.x,"pz":z+SHIFT.y,"py":height,"support":support,"turn":0,"origin":origin})
	check(result.get("ok",false),"build "+kind+": "+str(result.get("reason","")))
	if not result.get("ok",false): return ""
	main.building.tick(30);return str(result.id)
func run() -> void:
	main=load("res://scenes/main.tscn").instantiate();root.add_child(main)
	main._autosave_on=false;main.set_process(false);main.set_physics_process(false);main.cam.set_process(false)
	main.journey.grant_all()
	econ=root.get_node("Economy");econ.set_process(false);econ.inventory.set_count("wood",2000)
	var structures:=0;var decorations:=0;var docks:=0
	for kind: String in Catalog.RECIPES:
		if not Catalog.is_kit(kind): continue
		if Catalog.is_dock(kind): docks+=1
		elif Catalog.RECIPES[kind].group=="structure": structures+=1
		else: decorations+=1
		var pack=load(Catalog.RECIPES[kind].prefab);check(pack is PackedScene,"standalone prefab "+kind)
		var node=pack.instantiate();root.add_child(node)
		check(not node.find_children("*","MeshInstance3D",true,false).is_empty(),"visual geometry "+kind)
		if Catalog.RECIPES[kind].profile=="lamp": check(node.get_node_or_null("WarmLamp")!=null,"real lamp "+kind)
		node.queue_free()
	check(structures==22 and decorations==17 and docks==1,"structure catalog and seventeen props")
	check(structures+decorations+docks==40,"22 legacy, 10 new structures, seven cottage facilities and dock")
	main.building_controller.recipe="oil_lamp";main.building_controller.build_level=0
	var starter: Dictionary=Catalog.starter_rows().front()
	main.building_controller._rows_cache=main.building.layout()
	var fixed_request: Dictionary=main.building_controller._furnishing_request(Catalog.footprint_rect(starter).get_center())
	check(fixed_request.support==starter.id and main.building.geometry_reason(fixed_request)=="","original fixed deck accepts new component")
	var soil: Dictionary=main.building.query().filter(func(row): return row.kind == "planter").front()
	check(main.building.can_place({"kind":"oil_lamp","px":soil.px,"pz":soil.pz,"py":0,"support":soil.support,"turn":0})!="","original planted cells remain occupied")
	var legacy: Dictionary={"id":"built_900","kind":"deck","x":8,"z":8,"px":0.0,"pz":0.0,"turn":0,"support":"","left":0.0}
	var tile:=Catalog.footprint_rect(legacy)
	var near_edge:=Vector2(tile.end.x+2+.5,tile.get_center().y+.7)
	var snapped: Dictionary=Catalog.snap_foundation("raft_4x4",near_edge,0,[legacy])
	check(is_equal_approx(Catalog.footprint_rect(snapped).position.x,tile.end.x),"4x4 cursor snaps to exact old deck edge")
	check(main.building.geometry_reason({"kind":"oil_lamp","px":tile.get_center().x,"pz":tile.get_center().y,"py":0,"support":"missing","turn":0})!="","missing old-deck support still refused")
	main.building_controller.recipe=""
	var old_result: Dictionary=main.building.begin({"kind":"deck","x":60,"z":44,"origin":"boat"})
	check(old_result.get("ok",false),"legacy board still builds in the real home world")
	main.building.tick(30)
	if old_result.get("ok",false):
		main.building_controller.recipe="wall"
		main.building_controller._rows_cache=main.building.query()
		var middle := Catalog.footprint_rect(main.building.row(old_result.id)).get_center()
		var old_wall: Dictionary=main.building_controller._furnishing_request(middle)
		check(is_equal_approx(old_wall.pz,snappedf(middle.y,0.1)) and old_wall.support==old_result.id and main.building.geometry_reason(old_wall)=="","structure preview freely snaps by 0.1m on a legacy board")
		main.building_controller.recipe=""
		var on_old: Dictionary=main.building.begin({"kind":"oil_lamp","px":middle.x,"pz":middle.y,"py":0,"support":old_result.id,"turn":0})
		check(on_old.get("ok",false),"old constructed board really accepts a new lamp")
		main.building.tick(30)
		var actual_snap: Dictionary=Catalog.snap_foundation("raft_4x4",middle+Vector2(2+Catalog.TILE.x*.5,.21),0,main.building.query())
		var next_result: Dictionary=main.building.begin(actual_snap)
		check(next_result.get("ok",false),"snapped 4x4 builds flush beside the old board")
		main.building.tick(30)
		check(not main.building_world.area.path_between(Catalog.ORIGIN+Vector3(middle.x,0,middle.y),main.building_world.position_for(actual_snap)).is_empty(),"real home old/new seam is walkable")
	var base:=build("raft_4x4",20,0)
	var second_base:=build("raft_4x4",20,4)
	check(main.building.can_place({"kind":"raft_4x4","px":20+SHIFT.x,"pz":SHIFT.y,"py":0,"turn":0})!="","duplicate foundation denied")
	check(main.building.can_place({"kind":"roof_flat","px":20+SHIFT.x,"pz":SHIFT.y,"py":2.8,"support":base,"turn":0})!="","unsupported roof denied")
	if base=="": main.queue_free();await process_frame;quit(1);return
	var posts: Array[String]=[]
	for point: Vector2 in [Vector2(18,-2),Vector2(20,-2),Vector2(18,0),Vector2(20,0)]: posts.append(build("post",point.x,point.y,base))
	var floor_id:=build("upper_floor",19,-1,posts[0],2.8)
	var stairs:=build("stairs",19,2,second_base)
	# 爬楼组合保留四柱；另建唯一承载柱，避免自动换柱使拆除反例失效。
	var sole_base:=build("raft_4x4",30,0)
	var sole_post:=build("post",30,0,sole_base)
	build("upper_floor",30,0,sole_post,2.8)
	check(main.building.can_remove(sole_post)!="","cannot remove floor support")
	# 现有立灯有实体碰撞，留出楼梯正前方的落脚位。
	var lamp:=build("oil_lamp",19.55,-1.45,floor_id,2.8)
	check(main.building_world.node_for(lamp)!=null and main.building_world.node_for(lamp).global_position.y>4.0,"lamp stands on upper floor")
	var saved: Dictionary=main.building.to_dict()
	check(main.building.validate_layout_snapshot(saved)=="","save validates stacked layout")
	var reverse: Dictionary=saved.duplicate(true);reverse.instances.reverse()
	check(main.building.validate_layout_snapshot(reverse)=="","support validation independent of record order")
	var from:=Catalog.ORIGIN+Vector3(19+SHIFT.x,0,5+SHIFT.y)
	var to:=Catalog.ORIGIN+Vector3(19+SHIFT.x,2.8,-1+SHIFT.y)
	check(main.building_world.contains_saved(to,main.building.query()),"upper floor saved pose")
	var route: Array=main.building_world._assembly_walk.path_between(from,to)
	check(not route.is_empty(),"real navigation connects stairs to upper floor")
	root.get_node("GameState").enter_zone("zone5")
	# 独立扩建平台使用自己的泊位，避免读档走旧孤岛回船迁移。
	var dock_id := build("workshop_dock",20,7.25)
	if dock_id == "": main.queue_free();await process_frame;quit(1);return
	var landing: String = main.building_access.dock_id(dock_id)
	var park: Marker3D = main.building_access.landing_node(landing).get_node("BoatPark")
	main.boat.place_at(park.global_position,park.global_rotation.y)
	root.get_node("GameState").landing_id = landing
	main.actor_controller.restore_pose({"mode":0,"player":[from.x,from.y,from.z]})
	for i in 3: await physics_frame
	for i in 320:
		await physics_frame
		var delta: Vector3=to-main.player.global_position
		delta.y=0
		if delta.length()<.08: break
		main.actor_controller.set_move_intent(delta.normalized())
		if i==0: check(main.actor_controller.walking(),"actor accepts manual stair input")
		main.actor_controller.tick(1.0/60)
	main.actor_controller.set_move_intent(Vector3.ZERO)
	print("[kit-climb] route=",route," at=",main.player.global_position," goal=",to," state=",main.actor_controller.state_id())
	check(main.player.global_position.distance_to(to)<.15,"real capsule climbs stairs to upstairs")
	var root_save=preload("res://src/save/save_game.gd")
	var snapshot: Dictionary=root_save.encode(main)
	check(root_save.restore(main,snapshot).get("ok",false),"whole game restores actor on upper floor with supported kit")
	check(main.player.global_position.distance_to(to)<.2,"upper actor pose stays upstairs after restore")
	check("让出" in main.building_boundary.space_reason({"kind":"stool","px":19+SHIFT.x,"pz":-1+SHIFT.y,"py":2.8,"turn":0}),"upper-floor furnishing cannot occupy the actor")
	check(main.building.can_remove(stairs)!="","upstairs actor cannot remove their stairs")
	var storage:=build("storage_crate",21,4.8,second_base)
	if storage!="":
		main.building_world.node_for(storage).interact(main.player)
		check(main.hud._tab=="storage","storage prop opens shared warehouse")
		main.hud.close_card()
	var barrel:=build("water_barrel",21,3,second_base)
	if barrel!="":
		econ.farm.watering_can=1;main.building_world.node_for(barrel).interact(main.player)
		check(econ.farm.watering_can==12,"water barrel invokes farm refill port")
	Catalog.RECIPES.oil_lamp.active=false
	check(main.building.validate_layout_snapshot(main.building.to_dict())=="","retired recipe still restores existing objects")
	check(not main.building.begin({"kind":"oil_lamp","px":199,"pz":159,"py":2.8,"support":floor_id,"turn":0}).ok,"retired content cannot be newly built")
	Catalog.RECIPES.oil_lamp.active=true
	# Finish every catalog entry through the real service/world adapter, including
	# a supported roof and a doorway whose centre must stay physically passable.
	var house:=build("raft_4x4",40,0)
	var porch:=build("raft_2x4",43,0)
	build("wall",39,-2,house);build("window_wall",41,-2,house)
	build("door_frame",40,0,house);build("railing",43,2,porch)
	for point: Vector2 in [Vector2(38,-2),Vector2(42,-2),Vector2(38,2),Vector2(42,2)]: build("post",point.x,point.y,house)
	var flat:=build("roof_flat",40,0,main.building.query()[-1].id,2.8)
	check(flat!="","four posts support the full 4m roof")
	var ground: Array=main.building_world.area.rects
	var space=preload("res://src/building/building_space.gd")
	check(space.nearest(ground,SHIFT+Vector2(40,0),.01)!=Vector2.INF,"doorway centre remains walkable after world projection")
	check(space.nearest(ground,SHIFT+Vector2(39,-2),.01)==Vector2.INF,"solid wall centre blocks the actor")
	var roof_base:=build("raft_4x4",50,0)
	var roof_post:=""
	for point: Vector2 in [Vector2(49,-2),Vector2(51,-2),Vector2(49,2),Vector2(51,2)]: roof_post=build("post",point.x,point.y,roof_base)
	build("beam",50,2,roof_post,2.6);build("roof_slope",50,0,roof_post,2.8)
	var garden_a:=build("raft_4x4",60,0)
	var garden_b:=build("raft_4x4",64,0)
	var prop_index:=0
	var cottage_index:=0
	for kind: String in Catalog.RECIPES:
		if not Catalog.is_kit(kind) or Catalog.RECIPES[kind].group!="decoration": continue
		if kind.begins_with("cottage_"):
			# 长床、厨房和沙发均超出旧摆件的 1.4 米间距。
			var center:=60.0+cottage_index*5.0
			var cottage_base:=build("platform_5x5",center,10)
			build(kind,center,10,cottage_base)
			cottage_index+=1
			continue
		var x:=58.8+(prop_index%5)*1.4
		var z:=-1.0+floori(prop_index/5.0)*2.0
		build(kind,x,z,garden_a if x<62 else garden_b)
		prop_index+=1
	check(prop_index==10 and cottage_index==7,"all ten legacy props and seven cottage facilities have fixtures")
	# 新菜单结构各用独立5米夹具，不挤占旧22件的爬楼、门洞与摆件组合。
	var new_index:=0
	for kind: String in Catalog.RECIPES:
		if not Catalog.is_kit(kind) or Catalog.RECIPES[kind].group!="structure": continue
		if not Catalog.enabled(kind):
			check(Catalog.api_enabled(kind),"hidden legacy structure retains active API "+kind)
			continue
		var definition: Dictionary=Catalog.RECIPES[kind]
		var x:=80.0+new_index*10.0
		new_index+=1
		if definition.profile=="foundation":
			build(kind,x,0)
			continue
		var foundation:=build("platform_5x5",x,0)
		var support:=foundation
		var height:=0.0
		if definition.profile in ["beam","roof"]:
			var extent: Vector2=definition.footprint
			for dx: float in [-extent.x/2,extent.x/2]:
				if definition.profile=="beam": support=build("post_5m",x+dx,0,foundation)
				else:
					for dz: float in [-extent.y/2,extent.y/2]: support=build("post_5m",x+dx,dz,foundation)
			height=float(Catalog.RECIPES.post_5m.height)
			if definition.profile=="beam": height-=float(definition.height)
		build(kind,x,0,support,height)
	check(new_index==10,"all ten new structures receive independent fixtures")
	var built_kinds: Dictionary={}
	for row in main.building.query():
		if Catalog.is_kit(row.kind) and row.left<=0: built_kinds[row.kind]=true
	for kind: String in Catalog.RECIPES:
		if Catalog.is_kit(kind): check(built_kinds.has(kind),"catalog entry finishes in the real game world "+kind)
	check(built_kinds.size()==40,"all 40 entries finish in the real game world")
	check(main.building.validate_layout_snapshot(main.building.to_dict())=="","full 40-component world retains a valid save")
	main.building_controller.open();check(main.building_controller.book.recipe_buttons.has("roof_flat"),"book discovers legacy content")
	check(not main.building_controller.book.recipe_buttons.roof_flat.visible and not Catalog.enabled("roof_flat"),"legacy card stays hidden without disabling its API")
	check(main.building_controller.book.recipe_buttons.has("roof_flat_5x5"),"book discovers new content")
	if DisplayServer.get_name()!="headless":
		main.water_node.show();main.cam.suspend_follow();main.cam.pan_bounds=Rect2(-500,-500,1000,1000);main.cam.target=Catalog.ORIGIN+Vector3(20+SHIFT.x,1.5,1+SHIFT.y);main.cam.distance=25;main.cam.refresh()
		for i in 10: main._process(0);await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://outputs/kit-book.png")
		main.building_controller.close()
		for i in 8: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://outputs/kit-assembly.png")
	main.queue_free();await process_frame
	print("[building-kit] %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
