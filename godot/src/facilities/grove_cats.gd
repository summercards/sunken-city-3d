extends Node3D
## Two castaways share a moving raft and a sheltered berth in GroveView space.
## Their route is on the two terraces, with no new navigation or save owner.
const Geometry := preload("res://src/facilities/grove_geometry.gd")
const DURATION := 10.5
const BED := Vector3(-9.1,-1.58,8.12)
const SEA := -3.34
const PIER := -3.12
const CREAM := Color("fff4d9")
const PINE := Color("a1663c")
const ROPE := Color("efd09c")
const DARK := Color("372c30")
const QUILT_TOP := .202
var hour := 10.0
var settled := false
var _days := 0
var _quilt: MeshInstance3D
var _patch: MeshInstance3D
var _time := 0.0
var _raft: Node3D
var _cats: Array[Node3D] = []
var _paint := StandardMaterial3D.new()

func _init() -> void:
	hide()

func _ready() -> void:
	set_process(visible)

## The cloth belongs to the shelter, so its age follows the cats even after
## the next birds arrive. Reapplying a save must also put the bare beds back.
func observe(life: Dictionary) -> void:
	_days = maxi(0,int(life.get("cat_days",0)))
	if visible and not _cats.is_empty(): _pose()

func display(stage: int, animate: bool) -> void:
	visible = stage >= 2
	set_process(visible)
	if not visible:
		settled = false
		return
	if _cats.is_empty():
		_paint.vertex_color_use_as_albedo = true
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint.roughness = .9
		_shelter()
		_raft = _make_raft()
		for i in 2: _cats.append(_kitten(i))
	_time = 0.0 if animate and stage == 2 else DURATION
	_pose()

func settle() -> void:
	if visible and not settled:
		_time = DURATION
		_pose()

func center() -> Vector3:
	if _cats.is_empty(): return BED
	return (_cats[0].position+_cats[1].position)*.5+Vector3.UP*.34

func shot_target() -> Vector3:
	return transform * (center() - Vector3.UP*.055)

func shot_eye() -> Vector3:
	var pan := smoothstep(1.15,4.48,_time)
	var step := smoothstep(7.09,9.49,_time)
	var moving := Vector3(-1.93*cos(pan*1.36),1.18+.93*pan,4.32*sin(pan*1.73-.5))
	return transform * (center()+moving.lerp(Vector3(.28,.51,2.49),step))

func _piece(parent: Node3D, id: String, geo: Geometry) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = id
	mesh.mesh = geo.bake()
	mesh.material_override = _paint
	parent.add_child(mesh)
	return mesh

func _beam(g: Geometry, a: Vector3, b: Vector3, r: float, color: Color, sides := 8) -> void:
	g._tube([a,b],[r,r],color,sides)
	g._dome(a,Vector3.ONE*r,color,0,0,sides)
	g._dome(b,Vector3.ONE*r,color,0,0,sides)

func _shelter() -> void:
	var g := Geometry.new()
	var awning := Color("5aafa8")
	for x in [-1.3,1.3]:
		for z in [-.52,.52]:
			var post := Vector3(x,0,z)
			_beam(g,post,post+Vector3.UP*1.12,.052,PINE)
			for i in 3:
				_beam(g,post+Vector3.UP*(.12+i*.035),post+Vector3.UP*(.13+i*.035),.061,ROPE)
		_beam(g,Vector3(x,1.09,.55),Vector3(x,1.09,-.55),.06,PINE)
	for i in 11:
		var a := Vector3(-1.25+i*.25,1.13,-.54)
		var b := a + Vector3(0,.022,.54)
		var c := a + Vector3(0,-.09,1.13)
		var shade := awning if i%2==0 else CREAM
		g._tube([a,b,c],[.155,.154,.147],shade,10)
		g._dome(c,Vector3(.144,.182,.061),shade,0,0,10)
	for j in 5:
		_beam(g,Vector3(-1.31,.13+.19*j,-.57),Vector3(1.31,.13+.19*j,-.57),.11,PINE.lightened(.10*j))
	for i in 2:
		var place := Vector3(-.51+i*1.02,0,0)
		var pillow := Color("ed8c69") if i==0 else Color("59aaa7")
		g._dome(place+Vector3.UP*.076,Vector3(.48,.076,.508),pillow,0,0,16)
		for j in 18:
			var a := g._dir(j*TAU/18.0)
			var b := g._dir((j+1)*TAU/18.0)
			var height := .094-.035*a.z
			var edge := place+Vector3.UP*height
			g._tube([edge+a*.44,edge+b*.44],[.062,.062],ROPE if j%3==0 else pillow.lightened(.23),7)
	_piece(self,"Shelter",g).position = BED
	_sew_quilt()

