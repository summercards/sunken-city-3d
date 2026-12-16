extends SceneTree
const Support = preload("res://tests/avatar_customization_support.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")
const Models = preload("res://src/avatar/avatar_hair_models.gd")
const Conform = preload("res://src/avatar/avatar_hair_conform.gd")
const EARS := [Vector3(0.249,-0.016,0.0),Vector3(-0.249,-0.016,0.0)]
const EAR_HALF := Vector3(0.044,0.062,0.042)
func _init() -> void: call_deferred("run")
func run() -> void:
	for option in Catalog.options("hair_style"):
		var style: String = option.id
		var seat: Transform3D = Models.seat_for(Models.fit()[style])
		var source: Mesh = Models.mesh_for(style)
		var verts: PackedVector3Array = source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var offset := Conform.deltas(style)
		var b := 0; var a := 0; var bmin := INF; var amin := INF
		for i in verts.size():
			var pb: Vector3 = seat * verts[i]
			var pa: Vector3 = seat * (verts[i] + offset[i])
			for ear: Vector3 in EARS:
				var qb := Vector3((pb.x-ear.x)/EAR_HALF.x,(pb.y-ear.y)/EAR_HALF.y,(pb.z-ear.z)/EAR_HALF.z).length()
				var qa := Vector3((pa.x-ear.x)/EAR_HALF.x,(pa.y-ear.y)/EAR_HALF.y,(pa.z-ear.z)/EAR_HALF.z).length()
				bmin = minf(bmin, qb); amin = minf(amin, qa)
				if qb < 1.0: b += 1
				if qa < 1.0: a += 1
		print("[earin] %-10s before=%-3d after=%-3d  min_q before=%.3f after=%.3f" % [style, b, a, bmin, amin])
	quit(0)
