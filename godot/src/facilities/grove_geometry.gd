extends RefCounted
## Builds a single colour-batched planting from the existing Plant Workshop's
## branch frames. UV encodes wind weight and luminous seed lanterns.
const Branch := preload("res://src/plant_authoring/geometry.gd")
const UP := Vector3.UP
const BARK := Color("895135")
const LEAVES := [Color("277359"),Color("409451"),Color("70b645"),Color("aed657")]
const FLOWERS := [Color("ff8781"),Color("ffbc53"),Color("ffeed3"),Color("fa628a"),Color("8cb4ff")]
var v := PackedVector3Array()
var n := PackedVector3Array()
var ix := PackedInt32Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var lanterns := PackedVector3Array()
var rng := RandomNumberGenerator.new()

func bake() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = ix
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return mesh

func _dir(a: float) -> Vector3:
	return Vector3(cos(a),0,sin(a))

func _tube(path: Array[Vector3], widths: Array[float], tint: Color, sides := 7) -> void:
	var old := v.size()
	Branch.append_tube(path,widths,sides,v,n,ix)
	var color := tint.srgb_to_linear()
	for i in range(old,v.size()):
		c.append(color)
		uv.append(Vector2.ZERO)

# A compressed, slightly uneven dome with a lighter sun-facing crown.
func _dome(at: Vector3, radius: Vector3, tint: Color, wind := 0.0, light := 0.0, sides := 8) -> void:
	var start := v.size()
	var col := tint.srgb_to_linear()
	var rows := 4 if sides >= 8 else 3
	for j in rows+1:
		var pitch := PI * (float(j)/rows - 0.5)
		for i in sides:
			var axis := _dir(TAU*(i + (j%2)*0.4)/sides)*cos(pitch) + UP*sin(pitch)
			var normal := (axis/radius).normalized()
			v.append(at + axis * radius * (rng.randf_range(.89,1.11) if wind > 0.0 else 1.0))
			n.append(normal)
			c.append(col * (0.83 + axis.y*.17))
			uv.append(Vector2(wind,light))
			if j == 0: continue
			var a := start + (j-1)*sides + i
			var b := start + (j-1)*sides + (i+1)%sides
			if j > 1: ix.append_array([a,b,a+sides])
			if j < rows: ix.append_array([b,b+sides,a+sides])

# Fold each leaf down its centre rib so the two halves catch different light.
func _leaf(base: Vector3, tip: Vector3, width: float, tint: Color, flex := 1.0) -> void:
	var axis := tip-base
	var side := axis.cross(UP).normalized()
	if side.is_zero_approx(): side = Vector3.RIGHT
	var normal := side.cross(axis).normalized()
	var middle := base + axis*.46
	var start := v.size()
	var col := tint.srgb_to_linear()
	for p: Vector3 in [base,middle-side*width,middle+normal*width*.49,middle+side*width,tip]:
		v.append(p)
		n.append((normal + (p-middle).dot(side)/width * side*.55).normalized())
		c.append(col * (.75 if p==base else 1.0))
		uv.append(Vector2(flex*(0.17 if p==base else 1.0),0))
	ix.append_array([start,start+1,start+2,start+2,start+1,start+4,start+2,start+4,start+3,start+3,start,start+2])

func _flower(at: Vector3, size: float, tint: Color) -> void:
	for j in 5:
		var dir := _dir(TAU*j/5.0)
		_leaf(at,at+(dir+UP*.52)*size,size*.39,tint,.32)
	_dome(at+UP*size*.28,Vector3.ONE*size*.33,Color("ffce4f"),.2,0,5)

func _spray(at: Vector3, r: float, green: int, flowers: int = 0) -> void:
	_dome(at, Vector3(1,.71,.92)*r,LEAVES[green],.35)
	for i in 25:
		var dir := _dir(i*2.4)
		var pitch := rng.randf_range(-.55,1.34)
		var radial := dir*cos(pitch)+UP*.72*sin(pitch)
		var start := at+radial*r*.76
		var tint: Color = LEAVES[clampi(green + (1 if pitch > .28 else 0),0,3)]
		_leaf(start,start+(dir+UP*rng.randf_range(-.45,.9))*r*.58,r*.16,tint)
	for i in flowers:
		var p := at+(_dir(i*2.4)*.72+UP*rng.randf_range(.46,.68))*r
		_flower(p,clampf(r*.32,.13,.32),FLOWERS[rng.randi_range(0,4)])

