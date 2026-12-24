extends SceneTree
const Roof = preload("res://tests/home_roof_fixture.gd")
var checks := 0
var failures := 0

func _init() -> void: call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name","")).begins_with("sea-verification/"):
		quit(2)
		return
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on = false
	main.set_process(false)
	main.set_physics_process(false)
	await process_frame
	var bag = root.get_node("Economy").inventory
	var roof_id := await Roof.build(main,bag)
	check(roof_id != "", "completed real roof")
	if roof_id.is_empty():
		quit(1)
		return
	var view = main.building_world.get_node("HomeCutaway")
	var center := Roof.doorway(main)
	var lid: Node3D = main.building_world.node_for(roof_id).get_node("Model")
	var front: Node3D
	var back: Node3D
	for row in main.building.query():
		if row.kind == "wall_5m": back = main.building_world.node_for(row.id).get_node("Model")
		if row.kind == "window_wall_5m" and main.building_world.position_for(row).z > center.z + 2:
			front = main.building_world.node_for(row.id).get_node("Model")
	var saved = main.building.to_dict()
	var eye := center+Vector3(0,9,10)
	view.update_view(main.player.global_position,eye)
	check(lid.visible and front.visible and back.visible,"whole exterior outside")
	check(front.has_node("Eaves") and not back.has_node("Eaves"),"only apertures carry trim")
	view.update_view(center,eye)
	check(not lid.visible and not front.visible and back.visible,"near wall only and ceiling cut")
	check(front.get_parent().visible,"component remains live")
	view.update_view(center,center+Vector3(0,9,-10))
	check(not lid.visible and front.visible and not back.visible,"camera rotation changes cut")
	view.update_view(center,center+Vector3(0,1.2,-1.5))
	check(lid.visible and front.visible and back.visible,"eye level restores house")
	view.update_view(center+Vector3.UP*Roof.Catalog.LAYER_HEIGHT,eye)
	check(lid.visible,"roof surface visible to occupant above")
	check(saved == main.building.to_dict(),"no changes to layout")
	main.actor_controller.restore_pose({"mode":0,"player":[center.x,center.y,center.z]})
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.global_position = eye
	camera.make_current()
	await process_frame
	await process_frame
	check(not lid.visible,"Main follows current viewport camera")
	main.building_controller.open_demolition()
	await process_frame
	check(lid.visible,"demolition can pick every wall")
	main.building_controller.close()
	await process_frame
	check(not lid.visible,"return inside")
	main._debug_teleport("zone1")
	await process_frame
	check(lid.visible and front.visible and back.visible,"exit restores")
	check_storeys(main,view)
	check_reveals()
	print("[building-interior] %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

## A projection fixture exercises overlapping floors, detached bays and
## several camera angles independently from recipe placement tests above.
func check_storeys(main: Node, view: Node) -> void:
	var world: Node3D = main.building_world
	var rows: Array = main.building.query()
	var h := Roof.Catalog.LAYER_HEIGHT
	for piece in [
		["floor","platform_5x5",0,0,0,0], ["east","platform_5x5",5,0,0,0],
		["ceiling","platform_5x5",0,h,0,0], ["east_ceiling","platform_5x5",5,h,0,0],
		["divider","door_frame_5m",2.5,0,0,1], ["end_wall","window_wall_5m",7.5,0,0,1],
		["west","wall_5m",-2.5,0,0,1], ["stairs","stairs_5m",0,0,5,0],
		["tea","table",0,h,-0.5,0], ["lit","lamp_post",5,h,-1.0,0],
		["off","oil_lamp",5,h,1.0,0], ["top_wall","wall_5m",0,h,2.5,0],
		["top","roof_flat_5x5",0,2*h,0,0], ["east_top","roof_slope_5x5",5,2*h,0,0],
		["separate","roof_flat_5x5",12,h,0,0]
	]:
		var row := {"id":piece[0],"kind":piece[1],"px":250.0+piece[2],"py":piece[3],
			"pz":250.0+piece[4],"turn":piece[5],"x":0,"z":0,"support":"","left":0.0}
		if row.id in ["tea","off"]: row.ambience = 1
		rows.append(row)
	main.building.set("_rows",rows)
	main.building._reindex()
	world.sync()
	var at := Roof.Catalog.ORIGIN+Vector3(250,0,250)
	var side := at + Vector3(14,8,0)
	var above := at + Vector3(0,10,11)
	view.update_view(at,side)
	check(not world.node_for("ceiling").get_node("Model").visible and not world.node_for("east_ceiling").get_node("Model").visible,"adjoining upper platforms cut together")
	check(not world.node_for("divider").get_node("Model").has_node("Eaves") and world.node_for("end_wall").get_node("Model").has_node("Eaves"),"upper decks share exterior trim policy")
	check(not world.node_for("divider").get_node("Model").visible and not world.node_for("end_wall").get_node("Model").visible,"camera-facing partitions and outer wall cut")
	check(world.node_for("floor").get_node("Model").visible and world.node_for("west").get_node("Model").visible,"footing and far wall preserved")
	check(not world.node_for("tea").get_node("Model").visible and not world.node_for("tea").get_node("TableSetting").visible,"no floating tableware")
	check(not world.node_for("lit").get_node("WarmLamp").visible and not world.node_for("top_wall").get_node("Model").visible,"upper lights and walls cut")
	check(not world.node_for("top").get_node("Model").visible and not world.node_for("east_top").get_node("Model").visible,"second-storey roofs cut")
	check(world.node_for("separate").get_node("Model").visible,"detached building unaffected")
	view.update_view(at,above)
	check(not world.node_for("stairs").get_node("Model").visible,"exterior stairs clear line of sight")
	check(world.node_for("divider").get_node("Model").visible,"side wall returns after rotation")
	view.set_exterior(true)
	view.update_view(at,above)
	check(world.node_for("top").get_node("Model").visible and world.node_for("tea").get_node("TableSetting").visible,"exterior lock for a fly-around")
	check(world.node_for("lit").get_node("WarmLamp").visible and not world.node_for("off").get_node("WarmLamp").visible,"restoration respects unlit lamp")
	view.set_exterior(false)
	view.update_view(at+Vector3.UP*h,above)
	check(world.node_for("ceiling").get_node("Model").visible and world.node_for("tea").get_node("Model").visible,"upstairs furniture and supporting floor visible")
	check(world.node_for("top").get_node("Model").visible and not world.node_for("top_wall").get_node("Model").visible,"eye below ridge keeps upper ceiling")
	view.update_view(at+Vector3.UP*h,at+Vector3(0,2*h+2,11))
	check(not world.node_for("top").get_node("Model").visible and not world.node_for("top_wall").get_node("Model").visible,"only upstairs ceiling and front wall cut")
	view.update_view(at+Vector3(0,0,6),above)
	check(world.node_for("top").get_node("Model").visible and world.node_for("stairs").get_node("Model").visible,"outside all bays restores the complete house")

# Inspect the actual kit transform after material binding, not just the
# recipe dimensions. Only the jamb can terminate on the exposed cut plane.
func check_reveals() -> void:
	for kind: String in ["door_frame_5m","window_wall_5m","wall_5m"]:
		var wall: Node3D = load("res://scenes/buildables/kit/"+kind+".tscn").instantiate()
		root.add_child(wall)
		var edge := 0.925 if kind=="door_frame_5m" else 1.4
		var head := 3.1 if kind=="door_frame_5m" else 3.6
		var ends := 0
		var jambs := 0
		var panels := 0
		var clear := true
		var crossbar := 0.0
		var upright := 0.0
		for part: MeshInstance3D in wall.get_node("Model").find_children("*","MeshInstance3D",true,false):
			var bounds: AABB = part.transform*part.get_aabb()
			var lo:=bounds.position
			var hi:=bounds.end
			if absf(lo.x+2.5)<0.001 or absf(hi.x-2.5)<0.001: ends+=1
			if absf(bounds.size.z-0.2)<0.001 and (absf(hi.x+edge)<0.001 or absf(lo.x-edge)<0.001): jambs+=1
			if absf(bounds.size.z-0.0755)<0.001:
				if bounds.size.x>2: crossbar=hi.z
				else: upright=hi.z
			if absf(bounds.size.z-0.10)>0.001 and absf(bounds.size.z-0.045)>0.001: continue
			panels+=1
			if kind=="wall_5m": continue
			if lo.x<0 and hi.x>0:
				clear=clear and (lo.y>head+0.02 or hi.y<1.23) and hi.x>edge and lo.x < -edge
			else:
				clear=clear and (lo.x>edge+0.02 or hi.x < -edge-0.02)
		check(ends==2,kind+" only end posts at 5m boundary (%d)"%ends)
		check(panels>20 and clear,kind+" cladding behind trim")
		if kind!="wall_5m": check(jambs==2,kind+" clear width retained")
		if kind=="window_wall_5m": check(crossbar>upright+0.003 and upright>0.08,"crossbar above upright")
		wall.free()
