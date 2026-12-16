extends Node3D
## 与观赏鱼、可捕捉单鱼分离。朝向 -Z，背鳍、叉尾和眼斑随本体转向。
const Water = preload("res://src/diving/uw_materials.gd")
var _tail := Node3D.new()
var _time := 0.0


func build(shark: bool) -> void:
	var back := Color("426384") if shark else Color("742f50")
	var fin := Color("294158") if shark else Color("df5936")
	var width := 0.42 if shark else 0.28
	var height := 0.46 if shark else 0.32
	_part(self, Vector3.ZERO, Vector3(width,height,1.32), back)
	_part(self, Vector3(0,-height*0.39,-0.14), Vector3(width*0.94,height*0.7,1.14), Color("dae6d7"))
	_part(self, Vector3(0,0,0.86), Vector3(width*0.51,height*0.49,0.67), back)
	_fin(self, Vector3(0,height*0.6,-0.39), Vector3(0,0.95 if shark else 0.63,0.32), Vector3(0,height*0.7,0.31), fin)
	_tail.position.z = 1.22
	add_child(_tail)
	for side in [-1.0, 1.0]:
		_fin(_tail, Vector3(0,0,-0.17), Vector3(0,0.63*side,0.66), Vector3(0,0,0.27), fin)
		_fin(self, Vector3(0,-0.16,-0.59), Vector3(side*(1.01 if shark else 0.69),-0.26,0.5), Vector3(0,-0.12,0.27), back)
		var eye := Vector3(width*side*0.75,0.06,-0.82)
		_part(self, eye, Vector3.ONE * 0.095, Color("ffb944"), true)
		_part(self, eye + Vector3(side*0.054,0,-0.046), Vector3.ONE * 0.055, Color("15142a"))
		for i in 3:
			_part(self, Vector3(side*width*0.95,0.01,-0.43+i*0.11), Vector3(0.025,0.16,0.025), fin)
	if not shark: scale = Vector3.ONE * 0.84


func _part(parent: Node3D, at: Vector3, radius: Vector3, color: Color, glow := false) -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 14
	mesh.rings = 7
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.scale = radius * 2.0
	node.position = at
	node.material_override = Water.from_color(color, {"emissive":[1,0.32,0.05], "emissive_strength":1.4} if glow else {})
	parent.add_child(node)


func _fin(parent: Node3D, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in [a,b,c]: mesh.add_vertex(point)
	mesh.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = mesh.commit()
	node.material_override = Water.from_color(color, {"double_side":true})
	parent.add_child(node)


func swim(dt: float, charging: bool) -> void:
	_time += dt * (17.0 if charging else 6.0)
	_tail.rotation.y = sin(_time) * 0.52
	rotation.y = -sin(_time) * (0.07 if charging else 0.20)
	position.y = sin(_time * 0.5) * 0.05
