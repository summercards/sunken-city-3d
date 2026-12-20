extends Node3D
## 夜光水母在两处岸边回游。鱼群、航路、捕捉与存档都不读这些实例。
const Tube := preload("res://src/plant_authoring/geometry.gd")
const Pulse := preload("res://shaders/summer_jellies.gdshader")
# Distance along the shore, distance offshore, bell scale. Keep openings
# between the adults, with pairs of small bells tucked into their wake.
const SHOAL := [
	Vector3(0,0,1.05), Vector3(-2.52,-1.37,.71), Vector3(2.86,.6,.84),
	Vector3(1.47,-1.84,.48), Vector3(-1.65,1.94,.51), Vector3(-4.42,1.18,.92),
	Vector3(4.17,-1.95,.56), Vector3(-4.84,-.65,.36), Vector3(-3.63,3.2,.46),
	Vector3(1.93,3.28,.56), Vector3(-6.61,2.19,.68), Vector3(5.34,1.93,.43),
	Vector3(-6.27,-1.18,.45), Vector3(5.97,-.43,.62)]
const HUES := [Color("54efff"),Color("a592ff"),Color("50ffd6"),Color("ff9ccf")]
var _water: Node3D
var _bays: Array[MultiMeshInstance3D] = []
var _body: ArrayMesh
var _paint := ShaderMaterial.new()
var _time := 0.0
var _reply := 10.0

func configure(roof: Node3D, home: Node3D, water: Node3D) -> void:
	hide()
	set_process(false)
	_water = water
	_paint.shader = Pulse
	if is_instance_valid(roof):
		# Same local reference as the timber stairs. Keep the water free of
		# attached visuals, even before the lower terrace has been repaired.
		var models := roof.get_node("Models") as Node3D
		_bay("WestStairs",models.to_global(Vector3(-1.3,0,14.5)),models.global_basis)
	if is_instance_valid(home):
		var pier := home.find_child("Landing_main",true,false) as Node3D
		if pier != null:
			var dock := pier.get_node("BoatPark") as Node3D
			_bay("HomePier",dock.global_position + pier.global_basis * Vector3(3.2,0,4.6),pier.global_basis)

func _bay(id: String, at: Vector3, axes: Basis) -> void:
	var bay := MultiMeshInstance3D.new()
	bay.name = id
	add_child(bay)
	at.y = _water.global_position.y
	bay.global_transform = Transform3D(axes.orthonormalized(),at)
	bay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bay.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	bay.visibility_range_end = 95.0
	_bays.append(bay)

func _arrive() -> void:
	_body = _make_mesh()
	_body.surface_set_material(0,_paint)
	for bay in _bays:
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.use_custom_data = true
		group.mesh = _body
		group.instance_count = SHOAL.size()
		group.custom_aabb = AABB(Vector3(-9,-3,-4),Vector3(18,5,10))
		bay.multimesh = group
		# Just the three brightest bells throw light onto the moving surface.
		for i in 3:
			var light := OmniLight3D.new()
			light.light_color = HUES[i]
			light.omni_range = 3.4
			light.omni_attenuation = 1.45
			light.distance_fade_enabled = true
			light.distance_fade_begin = 32.0
			light.distance_fade_length = 10.0
			bay.add_child(light)

func sync(snapshot: Dictionary) -> void:
	var hour := float(snapshot.hour)
	var active: bool = snapshot.season == "summer" and (hour>=19.0 or hour<5.0)
	if active == visible: return
	visible = active
	set_process(active)
	_reply = 10.0
	if not active: return
	if _body == null: _arrive()
	_process(0.0)

func respond() -> void:
	if visible: _reply = 0.0

func camera_target() -> Vector3:
	return _bays[0].to_global(Vector3(-.42,-.15,.2))

func camera_eye() -> Vector3:
	return camera_target() + _bays[0].global_basis * Vector3(2.3,3.4,6.15)

func _process(delta: float) -> void:
	_time += delta
	_reply += delta
	for index in _bays.size():
		var bay := _bays[index]
		for i in SHOAL.size():
			var site: Vector3 = SHOAL[i]
			var phase := _time * (1.8+.23*sin(i*4.1)) + i*2.3 + index*2.1
			var pulse := pow(.5+.5*sin(phase),2.0)
			var elapsed := _reply - .235*i
			var call := smoothstep(0.0,.24,elapsed)*(1.0-smoothstep(.24,1.42,elapsed))
			var drift := _time*.35 + 1.76*i + index
			var point := Vector3(site.x+.28*cos(drift),0,site.y+.23*sin(drift*.91))
			var world := bay.to_global(point)
			var sample: Vector3 = _water.sample_surface(Vector2(world.x,world.z))
			# Hold the crown at the waterline. The skirt and arms are below it.
			point.y = sample.x - site.z*(.43 - .09*pulse - .06*call)
			var axes := Basis.from_euler(Vector3(-.24+.1*cos(drift),i*1.4+.18*sin(drift),.31*sin(drift)))
			bay.multimesh.set_instance_transform(i,Transform3D(axes.scaled(Vector3.ONE*site.z),point))
			bay.multimesh.set_instance_custom_data(i,Color(phase,pulse,call,float(i%4)))
			if i < 3:
				var light := bay.get_child(i) as OmniLight3D
				light.position = Vector3(point.x,sample.x+.56,point.z)
				light.light_energy = site.z*(1.65+1.1*pulse+4.6*call)

# One indexed mesh shared by both shoals. Bell UV.y goes from 0 to 1;
# the four folded oral arms and fine tentacles use UV.y > 1.
func _make_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var triangles := PackedInt32Array()
	const SEGMENTS := 48
	for j in 13:
		var t := j/12.0
		var pitch := t*1.78
		for i in SEGMENTS+1:
			var a := TAU*i/SEGMENTS
			var side := Vector3(cos(a),0,sin(a))
			var edge := pow(t,6.0)*cos(12.0*a)
			vertices.append(side*sin(pitch)*(.728+.027*edge) + Vector3.UP*(.58*cos(pitch)+.048*edge))
			normals.append((side*sin(pitch)+Vector3.UP*cos(pitch)).normalized())
			uv.append(Vector2(float(i)/SEGMENTS,t))
			if j>0 and i>0:
				var k := vertices.size()-1
				triangles.append_array(PackedInt32Array([k-SEGMENTS-2,k-1,k,k-SEGMENTS-2,k,k-SEGMENTS-1]))
	for i in 16:
		var a := TAU*i/16.0
		var arm := i%4==0
		var path: Array[Vector3] = []
		var radii: Array[float] = []
		var span := .86+.39*cos(i*2.4)+(.34 if arm else 0.0)
		for j in 13:
			var t := j/12.0
			var azimuth := a+(.96 if arm else .21)*t
			var side := Vector3(cos(azimuth),0,sin(azimuth))
			var width := .19 if arm else .66
			path.append(side*(width-.14*t+.07*sin(t*8+a)*t) + Vector3.DOWN*(.04+span*t))
			radii.append((.115+.04*sin(t*17+a) if arm else .022)*(1.0-.81*t))
		Tube.append_tube(path,radii,5,vertices,normals,triangles)
		for n in range(uv.size(),vertices.size()):
			uv.append(Vector2(1.0 if arm else .0,1.1+maxf(.0,-vertices[n].y)/span))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
