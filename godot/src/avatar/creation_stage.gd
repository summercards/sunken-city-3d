extends Node3D
## Standalone first-creation studio backdrop. Presentation only: no world,
## inventory, profile or save access. A saturated solid-color plane carries a
## slowly drifting tone-on-tone watermark tiled from the game's hand-drawn icons.
const Cozy = preload("res://src/ui/cozy_ui.gd")
const Icons = preload("res://src/ui/illustrated_icons.gd")
const BACKDROP_SHADER = preload("res://shaders/creation_stage_backdrop.gdshader")
const ATLAS_COLUMNS := 7
const ATLAS_ROWS := 4
const CELL := 128
const PADDING := 8
# Dopamine palette: vivid coral-orange plane with a sunny yellow watermark across
# both the wall and the floor so the whole frame is one continuous patterned backdrop.
const BASE_COLOR := Color("ff8765")
const PATTERN_COLOR := Color("e8c85f")
# Icon grid must be a multiple of the 7x4 atlas so tiles wrap without seams.
const ICON_COLUMNS := 70
const ICON_ROWS := 40
const WALL_SIZE := Vector2(52.0, 30.0)
const WALL_BACK := 3.6
const WALL_CENTER_HEIGHT := 5.2
const FLOOR_SIZE := 90.0
const FLOOR_LIFT := 0.006

var _material: ShaderMaterial
var _floor_material: ShaderMaterial
var _wall: MeshInstance3D
var _floor: MeshInstance3D
var _environment: Environment
var _key_light: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _camera: Camera3D
var _previous_environment: Environment
var _time := 0.0

static func view_from_player(player: Node3D) -> Vector3:
	var cabin_dir: Vector3 = player.global_basis.z
	cabin_dir.y = 0.0
	cabin_dir = cabin_dir.normalized() if cabin_dir.length_squared() > 0.001 else Vector3.FORWARD
	var right: Vector3 = cabin_dir.cross(Vector3.UP).normalized()
	return (-cabin_dir * 0.92 - right * 0.28 + Vector3.UP * 0.18).normalized()

func build(player: Node3D, view_from: Vector3) -> void:
	_build_environment()
	var base: Vector3 = player.global_position
	var direction := view_from.normalized() if view_from.length_squared() > 0.0001 \
		else Vector3(0.0, 0.18, 0.92).normalized()
	# The wall faces the portrait camera (local +Z points at the camera) and
	# sits behind the traveler along the camera view direction.
	var facing := Basis.looking_at(-direction, Vector3.UP)
	var atlas := _build_icon_atlas()
	_material = ShaderMaterial.new()
	_material.shader = BACKDROP_SHADER
	_material.set_shader_parameter("icon_atlas", atlas)
	_material.set_shader_parameter("base_color", BASE_COLOR)
	_material.set_shader_parameter("pattern_color", PATTERN_COLOR)
	_material.set_shader_parameter("icon_grid", Vector2(ICON_COLUMNS, ICON_ROWS))
	_material.set_shader_parameter("atlas_columns", Vector2(ATLAS_COLUMNS, ATLAS_ROWS))
	_material.set_shader_parameter("motion_time", 0.0)
	_wall = MeshInstance3D.new()
	_wall.name = "BackdropWall"
	var wall_mesh := QuadMesh.new()
	wall_mesh.size = WALL_SIZE
	_wall.mesh = wall_mesh
	_wall.material_override = _material
	_wall.transform = Transform3D(facing, base - direction * WALL_BACK + Vector3.UP * WALL_CENTER_HEIGHT)
	_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wall)
	# Same patterned shader as the wall so the floor never covers the backdrop
	# with a flat color; tile density matches the wall's world-space icon size.
	_floor_material = ShaderMaterial.new()
	_floor_material.shader = BACKDROP_SHADER
	_floor_material.set_shader_parameter("icon_atlas", atlas)
	_floor_material.set_shader_parameter("base_color", BASE_COLOR)
	_floor_material.set_shader_parameter("pattern_color", PATTERN_COLOR)
	_floor_material.set_shader_parameter("icon_grid", Vector2(roundf(FLOOR_SIZE / (WALL_SIZE.x / float(ICON_COLUMNS))),
		roundf(FLOOR_SIZE / (WALL_SIZE.y / float(ICON_ROWS)))))
	_floor_material.set_shader_parameter("atlas_columns", Vector2(ATLAS_COLUMNS, ATLAS_ROWS))
	_floor_material.set_shader_parameter("motion_time", 0.0)
	_floor = MeshInstance3D.new()
	_floor.name = "BackdropFloor"
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(FLOOR_SIZE, FLOOR_SIZE)
	_floor.mesh = floor_mesh
	_floor.material_override = _floor_material
	_floor.position = Vector3(base.x, base.y + FLOOR_LIFT, base.z)
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_floor)
	# Studio-only portrait lighting, independent of world time, weather and grade.
	_key_light = DirectionalLight3D.new()
	_key_light.name = "StudioKey"
	_key_light.light_color = Color(1.0, 0.97, 0.92)
	_key_light.light_energy = 0.72
	_key_light.light_specular = 0.25
	_key_light.shadow_enabled = false
	_key_light.light_cull_mask = 1
	add_child(_key_light)
	_key_light.look_at_from_position(base + Vector3(-2.6, 5.2, 4.6), base + Vector3(0.0, 1.2, 0.0), Vector3.UP)
	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "StudioFill"
	_fill_light.light_color = Color(0.86, 0.92, 1.0)
	_fill_light.light_energy = 0.22
	_fill_light.light_specular = 0.0
	_fill_light.shadow_enabled = false
	_fill_light.light_cull_mask = 1
	add_child(_fill_light)
	_fill_light.look_at_from_position(base + Vector3(3.4, 3.0, 2.8), base + Vector3(0.0, 1.1, 0.0), Vector3.UP)

