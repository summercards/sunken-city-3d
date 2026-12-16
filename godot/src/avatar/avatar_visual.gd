extends RefCounted
## Original procedural cosmetic source. Never touches the motor, collision or state.
const Catalog = preload("res://src/avatar/avatar_catalog.gd")
const Hat = preload("res://src/avatar/avatar_hat.gd")
const Dimensions = preload("res://src/avatar/avatar_dimensions.gd")
const Morphology = preload("res://src/avatar/avatar_morphology.gd")
var _face = preload("res://src/avatar/avatar_face.gd").new()
var _hair_module = preload("res://src/avatar/avatar_hair.gd").new()
var expression = preload("res://src/avatar/avatar_expression.gd").new()
var _native_head_top := -1.0
var _native_head_front := 0.0

func face_metrics() -> Dictionary: return _face.metrics()
func hair_metrics() -> Dictionary: return _hair_module.metrics()
func overhead_height(actor) -> float:
	if _native_head_top<0.0:
		_native_head_top=0.0
		for root in _roots:
			if not is_instance_valid(root) or not root.visible or root.get_parent()!=actor.head_pivot: continue
			for mesh in root.find_children("*","MeshInstance3D",true,false):
				var xf: Transform3D=actor.head_pivot.global_transform.affine_inverse()*mesh.global_transform
				var bounds: AABB=xf*mesh.mesh.get_aabb()
				_native_head_top=maxf(_native_head_top,bounds.end.y)
				_native_head_front=maxf(_native_head_front,bounds.end.z)
	return maxf(1.60*_k(),actor.head_pivot.position.y+_native_head_top*actor.head_pivot.scale.y+0.25*_k())

func carry_front_clearance(actor, height: float) -> float:
	var k:=_k()
	var top:=overhead_height(actor)-0.25*k
	var bottom: float=actor.head_pivot.position.y-0.22*k*actor.head_pivot.scale.y
	var crossing:=smoothstep(bottom-0.26*k,bottom-0.02*k,height)*(1.0-smoothstep(top+0.18*k,top+0.25*k,height))
	return crossing*(_native_head_front*actor.head_pivot.scale.z+0.25*k)

func _k() -> float: return Dimensions.SCALE
func _m(v: Vector3) -> Vector3: return v*Dimensions.SCALE
var _roots: Array[Node3D] = []
var _sphere: SphereMesh
var _materials: Dictionary = {}

func apply(actor, raw: Dictionary, morphs: Dictionary = {}, factors: Dictionary = {}, show_hat := true) -> void:
	for node in _roots:
		if is_instance_valid(node): node.get_parent().remove_child(node); node.queue_free()
	_roots.clear()
	_materials.clear()
	if _sphere == null:
		_sphere = SphereMesh.new(); _sphere.radius=1; _sphere.height=2
		_sphere.radial_segments=32; _sphere.rings=20
	var s := Catalog.effective(raw)
	var skin := Catalog.color(s,"skin")
	var shape := Morphology.factors(morphs,s) if factors.is_empty() else factors
	var top := Catalog.color(s,"top_color")
	var torso := _root(actor.body_pivot,"AvatarBody")
	torso.scale=Vector3(shape.width,1,shape.depth)
	# Stable query paths only. No hidden copies of the old garment meshes.
	for region in ["Shirt", "Pelvis"]:
		var marker := MeshInstance3D.new()
		marker.name = region
		marker.visible = false
		marker.set_meta("body_region", region)
		torso.add_child(marker)
	_blob(torso,top.lightened(0.22),_m(Vector3(0,0.8,0.015)),_m(Vector3(0.052,0.012,0.045)))
	if s.top == "sailor":
		for side in [-1,1]:
			var collar := _blob(torso,Color("#fff0d3"),Vector3(side*0.043*_k(),0.755*_k(),Morphology.shirt_front(side*0.043*_k(),0.755*_k(),shape)+0.010*_k()),_m(Vector3(0.023,0.065,0.012)))
			collar.rotation.z=side*-0.55
		_blob(torso,Color("#d98672"),Vector3(0,0.70*_k(),Morphology.shirt_front(0,0.70*_k(),shape)+0.010*_k()),_m(Vector3(0.018,0.034,0.012)))
	elif s.top == "vest":
		for side in [-1,1]:
			var collar:=_blob(torso,Color("#d3e5ed"),Vector3(side*0.036*_k(),0.776*_k(),Morphology.shirt_front(side*0.036*_k(),0.776*_k(),shape)+0.010*_k()),_m(Vector3(0.022,0.055,0.012)))
			collar.rotation.z=side*-0.55
		for y in [0.69,0.63,0.57,0.51]: _blob(torso,top.darkened(0.25),Vector3(0,y*_k(),Morphology.shirt_front(0,y*_k(),shape)+0.006*_k()),_m(Vector3(0.010,0.012,0.007)))
	actor.limb_skinning.apply_appearance(s)
	var head := _root(actor.head_pivot,"AvatarHead")
	head.scale=Dimensions.HEAD_SCALE*_k()
	var face:=_blob(head,skin,Vector3.ZERO,Vector3(0.258,0.25,0.253))
	face.name="Face"
	for side in [-1,1]:
		var ear:=_blob(head,skin,Vector3(side*0.249,-0.016,0),Vector3(0.044,0.062,0.042))
		ear.name="EarLeft" if side<0 else "EarRight"
		_blob(head,skin.darkened(0.12),Vector3(side*0.27,-0.015,0.024),Vector3(0.018,0.033,0.012))
	_face.build(head,s,morphs)
	expression.bind(head.get_node("FaceDetails"))
	actor.hat=_root(actor.head_pivot,"AvatarHat")
	actor.hat.scale=Dimensions.HEAD_SCALE*_k()
	_hat(actor.hat,s.hat,Catalog.color(s,"hat_color"))
	actor.set_meta("avatar_appearance",raw.duplicate(true))
	actor.hat.visible = show_hat
	_refresh_hair(actor, morphs, s)

