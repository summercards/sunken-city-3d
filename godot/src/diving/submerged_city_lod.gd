extends Node
## Three explicit meshes, a single draw surface per component and fixed physics.
## The four offshore maps contain static buildings. Bounds are cached on entry.
const HYSTERESIS := 3.0
const INTERVAL := 0.10

class Part:
	var visual: MeshInstance3D
	var variants: Array[Mesh]
	var bounds: AABB
	var limits: Vector2
	var active := 0

	var current: int:
		get: return active
		set(value):
			if active != value:
				visual.mesh = variants[value]
				active = value

	func choose(eye: Vector3) -> void:
		var distance := eye.distance_to(eye.clamp(bounds.position, bounds.end))
		var near := limits.x + (HYSTERESIS if active == 0 else -HYSTERESIS)
		var far := limits.y + (-HYSTERESIS if active == 2 else HYSTERESIS)
		current = 0 if distance <= near else (2 if distance >= far else 1)

var _parts: Array[Part] = []
var _forced := -1
var _timer := 0.0
var _last_eye := Vector3.INF


func _ready() -> void:
	var library := {}
	for group in get_parent().get_children():
		for node in group.get_children():
			if not node.has_meta("lod_range"):
				continue
			var part := Part.new()
			part.visual = node.get_node("Visual").get_child(0) as MeshInstance3D
			var key: String = node.get_meta("asset_id")
			if not library.has(key):
				var variants: Array[Mesh] = [part.visual.mesh]
				for tag in [&"lod1", &"lod2"]:
					var scene := node.get_meta(tag) as PackedScene
					var source := scene.instantiate()
					var mesh := source.get_child(0) as MeshInstance3D
					variants.append(mesh.mesh)
					source.free()
				library[key] = variants
			part.variants = library[key]
			part.bounds = part.visual.global_transform * part.visual.get_aabb()
			part.limits = node.get_meta("lod_range")
			_parts.append(part)
	var camera := get_viewport().get_camera_3d()
	if camera:
		update_for(camera.global_position)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or _forced >= 0:
		return
	_timer = INTERVAL
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(_last_eye) > 0.04:
		update_for(camera.global_position)


func update_for(eye: Vector3) -> void:
	if _forced >= 0:
		return
	for part in _parts:
		part.choose(eye)
	_last_eye = eye


## -1 restores automatic distance selection after an orthographic inspection.
func force_level(level: int) -> void:
	assert(level >= -1 and level <= 2)
	_forced = level
	if level >= 0:
		for part in _parts:
			part.current = level
	else:
		_last_eye = Vector3.INF
		var camera := get_viewport().get_camera_3d()
		if camera:
			update_for(camera.global_position)


func counts() -> Array[int]:
	var totals: Array[int] = [0, 0, 0]
	for part in _parts:
		totals[part.active] += 1
	return totals