func _trail(at: Vector3, length: float, radius: float, blooming: bool) -> void:
	var phase := rng.randf()*TAU
	var count := maxi(4,ceili(length/(radius*.46)))
	var prev := at
	for j in count:
		var t := float(j+1)/count
		var p := at - UP*length*t + _dir(phase+t*4.5)*radius*.38*t
		var span := radius*(1.0-.54*t)
		if j%4==0 or j==count-1:
			_tube([prev,p],[.023,.018],LEAVES[0],4)
			prev = p
		var axis := _dir(j*2.4+phase)
		_leaf(p,p+(axis-UP*.65)*span,span*.4,LEAVES[1+j%3],.73)
		_leaf(p,p-(axis+UP*.53)*span*.86,span*.39,LEAVES[j%3],.76)
		if blooming and j%7==2: _flower(p+axis*.21,span*.58,FLOWERS[j%4])

func _lantern(at: Vector3, drop: float, r: float) -> void:
	var end := at-UP*drop
	_tube([at,end],[.016,.016],Color("784735"),4)
	lanterns.append(end)
	# Paper is rendered separately and does not occlude its own light.
	# The wooden frame sits outside the glowing paper.
	for i in 6:
		var rim := _dir(TAU*i/6.0)*r
		_tube([end+UP*r*1.27+rim*.38,end+rim*1.02,end-UP*r*1.27+rim*.38],
			[r*.047,r*.038,r*.047],BARK,4)
	_tube([end-UP*r*1.38,end-UP*r*1.1],[r*.32,r*.53],BARK)
	_tube([end+UP*r*1.1,end+UP*r*1.4],[r*.53,r*.32],BARK)

func _blossoms(at: Vector3, span: float, stage: int, axis: Vector3) -> void:
	var petal := Color("ff7775") if stage == 5 else Color("93abff")
	for j in 7:
		var arm := _dir(j*2.4)
		var p := at + (arm*.42 + UP*rng.randf_range(.23,.78) + axis*.66)*span
		var hue := petal.lerp(Color("fff1cb"),rng.randf_range(0,.6))
		_dome(p,Vector3(1,.77,1)*span*.21,hue,.48,0,6)
		_flower(p + (axis*.12+UP*.10)*span,span*.22,hue)

# The fork is part of the tree, so the nest and camera follow the same support.
static func fork_at(stage: int) -> Vector3:
	if stage < 3: return Vector3.ZERO
	return Vector3(1.55,2.85,1.12) * [0.0,0.0,0.0,1.0,1.22,1.44][stage]

func _nest_limb(stage: int, trunk: Vector3, radius: float) -> void:
	var perch := fork_at(stage)
	var bend := Vector3(perch.x*.53,perch.y-.61,perch.z*.42)
	var joint := perch-Vector3(.27,.19,.15)
	_tube([trunk,bend,joint,perch+Vector3(.58,-.09,.01),perch+Vector3(.93,.05,.04)],
		[radius*.55,.30,.21,.11,.04],BARK,10)
	for side in [-1.0,1.0]:
		var tip := perch+Vector3(.61,.13,side*.53)
		_tube([joint,perch+Vector3(.08,-.08,side*.35),tip],[.17,.097,.024],BARK.lightened(.05),8)
		for i in 3:
			_leaf(tip,tip+Vector3(.26,.09+i*.08,side*(.26-i*.16)),.10,LEAVES[1+i])

