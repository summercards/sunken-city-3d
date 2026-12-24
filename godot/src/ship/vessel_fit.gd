extends RefCounted
## Derive collision from the authored hull, without mutating the packed scene.
const Catalog = preload("res://src/ship/vessel_catalog.gd")
var _shapes := {}
var _body: CharacterBody3D
var _collision: CollisionShape3D

func bind(boat: CharacterBody3D) -> void:
	_body = boat
	_collision = boat.get_node("HullCollision")
	var base := _collision.shape as ConvexPolygonShape3D
	for id in Catalog.SIZE:
		var shape := ConvexPolygonShape3D.new()
		var points := base.points
		if id in ["storm","cargo"]:
			# The new hulls have their own measured waterline in metres.
			var edge: Array = preload("res://src/ship/houseboat.gd").OUTLINE if id=="cargo" else preload("res://src/ship/rescue_launch.gd").OUTLINE
			var low := INF
			var high := -INF
			for p in points:
				low = minf(low,p.y)
				high = maxf(high,p.y)
			points.clear()
			for xy: Vector2 in edge:
				for y in [low,high]:
					points.append(Vector3(xy.x,y,xy.y))
					if xy.x > 0.0: points.append(Vector3(-xy.x,y,xy.y))
		else:
			for i in points.size(): points[i] *= Catalog.SIZE[id]
		shape.points = points
		_shapes[id] = shape

func install(id: String) -> void:
	_collision.shape = _shapes[id]

func berth_free(id: String) -> bool:
	return fits(_body.global_transform,id)

func fits(pose: Transform3D, id: String) -> bool:
	if not _shapes.has(id): return false
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = _shapes[id]
	probe.transform = pose * _collision.transform
	probe.collision_mask = _body.collision_mask
	probe.exclude = [_body.get_rid()]
	return _body.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty()

# Keep authored dock and yaw. Only large replacement hulls may need an
# outboard offset, limited to the existing transfer search radius.
func mooring(pose: Transform3D, id: String) -> Vector3:
	if fits(pose,id): return pose.origin
	if id not in ["storm","cargo"]: return Vector3.INF
	for ring in range(1,11):
		for i in 8:
			var step := Vector3.RIGHT.rotated(Vector3.UP,i*PI/4.0) * (0.25*ring)
			var shifted := pose.translated(pose.basis*step)
			if fits(shifted,id): return shifted.origin
	return Vector3.INF

func saved_id(snapshot: Dictionary) -> String:
	var eco: Dictionary = snapshot.get("economy",{})
	var level := clampi(int(eco.get("ship_level",1)),1,3)
	return str(eco.get("fleet",{}).get("active",Catalog.BASE[level-1]))
