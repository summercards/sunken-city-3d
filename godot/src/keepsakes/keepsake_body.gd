extends RigidBody3D
## One physical item. Condition never alters the visual or collision shape.
const Items = preload("res://src/inventory/item_db.gd")
const ActorMotor = preload("res://src/player/character_motor.gd")
const LAND_MASK := ActorMotor.SCENE_GROUND_LAYER | ActorMotor.GROUND_LAYER
const WET_MASK := 1
const ITEM_LAYER := 1 << 18
## 已摆房间陈设额外占用的阻挡层：只让角色停下来，不把普通掉在岸上的小物件变成路障。
const DECOR_LAYER := 1 << 19

static var _prefabs: Dictionary = {}
static var _star_mesh: ArrayMesh
var item_id := ""
var wet := false
var shape_node: CollisionShape3D
var _height := 0.0
var _focus_local := Vector3.ZERO
var _cue_offset_y := 0.0
var _visual_bounds := AABB()
var _placement_box: BoxShape3D
var _placement_bounds := AABB()
var _near := false
var _stars: Array[MeshInstance3D] = []
var _time := 0.0

static func _wrapper(id: String) -> Node3D:
	if not Items.is_keepsake(id): return null
	var path := str(Items.get_item(id).get("prefab", ""))
	if not _prefabs.has(path):
		if path.is_empty() or not ResourceLoader.exists(path, "PackedScene"): return null
		_prefabs[path] = load(path)
	var scene: PackedScene = _prefabs[path]
	return scene.instantiate() as Node3D

## A nonzero visible span opts into a scene-only presentation; the shared wrapper and grip stay unchanged.
static func make(id: String, underwater: bool, visible_span := 0.0) -> RigidBody3D:
	var template := _wrapper(id)
	if template == null: return null
	var shape := template.get_node_or_null("PhysicsCollision") as CollisionShape3D
	var visual := template.get_node_or_null("Visual") as Node3D
	if shape == null or shape.shape == null or visual == null:
		template.free()
		return null
	var enlarged_bounds := AABB()
	if visible_span > 0.0:
		var bounds := _mesh_bounds(visual, Transform3D.IDENTITY, AABB())
		var extent := bounds.size[bounds.get_longest_axis_index()]
		var factor := visible_span / extent if extent > 0.0 else 0.0
		if not is_finite(factor) or factor <= 0.0 or not _resize_instance(shape, visual, factor):
			template.free()
			push_error("Cannot size keepsake presentation: " + id)
			return null
		enlarged_bounds = AABB(bounds.position * factor, bounds.size * factor)
	var body = new()
	body.name = "Keepsake_" + str(Items.get_item(id).model)
	body.item_id = id
	body.wet = underwater
	body.shape_node = shape
	var debug_bounds: AABB = shape.transform * shape.shape.get_debug_mesh().get_aabb()
	body._height = debug_bounds.end.y
	body._visual_bounds = enlarged_bounds
	body._focus_local = enlarged_bounds.get_center() if visible_span > 0.0 else Vector3(0, body._height * 0.52, 0)
	body._cue_offset_y = (enlarged_bounds.end.y - body._focus_local.y if visible_span > 0.0 else body._height * 0.5) + 0.14
	body.mass = float(Items.get_item(id).get("mass", 0.6))
	body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = shape.position
	body.collision_layer = ITEM_LAYER
	body.collision_mask = WET_MASK if underwater else LAND_MASK
	body.continuous_cd = true
	body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.gravity_scale = clampf(0.30 + (body.mass - 0.6) * 0.16, 0.23, 0.43) if underwater else 1.0
	body.linear_damp = 2.6 if underwater else 0.22
	body.angular_damp = 3.1 if underwater else 0.55
	var surface := PhysicsMaterial.new()
	surface.friction = 0.68 if underwater else 0.76
	surface.bounce = 0.02 if underwater else 0.10
	body.physics_material_override = surface
	visual.owner = null
	shape.owner = null
	template.remove_child(visual)
	template.remove_child(shape)
	body.add_child(visual)
	body.add_child(shape)
	# 可转动部件的元数据随包装走；复制到刚体，才能在被拾取／放下后仍然转动。
	for key: String in ["rotor_node", "rotor_center_m", "rotor_axis"]:
		if template.has_meta(key): body.set_meta(key, template.get_meta(key))
	template.free()
	return body

## 家园海底与房间陈设共用的展示最长边（米）；0 表示只用原模型尺寸。
static func display_span(id: String) -> float:
	return Items.collectible_display_span(id)

## 包装声明了可转动球体时返回该网格节点，否则 null。
static func rotor_node(body: RigidBody3D) -> MeshInstance3D:
	if not is_instance_valid(body) or not body.has_meta("rotor_node"): return null
	var visual := body.get_node_or_null("Visual") as Node3D
	if visual == null: return null
	return visual.get_node_or_null(str(body.get_meta("rotor_node"))) as MeshInstance3D

## 绕球心与真实倾轴转动，球心保持不动；底座和半环不在这个节点里。
static func rotor_pose(body: RigidBody3D, angle: float) -> Transform3D:
	var axis: Vector3 = body.get_meta("rotor_axis", Vector3.UP)
	var center: Vector3 = body.get_meta("rotor_center_m", Vector3.ZERO)
	if not axis.is_normalized() or axis.is_zero_approx(): axis = Vector3.UP
	var basis := Basis(axis, angle)
	return Transform3D(basis, center - basis * center)

static func spin_rotor(body: RigidBody3D, angle: float) -> bool:
	var mesh := rotor_node(body)
	if mesh == null: return false
	mesh.transform = rotor_pose(body, angle)
	return true

