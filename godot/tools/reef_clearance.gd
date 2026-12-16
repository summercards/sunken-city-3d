extends SceneTree
func _init():
	call_deferred("run")

func run():
	var region = load("res://scenes/underwater/sunroom_region.tscn").instantiate()
	root.add_child(region)
	for i in 12: await physics_frame
	var space = region.get_world_3d().direct_space_state
	var q = PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1
	q.shape = SphereShape3D.new()
	print("BASE ",region.lowest_seabed_y,region.water_level)
	for x in range(-46,47,2):
		for z in range(-46,47,2):
			var top = Vector3(x,100,z)
			var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(top,top-Vector3.UP*126,1))
			if hit and hit.normal.y>0.985:
				print("ROOF ",x," ",z," ",hit.position.y)
	for base in [Vector3(6,0,-38), Vector3(9,0,-41), Vector3(12,0,-38), Vector3(-54,0,6), Vector3(12,0,12)]:
		for offset in [Vector3.ZERO,Vector3(-5.59,0,-2.1),Vector3(0,0,-6),Vector3(5.59,0,-2.1),Vector3(0,0,6)]:
			var origin = base+offset
			var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(origin+Vector3.UP*7,origin-Vector3.UP*23,1))
			print("FLOOR ",base, " ", hit.get("position",null))
	for y in [89,78,63,46,31,18,2,-8]:
		for radius in [14,8,5]:
			q.shape.radius = radius
			if y+radius>101: continue
			var points = []
			for z in range(-60,63,6):
				for x in range(-60,63,6):
					q.transform = Transform3D(Basis.IDENTITY,Vector3(x,y,z))
					if space.intersect_shape(q,1).is_empty(): points.append([x,z])
			print("CLEAR ",y," ",radius," ",JSON.stringify(points))
	print("[reef-clearance] ok")
	quit()
