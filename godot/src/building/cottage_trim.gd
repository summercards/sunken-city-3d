extends RefCounted
## Coastal fittings follow each kit bay's Model through cutaway and removal.
## Original bodies, doorways and stair access remain owned by the kit.
const SIDING := {
	"window_wall_5m": preload("res://scenes/components/cottage_facade/window.tscn"),
	"door_frame_5m": preload("res://scenes/components/cottage_facade/door.tscn"),
	"wall_5m": preload("res://scenes/components/cottage_facade/wall.tscn")
}
const ROOF := {
	"thatch_nw": preload("res://scenes/components/cottage_facade/thatch_nw.tscn"),
	"thatch_ne": preload("res://scenes/components/cottage_facade/thatch_ne.tscn"),
	"thatch_sw": preload("res://scenes/components/cottage_facade/thatch_sw.tscn"),
	"thatch_se": preload("res://scenes/components/cottage_facade/thatch_se.tscn")
}
const DRAPERY := preload("res://scenes/components/cottage_facade/drapery.tscn")


static func dress(model: Node3D, row: Dictionary) -> void:
	if model.has_node("CottageTrim"):
		return
	var kind := str(row.get("kind", ""))
	var section := str(row.get("estate", ""))
	var prefab: PackedScene
	if section == "coast" and SIDING.has(kind):
		prefab = SIDING[kind]
	elif kind == "roof_slope_5x5" and ROOF.has(section):
		prefab = ROOF[section]
		for mesh in model.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).hide()
	else:
		return
	var trim := prefab.instantiate() as Node3D
	trim.name = "CottageTrim"
	model.add_child(trim)
	if kind == "window_wall_5m":
		var curtain := DRAPERY.instantiate() as Node3D
		curtain.name = "Drapery"
		trim.add_child(curtain)
		set_curtains(model, false)


## A transparent tint restores the original multicolour plank palette.
static func paint(model: Node3D, tint: Color) -> void:
	var trim := model.get_node_or_null("CottageTrim")
	if trim == null:
		return
	var finish: StandardMaterial3D
	if tint.a > 0.0:
		finish = StandardMaterial3D.new()
		finish.albedo_color = tint
		finish.roughness = 0.68
	var pieces:=trim.find_children("Paint*", "MeshInstance3D", true, false)
	pieces.append_array(trim.find_children("Straw*", "MeshInstance3D", true, false))
	for mesh in pieces:
		(mesh as MeshInstance3D).material_override = finish


static func set_curtains(model: Node3D, closed: bool) -> void:
	var curtain := model.get_node_or_null("CottageTrim/Drapery")
	if curtain == null:
		return
	for mesh in curtain.find_children("Drapes*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).visible = str(mesh.name).begins_with("DrapesClosed") == closed
