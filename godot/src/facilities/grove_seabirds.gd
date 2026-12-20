extends Node3D
## Wild nesting pair. Animation time is local; the caller owns the clock and
## the saved tree stage. No pet, inventory, collision, or production state.
const Gull := preload("res://src/ambient/bird.gd")
const Geometry := preload("res://src/facilities/grove_geometry.gd")
const DURATION := 8.0
const BARK := [Color("73412a"), Color("995a34"), Color("bb7845"), Color("d4985b"), Color("edbb72")]
var hour := 10.0
var settled := false
var _stage := 0
var _eggs: Array[Node3D] = []
var _clutch := 0
var _age := 0
var _time := 0.0
var _site := Node3D.new()
var _birds: Array[Node3D] = []
var _layers: Array[Node3D] = []
var _sticks: Array[Node3D] = []
var _paint := StandardMaterial3D.new()

func _ready() -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.roughness = .94
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_site.name = "WildNest"
	add_child(_site)
	visible = _stage >= 3
	set_process(visible)
	if visible: _setup()

func display(stage: int, anchor: Vector3, animate: bool) -> void:
	_stage = stage
	_site.position = anchor
	visible = stage >= 3
	set_process(visible)
	_time = 0.0 if animate and stage == 3 else DURATION
	settled = visible and _time >= DURATION
	if visible and is_node_ready():
		_setup()

func observe(life: Dictionary) -> void:
	_clutch = life.eggs
	_age = life.age
	_show_eggs()

func _show_eggs() -> void:
	for i in _eggs.size():
		_eggs[i].visible = _stage == 3 and i < _clutch

func _egg(i: int) -> Node3D:
	var geo := Geometry.new()
	geo.rng.seed = 718+i
	var radius := Vector3(.093,.127,.091)
	geo._dome(Vector3.ZERO,radius,Color("fff2c6") if i==0 else Color("d1e8dc"),0,0,16)
	for k in 26:
		var y := geo.rng.randf_range(-.86,.97)
		var radial := geo._dir(k*2.4) * sqrt(1.0-y*y) + Vector3.UP*y
		var fleck := geo.rng.randf_range(.004,.014)
		geo._dome(radial*radius*.968,Vector3.ONE*fleck,Color("925834"),0,0,6)
	var egg := _piece(_site,"Egg%d"%i,geo)
	var sign_x := 1.0 if i==1 else -1.0
	egg.position = Vector3(.116*sign_x,.267,.046+.021*sign_x)
	egg.rotation = Vector3(.35+float(i)*.26,0,-.38*sign_x)
	return egg

func _setup() -> void:
	if _birds.is_empty():
		for i in 8: _layers.append(_make_layer(i))
		for i in 2: _eggs.append(_egg(i))
		for i in 4: _birds.append(_make_bird(i))
		for i in 2: _sticks.append(_make_stick(i))
	_show_eggs()
	for i in 4:
		_birds[i].visible = i < 2 or _stage >= 4
	_sample()

func _piece(parent: Node3D, label: String, geo: Geometry) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.mesh = geo.bake()
	mesh.material_override = _paint
	parent.add_child(mesh)
	return mesh

# Short overlapping arcs. The inner lip is higher than the down-lined centre.
func _make_layer(index: int) -> Node3D:
	var geo := Geometry.new()
	geo.rng.seed = 6029 + index
	if index == 0:
		geo._dome(Vector3.UP*.067,Vector3(.336,.075,.309),BARK[1],0,0,14)
		geo._dome(Vector3.UP*.108,Vector3(.304,.042,.278),Color("e0b371"),0,0,12)
	var ring := float(index) / 7.0
	for j in 9:
		var start := j*TAU/9.0 + index*1.73
		var radius := .25 + .206 * sin(ring*1.76) + geo.rng.randf_range(-.026,.024)
		var twig: Array[Vector3] = []
		for k in 5:
			var radial := geo._dir(start + k*.25)
			var lip := .055 + .243*ring + sin(start*3.0+k*1.2)*.024
			var protrude := .053 if k==4 else 0.0
			twig.append(radial*(radius+protrude) + Vector3.UP*lip)
		geo._tube(twig,[.016,.032,.036,.027,.012],BARK[(j+index*3)%5],5)
		if index > 2 and j % 3 == 1:
			var tip := twig.back() as Vector3
			var dir := geo._dir(start+1.0)
			geo._leaf(tip,tip+dir*.145+Vector3.UP*.07,.059,Color("93be51"))
			geo._leaf(tip,tip+dir.rotated(Vector3.UP,1.03)*.15-Vector3.UP*.065,.048,Color("508453"))
	return _piece(_site, "Weave%d" % index, geo)

