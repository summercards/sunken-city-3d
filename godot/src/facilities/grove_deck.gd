extends Node3D
## Native Workshop timber in the local coordinates of the repaired roof.
## One flight to the refuge and one to the sea. No new boat landing.
const Timber := preload("res://src/workshop/mesh_builder.gd")
const Plant := preload("res://src/facilities/grove_geometry.gd")
const TOP := 0.0
const CENTER := Vector3(-1.075,0,-1.145)
const ANGLE := -37.5 * PI / 180.0
const RUN := -19.5 * PI / 180.0
const ENTRY := Vector3(-14.95,0,6.87)
const MID := -1.58
const LOW := -3.12
const SEA := -3.34
const SHORE := 4096
const SOLID := 8192
var _zone: Node3D
var _gate: Node3D
var _body := StaticBody3D.new()
var _hull := StaticBody3D.new()
var _faces := PackedVector3Array()
var _parts := SurfaceTool.new()
var _stock := {}
var _mat := {}
var _flowers: MeshInstance3D
var _grass: MeshInstance3D

# The stair turns 18 degrees at its head to hug the arc. Every attachment,
# including the animals, takes the same local frame as the walking surfaces.
static func pose() -> Transform3D:
	var basis := Basis(Vector3.UP,RUN)
	return Transform3D(basis,CENTER+Vector3.BACK.rotated(Vector3.UP,ANGLE)*22.85-basis*ENTRY)

static func head(offset: float, radius := 21.17) -> Vector3:
	return pose().affine_inverse()*(CENTER+Vector3(offset,TOP,radius).rotated(Vector3.UP,ANGLE))

func configure(zone: Node3D) -> void:
	name = "SeaTerrace"
	_zone = zone
	_gate = zone.get_node("Models/WestGate")
	transform = pose()
	hide()
	_body.collision_layer = 0
	_body.collision_mask = 0
	_body.name = "TimberFooting"
	add_child(_body)
	_hull.name = "PierHull"
	_hull.collision_layer = 0
	_hull.collision_mask = 0
	add_child(_hull)
	# Keep the footprint available for preflight when loading a newer save.
	var a := head(-1.55)
	var b := head(1.55)
	var c := Vector3(-13.4,TOP,6.78)
	var d := Vector3(-16.5,TOP,6.78)
	_faces.append_array(PackedVector3Array([a,b,d,b,c,d]))
	_surface(-16.55,-14.8,6.78,11.35,TOP,TOP)
	_surface(-14.8,-13.35,6.78,8.81,TOP,TOP)
	_surface(-14.8,-12,8.81,11.35,TOP,MID)
	# The lower house projects onto the landing. Keep the walk mesh and
	# save support out of the two cat beds, including before the cats arrive.
	_surface(-12,-10.6,7.05,8.8,MID,MID)
	_surface(-7.6,-5.2,7.05,8.8,MID,MID)
	_surface(-12,-5.2,8.8,11.35,MID,MID)
	_surface(-5.2,-2.4,8.81,11.35,MID,LOW)
	_surface(-2.4,2.7,7.15,11.35,LOW,LOW)
	var support := ConcavePolygonShape3D.new()
	support.set_faces(_faces)
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = support
	floor_shape.name = "Floor"
	_body.add_child(floor_shape)
	_box(_hull,Vector3(-6.925,SEA,9.1),Vector3(19.25,1.2,4.5))

func display(stage: int) -> void:
	var open := stage>=1
	_gate.visible = not open
	_gate.get_node("Solid").collision_layer = 0 if open else SOLID
	if visible != open:
		if open and _flowers == null: _build()
		visible = open
		_body.collision_layer = SOLID if open else 0
		_hull.collision_layer = SHORE if open else 0
		sync_walk()
	if not open: return
	_flowers.visible = stage>=4
	_grass.visible = stage>=5

func sync_walk() -> void:
	if _zone == null: return
	# Rebuild the base once to avoid stacking duplicates across save switches.
	_zone._update_walk_surface()
	var area := _zone.get_node("WalkAreas/Walk_rooftop_ranch_access")
	if visible:
		var pose: Transform3D = area.global_transform.affine_inverse() * global_transform
		var joined: PackedVector3Array = area.surface_triangles
		joined.append_array(pose*_faces)
		area.surface_triangles = joined
	_zone.rebuild_ground(area)

