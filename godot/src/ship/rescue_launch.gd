extends RefCounted
## Dimensions in metres, starboard +X and bow -Z. The aft two stations
## describe the recovery step and ladder, behind the watertight transom.
const OUTLINE := [Vector2(0,-5.04), Vector2(0.54,-4.35), Vector2(0.99,-3.40),
	Vector2(1.33,-2.25), Vector2(1.51,-1.05), Vector2(1.57,0.20),
	Vector2(1.56,1.55), Vector2(1.50,3.10), Vector2(1.40,4.20),
	Vector2(1.07,4.72), Vector2(0.46,4.92)]
const SHEER := [1.38,1.28,1.12,0.99,0.89,0.83,0.79,0.76,0.74]
const SIDE := [-1.0,1.0]
const BLUE := Color("17496e")
const KEEL := Color("11324c")
const INK := Color("172e3d")
const MAT := Color("305365")
const RUBBER := Color("263946")
const ICE := Color("bcd9db")
const WHITE := Color("fff8e6")
const ORANGE := Color("fa7028")
const HOT := Color("d34024")
const GOLD := Color("ffc452")
const CHROME := Color("c9d5d0")
const GLASS := Color("6bc1d6")
const SIGNAL := Color("fc5140")
const GREEN := Color("34edaa")
var _tool := SurfaceTool.new()
var _launch: Node3D

func build(parent: Node3D) -> void:
	_launch = Node3D.new()
	_launch.name = "RescueLaunch"
	_launch.scale = Vector3(1,1,1.0/1.64)
	parent.add_child(_launch)
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shell()
	_finish("Hull")
	_foredeck()
	_pilot_house()
	_recovery_deck()
	_radar()
	_finish("DeckAndGear")
	_glazing()
	_finish("Windscreen",true)
	_navigation_lights()
	_finish("Lenses",false,true)

func _finish(label: String, panes := false, lit := false) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.19 if panes else 0.61
	if panes:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1,1,1,0.34)
	if lit:
		mat.emission_enabled = true
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission = Color.WHITE
		mat.emission_energy_multiplier = 1.75
	_tool.set_material(mat)
	_tool.index()
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = _tool.commit()
	if panes or lit: part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_launch.add_child(part)
	_tool.clear()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)

func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color, out := Vector3.ZERO) -> void:
	var n := (b-a).cross(c-a)
	if n.length_squared() < 1e-13: return
	var flip := n.dot(out) < 0.0
	_tool.set_normal((-n if flip else n).normalized())
	_tool.set_color(tint)
	_tool.add_vertex(a)
	_tool.add_vertex(b if flip else c)
	_tool.add_vertex(c if flip else b)

func _face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color,out := Vector3.ZERO) -> void:
	_tri(a,b,c,tint,out)
	_tri(a,c,d,tint,out)

func _tube(a: Vector3,b: Vector3,r: float,tint: Color,n := 8) -> void:
	var axis := (b-a).normalized()
	var first := axis.cross(Vector3.RIGHT if absf(axis.y)>0.9 else Vector3.UP).normalized()*r
	var u := first
	for i in n:
		var v := first.rotated(axis,TAU*(i+1)/n)
		_face(a+u,a+v,b+v,b+u,tint,u+v)
		_tri(a,a+u,a+v,tint,-axis)
		_tri(b,b+u,b+v,tint,axis)
		u = v

# Bevel the corners in plan. A smaller, offset upper ring gives sloped coamings.
func _block(p: Vector3,size: Vector3,tint: Color,cut := 0.045,taper := 1.0,rake := 0.0) -> void:
	var h := size*0.5
	var k := minf(cut,minf(h.x,h.z)*0.74)
	var ring := [Vector3(-h.x+k,0,-h.z),Vector3(h.x-k,0,-h.z),Vector3(h.x,0,-h.z+k),
		Vector3(h.x,0,h.z-k),Vector3(h.x-k,0,h.z),Vector3(-h.x+k,0,h.z),
		Vector3(-h.x,0,h.z-k),Vector3(-h.x,0,-h.z+k)]
	var lo := p-Vector3.UP*h.y
	var hi := p+Vector3(0,h.y,rake)
	for i in 8:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i+1)%8]
		_face(lo+a,hi+a*taper,hi+b*taper,lo+b,tint,a+b)
		_tri(lo,lo+a,lo+b,tint,Vector3.DOWN)
		_tri(hi,hi+b*taper,hi+a*taper,tint,Vector3.UP)

