@tool
extends Node3D

@export var brick_sand: Material
@export var brick_plaster: Material
@export var brick_ochre: Material
@export var brick_warm: Material
@export var rail_body: Material
@export var rail_head: Material
@export var sleeper_wood: Material

var _built := false


func _ready() -> void:
	_build()


func _build() -> void:
	if _built:
		return
	_built = true

	var edge_mesh := _chamfered_brick_mesh(0.72, 0.44, 0.038, 0.03)
	var debris_mesh := _chamfered_brick_mesh(0.42, 0.28, 0.025, 0.03)

	# The five dock-platform boxes are positioned in the scene. Keep the west accents separate.
	var west_accents := Node3D.new()
	west_accents.name = "WestEdgeAccents"
	west_accents.set_meta("visual_only", true)
	add_child(west_accents)
	_add_mesh(west_accents, "west_edge_brick_01", Vector3(-4.15, 5.91, 12.15), edge_mesh, brick_warm,
		Vector3(0.0, -0.06, 0.025))
	_add_mesh(west_accents, "west_edge_brick_02", Vector3(-2.85, 5.91, 13.15), edge_mesh, brick_sand,
		Vector3(0.0, 0.08, -0.035))

	var edge_debris := Node3D.new()
	edge_debris.name = "StoneEdgeDebris"
	edge_debris.set_meta("visual_only", true)
	add_child(edge_debris)
	_add_mesh(edge_debris, "sea_edge_01", Vector3(5.1, 5.935, 13.62), debris_mesh, brick_plaster,
		Vector3(0.06, -0.18, 0.10))
	_add_mesh(edge_debris, "sea_edge_02", Vector3(7.55, 5.935, 13.64), debris_mesh, brick_warm,
		Vector3(-0.08, 0.24, -0.16))
	_add_mesh(edge_debris, "sea_edge_03", Vector3(10.62, 5.935, 13.60), debris_mesh, brick_ochre,
		Vector3(0.10, -0.28, 0.20))

	var rails := Node3D.new()
	rails.name = "BrokenRailSegments"
	rails.set_meta("visual_only", true)
	rails.set_meta("physics", "frozen_pose_no_drop_simulation")
	rails.set_meta("description", "Two separated decorative rail groups with visible sleepers; the final group slopes down toward water.")
	add_child(rails)
	_make_rail_group(rails, "rail_segment_a", Vector3(0.0, 5.79, 22.95), 1.24, 0.0, 1.55, 0.0)
	_make_rail_group(rails, "rail_segment_b", Vector3(0.0, 5.64, 24.70), 1.10, 0.38, 1.40, -0.02)

	_add_mesh(rails, "gap_debris_a", Vector3(-0.96, 5.76, 23.62), debris_mesh, brick_sand,
		Vector3(0.12, -0.25, 0.18))
	_add_mesh(rails, "gap_debris_b", Vector3(0.92, 5.68, 23.72), debris_mesh, brick_warm,
		Vector3(-0.16, 0.30, -0.20))
	_add_mesh(rails, "gap_debris_c", Vector3(-0.82, 5.50, 25.35), debris_mesh, brick_plaster,
		Vector3(0.20, 0.18, -0.24))


func _make_rail_group(parent: Node3D, group_name: String, position: Vector3, length: float,
		angle: float, sleeper_length: float, z_offset: float) -> void:
	var group := Node3D.new()
	group.name = group_name
	group.position = position
	group.rotation = Vector3(angle, 0.0, 0.0)
	parent.add_child(group)
	_add_box(group, "rail_left", Vector3(-0.56, 0.0, z_offset), Vector3(0.12, 0.16, length), rail_body)
	_add_box(group, "rail_right", Vector3(0.56, 0.0, z_offset), Vector3(0.12, 0.16, length), rail_body)
	_add_box(group, "rail_head_left", Vector3(-0.56, 0.105, z_offset), Vector3(0.17, 0.055, length), rail_head)
	_add_box(group, "rail_head_right", Vector3(0.56, 0.105, z_offset), Vector3(0.17, 0.055, length), rail_head)
	_add_box(group, "sleeper", Vector3(0.0, -0.11, z_offset), Vector3(sleeper_length, 0.09, 0.20), sleeper_wood)


func _add_box(parent: Node3D, node_name: String, position: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.position = position
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)


func _add_mesh(parent: Node3D, node_name: String, position: Vector3, mesh: Mesh, material: Material,
		rotation: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.position = position
	instance.rotation = rotation
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)


func _chamfered_brick_mesh(width: float, depth: float, bevel: float, height: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shoulder := minf(bevel, height * 0.32)
	var top_inner := _ring(width - bevel * 2.0, depth - bevel * 2.0, bevel * 0.42, height * 0.5)
	var top_outer := _ring(width, depth, bevel, height * 0.5 - shoulder)
	var bottom_outer := _ring(width, depth, bevel, -height * 0.5 + shoulder)
	var bottom_inner := _ring(width - bevel * 2.0, depth - bevel * 2.0, bevel * 0.42, -height * 0.5)
	var top_center := Vector3(0.0, height * 0.5, 0.0)
	var bottom_center := Vector3(0.0, -height * 0.5, 0.0)

	for i in 8:
		var next := (i + 1) % 8
		_add_triangle(tool, top_center, top_inner[i], top_inner[next], Vector2(0.5, 0.5),
			_uv(top_inner[i]), _uv(top_inner[next]))
		_add_quad(tool, top_inner[i], top_outer[i], top_outer[next], top_inner[next])
		_add_quad(tool, top_outer[i], bottom_outer[i], bottom_outer[next], top_outer[next])
		_add_quad(tool, bottom_outer[i], bottom_inner[i], bottom_inner[next], bottom_outer[next])
		_add_triangle(tool, bottom_center, bottom_inner[next], bottom_inner[i], Vector2(0.5, 0.5),
			_uv(bottom_inner[next]), _uv(bottom_inner[i]))

	tool.generate_normals()
	return tool.commit() as ArrayMesh


func _ring(width: float, depth: float, cut: float, y: float) -> Array[Vector3]:
	var half_w := width * 0.5
	var half_d := depth * 0.5
	return [
		Vector3(-half_w + cut, y, -half_d), Vector3(-half_w, y, -half_d + cut),
		Vector3(-half_w, y, half_d - cut), Vector3(-half_w + cut, y, half_d),
		Vector3(half_w - cut, y, half_d), Vector3(half_w, y, half_d - cut),
		Vector3(half_w, y, -half_d + cut), Vector3(half_w - cut, y, -half_d),
	]


func _uv(point: Vector3) -> Vector2:
	return Vector2(point.x + 0.5, point.z + 0.5)


func _add_quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_add_triangle(tool, a, b, c, _uv(a), _uv(b), _uv(c))
	_add_triangle(tool, a, c, d, _uv(a), _uv(c), _uv(d))


func _add_triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	tool.set_uv(ua)
	tool.add_vertex(a)
	tool.set_uv(ub)
	tool.add_vertex(b)
	tool.set_uv(uc)
	tool.add_vertex(c)
