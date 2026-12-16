extends Skeleton3D
## One integrated torso/pelvis/limb body surface driven by the original 21-bone rig.
## The old four-region query ports remain as read-only views into this one mesh.
const Dimensions = preload("res://src/avatar/avatar_dimensions.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")
const Morphology = preload("res://src/avatar/avatar_morphology.gd")
const SIDES := 24

var _chains: Dictionary = {}
var _body_mesh: MeshInstance3D
var _normals := PackedVector3Array()
var _shape: Dictionary = {}
var _appearance: Dictionary
var _girth := 1.0
var _arm_girth := 1.0
var _leg_length := 1.0

# Build vertices in the fitted, relaxed pose. The inverse of that pose is
# attached to each skin helper, never to root or to the gameplay markers.
func fit_body(shape: Dictionary) -> void:
	var fit := shape.duplicate()
	fit.erase("head")
	fit.erase("head_width")
	if fit == _shape: return
	_shape = fit
	_girth = shape.limb
	_arm_girth = shape.arm
	_leg_length = shape.leg_length
	for id in _chains:
		var chain: Dictionary = _chains[id]
		var arm := str(id).begins_with("arm")
		var side: int = int(chain.side)
		var girth := _arm_girth if arm else _girth
		var length: float = shape.arm_length if arm else _leg_length
		var scale3 := Vector3(girth, length, girth)
		var origin := Morphology.shoulder(side,shape) if arm else Vector3(side*float(shape.hip),shape.hip_y,0)
		var upper := Transform3D(Basis(Vector3.BACK, side*float(shape.arm_rest) if arm else 0.0),origin)
		var lower := upper * Transform3D(Basis(Vector3.BACK, side*Morphology.REST_ELBOW_OUT if arm else 0.0),Vector3.DOWN*chain.lengths.x*length)
		var tip := lower * get_bone_rest(chain.tip)
		tip.origin = lower * Vector3(0,-chain.lengths.y*length,get_bone_rest(chain.tip).origin.z)
		var size := lerpf(1.0,girth,0.68 if arm else 0.50)
		var fitted := [upper.scaled_local(scale3),lower.scaled_local(scale3),tip.scaled_local(Vector3(size,1,size))]
		chain.binds = []
		for bone in [chain.upper_skin,chain.lower_skin,chain.tip]:
			var xf: Transform3D = fitted[chain.binds.size()]
			_body_mesh.skin.set_bind_pose(bone,(tip if bone == chain.tip else xf).affine_inverse())
			chain.binds.append(xf * get_bone_global_rest(bone).affine_inverse())
	_rebuild_body()

func configure(actor) -> void:
	name = "LimbSkeleton"
	add_bone("root")
	set_bone_rest(0, Transform3D.IDENTITY)
	for row in [["arm.L",actor.left_arm,actor.left_elbow,actor.left_elbow.get_node("Hand"),Dimensions.UPPER_ARM,Dimensions.LOWER_ARM,-1.0],
		["arm.R",actor.right_arm,actor.right_elbow,actor.right_elbow.get_node("Hand"),Dimensions.UPPER_ARM,Dimensions.LOWER_ARM,1.0],
		["leg.L",actor.left_leg,actor.left_knee,actor.left_knee.get_node("Foot"),Dimensions.THIGH,Dimensions.SHIN,-1.0],
		["leg.R",actor.right_leg,actor.right_knee,actor.right_knee.get_node("Foot"),Dimensions.THIGH,Dimensions.SHIN,1.0]]:
		var id: String = row[0]
		var upper := _bone(id+".upper", 0, row[1].transform)
		var lower := _bone(id+".lower", upper, row[2].transform)
		var tip := _bone(id+".tip", lower, row[3].transform)
		var upper_skin := _bone(id+".upper_skin", upper, Transform3D.IDENTITY)
		var lower_skin := _bone(id+".lower_skin", lower, Transform3D.IDENTITY)
		_chains[id] = {"upper":upper,"lower":lower,"tip":tip,"upper_skin":upper_skin,"lower_skin":lower_skin,
			"controls":[weakref(row[1]),weakref(row[2]),weakref(row[3])],"lengths":Vector2(row[4],row[5]),"side":row[6]}
	reset_bone_poses()
	var skin := Skin.new()
	for bone in get_bone_count(): skin.add_bind(bone, get_bone_global_rest(bone).affine_inverse())
	_body_mesh = MeshInstance3D.new()
	_body_mesh.name = "AvatarBodyUnified"
	_body_mesh.skin = skin
	_body_mesh.custom_aabb = AABB(Vector3(-2,-1.5,-2),Vector3(4,4.5,4))
	add_child(_body_mesh)
	_body_mesh.skeleton = _body_mesh.get_path_to(self)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/avatar_limb.gdshader")
	_body_mesh.material_override = mat
	_body_mesh.set_meta("avatar_part", "body")
	# Character.build applies the first complete profile after creating gear.

