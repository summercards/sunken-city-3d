extends Node3D
## The west stairs carry a trail of blue stars from the first newel to the sea.
## The rail stays in GroveDeck. All of this growth is a single visual surface.
const Plant := preload("res://src/facilities/grove_geometry.gd")
const Deck := preload("res://src/facilities/grove_deck.gd")
const WEST := -16.5
const END := -2.4
const OUT := 11.28
const LEAF := [Color("266e52"),Color("4f9959"),Color("8fbe52"),Color("c2dc6a")]
const SKY := Color("79b8e8")
const CREAM := Color("fff3d0")
const STEPS := 84
var _vine := MeshInstance3D.new()
var _growth := Vector3i(-1,-1,-1)
var flowers := 0
var buds := 0

func configure(paint: ShaderMaterial) -> void:
	name = "BlueStarTrail"
	_vine.name = "WestRail"
	_vine.material_override = paint
	_vine.extra_cull_margin = .13
	add_child(_vine)
	hide()

func target() -> Vector3:
	return transform * Vector3(-15.47,Deck.TOP+.64,OUT+.29)

func eye() -> Vector3:
	return target()+transform.basis * Vector3(-1.12,.79,2.17)

func observe(life: Dictionary) -> void:
	var stage := int(life.stage)
	var wait := maxi(0,int(life.wait))
	var length := 0
	if stage == 1: length = 8+8*mini(1,life.days)
	if stage == 2: length = 26+14*mini(3,life.days)
	if stage >= 3: length = STEPS
	var bud_days := 5 if stage >= 4 else (mini(wait,5) if stage == 3 else 0)
	var bloom_days := 7 if stage >= 5 else (mini(wait,7) if stage == 4 else 0)
	var growth := Vector3i(length,bud_days,bloom_days)
	if growth == _growth: return
	_growth = growth
	flowers = 0
	buds = 0
	visible = length > 0
	if not visible:
		_vine.mesh = null
		return
	var g := Plant.new()
	var stem: Array[Vector3] = []
	var widths: Array[float] = []
	for j in 11:
		var angle := TAU*j*.15
		stem.append(Vector3(WEST-.09*sin(angle),Deck.TOP-.04+.072*j,OUT-.09*cos(angle)))
		widths.append(.032)
	# Each leaf stays in the same place as the tip advances. A bud can open
	# without moving the adjacent leaves or changing any world random stream.
	for i in length:
		var p := _rail(i)
		stem.append(p)
		widths.append(.028 if i<length-1 else .012)
		var axis := g._dir(i*2.4)
		var light := 1 if i >= length-3 else 0
		for j in 3:
			var side := axis.rotated(Vector3.UP,j*2.12)
			var leaf := side * (.235+.065*sin(i*1.7+j)) + Vector3.UP*(.06+.15*cos(i+j))
			g._leaf(p,p+leaf,.094,LEAF[light+(i+j)%3],.64)
		if i%6 == 3: _fall(g,p,i)
		if i%2 == 0:
			var head := p+Vector3(.048*sin(i),.065+.106*cos(i*1.6),.22)
			_tip(g,p,head,i,.155+.036*cos(i*1.5))
	g._tube(stem,widths,LEAF[0],5)
	_vine.mesh = g.bake()

# Follow the outside face of both sloping rails. Leave the low pier open.
func _rail(i: int) -> Vector3:
	var x := lerpf(WEST,END,float(i)/(STEPS-1))
	var height := lerpf(Deck.TOP,Deck.MID,clampf((x+14.8)/2.8,0,1))
	height = lerpf(height,Deck.LOW,clampf((x+5.2)/2.8,0,1))
	return Vector3(x,height+.68+.085*sin(i*.86),OUT+.082*cos(i*.86))

func _fall(g: Plant, top: Vector3, i: int) -> void:
	# Vary the length between posts, then stop short of the waves.
	var drop := minf(.86+.46*sin(i*.78),top.y-Deck.SEA-.37)
	var count := maxi(4,ceili(drop/.12))
	var path: Array[Vector3] = [top]
	var radii: Array[float] = [.021]
	for j in count:
		var u := (j+1.0)/count
		var p := top+Vector3(.136*sin(u*4.6+i)*u,-drop*u,.19*sin(u*1.61)+.094)
		path.append(p)
		radii.append(.021-.012*u)
		for side in [-1,1]:
			var reach := Vector3(.23*side,-.16,.09*sin(i+j))*(1.0-.53*u)
			g._leaf(p,p+reach,.107-.056*u,LEAF[(i+j)%3],.81)
		if j%4==1:
			_tip(g,p,p+Vector3(.11*cos(j+i),-.03,.135),i,.152-.046*u)
	g._tube(path,radii,LEAF[0],4)

func _tip(g: Plant, base: Vector3, at: Vector3, i: int, size: float) -> void:
	var u := float(i)/STEPS
	if u*5.0>=_growth.y: return
	g._tube([base,at],[.014,.009],LEAF[1],4)
	if u*7.0>=_growth.z:
		buds += 1
		g._dome(at,Vector3(.33,.53,.35)*size,LEAF[3].lerp(SKY,.56),.22,0,6)
		for j in 3:
			g._leaf(at-Vector3.UP*size*.3,at+(g._dir(j*TAU/3)+Vector3.UP)*size*.47,size*.23,LEAF[2],.27)
		return
	flowers += 1
	# Match the crop's five blue rays and cream eye, but face out to sea.
	var tilt := Basis(Vector3.RIGHT,1.08+.28*sin(i*3.23))
	var first := g.v.size()
	for j in 5:
		var ray := g._dir(TAU*j/5.0+i*2.4)
		var tint := SKY.lerp(Color("566be5"),.35+.24*sin(i+j*.57))
		g._leaf(at,at+(ray+Vector3.UP*.32)*size,.43*size,tint,.24)
	for k in range(first,g.v.size()):
		g.v[k] = at+tilt*(g.v[k]-at)
		g.n[k] = tilt*g.n[k]
	g._dome(at+tilt*Vector3.UP*size*.14,Vector3.ONE*size*.275,CREAM,.19,0,7)
