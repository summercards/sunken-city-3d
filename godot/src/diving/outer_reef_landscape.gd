extends Node3D
## 阳光房海底 600m 直径扩展区的珊瑚礁群、海扇海绵、发光水母与海床草甸批量渲染。
## 按 64m 空间分块构建 MultiMeshInstance3D，复用家园水下着色器与光学参数，不参与物理阻挡。

const MATERIAL_LIB := preload("res://src/diving/uw_materials.gd")
const DATA_PATH := "res://assets/baked/outer_reef_landscape.json"

var _shelf_material: ShaderMaterial
var _reef_material: ShaderMaterial
var _meadow_material: ShaderMaterial
var stats: Dictionary = {}

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("缺少外圈生态烘焙文件：" + DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not parsed is Dictionary:
		return
	populate(parsed)


## Each district owns its placements. All use the same meshes, material
## ordering (INSTANCE_CUSTOM.x) and visibility chunks as the home seabed.
func populate(data: Dictionary) -> void:
	_shelf_material = ShaderMaterial.new()
	_shelf_material.shader = preload("res://shaders/lagoon_reef.gdshader")
	MATERIAL_LIB.register_external(_shelf_material)

	_reef_material = ShaderMaterial.new()
	_reef_material.shader = preload("res://shaders/tidepool.gdshader")
	MATERIAL_LIB.register_external(_reef_material)

	_meadow_material = ShaderMaterial.new()
	_meadow_material.shader = preload("res://shaders/meadow.gdshader")
	MATERIAL_LIB.register_external(_meadow_material)

	stats = {
		"lagoon_reef": _spawn_group(data.get("lagoon_reef", {}), preload("res://assets/models/underwater/lagoon_reef.glb"),
			_shelf_material, ["ShelfRose", "BranchPeach", "DeepShelf", "SeaBloom"], 64.0, 118.0, true),
		"tidepool": _spawn_group(data.get("tidepool", {}), preload("res://assets/models/underwater/tidepool.glb"),
			_reef_material, ["SunFan", "BellSponge", "ShellBank", "MoonDrifter"], 64.0, 118.0, false),
		"meadow": _spawn_group(data.get("meadow", {}), preload("res://assets/models/underwater/meadow.glb"),
			_meadow_material, ["MeadowGrass", "MeadowFan", "MeadowKelp", "MeadowReef"], 64.0, 86.0, false),
	}

func _exit_tree() -> void:
	for material in [_shelf_material, _reef_material, _meadow_material]:
		if material != null:
			MATERIAL_LIB.unregister_external(material)


func _spawn_group(group_data: Dictionary, packed: PackedScene, mat: ShaderMaterial, types: Array, cell_m: float, vis_end: float, cast_shadows: bool) -> int:
	var source := packed.instantiate()
	var rng := RandomNumberGenerator.new()
	rng.seed = 60091
	var total := 0
	for kind in types.size():
		var label: String = types[kind]
		var entries: Array = group_data.get(label, [])
		if entries.is_empty():
			continue
		var visual := source.find_child(label, true, false) as MeshInstance3D
		if visual == null or visual.mesh == null:
			continue
		var cells := {}
		for p: Array in entries:
			var key := Vector2i(floori(float(p[0]) / cell_m), floori(float(p[2]) / cell_m))
			if not cells.has(key):
				cells[key] = []
			cells[key].append(p)
		for key: Vector2i in cells:
			var list: Array = cells[key]
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.use_custom_data = true
			batch.mesh = visual.mesh
			batch.instance_count = list.size()
			for i in list.size():
				var p: Array = list[i]
				var basis := Basis(Vector3.UP, float(p[4])).scaled(Vector3.ONE * float(p[3]))
				batch.set_instance_transform(i, Transform3D(basis, Vector3(float(p[0]), float(p[1]), float(p[2]))))
				batch.set_instance_custom_data(i, Color(float(kind) / 3.0, rng.randf(), rng.randf(), 1.0))
			var node := MultiMeshInstance3D.new()
			node.name = "Outer_%s_%d_%d" % [label, key.x, key.y]
			node.multimesh = batch
			node.material_override = mat
			node.extra_cull_margin = 1.5
			node.visibility_range_end = vis_end
			node.visibility_range_end_margin = 8.0
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			node.set_meta("visual_only", true)
			add_child(node)
			total += list.size()
	source.free()
	return total