func _bone(id: String, parent: int, rest: Transform3D) -> int:
	var bone := get_bone_count()
	add_bone(id)
	set_bone_parent(bone, parent)
	set_bone_rest(bone, rest)
	return bone

func sync_pose() -> void:
	for id in _chains:
		var chain: Dictionary = _chains[id]
		var upper: Node3D = chain.controls[0].get_ref()
		var lower: Node3D = chain.controls[1].get_ref()
		var tip: Node3D = chain.controls[2].get_ref()
		if upper == null or lower == null or tip == null: continue
		set_bone_pose(chain.upper, upper.transform)
		set_bone_pose(chain.lower, lower.transform)
		set_bone_pose(chain.tip, tip.transform)
		var arm := str(id).begins_with("arm")
		var girth := _arm_girth if arm else _girth
		var lower_scale: float = absf(tip.position.y)/chain.lengths.y if arm else _leg_length
		set_bone_pose_scale(chain.upper_skin, Vector3(girth, absf(lower.position.y)/chain.lengths.x, girth))
		set_bone_pose_scale(chain.lower_skin, Vector3(girth, lower_scale, girth))

func apply_appearance(raw: Dictionary) -> void:
	_appearance = Catalog.effective(raw)
	if _body_mesh == null: return
	var mat: ShaderMaterial = _body_mesh.material_override
	mat.set_shader_parameter("body_scale", Dimensions.SCALE)
	mat.set_shader_parameter("skin_color", Catalog.color(_appearance,"skin"))
	mat.set_shader_parameter("cloth_color", Color("#c0d9e8") if _appearance.top=="vest" else Catalog.color(_appearance,"top_color"))
	mat.set_shader_parameter("trouser_color", Catalog.color(_appearance,"bottom_color"))
	mat.set_shader_parameter("shoe_color", Catalog.color(_appearance,"shoe_color"))
	mat.set_shader_parameter("sole_color", Color("#403b43") if _appearance.shoes=="dress" else Color("#f6edd9"))
	mat.set_shader_parameter("sleeve_end", 0.315 if _appearance.top=="vest" else 0.115)
	mat.set_shader_parameter("trouser_end", 0.18 if _appearance.bottom=="shorts" else 1.0)
	mat.set_shader_parameter("shoe_start", 0.303 if _appearance.shoes=="boots" else 0.341)
	mat.set_shader_parameter("sneakers", _appearance.shoes=="sneakers")
	mat.set_shader_parameter("base_color", Catalog.color(_appearance,"top_color"))
	mat.set_shader_parameter("striped", _appearance.top=="stripe")

