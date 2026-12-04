@tool
extends Marker3D
## 泊位随码头移动，也可引用覆盖更大范围的 WalkArea。
@export var landing_id := "main"
@export var landing_label := "泊位"
@export var walk_area_path: NodePath

func ground() -> Node3D:
	return (get_parent() if walk_area_path.is_empty() else get_node_or_null(walk_area_path)) as Node3D

func stand_position() -> Vector3:
	return global_position

func data() -> Dictionary:
	var stand := stand_position()
	var park: Marker3D = get_node("BoatPark")
	var edge: Marker3D = get_node("DockEdge")
	return {"id": landing_id, "name": landing_label, "ground_id": ground().area_id,
		"landStand": [stand.x, stand.y, stand.z],
		"boatPark": [park.global_position.x, park.global_position.y, park.global_position.z],
		"boatYaw": park.global_rotation.y,
		"dockEdge": [edge.global_position.x, edge.global_position.y, edge.global_position.z]}