func _station(i: int, side: float) -> PackedVector3Array:
	var line: Vector2 = OUTLINE[i]
	var w := maxf(0.0,line.x-0.10)*side
	var z := line.y
	var top: float = SHEER[i]
	var rake := maxf(0.0,-z-3.25)*0.40
	var rise := maxf(0.0,-z-1.85)*0.07
	return PackedVector3Array([
		Vector3(0,-0.61+rise,z+rake),
		Vector3(w*0.62,-0.32+rise,z+rake*0.79),
		Vector3(w*0.85,-0.055+rise,z+rake*0.60),
		Vector3(w*0.90,0.037+rise,z+rake*0.48),
		Vector3(w*0.98,top-0.32,z+rake*0.08),
		Vector3(w,top-0.25,z),
		Vector3(w,top-0.065,z),
		Vector3(w*0.96,top,z),
		Vector3(w*0.81,top,z),
		Vector3(w*0.76,0.245,z)])

func _shell() -> void:
	var colors := [KEEL,BLUE,ICE,BLUE,WHITE,ORANGE,HOT,ORANGE,MAT]
	for side: float in SIDE:
		var prev := _station(0,side)
		for i in range(1,SHEER.size()):
			var now := _station(i,side)
			for j in colors.size():
				var normal := Vector3.RIGHT*side if j<7 else (Vector3.UP if j==7 else Vector3.LEFT*side)
				_face(prev[j],prev[j+1],now[j+1],now[j],colors[j],normal)
			# A raised foredeck runs from the knife edge to the wheelhouse.
			if i <= 4:
				_face(prev[8],now[8],now[8]*Vector3(0,1,1),prev[8]*Vector3(0,1,1),WHITE,Vector3.UP)
			else:
				_face(prev[9],now[9],now[9]*Vector3(0,1,1),prev[9]*Vector3(0,1,1),MAT,Vector3.UP)
			prev = now
		# Close the stern below the sheer and the aft face of the foredeck.
		var mid := Vector3(0,0.27,prev[6].z)
		for j in 7: _tri(mid,prev[j],prev[j+1],BLUE,Vector3.BACK)
		_tri(mid,prev[7],Vector3(0,prev[7].y,prev[7].z),ORANGE,Vector3.BACK)
		var end := _station(4,side)
		_face(end[8],end[9],end[9]*Vector3(0,1,1),end[8]*Vector3(0,1,1),BLUE,Vector3.BACK)

