extends Node3D
## Purely visual. Life owns the clock, the map supplies waterline and daylight.
## Positions below are metres above each city's sand datum. The full column,
## including its current-induced bend, must stay clear of the physical city.
const PARTICLE := preload("res://shaders/sunroom_underwater_particles.gdshader")
const PLANKTON := preload("res://shaders/coastal_plankton.gdshader")
const SOURCES := {
	# Stone pages and the edge of the sunken garden.
	"w1": [Vector3(-25,2.1,9), Vector3(0,2.1,9), Vector3(16,2.1,-6), Vector3(-10,2.1,-26)],
	# Library garden, platform, street entrance. The library has its own larger silver trail.
	"s1": [Vector3(-15,.48,12), Vector3(9.67,12.02,-16.432), Vector3(-1,.22,18)],
	# Keep the signed gaps between resonators unobstructed.
	"e1": [Vector3(5.39,.635,-23.174), Vector3(-6.985,3.34,-3.174), Vector3(-9,.34,-17), Vector3(6,.18,-10)],
	# Buoys at different depths, quay, stern and chain.
	"n1": [Vector3(-7,43.6,22), Vector3(7,37.6,12), Vector3(4,23.6,-5),
		Vector3(2,6.3,-7), Vector3(14.105,11.015,-34.49), Vector3(15.062,0,-41.704)],
}
const FIELD := Vector3(14,10,14)
const DRIFT := Vector3(9,6,9)
const MOTES := 196
const RETURN_COUNT := 52
const GRAINS := 35
var sites := PackedVector3Array()
var current: Vector3
var _level: float
var _code: String
var _width: float
var _speed: float
var _height: float
var _open_water: int
var _swarm: int
var _per_site: int
var _free: int
var _seeds := PackedVector3Array()
var _motes: MultiMeshInstance3D
var _foam: MultiMeshInstance3D
var _plankton: MultiMeshInstance3D
var _grains: MultiMeshInstance3D
var _trail: MultiMeshInstance3D
var _materials: Array[ShaderMaterial] = []


func setup(code: String, review: Dictionary, level: float, water_tint: Vector3) -> void:
	_level = level
	_code = code
	var ground := level - float(review.depth)
	for origin: Vector3 in SOURCES[code]:
		sites.append(origin + Vector3.UP*ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(code)
	for i in MOTES:
		_seeds.append(Vector3(rng.randf(), rng.randf(), rng.randf()))
	_motes = _batch("Motes", MOTES)
	_motes.custom_aabb = AABB(-FIELD, FIELD*2.0).grow(.12)
	match code:
		"w1":
			_flow(Vector3(.12,0,.035), 17, 5.4, .63, .15, 22)
			_bloom(102, Color("c4e697"), Color("ffce87"), .09, 1.38, rng)
			_grains = _batch("Sand", sites.size()*GRAINS)
			_grains.material_override.set_shader_parameter("opacity", .78)
		"s1":
			_flow(Vector3(.038,0,.082), 12, 5.0, .78, .125, 16)
			_bloom(74, Color("bbd4ec"), Color("fff1d5"), .08, 1.15, rng)
			for poi: Array in review.pois:
				if poi[0] == "还书口":
					var p: Array = poi[1]
					_trail = _batch("ReturnBubbles", RETURN_COUNT, true)
					_trail.position = Vector3(p[0], float(p[1])+ground, p[2])
					_trail.custom_aabb = AABB(Vector3(-2,-1,-1), Vector3(12,19,10))
		"e1":
			_flow(Vector3(-.09,0,.085), 20, 6.6, .62, .14, 24)
			_bloom(154, Color("4aeada"), Color("95d4ff"), .84, 1.7, rng)
		"n1":
			_flow(Vector3(.38,0,-.115), 26, 9.5, 1.15, .17, 32)
			_bloom(112, Color("84dfd6"), Color("dbfffa"), .14, 1.52, rng)
	_foam = _batch("Bubbles", sites.size()*_per_site + _free, true)
	for mat in _materials:
		mat.set_shader_parameter("water_level", level)
		mat.set_shader_parameter("uw_region_tint", water_tint)


func _flow(velocity: Vector3, count: int, height: float, speed: float, width: float, free: int) -> void:
	current = velocity
	_per_site = count
	_height = height
	_speed = speed
	_width = width
	_free = free


func _bloom(count: int, hue: Color, core: Color, glow: float, beat: float, rng: RandomNumberGenerator) -> void:
	_open_water = count
	_swarm = {"w1":13, "s1":8, "e1":26, "n1":12}[_code]
	_plankton = _batch("Plankton", count+sites.size()*_swarm, false, true)
	_plankton.custom_aabb = AABB(Vector3.ONE*(-24), Vector3.ONE*48)
	var mat := _plankton.material_override as ShaderMaterial
	mat.set_shader_parameter("mantle", hue)
	mat.set_shader_parameter("nucleus", core)
	mat.set_shader_parameter("luminescence", glow)
	mat.set_shader_parameter("beat", beat)
	for i in _plankton.multimesh.instance_count:
		_plankton.multimesh.set_instance_custom_data(i, Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))


