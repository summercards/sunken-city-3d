extends RefCounted
## One optical state per map. The caller owns the waterline and chooses the
## observer (diver during play, inspection camera outside a dive).
const Materials = preload("res://src/diving/uw_materials.gd")
const DAY_DIRECTION := Vector3(0.5191, 0.7787, -0.3523)
const DAY_COLOR := Color(1.0, 0.955, 0.8)
const FOG_SHADER := preload("res://shaders/sunroom_underwater_fog.gdshader")

var direction := DAY_DIRECTION.normalized()
var sun_color := DAY_COLOR
var strength := 1.0
var surface: ShaderMaterial
var sky: ShaderMaterial
var fog: ShaderMaterial
var _light: DirectionalLight3D
var _camera: Camera3D
var _environment: Environment
var _water: Array[ShaderMaterial]
var _coatings: Array[ShaderMaterial]
var _direct: Array[ShaderMaterial]
var _ior := -1.0
var _level := 0.0


static func create_lamp(camera: Camera3D) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.name = "DiveLamp"
	lamp.light_color = Color(1.0, 0.93, 0.78)
	lamp.light_energy = 2.2
	lamp.spot_range = 26.0
	lamp.spot_angle = 40.0
	lamp.shadow_enabled = false
	lamp.hide()
	camera.add_child(lamp)
	return lamp


func bind(camera: Camera3D, light: DirectionalLight3D, environment: Environment,
		water: ShaderMaterial, level: float, coatings: Array[ShaderMaterial],
		direct: Array[ShaderMaterial], tint := Vector3.ONE) -> void:
	_camera = camera
	_light = light
	_level = level
	_environment = environment
	_environment.fog_enabled = false
	_environment.volumetric_fog_enabled = false
	_environment.sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky = _environment.sky.sky_material
	surface = water
	_coatings = coatings
	_direct = direct
	fog = ShaderMaterial.new()
	fog.shader = FOG_SHADER
	fog.render_priority = -128
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var pass_node := MeshInstance3D.new()
	pass_node.name = "WaterFogPass"
	pass_node.mesh = quad
	pass_node.material_override = fog
	pass_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pass_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	pass_node.extra_cull_margin = 16384.0
	_camera.add_child(pass_node)
	pass_node.position.z = -1.0
	_water = [surface, sky, fog]
	for mat in _water:
		mat.set_shader_parameter("uw_region_tint", tint)


func configure(profile: Dictionary) -> void:
	var incoming: Vector3 = profile.get("direction", DAY_DIRECTION)
	direction = incoming.normalized() if incoming.is_finite() and incoming.length_squared() > .000001 else DAY_DIRECTION.normalized()
	sun_color = profile.get("color", DAY_COLOR)
	var energy: float = profile.get("strength", 1.0)
	strength = clampf(energy, 0.0, 1.0) if is_finite(energy) else 0.0
	Materials.configure_underside(surface, profile.get("surface", {}))
	for mat in _water + _coatings:
		mat.set_shader_parameter("water_level", _level)
		mat.set_shader_parameter("sun_direction", direction)
		mat.set_shader_parameter("sun_color", sun_color)
		mat.set_shader_parameter("sun_strength", strength)
	_ior = -1.0


func _project_sun() -> void:
	var override_value: Variant = surface.get_shader_parameter("underside_sun_ior")
	var index := 1.333 if override_value == null else maxf(1.001, float(override_value))
	if is_equal_approx(index, _ior):
		return
	_ior = index
	fog.set_shader_parameter("surface_ior", index)
	for mat in _coatings:
		mat.set_shader_parameter("surface_ior", index)
	var lateral := Vector2(direction.x, direction.z) / index
	var toward := Vector3(lateral.x, sqrt(maxf(0.01, 1.0-lateral.length_squared())), lateral.y)
	_light.global_basis = Basis.looking_at(-toward, Vector3.FORWARD if toward.y > .995 else Vector3.UP)


func update_view(view_depth: float, wake: Vector3, lamp_on: bool) -> void:
	surface.set_shader_parameter("entry_wake", wake)
	_project_sun()
	for mat in _water:
		mat.set_shader_parameter("view_depth", view_depth)
		mat.set_shader_parameter("region_view_depth", view_depth)
		mat.set_shader_parameter("dive_depth", view_depth)
	# Sky already supplies depth and exposure. Multiplying ambient energy a
	# second time crushes the transition through the first twenty metres.
	_environment.ambient_light_energy = 2.16 / PI
	var daylight := strength * smoothstep(.01, .2, direction.y)
	var attenuation := smoothstep(5.0, 120.0, view_depth)
	var shallows := 1.0 - smoothstep(5.0, 72.0, view_depth)
	var beam := lerpf(.82, .33, attenuation) + .55 * shallows
	_light.light_energy = beam * daylight
	_light.shadow_opacity = .73 + .22 * shallows
	_light.light_color = Color(1.0, .94, .82).lerp(Color(.72, .91, 1.), attenuation) * sun_color
	for mat in _direct:
		mat.set_shader_parameter("observer_beam", beam)
	# Only the active map drives shared fish and diver materials.
	Materials.set_depth(view_depth)
	Materials.set_water_level(_level)
	Materials.set_sun(direction, sun_color, strength)
	Materials.set_lamp(lamp_on, _camera.global_position, -_camera.global_basis.z)


func sample_time(seconds: float) -> void:
	surface.set_shader_parameter("elapsed", seconds)
	fog.set_shader_parameter("elapsed", seconds)
	for mat in _coatings:
		mat.set_shader_parameter("elapsed", seconds)

