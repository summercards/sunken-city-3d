extends "res://src/ambient/scene_component.gd"
## One independently placeable baked bird. Flight phase is cosmetic, never inventory state.
@export var flight_center := Vector3.ZERO
@export var radius := Vector2(4.8,3.6)
@export var altitude := 19.0
@export var speed := 0.52
@export var phase := 0.0
@export var flap_speed := 8.0
@export_range(0,6) var baked_variant := 0
## 羽色变种：白鸥、银灰、奶油、风暴灰、炭黑、粉颊。
@export_enum("white", "silver", "cream", "storm", "charcoal", "rose") var plumage := "white"
## 个体体型倍率（同一种模型做出大小层次）。
@export_range(0.5, 2.2, 0.01) var wing_scale := 1.0
## 形体变种：普通海鸥、长翼滑翔鸥、尖翼燕鸥、深色海燕。
@export_enum("gull", "glider", "tern", "petrel") var shape := "gull"
## 直线飞越模式：单只海鸟每隔一段时间从路径起点滑到终点，其余时间隐藏。
@export var flyover := false
@export var path_start := Vector3(-80, 30, 0)
@export var path_end := Vector3(80, 34, 0)
@export var path_seconds := 11.0
@export var path_interval := 40.0
@export var path_delay := 0.0
@export var path_sway := 2.0
var wing_rest: Array[Transform3D] = []
var elapsed := 0.0

const PLUMAGE := {
	"white": [Color(1, 1, 1), Color(1, 1, 1), Color(0.735, 0.934, 1.0)],
	"silver": [Color(0.90, 0.93, 0.96), Color(0.76, 0.82, 0.90), Color(0.38, 0.46, 0.56)],
	"cream": [Color(1.0, 0.96, 0.86), Color(0.97, 0.92, 0.80), Color(0.93, 0.72, 0.50)],
	"storm": [Color(0.58, 0.67, 0.76), Color(0.42, 0.53, 0.64), Color(0.22, 0.29, 0.37)],
	"charcoal": [Color(0.33, 0.37, 0.43), Color(0.23, 0.27, 0.33), Color(0.80, 0.85, 0.90)],
	"rose": [Color(1.0, 0.92, 0.89), Color(0.96, 0.80, 0.76), Color(0.84, 0.42, 0.40)],
}
func _ready() -> void:
	var data: Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/baked/birds.json"))
	setup(data[clampi(baked_variant,0,data.size()-1)])
const SHAPES := {
	"gull": {"span": 1.0, "chord": 1.0, "body": 1.0, "flap": 1.0},
	"glider": {"span": 1.36, "chord": 0.78, "body": 1.06, "flap": 0.72},
	"tern": {"span": 1.12, "chord": 0.68, "body": 0.86, "flap": 1.26},
	"petrel": {"span": 1.52, "chord": 0.66, "body": 0.94, "flap": 0.52},
}

func setup(data: Dictionary) -> void:
	component_kind="decoration";subcategory="animals";asset_id="SEA-DECO-ANIMAL-BIRD"
	set_meta("visual_only",true)
	for child in get_children(): child.free()
	wing_rest.clear()
	var palette: Array = PLUMAGE.get(plumage, PLUMAGE["white"])
	var form: Dictionary = SHAPES.get(shape, SHAPES["gull"])
	var part_index := 0
	for part in data.parts:
		var mi := MeshInstance3D.new()
		mi.mesh = _make_mesh(part)
		var mat := StandardMaterial3D.new()
		var c: Array=part.get("c",[1,1,1])
		mat.albedo_color = (palette[mini(part_index, palette.size() - 1)] as Color) if PLUMAGE.has(plumage) else Color(c[0],c[1],c[2]).linear_to_srgb()
		var t: Array=part.t
		var rest := Basis(Vector3(t[0],t[1],t[2]),Vector3(t[3],t[4],t[5]),Vector3(t[6],t[7],t[8]))
		if part_index == 0:
			rest = rest * Basis.from_scale(Vector3.ONE * float(form["body"]))
		else:
			rest = rest * Basis.from_scale(Vector3(float(form["span"]), 1.0, float(form["chord"])))
		part_index += 1
		mat.roughness=0.9
		if part.get("unlit",false): mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override=mat
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform=Transform3D(rest,Vector3(t[9],t[10],t[11]))
		add_child(mi);wing_rest.append(mi.transform)
	scale = Vector3.ONE * wing_scale
	sample(0.0)
func sample(t: float) -> void:
	var tangent := Vector3.ZERO
	if flyover:
		var dir := path_end - path_start
		var active := false
		var u := 0.0
		if t >= path_delay:
			var cycle := fposmod(t - path_delay, maxf(path_interval, 0.1))
			if cycle <= maxf(path_seconds, 0.1):
				active = true
				u = cycle / maxf(path_seconds, 0.1)
		if active:
			var side := Vector3(-dir.z, 0.0, dir.x)
			if side.length_squared() > 0.0001:
				side = side.normalized()
			var envelope := sin(clampf(u, 0.0, 1.0) * PI)
			position = path_start.lerp(path_end, u) \
				+ side * sin(u * PI * 2.0 + phase) * path_sway * envelope \
				+ Vector3.UP * sin(u * PI * 3.0 + phase) * path_sway * 0.35 * envelope
			tangent = dir
			visible = true
		else:
			position = path_start
			tangent = dir
			visible = false
		if tangent.length_squared() > 0.0001:
			rotation.y = atan2(tangent.x, tangent.z)
	else:
		var angle := t*speed+phase
		position=flight_center+Vector3(cos(angle)*radius.x,altitude+sin(t*1.4+phase)*0.65,sin(angle)*radius.y)
		tangent = Vector3(-sin(angle)*radius.x,0,cos(angle)*radius.y)
		# 鸟身锥尖朝 +Z（Three 烘焙，网页版 lookAt 以 +Z 为前），与鲸鱼、鱼群同一约定。
		# 原先写成 atan2(-tangent.x,-tangent.z)，等于让屁股朝前，整群鸥倒着飞。
		rotation.y=atan2(tangent.x,tangent.z)
	var flap_gain := float(SHAPES.get(shape, SHAPES["gull"]).get("flap", 1.0)) if not flyover else 0.72
	for i in range(1,get_child_count()):
		var wing: Node3D=get_child(i)
		wing.transform=wing_rest[i]
		wing.basis=Basis(Vector3.FORWARD,sin(t*flap_speed)*0.22*flap_gain*(1 if i==1 else -1))*wing.basis
func _process(delta: float) -> void:
	elapsed+=delta;sample(elapsed)

func _make_mesh(part: Dictionary) -> ArrayMesh:
	var p: Array = part.p
	var n: Array = part.n if part.n != null else []
	var verts := PackedVector3Array()
	verts.resize(p.size() / 3)
	for i in verts.size():
		verts[i] = Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	if n.size() > 0:
		var norms := PackedVector3Array()
		norms.resize(n.size() / 3)
		for i in norms.size():
			norms[i] = Vector3(n[i * 3], n[i * 3 + 1], n[i * 3 + 2])
		arrays[Mesh.ARRAY_NORMAL] = norms
	if part.i != null:
		var idx := PackedInt32Array()
		for v in part.i:
			idx.append(int(v))
		arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