# Buttressed roots, irregular bark ridges and a continuous tapered stem.
func _bole(path: Array[Vector3], r: float) -> void:
	var widths: Array[float] = [r*1.05,r*.87,r*.76,r*.59,r*.4,.045]
	_tube(path,widths,BARK,14)
	for i in 11:
		var a := i*TAU/11.0
		var line: Array[Vector3] = []
		var sizes: Array[float] = []
		for j in 5:
			line.append(path[j]+_dir(a+j*.087)*widths[j]*.934)
			sizes.append(widths[j]*[.18,.15,.14,.104,.05][j])
		_tube(line,sizes,Color("754430").lerp(Color("a05f3b"),rng.randf()),6)
	# Roots spread over the neighbouring slabs, curling back into the joints.
	for i in 9:
		var a := i*TAU/9.0+.16
		var side := 1.0 if i%2 else -1.0
		var length := r*(1.76+.38*sin(i*2.7))
		var points: Array[Vector3] = []
		var sizes: Array[float] = []
		for j in 18:
			var u := j/17.0
			var angle := a + side*(sin(u*5.0)*.21+.25*u)
			var rise := r*(2.38*pow(1.0-u,4)+.11*sin(u*PI)+.12*pow(sin(u*PI*2),2))
			var distance := lerpf(r*.57,length,pow(u,1.23))
			points.append(_dir(angle)*distance + UP*(rise+.045-.085*smoothstep(.87,1.0,u)))
			sizes.append(r*(.405*pow(1.0-u,.82)+.022))
		_tube(points,sizes,BARK.lerp(Color("ac7144"),.14+.11*(i%3)),10)
		if r<.48: continue
		var branch := points[10]
		var out := _dir(a+side*.72)
		_tube([branch,branch+out*r*.32-UP*.06,branch+out*r*.63-UP*.13,points[16]+out*r*.39-UP*.11],
			[r*.125,r*.111,r*.08,.014],Color("78452e"),7)

# Tapered limbs follow a curved spine. A smaller spur carries a leaf rosette.
func _limb(base: Vector3, elbow: Vector3, fork: Vector3, tip: Vector3, radius: float, axis: Vector3) -> void:
	var spine: Array[Vector3] = []
	var widths: Array[float] = []
	for j in 16:
		var u := j/15.0
		var p := base.bezier_interpolate(elbow,fork,tip,u)
		p.y += sin(u*TAU)*radius*.17
		spine.append(p)
		widths.append(.023+radius*.55*pow(1.0-u,1.25))
	_tube(spine,widths,BARK.lightened(.035),10)
	if radius<.5: return
	for side in [-1,1]:
		var start := spine[8+side*2]
		var dir := axis.rotated(UP,side*1.02)
		var bud := start+dir*radius*1.48+UP*radius*.67
		var middle := start.lerp(bud,.58)+UP*.16
		_tube([start,middle,bud],[.11*radius,.064*radius,.017],BARK,7)
		for k in 3:
			var twig := bud+dir.rotated(UP,(k-1)*.85)*.44+UP*(.16*k)
			_tube([middle,bud,twig],[.038,.026,.006],BARK,5)
			_leaf(twig,twig+_dir(k*1.84)*.36+UP*.12,.135,LEAVES[k])

static func colony_fork(stage: int, high: bool) -> Vector3:
	if high: return Vector3(-4.1,5.76,3.25)*(1.0 if stage==5 else .82)
	return Vector3(-2.72,3.13,1.19)

func _support_fork(stage: int, high: bool, from: Vector3) -> void:
	var site := colony_fork(stage,high)
	var bough := from.lerp(site,.58)+Vector3(.08,-.39,.3)
	var joint := site+Vector3(.32,-.17,-.02)
	_tube([from,bough,joint,site-Vector3.UP*.065,site+Vector3(-.77,.17,.1)],
		[.37,.235,.166,.115,.035],BARK,9)
	for side in [-1,1]:
		var tip := site+Vector3(-.62,.38,.44*side)
		_tube([joint,site+Vector3(-.1,-.07,.28*side),tip],[.09,.065,.015],BARK,7)
		for k in 4: _leaf(tip,tip+_dir(k*1.47)*.39+UP*.11,.12,LEAVES[k])

func shoot() -> ArrayMesh:
	var p := Vector3(.07,.37,-.04)
	_tube([Vector3.DOWN*.03,Vector3(-.03,.19,0),p],[.022,.015,.007],LEAVES[0],7)
	for i in 5:
		var base := p-Vector3(.02,.048,-.008)*i
		_leaf(base,base+_dir(i*2.19)*(.15+i*.027)+UP*(.21-i*.038),.088,LEAVES[3-i%3],.55)
	return bake()