func _sew_quilt() -> void:
	# A single cloth bridges the two cushions and folds over their front edge.
	var g := Geometry.new()
	var sea := Color("388cb0")
	var binding := Color("7fd4dc")
	var fold := [Vector2(-.43,QUILT_TOP),Vector2(.43,QUILT_TOP),Vector2(.518,.190),
		Vector2(.551,.153),Vector2(.555,.048),Vector2(.563,.022)]
	const COUNT := 32
	for j in fold.size():
		var point: Vector2 = fold[j]
		var along: Vector2 = fold[mini(j+1,fold.size()-1)] - fold[maxi(0,j-1)]
		var tint := binding if j==0 or j>=4 else sea
		for i in COUNT+1:
			var x := float(i)*2/COUNT-1
			var ripple := .009*sin(17*x)*smoothstep(.12,.35,absf(x))
			var low := .082*smoothstep(.80,1.0,absf(x))
			g.v.append(Vector3(x,point.y-low*clampf(point.y/.16,0,1)+ripple,point.x+ripple))
			g.n.append(Vector3(.36*x*low/.082,along.x,-along.y).normalized())
			g.c.append((binding if i==0 or i==COUNT else tint).srgb_to_linear())
			g.uv.append(Vector2.ZERO)
			if i==0 or j==0: continue
			var last := g.v.size()-1
			var first := last-COUNT-2
			g.ix.append_array([first,first+1,last,first,last,last-1])
	for j in 20:
		var x := -.92+j*.094
		if absf(x)<.16: continue
		var edge := Vector3(x,.083+.008*sin(17*x),.557+.009*sin(17*x))
		g._tube([edge,edge+Vector3(.045,.005,.004)],[.006,.006],CREAM,5)
	_quilt = _piece(self,"BlueQuilt",g)
	_quilt.position = BED
	g = Geometry.new()
	var mark := Vector3(0,.111,.556)
	g._dome(mark,Vector3(.161,.089,.015),Color("fff3d2"),0,0,16)
	var ink := Color("df7040")
	g._dome(mark+Vector3(0,-.02,.015),Vector3(.044,.028,.006),ink)
	for x in [-.052,-.018,.018,.052]:
		var toe := Vector3(x,.046-absf(x)*.55,.015)
		g._dome(mark+toe,Vector3(.014,.018,.005),ink)
	_patch = _piece(self,"PawPatch",g)
	_patch.position = BED

func _make_raft() -> Node3D:
	var g := Geometry.new()
	for i in 8:
		var x := -.84+i*.24
		var extent := .70+.04*cos(2.0*i)
		_beam(g,Vector3(x,.025,-extent),Vector3(x,.025,extent),.126,PINE.lightened(.07*(i%3)),9)
		for z in [-.57,.57]:
			for j in 2:
				var a := Vector3(x-.12,.07,z+.042*j)
				g._tube([a,a+Vector3(.065,.083,0),a+Vector3(.175,.083,0),a+Vector3(.24,0,0)],
					[.018,.021,.021,.018],ROPE,6)
	for z in [-.57,.57]:
		_beam(g,Vector3(-.94,-.055,z),Vector3(.94,-.055,z),.112,PINE.darkened(.18))
	return _piece(self,"Driftwood",g)