func _profile(id: String) -> Array[Vector4]:
	# Authored in reference units: the joint positions divide out SCALE, the
	# literal offsets below stay reference-sized, and _scaled applies it once.
	var knee: float=_chains[id].lengths.x/Dimensions.SCALE
	var end: float=(_chains[id].lengths.x+_chains[id].lengths.y)/Dimensions.SCALE
	if id.begins_with("arm"):
		return _scaled([Vector4(0.05,0.035,0.034,0),
			Vector4(0.08,0.034,0.032,0),Vector4(0.105,0.033,0.031,0),Vector4(0.115,0.032,0.030,0),
			Vector4(knee-0.045,0.031,0.029,0),Vector4(knee-0.032,0.0305,0.029,0),Vector4(knee-0.020,0.030,0.0285,0),
			Vector4(knee-0.010,0.0295,0.028,0),Vector4(knee,0.029,0.028,0),Vector4(knee+0.010,0.029,0.028,0),
			Vector4(knee+0.020,0.029,0.028,0),Vector4(knee+0.032,0.029,0.028,0),Vector4(knee+0.045,0.0285,0.0275,0),
			Vector4(0.25,0.028,0.027,0),Vector4(0.285,0.025,0.025,0.001),Vector4(end-0.041,0.023,0.024,0.002),
			Vector4(end-0.027,0.023,0.026,0.003),Vector4(end-0.014,0.024,0.030,0.005),Vector4(end,0.026,0.035,0.006),
			Vector4(end+0.013,0.026,0.036,0.006),Vector4(end+0.025,0.024,0.035,0.005),
			Vector4(end+0.035,0.021,0.031,0.004),Vector4(end+0.042,0.016,0.025,0.003),
			Vector4(end+0.046,0.010,0.016,0.002),Vector4(end+0.048,0,0,0.002)])
	return _scaled([Vector4(0.078,0.041,0.040,0),
		Vector4(0.10,0.038,0.036,0),Vector4(0.15,0.034,0.033,0),
		Vector4(knee-0.04,0.033,0.0315,0),Vector4(knee-0.025,0.0325,0.031,0),Vector4(knee-0.012,0.032,0.031,0),
		Vector4(knee,0.032,0.031,0),Vector4(knee+0.012,0.032,0.031,0),Vector4(knee+0.025,0.0325,0.031,0),
		Vector4(knee+0.04,0.033,0.031,0),Vector4(knee+0.065,0.034,0.031,0),
		Vector4(end-0.094,0.032,0.031,0),Vector4(end-0.074,0.030,0.029,0),
		Vector4(end-0.054,0.029,0.029,0.001),Vector4(end-0.043,0.030,0.031,0.002),
		Vector4(end-0.032,0.032,0.036,0.004),Vector4(end-0.022,0.034,0.042,0.007),
		Vector4(end-0.014,0.036,0.049,0.012),Vector4(end-0.006,0.038,0.059,0.021),
		Vector4(end,0.039,0.067,0.028),Vector4(end+0.007,0.040,0.072,0.032),
		Vector4(end+0.014,0.040,0.074,0.034),Vector4(end+0.024,0.040,0.075,0.034),
		Vector4(end+0.030,0.039,0.074,0.034),Vector4(end+0.033,0.037,0.072,0.034),
		Vector4(end+0.035,0.033,0.068,0.034),Vector4(end+0.035,0,0,0.034)])

## Limb profiles are authored at reference scale; the skeleton itself is real metres.
func _scaled(rows: Array) -> Array[Vector4]:
	var out: Array[Vector4]=[]
	for row in rows: out.append(Vector4(row.x,row.y,row.z,row.w)*Dimensions.SCALE)
	return out

func _weights(d: float, chain: Dictionary, arm: bool) -> Vector4:
	var k:=Dimensions.SCALE
	var end: float=chain.lengths.x+chain.lengths.y
	var offset := (d-end)/k
	var distal := smoothstep(-0.064, 0.0, offset) if arm else smoothstep(-0.090, 0.0, offset)
	var yoke := 1.0 - smoothstep(0.016, 0.085, d/k) if arm else 1.0 - smoothstep(0.012, 0.095, d/k)
	var bend:=smoothstep(chain.lengths.x-0.045*k,chain.lengths.x+0.045*k,d)
	return Vector4((1-bend)*(1-distal)-yoke,bend*(1-distal),distal,yoke)

## 在同一圈上塑出朝掌内的拇指根和宽鞋头，末端仍是焊接的单个极点。
func _section(p: Vector4, angle: float, arm: bool, side: float, end: float) -> Vector3:
	var x := cos(angle)
	var z := sin(angle)
	var d := (p.x - end) / Dimensions.SCALE
	var point := Vector3(x * p.y, -p.x, p.w + z * p.z)
	if arm:
		var thumb := smoothstep(-0.024, 0.001, d) * (1.0 - smoothstep(0.007, 0.030, d))
		thumb *= pow(maxf(0.0, z * 0.8 - x * side * 0.6), 8.0)
		point += Vector3(-side * 0.010, 0.0, 0.012) * thumb * Dimensions.SCALE
	else:
		# The back of the seated thigh must clear the bench, even on wide builds.
		var thigh := 1.0 - smoothstep(0.05, 0.15, p.x / Dimensions.SCALE)
		if z < 0.0: point.z *= 1.0 - 0.36 * thigh
		var sole := smoothstep(-0.033, 0.006, d)
		point.x *= 1.0 + sole * (0.45 * z * z + 0.13 * z)
	return point