# Only this rectangular opening is exposed. Support remains part of the repaired
# deck. Soil sits below the original tile top, with chipped mortar at its edges.
func _old_soil(stage: int) -> void:
	const GRID := 13
	for z in GRID+1:
		for x in GRID+1:
			var point := Vector3((x*2.0/GRID-1.0)*1.083,rng.randf_range(-.025,.016),(z*2.0/GRID-1.0)*1.158)
			var edge: bool = x in [0,GRID] or z in [0,GRID]
			if edge: point.y = -.041
			if x>0 and z>0:
				var k := v.size()
				ix.append_array([k-GRID-2,k-GRID-1,k-1,k-1,k-GRID-1,k])
			v.append(point)
			n.append(Vector3(rng.randf_range(-.25,.25),1,rng.randf_range(-.25,.25)).normalized())
			c.append(Color("593927").lerp(Color("a16e47"),.05 if edge else rng.randf()).srgb_to_linear())
			uv.append(Vector2.ZERO)
	for i in 76:
		var spot := Vector3(rng.randf_range(-.99,.99),0,rng.randf_range(-1.07,1.07))
		var r := rng.randf_range(.022,.10)
		_dome(spot,Vector3(1,.55,.81)*r,Color("76523a") if i%4 else Color("b39c7f"),0,0,5)
	if stage>0:
		for i in 24:
			var p := _dir(i*2.4)*rng.randf_range(.81,1.04)
			_spray(p+UP*.052,rng.randf_range(.14,.24),i%2,1 if stage>1 else 0)

func tree(stage: int) -> ArrayMesh:
	rng.seed = 48301
	# Consistent trunk and primary forks. Older crowns develop new lateral tiers.
	var h: float = [0,1.9,4.4,7.6,10.3,13.2][stage]
	var w: float = [0,.72,2.65,4.9,7.7,10.2][stage]
	var trunk: Array[Vector3] = [Vector3.ZERO,Vector3(.015,.15,.006)*h,Vector3(-.021,.32,.012)*h,
		Vector3(.02,.49,-.015)*h,Vector3(.047,.71,.002)*h,Vector3(-.015,.94,.003)*h]
	var radius: float = [0,.112,.34,.63,.83,1.04][stage]
	_bole(trunk,radius)
	if stage >= 3: _nest_limb(stage,trunk[1],radius)
	if stage>=4: _support_fork(stage,true,trunk[2])
	if stage==5: _support_fork(stage,false,trunk[1])
	if stage >= 3:
		for i in 72:
			var t := i/72.0
			var root := trunk[0].lerp(trunk[2],t)
			var axis := _dir(t*10.0+.15*sin(i*1.87))
			var leaf := root+axis*radius*(1.01-t*.32)
			var side := axis.rotated(UP,sin(i*2.73)*.9)
			_leaf(leaf,leaf+(side+UP*(.24+cos(i*1.71)*.73))*(.38+.11*sin(i*.74)),.155,LEAVES[i%3])
			if i%4==0: _flower(leaf+axis*.09,.19,FLOWERS[i%5])
	var arms := 3 + stage*3
	for i in arms:
		rng.seed = 839+i*311
		var tier := i%3
		var axis := _dir(i*2.4+.27)
		# Keep the fork open to birds approaching from seaward.
		if tier == 0 and axis.dot(Vector3(.73,0,.68)) > .82:
			axis = _dir(-.18 if i==0 else 1.63)
		var base := trunk[2+tier]
		var spread := (1.0-tier*.2)*rng.randf_range(.74,.97)
		var tip := axis*w*spread + UP*h*(.60+tier*.136+rng.randf_range(-.055,.045))
		var elbow := base.lerp(tip,.44)+Vector3(-axis.z,-.08,axis.x)*w*.115
		var fork := elbow.lerp(tip,.57)+UP*h*.027
		_limb(base,elbow,fork,tip,radius,axis)
		elbow = base.bezier_interpolate(elbow,fork,tip,.4)
		fork = base.bezier_interpolate(elbow,fork,tip,.68)
		var r := w*rng.randf_range(.182,.252)
		_spray(tip,r,1+tier/2)
		for side in [-1,1]:
			var p := fork + Vector3(-axis.z*side,.65,axis.x*side)*r*1.06
			_tube([elbow,fork,p],[radius*.17,radius*.14,.025],BARK,5)
			_spray(p,r*.81,1+i%2)
		_spray(tip+UP*r*.57,r*.74,2,4 if stage>=3 else 0)
		if stage >= 3 and (tier==0 or i%4==1):
			_blossoms(tip,r,stage,axis)
		if stage>=4 and i%2==0:
			_trail(tip-UP*r*.35,h*rng.randf_range(.16,.27),.37,true)
		if stage==5 and tier==0:
			_lantern(fork,rng.randf_range(1.7,2.6),.235)
			_lantern(tip,rng.randf_range(2.5,3.45),.19)
			for j in 3:
				var top := tip+_dir(j*2.1)*r*.71
				var length := rng.randf_range(1.8,3.3)
				_trail(top,length,.26,false)
				for k in 9:
					var drop := top-UP*(length*(.33+k*.076))
					_dome(drop,Vector3(1,1.6,1)*(.17-k*.011),Color("ff927a").lerp(Color("ffe7a0"),k*.09),.4,0,5)
	if stage == 5:
		# A fork over the path carries a low lamp beside the nest.
		var hook := fork_at(stage) + Vector3(-1.48,2.48,1.53)
		_tube([trunk[2],hook+Vector3(-.46,-.28,-.56),hook,hook+Vector3(.48,.17,.45)],
			[.34,.22,.128,.039],BARK,9)
		_lantern(hook,1.24,.235)
	_spray(trunk[-1],w*.31,2,6 if stage>=3 else 0)
	return bake()

