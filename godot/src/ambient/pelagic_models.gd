extends RefCounted
## Unit length, snout towards +X. Shared indexed body lofts, swept fins and eye caps.
const SWIM := preload("res://shaders/pelagic.gdshader")
const PROFILES := {
	"dolphin":[[-.48,.009,0],[-.39,.022,0],[-.25,.046,0],[-.1,.079,.006],[.08,.102,0],[.21,.099,-.006],[.32,.079,-.012],[.37,.054,-.022],[.389,.028,-.045],[.48,.016,-.054],[.5,.002,-.054]],
	"shark":[[-.46,.015,0],[-.34,.026,0],[-.2,.059,.004],[0,.089,0],[.18,.096,0],[.32,.074,-.006],[.433,.042,-.012],[.5,.003,-.012]],
	"whale":[[-.46,.011,0],[-.41,.017,.002],[-.36,.024,.004],[-.30,.035,.006],
		[-.22,.054,.006],[-.16,.069,.004],[-.07,.085,.001],[.02,.097,0],[.11,.106,-.002],
		[.18,.11,0],[.25,.109,.005],[.34,.106,.011],[.407,.102,.016],[.451,.096,.019],
		[.474,.087,.022],[.487,.074,.024],[.496,.051,.027],[.5,.023,.03]],
	"silver":[[-.42,.013,0],[-.28,.04,0],[0,.096,0],[.2,.107,0],[.348,.088,0],[.499,.006,0]],
	"fish":[[-.416,.012,0],[-.345,.018,0],[-.22,.034,0],[-.06,.053,0],[.12,.066,0],[.24,.069,.001],[.345,.062,.002],[.422,.043,.004],[.486,.015,.01],[.5,.003,.012]]
}
const BACK := {"dolphin":"386181", "whale":"334652", "shark":"435867", "fish":"117394","silver":"174360"}
const FLANK := {"dolphin":"85afbc", "whale":"667786", "shark":"88a4a9", "fish":"87bac0","silver":"a1c5cc"}
var meshes := {}

func silver() -> ArrayMesh:
	if not meshes.has("silver"): meshes.silver = _shape("silver")
	return meshes.silver

func swimmer(kind: String) -> MeshInstance3D:
	if not meshes.has(kind): meshes[kind] = _shape(kind)
	var m := MeshInstance3D.new()
	m.mesh = meshes[kind]
	var mat := ShaderMaterial.new()
	mat.shader = SWIM
	mat.set_shader_parameter("whale",kind=="whale")
	mat.set_shader_parameter("glider",kind=="fish")
	mat.set_shader_parameter("lateral",kind in ["shark","fish"])
	m.material_override = mat
	m.extra_cull_margin = 2
	return m