func _foredeck() -> void:
	for side: float in SIDE:
		var prev := _station(0,side)
		for i in range(1,SHEER.size()):
			var now := _station(i,side)
			var a := prev[5]+Vector3(-side*0.027,0.074,0)
			var b := now[5]+Vector3(-side*0.027,0.074,0)
			_tube(a,b,0.123,RUBBER,12)
			_tube(a.lerp(b,0.82),a.lerp(b,0.88),0.129,ICE if i%2 else INK,12)
			if i <= 4:
				var rail := Vector3(0,0.40,0)
				_tube(prev[8]+rail,now[8]+rail,0.031,CHROME)
				_tube(now[8],now[8]+rail,0.028,CHROME)
				_tube(prev[8]+rail*0.47,now[8]+rail*0.47,0.014,MAT)
			# Slanted high-visibility flashes follow the actual flare.
			if i == 3 or i == 7:
				for j in 2:
					var start := 0.10 + 0.19*j
					var w := 0.14 if j==0 else 0.065
					var push := Vector3.RIGHT*side*0.009
					_face(prev[3].lerp(now[3],start)+push,prev[4].lerp(now[4],start+0.29)+push,
						prev[4].lerp(now[4],start+0.29+w)+push,prev[3].lerp(now[3],start+w)+push,
						ORANGE if j==0 else WHITE,push)
			prev = now
		for z: float in [-2.68,0.52,3.82]:
			var x := side * (0.79 if z<0 else 1.135)
			var p := Vector3(x,1.05 if z<0 else (0.835 if z<2 else 0.77),z)
			_tube(p,p+Vector3.UP*0.09,0.05,INK)
			_tube(p+Vector3(0,0.09,-0.15),p+Vector3(0,0.09,0.15),0.037,CHROME)
	# Forepeak fairlead, anchor chain and gasketed deck hatch.
	_tube(Vector3(0,1.38,-5.01),Vector3(0,1.78,-5.01),0.035,CHROME)
	_tube(Vector3(0,1.34,-4.48),Vector3(0,1.23,-3.45),0.039,MAT)
	_tube(Vector3(0,1.12,-3.42),Vector3(0,1.30,-3.42),0.159,INK,16)
	_tube(Vector3(0,1.30,-3.42),Vector3(0,1.36,-3.42),0.184,CHROME,16)
	_block(Vector3(0,1.016,-2.46),Vector3(1.05,0.158,1.04),MAT,0.14)
	_block(Vector3(0,1.111,-2.46),Vector3(0.978,0.061,0.97),ORANGE,0.123)
	_block(Vector3(0,1.157,-2.46),Vector3(0.73,0.041,0.73),INK,0.104)
	_block(Vector3(0,1.181,-2.46),Vector3(0.635,0.015,0.635),BLUE,0.078)
	for s: float in SIDE:
		_block(Vector3(s*0.27,1.16,-2.88),Vector3(0.14,0.049,0.074),CHROME)

func _pilot_house() -> void:
	# Retain a large open roof bay above the avatar. The wheel is supplied
	# by Helm at (0,1.0775,0.1478). The seat pad ends at exactly Y=0.6025.
	_tube(Vector3(0,0.245,0.525),Vector3(0,0.535,0.525),0.115,CHROME)
	_block(Vector3(0,0.541,0.525),Vector3(0.615,0.123,0.555),INK,0.112)
	_block(Vector3(0,0.789,0.821),Vector3(0.641,0.584,0.16),INK,0.078,0.86,0.078)
	_block(Vector3(0,0.841,0.892),Vector3(0.48,0.282,0.075),ORANGE)
	_block(Vector3(0,0.622,-0.555),Vector3(1.88,0.755,1.095),ORANGE,0.16,0.96)
	_block(Vector3(0,1.056,-0.593),Vector3(1.90,0.187,1.14),INK,0.152,0.96)
	_block(Vector3(0,1.154,-0.612),Vector3(1.90,0.076,1.09),WHITE,0.13)
	# Pitched windscreen posts, side returns, wipers and a short sun visor.
	_tube(Vector3(0,1.16,-1.152),Vector3(0,2.087,-0.728),0.036,INK)
	for side: float in SIDE:
		var low := Vector3(side*0.935,1.16,-0.895)
		var high := Vector3(side*0.867,2.086,-0.501)
		var wing := Vector3(side*0.94,1.06,0.395)
		var rear := Vector3(side*0.88,1.961,0.056)
		_tube(low,high,0.065,ORANGE)
		_tube(high,rear,0.047,INK)
		_tube(wing,rear,0.049,ORANGE)
		_tube(low,wing,0.058,INK)
		_tube(low,Vector3(0,1.16,-1.152),0.042,MAT)
		_tube(high,Vector3(0,2.087,-0.728),0.047,INK)
		_tube(Vector3(side*0.29,1.176,-1.091),Vector3(side*0.55,1.766,-0.748),0.014,INK)
		_tube(Vector3(side*0.312,1.766,-0.814),Vector3(side*0.773,1.766,-0.690),0.018,INK)
		_block(Vector3(side*0.942,0.661,-0.257),Vector3(0.158,0.82,1.36),ORANGE,0.074,0.94)
		_block(Vector3(side*1.013,0.891,-0.35),Vector3(0.037,0.107,0.806),WHITE)
		_block(Vector3(side*0.60,1.19,-0.273),Vector3(0.342,0.119,0.25),MAT)
		_block(Vector3(side*0.60,1.257,-0.273),Vector3(0.28,0.026,0.18),ICE)
		_tube(Vector3(side*0.945,1.081,0.027),Vector3(side*1.121,1.081,0.027),0.08,INK)
	_block(Vector3(0,2.076,-0.407),Vector3(2.015,0.122,0.914),ORANGE,0.175,0.98)
	_block(Vector3(0,2.144,-0.414),Vector3(1.907,0.044,0.808),WHITE,0.176)
	_block(Vector3(0,2.225,-0.697),Vector3(0.812,0.147,0.229),INK)