func beds(stage: int, root: Vector3) -> ArrayMesh:
	rng.seed = 8472
	_old_soil(stage)
	for index in v.size(): v[index] += root
	if stage >= 2:
		for i in 19:
			var x := -15.9+i*1.78
			_spray(Vector3(x,.74,-6.51),.77,1+i%2,3 if stage>=3 else 0)
	if stage >= 3:
		# Local eave of House_Roof_301, deliberately leave the chimney free.
		for i in 14:
			var roof_edge := Vector3(-11.2834,3.127,-3.049)+Vector3(i*.6-3.9,.34,2.42).rotated(UP,.12217)
			_spray(roof_edge,.61,1+i%2,3)
			if i%4==0: _trail(roof_edge+Vector3.FORWARD*-.21,.75,.28,true)
		for i in 54:
			var x := -16.62+i*.625
			if x < -13.42 or absf(x-1.0)<1.22 or absf(x+4.1)<.71 or absf(x+1.05)<.71 or absf(x-7.5)<.81: continue
			_spray(Vector3(x,.58,6.6),rng.randf_range(.37,.55),i%2,4)
	if stage>=4:
		for side in [-1,1]:
			var outward := Vector3(0,0,side)
			for i in 41:
				rng.seed = 213+i*141+side
				var x := -16.9+i*.836
				if side>0 and x < -13.42: continue
				var start := Vector3(x,.12,side*6.83)
				var span := 1.1+pow(.5+.5*cos(x*1.45),2)*3.54
				if stage==5 and i%5<2: span += 3.52
				if side>0 and x<3.35: span = .91
				_spray(start,.61,1+i%2,3)
				_trail(start+outward*.17,span,.58,true)
				if stage==5 and (side<0 or x>3.35):
					_spray(start-UP*5.12,.53,i%2,2)
					_trail(start-UP*5.12,span*.48,.39,false)
			for j in 12:
				if side>0 and j>6: continue # east landing and stairs
				var at := Vector3(17.43*side,.1,-6+j)
				_spray(at,.58,1,3)
				_trail(at,1.7+sin(j*1.65)*.78,.46,true)
	if stage == 5:
		_lantern(Vector3(-10.09,3.19,-.65),.62,.19)
		_lantern(Vector3(10.28,3.39,.92),.53,.19)
		for j in 8:
			var b := Vector3(6.62+j*.89,.32,1.14)
			_spray(b,.54,j%3,4)
		for side in [-1,1]:
			for span in 4:
				if side>0 and span==0: continue
				var start := Vector3(-16.96+span*8.48,1.02,side*6.76)
				var last := start
				for k in range(1,13):
					var t := k/12.0
					var p := start+Vector3(8.48*t,-.72*sin(t*PI),0)
					_tube([last,p],[.026,.026],BARK,4)
					if k%2==1: _lantern(p,.18,.107)
					last=p
	return bake()