# Rings run clockwise as seen from above, from the collar down. Every branch
# takes over an existing boundary loop; no duplicated seam vertices or end caps.
const BELT := 32
const K := Dimensions.SCALE
const SHIRT := Color(0,0,0,0)
const PANTS := Color(0,0,1,0)
const NECK := Color(0,0,0,1)
const ARM := Color(1,0,0,0)
const LEG := Color(0,1,1,0)
var _vertices := PackedVector3Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _color := PackedColorArray()
var _bones := PackedInt32Array()
var _weights_buffer := PackedFloat32Array()
var _indices := PackedInt32Array()
var _regions := {}

func _vertex(point: Vector3, mask: Color, tex: Vector2, dist := Vector2.ZERO, chain := {}, w := Vector4(0,0,0,1)) -> int:
	var index := _vertices.size()
	_vertices.append(point)
	_color.append(mask)
	_uv.append(tex)
	_uv2.append(dist)
	_bones.append_array(PackedInt32Array([chain.get("upper_skin",0),chain.get("lower_skin",0),chain.get("tip",0),0]))
	_weights_buffer.append_array(PackedFloat32Array([w.x,w.y,w.z,w.w]))
	return index

func _strip(a: PackedInt32Array, b: PackedInt32Array) -> void:
	for j in maxi(a.size(),b.size()):
		var n := j+1
		var x := a[j%a.size()]
		var y := b[j%b.size()]
		var u := a[n%a.size()]
		var v := b[n%b.size()]
		if x<0 or y<0 or u<0 or v<0: continue
		if y!=v: _indices.append_array(PackedInt32Array([x,y,v]))
		if x!=u: _indices.append_array(PackedInt32Array([x,v,u]))

func _trunk() -> Dictionary:
	var f := _shape
	var rows: Array[Vector3] = []
	var masks: Array[Color] = []
	var seam := 0
	for y in [0.848,0.824]:
		rows.append(Vector3(y,0.043,0.042)*K)
		masks.append(NECK)
	var collar := Morphology.shirt_rings()
	collar.reverse()
	# Keep four courses between the shoulder crown and the armpit across
	# different leg lengths. The remaining courses follow the original hem.
	var shoulder_y := Morphology.shoulder(1,f).y
	for i in collar.size():
		var y: float = f.shirt_center + collar[i].x*f.shirt_half_y
		if i>=1 and i<=5: y = shoulder_y + (0.053 - 0.027*(i-1))*K
		if i==6: y = minf(y,shoulder_y-0.077*K)
		var radius := Morphology.shirt_radius(collar[i].x,collar[i].y,f) if i==0 or i>5 else Morphology.shirt_radius_at(y,f)
		rows.append(Vector3(y,Dimensions.SHIRT_HALF.x*K*f.width*radius,Dimensions.SHIRT_HALF.z*K*f.depth*radius))
		masks.append(SHIRT)
	seam = rows.size()-1
	for r in [Vector3(0.021,0.142,0.087),Vector3(0.004,0.141,0.085),Vector3(-0.014,0.134,0.077),Vector3(-0.026,0.126,0.068)]:
		rows.append(Vector3(f.hip_y+r.x*K,r.y*K*f.width,r.z*K*f.depth))
		masks.append(PANTS)
	var grid: Array[PackedInt32Array] = []
	var top := _vertex(Vector3.UP*0.85*K,NECK,Vector2(0,1))
	var prev := PackedInt32Array([top])
	var shirt_start := 0
	for i in rows.size():
		var row := rows[i]
		var loop := PackedInt32Array()
		if i==2: shirt_start = _indices.size()
		for j in BELT:
			var column := absi(posmod(j+8,16)-8)
			# Leave out both rectangular patches, including all interior points.
			if i>3 and i<7 and column<4:
				loop.append(-1)
				continue
			var a := TAU*j/BELT
			var p := Vector3(cos(a)*row.y,row.x,sin(a)*row.z)
			if i>=3 and i<=7 and column<=4:
				var side := signf(cos(a))
				var t := float(i-3)/4.0
				var across := float(column)/4.0
				var radius: float = f.arm*0.035*K
				var x: float = f.shoulder - lerpf(0.53,0.92,t)*radius
				p.x = side*lerpf(x,0.7071*row.y,across*across)
				p.y += (t-0.5)*0.028*K*across*across
				p.z = signf(sin(a))*across*lerpf(0.7071*row.z,radius,0.33)
			var height: float = (row.x-f.shirt_center)/f.shirt_half_y
			loop.append(_vertex(p,masks[i],Vector2(float(j)/BELT,height)))
		_strip(prev,loop)
		grid.append(loop)
		prev = loop
		if i==seam:
			_regions.Shirt = {"faces":_indices.slice(shirt_start),"hem":loop}
			shirt_start = _indices.size()
	# A shared front-to-back saddle divides the lower rim into two 24-edge
	# leg openings. Each inner edge belongs to one left and one right face.
	var saddle := PackedInt32Array([prev[8]])
	for j in range(1,8):
		var u: float = (j-4)/4.0
		var p := Vector3(0,f.hip_y-K*(0.048-0.022*u*u),-u*rows[-1].z)
		saddle.append(_vertex(p,PANTS,Vector2(0,-1)))
	saddle.append(prev[24])
	var ports := {}
	for side in [-1,1]:
		var arm := PackedInt32Array()
		var leg := PackedInt32Array()
		for j in SIDES:
			var t := posmod(j-(12 if side<0 else 0),24)
			var col: int = clampi(t,0,4) if t<=8 else (12-t if t<=16 else maxi(t-24,-4))
			var row := clampi(mini(t,24-t)-4,0,4)
			arm.append(grid[3+row][posmod((16 if side<0 else 0)+col,BELT)])
			if side>0:
				leg.append(prev[j] if j<=8 else (saddle[j-8] if j<16 else prev[j+8]))
			else:
				leg.append(saddle[4-j] if j<4 else (prev[j+4] if j<=20 else saddle[28-j]))
		ports["arm.L" if side<0 else "arm.R"] = arm
		ports["leg.L" if side<0 else "leg.R"] = leg
	_regions.Pelvis = {"faces":_indices.slice(shirt_start),"hem":grid[seam],"saddle":saddle}
	return ports

