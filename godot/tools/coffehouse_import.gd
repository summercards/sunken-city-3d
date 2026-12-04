@tool
extends EditorScenePostImport
## Bind the four public palette roles of the coffehouse suite during official
## import, including editor previews. Colours are never repaired at runtime:
## the GLB carries no images, only the SEA_* role name on each surface.
const ROLES := {
	"SEA_Matte": "matte", "SEA_Metal": "metal", "SEA_Gloss": "gloss", "SEA_Emission": "emission",
}

func _post_import(scene: Node) -> Object:
	for child in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(surface)
			var role := original.resource_name if original != null else ""
			if not ROLES.has(role):
				push_error("Coffehouse mesh has an unknown palette role: %s (%s)" % [mesh.name, role])
				continue
			mesh.set_surface_override_material(surface, load("res://assets/materials/coffehouse/" + ROLES[role] + ".tres"))
	return scene