func _kitten(i: int) -> Node3D:
	var cat := Node3D.new()
	cat.name = "Ginger" if i==0 else "Pebble"
	add_child(cat)
	var fur := Color("f5a442") if i==0 else Color("65758a")
	var stripe := Color("c26530") if i==0 else Color("374555")
	var blush := Color("ef9787")
	var g := Geometry.new()
	g._dome(Vector3(0,.237,-.025),Vector3(.164,.178,.272),fur,0,0,12)
	g._dome(Vector3(0,.262,.119),Vector3(.148,.172,.151),CREAM,0,0,12)
	for n in 3:
		g._dome(Vector3(0,.315-.01*n,-.087-n*.052),Vector3(.129-.01*n,.097-n*.01,.019),stripe)
	_piece(cat,"Body",g)
	var head := Node3D.new()
	head.name = "Head"
	cat.add_child(head)
	g = Geometry.new()
	g._dome(Vector3.ZERO,Vector3(.225,.19,.194),fur,0,0,16)
	for sign_x in [-1.0,1.0]:
		var ear := Vector3(.145*sign_x,.224,-.012)
		g._tube([Vector3(.118*sign_x,.098,-.023),ear,ear+Vector3(.013*sign_x,.042,0)],[.095,.042,.009],fur,8)
		g._tube([Vector3(.132*sign_x,.118,.038),ear+Vector3(0,.008,.028)],[.056,.008],blush,6)
		g._dome(Vector3(.049*sign_x,-.067,.159),Vector3(.087,.079,.057),CREAM,0,0,10)
		for k in 3:
			var a := Vector3(.088*sign_x,-.054-.021*k,.196)
			g._tube([a,a+Vector3(.162*sign_x,.038-.033*k,-.024)],[.004,.0015],DARK,5)
	for x in [-1,0,1]:
		g._tube([Vector3(x*.046,.176,.046),Vector3(x*.042,.148,.12),Vector3(x*.039,.097,.166)],
			[.019,.018,.004],stripe,6)
	g._dome(Vector3(0,-.043,.215),Vector3(.029,.019,.018),Color("ba6160"))
	g._dome(Vector3(0,-.105,.191),Vector3(.018,.012,.009),DARK)
	_piece(head,"Face",g)
	g = Geometry.new()
	for side in [-1.0,1.0]:
		g._dome(Vector3(.094*side,0,.174),Vector3(.035,.045,.024),DARK,0,0,10)
		g._dome(Vector3(.094*side+.011,.014,.196),Vector3.ONE*.012,Color.WHITE)
	_piece(head,"Eyes",g)
	g = Geometry.new()
	for side in [-1.0,1.0]:
		g._tube([Vector3(.056*side,.002,.19),Vector3(.094*side,-.012,.177),
			Vector3(.134*side,.002,.157)],[.005,.009,.005],DARK,6)
	_piece(head,"ClosedEyes",g)
	g = Geometry.new()
	var points := [Vector3.ZERO,Vector3(0,.063,-.138),Vector3(.021,.163,-.21),Vector3(.092,.264,-.214),Vector3(.16,.284,-.166)]
	for n in 4:
		_beam(g,points[n],points[n+1],.043 if n<3 else .039,CREAM if n==3 else (fur if n%2==0 else stripe))
	_piece(cat,"Tail",g).position = Vector3(0,.25,-.225)
	for k in 4:
		g = Geometry.new()
		g._tube([Vector3.ZERO,Vector3.DOWN*.16],[.059,.041],fur)
		g._dome(Vector3(0,-.158,.017),Vector3(.055,.042,.079),CREAM)
		_piece(cat,"Paw%d"%k,g)
	return cat

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_time += delta
	_pose()

func _pose() -> void:
	settled = _time >= DURATION
	_quilt.visible = _days>=1
	_patch.visible = _days>=2
	_raft.visible = not settled
	if not settled:
		var approach := pow(1.0-clampf(_time/3.36,0,1),1.45)
		var ebb := smoothstep(4.7,DURATION,_time)
		_raft.position = Vector3(1.2+2*approach+ebb*5.2,SEA+.027*sin(_time*4),12.25+approach*6.6+ebb*8.5)
		_raft.rotation = Vector3(.027*sin(_time*3.9),-.06*approach+.47*ebb,.023*cos(_time*3.8))
	for i in 2: _pose_cat(i)