# The brim and hairstyle are a single appearance choice. During a dive the
# mask replaces the hat, so restore the saved cut without rebuilding the face.
func set_hat_visible(actor, visible: bool, morphs: Dictionary) -> void:
	if not actor.hat or actor.hat.visible == visible: return
	actor.hat.visible = visible
	if actor.hat.has_node("Brim"):
		_refresh_hair(actor, morphs, Catalog.effective(actor.get_meta("avatar_appearance")))

func _refresh_hair(actor, morphs: Dictionary, s: Dictionary) -> void:
	if not actor.hat.visible: s.hat = "none"
	var head: Node3D = actor.head_pivot.get_node("AvatarHead")
	_hair_module.build(head,s,morphs)
	_native_head_top = -1.0
	_native_head_front = 0.0

func _root(parent: Node3D, id: String) -> Node3D:
	var node:=Node3D.new(); node.name=id; parent.add_child(node); _roots.append(node); return node

func _material(color: Color) -> StandardMaterial3D:
	var key:=color.to_html()
	if not _materials.has(key):
		var mat:=StandardMaterial3D.new(); mat.albedo_color=color; mat.roughness=0.84
		mat.diffuse_mode=BaseMaterial3D.DIFFUSE_TOON
		mat.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
		mat.rim_enabled=true; mat.rim=0.14; mat.rim_tint=0.35
		_materials[key]=mat
	return _materials[key]

func _tint(mesh: MeshInstance3D, color: Color) -> void: mesh.material_override=_material(color)

func _blob(parent: Node3D, color: Color, pos: Vector3, dimensions: Vector3) -> MeshInstance3D:
	var node:=MeshInstance3D.new(); node.mesh=_sphere; node.material_override=_material(color)
	node.position=pos; node.scale=dimensions; parent.add_child(node); return node

func _hat(parent: Node3D, style: String, color: Color) -> void:
	if style == "none": return
	var node := MeshInstance3D.new()
	node.name = "Brim"
	node.mesh = Hat.shell(style)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = color.lightened(.15) if style=="beanie" else color
	cloth.vertex_color_use_as_albedo = true
	cloth.roughness = .94
	cloth.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	node.material_override = cloth
	parent.add_child(node)
	if style == "fedora":
		# A brass pin sits on the ribbon, slightly off centre.
		var pin := _blob(parent,Color("#dfa751"),Vector3(.148,.181,.210),Vector3(.021,.023,.007))
		pin.rotation.y = .61
		_blob(parent,Color("#fff0be"),Vector3(.152,.184,.216),Vector3(.010,.011,.005))
	elif style == "beanie":
		_blob(parent,Color("#f7e8cf"),Vector3(0,.381,-.045),Vector3(.049,.060,.049))