func _make_stick(i: int) -> Node3D:
	var geo := Geometry.new()
	var fork := Vector3(.13,.01,0)
	var end := Vector3(.36,.069,.06)
	geo._tube([Vector3(-.37,.026,0), Vector3.ZERO, fork, end],[.011,.023,.021,.011],BARK[1+i],6)
	geo._tube([fork, Vector3(.26,.14,0)],[.016,.007],BARK[2],5)
	geo._leaf(end,end+Vector3(.105,.068,.063),.069,Color("6ea642"))
	geo._leaf(fork,fork+Vector3(.094,.17,.043),.067,Color("aaca4b"))
	geo._leaf(Vector3(-.26,.02,0),Vector3(-.375,.112,.047),.055,Color("a9d25c"))
	return _piece(_site,"Sprig%d" % i,geo)

func _make_bird(index: int) -> Node3D:
	var young := index >= 2
	var bird := Node3D.new()
	bird.name = ("Chick" if young else "Parent") + str(index%2)
	_site.add_child(bird)
	var gull := Gull.new()
	gull.name = "Wings"
	gull.instance_id = "grove/wild/%d" % index
	gull.plumage = "cream" if young else "silver"
	bird.add_child(gull)
	gull.set_process(false)
	gull.transform = Transform3D.IDENTITY
	for part: MeshInstance3D in gull.get_children():
		part.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var plumage := Color("ffdfa4") if young else Color("fffbf0")
	var geo := Geometry.new()
	geo._dome(Vector3(0,.008,.008),Vector3(.101,.099,.17),plumage,0,0,10)
	geo._dome(Vector3(0,.064,.085),Vector3(.083,.09,.092),plumage)
	for side in [-1,1]:
		geo._dome(Vector3(side*.039,-.087,.048),Vector3(.027,.025,.044),Color("eb8731"),0,0,7)
	_piece(bird,"Breast",geo)
	var head := Geometry.new()
	head._dome(Vector3.ZERO,Vector3.ONE*(.111 if young else .096),plumage,0,0,12)
	var gold := Color("f59a28")
	head._tube([Vector3(0,-.021,.056), Vector3(0,-.019,.115), Vector3(0,-.03,.172)],[.037,.03,.009],gold,7)
	for side in [-1,1]:
		var eye := Vector3(side*.066,.011,.065)*(1.15 if young else 1.0)
		head._dome(eye,Vector3.ONE*.017,Color("222233"))
		head._dome(eye+Vector3(side*.005,.006,.013),Vector3.ONE*.005,Color.WHITE,0,0,5)
	_piece(bird,"Head",head).position = Vector3(0,.109,.123)
	return bird

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_time += delta
	_sample()

func _sample() -> void:
	if not settled or _time == DURATION:
		for i in _layers.size():
			var u := smoothstep(0.0,.64,_time-3.09-i*.588)
			var ring := _layers[i]
			ring.visible = u > .001
			ring.scale = Vector3.ONE * (.68+.32*u)
			ring.position.y = (1.0-u)*.082
			ring.rotation.y = (1.0-u)*.32
		settled = _time >= DURATION-.00001
	var daylight := hour >= 6.0 and hour < 18.0
	for i in _birds.size():
		if _birds[i].visible: _pose(i, daylight)