func supports_saved(world: Vector3) -> bool:
	var foot := to_local(world)
	for i in range(0,_faces.size(),3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(foot+Vector3.UP*.31,foot-Vector3.UP*.31,
			_faces[i],_faces[i+1],_faces[i+2])
		if hit!=null: return true
	return false

func _surface(left: float, right: float, back: float, front: float, start: float, finish: float) -> void:
	var a := Vector3(left,start,back)
	var b := Vector3(right,finish,front)
	_faces.append_array(PackedVector3Array([a,b,Vector3(left,start,front),a,Vector3(right,finish,back),b]))

func _box(body: StaticBody3D, p: Vector3, size: Vector3, roll := 0.0, yaw := 0.0) -> void:
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	node.position = p
	node.rotation.z = roll
	node.rotation.y = yaw
	body.add_child(node)

func _board(p: Vector3, size: Vector3, color := "timber", roll := 0.0, yaw := 0.0) -> void:
	var key := str(size)+color
	if not _stock.has(key):
		_stock[key] = Timber.rounded_box(size,.021,1,color,0,_mat).mesh
	_parts.append_from(_stock[key],0,Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,roll),p))

func _bridge() -> void:
	# Fan narrow boards between the radial opening and the skewed shore flight.
	var left := head(-1.55)
	var right := head(1.55)
	var end_left := Vector3(-16.5,TOP,6.78)
	var end_right := Vector3(-13.4,TOP,6.78)
	for i in 12:
		var t := (i+.5)/12.
		var a := left.lerp(right,t)
		var b := end_left.lerp(end_right,t)
		var axis := b-a
		_board((a+b)*.5-Vector3.UP*.076,Vector3(axis.length()+.041,.15,.256),
			"timber" if i%3 else "slab",0,-atan2(axis.z,axis.x))
	for side: float in [-1.,1.]:
		var a := head(side*1.55,21.0)
		var b := Vector3(ENTRY.x+side*1.55,TOP,6.78)
		var axis := b-a
		var yaw := -atan2(axis.z,axis.x)
		_box(_body,(a+b)*.5+Vector3.UP*.4,Vector3(axis.length()+.06,.84,.14),0,yaw)
		for height: float in [.29,.69]:
			_board((a+b)*.5+Vector3.UP*height,Vector3(axis.length()+.035,.096,.12),"timber_dark",0,yaw)
		_board(a+Vector3.UP*.36,Vector3(.13,.86,.13),"plant_stem")

func _platform(x: float, end: float, y: float, z: float, far: float, count: int) -> void:
	var pitch := (end-x)/count
	for i in count:
		var shade := "slab" if i%4==1 else "timber"
		_board(Vector3(x+pitch*(i+.5),y-.072,(z+far)*.5),Vector3(pitch-.012,.144,far-z),shade)
	for edge in [z+.13,far-.13]:
		_board(Vector3((x+end)*.5,y-.227,edge),Vector3(end-x,.22,.25),"timber_aged")
		var spans := ceili((end-x)/2.65)
		for i in spans+1:
			var post := lerpf(x+.22,end-.22,float(i)/spans)
			var h := y-SEA+.42
			_board(Vector3(post,y-.15-h*.5,edge),Vector3(.27,h,.27),"plant_stem")
			_board(Vector3(post,y-.46,edge),Vector3(.31,.095,.31),"timber_dark")

func _rail(start: Vector3, end: Vector3, low := false) -> void:
	var d := end-start
	var along_z := absf(d.z)>.1
	var roll := 0.0 if along_z else atan2(d.y,d.x)
	var length := d.length()
	var h := .19 if low else .74
	var size := Vector3(.12,h,length) if along_z else Vector3(length,h,.12)
	_box(_body,(start+end)*.5+Vector3.UP*.4,size+Vector3.UP*(.76-h),roll)
	if low:
		_board((start+end)*.5+Vector3.UP*.065,size,"timber_aged",roll)
		return
	var count := ceili(length/1.68)
	for i in count+1:
		var p := start.lerp(end,float(i)/count)
		_board(p+Vector3.UP*.348,Vector3(.131,.892,.131),"plant_stem")
		_board(p+Vector3.UP*.812,Vector3(.16,.088,.16),"cozy")
	for y in [.29,.69]:
		var bar := Vector3(.115,.095,length) if along_z else Vector3(length,.095,.115)
		_board((start+end)*.5+Vector3.UP*y,bar,"timber_dark" if y>.5 else "timber",roll)

func _flight(a: float,b: float,y: float,to: float,count: int) -> void:
	var run := (b-a)/count
	var rise := (y-to)/count
	for i in count:
		var p := Vector3(a+(i+.5)*run,y-(i+.5)*rise,10.08)
		_board(p-Vector3.UP*.094,Vector3(run+.01,.181,2.54),"timber")
		_board(p+Vector3(run*.5,-.026,0),Vector3(.052,.06,2.56),"slab_aged")
	for z in [8.86,11.28]:
		var start := Vector3(a,y,z)
		var end := Vector3(b,to,z)
		_board((start+end)*.5-Vector3.UP*.17,Vector3(start.distance_to(end),.31,.16),"timber_aged",atan2(to-y,b-a))
		_rail(start,end)

