extends SceneTree
## 诊断用探针：量取主场景里海上设施的落点与码头相对水面的真实高度。
## 只读，不改场景、不写存档。用法：
##   Godot --headless --path <隔离工程> --script res://tools/probe_facility_berths.gd

const Boat = preload("res://src/navigation/boat.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		print("[probe] main.tscn 载入失败")
		quit(1)
		return
	var main := packed.instantiate()
	root.add_child(main)
	current_scene = main
	var water := float(Boat.WATER_LEVEL)
	print("[probe] WATER_LEVEL = %.4f" % water)
	print("[probe] rendered water node Y = %.4f" % main.water_node.global_position.y)
	var ids := ["tunnel_floor_01", "tunnel_floor_03", "water_building_005", "water_building_001",
		"rooftop_arcade", "neon_garden_quarter"]
	for id: String in ids:
		var site := main.get_node_or_null("World/SeaStructures/" + id) as Node3D
		if site == null:
			print("[probe] %-18s 不在 Main（或名称不同）" % id)
			continue
		var scale := site.global_basis.get_scale()
		var berths: Array = site.landing_points() if site.has_method("landing_points") else []
		print("[probe] %-18s origin=(%.3f, %.3f, %.3f) scale=(%.4f, %.4f, %.4f) berths=%d"
			% [id, site.global_position.x, site.global_position.y, site.global_position.z,
			   scale.x, scale.y, scale.z, berths.size()])
		for berth: Node3D in berths:
			var world_y := berth.global_position.y
			var local_y := berth.position.y
			print("           berth '%s' world_y=%.4f  local_y=%.4f  above_water=%.4f  (target +0.30)"
				% [berth.name, world_y, local_y, world_y - water])
			var park := berth.get_node_or_null("BoatPark") as Node3D
			if park != null:
				print("           BoatPark world=(%.3f, %.3f, %.3f) above_water=%.4f"
					% [park.global_position.x, park.global_position.y, park.global_position.z,
					   park.global_position.y - water])
				var flat := Vector2(berth.global_position.x - park.global_position.x,
					berth.global_position.z - park.global_position.z).length()
				var area := berth.get_node_or_null("DockEdge/DockingArea") as Area3D
				var line := "           stand->park=%.3f m" % flat
				if area != null:
					var box := _area_size(area)
					line += "  docking_box=(%.2f, %.2f, %.2f)  center_off=%.3f m"
					line = line % [box.x, box.y, box.z,
						Vector2(area.global_position.x - berth.global_position.x,
							area.global_position.z - berth.global_position.z).length()]
					line += "  park_in_box=%s" % _inside(area, park.global_position)
				else:
					line += "  NO DockingArea"
				print(line)
			var box := _bounds(site)
			print("           bounds pos=(%.2f, %.2f, %.2f) end=(%.2f, %.2f, %.2f)"
				% [box.position.x, box.position.y, box.position.z,
				   box.end.x, box.end.y, box.end.z])
	current_scene = null
	root.remove_child(main)
	main.free()
	quit(0)

func _bounds(node: Node) -> AABB:
	var result := AABB()
	var first := true
	for visual: VisualInstance3D in node.find_children("*", "VisualInstance3D", true, false):
		if not (visual is MeshInstance3D or visual is MultiMeshInstance3D):
			continue
		var box: AABB = visual.global_transform * visual.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result


func _area_size(area: Area3D) -> Vector3:
	for child in area.find_children("*", "CollisionShape3D", true, false):
		var shape := (child as CollisionShape3D).shape
		if shape is BoxShape3D:
			var box := shape as BoxShape3D
			return box.size * area.global_basis.get_scale()
	return Vector3.ZERO


func _inside(area: Area3D, point: Vector3) -> bool:
	var local := area.to_local(point)
	for child in area.find_children("*", "CollisionShape3D", true, false):
		var shape := (child as CollisionShape3D).shape
		if shape is BoxShape3D:
			var half := (shape as BoxShape3D).size * 0.5
			var at := (child as CollisionShape3D).position
			return absf(local.x - at.x) <= half.x and absf(local.y - at.y) <= half.y \
				and absf(local.z - at.z) <= half.z
	return false