func _glazing() -> void:
	for s: float in SIDE:
		var low := Vector3(s*0.935,1.16,-0.895)
		var high := Vector3(s*0.867,2.086,-0.501)
		_face(Vector3(0,1.16,-1.152),low,high,Vector3(0,2.087,-0.728),GLASS,Vector3.FORWARD)
		_face(low,Vector3(s*0.94,1.06,0.395),Vector3(s*0.88,1.961,0.056),high,GLASS,Vector3.RIGHT*s)

func _recovery_deck() -> void:
	# Keep a clear centre aisle from the shock seat to the boarding ladder.
	for s: float in SIDE:
		_block(Vector3(s*0.801,0.495,2.39),Vector3(0.57,0.50,1.89),WHITE,0.086)
		_block(Vector3(s*0.801,0.795,2.39),Vector3(0.59,0.12,1.92),ORANGE,0.082)
		for z: float in [1.81,2.97]:
			_block(Vector3(s*0.801,0.861,z),Vector3(0.54,0.022,0.072),INK)
		# Lifebuoys are mounted outboard of the handrail.
		for z: float in [1.64,2.32,3.02,3.81]:
			_tube(Vector3(s*1.147,0.713,z),Vector3(s*1.147,1.455,z),0.024,CHROME)
		_tube(Vector3(s*1.147,1.455,1.64),Vector3(s*1.147,1.455,3.81),0.036,CHROME)
		_tube(Vector3(s*1.147,1.101,1.64),Vector3(s*1.147,1.101,3.81),0.016,MAT)
		var ring := Vector3(s*1.30,1.216,2.47)
		for i in 32:
			var u := Vector3.UP.rotated(Vector3.RIGHT,TAU*i/32.0)
			var v := Vector3.UP.rotated(Vector3.RIGHT,TAU*(i+1)/32.0)
			_tube(ring+u*0.356,ring+v*0.356,0.102,WHITE if i%8<2 else ORANGE)
			_tube(ring+u*0.473,ring+v*0.473,0.014,GOLD,5)
		# Twin waterjets frame a low, slotted recovery step.
		var jet := Vector3(s*0.81,0.045,4.17)
		_tube(jet,jet+Vector3.BACK*0.361,0.224,INK,12)
		_tube(jet+Vector3.BACK*0.334,jet+Vector3.BACK*0.407,0.181,CHROME,12)
		_tube(jet+Vector3.BACK*0.401,jet+Vector3.BACK*0.413,0.148,INK,12)
		_block(Vector3(s*0.828,0.523,4.011),Vector3(0.641,0.547,0.316),ORANGE,0.072)
		_tube(Vector3(s*0.476,0.553,3.983),Vector3(s*0.476,1.21,4.27),0.034,CHROME)
		_tube(Vector3(s*0.476,1.21,4.27),Vector3(s*0.476,1.21,4.671),0.034,CHROME)
		_tube(Vector3(s*0.476,1.21,4.671),Vector3(s*0.391,-0.29,4.876),0.038,CHROME)
	_block(Vector3(0,0.322,4.424),Vector3(2.058,0.14,0.621),RUBBER,0.158)
	for i in 5:
		_block(Vector3(0,0.406,4.195+0.114*i),Vector3(1.787,0.026,0.063),ICE)
	for i in 3:
		var step := Vector3(0,0.393-i*0.291,4.783+i*0.041)
		_tube(step-Vector3.RIGHT*0.41,step+Vector3.RIGHT*0.41,0.039,GOLD)
	for i in 10:
		_block(Vector3(0,0.251,1.362+0.27*i),Vector3(0.79,0.014,0.048),RUBBER)
	# A hard-shell liferaft in a strapped cradle, port aft.
	_block(Vector3(-0.803,0.915,2.39),Vector3(0.52,0.105,1.41),INK,0.05)
	_block(Vector3(-0.803,1.103,2.39),Vector3(0.486,0.365,1.341),WHITE,0.192,0.91)
	for z: float in [2.049,2.731]:
		_block(Vector3(-0.803,1.101,z),Vector3(0.496,0.394,0.069),MAT)

