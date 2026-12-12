extends RefCounted
## Hair styles are imported meshes. Each style carries the axis scale and
## translation that seats it on the project skull; those six numbers are the
## only deformation ever applied, and nothing rotates. No vertex of any source
## mesh is edited.
##
## Styling stays where it always was: one StandardMaterial3D per mesh with
## vertex_color_use_as_albedo, tinted from the catalogue hair colour, so every
## existing colour option keeps working.
const FIT_PATH := "res://assets/models/avatar/hair/hair_fit.json"

static var _fit: Dictionary = {}

static func fit() -> Dictionary:
	if _fit.is_empty():
		_fit = JSON.parse_string(FileAccess.get_file_as_string(FIT_PATH))
	return _fit

## Model axes are Blender's (Z up, face towards +X). Project head axes are
## +Y up, +Z face. The permutation is a rotation of the coordinate frame, not
## a reflection, and it is the same for every style.
const AXES := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))

## The fitted seat: axis scale about the model-space head centre plus the
## solved offset, and nothing else. This is the tightest legal placement — every
## style was solved to sit just outside the skull with zero eye-band samples.
##
## `Transform3D(basis, origin)` maps p to `basis * p + origin`, so scaling about
## the model-space head centre is `basis * (p - centre) + offset`, i.e.
## `origin = offset - basis * centre`. Adding the centre itself would drag the
## whole mesh by the head centre and throw it off the skull.
static func seat_for(entry: Dictionary) -> Transform3D:
	var axis := Vector3(entry.axis_scale[0], entry.axis_scale[1], entry.axis_scale[2])
	var offset := Vector3(entry.offset[0], entry.offset[1], entry.offset[2])
	var centre := Vector3(entry.head_center[0], entry.head_center[1], entry.head_center[2])
	var basis := Basis.from_scale(axis) * AXES
	return Transform3D(basis, offset - basis * centre)

## Seat the mesh, then stretch it about the skull centre in head space.
##
## Every factor is >= 1 and the skull is centred on the origin, so each term of
## q^2 = sum((k_i * p_i / R_i)^2) only grows: a stretched style can never move
## closer to the skull than its fitted seat. Anchoring on anything else (the
## front-most point, say) pulls points on the far side inwards instead.
static func transform_for(entry: Dictionary, morphs: Dictionary) -> Transform3D:
	var seat := seat_for(entry)
	var k := diy_scale(morphs)
	if k.is_equal_approx(Vector3.ONE):
		return seat
	return Transform3D(Basis.from_scale(k), Vector3.ZERO) * seat

## The three DIY sliders became whole-mesh deformations: they cannot reshape
## imported geometry without editing vertices, so they stretch it instead.
## Length stretches vertically and volume/sweep widen sideways — up, down, left
## and right only. Nothing stretches front-to-back: the fitted seat already
## holds the fringe just behind the face-clearance line, so any forward growth
## would push it across, and a sideways-only stretch can never do that.
##
## The fitted seat is the tightest legal one, so each factor runs one-sided from
## it at slider 0 up to a modest stretch at slider 1. The catalogue midpoint
## (0.5) sits between them.
static func diy_scale(morphs: Dictionary) -> Vector3:
	var length := clampf(float(morphs.get("hair_length", 0.5)), 0.0, 1.0)
	var volume := clampf(float(morphs.get("hair_volume", 0.5)), 0.0, 1.0)
	var sweep := clampf(float(morphs.get("hair_sweep", 0.5)), 0.0, 1.0)
	return Vector3(1.0 + 0.05 * volume + 0.06 * sweep,
		1.0 + 0.10 * length,
		1.0)

static func mesh_for(style: String) -> Mesh:
	if not fit().has(style):
		return null
	var scene := load("res://assets/models/avatar/hair/%s.glb" % style) as PackedScene
	if scene == null:
		return null
	var root := scene.instantiate()
	var result: Mesh = null
	for node in root.find_children("*", "MeshInstance3D", true, false):
		result = (node as MeshInstance3D).mesh
		break
	root.free()
	return result
