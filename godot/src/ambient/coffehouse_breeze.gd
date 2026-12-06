extends Node3D
## Local visual motion for the café. All dimensions are in the imported part's
## space, not world space. Component roots, colliders and interaction markers stay put.

const Wind = preload("res://src/ambient/vegetation/wind_controller.gd")
const FLEX = preload("res://shaders/coffehouse_breeze.gdshader")
const DEFAULT_STRENGTH := 1.1
const DEFAULT_HEADING := Vector2(0.86, 0.50)

class Swing:
	var pivot: Vector3
	var angles: Vector2
	var period: float
	var phase: float
	var meshes: Array[MeshInstance3D] = []
	var in_part: Array[Transform3D] = []
	var to_parent: Array[Transform3D] = []

class Flex:
	var material: ShaderMaterial
	var amplitude: Vector3
	var period: float
	var phase: float
	var follows_wind: bool

var _swings: Array[Swing] = []
var _flexes: Array[Flex] = []
var _wind: Wind
var _elapsed := 0.0


func _ready() -> void:
	_bind_parts()
	visibility_changed.connect(_sync_visibility)
	_sync_visibility()


func _sync_visibility() -> void:
	set_process(is_visible_in_tree() and (not _swings.is_empty() or not _flexes.is_empty()))


func _bind_parts() -> void:
	var parts := get_parent()
	var furnishings := parts.get_node("Furnishings")
	var structure := parts.get_node("Structure")
	var plants := parts.get_node("Plants")
	# The finial, hanger and wall/roof brackets remain fixed. Paint and glow
	# travel with each lantern body, not with the frame above it.
	_swing(furnishings, "lantern_043", ["lantern top", "lantern cage", "lantern bottom", "lantern glass"],
		Vector3(0.0, 0.756, 0.0), Vector2(4.6, 6.0), 3.7, 0.55)
	for i in 3:
		# The old cords stopped short of the roof. Stretch only the visible
		# cord up to the underside, then swing from the now-connected end.
		var top: float = [1.596, 1.596, 1.2264][i]
		_swing(furnishings, ["pendant_lamp_041", "pendant_lamp_042", "pendant_lamp_051"][i], ["pendant "],
			Vector3(0.0, top, 0.0), Vector2(2.8, 3.4), 3.15 + 0.28 * i, 1.25 + 1.81 * i, true)
	for i in 3:
		_swing(furnishings, "hanging_cups_038", ["cup hook %d" % i, "hanging cup %d" % i, "hanging cup handle %d" % i],
			Vector3((i - 1) * 0.3696, 0.2688, 0.0), Vector2(4.2, 3.0), 2.2 + 0.18 * i, 0.83 + 1.9 * i)
	_swing(structure, "net_bag_024", ["net bag strand", "net bag ring", "net bag content"],
		Vector3(7.4592, 1.00048, -1.995), Vector2(3.8, 0.0), 4.3, 2.2)

	_flex(structure, "flag_014", ["flag cloth", "flag bean"], Vector2(0.88, 0.03), Vector3(0.0, 0.0, 0.121), 3.45, 0.95)
	_flex(structure, "awning_012", ["awning scallop"], Vector2(0.28, 0.02), Vector3(0.0, 0.0, 0.032), 2.55, 0.2)
	for i in 2:
		_flex(structure, "pergola_canopy_018", ["pergola canopy sheet %d" % i], Vector2.ZERO,
			Vector3(0.0, 0.064, 0.0), 3.85 + 0.55 * i, 1.8 + 1.75 * i, true)
	for i in 4:
		_flex(plants, "coffee_bush_%03d" % (56 + i), ["coffee "], Vector2(0.16, 1.87),
			Vector3(0.128, 0.0, 0.128), 4.45 + 0.32 * i, 0.45 + 1.24 * i, false, true)
	for i in 2:
		# A wall creeper flexes along its own wall, never towards it.
		_flex(plants, ["vine_plant_049", "vine_plant_063"][i], ["vine "], Vector2(1.48, 0.04),
			Vector3(0.054, 0.0, 0.0), 4.0 + 0.35 * i, 1.4 + 1.36 * i)
	_flex(plants, "potted_plant_064", ["potted plant leaf", "potted plant top leaf", "potted plant bloom"],
		Vector2(0.31, 0.74), Vector3(0.031, 0.0, 0.031), 3.2, 1.3, false, true)
	# Install the pendant extensions even when the initial wind is calm.
	sample_at(0.0, 0.0)


func _matching(part: Node3D, prefixes: Array) -> Array[MeshInstance3D]:
	var matches: Array[MeshInstance3D] = []
	for node in part.find_children("*", "MeshInstance3D", true, false):
		var label := String(node.name).replace("_", " ")
		for prefix: String in prefixes:
			if label.begins_with(prefix) and node.mesh != null:
				matches.append(node as MeshInstance3D)
				break
	if matches.is_empty():
		push_error("Coffehouse breeze found no target on %s for %s" % [part.name, prefixes])
	return matches


