extends SceneTree
## One-off: measure every hair style at every DIY slider extreme through the
## real test probes, so the stretch factors can be chosen from data.
const Support = preload("res://tests/avatar_customization_support.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")

var actor

func _init() -> void: call_deferred("run")

func run() -> void:
	var world := Node3D.new(); root.add_child(world)
	actor = preload("res://src/player/character.gd").new()
	world.add_child(actor); actor.build()
	actor.set_process(false); actor.set_physics_process(false)
	actor._reset_action_pose()
	var combos: Array[Dictionary] = [
		{"id": "default", "morphs": {}},
		{"id": "length0", "morphs": {"hair_length": 0.0}},
		{"id": "length1", "morphs": {"hair_length": 1.0}},
		{"id": "volume0", "morphs": {"hair_volume": 0.0}},
		{"id": "volume1", "morphs": {"hair_volume": 1.0}},
		{"id": "sweep0", "morphs": {"hair_sweep": 0.0}},
		{"id": "sweep1", "morphs": {"hair_sweep": 1.0}},
		{"id": "min-all", "morphs": {"hair_length": 0.0, "hair_volume": 0.0, "hair_sweep": 0.0}},
		{"id": "max-all", "morphs": {"hair_length": 1.0, "hair_volume": 1.0, "hair_sweep": 1.0}},
	]
	for option in Catalog.options("hair_style"):
		var style: String = option.id
		var baseline := PackedVector3Array()
		for combo in combos:
			var morphs: Dictionary = Catalog.morph_defaults()
			morphs.merge(combo.morphs, true)
			actor.apply_avatar(Support.profile({"hair_style": style, "hat": "none", "hair_accessory": "none"}, morphs))
			var geometry := Support.geometry(actor)
			var points := Support.part_points(actor, "hair", actor)
			if combo.id == "default": baseline = points
			var moved := 0.0
			if points.size() == baseline.size():
				for i in points.size():
					moved = maxf(moved, points[i].distance_to(baseline[i]))
			# Counting penetrations is not enough: a mesh thrown metres away also
			# scores zero. Measure where the hair actually is, in head space.
			var head_node: Node3D = actor.head_pivot.get_node("AvatarHead")
			var lowest := INF
			var nearest := INF
			var furthest := 0.0
			for mesh in Support.meshes(head_node, "hair"):
				for p in Support.points(mesh, head_node):
					lowest = minf(lowest, p.y)
					var q := Vector3(p.x / Support.RADII.x, p.y / Support.RADII.y, p.z / Support.RADII.z).length()
					nearest = minf(nearest, q)
					furthest = maxf(furthest, q)
			# The NPC probe uses a wider eye band; measure it here too.
			var wide := 0
			for mesh in Support.meshes(head_node, "hair"):
				for p in Support.points(mesh, head_node, true):
					if absf(p.x) < .215 and p.y > -.043 and p.y < .060 and p.z > .18: wide += 1
			print("[hair-fit] %-10s %-8s skull=%-3d eye_n=%-3d eye_w=%-3d shirt=%-3d q_min=%.4f q_max=%.3f lowest_y=%.4f moved=%.4f" % [
				style, combo.id, geometry.hair_skull, geometry.hair_eye, wide, geometry.hair_shirt,
				nearest, furthest, lowest, moved])
	quit(0)
