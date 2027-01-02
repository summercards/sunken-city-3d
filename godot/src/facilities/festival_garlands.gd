extends Node3D
## Garlands share Paradise's local frame. No collision, new interaction target,
## save slot or gameplay clock. Keep the rear platform clear for the meal.
const Garden := preload("res://src/facilities/grove_view.gd")
const Deck := preload("res://src/facilities/grove_deck.gd")
const Rail := preload("res://src/facilities/grove_trellis.gd")
const Paint := preload("res://src/facilities/grove_foliage.gdshader")
const HUES := {
	"spring":[Color("ff3623"),Color("ffb136"),Color("ff767d")],
	"summer":[Color("30eadd"),Color("72bbff"),Color("f7a1ff")],
	"autumn":[Color("ffad25"),Color("ff6324"),Color("ffdc67")],
	"winter":[Color("ffdd87"),Color("9ad9ff"),Color("e92124")]
}
var _cloth := MeshInstance3D.new()
var _art := ShaderMaterial.new()
var _lights: Array[OmniLight3D] = []
var _season := ""
var _tier := -1
var _step := 0
var _seconds := 0.0

func configure(roof: Node3D) -> void:
	name = "FestivalGarlands"
	if get_parent()==null: roof.add_child(self)
	transform = roof.get_node("Models").transform.translated_local(Vector3.UP*10.2)
	_art.shader = Paint
	_cloth.name = "Lanterns"
	_cloth.material_override = _art
	_cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cloth.extra_cull_margin = .19
	_cloth.visibility_range_end = 163.
	add_child(_cloth)
	hide()
	set_process(false)

func sync(season: String, tier: int, step: int, hour: float) -> void:
	var active := tier>0 and HUES.has(season)
	visible = active
	set_process(active)
	if not active:
		if _tier>0:
			_cloth.mesh = null
			for lamp in _lights: lamp.hide()
		_tier = tier
		return
	if tier!=_tier or step!=_step or season!=_season:
		_tier = tier
		_step = step
		_season = season
		var g := Garland.new()
		g.arrange(season, HUES[season], tier, step)
		_cloth.mesh = g.bake()
		_relight(g.lanterns)
	var dusk := maxf(1.-smoothstep(5.12,7.1,hour),smoothstep(16.68,19.18,hour))
	_art.set_shader_parameter("dusk",.11+.93*dusk)
	for light in _lights:
		light.light_energy = dusk*(1.14 if _step==3 else .53)*(1.42 if _tier<6 else 1.0)

func _process(delta: float) -> void:
	_seconds += delta
	_art.set_shader_parameter("seconds",_seconds)

func _relight(anchors: PackedVector3Array) -> void:
	# A handful of broad pools of reflected light for the deck and crown.
	# All other light sources are small emissive bulbs in the same mesh.
	while _lights.size()<anchors.size():
		var pool := OmniLight3D.new()
		pool.omni_range = 7.5
		pool.omni_attenuation = 1.23
		pool.distance_fade_enabled = true
		pool.distance_fade_begin = 79.
		pool.distance_fade_length = 25.
		add_child(pool)
		_lights.append(pool)
	for i in _lights.size():
		var light := _lights[i]
		light.visible = i<anchors.size()
		if not light.visible: continue
		light.position = anchors[i]
		var tint: Color = HUES[_season][i%2]
		light.light_color = tint.lerp(Color("fff0cf"),.43)
		light.omni_range = 10.3 if light.position.y>5 else 7.4

func camera_eye(tier: int = 6) -> Vector3:
	match tier:
		1: return to_global(Vector3(-13.,6.7,14.))
		2,3: return to_global(Deck.pose()*Vector3(-14.,4.42,24.7))
		4: return to_global(Vector3(-10.,9.6,34.5))
		5: return to_global(Vector3(-12.8,11.2,42.7))
	return to_global(Vector3(-13.4,15.7,50.2))

func camera_target(tier: int = 6) -> Vector3:
	match tier:
		1: return to_global(Vector3(-10.,1.79,.89))
		2,3: return to_global(Deck.pose()*Vector3(-7.96,-.51,8.88))
		4: return to_global(Vector3(-.81,3.62,1.67))
		5: return to_global(Vector3(-.96,2.62,1.8))
	return to_global(Vector3(-.67,4.18,.24))

