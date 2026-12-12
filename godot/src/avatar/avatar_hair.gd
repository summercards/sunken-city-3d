extends RefCounted
## Hair styles are imported meshes, seated on the skull by an axis scale and a
## translation. Those six numbers per style are the only deformation applied,
## and nothing rotates: no vertex of any source mesh is edited.
##
## The seat alone leaves the styles floating, because they were authored on a
## rounder head. [avatar_hair_conform.gd] supplies a smooth displacement field
## that hugs the bulk to the skull and closes the open hems; it rides in two
## spare UV channels and is applied by the shader, so the vertex positions this
## node's mesh carries are still the exported ones.
##
## Colour is unchanged in mechanism: the albedo comes from the catalogue hair
## colour and vertex colours multiply in, so every existing colour option keeps
## working. The meshes carry no vertex colours, so the tint shows at full
## strength and the importer's normals shape the light.
const Catalog = preload("res://src/avatar/avatar_catalog.gd")
const Models = preload("res://src/avatar/avatar_hair_models.gd")
const Conform = preload("res://src/avatar/avatar_hair_conform.gd")
const SKULL := Vector3(0.258, 0.25, 0.253)
const BAND_COLOR := Color("#e4b75e")
const RIBBON_COLOR := Color("#d98a83")

## Lower edge of each hat's brim in AvatarHead space, measured on the mounted rig
## (`_probe_hat_solids.gd`). The hats are built in the same head-local metres as
## the skull, so these do not move with head_size or body type.
##
## The retired procedural cap flattened its crown to 6 mm off the skull and
## dropped its buns and braids whenever a hat was worn. Imported meshes cannot do
## that without editing vertices, which is forbidden, so a hatted character stops
## drawing hair above the brim instead. One height is enough and adding a radius
## only makes it worse: these styles are bulkier than the hats, so anything left
## at brim height but outside the brim's radius reads as the brim being
## swallowed. Cutting everything above the brim's lower edge restores the retired
## cap's silhouette while leaving every vertex of every source mesh untouched.
const BRIM_FLOOR_Y := {"fedora": 0.1742, "bucket": 0.1607, "beanie": 0.1095}
const HAT_SHADER := preload("res://shaders/avatar_hair.gdshader")

var _report: Dictionary = {}
var _style := ""
var _covered := false

func build(parent: Node3D, appearance: Dictionary, morphs: Dictionary) -> void:
	_style = str(appearance.get("hair_style", "bob"))
	var hat := str(appearance.get("hat", "none"))
	_covered = hat != "none"
	_report = {"style": _style, "covered_by_hat": _covered, "zones": {},
		"native_skull_radii": [SKULL.x, SKULL.y, SKULL.z], "eye_clearance_floor_y": 0.095}

	var root := Node3D.new()
	root.name = "Hair"
	parent.add_child(root)
	var entry: Dictionary = Models.fit().get(_style, {})
	var mesh: Mesh = Conform.mesh_for(_style)
	if mesh == null:
		push_error("unknown hair style %s" % _style)
		root.set_meta("avatar_hair_metrics", _report.duplicate(true))
		return
	var seat := Models.transform_for(entry, morphs)
	var scalp := _emit_model(root, "Scalp", mesh, Catalog.color(appearance, "hair_color"), seat, "scalp")
	# The conform shader is always on: it carries the displacement that hugs the
	# style to the skull, and its clip plane is simply parked out of reach when
	# no hat is worn. Switching materials per hat would make the two paths differ
	# in something other than the cut.
	_apply_shader(scalp, Catalog.color(appearance, "hair_color"), seat, float(BRIM_FLOOR_Y.get(hat, 1000.0)))
	if BRIM_FLOOR_Y.has(hat):
		_report.hat_clip_floor_y = float(BRIM_FLOOR_Y[hat])
	var bounds := scalp.get_aabb()
	_report.bounds_min = _components(bounds.position)
	_report.bounds_max = _components(bounds.end)
	_report.minimum_skull_q = _minimum_q(scalp)
	_report.lower_hair_front_z = _lower_front_z(scalp)
	var accessory := str(appearance.get("hair_accessory", "none"))
	if accessory != "none":
		_accessory(root, accessory, scalp)
	root.set_meta("avatar_hair_metrics", _report.duplicate(true))

## Build the shader material for a style. The uniforms carry the fitted seat, so
## the conform displacement and the hat cut are both evaluated in head space and
## stay attached to the head while the character moves. Same `base_color`
## parameter name and the same vertex-colour multiplication as the plain
## material, so the colour catalogue drives this path identically.
func _apply_shader(node: MeshInstance3D, colour: Color, seat: Transform3D, floor_y: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = HAT_SHADER
	material.set_shader_parameter("base_color", colour.lightened(0.12))
	material.set_shader_parameter("roughness", 0.84)
	material.set_shader_parameter("clip_floor_y", floor_y)
	# `basis * v` is `basis.x * v.x + basis.y * v.y + basis.z * v.z`, so the
	# head-space height is the Y component of those three columns plus origin.
	material.set_shader_parameter("seat_row_y",
		Vector3(seat.basis.x.y, seat.basis.y.y, seat.basis.z.y))
	material.set_shader_parameter("seat_origin_y", seat.origin.y)
	node.material_override = material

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

