extends Node3D
## F04–07 face the little wooden landing. The counter rests on the back rail,
## leaving the cats' route and the open edge of the landing clear.
const Deck := preload("res://src/facilities/grove_deck.gd")
const Shape := preload("res://src/facilities/grove_geometry.gd")
const Breeze := preload("res://src/facilities/grove_foliage.gdshader")
const BLUE := Color("388cb0")
const CREAM := Color("fff3d2")
const HEM := Color("7fd4dc")
const WOOD := Color("895135")
const HONEY := Color("d18a4e")
const COPPER := Color("b9532e")
const LINE := Vector3(-2.14,-.48,7.09)
const BOARD := Vector3(1.22,-2.19,7.21)
const WICK := BOARD + Vector3(0,.27,-.08)
const PLACES := [-.54,.54]
var blanket := false
var table := false
var supper := false
var lit_windows := 0
var hour := 10.0:
	set(value):
		if hour == value: return
		hour = value
		_light()
var _paint := ShaderMaterial.new()
var _window := StandardMaterial3D.new()
var _lamp: OmniLight3D
var _steam: Array[MeshInstance3D] = []
var _seconds := 0.0
var _look := -1

func _init() -> void:
	name = "Porch"
	_paint.shader = Breeze
	_window.cull_mode = BaseMaterial3D.CULL_DISABLED
	_window.vertex_color_use_as_albedo = true
	_window.emission_enabled = true
	_window.emission = Color("ffa74c")
	hide()
	set_process(false)

func observe(life: Dictionary) -> void:
	var stage := int(life.stage)
	var days := int(life.wait) if stage == 4 else -1
	blanket = stage == 1 or (stage == 2 and int(life.cat_days) == 0)
	table = stage == 5 or days >= 4
	supper = stage == 5 or days >= 6
	lit_windows = maxi(0,stage-1)
	# Build only the changed tableau. Hourly light and the breeze never rebake it.
	var state := stage * 8 + int(blanket)*4 + int(table)*2 + int(supper)
	if state == _look: return
	_look = state
	visible = stage > 0
	set_process(visible)
	_steam.clear()
	_lamp = null
	for node in get_children(): node.free()
	if not visible: return
	var decor := Shape.new()
	_line(decor,stage)
	if lit_windows > 0: _lights_in_the_windows(decor)
	if table: _counter(decor)
	if supper:
		for side in PLACES: _meal(decor,BOARD+Vector3(side,.003,.045),signf(side))
	_piece("Home",decor,_paint)
	_light()

func shot_target(subject := "") -> Vector3:
	if subject == "windows": return Vector3(1.2,-1.62,20.1)
	if subject == "table" or (subject.is_empty() and table): return transform * (BOARD+Vector3(0,.095,.07))
	return transform * (LINE+Vector3(0,-.68,0))

func shot_eye(subject := "") -> Vector3:
	if subject == "windows": return Vector3(1.1,2.6,35)
	if subject == "table" or (subject.is_empty() and table): return transform * (BOARD+Vector3(-.76,1.19,2.06))
	return transform * (LINE+Vector3(.96,.19,3.43))

