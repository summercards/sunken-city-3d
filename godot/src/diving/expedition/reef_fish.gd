extends MultiMeshInstance3D
## One independent swimmer. The inherited fish shader reads phase from INSTANCE_CUSTOM.
const Water = preload("res://src/diving/uw_materials.gd")
const Species = preload("res://src/diving/fish_species.gd")
var material: ShaderMaterial


func populate(index: int) -> void:
	material = ShaderMaterial.new()
	material.shader = preload("res://shaders/fish_swim.gdshader")
	Species.apply(material, ["silver_fusilier", "gold_anthias", "blue_tang"][index])
	Water.register_external(material)
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = preload("res://src/diving/fish_mesh_library.gd").mesh(0)
	multimesh.instance_count = 1
	multimesh.set_instance_custom_data(0, Color(index * 0.3, 0.88 + 0.07 * index, 1, 0))
	multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.2), Vector3.ZERO))


func _exit_tree() -> void:
	Water.unregister_external(material)
