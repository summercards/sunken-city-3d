extends SceneTree
## One-off: how much hair sits outside the head on each side of the skull.
##
## The conform pulls the shell in to hug the skull. Where a style was already
## thin, that leaves a paper-thin sheet whose edge reads as a flap. This measures
## the radial gap in bands around the head so thin regions can be found, and
## compares them against the source so the loss is attributable.
const Support = preload("res://tests/avatar_customization_support.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")
const Models = preload("res://src/avatar/avatar_hair_models.gd")
const Conform = preload("res://src/avatar/avatar_hair_conform.gd")

func _init() -> void: call_deferred("run")

func _bands(points: PackedVector3Array) -> Dictionary:
	# Azimuth around +Z (face), so 0 deg is the face and 180 the back.
	var result := {}
	for a in range(-180, 180, 30):
		result[a] = {"count": 0, "gap_sum": 0.0, "gap_max": 0.0, "r_max": 0.0}
	for p in points:
		if absf(p.y) > 0.16:
			continue
		var degrees := rad_to_deg(atan2(p.x, p.z))
		var slot := int(floor((degrees + 180.0) / 30.0)) * 30 - 180
		if slot == 180:
			slot = -180
		var gap := Vector2(p.x, p.z).length() - Support.RADII.x * 1.0
		var entry: Dictionary = result[slot]
		entry.count += 1
		entry.gap_sum += gap
		entry.gap_max = maxf(entry.gap_max, gap)
		entry.r_max = maxf(entry.r_max, Vector2(p.x, p.z).length())
	return result

func run() -> void:
	for option in Catalog.options("hair_style"):
		var style: String = option.id
		var entry: Dictionary = Models.fit()[style]
		var seat: Transform3D = Models.seat_for(entry)
		var source: Mesh = Models.mesh_for(style)
		var vertices: PackedVector3Array = source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var before := PackedVector3Array()
		for v in vertices:
			before.append(seat * v)
		var after := Conform.conformed(style)
		var b := _bands(before)
		var a := _bands(after)
		var parts: Array[String] = []
		for slot in [-180, -150, -120, -90, -60, 0, 60, 90, 120, 150]:
			if not b.has(slot) or int(b[slot].count) == 0:
				continue
			var bg: float = float(b[slot].gap_max)
			var ag: float = float(a[slot].gap_max) if int(a[slot].count) > 0 else 0.0
			parts.append("%d:%.3f>%.3f" % [slot, bg, ag])
		print("[thick] %-10s %s" % [style, "  ".join(parts)])
	quit(0)
