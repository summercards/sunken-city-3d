extends Node3D
## 咖啡屋局部装饰。灯线锚在篷边与舱檐，所有坐标均为设施局部坐标。
var _shop := Node3D.new()
var _path := Node3D.new()
var _bulbs: Array[StandardMaterial3D] = []
var _lights: Array[OmniLight3D] = []
var _amount := -1.0

func setup(site: Node3D) -> void:
	_shop.name = "Counter"
	_path.name = "Landing"
	add_child(_shop)
	add_child(_path)
	var wire := CylinderMesh.new()
	wire.top_radius = 0.014
	wire.bottom_radius = 0.014
	wire.height = 1.0
	wire.radial_segments = 6
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("583521")
	wire.material = brass
	var globe := SphereMesh.new()
	globe.radius = 0.084
	globe.height = 0.19
	globe.radial_segments = 12
	globe.rings = 6
	var cords: Array[Transform3D] = []
	var honey: Array[Transform3D] = []
	var peach: Array[Transform3D] = []
	# Two short swags along the awning, then the cabin eaves. Keep the opening clear.
	for span in [
			[Vector3(-2.15,5.09,3.49), Vector3(0.25,5.09,3.49), 0.26],
			[Vector3(0.25,5.09,3.49), Vector3(2.65,5.09,3.49), 0.26],
			[Vector3(2.85,5.56,2.24), Vector3(5.15,5.56,2.24), 0.40],
			[Vector3(5.15,5.56,2.24), Vector3(7.55,5.56,2.24), 0.40]]:
		var a: Vector3 = span[0]
		var b: Vector3 = span[1]
		var previous := a
		for i in range(1, 11):
			var t := i / 10.0
			var point := a.lerp(b,t) + Vector3.DOWN * (4.0 * t * (1.0 - t) * float(span[2]))
			cords.append(_segment(previous,point))
			if i % 2 == 1:
				var end := point + Vector3.DOWN * 0.12
				cords.append(_segment(point,end,2.5))
				var row := peach if i in [3,7] else honey
				row.append(Transform3D(Basis.IDENTITY,end + Vector3.DOWN * 0.06))
			previous = point
	_batch(wire, brass, cords)
	_batch(globe, _glow(Color("ffd485")), honey)
	_batch(globe, _glow(Color("ff6229")), peach)
	# 窗格内侧一片暖色，保留原窗框和横档。
	var pane := BoxMesh.new()
	pane.size = Vector3(1.828, 1.67, 0.012)
	var window := MeshInstance3D.new()
	window.mesh = pane
	window.position = Vector3(5.88, 3.78, 1.036)
	window.material_override = _glow(Color("ed8d42"))
	window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shop.add_child(window)
	_back_counter(site.get_node("Visual/Furnishings/shelf_jars_039"))
	_light(_shop, Vector3(-0.90,3.45,0.10), Color("ffcd8f"), 0.86, 4.3)
	# 灯光照亮座位、杯子、店员和木舱。已存在的吊灯随风摆动。
	for part in ["pendant_lamp_041","pendant_lamp_042","pendant_lamp_051"]:
		var lamp := site.get_node("Visual/Furnishings/" + part) as Node3D
		_light(_shop, lamp.position + Vector3.DOWN * 0.20, Color("ffbb79"), 1.05, 5.6)
	_light(_shop, Vector3(0.1,4.03,3.85), Color("ffb664"), 1.52, 7.2)
	_light(_shop, Vector3(5.6,4.35,2.65), Color("ffad5b"), 1.26, 6.6)
	_light(_shop, Vector3(-4.1,3.85,3.48), Color("ffa55c"), 1.02, 5.6)
	_light(_path, Vector3(1.38,2.99,4.34), Color("ffd392"), 0.66, 5.4)
	_light(_path, Vector3(-5.6,4.65,2.3), Color("ffbc68"), 0.84, 5.6)

func _back_counter(shelf: Node3D) -> void:
	# 以豆罐架下层板底面为挂点。灯具白天也保留，光源沿用店内开关。
	var fixtures := Node3D.new()
	fixtures.name = "ShelfLamps"
	add_child(fixtures)
	fixtures.global_transform = shelf.global_transform
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("ad602e")
	brass.metallic = 0.35
	var shade := CylinderMesh.new()
	shade.radial_segments = 16
	shade.top_radius = 0.065
	shade.bottom_radius = 0.17
	shade.height = 0.095
	var globe := SphereMesh.new()
	globe.radial_segments = 16
	globe.rings = 8
	globe.radius = 0.132
	globe.height = 0.225
	var shades: Array[Transform3D] = []
	var globes: Array[Transform3D] = []
	for x in [-0.76, 0.76]:
		var mount := Vector3(x, 0.244, 0.045)
		shades.append(Transform3D(Basis.IDENTITY, mount + Vector3.DOWN * 0.0475))
		var center := mount + Vector3.DOWN * 0.149
		globes.append(Transform3D(Basis.IDENTITY, center))
		_light(_shop, _shop.to_local(shelf.to_global(center + Vector3(0, -0.12, 0.30))),
			Color("ffbb70"), 0.46, 3.95)
	_batch(shade, brass, shades, fixtures)
	_batch(globe, _glow(Color("ffc16b")), globes, fixtures)
	# 从架前给上层瓶罐补光，避免把前台和人物一起照亮。
	_light(_shop, _shop.to_local(shelf.to_global(Vector3(0.32, 1.15, 1.06))),
		Color("ffda9d"), 0.62, 3.65)

func _glow(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint
	_bulbs.append(mat)
	return mat

func _segment(a: Vector3, b: Vector3, width := 1.0) -> Transform3D:
	var along := b - a
	var rotation := Basis(Quaternion(Vector3.UP, along.normalized()))
	return Transform3D(rotation * Basis.from_scale(Vector3(width, along.length(), width)), a.lerp(b, 0.5))

func _batch(mesh: Mesh, mat: Material, poses: Array[Transform3D], parent := _shop) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = poses.size()
	for i in poses.size(): batch.set_instance_transform(i, poses[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

func _light(group: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.omni_range = reach
	light.omni_attenuation = 1.15
	light.distance_fade_enabled = true
	light.distance_fade_begin = 56.0
	light.distance_fade_length = 24.0
	light.set_meta("peak", energy)
	group.add_child(light)
	_lights.append(light)

func sync(hour: float, serving: bool) -> void:
	var amount := smoothstep(17.0,18.0,hour) if hour >= 12.0 else 1.0 - smoothstep(5.0,6.0,hour)
	var lit := serving and amount > 0.0
	if is_equal_approx(amount, _amount) and _shop.visible == lit: return
	_amount = amount
	_shop.visible = lit
	_path.visible = amount > 0.0
	for mat in _bulbs: mat.emission_energy_multiplier = 1.8 * amount if lit else 0.0
	for light in _lights: light.light_energy = float(light.get_meta("peak")) * amount
