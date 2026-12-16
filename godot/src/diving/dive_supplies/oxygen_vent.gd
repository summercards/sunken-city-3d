extends Node3D
## 只表现喷气和余泡。补氧、耗尽和重置由潜水区域决定。
const COUNT := 104
var _flowing := true
var _mat: ShaderMaterial
var _clock := 0.0
var _stop_time := -1.0


func _ready() -> void:
	var basalt := StandardMaterial3D.new()
	basalt.albedo_texture = preload("res://assets/textures/shared/sea_cozy_8x8_512.png")
	basalt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	basalt.roughness = 0.88
	for mesh: MeshInstance3D in $Visual.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = basalt
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	mm.mesh = quad
	mm.instance_count = COUNT
	var rng := RandomNumberGenerator.new()
	rng.seed = 6241
	for i in COUNT:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/dive_supplies/oxygen_vent.gdshader")
	$Bubbles.multimesh = mm
	$Bubbles.material_override = _mat
	$Bubbles.visible = _flowing
	set_process(_flowing)


func is_flowing() -> bool:
	return _flowing


func set_flow(active: bool) -> void:
	if _flowing == active:
		return
	_flowing = active
	if _mat == null:
		return
	_stop_time = -1.0 if active else _clock
	_mat.set_shader_parameter("stopped", _stop_time)
	if active:
		_mat.set_shader_parameter("started", _clock)
		$Bubbles.show()
	set_process(true)


func _process(delta: float) -> void:
	_clock += delta
	_mat.set_shader_parameter("elapsed", _clock)
	if not _flowing and _clock - _stop_time >= 1.4:
		$Bubbles.hide()
		set_process(false)
