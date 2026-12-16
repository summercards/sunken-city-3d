extends SceneTree
## One-off: inspect the hair shell around the ear height.
##
## This project's head is a bare ellipsoid with no ears, but the imported styles
## were authored on a head that had them: the shell leaves an ear notch and sends
## a lock down past the temple. On this head that notch and that lock read as a
## dark wedge stuck to the cheek, which looks like a malformed ear. Measure the
## shell in a band around the ear so the fix can be aimed, not guessed.
const Support = preload("res://tests/avatar_customization_support.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")
const Models = preload("res://src/avatar/avatar_hair_models.gd")
const Conform = preload("res://src/avatar/avatar_hair_conform.gd")

const EAR := Vector3(0.245, -0.035, 0.02)
const RADIUS := 0.10

func _init() -> void: call_deferred("run")

func run() -> void:
	for option in Catalog.options("hair_style"):
		var style: String = option.id
		var entry: Dictionary = Models.fit()[style]
		var seat: Transform3D = Models.seat_for(entry)
		var before := PackedVector3Array()
		var source: Mesh = Models.mesh_for(style)
		var vertices: PackedVector3Array = source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v in vertices:
			before.append(seat * v)
		var after := Conform.conformed(style)
		print("[ear] %s" % style)
		for tag in ["before", "after"]:
			var points: PackedVector3Array = before if tag == "before" else after
			for side in [-1.0, 1.0]:
				var near := 0
				var closest := INF
				var deepest := INF
				var lowest := INF
				var forward := -INF
				for p in points:
					var mirror := Vector3(side * p.x, p.y, p.z)
					var gap := mirror.distance_to(EAR)
					if gap > RADIUS:
						continue
					near += 1
					closest = minf(closest, gap)
					var q := Vector3(p.x / Support.RADII.x, p.y / Support.RADII.y, p.z / Support.RADII.z).length()
					deepest = minf(deepest, q)
					lowest = minf(lowest, p.y)
					forward = maxf(forward, p.z)
				print("[ear]   %-6s %-4s samples=%-3d closest=%.4f q_min=%.3f lowest_y=%.3f front_z=%.3f" % [
					tag, "L" if side < 0 else "R", near, closest, deepest, lowest, forward])
	quit(0)