func has_rotor() -> bool:
	return rotor_node(self) != null

func spin(angle: float) -> bool:
	return spin_rotor(self, angle)

## Resize the owned shape resource, never a collision node or the RigidBody3D basis.
static func _resize_instance(collider: CollisionShape3D, visual: Node3D, factor: float) -> bool:
	var owned := collider.shape.duplicate() as Shape3D
	if owned is BoxShape3D:
		owned.size *= factor
	elif owned is CylinderShape3D:
		owned.radius *= factor
		owned.height *= factor
	else:
		return false
	collider.shape = owned
	collider.position *= factor
	visual.transform = visual.transform.scaled(Vector3.ONE * factor)
	return true

static func _mesh_bounds(node: Node3D, parent_pose: Transform3D, bounds: AABB) -> AABB:
	var pose := parent_pose * node.transform
	if node is MeshInstance3D and node.mesh != null:
		var mesh_bounds: AABB = pose * node.get_aabb()
		bounds = mesh_bounds if bounds == AABB() else bounds.merge(mesh_bounds)
	for child in node.get_children():
		if child is Node3D: bounds = _mesh_bounds(child, pose, bounds)
	return bounds

## Attach the visual alone. The item's authored grip position coincides with the socket origin.
static func make_held(id: String) -> Node3D:
	if Items.collectible_mount(id) != "right_hand": return null
	var template := _wrapper(id)
	if template == null: return null
	var visual := template.get_node_or_null("Visual") as Node3D
	var grip := template.get_node_or_null("HoldAnchor") as Marker3D
	if visual == null or grip == null:
		template.free()
		return null
	var alignment := grip.transform.affine_inverse() * visual.transform
	visual.owner = null
	template.remove_child(visual)
	visual.name = "HeldKeepsake"
	visual.transform = alignment
	template.free()
	return visual

func visual_bounds() -> AABB:
	if _visual_bounds == AABB():
		_visual_bounds = _mesh_bounds(get_node("Visual"), Transform3D.IDENTITY, AABB())
	return _visual_bounds

## Physical shape plus visible overhangs, in item space after any instance sizing.
func rest_on_face(face: String) -> void:
	# For spawned finds only, before calculating their placement envelope.
	# Rotate the visual and its collider together around the visible centre.
	var turn: Basis
	match face:
		"left": turn = Basis(Vector3.BACK, PI / 2.0)
		"side": turn = Basis(Vector3.BACK, -PI / 2.0)
		"back": turn = Basis(Vector3.RIGHT, -PI / 2.0)
		_: return
	var previous := visual_bounds()
	var pose := Transform3D(turn, -(turn * previous.get_center()))
	var visual := get_node("Visual") as Node3D
	visual.transform = pose * visual.transform
	shape_node.transform = pose * shape_node.transform
	center_of_mass = shape_node.position
	_visual_bounds = pose * previous
	_focus_local = _visual_bounds.get_center()
	_cue_offset_y = _visual_bounds.size.y*.5 + .14
	_height = _visual_bounds.size.y
	_placement_box = null


func placement_envelope() -> Dictionary:
	if _placement_box == null:
		_placement_bounds = shape_node.transform * shape_node.shape.get_debug_mesh().get_aabb()
		var bounds := visual_bounds()
		if bounds != AABB(): _placement_bounds = _placement_bounds.merge(bounds)
		_placement_box = BoxShape3D.new()
		_placement_box.size = _placement_bounds.size
	return {"bounds": _placement_bounds, "shape": _placement_box}

func height() -> float:
	return _height

func focus_at(pose: Transform3D) -> Vector3:
	return pose * _focus_local

func focus_point() -> Vector3:
	return focus_at(global_transform)

func set_near(value: bool) -> void:
	_near = value
	if not is_node_ready(): return
	if value and _stars.is_empty(): _build_stars()
	for star in _stars: star.visible = value
	set_process(value)

func _ready() -> void:
	_time = float(get_instance_id() % 19) * 0.17
	set_near(_near)

func _build_stars() -> void:
	if _star_mesh == null:
		var mesh := SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		var outline := [Vector2(0, 1), Vector2(0.22, 0.22), Vector2(1, 0), Vector2(0.22, -0.22),
			Vector2(0, -1), Vector2(-0.22, -0.22), Vector2(-1, 0), Vector2(-0.22, 0.22)]
		for i in outline.size():
			mesh.add_vertex(Vector3.ZERO)
			for j in [i, (i + 1) % outline.size()]:
				var point: Vector2 = outline[j]
				mesh.add_vertex(Vector3(point.x, point.y, 0.0))
		star_material(mesh)
		_star_mesh = mesh.commit()
	for i in 2:
		var star := MeshInstance3D.new()
		star.name = "KeepsakeSparkle%d" % i
		star.mesh = _star_mesh
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(star)
		_stars.append(star)

static func star_material(builder: SurfaceTool) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.albedo_color = Color(1.0, 0.89, 0.53)
	builder.set_material(material)

func _process(delta: float) -> void:
	_time += delta
	var center := focus_point() + Vector3.UP * _cue_offset_y
	for i in _stars.size():
		var star := _stars[i]
		var pulse := pow(maxf(0.0, sin(_time * 4.6 + i * 2.0)), 2.0)
		star.global_position = center + Vector3(-0.105 if i == 0 else 0.14, i * 0.12, -0.03)
		star.scale = Vector3.ONE * ((0.095 if i == 0 else 0.065) * maxf(0.065, pulse))
