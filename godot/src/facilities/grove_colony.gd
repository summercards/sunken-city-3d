extends Node3D
## Higher forks carry fork-tailed swallows, the sheltered lower branch finches.
const Geo := preload("res://src/facilities/grove_geometry.gd")
var hour := 10.0
var _time := 0.0
var _paint := StandardMaterial3D.new()

func _ready() -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.roughness = .94
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	display(0)

func display(stage: int) -> void:
	visible = stage >= 4
	set_process(visible)
	if not visible: return
	if get_child_count()==0:
		_make_pair(true)
		_make_pair(false)
	for i in 2:
		get_child(i).visible = stage==5 or i==0
		get_child(i).position = Geo.colony_fork(stage,i==0)
	_process(0)

func _piece(parent: Node3D, geo: RefCounted, id: String) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = id
	mesh.mesh = geo.bake()
	mesh.material_override = _paint
	parent.add_child(mesh)
	return mesh

func _make_pair(high: bool) -> void:
	var cup := Geo.new()
	var reed := Color("b77b46") if high else Color("cca959")
	cup._dome(Vector3.UP*.047,Vector3(.39,.13,.33),reed.darkened(.27))
	cup._dome(Vector3.UP*.143,Vector3(.36,.05,.32),Color("eed394"))
	for j in 6:
		for k in 8:
			var a := j*2.27+k*PI/4
			var stem: Array[Vector3] = []
			for n in 5:
				var at := cup._dir(a+.25*n)*(.266+.037*j+.024*cos(k+j))
				at.y = .023+j*.034+.018*sin(a+n)
				stem.append(at)
			cup._tube(stem,[.01,.025,.027,.024,.008],reed.lightened(.13*((j+k)%3)),5)
			if j==4: cup._leaf(stem[2],stem[2]+cup._dir(a)*.16+Vector3.UP*.17,.066,Color("809742"))
	var nest := _piece(self,cup,"Swallows" if high else "Finches")
	var back := Color("294f77") if high else Color("f2ac29")
	for side in [-1,1]:
		var plumage := Geo.new()
		plumage._dome(Vector3.ZERO,Vector3(.116,.129,.205),back)
		plumage._dome(Vector3(0,-.037,.073),Vector3(.103,.109,.169),Color("ffefcf"))
		for sign_x in [-1,1]:
			var x: float = sign_x*.11
			plumage._dome(Vector3(x,0,-.043),Vector3(.044,.093,.164),back.darkened(.22))
			plumage._dome(Vector3(x*1.24,.02,-.057),Vector3(.024,.023,.105),Color("8bc0de" if high else "fff5b4"))
			plumage._tube([Vector3(0,0,-.09),Vector3(x*.48,.033,-.22),Vector3(x,.09,-.43 if high else -.3)],[.046,.043,.008],back,6)
		var bird := _piece(nest,plumage,"Mate%d"%(side+1))
		bird.position = Vector3(side*.217,.321,-.008)
		bird.rotation.y = -side*.48
		var head := Geo.new()
		head._dome(Vector3.ZERO,Vector3.ONE*.115,back)
		head._dome(Vector3(0,-.046,.054),Vector3(.09,.078,.078),Color("de7547" if high else "ffe582"))
		head._tube([Vector3(0,0,.083),Vector3(0,-.02,.184)],[.043,.005],Color("422c21"),7)
		for sign_x in [-1,1]:
			var eye := Vector3(.073*sign_x,.018,.077)
			head._dome(eye,Vector3.ONE*.021,Color("152132"))
			head._dome(eye+Vector3(0,.008,.014),Vector3.ONE*.006,Color.WHITE)
		_piece(bird,head,"Head").position = Vector3(0,.11,.13)

func _process(dt: float) -> void:
	_time += dt
	var asleep := hour<6 or hour>=18
	for nest: Node3D in get_children():
		if not nest.visible: continue
		for bird: Node3D in nest.get_children():
			var t := _time+float(bird.get_index())*2.1+nest.get_index()
			bird.position.y = (.305 if asleep else .337)+.007*sin(4*t)
			bird.get_child(0).rotation = Vector3(.51 if asleep else .45*pow(maxf(0,sin(t*3)),6),1.7 if asleep else .48*sin(1.64*t),.13*sin(t))
