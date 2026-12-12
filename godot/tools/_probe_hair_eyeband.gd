extends SceneTree
## One-off: locate exactly which hair samples fall inside the NPC wide eye band,
## so the fit can be corrected with numbers instead of guesses.
##
## Coverage must match _probe_hair_fit.gd: the surviving sample only appeared at
## hair_volume=1.0 with length/sweep left at their defaults, which the earlier
## two-combo version never reached.
const Support = preload("res://tests/avatar_customization_support.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")

const COMBOS: Array[Dictionary] = [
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

var actor

func _init() -> void: call_deferred("run")

func run() -> void:
	var world := Node3D.new(); root.add_child(world)
	actor = preload("res://src/player/character.gd").new()
	world.add_child(actor); actor.build()
	actor.set_process(false); actor.set_physics_process(false)
	actor._reset_action_pose()
	for option in Catalog.options("hair_style"):
		var style: String = option.id
		for combo in COMBOS:
			var morphs: Dictionary = Catalog.morph_defaults()
			morphs.merge(combo.morphs, true)
			actor.apply_avatar(Support.profile({"hair_style": style, "hat": "none", "hair_accessory": "none"}, morphs))
			var head: Node3D = actor.head_pivot.get_node("AvatarHead")
			var hits: Array[Vector3] = []
			for mesh in Support.meshes(head, "hair"):
				for p in Support.points(mesh, head, true):
					if absf(p.x) < .215 and p.y > -.043 and p.y < .060 and p.z > .18:
						hits.append(p)
			if hits.is_empty():
				continue
			# Report how far inside the band each sample sits, so the margin can
			# be sized from the worst case rather than guessed.
			var worst_x := 0.0
			var worst_y := INF
			var worst_z := 0.0
			for p in hits:
				worst_x = maxf(worst_x, absf(p.x))
				worst_y = minf(worst_y, p.y)
				worst_z = maxf(worst_z, p.z)
			print("[eye-band] %-10s %-8s count=%-3d max|x|=%.4f min_y=%.4f max_z=%.4f" % [
				style, combo.id, hits.size(), worst_x, worst_y, worst_z])
			for p in hits:
				print("[eye-band]     sample x=%.4f y=%.4f z=%.4f  q2=%.4f" % [
					p.x, p.y, p.z, Vector3(p.x / Support.RADII.x, p.y / Support.RADII.y, p.z / Support.RADII.z).length_squared()])
	quit(0)