func _branch(id: String, port: PackedInt32Array) -> void:
	var chain: Dictionary = _chains[id]
	var origin := get_bone_global_rest(chain.upper).origin
	var arm := id.begins_with("arm")
	var end: float = chain.lengths.x+chain.lengths.y
	var mask := ARM if arm else LEG
	var rings: Array[Dictionary] = []
	var first_face := _indices.size()
	var ids := port.duplicate()
	var prev := port
	var profile := _profile(id)
	for p in profile:
		var w := _weights(p.x,chain,arm)
		var count := 1 if p.y==0 else SIDES
		var local := PackedVector3Array()
		var center := Vector3.ZERO
		for j in count:
			var q := _section(p,TAU*j/SIDES,arm,chain.side,end)
			local.append(q)
			center += q
		var shift := Vector3(0,-p.x,p.w)-center/count if arm else Vector3.ZERO
		var loop := PackedInt32Array()
		for j in count:
			var rest := origin + local[j] + shift
			var point := Vector3.ZERO
			for b in 3:
				point += (chain.binds[b]*rest)*(w[b]+(w.w if b==0 else 0.0))
			loop.append(_vertex(point,mask,Vector2(float(j)/SIDES,p.x/end),Vector2(p.x,p.x-end),chain,w))
		if prev==port:
			# Sculpt the deltoid and hip between the two differently oriented
			# loops, feathering rotation through the bridge instead of a hard hinge.
			for step in [1,2,3]:
				var t: float = step/4.0
				var bridge := PackedInt32Array()
				for j in SIDES:
					var a := TAU*j/SIDES
					var point := _vertices[port[j]].lerp(_vertices[loop[j]],t)
					var arch := sin(t*PI)*K
					var outside := maxf(0,cos(a)*chain.side)
					if arm:
						point += Vector3(chain.side*0.015*outside,0.018*outside,0.006*sin(a))*arch*_arm_girth
					else:
						# Curve the rear in toward the leg before the seated fold.
						var depth := 0.004 if sin(a)>0 else -0.009
						point += Vector3(0.005*cos(a),0,depth*sin(a))*arch*_girth
					var influence := smoothstep(0,1,t)*w.x
					bridge.append(_vertex(point,mask,Vector2(float(j)/SIDES,0.65 if arm else -1.0),Vector2(p.x*t,p.x*t-end),chain,Vector4(influence,0,0,1-influence)))
				_strip(prev,bridge)
				ids.append_array(bridge)
				prev = bridge
				if step==1 and not arm: _regions.Pelvis.faces.append_array(_indices.slice(first_face))
		rings.append({"start":ids.size(),"count":count,"distance":p.x})
		_strip(prev,loop)
		ids.append_array(loop)
		prev = loop
	_regions[id] = {"ids":ids,"port":port,"rings":rings,"faces":_indices.slice(first_face)}

