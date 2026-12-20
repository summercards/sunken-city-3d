extends RefCounted
## Isolated Main fixture. Build on an empty extension east of the starter beds.
const Catalog := preload("res://src/building/building_catalog.gd")
const Assembly := preload("res://src/building/assembly_rules.gd")

## Stand beside an empty, reachable corner of the workshop. The new bed is
## a real seventh planter, leaving the east extension free for the house.
static func garden(main: Node, bag: RefCounted) -> Dictionary:
	main._debug_teleport("zone5")
	var tile: Node3D = main.building_world.node_for("@starter/DeckSW")
	var local := tile.global_position - Catalog.ORIGIN
	var stand := tile.global_position + Vector3(-1.2,0,0)
	main.actor_controller.restore_pose({"mode":0,"player":[stand.x,stand.y,stand.z]})
	bag.set_count("wood",maxi(70,bag.count("wood")))
	bag.set_count("soil",maxi(4,bag.count("soil")))
	return {"kind":"planter","px":local.x+1.0,"pz":local.z,"py":0,"turn":0,"support":"@starter/DeckSW"}

static func build(main: Node, bag: RefCounted, after_part := Callable(), walls_only := false) -> String:
	main._debug_teleport("zone5")
	var dock: Node3D = main._zone_nodes.zone5.landing_point("main")
	var park: Marker3D = dock.get_node("BoatPark")
	main.boat.place_at(park.global_position, park.global_rotation.y)
	var stand: Vector3 = dock.stand_position()
	main.actor_controller.restore_pose({"mode":0,"player":[stand.x,stand.y,stand.z]})
	main.get_tree().root.get_node("Economy").energy.refill()
	bag.set_count("wood", maxi(60, bag.count("wood")))
	var tile: Node3D = main.building_world.node_for("@starter/DeckNE")
	var center := tile.global_position - Catalog.ORIGIN + Vector3.RIGHT * 5.0
	# The west door opens onto the existing workshop. The other three walls
	# carry the roof along with the door frame, with no extra pillars.
	var id := ""
	for part in [
		["platform_5x5", 0, 0, 0],
		["wall_5m", 0, -2.5, 0],
		["window_wall_5m", 2.5, 0, 1],
		["window_wall_5m", 0, 2.5, 0],
		["door_frame_5m", -2.5, 0, 1],
		["roof_flat_5x5", 0, 0, 0],
	]:
		var kind: String = part[0]
		if walls_only and kind == "roof_flat_5x5": break
		var request := {"kind":kind, "px":center.x+part[1], "pz":center.z+part[2],
			"py":Catalog.LAYER_HEIGHT if kind == "roof_flat_5x5" else 0.0, "turn":part[3], "support":""}
		if not Catalog.is_platform(kind):
			var supports := Assembly.support_ids(request, main.building.layout())
			if not supports.is_empty(): request.support = supports[0]
		var result: Dictionary = main.building.begin(request)
		if not result.ok:
			printerr("[home-roof] ", kind, " ", result.reason)
			return ""
		id = result.id
		main.building.tick(float(Catalog.RECIPES[kind].seconds))
		if main.building.row(id).get("left", -1) != 0: return ""
		if after_part.is_valid(): await after_part.call(main.building_world.node_for(id), kind)
	return id


## Stand outside the west doorway on the existing deck, with no stairs.
static func doorway(main: Node) -> Vector3:
	var tile: Node3D = main.building_world.node_for("@starter/DeckNE")
	var center := tile.global_position + Vector3.RIGHT * 5.0
	var stand := center - Vector3.RIGHT * 3.5
	main.actor_controller.restore_pose({"mode":0,"player":[stand.x,stand.y,stand.z]})
	return center