func _pose_cat(i: int) -> void:
	var cat := _cats[i]
	var side := -1.0 if i==0 else 1.0
	var t := _time-3.35-.55*i
	var jump := clampf(t/.66,0,1)
	var hop := sin(jump*PI)
	var run := clampf((t-.66)/4.60,0,1)
	var rest := smoothstep(.92,1.0,run)
	var start := _raft.transform*Vector3(side*.39,.16,-.11)
	var landing := Vector3(1.2+side*.39,PIER,10.88)
	var p := start.lerp(landing,jump)+Vector3.UP*.54*hop
	var yaw := PI+(.43+.08*side)*(1.0-smoothstep(-1.2,0,t))
	var step := 0.0
	var pitch := 0.0
	if t>=.66:
		var target := BED+Vector3(.51*side,.148,0)
		p.x = lerpf(landing.x,target.x,smoothstep(.0,.92,run))
		p.z = lerpf(landing.z,9.97+.23*side,smoothstep(0,.25,run))
		p.z = lerpf(p.z,target.z,smoothstep(.77,1.0,run))
		var stairs := clampf((-p.x-2.4)/2.8,0.0,1.0)
		p.y = lerpf(PIER,BED.y,stairs)+.048*sin(stairs*PI)+.148*smoothstep(.88,.99,run)
		yaw = lerp_angle(PI,-PI*.5,smoothstep(.0,.16,run))
		yaw = lerp_angle(yaw,PI,smoothstep(.74,.89,run))
		yaw = lerp_angle(yaw,-side*.23,rest)
		step = smoothstep(.0,.06,run)*(1.0-rest)
		var climb := smoothstep(0.0,.14,stairs)*(1.0-smoothstep(.86,1.0,stairs))
		pitch = -.46*climb
		if run==1.0: p = target
	var phase := t*18.5+i*.4
	var nap := smoothstep(5.67,6.0,absf(hour-12.0)) if settled else 0.0
	var nuzzle := 0.0
	if settled and _days>0:
		p.y = BED.y+QUILT_TOP
		var distance := .414 if _days==1 else .33
		if _days>=2:
			# The orange kitten leans in first. Its friend answers a beat later.
			var beat := fposmod(_time-DURATION-.34*i,5.8)
			nuzzle = smoothstep(.55,1.47,beat)*(1-smoothstep(3.12,3.93,beat))*(1-nap)
			if _days>=3: distance -= .035*nap
		p.x = BED.x+side*distance
	var bob := absf(cos(phase))*.05*step+.008*sin(_time*2.9+i)
	cat.position = p
	cat.rotation = Vector3(pitch-.26*cos(jump*PI)*hop,yaw,0)
	var body := cat.get_node("Body") as Node3D
	body.position.y = bob-.115*nap
	var head := cat.get_node("Head") as Node3D
	var push := nuzzle*(.053+.006*sin(_time*5.1))
	if _days>=3: push += .023*nap
	head.position = Vector3(-side*push,.419+bob-.186*nap+side*.017*nuzzle,.198)
	var look := .35*sin(_time*1.17+2*i)*(1-step)
	if settled and _days==0: look += side*.57*smoothstep(.50,.89,cos(_time*1.4+i))
	head.rotation = Vector3(.04+.23*nap+.096*sin(_time*2.5+i)*(1-nap),
		lerpf(look,.19*side,nap+nuzzle),
		.10*cos(_time*1.7+i)*(1-nap)+side*(.13*nap+.19*nuzzle))
	var blink := pow(maxf(0.0,cos(_time*1.95+i*1.2)),50)
	var closed := maxf(nap,nuzzle)
	var eyes := head.get_node("Eyes") as Node3D
	eyes.scale.y = 1.0-.91*maxf(blink,closed)
	eyes.visible = closed<.78
	head.get_node("ClosedEyes").visible = not eyes.visible
	var tail := cat.get_node("Tail") as Node3D
	tail.position.y = .248+bob-.119*nap
	tail.rotation = Vector3(-1.13*nap,.68*sin(_time*2.93+i)*(.93-.7*nap),.35*side)
	for k in 4:
		var paw := cat.get_node("Paw%d"%k) as Node3D
		var swing := (1.0 if k in [0,3] else -1.0)*sin(phase)
		paw.position = Vector3(.096*(-1 if k%2==0 else 1),.20+maxf(swing,0)*.091*step+.06*hop,.127 if k<2 else -.163)
		paw.rotation.x = -.84*step*swing+(.64 if k<2 else -.52)*hop
		paw.scale.y = 1.0-.36*nap
		paw.position.y -= .072*nap