func _pose(i: int, daylight: bool) -> void:
	var bird := _birds[i]
	var young := i >= 2
	var side := 1.0 if i%2==0 else -1.0
	var size := (.81 if _stage == 5 else .55 + .031*_age) if young else (1.47 if i==0 else 1.36)
	var arrival := 2.6 + i*.97
	var drop := arrival+.48
	var rest := Vector3(side*.124,.236,.082) if young else Vector3(side*.401,.434,-.146)
	var pos := rest
	var yaw := -side*(.15 if young else .86)
	var phase := _time*2.7 + i*1.75
	var dip := 0.0
	var bank := 0.0
	var lift := 0.0
	if not settled:
		# Ease into the branch along two separate arcs. Raise the perch
		# by the thickness of each new layer during the time lapse.
		var u := clampf(_time/arrival,0.0,1.0)
		var approach := pow(1.0-u,1.45)
		var route := Vector3(7.8,1.65,.56) if i==0 else Vector3(-4.4,2.28,7.1)
		pos += route*approach + Vector3(0,.25,.68)*sin(PI*u)
		pos.y -= .27*(1.0-smoothstep(3.1,7.78,_time))
		yaw = lerp_angle(atan2(-route.x,-route.z),yaw,smoothstep(.55,1.0,u))
		lift = 1.0-smoothstep(arrival-.32,arrival+.17,_time)
		bank = side*.2*sin(PI*u)
		dip = smoothstep(drop-.36,drop,_time)*(1.0-smoothstep(drop,drop+.44,_time))
		if _time > drop+.46:
			dip = pow(maxf(0.0,sin((_time-drop-.46)*5.0)),3.0)*(1.0-smoothstep(7.5,8.0,_time))
	elif daylight:
		# Alternating short circuits to the open side of the fork.
		var offset := [11.0,25.0,2.0,18.0][i] as float
		var cycle := fposmod(_time-DURATION-offset,34.0)
		if cycle < 5.8 and (not young or _stage == 5):
			var u := cycle/5.8
			var angle := TAU*smoothstep(0.0,1.0,u)
			lift = smoothstep(0.0,.36,sin(PI*u))
			var path := Vector3(1.0-cos(angle),0.0,sin(angle))
			pos += path.rotated(Vector3.UP,-.62)*1.16 + Vector3.UP*sin(PI*u)*1.45
			yaw = lerp_angle(yaw,angle-.62,lift)
			bank = -.24*lift
	elif not young:
		pos.y -= .028
		dip = .42
	if _stage == 4 and young and _age>=6 and daylight:
		lift = .61*pow(maxf(0.0,sin(phase*.51)),4)
		pos.y += .051*lift
	if young: pos.y += (size-.55)*.14
	pos.y += .008*sin(phase)*(1.0-lift)
	bird.transform = Transform3D((Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,bank)*Basis(Vector3.RIGHT,dip*.47)).scaled(Vector3.ONE*size),pos)
	var head := bird.get_node("Head") as Node3D
	head.rotation.x = dip*.63 + (.028*sin(phase) if daylight else .18)
	head.rotation.y = (.33*sin(phase*.57)*(1.0-lift)*(1.0-dip)) if daylight else side*1.37
	var wings := bird.get_node("Wings") as Gull
	for w in [1,2]:
		var sign_x := 1.0 if w==1 else -1.0
		var wing := wings.get_child(w) as Node3D
		var frame: Transform3D = wings.wing_rest[w]
		var beat := sin(_time*(17.5 if young else 13.3)+i)*.61*lift-.12
		wing.basis = Basis(Vector3.UP,sign_x*(1.0-lift)*1.58)*Basis(Vector3.BACK,sign_x*beat)*frame.basis.scaled_local(Vector3(.55+.45*lift,1,1))
	if not young:
		var stick := _sticks[i]
		var release := smoothstep(drop,drop+.25,_time)
		var beak := bird.transform*head.transform*Vector3(0,-.022,.153)
		stick.position = beak.lerp(Vector3(0,.084+i*.048,side*.13),release)
		stick.rotation.y = lerp_angle(yaw,-.22+1.28*i,release)