func _swing(group: Node, path: String, prefixes: Array, pivot: Vector3, angles: Vector2,
		period: float, phase: float, extend_cord := false) -> void:
	var part := group.get_node(path) as Node3D
	var swing := Swing.new()
	swing.pivot = pivot
	swing.angles = angles
	swing.period = period
	swing.phase = phase
	swing.meshes = _matching(part, prefixes)
	var part_inverse := part.global_transform.affine_inverse()
	for mesh in swing.meshes:
		var authored := part_inverse * mesh.global_transform
		if extend_cord and String(mesh.name).replace("_", " ").begins_with("pendant cord"):
			# Keep the connection to the shade fixed at 0.42 m and put the
			# upper cap just inside the ceiling, even at peak rotation.
			var stretch := Vector3(1.0, (pivot.y + 0.013 - 0.42) / (1.092 - 0.42), 1.0)
			var cord_base := Vector3(0.0, 0.42, 0.0)
			var basis := Basis.from_scale(stretch)
			authored = Transform3D(basis, cord_base - basis * cord_base) * authored
		swing.in_part.append(authored)
		swing.to_parent.append(((mesh.get_parent() as Node3D).global_transform.affine_inverse()) * part.global_transform)
	if not swing.meshes.is_empty():
		_swings.append(swing)


func _flex(group: Node, path: String, prefixes: Array, height_range: Vector2, amplitude: Vector3,
		period: float, phase: float, roof_panel := false, follows_wind := false) -> void:
	var part := group.get_node(path) as Node3D
	var meshes := _matching(part, prefixes)
	if meshes.is_empty(): return
	var matte := meshes[0].get_active_material(0) as StandardMaterial3D
	if matte == null or matte.albedo_texture == null or matte.resource_name != "SEA_Matte":
		push_error("Coffehouse breeze needs the palette matte material on " + path)
		return
	var preset := Flex.new()
	preset.material = ShaderMaterial.new()
	preset.material.shader = FLEX
	preset.material.set_shader_parameter("palette", matte.albedo_texture)
	preset.material.set_shader_parameter("height_range", height_range)
	preset.material.set_shader_parameter("roof_panel", roof_panel)
	preset.amplitude = amplitude
	preset.period = period
	preset.phase = phase
	preset.follows_wind = follows_wind
	var extent := maxf(absf(amplitude.x), maxf(absf(amplitude.y), absf(amplitude.z))) * 1.18
	for mesh in meshes:
		mesh.set_surface_override_material(0, preset.material)
		mesh.custom_aabb = mesh.mesh.get_aabb().grow(extent)
	_flexes.append(preset)


func _process(delta: float) -> void:
	if not is_instance_valid(_wind):
		_wind = get_tree().get_first_node_in_group("vegetation_wind_owner") as Wind
	if _wind != null and _wind.frozen:
		return
	var strength := _wind.strength if _wind != null else DEFAULT_STRENGTH
	var world_heading := _wind.direction if _wind != null else DEFAULT_HEADING
	var heading := global_basis.inverse() * Vector3(world_heading.x, 0.0, world_heading.y)
	sample_at(_elapsed + minf(delta, 0.1), strength, Vector2(heading.x, heading.z))


## Deterministic visual sampling for the facility and its captures. Strength
## zero returns to exact rest (with attached cords); never writes shared wind.
func sample_at(seconds: float, strength := DEFAULT_STRENGTH, heading := DEFAULT_HEADING) -> void:
	_elapsed = seconds
	var power := clampf(strength / DEFAULT_STRENGTH, 0.0, 1.18)
	var direction := heading.normalized() if not heading.is_zero_approx() else DEFAULT_HEADING.normalized()
	for swing in _swings:
		var angle := TAU * seconds / swing.period + swing.phase
		var pulse := 0.78 * sin(angle) + 0.22 * sin(angle * 1.73)
		var crosswind := 0.72 * sin(angle + 1.13) + 0.28 * sin(angle * 1.54)
		var tilt := Basis.from_euler(Vector3(swing.angles.x * pulse, 0.0, swing.angles.y * crosswind) * deg_to_rad(power))
		var rope := Transform3D(tilt, swing.pivot - tilt * swing.pivot)
		for i in swing.meshes.size():
			swing.meshes[i].transform = swing.to_parent[i] * rope * swing.in_part[i]
	for flex in _flexes:
		var angle := TAU * seconds / flex.period + flex.phase
		var pulse := 0.77 * sin(angle) + 0.23 * sin(angle * 1.54)
		var offset := flex.amplitude * pulse
		if flex.follows_wind:
			var across := direction.orthogonal() * (0.25 * sin(angle * 1.23 + 0.8))
			var wind := (direction * pulse + across).limit_length()
			offset = flex.amplitude * Vector3(wind.x, 0.0, wind.y)
		flex.material.set_shader_parameter("offset", offset * power)