func _shape(kind: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := Color(BACK[kind]).srgb_to_linear()
	var side := Color(FLANK[kind]).srgb_to_linear()
	var pearl := Color("dbe5d9").srgb_to_linear()
	var rings: Array = PROFILES[kind]
	var N := 8 if kind=="silver" else (44 if kind=="whale" else 24)
	for i in rings.size():
		var r: Array = rings[i]
		var prev: Array = rings[maxi(0,i-1)]
		var after: Array = rings[mini(rings.size()-1,i+1)]
		var slope: float = (after[1]-prev[1])/(after[0]-prev[0])
		var rise: float = (after[2]-prev[2])/(after[0]-prev[0])
		for j in N:
			var a := j * TAU/N
			var y := cos(a)
			var z := sin(a)
			var color := dark.lerp(side, smoothstep(.48,-.28,y+sin(r[0]*12)*.15))
			if kind != "whale": color = color.lerp(pearl, smoothstep(-.28,-.60,y))
			st.set_color(color)
			st.set_normal(Vector3(-slope-y*rise,y,z/.85).normalized())
			st.add_vertex(Vector3(r[0],r[2]+y*r[1],z*r[1]*.85))
			if i:
				var v := (i-1)*N+j
				var w := (i-1)*N+(j+1)%N
				for id in [v,v+N,w,w,v+N,w+N]: st.add_index(id)
	var base := rings.size()*N
	# Close both ends with flat caps. Ring normals stay smooth along the body.
	for end in [0,1]:
		var ring: Array = rings[0 if end==0 else -1]
		var start := base
		for j in N:
			var angle := j*TAU/N
			st.set_color(dark.lerp(side,.33))
			st.set_normal(Vector3.LEFT if end==0 else Vector3.RIGHT)
			st.add_vertex(Vector3(ring[0],ring[2]+ring[1]*cos(angle),ring[1]*.85*sin(angle)))
			if j>=2:
				st.add_index(start)
				st.add_index(start+j-1+end)
				st.add_index(start+j-end)
		base += N
	if kind == "shark":
		base = _fin(st,base,[[.10,.065],[.015,.19],[-.026,.216],[-.022,.13],[-.06,.068]],dark)
		base = _fin(st,base,[[-.36,.01],[-.5,.148],[-.45,.01],[-.5,-.086],[-.37,-.008]],dark)
		base = _fin(st,base,[[-.228,.044],[-.28,.085],[-.29,.036]],dark)
	elif kind == "dolphin":
		base = _fin(st,base,[[.06,.089],[-.009,.161],[-.077,.188],[-.06,.125],[-.094,.076]],dark)
	elif kind == "whale":
		base = _fin(st,base,[[-.082,.073],[-.121,.092],[-.148,.096],[-.17,.088],[-.209,.052]],dark)
		for j in 3:
			var x := -.193-j*.038
			var y := .067-j*.01
			base = _fin(st,base,[[x,y-.01],[x-.025,y+.004],[x-.05,y-.024]],dark)
	elif kind=="fish":
		base = _fin(st,base,[[-.375,.012],[-.478,.083],[-.427,0],[-.5,-.154],[-.371,-.012]],dark)
		base = _fin(st,base,[[-.151,.032],[-.23,.08],[-.293,.019]],dark)
	else:
		base = _fin(st,base,[[-.32,.015],[-.49,.105],[-.428,0],[-.5,-.15],[-.32,-.014]],side)
	for sign_x in [-1,1]:
		if kind=="whale":
			base = _fin(st,base,[[-.36,.005],[-.38,.064],[-.407,.119],[-.451,.157],
				[-.492,.168],[-.47,.111],[-.469,.069],[-.5,.021],[-.457,0]],dark,sign_x,.085)
		elif kind=="dolphin":
			base = _fin(st,base,[[-.37,0],[-.392,.08],[-.465,.146],[-.454,.073],[-.50,.018],[-.45,0]],dark,sign_x)
		if kind == "fish":
			base = _fin(st,base,[[.259,.025],[.20,.167],[.065,.316],[-.112,.404],[-.25,.426],[-.207,.296],[-.10,.028]],side,sign_x,.23)
			base = _fin(st,base,[[-.09,.01],[-.25,.21],[-.33,.215],[-.25,.02]],side,sign_x,.06)
		elif kind!="silver":
			base = _fin(st,base,[[.221,.042],[.16,.141],[.022,.204],[.081,.12],[.093,.03]],dark,sign_x,-.49)
		var eye := Vector3(.305,-.023,.072)
		if kind == "whale": eye = Vector3(.234,-.036,.087)
		if kind=="silver": eye = Vector3(.365,.016,.066)
		if kind=="fish": eye = Vector3(.372,.016,.046)
		eye.z *= sign_x
		var size := .015 if kind in ["fish","silver"] else (.005 if kind=="whale" else .009)
		for k in 9:
			var t := TAU*k/9.0
			st.set_color(Color(.005,.01,.014))
			st.set_normal(Vector3(0,0,sign_x))
			st.add_vertex(eye + Vector3(cos(t),sin(t),0)*size)
			if k>=2:
				st.add_index(base)
				st.add_index(base+k if sign_x>0 else base+k-1)
				st.add_index(base+k-1 if sign_x>0 else base+k)
		base += 9
	return st.commit()

# Convex sides meet on a slightly raised central ridge.
func _fin(st: SurfaceTool, start: int, outline: Array, color: Color, side := 0, drop := 0.0) -> int:
	var points := PackedVector3Array()
	var center := Vector3.ZERO
	for p in outline:
		var v := Vector3(p[0],p[1]*drop,p[1]*side) if side else Vector3(p[0],p[1],0)
		points.append(v)
		center += v / outline.size()
	for s in [-1,1]:
		var normal: Vector3 = Vector3(0,1,-drop*side).normalized()*s if side else Vector3.BACK*s
		var tip := center + normal*.009
		st.set_color(color)
		st.set_normal(normal)
		st.add_vertex(tip)
		for i in points.size():
			st.set_normal((normal+(points[i]-center).normalized()*.34).normalized())
			st.add_vertex(points[i])
			var j := (i+1)%points.size()
			var swap := (points[i]-tip).cross(points[j]-tip).dot(normal)>0.
			st.add_index(start)
			st.add_index(start+1+(j if swap else i))
			st.add_index(start+1+(i if swap else j))
		start += points.size()+1
	return start

var arm_mesh: ArrayMesh
var sprays := {}
func arm(index: int) -> MeshInstance3D:
	if not arm_mesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 81:
			for j in 21:
				st.set_uv(Vector2(j/20.0,i/80.0))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(j, i, 0))
				if i and j:
					var n := i*21+j
					for k in [n-22,n-21,n,n-22,n,n-1]: st.add_index(k)
		arm_mesh = st.commit()
		arm_mesh.custom_aabb = AABB(Vector3(-24,-5,-10),Vector3(48,46,20))
	var m := MeshInstance3D.new()
	m.mesh = arm_mesh
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/storm_arm.gdshader")
	mat.set_shader_parameter("curl", [0.9,0.45,1.0][index])
	mat.set_shader_parameter("mirror", -1.0 if index == 1 else 1.0)
	m.material_override = mat
	return m

func spray(blow: bool) -> MultiMeshInstance3D:
	if not sprays.has(blow):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = QuadMesh.new()
		mm.instance_count = 220 if blow else 48
		for i in mm.instance_count: mm.set_instance_transform(i,Transform3D.IDENTITY)
		mm.custom_aabb = AABB(Vector3(-1,-.2,-1),Vector3(2,1.5,2))
		sprays[blow] = mm
	var m := MultiMeshInstance3D.new()
	m.multimesh = sprays[blow]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/pelagic_spray.gdshader")
	mat.set_shader_parameter("blow",blow)
	mat.render_priority = 3
	m.material_override = mat
	return m
