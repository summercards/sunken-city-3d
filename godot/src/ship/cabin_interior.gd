extends Node3D
## A miniature pilothouse in its own World3D. All contacts share the existing
## character motor's floor mask; nothing in this space belongs to a surface zone.
const BED := preload("res://scenes/components/room/bed.tscn")
const LAMP := preload("res://scenes/components/room/table_lamp.tscn")
const LOCKER := preload("res://scenes/components/room/nightstand.tscn")
const FLOOR := preload("res://scenes/components/room/floor_planks.tscn")
const RUG := preload("res://scenes/components/room/rug.tscn")
const Motor := preload("res://src/player/character_motor.gd")
const BLUE := Color("24556b")
const DARK := Color("193b4e")
const WOOD := Color("9b5736")
const BRASS := Color("e0a657")
const IVORY := Color("fbe5b9")
const SEA := Color("4f9599")
const WALL := Color("a2c6c6")

var environment := Environment.new()
var lamp: OmniLight3D
var _shade: ShaderMaterial
var _paint := {}
var windows: Array[ShaderMaterial] = []
var sun := DirectionalLight3D.new()

func set_sky(hour: float, weather: Dictionary) -> void:
	var light := smoothstep(5.0,7.0,hour) * (1.0 - smoothstep(17.5,19.5,hour))
	var rain := float(weather.get("rain",0.0))
	var grey := clampf(maxf(float(weather.get("cloud",0.0)),rain),0.0,1.0)
	sun.light_energy = light * (1.0 - grey * 0.84)
	environment.ambient_light_energy = lerpf(0.27,0.65 - grey * 0.16,light)
	for glass in windows:
		glass.set_shader_parameter("day",light)
		glass.set_shader_parameter("rain",rain)
		glass.set_shader_parameter("cloud",grey)


func build() -> void:
	name = "Pilothouse"
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("183445")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dbeaf5")
	environment.ambient_light_energy = 0.64
	sun.rotation_degrees = Vector3(-53, -33, 0)
	sun.light_color = Color("fff1cf")
	sun.light_energy = 0.96
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 28.0
	add_child(sun)
	_shell()
	_door()
	_bunk()
	_desk()
	_chest()


func _shell() -> void:
	_furnish(FLOOR, "TeakFloor", Vector3.ZERO, Vector3(1.55, 1, 1))
	_furnish(RUG, "WovenRug", Vector3(0, 0.004, 0.48), Vector3(1.40, 1, 1.24))
	_solid(Vector3(0, -0.11, 0), Vector3(8.2, 0.22, 5.31))
	_solid(Vector3(0, 1.38, 2.52), Vector3(8.25, 2.76, 0.19))
	_solid(Vector3(0, 1.38, -2.29), Vector3(8.25, 2.76, 0.30))
	_box(Vector3(0, -0.16, 0), Vector3(8.45, 0.21, 5.52), DARK)
	_box(Vector3(0, 0.06, 2.60), Vector3(8.40, 0.18, 0.15), WOOD)
	_box(Vector3(0, 1.59, -2.55), Vector3(8.26, 3.18, 0.19), WALL)
	_box(Vector3(0, 0.55, -2.43), Vector3(8.19, 1.12, 0.10), BLUE)
	_box(Vector3(0, 1.10, -2.39), Vector3(8.22, 0.09, 0.15), BRASS)
	_box(Vector3(0, 3.16, -2.46), Vector3(8.51, 0.18, 0.36), WOOD)
	_box(Vector3(0, 3.03, -2.35), Vector3(8.35, 0.07, 0.19), IVORY)
	for s: float in [-1.0, 1.0]:
		_solid(Vector3(s * 4.01, 1.38, 0), Vector3(0.32, 2.76, 5.18))
		_box(Vector3(4.05 * s, 0.54, 0), Vector3(0.19, 1.08, 5.16), BLUE)
		_box(Vector3(4.05 * s, 1.10, 0), Vector3(0.26, 0.11, 5.23), WOOD)
		_box(Vector3(4.05 * s, 2.08, -1.69), Vector3(0.19, 1.91, 1.60), WALL)
		for z: float in [-2.38, -0.94]:
			_box(Vector3(4.04 * s, 1.59, z), Vector3(0.28, 3.18, 0.19), DARK)
		_box(Vector3(4.04 * s, 3.10, -1.69), Vector3(0.28, 0.15, 1.67), WOOD)
		_window(2.42 * s)


func _window(x: float) -> void:
	var panel := MeshInstance3D.new()
	var pane := QuadMesh.new()
	pane.size = Vector2(2.54, 1.44)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/cabin_window.gdshader")
	material.set_shader_parameter("offset", x)
	windows.append(material)
	pane.material = material
	panel.mesh = pane
	panel.position = Vector3(x, 1.95, -2.442)
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panel)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(x + side * 1.29, 1.95, -2.39), Vector3(0.12, 1.60, 0.18), IVORY)
		_box(Vector3(x, 1.95 + side * 0.75, -2.39), Vector3(2.67, 0.11, 0.17), IVORY)
		_box(Vector3(x + side * 0.52, 1.95, -2.39), Vector3(0.058, 1.45, 0.11), IVORY)
	_box(Vector3(x, 2.79, -2.35), Vector3(2.84, 0.12, 0.26), BLUE)
	_box(Vector3(x, 1.14, -2.31), Vector3(2.84, 0.12, 0.34), WOOD)