func _piece(id: String, g: Shape, paint: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = id
	piece.material_override = paint
	piece.mesh = g.bake()
	piece.extra_cull_margin = .19
	add_child(piece)
	return piece

func _light() -> void:
	if not visible: return
	var dusk := smoothstep(5.0,7.0,absf(hour-12.0))
	_paint.set_shader_parameter("dusk",dusk)
	_window.albedo_color = Color("96b8be").lerp(Color("ffe4b2"),dusk)
	_window.emission_energy_multiplier = dusk * .31
	if _lamp:
		_lamp.visible = dusk > .01
		_lamp.light_energy = dusk * .51

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_seconds += delta
	_paint.set_shader_parameter("seconds",_seconds)
	for i in _steam.size():
		var thread := _steam[i]
		var f := fposmod(_seconds*.56 + .41*i,1.0)
		thread.position = BOARD+Vector3(PLACES[i/2] + .038*sin(_seconds*3+i*3) + f*.092, .145 + .21*f,.04)
		thread.scale.y = .45 + .55*f
		thread.rotation.y = sin(_seconds+i*2)*.7
		thread.transparency = 1.0 - sin(PI*f)*.44

# Four independent corners let the cloth curve across the rope and hang from
# the edge of the counter. UV.x controls the same breeze as the tree.
func _panel(g: Shape, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		tint: Color, top := 0.0, bottom := 0.0) -> void:
	var idx := g.v.size()
	var axis := (d-a).cross(b-a).normalized()
	for p: Vector3 in [a,b,c,d]:
		g.v.append(p)
		g.n.append(axis)
		g.c.append(tint.srgb_to_linear())
		g.uv.append(Vector2(top if g.v.size()<=idx+2 else bottom,0))
	g.ix.append_array([idx,idx+1,idx+2,idx,idx+2,idx+3])

func _rope(x: float) -> Vector3:
	return LINE + Vector3(x,.21*pow(x/2.14,2),0)

func _line(g: Shape, stage: int) -> void:
	for x in [-2.14,2.14]:
		var tip := _rope(x)
		var foot := Vector3(-5.26,Deck.MID,7.09) if x<0 else Vector3(0,Deck.LOW,7.21)
		var hook := Vector3(foot.x,tip.y,foot.z)
		g._tube([foot,hook,tip],[.077,.063,.053],WOOD)
		g._tube([hook-Vector3.UP*.41,tip],[.036,.036],HONEY)
		g._dome(tip,Vector3.ONE*.074,CREAM)
	for i in 16:
		g._tube([_rope((i-8)*.2675),_rope((i-7)*.2675)],[.019,.019],HONEY,5)
	if blanket:
		_dry(g,0,1.76,1.18,BLUE,true)
	if stage >= 2:
		_dry(g,-1.53,.69,.79,Color("f4a644"))
		_dry(g,1.48,.79,.87,Color("ec8060"))
	if not blanket:
		_dry(g,-.54,.72,.6,Color("fde8ae"))
		if stage >= 3: _dry(g,.48,.84,1.07,Color("74cabc"))

func _fold(x: float, fall: float, width: float, height: float, mid: float) -> Vector3:
	var p := _rope(mid+(x-.5)*width)
	p.y -= fall*(height+.024*cos(x*TAU*2))
	p.z += .019+(.012+.031*fall)*sin(x*TAU*3.0)+.06*fall
	return p

func _dry(g: Shape, mid: float, width: float, height: float, tint: Color, patched := false) -> void:
	for side in [-1,1]:
		var peg := _rope(mid+side*width*.41)+Vector3.BACK*.042
		g._tube([peg+Vector3(-.012,-.11,0),peg+Vector3(.01,.072,0)],[.027,.035],HONEY,6)
		g._dome(peg,Vector3.ONE*.024,WOOD)
	for i in 16:
		var left := i/16.0
		var right := (i+1)/16.0
		for j in 12:
			var a := j/12.0
			var b := (j+1)/12.0
			var shade := tint
			if j==10 or j==1: shade = HEM if patched else CREAM
			if patched and i>=10 and i<=13 and j>=6 and j<=8: shade = CREAM
			if patched and j in [6,8] and i in [10,13]: shade = Color("ebd3a1")
			_panel(g,_fold(left,a,width,height,mid),_fold(right,a,width,height,mid),
				_fold(right,b,width,height,mid),_fold(left,b,width,height,mid),shade,a,b)

func _lights_in_the_windows(g: Shape) -> void:
	# Behind the sash rails, in front of the old cracked panes.
	var glass := Shape.new()
	var local := transform.affine_inverse()
	for i in lit_windows:
		var angle: float = ([0,-1,1,2][i]+.5)*TAU/96.
		var sill := local * (Deck.CENTER+Vector3(0,-2.84,21.36).rotated(Vector3.UP,angle))
		var across := local.basis * Vector3.RIGHT.rotated(Vector3.UP,angle)*.56
		var outward := local.basis * Vector3.BACK.rotated(Vector3.UP,angle)*.038
		var up := Vector3.UP*1.74
		_panel(glass,sill+up-across,sill+up+across,sill+across,sill-across,
			Color("fff1db") if i%3 else Color("efa36a"))
		var brace := sill+Vector3.UP*1.14+outward
		g._tube([brace-across,brace+across],[.034,.034],WOOD,6)
		g._tube([sill+outward,sill+up+outward],[.025,.025],WOOD,6)
	var pane := _piece("WindowPanes",glass,_window)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _counter(g: Shape) -> void:
	# Shallow plank on two reclaimed knees. Top of the existing rail is -2.264.
	for x in [-.94,.94]:
		var p: Vector3 = BOARD+Vector3.RIGHT*x
		g._tube([p+Vector3.DOWN*.51,p+Vector3(0,-.07,.26)],[.051,.046],WOOD,6)
	for j in 4:
		var p := BOARD+Vector3(0,-.048,(j-1.5)*.171)
		var edge := Vector3.RIGHT*1.18
		g._tube([p-edge,p+edge],[.096,.096],HONEY if j%2==0 else Color("b66737"),8)
	# Slip the remaining corner of the old blanket across the two place settings.
	var corner := BOARD+Vector3.UP*.057
	for j in 9:
		var a := corner+Vector3((j-4.5)*.066,0,0)
		var b := a+Vector3.RIGHT*.066
		var tint := HEM if j in [0,8] else BLUE
		_panel(g,a-Vector3.BACK*.341,b-Vector3.BACK*.341,b+Vector3.BACK*.381,a+Vector3.BACK*.381,tint)
		for i in 6:
			var u := Vector3(0,-.054*i,.381+.013*sin(j*1.6))
			var v := Vector3(0,-.054*i,.381+.013*sin((j+1)*1.6))
			_panel(g,a+u,b+v,b+v-Vector3.UP*.054,a+u-Vector3.UP*.054,
				CREAM if i>=2 and i<=4 and j>=4 and j<=6 else tint)
	_lantern(g)
	# A blue star cutting in the small green glass bottle.
	var vase := BOARD+Vector3(.955,.075,-.079)
	g._tube([vase,vase+Vector3.UP*.167,vase+Vector3.UP*.21,vase+Vector3.UP*.3],
		[.081,.096,.039,.036],Color("2b9a8e"),12)
	for i in 3:
		var bud := vase+Vector3((i-1)*.11,.47+.074*sin(i*3.7),.03*cos(i))
		g._tube([vase+Vector3.UP*.263,bud],[.012,.008],Shape.LEAVES[1],5)
		g._flower(bud,.117,Color("849dff"))

func _lantern(g: Shape) -> void:
	var up := Vector3.UP
	var metal := Color("78442c")
	g._tube([WICK-up*.16,WICK-up*.103],[.134,.109],metal,12)
	g._tube([WICK+up*.117,WICK+up*.19,WICK+up*.23],[.152,.079,.058],COPPER,12)
	for side in [-1,1]:
		var edge: Vector3 = WICK+Vector3.RIGHT*.123*side
		g._tube([edge-up*.114,edge+up*.12],[.015,.012],metal,5)
		g._tube([edge+up*.13,edge+up*.278,WICK+up*.32],[.011,.012,.011],metal,6)
	var globe := Shape.new()
	globe._dome(WICK,Vector3(.111,.143,.111),Color("ffdf8a"),0.0,2.1,14)
	var cover := _piece("TableGlass",globe,_paint)
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp = OmniLight3D.new()
	_lamp.name = "SupperLight"
	_lamp.position = WICK+Vector3(0,.015,.066)
	_lamp.light_color = Color("ffcf83")
	_lamp.light_size = .11
	_lamp.omni_range = 3.85
	_lamp.omni_attenuation = 1.08
	_lamp.shadow_enabled = true
	_lamp.shadow_blur = 1.72
	_lamp.shadow_bias = .025
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 43
	_lamp.distance_fade_shadow = 35
	_lamp.distance_fade_length = 13
	add_child(_lamp)

func _meal(g: Shape, at: Vector3, side: float) -> void:
	var up := Vector3.UP
	at += up*.05
	# Pottery with a glazed blue ring, tomato broth, herbs and two wooden spoons.
	g._tube([at,at+up*.027,at+up*.088,at+up*.15],[.083,.112,.173,.2],CREAM,20)
	g._tube([at+up*.112,at+up*.133],[.189,.196],BLUE,20)
	g._tube([at+up*.15,at+up*.156],[.18,.18],Color("ef4926"),20)
	for i in 4:
		var p := at+up*.16+g._dir(i*2.39)*.085
		g._dome(p,Vector3(.03,.012,.019),Shape.LEAVES[2] if i%2 else Color("ffae39"))
	g._tube([at+up*.16,at+Vector3(.24*side,.236,.07)],[.013,.023],WOOD,8)
	var wisps := Shape.new()
	var arc: Array[Vector3] = []
	var radii: Array[float] = []
	for j in 16:
		var t := j/15.0
		arc.append(Vector3(.018*sin(t*6.7),t*.263,.01*t))
		radii.append(.001 + .009*sin(PI*t))
	wisps._tube(arc,radii,CREAM,5)
	var mist := StandardMaterial3D.new()
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.albedo_color = Color("fff3db80")
	for i in 2:
		var wisp := _piece("Steam%d"%_steam.size(),wisps,mist)
		wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wisp.visibility_range_end = 16
		_steam.append(wisp)
