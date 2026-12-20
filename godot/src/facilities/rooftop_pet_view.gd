extends Node3D
## Cosmetic projection only. The ranch owns adoptions and the selected roof.
const Coop := preload("res://scenes/components/facilities/rooftop_ranch/coop.tscn")
const Bird := preload("res://src/ambient/bird.gd")
const PERCH := Vector3(4.2, 10.2, 3.35) # East paving, clear of the access path.
const COOP_SCALE := 0.43
const PET_SCALE := 1.48
const PERIOD := 9.0
var _models: Node3D
var _roof: Node3D
var _nest: Node3D
var _pet: Node3D
var _gull: Node3D
var _head: Node3D
var _clock := 0.0

func configure(zone: Node3D) -> void:
	_models = zone.get_node("Models")
	if get_parent() == null:
		zone.add_child(self)
	if _nest == null:
		_nest = Coop.instantiate()
		_nest.name = "Nest"
		_nest.instance_id = "rooftop_ranch/pet_nest"
		add_child(_nest)
		_pet = Node3D.new()
		_pet.name = "Pet"
		add_child(_pet)
		_gull = Bird.new()
		_gull.name = "Gull"
		_gull.instance_id = "rooftop_ranch/pet_gull"
		_gull.plumage = "silver"
		_pet.add_child(_gull)
		_gull.set_process(false)
		_gull.transform = Transform3D.IDENTITY
		_add_details()
	apply_state(false, false)

func apply_state(nest: bool, pet: bool) -> void:
	_nest.visible = nest
	_pet.visible = pet
	visible = nest or pet
	set_process(pet)
	if nest:
		_nest.global_transform = _models.global_transform * Transform3D(
			Basis.IDENTITY.scaled(Vector3.ONE * COOP_SCALE), PERCH)
	if pet:
		_pose()

func apply_roof(parent_roof: Node3D) -> void:
	_roof = parent_roof
	if _pet != null and _pet.visible:
		_pose()

func _process(delta: float) -> void:
	if not is_instance_valid(_models) or not _models.is_inside_tree() or not _pet.is_visible_in_tree():
		return
	_clock = fposmod(_clock + delta, PERIOD)
	_pose()

func _pose() -> void:
	var visiting := is_instance_valid(_roof) and _roof.is_inside_tree() and not _roof.is_queued_for_deletion()
	var anchor := _roof if visiting else _models
	var floor_y := 0.16 if visiting and _roof.get("content_id") == "roof_flat" else 0.20
	var home := Vector3.UP * floor_y if visiting else PERCH + Vector3.UP * (2.244 * COOP_SCALE)
	var u := clampf((_clock - 3.2) / (PERIOD - 3.2), 0.0, 1.0)
	# From rest on the ridge, take off along +Z, bank round and settle back.
	var angle := TAU * smoothstep(0.0, 1.0, u)
	var lift := sin(PI * u)
	var flight := smoothstep(0.0, 0.44, lift)
	var path := Vector3(cos(angle) - 1.0, lift * lift * 1.42, sin(angle))
	var heading := -angle + (1.0 - flight) * (0.52 + 0.27 * sin(_clock * TAU / 3.0))
	var basis_local := Basis(Vector3.UP, heading) * Basis(Vector3.BACK, flight * 0.22)
	var feet := home + path + Vector3.UP * ((0.108 if visiting else 0.100) * PET_SCALE)
	_pet.global_transform = anchor.global_transform * Transform3D(basis_local.scaled(Vector3.ONE * PET_SCALE), feet)
	var flap := sin(_clock * 14.0) * 0.48
	for i in [1, 2]:
		var wing := _gull.get_child(i) as Node3D
		var side := 1.0 if i == 1 else -1.0
		var rest: Transform3D = _gull.wing_rest[i]
		var fold := Basis(Vector3.UP, side * 1.59 * (1.0 - flight))
		var beat := Basis(Vector3.BACK, side * (flap * flight - 0.13))
		wing.basis = fold * beat * rest.basis.scaled_local(Vector3(0.55 + flight * 0.45, 1.0, 1.0))
	_head.rotation.y = (1.0 - flight) * (sin(_clock * 3.3) * 0.4)
	_head.rotation.x = (1.0 - flight) * pow(maxf(sin(_clock * 4.4), 0.0), 5.0) * 0.4

# Keep the flock's baked silhouette and wing pivots. The companion is seen
# close up, so give it a turning head, a bill and little webbed feet.
func _add_details() -> void:
	# A round entry and a small landing perch distinguish the reused coop.
	_mark(_nest, Vector3(0, 0.914, 1.065), Vector3(0.303, 0.303, 0.032), Color("f3c177"))
	_mark(_nest, Vector3(0, 0.914, 1.09), Vector3(0.237, 0.237, 0.032), Color("302938"))
	_mark(_nest, Vector3(0, 0.469, 1.186), Vector3(0.083, 0.083, 0.242), Color("ffe4bd"))
	_mark(_pet, Vector3(0, 0, 0.027), Vector3(0.084, 0.08, 0.128), Color("e3e8ee"))
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0.0, 0.072, 0.122)
	_pet.add_child(_head)
	_mark(_head, Vector3.ZERO, Vector3.ONE * 0.089, Color("fff9e9"))
	_mark(_head, Vector3(0, -0.02, 0.085), Vector3(0.04, 0.025, 0.057), Color("ffad38"))
	for side in [-1.0, 1.0]:
		_mark(_head, Vector3(side * 0.058, 0.009, 0.065), Vector3.ONE * 0.015, Color("252239"))
		_mark(_pet, Vector3(side * 0.035, -0.084, 0.033), Vector3(0.025, 0.024, 0.046), Color("f69b32"))

func _mark(owner_node: Node3D, at: Vector3, radii: Vector3, tint: Color) -> void:
	var shape := SphereMesh.new()
	shape.radial_segments = 12
	shape.rings = 6
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.87
	shape.material = material
	var mark := MeshInstance3D.new()
	mark.mesh = shape
	mark.position = at
	mark.scale = radii * 2.0
	owner_node.add_child(mark)