func _build_environment() -> void:
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = BASE_COLOR
	_environment.background_energy_multiplier = 1.0
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(1.0, 0.96, 0.94)
	_environment.ambient_light_energy = 0.42
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_environment.tonemap_exposure = 1.0
	_environment.ssao_enabled = false
	_environment.glow_enabled = false
	_environment.fog_enabled = false
	_environment.adjustment_enabled = false

func attach_camera(camera: Camera3D) -> void:
	if camera == null or _environment == null:
		return
	_camera = camera
	_previous_environment = camera.environment
	camera.environment = _environment

func detach_camera() -> void:
	if is_instance_valid(_camera):
		_camera.environment = _previous_environment
	_camera = null
	_previous_environment = null

func _exit_tree() -> void:
	detach_camera()

func backdrop_material() -> ShaderMaterial:
	return _material

func floor_material() -> ShaderMaterial:
	return _floor_material

func motion_time() -> float:
	return _time

func atlas_cells() -> int:
	return Icons.ACTIONS.size() + Icons.ITEMS.size()

func _process(delta: float) -> void:
	if _material == null:
		return
	if Cozy.motion_enabled:
		_time += delta
	_material.set_shader_parameter("motion_time", _time)
	if _floor_material != null:
		_floor_material.set_shader_parameter("motion_time", _time)

func _build_icon_atlas() -> ImageTexture:
	var atlas := Image.create(CELL * ATLAS_COLUMNS, CELL * ATLAS_ROWS, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(1.0, 1.0, 1.0, 0.0))
	var names: Array[String] = []
	for action in Icons.ACTIONS:
		names.append("action_" + str(action))
	for item in Icons.ITEMS:
		names.append("item_" + str(item))
	var inner := CELL - PADDING * 2
	for index in mini(names.size(), ATLAS_COLUMNS * ATLAS_ROWS):
		var path := Icons.ROOT + names[index] + ".png"
		if not ResourceLoader.exists(path):
			continue
		var texture := load(path) as Texture2D
		if texture == null:
			continue
		var image := texture.get_image()
		if image == null:
			continue
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(inner, inner, Image.INTERPOLATE_LANCZOS)
		var column := index % ATLAS_COLUMNS
		var row := index / ATLAS_COLUMNS
		atlas.blit_rect(image, Rect2i(0, 0, inner, inner),
			Vector2i(column * CELL + PADDING, row * CELL + PADDING))
	atlas.generate_mipmaps()
	return ImageTexture.create_from_image(atlas)
