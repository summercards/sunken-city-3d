extends RefCounted
## Bare styles keep their imported vertices; the shader applies skull fit
## from UV channels. Hat cuts are authored directly in head space instead.
const Catalog = preload("res://src/avatar/avatar_catalog.gd")
const Models = preload("res://src/avatar/avatar_hair_models.gd")
const Conform = preload("res://src/avatar/avatar_hair_conform.gd")
const Hat = preload("res://src/avatar/avatar_hat.gd")
const SKULL := Hat.SKULL
const BAND_COLOR := Color("#e4b75e")
const RIBBON_COLOR := Color("#d98a83")

# A hat selects a complete cut, never a clipping plane on the saved style.
# Geometry is shared by hat ID; tint and saved bare-head choices are per actor.
const HAT_CUTS := {"fedora":"hat_side_part", "bucket":"hat_bob", "beanie":"hat_crop"}
const HAIR_SHADER := preload("res://shaders/avatar_hair.gdshader")
static var _cuts := {}

var _report: Dictionary = {}

func build(parent: Node3D, appearance: Dictionary, morphs: Dictionary) -> void:
	var saved := str(appearance.hair_style)
	var hat := str(appearance.hat)
	var covered := HAT_CUTS.has(hat)
	var style: String = HAT_CUTS.get(hat,saved)
	_report = {"style":style, "saved_style":saved, "covered_by_hat":covered, "zones":{},
		"native_skull_radii":[SKULL.x,SKULL.y,SKULL.z], "eye_clearance_floor_y":0.095}
	var old := parent.get_node_or_null("Hair")
	if old:
		parent.remove_child(old)
		old.queue_free()
	var root := Node3D.new()
	root.name = "Hair"
	parent.add_child(root)
	var seat := Transform3D.IDENTITY
	var mesh: Mesh
	if covered:
		if not _cuts.has(hat): _cuts[hat] = _hat_cut(hat)
		mesh = _cuts[hat]
	else:
		mesh = Conform.mesh_for(saved)
		seat = Models.transform_for(Models.fit()[saved],morphs)
	if mesh == null:
		push_error("unknown hair style %s" % style)
		return
	var color := Catalog.color(appearance,"hair_color")
	var scalp := _emit_model(root,"Scalp",mesh,color,seat,"scalp")
	if not covered: _apply_shader(scalp,color)
	var bounds := scalp.get_aabb()
	_report.bounds_min = _components(bounds.position)
	_report.bounds_max = _components(bounds.end)
	_report.minimum_skull_q = _minimum_q(scalp)
	_report.lower_hair_front_z = _lower_front_z(scalp)
	var accessory := str(appearance.get("hair_accessory", "none"))
	if not covered and accessory != "none":
		_accessory(root, accessory, scalp)
	root.set_meta("avatar_hair_metrics", _report.duplicate(true))

func _apply_shader(node: MeshInstance3D, colour: Color) -> void:
	var material := ShaderMaterial.new()
	material.shader = HAIR_SHADER
	material.set_shader_parameter("base_color", colour.lightened(0.12))
	material.set_shader_parameter("roughness", 0.84)
	node.material_override = material

# Angle measured from the forehead toward the right ear. The side locks
# turn up before the ears; a short return edge tucks back into the skull.
func _hairline(hat: String, angle: float) -> float:
	var side := absf(angle)
	var fringe: float
	var nape: float
	var temple: float
	match hat:
		"fedora":
			fringe = 0.107 + 0.022*sin(3.8*angle+0.45) + 0.009*cos(11*angle)
			nape = -0.119 + 0.008*cos(12*angle)
			temple = -0.040
		"bucket":
			fringe = 0.103 + 0.014*cos(13*angle) + 0.005*cos(6*angle)
			nape = -0.176 + 0.013*cos(10*angle)
			temple = -0.114
		_:
			fringe = 0.083 + 0.012*sin(17*angle+0.4)
			nape = -0.081 + 0.015*cos(15*angle)
			temple = -0.010
	var hem := lerpf(fringe,temple,smoothstep(0.88,1.23,side))
	hem = lerpf(hem,0.061,smoothstep(1.23,1.44,side))
	return lerpf(hem,nape,smoothstep(1.70,2.04,side))