# Relax only the branch transitions. Keep the fitted straight arm, hand,
# thigh and shoe sections fixed, including the contact and grip rings.
func _smooth_junctions() -> void:
	var neighbors := {}
	for id in _chains:
		var region: Dictionary = _regions[id]
		for i in region.rings[0].start:
			var index: int = region.ids[i]
			neighbors[index] = []
	for t in range(0,_indices.size(),3):
		for j in 3:
			var a := _indices[t+j]
			if neighbors.has(a): neighbors[a].append(_indices[t+(j+1)%3])
	for step in 4:
		var updated := _vertices.duplicate()
		for index in neighbors:
			var mean := Vector3.ZERO
			for other in neighbors[index]: mean += _vertices[other]
			updated[index] = _vertices[index].lerp(mean/neighbors[index].size(),0.5)
		_vertices = updated

func _rebuild_body() -> void:
	_vertices.clear(); _uv.clear(); _uv2.clear(); _color.clear()
	_bones.clear(); _weights_buffer.clear(); _indices.clear(); _regions.clear()
	var ports := _trunk()
	for id in _chains: _branch(id,ports[id])
	_smooth_junctions()
	var normals := PackedVector3Array()
	normals.resize(_vertices.size())
	for i in range(0,_indices.size(),3):
		var a := _indices[i]; var b := _indices[i+1]; var c := _indices[i+2]
		var normal := (_vertices[c]-_vertices[a]).cross(_vertices[b]-_vertices[a]).normalized()
		normals[a]+=normal; normals[b]+=normal; normals[c]+=normal
	for i in normals.size(): normals[i] = normals[i].normalized()
	_normals = normals
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2
	arrays[Mesh.ARRAY_COLOR] = _color
	arrays[Mesh.ARRAY_BONES] = _bones
	arrays[Mesh.ARRAY_WEIGHTS] = _weights_buffer
	arrays[Mesh.ARRAY_INDEX] = _indices
	var resource := ArrayMesh.new()
	resource.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_body_mesh.mesh = resource
	for region in _regions.values():
		var lookup := {}
		var ids: PackedInt32Array = region.get("ids",PackedInt32Array())
		for i in ids.size(): lookup[ids[i]] = i
		var indices := PackedInt32Array()
		for index in region.faces:
			if not lookup.has(index):
				lookup[index] = ids.size()
				ids.append(index)
			indices.append(lookup[index])
		region.ids = ids
		region.indices = indices
		region.erase("faces")

func body_mesh() -> MeshInstance3D: return _body_mesh
func limb_ids() -> Array: return _chains.keys()
func limb_mesh(id: String) -> MeshInstance3D: return _body_mesh if _chains.has(id) else null
func body_surface_data() -> Dictionary:
	return {"vertices":_vertices,"indices":_indices,"bones":_bones,"weights":_weights_buffer,"regions":_regions.duplicate(true)}

func surface_data(id: String) -> Dictionary:
	var data: Dictionary = _regions[id].duplicate(true)
	var vertices := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var normals := PackedVector3Array()
	for index in data.ids:
		vertices.append(_vertices[index]); uv2.append(_uv2[index]); normals.append(_normals[index])
		for j in 4:
			bones.append(_bones[4*index+j]); weights.append(_weights_buffer[4*index+j])
	data.merge({"vertices":vertices,"uv2":uv2,"bones":bones,"weights":weights,"normals":normals})
	return data

func deformed_points(id: String, region := "all") -> PackedVector3Array:
	var transforms: Array[Transform3D] = []
	for bone in get_bone_count(): transforms.append(get_bone_global_pose(bone)*_body_mesh.skin.get_bind_pose(bone))
	var result := PackedVector3Array()
	for i in _regions[id].ids:
		if region=="shoulder" and _uv2[i].x>0.13*K: continue
		if region=="foot" and (_uv2[i].y < -0.04*K or _uv2[i].x==0): continue
		var point := Vector3.ZERO
		for influence in 4:
			var slot: int = i*4+influence
			if _weights_buffer[slot]>0: point += (transforms[_bones[slot]]*_vertices[i])*_weights_buffer[slot]
		result.append(point)
	return result