func _batch(label: String, count: int, bubbles := false, living := false) -> MultiMeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = PLANKTON if living else PARTICLE
	if not living:
		mat.set_shader_parameter("bubble", bubbles)
		mat.set_shader_parameter("tidepool", bubbles and label == "ReturnBubbles")
		mat.set_shader_parameter("soft_contact_distance", .16)
		mat.set_shader_parameter("opacity", .96 if bubbles else .36)
		mat.set_shader_parameter("tint", Color(.87,.98,1) if bubbles else Color(.62,.82,.87))
	_materials.append(mat)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = living
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	batch.mesh = quad
	batch.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = batch
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(node)
	return node


func set_sunlight(day: float) -> void:
	for mat in _materials:
		mat.set_shader_parameter("sun_strength", day)
		if mat.shader == PARTICLE:
			mat.set_shader_parameter("gain", lerpf(.18,1.0,day))


func sample(eye: Vector3, t: float) -> void:
	if not is_visible_in_tree():
		return
	var depth := _level - eye.y
	if depth <= .02:
		if _foam.visible:
			for child in get_children():
				child.hide()
		return
	for mat in _materials:
		mat.set_shader_parameter("region_view_depth", depth)
	_plankton.material_override.set_shader_parameter("elapsed", t)
	if not _foam.visible:
		_motes.show()
		_plankton.show()
		_foam.show()
	_motes.position = eye
	_plankton.position = eye
	_foam.position = eye
	_suspension(eye,t)
	_columns(eye,t)
	if _trail != null:
		_trail.visible = eye.distance_to(_trail.position) < 62.0
		if _trail.visible:
			_return_stream(t)


# Wrap in world space. The fade is zero at BOTH edges so swimming and turning
# leave the particles in place, even when the nearest copy changes.
func _wrap(mm: MultiMesh, i: int, eye: Vector3, point: Vector3, extent: Vector3,
		size: float, color: Color) -> void:
	var p := (point-eye+extent).posmodv(extent*2.0)-extent
	var edge := extent-p.abs()
	color.a *= smoothstep(0.0,1.65,minf(edge.x,minf(edge.y,edge.z)))
	color.a *= smoothstep(.18,.58,_level-eye.y-p.y)
	mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE*size),p))
	mm.set_instance_color(i,color)


func _suspension(eye: Vector3, t: float) -> void:
	var tide := current*t
	for i in MOTES:
		var phase := i*2.4 + t*.38
		var point := _seeds[i]*FIELD*2.0 + tide*(.7+.11*(i%6))
		point += Vector3(.26*sin(phase), t*(.033+.008*(i%5)), .18*cos(phase))
		_wrap(_motes.multimesh,i,eye,point,FIELD,.026+.006*(i%7),Color(.9,1,.96,.38+.09*(i%5)))
	for i in _open_water:
		var s := _seeds[MOTES-1-i]
		var pulse := t*(.56+s.x*.55)+i*2.49
		var pos := s*DRIFT*2.0 + tide*(.62+s.z*.7)
		pos += Vector3(.23*cos(pulse), .17*sin(pulse)+t*(s.y-.4)*.12, .22*sin(.7*pulse))
		# Loose streaks of organisms, denser closer to the resonators in E1.
		var patch := .72+.28*sin(pos.z*.58+pos.y*.81)
		if _code == "e1":
			patch *= .53 + .47*smoothstep(22,48,_level-eye.y)
		_wrap(_plankton.multimesh,i,eye,pos,DRIFT,.088+.147*s.x*s.x,Color(1,1,1,patch))
	for i in _free:
		var s := _seeds[i+32]
		var pos := s*DRIFT*2.0 + tide
		pos += Vector3(.13*sin(i+t), t*(.27+.28*s.x), .12*cos(i-t))
		_wrap(_foam.multimesh,i,eye,pos,DRIFT,.064+s.z*.086,Color(.92,1,1,.64))