func _refuge() -> void:
	# Recessed animal room under the west eaves. A shared opening lets the cats curl up together.
	const X := -9.1
	_box(_body,Vector3(X,MID+.69,7.925),Vector3(3,1.38,1.75))
	for side in [-1,1]:
		var x: float = X+1.43*side
		for j in 7:
			_board(Vector3(x,MID+.102+j*.19,7.89),Vector3(.118,.184,1.58),"slab" if j%3 else "timber")
		_board(Vector3(x,MID+.68,8.63),Vector3(.15,1.36,.15),"timber_dark")
		_board(Vector3(x,MID+.21,8.63),Vector3(.18,.14,.18),"cozy")
		_board(Vector3(x,MID+.73,7.97),Vector3(.14,.52,.68),"timber_dark")
		for k in [-1,1]:
			_board(Vector3(x+side*.085,MID+.73,7.97+k*.15),Vector3(.049,.4,.25),"glass")
		for j in 4:
			_board(Vector3(x-side*.161,MID+.11+.225*j,8.61),Vector3(.235,.217,.14),"timber")
	_board(Vector3(X,MID+.585,7.33),Vector3(2.8,1.17,.15),"timber_aged")
	_board(Vector3(X,MID+1.36,7.86),Vector3(3.14,.14,1.86),"timber_dark")
	_board(Vector3(X,MID+1.42,8.74),Vector3(3.18,.085,.15),"cozy")
	_board(Vector3(X,MID+1.24,8.56),Vector3(2.86,.135,.16),"timber_dark")

func _build() -> void:
	_parts.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bridge()
	_platform(-16.55,-14.8,TOP,6.78,11.35,3)
	_platform(-14.8,-13.35,TOP,6.78,8.81,3)
	_platform(-12,-5.2,MID,7.05,11.35,12)
	_refuge()
	_platform(-2.4,2.7,LOW,7.15,11.35,9)
	_flight(-14.8,-12,TOP,MID,14)
	_flight(-5.2,-2.4,MID,LOW,12)
	_rail(Vector3(-16.5,TOP,6.62),Vector3(-16.5,TOP,11.28))
	_rail(Vector3(-13.41,TOP,6.6),Vector3(-13.41,TOP,8.86))
	_rail(Vector3(-14.8,TOP,8.86),Vector3(-13.41,TOP,8.86))
	_rail(Vector3(-16.5,TOP,11.28),Vector3(-14.8,TOP,11.28))
	_rail(Vector3(-12,MID,11.28),Vector3(-5.2,MID,11.28))
	for x in [-11.94,-5.26]:
		_rail(Vector3(x,MID,7.09),Vector3(x,MID,8.84))
	_box(_body,Vector3(-8.6,MID+.42,7.12),Vector3(6.8,.84,.14))
	_rail(Vector3(-2.34,LOW,7.21),Vector3(-2.34,LOW,8.86))
	_rail(Vector3(-2.34,LOW,7.21),Vector3(2.64,LOW,7.21))
	_rail(Vector3(2.64,LOW,7.21),Vector3(2.64,LOW,11.29),true)
	_rail(Vector3(-2.4,LOW,11.29),Vector3(2.64,LOW,11.29),true)
	var structure := MeshInstance3D.new()
	structure.name = "Boardwalk"
	structure.mesh = _parts.commit()
	structure.material_override = Timber.material("timber",0,_mat)
	add_child(structure)
	_stock.clear()
	_parts.clear()
	_border()

func _border() -> void:
	_flowers = MeshInstance3D.new()
	_grass = MeshInstance3D.new()
	var blossoms := Plant.new()
	var turf := Plant.new()
	blossoms.rng.seed = 713
	turf.rng.seed = 371
	for i in 21:
		var p := Vector3(-11.82+i*.317,MID+.15,11.12)
		blossoms._spray(p,.32,1+i%2,3)
		if i%3==0: blossoms._trail(p+Vector3.BACK*.25,.82,.19,true)
	for i in 38:
		var x := -11.82+turf.rng.randf()*6.4
		if x> -10.75 and x< -7.35: continue
		var p := Vector3(x,MID,7.45+turf.rng.randf()*1.15)
		turf._dome(p,Vector3(.46,.064,.4),Plant.LEAVES[1+i%2],0)
		for j in 10:
			var leaf := p+turf._dir(j*2.4)*turf.rng.randf()*.32
			turf._leaf(leaf,leaf+Vector3(.033,.15+turf.rng.randf()*.13,.021),.038,Plant.LEAVES[1+j%3])
		if i%4==0: turf._flower(p+Vector3.UP*.145,.145,Plant.FLOWERS[i%5])
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = .85
	_flowers.mesh = blossoms.bake()
	_grass.mesh = turf.bake()
	_flowers.name = "WindowFlowers"
	_grass.name = "GardenTurf"
	for patch in [_flowers,_grass]:
		patch.material_override = material
		add_child(patch)
