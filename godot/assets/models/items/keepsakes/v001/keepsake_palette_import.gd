@tool
extends EditorScenePostImport

const PALETTE := preload("res://assets/textures/shared/sea_cozy_8x8_512.png")
const ROLES := {
	&"SEA_Matte": Vector2(0.0, 0.79),
	&"SEA_Metal": Vector2(0.59, 0.39),
	&"SEA_Gloss": Vector2(0.08, 0.22),
}

func _post_import(scene: Node) -> Object:
	var materials := {}
	for role: StringName in ROLES:
		var mat := StandardMaterial3D.new()
		mat.resource_name = role
		mat.albedo_texture = PALETTE
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.texture_repeat = false
		mat.metallic = ROLES[role].x
		mat.roughness = ROLES[role].y
		materials[role] = mat
	_bind(scene, materials)
	return scene

func _bind(node: Node, materials: Dictionary) -> void:
	if node is MeshInstance3D and node.mesh != null:
		for surface in node.mesh.get_surface_count():
			var imported: Material = node.mesh.surface_get_material(surface)
			var role := StringName(imported.resource_name) if imported != null else &"SEA_Matte"
			node.set_surface_override_material(surface, materials.get(role, materials[&"SEA_Matte"]))
	for child in node.get_children():
		_bind(child, materials)