func _radar() -> void:
	# Aft-swept A-frame keeps the radar and whip antennas behind the pilot.
	for s: float in SIDE:
		var head := Vector3(s*0.657,2.446,1.698)
		_tube(Vector3(s*1.114,0.755,1.075),head,0.076,ORANGE)
		_tube(Vector3(s*1.146,0.742,2.176),head,0.05,WHITE)
		_tube(Vector3(s*1.04,1.069,1.198),Vector3(s*1.077,1.03,2.098),0.034,INK)
		_tube(Vector3(s*0.619,2.51,1.707),Vector3(s*0.657,2.76,1.727),0.044,MAT)
		_tube(Vector3(s*0.657,2.76,1.727),Vector3(s*0.742,3.365+0.21*s,1.821),0.014,INK)
	_block(Vector3(0,2.443,1.698),Vector3(1.67,0.13,0.34),ORANGE)
	_tube(Vector3(0,2.478,1.698),Vector3(0,2.685,1.698),0.127,INK,12)
	_tube(Vector3(0,2.633,1.698),Vector3(0,2.838,1.698),0.41,WHITE,20)
	_tube(Vector3(0,2.717,1.698),Vector3(0,2.75,1.698),0.415,BLUE,20)
	_tube(Vector3(0,2.838,1.698),Vector3(0,3.186,1.698),0.037,CHROME)
	_tube(Vector3(0,3.113,1.698),Vector3(0,3.191,1.698),0.119,INK)
	_tube(Vector3(0,3.315,1.698),Vector3(0,3.349,1.698),0.097,INK)
	_block(Vector3(0,2.488,1.888),Vector3(0.403,0.128,0.093),INK)

func _navigation_lights() -> void:
	for s: float in SIDE:
		var p := Vector3(s*1.064,1.153,0.027)
		var tint := SIGNAL if s < 0 else GREEN
		_tube(p,p+Vector3.UP*0.132,0.087,tint,12)
		_tube(p-Vector3.UP*0.028,p,0.093,tint,12)
		_spill("PortLight" if s<0 else "StarboardLight",p+Vector3(s*0.104,0.065,0),tint,0.62,1.58)
	_tube(Vector3(0,3.18,1.698),Vector3(0,3.32,1.698),0.095,WHITE,12)
	_block(Vector3(0,2.488,1.941),Vector3(0.313,0.081,0.035),WHITE)
	for i in 6:
		_block(Vector3((i-2.5)*0.117,2.224,-0.815),Vector3(0.089,0.083,0.045),WHITE)
	_spill("WorkLight",Vector3(0,2.18,1.78),Color("ffda95"),0.95,3.8)
	var beam := SpotLight3D.new()
	beam.name = "BowSearchlight"
	beam.position = Vector3(0,2.241,-0.91)
	beam.basis = Basis.looking_at(Vector3(0,-0.29,-1).normalized(),Vector3.UP)
	beam.light_color = Color("ffefd4")
	beam.light_energy = 5.5
	beam.spot_range = 13.0
	beam.spot_angle = 27.0
	beam.shadow_enabled = false
	_launch.add_child(beam)

func _spill(label: String,p: Vector3,tint: Color,energy: float,radius: float) -> void:
	var light := OmniLight3D.new()
	light.name = label
	light.position = p
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = radius
	light.shadow_enabled = false
	_launch.add_child(light)
