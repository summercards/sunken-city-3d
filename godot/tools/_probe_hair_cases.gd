extends SceneTree
## One-off: reproduce the two failing mixed cases and locate the penetrating sample.
const Support = preload("res://tests/avatar_customization_support.gd")

var actor

func _init() -> void: call_deferred("run")

func run() -> void:
	var world := Node3D.new(); root.add_child(world)
	actor = preload("res://src/player/character.gd").new()
	world.add_child(actor); actor.build()
	actor.set_process(false); actor.set_physics_process(false)
	actor._reset_action_pose()
	for entry in Support.cases():
		if entry.id not in ["mix-18", "mix-53"]:
			continue
		actor.apply_avatar(entry.profile)
		var head: Node3D = actor.head_pivot.get_node("AvatarHead")
		print("[case] ", entry.id, " appearance=", JSON.stringify(entry.profile.appearance))
		print("[case] ", entry.id, " morphs=", JSON.stringify(entry.profile.morphs))
		for mesh in Support.meshes(head, "hair"):
			var worst := INF
			var at := Vector3.ZERO
			for p in Support.points(mesh, head, true):
				var q := Vector3(p.x / Support.RADII.x, p.y / Support.RADII.y, p.z / Support.RADII.z).length_squared()
				if q < worst:
					worst = q
					at = p
			print("[case] ", entry.id, " mesh=", mesh.name, " min_q2=%.4f at=%s transform=%s" % [worst, str(at), str(mesh.transform)])
	quit(0)
