extends Node3D
## Visual only. Each crab follows a walk strip fitted to the baked sand mesh.
const MODEL = preload("res://assets/models/tideward/shore_crab.glb")
const SURFACE = preload("res://shaders/shore_crab.gdshader")
const TRACKS = "res://assets/baked/shore_crabs.json"
var _clock := 0.0
var _crabs: Array[Dictionary] = []

func _ready() -> void:
	var source := MODEL.instantiate()
	var mesh_node := source as MeshInstance3D
	if not mesh_node:
		mesh_node = source.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	var tracks: Array = JSON.parse_string(FileAccess.get_file_as_string(TRACKS))
	for i in tracks.size():
		var row: Array = tracks[i]
		var crab := MeshInstance3D.new()
		crab.mesh = mesh_node.mesh
		crab.material_override = material
		crab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crab.visibility_range_end = 32.0
		crab.extra_cull_margin = 0.20
		add_child(crab)
		crab.position = Vector3(row[0], row[1], row[2])
		crab.rotation = Vector3(-row[4], 0.0, row[3])
		crab.scale = Vector3.ONE * (1.15 - 0.06 * (i % 6))
		_crabs.append({"node":crab, "center":crab.position, "slope":row[3],
			"offset":0.0, "phase":i*1.74, "speed":0.0})
	source.free()

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	if not is_visible_in_tree(): return
	_clock += delta
	var region := get_parent().get_parent()
	var diver: Vector3 = region.dive_position() if region != null and region.has_method("dive_position") else Vector3.INF
	var camera := get_viewport().get_camera_3d()
	for item in _crabs:
		var crab: MeshInstance3D = item.node
		if camera and camera.global_position.distance_squared_to(crab.global_position) > 1156.0: continue
		var center: Vector3 = item.center
		var t: float = _clock + item.phase
		var threat := crab.global_position.distance_squared_to(diver) < 9.0
		var desired := clampf(1.37 * sin(t * 0.80), -0.91, 0.91)
		if threat: desired = -1.25 if diver.x > crab.global_position.x else 1.25
		var previous: float = item.offset
		var x := move_toward(previous, desired, delta * (2.55 if threat else 0.72))
		var speed := absf(x-previous) / maxf(delta,0.0001)
		item.speed = move_toward(item.speed, minf(speed * 2.0, 1.0), delta * 9.0)
		item.offset = x
		crab.position = center + Vector3(x, item.slope*x, 0.0)
		var stride := x * 13.2
		crab.set_instance_shader_parameter("motion", Vector4(stride, item.speed, t, 1.0 if threat else 0.0))