func _hat_cut(hat: String) -> ArrayMesh:
	const SIDES := Hat.SEGMENTS
	const ROWS := 7
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in SIDES:
		var angle := TAU*j/SIDES-PI
		var hem := _hairline(hat,angle)
		var back := smoothstep(1.70,2.12,absf(angle))
		var wave := cos(angle*(10 if hat=="bucket" else 15))
		for i in ROWS:
			var t: float = [0.0,0.23,0.51,0.78,0.94,1.0,1.0][i]
			var a := angle + (0.14*(1.0-t) if hat=="fedora" else 0.0)
			var y := lerpf(Hat.seat(hat,a)+0.012,hem,t)
			var radius := sqrt(1.0-pow(y/SKULL.y,2))
			var loft := 0.010 + (0.013+0.005*wave)*sin(t*PI)
			if hat=="bucket": loft += 0.049*back*t*t
			if hat=="beanie": loft *= 0.75
			if i==ROWS-1: loft = 0.0005
			surface.add_vertex(Vector3(sin(a)*(SKULL.x*radius+loft),y,cos(a)*(SKULL.z*radius+loft)))
	for j in SIDES:
		for i in ROWS-1:
			var p := j*ROWS+i
			var q := ((j+1)%SIDES)*ROWS+i
			for index in [p,q,p+1,p+1,q,q+1]: surface.add_index(index)
	surface.generate_normals()
	return surface.commit()

func metrics() -> Dictionary:
	return _report.duplicate(true)

func _components(point: Vector3) -> Array[float]:
	return [point.x, point.y, point.z]

## Same material contract as before: albedo from the catalogue colour,
## vertex colours as albedo, no specular, soft rim.
func _hair_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color.lightened(0.12)
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.84
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.rim_enabled = true
	material.rim = 0.16
	material.rim_tint = 0.40
	# Several styles are open shells: the inside of a lock shows from below.
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

func _emit_model(parent: Node3D, id: String, mesh: Mesh, color: Color,
		transform: Transform3D, zone: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = id
	node.mesh = mesh
	node.transform = transform
	node.material_override = _hair_material(color)
	node.set_meta("avatar_part", "hair")
	node.set_meta("hair_zone", zone)
	parent.add_child(node)
	var bounds := mesh.get_aabb()
	_report.zones[zone] = {"meshes": 1, "vertices": mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(),
		"triangles": _triangle_count(mesh),
		"bounds_min": _components(bounds.position), "bounds_max": _components(bounds.end)}
	return node

func _triangle_count(mesh: Mesh) -> int:
	var data := mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	return (indices.size() if not indices.is_empty() else data[Mesh.ARRAY_VERTEX].size()) / 3

## Deepest point of the hair in skull-normalised units, over vertices and
## triangle centroids, matching the independent test probes.
func _minimum_q(node: MeshInstance3D) -> float:
	var data := node.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var minimum := INF
	var total := indices.size() if not indices.is_empty() else vertices.size()
	for i in range(0, total, 3):
		var a: int = i if indices.is_empty() else indices[i]
		var b: int = i + 1 if indices.is_empty() else indices[i + 1]
		var c: int = i + 2 if indices.is_empty() else indices[i + 2]
		var samples: Array[Vector3] = [vertices[a], vertices[b], vertices[c],
			(vertices[a] + vertices[b] + vertices[c]) / 3.0]
		for p in samples:
			var local: Vector3 = node.transform * p
			minimum = minf(minimum, Vector3(local.x / SKULL.x, local.y / SKULL.y, local.z / SKULL.z).length_squared())
	return minimum

func _lower_front_z(node: MeshInstance3D) -> Variant:
	var data := node.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var result := -INF
	for vertex in vertices:
		var local := node.transform * vertex
		if local.y < -0.20:
			result = maxf(result, local.z)
	return result if is_finite(result) else null

## Accessories keep their fixed colours and stay anchored to the hair they
## decorate: the band sits behind the crown, the ribbon on the side lock.
func _accessory(parent: Node3D, style: String, scalp: MeshInstance3D) -> void:
	var bounds := scalp.get_aabb()
	var top := scalp.transform * Vector3(0.0, bounds.end.y, 0.0)
	var back := scalp.transform * Vector3(0.0, bounds.get_center().y, bounds.position.z)
	var center := back if style == "band" else top.lerp(back, 0.45)
	var radius := maxf(0.030, bounds.size.z * 0.14)
	_begin_accessory_mesh(parent, style, center, radius)

func _begin_accessory_mesh(parent: Node3D, style: String, center: Vector3, radius: float) -> void:
	var node := MeshInstance3D.new()
	node.name = "Band" if style == "band" else "Ribbon"
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	node.mesh = mesh
	node.position = center
	var material := StandardMaterial3D.new()
	material.albedo_color = BAND_COLOR if style == "band" else RIBBON_COLOR
	material.roughness = 0.72
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	node.material_override = material
	node.set_meta("avatar_part", "accessory")
	node.set_meta("hair_zone", "accessory")
	parent.add_child(node)
	_report.zones["accessory"] = {"meshes": 1, "vertices": 0, "triangles": 0,
		"bounds_min": _components(center - Vector3.ONE * radius),
		"bounds_max": _components(center + Vector3.ONE * radius)}