func _columns(eye: Vector3, t: float) -> void:
	var n := _free
	var sand := 0
	var living := _open_water
	var axis := current.normalized()
	for index in sites.size():
		var site := sites[index]
		var distance := eye.distance_to(site)
		if distance >= 42:
			continue
		var weight := 1.0-smoothstep(23,42,distance)
		for j in _per_site:
			# A few irregular bursts per cycle. Keep drift and orbit inside
			# the surveyed open cylinder, even at the fastest current.
			var i := index*_per_site+j
			var s := _seeds[i]
			var age := fposmod(t*_speed*(.8+.45*s.z)/_height + index*.276 + floor(j/4.0)*.213+s.x*.085,1.0)
			var orbit := i*2.4 + age*12.0
			var bend := current*(1.05*age)
			var offset := Vector3(sin(orbit),0,cos(.89*orbit))*(.056+.106*s.y)
			var pos := site + Vector3.UP*(.12+age*_height) + bend + offset
			var size := _width*(.62+.78*s.z)*(.89+.31*age)
			var fade := weight*smoothstep(.0,.052,age)*(1.0-smoothstep(.69,1.0,age))
			_foam.multimesh.set_instance_transform(n,Transform3D(Basis.from_scale(Vector3.ONE*size),pos-eye))
			_foam.multimesh.set_instance_color(n,Color(.93,1,1,fade))
			n += 1
		if distance < 19:
			# A loose, circling shoal rides the local upwelling. The animal
			# phase and mantle color stay with the site as other cells retire.
			for j in _swarm:
				var k := index*_swarm+j
				var s := _seeds[k]
				var phase := t*(.29+s.x*.22)+index*2.23
				var orbit := phase+TAU*s.y
				var offset := Vector3(cos(orbit),0,sin(orbit))*(.23+.46*s.x)
				var y := .85+3.25*s.z+.38*sin(phase+2.2*s.z)
				var pos := site+offset+Vector3.UP*y+current*.22*sin(phase)
				var size := (.11+.16*s.y)*(.81 if _code == "s1" else 1.0)
				var fade := (.62+.26*s.z)*(1.0-smoothstep(11,19,distance))
				var mm := _plankton.multimesh
				mm.set_instance_transform(living,Transform3D(Basis.from_scale(Vector3.ONE*size),pos-eye))
				mm.set_instance_custom_data(living,Color(s.x,s.y,s.z,_seeds[k+1].y))
				mm.set_instance_color(living,Color(1,1,1,fade))
				living += 1
		if _grains != null and distance < 23:
			for j in GRAINS:
				var s := _seeds[index*GRAINS+j]
				var age := fposmod(.156*t+index*.43+s.x*.36+floor(j/12.0)*.30,1.0)
				var pos := site + axis*(age*1.64-.41)+Vector3(0,.075+sin(PI*age)*(.33+.93*s.y),s.z-.5)
				var fade := weight*(1.0-smoothstep(14,23,distance))*sin(PI*age)
				var size := .067+.136*s.z
				_grains.multimesh.set_instance_transform(sand,Transform3D(Basis.from_scale(Vector3.ONE*size),pos))
				_grains.multimesh.set_instance_color(sand,Color(1,.56,.17,fade))
				sand += 1
	_plankton.multimesh.visible_instance_count = living
	_foam.multimesh.visible_instance_count = n
	if _grains != null:
		_grains.visible = sand > 0
		_grains.multimesh.visible_instance_count = sand


func return_center(age: float) -> Vector3:
	# Leave the left edge of the book, curving out towards the open plaza.
	return Vector3(-.72 + 7.2*smoothstep(2,16,age), age, .24 + 5.2*smoothstep(0,11,age))


func _return_stream(t: float) -> void:
	var mm := _trail.multimesh
	for i in RETURN_COUNT:
		var age := fposmod(t*(.68+.047*(i%6)) + i*5.932, 16.0)
		var phase := i*1.72+age*2.1
		var plume := .07+.16*smoothstep(0.0,3.0,age)
		var p := return_center(age) + Vector3(sin(phase)*plume,0,cos(phase*.8)*plume)
		var fade := smoothstep(0,.25,age)*(1.0-smoothstep(13,16,age))
		var size := .10+.028*(i%5)+.006*age
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE*size),p))
		mm.set_instance_color(i, Color(.95,1,1,fade))
