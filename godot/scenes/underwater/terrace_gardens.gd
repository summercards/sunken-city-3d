@tool
extends Node3D

## Upper ledges of tall_outer_00 and tall_outer_04, in SunroomUnderwaterRegion space.
## Each row records the support surface before the reef foot is embedded.
const REEF = preload("res://assets/models/underwater/lagoon_reef.glb")
const SITES = [
	["t0_ShelfRose", Vector3(-101.89, 72.081, 103.18), 1.38, -2.45],
	["t0_BranchPeach", Vector3(-102.11, 72.081, 105.39), 1.41, -2.15],
	["t0_SeaBloom", Vector3(-100.81, 72.081, 104.66), 1.08, 1.57],
	["t0_BranchPeach", Vector3(-101.67, 72.081, 113.78), 1.03, -2.24],
	["t0_ShelfRose", Vector3(-104.13, 79.358, 103.67), 0.69, 1.57],
	["t0_SeaBloom", Vector3(-104.32, 86.156, 102.54), 0.83, -1.93],
	["t0_ShelfRose", Vector3(-101.81, 92.794, 100.64), 1.39, -2.55],
	["t0_BranchPeach", Vector3(-100.14, 92.794, 102.56), 1.48, -2.27],
	["t0_ShelfRose", Vector3(-109.17, 92.794, 99.91), 0.86, -2.91],
	["t4_ShelfRose", Vector3(45.67, 70.723, 102.25), 0.81, 1.48],
	["t4_SeaBloom", Vector3(45.61, 70.723, 103.53), 0.83, 1.34],
	["t4_BranchPeach", Vector3(51.92, 77.785, 98.61), 1.68, -1.91],
	["t4_ShelfRose", Vector3(53.46, 77.785, 100.56), 1.37, 1.72],
	["t4_SeaBloom", Vector3(50.14, 77.785, 97.97), 1.14, 2.94],
	["t4_ShelfRose", Vector3(41.05, 77.785, 98.14), 1.27, -2.66],
	["t4_BranchPeach", Vector3(49.3, 82.985, 109.96), 1.09, 2.45],
	["t4_SeaBloom", Vector3(47.68, 82.985, 109.42), 0.97, 1.88],
]


func _ready() -> void:
	var source := REEF.instantiate()
	var coat := StandardMaterial3D.new()
	coat.vertex_color_use_as_albedo = true
	coat.albedo_color = Color(0.76, 0.81, 0.84)
	coat.roughness = 0.87
	coat.metallic_specular = 0.13
	coat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beds: Dictionary = {}
	for site in SITES:
		var key: String = site[0]
		if not beds.has(key):
			beds[key] = []
		beds[key].append(site)
	# Three batches per tower, independently culled. Only these upper ledges cast shadows. No animation or collision.
	for key: String in beds:
		var mesh_name := key.get_slice("_", 1)
		var template := source.find_child(mesh_name, true, false) as MeshInstance3D
		if template == null:
			push_error("Missing lagoon reef mesh " + mesh_name)
			continue
		var bed := MultiMesh.new()
		bed.transform_format = MultiMesh.TRANSFORM_3D
		bed.mesh = template.mesh
		var sites: Array = beds[key]
		bed.instance_count = sites.size()
		for i in sites.size():
			var site: Array = sites[i]
			var foot: Vector3 = site[1]
			var size: float = site[2]
			var yaw: float = site[3]
			var basis_local := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size)
			foot.y -= 0.074 * size
			bed.set_instance_transform(i, Transform3D(basis_local, foot))
		var patch := MultiMeshInstance3D.new()
		patch.name = key
		patch.multimesh = bed
		patch.material_override = coat
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		patch.visibility_range_end = 97.0
		patch.visibility_range_end_margin = 7.0
		add_child(patch)
	source.free()