func _door() -> void:
	_box(Vector3(0, 1.33, -2.30), Vector3(1.70, 2.66, 0.22), DARK)
	for i in 6:
		_box(Vector3((i - 2.5)*0.23, 1.25, -2.18), Vector3(0.222, 2.50, 0.07), WOOD if i % 2 == 0 else Color("ac663b"))
	for y: float in [0.23, 1.00, 2.31]:
		_box(Vector3(0, y, -2.12), Vector3(1.38, 0.105, 0.07), BRASS)
	_box(Vector3(0.48, 1.13, -2.04), Vector3(0.29, 0.07, 0.16), BRASS)
	for rim in [[0.47, DARK], [0.42, BRASS], [0.35, SEA], [0.29, Color("9de5ec")]]:
		var disc := CylinderMesh.new()
		disc.top_radius = rim[0]
		disc.bottom_radius = rim[0]
		disc.height = 0.079
		var port := _mesh(disc, Vector3(0, 1.68, -2.03 - float(rim[0]) * 0.21), rim[1])
		port.rotation.x = PI * 0.5
	_box(Vector3(0, 0.026, -1.88), Vector3(1.60, 0.05, 0.41), DARK)


func _bunk() -> void:
	_furnish(BED, "Berth", Vector3(-3.02, 0, -0.62), Vector3.ONE * 1.34)
	_solid(Vector3(-3.02, 0.49, -0.62), Vector3(1.62, 0.98, 2.82))
	_furnish(LOCKER, "Bedside", Vector3(-1.79, 0, -1.85), Vector3.ONE * 1.42)
	_solid(Vector3(-1.79, 0.37, -1.85), Vector3(0.75, 0.74, 0.72))
	var table_lamp := _furnish(LAMP, "ReadingLamp", Vector3(-1.79, 0.71, -1.85), Vector3.ONE * 1.24)
	# Only the cabin copy of the shade is switched. Never edit the home material.
	_shade = preload("res://assets/materials/solar_cabin/sunny_emission.tres").duplicate() as ShaderMaterial
	for mesh: MeshInstance3D in table_lamp.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			if mesh.get_active_material(i) == preload("res://assets/materials/solar_cabin/sunny_emission.tres"):
				mesh.set_surface_override_material(i, _shade)
	lamp = _light(Vector3(-1.79, 1.22, -1.60), 2.65, 3.8)


func toggle_lamp() -> void:
	lamp.visible = not lamp.visible
	_shade.set_shader_parameter("emission_value", 2.0 if lamp.visible else 0.0)


func _desk() -> void:
	_box(Vector3(2.52, 0.84, -1.80), Vector3(2.49, 0.14, 0.99), WOOD)
	_solid(Vector3(2.52, 0.44, -1.80), Vector3(2.52, 0.88, 1.04))
	for x: float in [1.44, 3.59]:
		for z: float in [-1.42, -2.15]:
			_box(Vector3(x, 0.41, z), Vector3(0.15, 0.82, 0.15), DARK)
	_box(Vector3(2.52, 0.69, -1.39), Vector3(2.25, 0.19, 0.10), BLUE)
	_box(Vector3(2.52, 0.70, -1.29), Vector3(0.26, 0.05, 0.11), BRASS)
	# Folded chart, logbooks and a brass sighting tube.
	_box(Vector3(2.25, 0.927, -1.80), Vector3(1.10, 0.026, 0.69), IVORY).rotation.y = 0.17
	for i in 6:
		_box(Vector3(1.92 + i * 0.125, 0.947, -1.81 + 0.12 * sin(i)), Vector3(0.08, 0.014, 0.048), SEA)
	for i in 3:
		_box(Vector3(3.26, 0.96 + i * 0.10, -1.75), Vector3(0.49, 0.095, 0.60), [BLUE, IVORY, WOOD][i]).rotation.y = i * 0.10
	var tube := CylinderMesh.new()
	tube.top_radius = 0.068
	tube.bottom_radius = 0.039
	tube.height = 0.62
	_mesh(tube, Vector3(2.86, 0.99, -1.80), BRASS).rotation.x = 1.57
	_light(Vector3(2.45, 1.90, -1.98), 1.1, 3.2)


func _chest() -> void:
	var p := Vector3(3.25, 0, 0.38)
	_solid(p + Vector3.UP * 0.48, Vector3(1.29, 0.96, 1.01))
	_box(p + Vector3.UP * 0.44, Vector3(1.24, 0.78, 0.90), BLUE)
	_box(p + Vector3.UP * 0.83, Vector3(1.32, 0.19, 0.96), SEA)
	for s: float in [-1.0, 1.0]:
		_box(p + Vector3(0.43 * s, 0.48, 0), Vector3(0.095, 0.94, 0.99), BRASS)
		_box(p + Vector3(0, 0.46 + 0.32 * s, 0), Vector3(1.29, 0.08, 0.98), WOOD)
	_box(p + Vector3(0, 0.69, 0.52), Vector3(0.23, 0.25, 0.09), BRASS)
	_box(p + Vector3(0, 0.67, 0.57), Vector3(0.05, 0.10, 0.03), DARK)


func _furnish(source: PackedScene, label: String, p: Vector3, ratio: Vector3) -> Node3D:
	var prop := source.instantiate() as Node3D
	prop.name = label
	prop.set("instance_id", "boat/cabin/" + label)
	prop.position = p
	prop.scale = ratio
	add_child(prop)
	return prop


func _solid(p: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Motor.GROUND_LAYER
	body.collision_mask = 0
	body.position = p
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)


func _light(p: Vector3, strength: float, radius: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = Color("ffb267")
	light.light_energy = strength
	light.omni_range = radius
	add_child(light)
	return light


func _box(p: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _mesh(box, p, color)


func _mesh(mesh: PrimitiveMesh, p: Vector3, color: Color) -> MeshInstance3D:
	if not _paint.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.79
		_paint[color] = mat
	mesh.material = _paint[color]
	var part := MeshInstance3D.new()
	part.position = p
	part.mesh = mesh
	add_child(part)
	return part
