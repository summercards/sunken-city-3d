extends Node3D
## The east-side circuit sits entirely above the low roofs and west of the high facades.
const MODEL = preload("res://assets/models/tideward/upper_turtle.glb")
const SURFACE = preload("res://shaders/upper_turtle.gdshader")
const CENTER := Vector3(83.0,78.0,-38.0)
const SIZES := [1.08,0.80,0.58]
const PHASES := [0.0,-0.38,-0.72]
var _elapsed := 0.0
var _animals: Array[MeshInstance3D] = []

func _ready() -> void:
	var source := MODEL.instantiate()
	var part := source as MeshInstance3D
	if not part:
		part = source.find_children("*","MeshInstance3D",true,false).front() as MeshInstance3D
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	for i in SIZES.size():
		var turtle := MeshInstance3D.new()
		turtle.name = "KelpTurtle%d" % (i + 1)
		turtle.mesh = part.mesh
		turtle.material_override = material
		turtle.extra_cull_margin = 1.1
		turtle.visibility_range_end = 68.0
		add_child(turtle)
		_animals.append(turtle)
	source.free()
	sample_at(0.0)

func _process(delta: float) -> void:
	if is_visible_in_tree(): sample_at(_elapsed + delta)

func _position(t: float, index: int) -> Vector3:
	var cycle := t / (3.9 - index * 0.32) + index * 0.37
	# Short forward impulse after each downstroke, then a long glide.
	var theta: float = PHASES[index] + 0.089*t + 0.011*(sin(TAU*cycle - 2.6) + sin(2.6))
	var radius := 7.0 - 1.24*index
	var altitude := 1.05*sin(theta*2.0) + 0.09*sin(TAU*cycle) + index*0.84
	return CENTER + Vector3(radius*cos(theta),altitude,14.0*sin(theta))

func sample_at(t: float) -> void:
	_elapsed = t
	for i in _animals.size():
		var turtle := _animals[i]
		var p := _position(t,i)
		var forward := (_position(t+0.13,i) - _position(t-0.13,i)).normalized()
		var bank := 0.09 + 0.105*absf(forward.x)
		var orientation := Basis.looking_at(forward,Vector3.UP,true).rotated(forward,bank)
		turtle.transform = Transform3D(orientation.scaled(Vector3.ONE * float(SIZES[i])),p)
		var cycle := t / (3.9 - i*0.32) + i*0.37
		turtle.set_instance_shader_parameter("swim",Vector4(cycle,t+i*1.72,bank,0.5*i))