class Garland extends "res://src/facilities/grove_geometry.gd":
	const CREAM := Color("fff3c2")
	const BRASS := Color("ec9b38")
	const TWINE := Color("9b5531")
	const SPRUCE := Color("166c52")
	var kind := ""
	var dye: Array
	var pass_no := 1

	func _cord(a: Vector3, b: Vector3, size := .022, shade := TWINE) -> void:
		_tube([a,b],[size,size],shade,5)

	# Folded pennants have a stiff seam at the wire and a wind-driven tip.
	func _triangle(a:Vector3,b:Vector3,tip:Vector3,shade:Color,glow:float,flutter:=.44) -> void:
		var k := v.size()
		var normal := (tip-a).cross(b-a).normalized()
		for p: Vector3 in [a,b,tip]:
			v.append(p)
			n.append(normal)
			c.append(shade.srgb_to_linear())
			uv.append(Vector2(flutter if p==tip else .05,glow))
		ix.append_array([k,k+1,k+2])

	func _star(at:Vector3, r:float, tint: Color) -> void:
		for i in 5:
			var axis := UP.rotated(Vector3.BACK,i*TAU/5)
			var edge := Vector3.BACK.cross(axis)*r*.365
			var k := at+Vector3.BACK*.17*r
			_triangle(k,k+edge-UP*.014,at+axis*r,tint,1.35,.17)
			_triangle(k-edge,k,at+axis*r,CREAM,1.09,.17)
		_dome(at,Vector3.ONE*r*.385,tint,0,1.38,6)

	func _lantern_paper(p:Vector3, r:float) -> void:
		_dome(p,Vector3(1,1.11,1)*r,dye[0],0,1.38,10)
		for side: float in [-1.,1.]:
			_dome(p+UP*r*.91*side,Vector3(.605,.161,.605)*r,dye[1],0,.81,7)
		for j in 3:
			var d := _dir(.69+.88*j)
			_tube([p+UP*r*.922+d*r*.47,p+d*r*1.026,p-UP*r*.922+d*r*.47],
				[r*.039,r*.041,r*.039],BRASS,4)
		var knot := p-UP*r*1.36
		_cord(p-UP*r,knot,.026,BRASS)
		_dome(knot,Vector3.ONE*(r*.16),CREAM,0,.79,6)
		_tube([knot,knot-UP*r*.57],[r*.102,r*.228],dye[0],6)

	func _bell(p:Vector3, r:float, tint: Color) -> void:
		_dome(p,Vector3(1,.759,1)*r,tint,0,1.13,9)
		_dome(p-UP*r*.309,Vector3(1.033,.177,1.033)*r,CREAM,0,1.47,9)
		for i in 5:
			var start := p+_dir(i*TAU/5)*r*.56-UP*r*.397
			var tip := start+Vector3(.143,-1.39-.47*cos(i*3.45),0)*r
			var k := v.size()
			_tube([start,start.lerp(tip,.53)-Vector3.RIGHT*r*.242,tip],
				[r*.052,r*.044,r*.021],tint,4)
			for j in range(k,v.size()): uv[j]=Vector2(.59,1.07)
			_dome(tip,Vector3.ONE*(r*.085),tint,.6,1.94,5)

	func _sunflower(p:Vector3, r:float) -> void:
		for i in 9:
			var dir := UP.rotated(Vector3.BACK,i*TAU/9)
			_dome(p+dir*r*.59,Vector3(.33,.33,.21)*r,dye[i%2],0,.86,6)
		_dome(p+Vector3.BACK*r*.108,Vector3(.499,.499,.312)*r,Color("995324"),0,.53,8)
		for i in 6:
			var dot := UP.rotated(Vector3.BACK,i*TAU/6)*.272
			_dome(p+(dot+Vector3.BACK*.389)*r,Vector3.ONE*.079*r,CREAM,0,1.1,5)

	func _drop(at:Vector3, size:float, index:int) -> void:
		var center := at-UP*size*1.54
		_cord(at,center,size*.069,BRASS)
		match kind:
			"spring": _lantern_paper(center,size)
			"summer": _bell(center,size,dye[index%3])
			"autumn": _sunflower(center,size)
			"winter": _star(center,size*1.26,dye[index%2])

	func _pennant(p:Vector3,axis:Vector3,r:float,index:int) -> void:
		var half := axis*r
		var point := p-UP*r*1.94+Vector3(.036,0,.087)
		var color: Color = dye[index%3]
		_triangle(p-half,p+half,point,color,.37)
		_triangle(p-half,p+half,p-UP*r*.38+Vector3.BACK*.035,CREAM,.52)

	func _festoon(a: Vector3,b: Vector3,sag:float,spacing:float,size:float) -> void:
		var count := maxi(2,roundi(a.distance_to(b)/spacing))
		var points: Array[Vector3] = [a]
		var widths: Array[float] = [.021]
		var axis := (b-a).normalized()
		for i in range(1,2*count+1):
			var t := i/(2.*count)
			var p := a.lerp(b,t)-UP*sag*sin(t*PI)
			points.append(p)
			widths.append(.021)
			if i%2==0:
				_dome(p,Vector3.ONE*size*.26,CREAM,0,1.89 if pass_no>1 else .53,6)
				continue
			if pass_no==1 and i%4==1: continue
			if kind=="winter":
				for j in 3:
					var reach := axis*(j-1)*size*.61
					_dome(p+reach,Vector3(1,.75,.66)*size*.64,SPRUCE,.14,.16,6)
					_dome(p+reach+UP*size*.33,Vector3(.7,.41,.52)*size*.58,CREAM,.13,.09,6)
			elif kind=="autumn":
				for side: float in [-1.,1.]:
					_leaf(p,p+side*axis*size*1.12+UP*size*.516,size*.33,Color("98a632"),.48)
			if i%4==1 and pass_no==3:
				_drop(p,size,i)
			elif kind=="winter":
				var tip := p-UP*size*(1.037+.68*absf(cos(i*2.12)))
				_cord(p,tip,.017,CREAM)
				_dome(tip,Vector3(.077,.133,.077),dye[1],.11,1.37,6)
			elif kind=="spring" and pass_no>1:
				_dome(p-UP*size*.405,Vector3.ONE*size*.419,dye[1],0,1.34,6)
			else:
				_pennant(p,axis,size*1.01,i)
		_tube(points,widths,BRASS if kind=="spring" else TWINE,4)

	func _rim(degrees:float, height:float, radius := 21.04) -> Vector3:
		return Deck.CENTER+Vector3(0,height,radius).rotated(UP,deg_to_rad(degrees))

	func _roof() -> void:
		# House_Roof_301 uses the same yaw as GroveGeometry.beds().
		var center := Vector3(-11.2834,3.127,-3.049)
		var left := center+Vector3(-3.92,.089,2.846).rotated(UP,.12217)
		var right := center+Vector3(3.92,.089,2.846).rotated(UP,.12217)
		var middle := left.lerp(right,.50)
		_festoon(left,middle,.287,.652,.243)
		_festoon(middle,right,.287,.652,.243)
		lanterns.append(middle+Vector3(0,-.723,.713))
		# Two deck corners frame the sea view while the entrance remains open.
		for side: float in [-1.,1.]:
			var corner := _rim(side*56.25,.93)
			var pin := corner+UP*2.26
			_cord(corner-UP*.91,pin,.064)
			_dome(pin,Vector3.ONE*.141,CREAM,0,1.44)
			var banner := pin-Vector3.RIGHT*side*.563
			_cord(pin,banner,.033,BRASS)
			_drop(banner,.394,2 if side<0 else 1)
			_festoon(pin,_rim(side*67.5,1.02),.48,1.06,.234)
			if pass_no>=2:
				var peg := _rim(side*45.,.91)
				_festoon(pin,peg,.795,.91,.285)
		if pass_no==3:
			_festoon(Vector3(6.65,3.29,.863),Vector3(10.21,3.442,.936),.266,.747,.202)
			_festoon(Vector3(10.21,3.442,.936),Vector3(13.782,3.31,.78),.266,.747,.202)

	func _stairs() -> void:
		# The cord runs just outboard of the blue-star vine. Its lowest point
		# on the last flight stays clear of the sea and the landing.
		var last := Vector3(Rail.WEST,Deck.TOP+1.09,Rail.OUT+.286)
		for p: Vector3 in [Vector3(-14.8,Deck.TOP,0),Vector3(-12,Deck.MID,0),
				Vector3(-5.2,Deck.MID,0),Vector3(Rail.END,Deck.LOW,0)]:
			var point := Vector3(p.x,p.y+1.09,Rail.OUT+.286)
			_cord(point,point-Vector3(0,.414,.241),.042)
			_festoon(last,point,.14,.84,.178)
			_dome(point,Vector3.ONE*.116,dye[1],0,1.43,6)
			last=point
		lanterns.append(Vector3(-7.86,Deck.MID+.98,Rail.OUT-.51))

	func _refuge() -> void:
		# Highlight the lip of the cat shelter. No posts or cords across its door.
		var edge := Vector3(-9.1,Deck.MID+1.46,8.88)
		_festoon(edge-Vector3.RIGHT*1.55,edge+Vector3.RIGHT*1.55,.095,.489,.127)
		for side: float in [-1.,1.]:
			_drop(edge+Vector3.RIGHT*side*1.411,.146,1)
		var left := Vector3(-2.34,Deck.LOW+1.2,7.39)
		var right := Vector3(2.64,Deck.LOW+1.2,7.39)
		for hold:Vector3 in [left,right]:
			_cord(hold-UP*.82,hold,.046)
		_festoon(left,right,.16,.64,.165)

	func _low_boughs(tier:int) -> void:
		var height := 3.9 if tier==4 else (5.37 if tier==5 else 6.83)
		var low := Garden.ROOT+Vector3(.11,height,.52)
		for side:float in [-1.,1.]:
			var hook := Vector3(-7.23 if side<0 else 6.79,3.42,.73)
			_festoon(hook,low,.69 if tier==4 else 1.041,1.25,.297)
		lanterns.append(low+Vector3(-1.221,-.69,1.22))

	func _front() -> void:
		# Stop short of both stairways, with a post on each end of the cord.
		var start := -26.25
		var spacing := 7.5
		var a := _rim(start,1.44)
		_cord(a-UP*.78,a,.051)
		for j in range(1,8):
			var angle := start+j*spacing
			var b := _rim(angle,1.44)
			_cord(b-UP*.78,b,.051)
			_festoon(a,b,.309,.736,.231)
			a = b
			if j<5: continue
			var end := _rim(angle,.07,21.53)
			var begin := _rim(angle-spacing,.07,21.53)
			_festoon(begin,end,.46,.983,.227)
			_cord(end,_rim(angle,.07),.035)
			if j==5: _cord(begin,_rim(angle-spacing,.07),.035)
			if pass_no==3:
				_cord(end,end-UP*1.63)
				for k in 5:
					_dome(end-UP*(.061+k*.388),Vector3.ONE*.079,dye[k%2],0,1.37,6)
				_drop(end-UP*1.638,.237,j)
		lanterns.append(_rim(15.,-1.4,22.4))

	func _crown() -> void:
		# Two soft curves cross the seaward face of the mature crown, each
		# supported at the ends by the lateral forks. Keep the nests open.
		for side:float in [-1.,1.]:
			var outer := Garden.ROOT+Vector3(side*8.27,8.291,2.39)
			var lower := Garden.ROOT+Vector3(side*3.704,6.662,7.913)
			var front := Garden.ROOT+Vector3(0,7.234,8.631)
			_cord(outer,outer-Vector3.RIGHT*side*2.37,.044)
			_cord(lower,lower-Vector3.BACK*2.92,.045)
			_festoon(outer,lower,.91,1.174,.336)
			_festoon(lower,front,.722,1.12,.312)
			if pass_no>=2:
				var high := Garden.ROOT+Vector3(side*6.989,11.689,2.039)
				var middle := Garden.ROOT+Vector3(0,11.37,7.08)
				_cord(high,high-Vector3.RIGHT*side*2.66,.036)
				_cord(middle,middle-Vector3.BACK*2.72,.039)
				_festoon(high,middle,1.274,.923,.338)
		lanterns.append(Garden.ROOT+Vector3(-4.7,9.181,7.974))
		lanterns.append(Garden.ROOT+Vector3(4.4,9.869,7.739))
		if pass_no<3: return
		var top := Garden.ROOT+Vector3(-.14,15.708,.09)
		_cord(top-UP*2.49,top,.083,BRASS)
		match kind:
			"spring": _lantern_paper(top,.806)
			"summer": _bell(top,.913,dye[0])
			"autumn": _sunflower(top,1.024)
			"winter": _star(top,1.254,dye[0])
		for side:float in [-1.,1.]:
			var corner := _rim(side*56.25,3.19)
			var bough := Garden.ROOT+Vector3(7.12*side,7.513,3.017)
			_festoon(corner,bough,1.21,1.025,.358)

	func arrange(season: String, colors: Array, tier:int, step:int) -> void:
		kind = season
		dye = colors
		pass_no = step
		rng.seed = 48301
		_roof()
		if tier>=2:
			var first := v.size()
			var lights := lanterns.size()
			var shore := Deck.pose()
			_stairs()
			if tier>=3: _refuge()
			for i in range(first,v.size()):
				v[i] = shore * v[i]
				n[i] = shore.basis * n[i]
			for i in range(lights,lanterns.size()):
				lanterns[i] = shore * lanterns[i]
		if tier>=4: _low_boughs(tier)
		if tier>=5: _front()
		if tier>=6: _crown()
